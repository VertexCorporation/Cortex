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
def record(name):
    return subprocess.Popen(['adb','shell','screenrecord','--bit-rate','950000','--time-limit','178','/sdcard/'+name+'.mp4'])
def finish(vid,name):
    sh('pkill','-INT','screenrecord')
    try:vid.wait(timeout=15)
    except subprocess.TimeoutExpired:vid.terminate()
    adb('pull','/sdcard/'+name+'.mp4',out/(name+'.mp4'))
def fields(nodes):
    return [n for n in nodes if n.get('class')=='android.widget.EditText' and n.get('password')=='false']
def auth(nodes):return find(nodes,r'Password|^Log In$|^Sign Up$|Forgot password')
def waitlogin(name):
    for i in range(12):
        nodes=shot(name+str(i),10 if i==0 else 2)
        if auth(nodes):return nodes
    return []
def ismenu(nodes):return find(nodes,r'^Library\b') and find(nodes,'^Tasks')
def getmenu(nodes,label):
    if ismenu(nodes):return nodes
    drawer()
    nodes=shot(label+'-swipe',3)
    if not ismenu(nodes) and not auth(nodes) and fields(nodes):
        sh('input','tap',35,73)
        nodes=shot(label+'-left',3)
    return nodes
vid=record('guest')
session='guest'
typed=False
try:
    launch()
    page=waitlogin('01-dark-')
    if tap(find(page,'^Sign Up$')):
        page=shot('02-register',4)
        if tap(find(page,'^Log In$')):page=shot('03-login',4)
    if auth(page):
        if not tap(find(page,'^Close$')):back()
        for i in range(9):
            page=shot('04-close-'+str(i),3)
            if auth(page) and i in (1,4):back()
            if not auth(page) and fields(page):break
    if not auth(page) and len(fields(page))==1:
        field=fields(page)[0]
        if int(re.findall(r'\d+',field['bounds'])[1])>320:
            tap(field)
            time.sleep(2)
            sh('input','text','CortexDraftTest')
            page=shot('05-composer',3)
            typed=bool(find(page,'CortexDraftTest'))
            if b'mInputShown=true' in sh('dumpsys','input_method'):back()
            page=shot('06-hidden',2)
    finish(vid,session)
    session='navigation'
    vid=record(session)
    if page and not auth(page):
        menu=getmenu(page,'07-axon')
        if ismenu(menu):
            target=find(menu,'^G$|^Guest$|^Settings$')
            if not tap(target):
                # The first of the two top-right actions is the guest avatar.
                hits=[]
                for n in menu:
                    x,y,r,b=map(int,re.findall(r'\d+',n['bounds']))
                    if n['clickable']=='true' and y<160 and x>180 and r-x<145:hits.append((x,n))
                if hits:tap(min(hits,key=lambda p:p[0])[1])
                else:sh('input','tap',310,89)
            settings=shot('08-settings',5)
            if find(settings,'Settings|General|Language|Appearance'):
                for item,pat in [('theme','Theme|Appearance'),('language','Language'),('security','Security'),('plan','Upgrade|Subscription|Get Plus|Cortex Plus')]:
                    if tap(find(settings,'^('+pat+r')\b')):
                        shot('09-'+item,4)
                        back()
                        settings=shot('10-after-'+item,3)
                back()
                menu=shot('11-return',3)
            else:menu=settings
            for item in ('Plugins','Space','Library'):
                menu=getmenu(menu,'12-'+item)
                if ismenu(menu) and tap(find(menu,'^'+item+r'\b')):
                    menu=shot('13-'+item,6)
                    if item!='Library':
                        back()
                        menu=shot('14-back-'+item,3)
    finish(vid,session)
    session='restart'
    vid=record(session)
    net('disable')
    shot('15-disconnected',5)
    launch()
    for i in range(8):
        page=shot('16-offline-'+str(i),7 if i==0 else 2)
        if fields(page):break
    net('enable')
    shot('17-recovered',10)
    sh('cmd','uimode','night','no')
    launch()
    for i in range(8):
        light=shot('18-light-'+str(i),10 if i==0 else 2)
        if fields(light):break
    if not auth(light) and len(fields(light))==1:
        if b'mInputShown=true' in sh('dumpsys','input_method'):back()
        time.sleep(2)
        if tap(find(light,'^Upgrade|^Get Plus|^Cortex Plus')):shot('19-plus',5)
finally:
    net('enable')
    finish(vid,session)
    logs=adb('logcat','-d','-s','flutter','AndroidRuntime','ImeTracker','ActivityTaskManager').decode(errors='replace').splitlines()
    (out/'errors.txt').write_text('\n'.join(l[:180] for l in logs if re.search('EXCEPTION|Unhandled|Error|failed|overflowed|onShown|onRequestShow|Displayed com.vertex|onHidden',l,re.I) and not re.search('token|key|auth|https?://',l,re.I))[-8000:])
if not typed:raise SystemExit('Inspect the guest recording and composer hierarchy.')
