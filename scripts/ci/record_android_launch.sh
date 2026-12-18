#!/usr/bin/env bash
# Run only against a disposable CI AVD, never a connected personal phone.
set -euo pipefail

package=com.vertex.cortex
out="$PWD/launch-review"
mkdir -p "$out"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
[[ $(adb shell getprop ro.kernel.qemu | tr -d '\r') == 1 ]] || {
  echo "A single running Android emulator is required." >&2
  exit 1
}
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell settings put global animator_duration_scale 1
adb shell settings put global transition_animation_scale 1
adb shell settings put global window_animation_scale 1

# Record outside the app so the system splash and first Flutter frame are visible.
# Prefer the host encoder. Fall back to Android MediaCodec when unavailable.
capture() {
  local name=$1 seconds=$2 source recorder='' reply='' status=0
  local log="$out/$name.txt"
  adb shell am force-stop "$package" || return 1
  adb shell input keyevent KEYCODE_HOME || return 1
  sleep 2
  source="$temp/$name.webm"
  if [[ ${3:-host} == host ]] && reply=$(timeout 10 adb emu screenrecord start --time-limit "$seconds" "$source" 2>&1) &&
      grep -q '^OK' <<<"$reply" && ! grep -q '^KO' <<<"$reply"; then
    echo "Emulator screen recorder" > "$log"
  else
    echo "Android screen recorder" > "$log"
    source="$temp/$name.mp4"
    timeout "$((seconds+12))" adb shell screenrecord --size 720x1600 \
      --bit-rate 6000000 --time-limit "$seconds" "/sdcard/$name.mp4" >>"$log" 2>&1 &
    recorder=$!
  fi
  sleep 1
  # Avoid blocking the capture timer on a slow launch.
  timeout 35 adb shell am start -W -n "$package/.MainActivity" >"$temp/$name.start" 2>&1 &
  local launch=$!
  if [[ -n $recorder ]]; then
    wait "$recorder" || status=1
    adb pull "/sdcard/$name.mp4" "$source" || status=1
  else
    sleep "$seconds"
  fi
  wait "$launch" || status=1
  cat "$temp/$name.start" | tee -a "$log"
  grep -q 'Status: ok' "$temp/$name.start" || status=1
  adb exec-out screencap -p > "$out/$name.png" || status=1
  adb shell dumpsys activity activities | grep -E 'mResumedActivity|topResumedActivity|ResumedActivity:' > "$temp/$name.focus" || true
  if ! grep -Fq "$package/" "$temp/$name.focus"; then
    echo 'Cortex was not the resumed activity at the end of capture.' | tee -a "$log"
    status=1
  fi
  if ! adb shell pidof "$package" >/dev/null; then
    echo 'Cortex process exited.' | tee -a "$log"
    status=1
  fi
  if [[ ! -s $source ]]; then
    echo 'Recorder produced no video.' | tee -a "$log"
    if [[ -z $recorder ]]; then return 2; fi
    return 1
  fi
  ffmpeg -nostdin -v error -y -i "$source" -an -c:v libx264 -preset veryfast \
    -crf 17 -pix_fmt yuv420p -movflags +faststart "$out/$name.mp4" || return 1
  ffprobe -v error -select_streams v:0 -show_entries stream=width,height,avg_frame_rate,nb_frames,duration \
    -of default=noprint_wrappers=1 "$out/$name.mp4" | tee -a "$log"
  awk -F= '/^duration=/{d=$2} /^nb_frames=/{n=$2} END{exit !(d+0>=4 && n+0>=20)}' "$log" || status=1
  ffmpeg -nostdin -v error -xerror -i "$out/$name.mp4" -f null - || return 1
  return "$status"
}

# Keep the app's local state for the second process start.
result=0
for name in first-launch repeat-launch; do
  seconds=15
  if [[ $name == repeat-launch ]]; then seconds=10; fi
  code=0
  capture "$name" "$seconds" || code=$?
  if [[ $code == 2 ]]; then
    echo "::warning::Host recorder unavailable, retrying with Android screenrecord"
    code=0
    capture "$name-retry" "$seconds" device || code=$?
  fi
  if [[ $code != 0 ]]; then
    echo "::error::Review $name diagnostics and recording"
    result=1
  fi
done
exit "$result"
