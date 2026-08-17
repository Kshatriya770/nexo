#!/usr/bin/env bash
# Generates four throwaway self-signed device identities for the mTLS spike.
# These stand in for real Nexo devices. Never used outside the spike.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p certs && cd certs

for name in mac android mac2 rogue; do
  openssl ecparam -name prime256v1 -genkey -noout -out "$name.key"
  # -x509 sets basicConstraints CA:TRUE by default, which spike finding F4 shows
  # is REQUIRED for a self-signed cert to work as a trust anchor.
  openssl req -new -x509 -key "$name.key" -out "$name.crt" -days 3650 \
    -subj "/CN=nexo-$name" -sha256
  # Dart's SecurityContext.usePrivateKeyBytes expects PKCS#8 PEM.
  openssl pkcs8 -topk8 -nocrypt -in "$name.key" -out "$name.pk8.pem"
  printf '%-10s %s\n' "$name" "$(openssl x509 -in "$name.crt" -outform DER | shasum -a 256 | awk '{print $1}')"
done
