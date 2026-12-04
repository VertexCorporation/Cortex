#!/usr/bin/env bash
set -euo pipefail

package=com.vertex.cortex
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb logcat -c
adb shell am force-stop "$package"
adb shell am start -W -n "$package/.MainActivity" | tee build-logs/android-cold-start.log
grep -q 'Status: ok' build-logs/android-cold-start.log

# Wait for an accessible app control beyond the native splash window.
for attempt in {1..24}; do
  adb shell uiautomator dump /sdcard/cortex-launch.xml >/dev/null 2>&1 || true
  adb exec-out cat /sdcard/cortex-launch.xml > build-logs/android-launch.xml || true
  if python3 - <<'PY'
import xml.etree.ElementTree as ET
try:
    nodes = ET.parse("build-logs/android-launch.xml").iter("node")
    ready = any(n.get("package") == "com.vertex.cortex" and
                (n.get("text") or n.get("content-desc")) and n.get("clickable") == "true"
                for n in nodes)
except ET.ParseError:
    ready = False
raise SystemExit(0 if ready else 1)
PY
  then
    adb exec-out screencap -p > build-logs/android-launch.png
    echo "Cortex rendered an interactive control after a cold start."
    exit 0
  fi
  sleep 2
done
adb logcat -d -b crash > build-logs/android-launch-crash.log
echo "No interactive Cortex screen appeared after cold start." >&2
exit 1
