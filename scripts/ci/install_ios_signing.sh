#!/usr/bin/env bash
set -euo pipefail

certificate="$RUNNER_TEMP/cortex-build-certificate.p12"
keychain="$RUNNER_TEMP/cortex-build-signing.keychain-db"

# macOS uses BSD base64 (-D). Do not echo secrets into the logs.
printf '%s' "$BUILD_CERTIFICATE_BASE64" | base64 -D > "$certificate" || { echo 'ERROR: Invalid certificate base64.' >&2; exit 1; }
[[ -s "$certificate" ]] || { echo 'ERROR: Empty Apple signing file.' >&2; exit 1; }
chmod 600 "$certificate"

security create-keychain -p "$KEYCHAIN_PASSWORD" "$keychain"
security set-keychain-settings -lut 21600 "$keychain"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$keychain"
security default-keychain -s "$keychain"
security list-keychains -d user -s "$keychain"
security import "$certificate" -k "$keychain" -P "$P12_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple: -s -k "$KEYCHAIN_PASSWORD" "$keychain"

# Parse the .mobileprovision as a proper plist (no unsafe shell substitution).
profile_paths=()
variables=(BUILD_PROVISION_PROFILE_BASE64)
if [[ -n "${APPLE_QUICK_CHAT_PROFILE_BASE64:-}" && -n "${APPLE_TASKS_PROFILE_BASE64:-}" ]]; then
  variables+=(APPLE_QUICK_CHAT_PROFILE_BASE64 APPLE_TASKS_PROFILE_BASE64)
else
  echo "::notice::Building the signed app without home screen widgets because the widget profile pair is incomplete."
fi
if [[ -n "${APPLE_SHARE_PROFILE_BASE64:-}" ]]; then
  variables+=(APPLE_SHARE_PROFILE_BASE64)
else
  echo "::notice::CortexShare excluded from the signed app because APPLE_SHARE_PROFILE_BASE64 is missing."
fi
for variable in "${variables[@]}"; do
  profile="$RUNNER_TEMP/cortex-build-profile-$variable.mobileprovision"
  printf '%s' "${!variable}" | base64 -D > "$profile"
  security cms -D -i "$profile" > "${profile%.mobileprovision}.plist"
  profile_paths+=("$profile")
done
python3 scripts/ci/prepare_ios_signing.py "${profile_paths[@]}"

# Show certificate metadata ONLY (no private keys/passwords).
security find-identity -v -p codesigning "$keychain"
