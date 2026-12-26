import pathlib, time, subprocess, re, xml.etree.ElementTree as ET
out=pathlib.Path("launch-review")
out.mkdir(exist_ok=True)
app='com.vertex.cortex'
def adb(*args,timeout=20):
    return subprocess.run(['adb',*map(str,args)],capture_output=True,timeout=timeout).stdout
def sh(*args):return adb('shell',*args)
def report(msg):
    with (out/'steps.txt').open('a') as f:print(round(time.monotonic()-start,2),msg,file=f)
def shot(name,delay=1):
    time.sleep(delay)
    (out/(name+'.png')).write_bytes(adb('exec-out','screencap','-p'))
    ime=[s.strip() for s in sh('dumpsys','input_method').decode(errors='replace').splitlines() if 'mInputShown=' in s or 'mIsInputViewShown=' in s]
    report((name,ime))
    for _ in range(3):
        sh('rm','-f','/sdcard/surface.xml')
        sh('uiautomator','dump','/sdcard/surface.xml')
        raw=adb('exec-out','cat','/sdcard/surface.xml')
        try: tree=ET.fromstring(raw)
        except ET.ParseError:continue
        (out/(name+'.xml')).write_bytes(raw)
        return [n.attrib for n in tree.iter('node') if n.get('package')==app]
    report('No XML '+name)
    return []
def label(n):return (n.get('text','')+' '+n.get('content-desc','')).strip()
def find(nodes,pat):
    return next((n for n in nodes if re.search(pat,label(n),re.I) and n.get('enabled')=='true'),None)
def tap(n):
    if not n:return False
    x,y,r,b=map(int,re.findall(r'-?\d+',n['bounds']))
    sh('input','tap',(x+r)//2,(y+b)//2)
    return True
def back():sh('input','keyevent','BACK')
def launch():
    sh('am','force-stop',app)
    report(sh('am','start','-W','-n',app+'/.MainActivity').decode())
def drawer():
    sh('input','swipe',2,580,490,590,320)
def net(mode):
    for k in ('wifi','data'): sh('svc',k,mode)
start=time.monotonic()
subprocess.run(['adb','install','-r','build/app/outputs/flutter-apk/app-debug.apk'],check=True)
sh('wm','size','540x1200')
sh('wm','density','210')
sh('wm','dismiss-keyguard')
sh('settings','put','secure','show_ime_with_hard_keyboard',1)
sh('cmd','uimode','night','yes')
adb('logcat','-c')
vid=subprocess.Popen(['adb','shell','screenrecord','--bit-rate','650000','--time-limit','110','/sdcard/guest.mp4'])
typed=False
try:
    launch()
    page=shot('01-dark',19)
    if find(page,r'Password|Log In'):
        if tap(find(page,r'^Sign Up$')):
            page=shot('02-register')
            if tap(find(page,r'^Log In$')):page=shot('03-login')
        if not tap(find(page,'^Close$')):back()
        page=shot('04-closed',5)
    if tap(find(page,'continue as guest|continue without (an )?account|continue without creating')):
        page=shot('05-guest',8)
    if not find(page,'password|log in|sign up|email|forgot|username'):
        fields=[n for n in page if n.get('class')=='android.widget.EditText' and n.get('password')=='false']
        if len(fields)==1 and (find(page,'message|ask cortex|what can|new chat|dynamic chat|voice mode|send a|how can') or int(re.findall(r'\d+',fields[0]['bounds'])[1])>890):
            tap(fields[0])
            sh('input','text','CortexDraftTest')
            typed=bool(find(shot('06-composer',2),'CortexDraftTest'))
            back()
            time.sleep(1)
        drawer()
        menu=shot('07-axon')
        if tap(find(menu,r'^Settings\b')):
            settings=shot('08-settings',2)
            for item in ('Theme','Language','Security','Subscription'):
                if tap(find(settings,'^'+item+r'\b')):
                    shot('09-'+item,2)
                    back()
                    settings=shot('10-after-'+item)
            back()
            time.sleep(1)
        for item in ('Library','Plugins','Space','Upgrade'):
            if not find(menu,'^'+item+r'\b'):continue
            drawer()
            active=shot('11-open-'+item)
            if tap(find(active,'^'+item+r'\b')):
                shot('12-'+item,3)
                back()
                time.sleep(1)
    net('disable')
    shot('13-disconnected',3)
    launch()
    shot('14-offline',16)
    net('enable')
    shot('15-recovered',9)
    sh('cmd','uimode','night','no')
    launch()
    light=shot('16-light',18)
    if find(light,'Password') and tap(find(light,'^Sign Up$')):shot('17-light-register')
finally:
    net('enable')
    sh('pkill','-INT','screenrecord')
    vid.wait(timeout=15)
    adb('pull','/sdcard/guest.mp4',out/'guest.mp4')
    logs=adb('logcat','-d','-s','flutter','AndroidRuntime').decode(errors='replace').splitlines()
    (out/'errors.txt').write_text('\n'.join(l[:180] for l in logs if re.search('EXCEPTION|Unhandled|Error|failed|overflowed',l,re.I) and not re.search('token|key|auth|https?://',l,re.I))[-6000:])
if not typed:raise SystemExit('Guest composer not verified. Inspect artifacts.')
