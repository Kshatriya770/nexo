# Supabase — design only

**Nothing in this directory is wired to the app, and `supabase_flutter` is not a
dependency of any package.** See
[ADR-006](../docs/decisions/ADR-006-defer-supabase.md): Milestones 0–8 ship with
no cloud, no account and no network dependency beyond the LAN. Cloud relay is
Milestone 9.

These migrations are **paper design**, written now for one reason only — the
things that are expensive to retrofit are decided here rather than later:

- which tables exist and what they are keyed by,
- that every row is owned by a `user_id` and reachable only through RLS,
- that every column named in a policy is indexed.

They have not been applied to a live project, and no test in this repository
runs against them. Treat the SQL as a specification, not as shipped code.

## Rules that are already settled

From ADR-006 and the Supabase capability research, and not up for rediscussion
when M9 starts:

| Rule | Why |
|---|---|
| The client embeds **only** an `sb_publishable_...` key | A `service_role` / `sb_secret_...` key carries `BYPASSRLS`. A `.app` bundle and an APK are both trivially unpacked, so any secret key that enters this repository is already leaked. |
| RLS policies wrap auth calls in a subselect — `using ((select auth.uid()) = user_id)` | Without the subselect Postgres re-evaluates `auth.uid()` per row, and the policy becomes the query's bottleneck at exactly the point history gets big. |
| Every column named in a policy is indexed | A policy is a `WHERE` clause on every read. An unindexed one turns each query into a sequential scan. |
| Realtime uses **Broadcast**, never Postgres Changes | Postgres Changes does not scale past small subscriber counts and re-checks RLS per event per subscriber. |
| Storage is an overflow buffer with a **mandatory cron cleanup job** | Supabase Storage has no native object TTL. Without the job, relayed payloads accumulate forever. |
| Per-transfer content keys are wrapped **per recipient device** | The one thing ADR-006 says to design early: retrofitting it later is a crypto redesign, not an addition. |

## Relationship to the local schema

The cloud schema is **not** a mirror of `nexo_data`'s Drift schema, and should
not become one. Local tables are the authoritative store for a local-first app
(PRD §25); these tables exist only to relay between devices that cannot see each
other on a LAN. Anything the cloud does not need to route a payload — clipboard
plaintext, local file paths, full transfer history — stays on the device.

Notably absent, on purpose:

- **`clipboard_items`.** Clipboard content is the most sensitive data Nexo
  holds and it never leaves the device unencrypted. If clipboard relay is ever
  built, it carries ciphertext through `relay_payloads` like anything else.
- **`sync_queue`.** The queue is a local mechanism for reaching a peer. It is
  not shared state.
