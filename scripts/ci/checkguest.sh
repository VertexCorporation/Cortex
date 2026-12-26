set -eu
out=launch-review
mkdir -p "$out"
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell wm size 540x1200
adb shell wm density 210
adb shell wm dismiss-keyguard
adb shell settings put secure show_ime_with_hard_keyboard 1
adb shell cmd uimode night yes
adb shell am start -W -n com.vertex.cortex/.MainActivity
shot(){
  sleep "$2"
  adb exec-out screencap -p > "$out/$1.png"
  adb shell uiautomator dump /sdcard/surface.xml >/dev/null || true
  adb exec-out cat /sdcard/surface.xml > "$out/$1.xml" || true
  adb shell dumpsys input_method | grep -E 'mInputShown|mIsInputViewShown' > "$out/$1-ime.txt" || true
}
tap(){
  python3 - "$out/$1.xml" "$2" <<'PY'
import xml.etree.ElementTree as ET,sys,re,subprocess
for n in ET.parse(sys.argv[1]).iter('node'):
 a=n.attrib
 if a.get('package')!='com.vertex.cortex':continue
 if re.search(sys.argv[2],a.get('text','')+' '+a.get('content-desc','')+' '+a.get('class',''),re.I):
  x,y,r,b=map(int,re.findall(r'\d+',a['bounds']))
  subprocess.run(['adb','shell','input','tap',str((x+r)//2),str((y+b)//2)],check=True)
  exit()
exit(1)
PY
}
shot cold 12
if tap cold 'Continue without creating|continue as guest|guest mode|skip|dismiss|close'; then shot guest 8; fi
shot visible 2
if tap visible 'EditText'; then
  adb shell input text 'CortexDraftTest'
  shot typed 2
  adb shell input keyevent BACK
fi
adb shell svc wifi disable
adb shell svc data disable
shot disconnected 4
adb shell input swipe 1 600 490 600 330
shot drawer 2
if tap drawer 'Search'; then
  adb shell input text 'Cortex'
  shot search 2
  adb shell input keyevent BACK
fi
adb shell am force-stop com.vertex.cortex
adb shell am start -W -n com.vertex.cortex/.MainActivity
shot offline 12
adb shell svc wifi enable
adb shell svc data enable
shot recovered 6
adb logcat -d -s flutter | grep -E 'EXCEPTION|Unhandled|Error|failed' | cut -c1-140 | tail -40 > "$out/errors.txt" || true
