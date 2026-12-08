#!/usr/bin/env bash
set -euo pipefail

package=com.vertex.cortex
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb logcat -c
adb shell am force-stop "$package"
adb shell am start -W -n "$package/.MainActivity" | tee build-logs/android-cold-start.log
grep -q 'Status: ok' build-logs/android-cold-start.log

# Wait for an accessible app control beyond the native splash window.
for attempt in {1..24}; do
  adb shell uiautomator dump /sdcard/cortex-launch.xml >/dev/null 2>&1 || true
  adb exec-out cat /sdcard/cortex-launch.xml > build-logs/android-launch.xml || true
  # Fresh AVDs occasionally show a launcher ANR above the foreground app.
  # Dismiss only the system launcher dialog, leaving any Cortex error visible.
  launcher_close=$(python3 - <<'PY'
import re
import xml.etree.ElementTree as ET
try:
    nodes = list(ET.parse("build-logs/android-launch.xml").iter("node"))
except ET.ParseError:
    nodes = []
if any(n.get("package") == "android" and n.get("text") == "Quickstep isn't responding" for n in nodes):
    for n in nodes:
        if n.get("package") == "android" and n.get("text") == "Close app":
            x1, y1, x2, y2 = map(int, re.findall(r"\d+", n.get("bounds", "")))
            print((x1+x2)//2, (y1+y2)//2)
PY
  )
  if [[ -n $launcher_close ]]; then
    adb shell input tap $launcher_close
    adb shell am start -W -n "$package/.MainActivity"
    continue
  fi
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
  # Flutter can draw the editable chat box without exposing its controls
  # to UIAutomator. Exercise the focused field and verify the rendered text.
  if grep -q 'package="com.vertex.cortex"' build-logs/android-launch.xml; then
    adb shell input text CortexLaunchCheck
    adb exec-out screencap -p > build-logs/android-launch.png
    if tesseract build-logs/android-launch.png stdout 2>/dev/null | tr -d ' ' | grep -iq CortexLaunchCheck; then
      echo "Cortex accepted text in the chat composer after a cold start."
      exit 0
    fi
  fi
  sleep 2
done
adb exec-out screencap -p > build-logs/android-launch.png
pid=$(adb shell pidof "$package" | tr -d '\r' || true)
if [[ -n $pid ]]; then adb logcat -d --pid="$pid" > build-logs/android-launch-process.log; fi
adb logcat -d -b crash > build-logs/android-launch-crash.log
echo "No interactive Cortex screen appeared after cold start." >&2
exit 1
