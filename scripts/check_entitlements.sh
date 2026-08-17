#!/usr/bin/env bash
# Fails if any entitlement is present in DebugProfile but missing from Release.
#
# This exists because the Flutter template ships Release.entitlements with
# app-sandbox only. Networking then works perfectly in debug and fails on a
# user's machine in release -- a bug that is invisible during development.
set -euo pipefail
cd "$(dirname "$0")/.."
DEBUG=apps/nexo_app/macos/Runner/DebugProfile.entitlements
RELEASE=apps/nexo_app/macos/Runner/Release.entitlements

# JIT is legitimately debug-only: Dart runs AOT in release.
ALLOWED_DEBUG_ONLY="com.apple.security.cs.allow-jit"

keys() { grep -o '<key>[^<]*</key>' "$1" | sed 's/<\/*key>//g' | sort; }

missing=0
while read -r key; do
  [ -z "$key" ] && continue
  if [ "$key" = "$ALLOWED_DEBUG_ONLY" ]; then continue; fi
  if ! keys "$RELEASE" | grep -qx "$key"; then
    echo "MISSING FROM RELEASE: $key"
    missing=1
  fi
done < <(keys "$DEBUG")

if [ "$missing" -ne 0 ]; then
  echo
  echo "Release.entitlements is missing entitlements present in DebugProfile."
  echo "The app will work in debug and fail in release. See"
  echo "docs/architecture/macos-platform-architecture.md section 7."
  exit 1
fi
echo "Entitlements OK: Release covers everything in DebugProfile."
