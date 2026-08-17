#!/usr/bin/env bash
# Checks whether this machine can actually run Nexo, and says what to do if not.
#
# Everything in Nexo is unit-tested, but nothing has been seen working on real
# hardware. These are the two gates standing between the two.
set -uo pipefail
cd "$(dirname "$0")/.."

bold() { printf '\033[1m%s\033[0m\n' "$1"; }
ok()   { printf '  \033[32m✓\033[0m %s\n' "$1"; }
bad()  { printf '  \033[31m✗\033[0m %s\n' "$1"; }
info() { printf '    %s\n' "$1"; }

ready=0

bold "1. macOS code signing"
if security find-identity -v -p codesigning 2>/dev/null | grep -qE '[0-9]+\) [A-F0-9]{40}'; then
  ok "A signing identity is available."
else
  bad "No signing identity. macOS cannot build."
  info ""
  info "Nexo stores a private key in the Keychain, which needs the"
  info "keychain-access-groups entitlement, which Xcode will only grant to a"
  info "signed build. Without this the app builds but cannot hold an identity."
  info ""
  info "Do this once (a FREE Apple ID is enough):"
  info "  1. open apps/nexo_app/macos/Runner.xcworkspace"
  info "  2. Xcode menu -> Settings -> Accounts -> + -> Apple ID -> sign in"
  info "  3. Select the 'Runner' PROJECT in the left sidebar,"
  info "     then the 'Runner' TARGET, then the 'Signing & Capabilities' tab"
  info "  4. Tick 'Automatically manage signing'"
  info "  5. Set 'Team' to your name (Personal Team)"
  info "  6. Close Xcode and re-run this script"
  info ""
  info "Bundle identifier is dev.nexo.nexoApp — if Xcode says it is already"
  info "in use, change it to something unique like dev.<yourname>.nexo in"
  info "apps/nexo_app/macos/Runner/Configs/AppInfo.xcconfig"
  ready=1
fi

echo
bold "2. A physical Android device"
ADB="$HOME/Library/Android/sdk/platform-tools/adb"
if [ -x "$ADB" ] && [ -n "$($ADB devices | sed '1d' | grep -w device)" ]; then
  ok "An Android device is attached."
else
  bad "No physical Android device attached."
  info ""
  info "The emulator cannot be used for discovery: Android emulators do not"
  info "support NSD/mDNS at all, so 'find my Mac automatically' can never"
  info "work there. Pairing by QR may still work, because that is a one-way"
  info "connection from the phone to the Mac."
  info ""
  info "Do this:"
  info "  1. On the phone: Settings -> About phone -> tap 'Build number' 7x"
  info "  2. Settings -> System -> Developer options -> enable 'USB debugging'"
  info "  3. Connect by USB and accept the 'Allow USB debugging?' prompt"
  info "  4. Put the phone on the SAME Wi-Fi network as this Mac"
  info "  5. Re-run this script"
  ready=1
fi

echo
if [ "$ready" -eq 0 ]; then
  bold "Ready. Verify with:"
  info "flutter test integration_test/ -d macos    # real Keychain"
  info "flutter run -d macos                       # the app"
else
  bold "Not ready yet — see above."
fi
exit 0
