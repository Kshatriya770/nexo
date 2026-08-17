-- Nexo cloud schema — DESIGN ONLY. Not applied, not tested against a live
-- project, not referenced by any Dart code. See ../README.md and ADR-006.
--
-- Scope: the minimum needed for Milestone 9's encrypted relay. Devices that
-- can see each other on a LAN never touch any of this.

-- ---------------------------------------------------------------------------
-- devices
-- ---------------------------------------------------------------------------
-- The cloud's view of a paired device. It stores the *public* certificate only:
-- the private key is software-held in the OS keystore and is never exportable
-- off the device (ADR-005). Losing this table must not lose a user's identity.

create table public.devices (
  id                text        primary key,   -- base32(SHA-256(cert DER))
  user_id           uuid        not null references auth.users (id) on delete cascade,
  name              text        not null,
  platform          text        not null,
  certificate_pem   text        not null,
  paired_at         timestamptz not null default now(),
  last_seen_at      timestamptz,
  revoked_at        timestamptz
);

-- Named in the RLS policy below, so it is indexed. A policy is a WHERE clause
-- on every single read.
create index devices_user_id_idx on public.devices (user_id);

-- Revocation is enforced at the TLS layer on-device; this index exists so the
-- relay can cheaply refuse to route to a device the user has revoked.
create index devices_user_active_idx
  on public.devices (user_id)
  where revoked_at is null;

-- ---------------------------------------------------------------------------
-- transfers
-- ---------------------------------------------------------------------------
-- Relay metadata. Deliberately NOT a mirror of the local `transfers` table:
-- the cloud needs to know where to route bytes and whether they were collected,
-- not a user's full history.

create table public.transfers (
  id                  text        primary key,   -- the sender's ULID
  user_id             uuid        not null references auth.users (id) on delete cascade,
  sender_device_id    text        not null references public.devices (id) on delete cascade,
  receiver_device_id  text        not null references public.devices (id) on delete cascade,
  type                text        not null,
  status              text        not null,
  size_bytes          bigint      not null,
  checksum_algorithm  text,
  checksum_value      text,
  created_at          timestamptz not null default now(),
  completed_at        timestamptz,
  -- Relay rows are transient. Storage has no native object TTL, so expiry is
  -- explicit here and swept by a cron job (see below).
  expires_at          timestamptz not null default (now() + interval '7 days')
);

create index transfers_user_id_idx on public.transfers (user_id);
create index transfers_receiver_pending_idx
  on public.transfers (receiver_device_id, created_at desc);
create index transfers_expires_at_idx on public.transfers (expires_at);

-- ---------------------------------------------------------------------------
-- transfer_keys
-- ---------------------------------------------------------------------------
-- The one thing ADR-006 says to design now rather than retrofit: a transfer's
-- content key is wrapped ONCE PER RECIPIENT DEVICE. There is only ever one
-- recipient today and no cloud to defend against — but adding this later would
-- be a crypto redesign rather than an addition.
--
-- The server holds only wrapped keys. It cannot unwrap them; a database
-- compromise yields ciphertext.

create table public.transfer_keys (
  transfer_id   text not null references public.transfers (id) on delete cascade,
  device_id     text not null references public.devices (id) on delete cascade,
  wrapped_key   bytea not null,
  primary key (transfer_id, device_id)
);

-- ---------------------------------------------------------------------------
-- relay_payloads
-- ---------------------------------------------------------------------------
-- Pointer to the ciphertext in Storage. Storage is an overflow buffer, not a
-- durable store: without the cleanup job below, relayed payloads accumulate
-- forever because Supabase Storage has no object TTL.

create table public.relay_payloads (
  transfer_id   text        primary key references public.transfers (id) on delete cascade,
  bucket_id     text        not null,
  object_path   text        not null,
  byte_size     bigint      not null,
  uploaded_at   timestamptz not null default now(),
  collected_at  timestamptz
);

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------
-- Every table, no exceptions. A table with RLS disabled is readable by anyone
-- holding the publishable key, which is embedded in a binary anyone can unpack.
--
-- `(select auth.uid())` rather than a bare `auth.uid()`: the subselect is
-- evaluated once per query instead of once per row. Without it the policy
-- becomes the bottleneck at precisely the point the table gets big.

alter table public.devices        enable row level security;
alter table public.transfers      enable row level security;
alter table public.transfer_keys  enable row level security;
alter table public.relay_payloads enable row level security;

create policy devices_owner on public.devices
  for all
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy transfers_owner on public.transfers
  for all
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- transfer_keys and relay_payloads carry no user_id of their own: they are
-- reachable only through a transfer the caller already owns. Denormalising a
-- user_id onto them would create a second, divergent source of truth for who
-- owns a row.
create policy transfer_keys_owner on public.transfer_keys
  for all
  using (
    exists (
      select 1 from public.transfers t
      where t.id = transfer_id and t.user_id = (select auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.transfers t
      where t.id = transfer_id and t.user_id = (select auth.uid())
    )
  );

create policy relay_payloads_owner on public.relay_payloads
  for all
  using (
    exists (
      select 1 from public.transfers t
      where t.id = transfer_id and t.user_id = (select auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.transfers t
      where t.id = transfer_id and t.user_id = (select auth.uid())
    )
  );

-- ---------------------------------------------------------------------------
-- Retention
-- ---------------------------------------------------------------------------
-- Relay rows and their Storage objects expire. This function removes the rows;
-- the matching Storage objects must be removed by the same scheduled job,
-- because Supabase Storage will not do it on its own.
--
-- Schedule with pg_cron once the project exists. Until then this is a
-- specification, like everything else in this file.

create or replace function public.purge_expired_relays()
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.transfers where expires_at <= now();
$$;

-- ---------------------------------------------------------------------------
-- Realtime
-- ---------------------------------------------------------------------------
-- Deliberately NOT adding these tables to the `supabase_realtime` publication.
-- Nexo uses Realtime **Broadcast**, not Postgres Changes: Postgres Changes
-- re-checks RLS per event per subscriber and does not scale past small
-- subscriber counts. Presence and "a transfer is waiting for you" are messages,
-- not table diffs.
