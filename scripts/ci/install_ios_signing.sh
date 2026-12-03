#!/usr/bin/env bash
set -euo pipefail

certificate="$RUNNER_TEMP/cortex-build-certificate.p12"
app_profile="$RUNNER_TEMP/cortex-build-profile-app.mobileprovision"
quick_chat_profile="$RUNNER_TEMP/cortex-build-profile-quick-chat.mobileprovision"
tasks_profile="$RUNNER_TEMP/cortex-build-profile-tasks.mobileprovision"
app_profile_plist="$RUNNER_TEMP/cortex-build-profile-app.plist"
quick_chat_profile_plist="$RUNNER_TEMP/cortex-build-profile-quick-chat.plist"
tasks_profile_plist="$RUNNER_TEMP/cortex-build-profile-tasks.plist"
keychain="$RUNNER_TEMP/cortex-build-signing.keychain-db"

# macOS uses BSD base64 (-D). Do not echo secrets into the logs.
printf '%s' "$BUILD_CERTIFICATE_BASE64" | base64 -D > "$certificate" || { echo 'ERROR: Invalid certificate base64.' >&2; exit 1; }
printf '%s' "$BUILD_PROVISION_PROFILE_BASE64" | base64 -D > "$app_profile" || { echo 'ERROR: Invalid app mobileprovision base64.' >&2; exit 1; }
printf '%s' "$BUILD_QUICK_CHAT_WIDGET_PROFILE_BASE64" | base64 -D > "$quick_chat_profile" || { echo 'ERROR: Invalid quick chat widget mobileprovision base64.' >&2; exit 1; }
printf '%s' "$BUILD_TASKS_WIDGET_PROFILE_BASE64" | base64 -D > "$tasks_profile" || { echo 'ERROR: Invalid tasks widget mobileprovision base64.' >&2; exit 1; }
[[ -s "$certificate" && -s "$app_profile" && -s "$quick_chat_profile" && -s "$tasks_profile" ]] || { echo 'ERROR: Empty Apple signing file.' >&2; exit 1; }
chmod 600 "$certificate" "$app_profile" "$quick_chat_profile" "$tasks_profile"

security create-keychain -p "$KEYCHAIN_PASSWORD" "$keychain"
security set-keychain-settings -lut 21600 "$keychain"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$keychain"
security default-keychain -s "$keychain"
security list-keychains -d user -s "$keychain"
security import "$certificate" -k "$keychain" -P "$P12_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple: -s -k "$KEYCHAIN_PASSWORD" "$keychain"

# Parse every .mobileprovision as a proper plist (no unsafe shell substitution).
security cms -D -i "$app_profile" > "$app_profile_plist"
security cms -D -i "$quick_chat_profile" > "$quick_chat_profile_plist"
security cms -D -i "$tasks_profile" > "$tasks_profile_plist"
python3 scripts/ci/prepare_ios_signing.py \
  "$app_profile_plist" "$app_profile" \
  "$quick_chat_profile_plist" "$quick_chat_profile" \
  "$tasks_profile_plist" "$tasks_profile"

# Show certificate metadata ONLY (no private keys/passwords).
security find-identity -v -p codesigning "$keychain"
