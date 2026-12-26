import pathlib, time, subprocess, re, xml.etree.ElementTree as ET
out=pathlib.Path("launch-review")
out.mkdir(exist_ok=True)
app='com.vertex.cortex'
def adb(*args,timeout=20):
    return subprocess.run(['adb',*map(str,args)],capture_output=True,timeout=timeout).stdout
def sh(*args):return adb('shell',*args)
def report(msg):
    print(round(time.monotonic()-start,2),msg,flush=True)
    with (out/'steps.txt').open('a') as f:print(round(time.monotonic()-start,2),msg,file=f)
# Self-targeted Android instrumentation on the disposable emulator. Read
# accessibility nodes directly, without waiting for a blinking cursor to idle.
def install_probe():
    import os, zipfile
    sdk = pathlib.Path(os.environ['ANDROID_HOME'])
    tools = max((p for p in (sdk/'build-tools').iterdir() if p.name.replace('.','').isdigit()),
                key=lambda p: tuple(map(int,p.name.split('.'))))
    android = max((sdk/'platforms').glob('android-*/android.jar'),
                  key=lambda p: int(p.parent.name.split('-')[1]) if p.parent.name[8:].isdigit() else 0)
    root = pathlib.Path('ui-probe')
    root.mkdir(exist_ok=True)
    def run(*args):subprocess.run(list(map(str,args)),cwd=root,check=True)
    (root/'AndroidManifest.xml').write_text('''<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="test.cortex.probe">
      <uses-sdk android:minSdkVersion="28" android:targetSdkVersion="35"/>
      <application android:debuggable="true"/>
      <instrumentation android:name=".Probe" android:targetPackage="test.cortex.probe"/>
    </manifest>''')
    (root/'Probe.java').write_text('''package test.cortex.probe;
import android.app.Instrumentation;
import android.app.UiAutomation;
import android.graphics.Rect;
import android.os.Bundle;
import android.os.SystemClock;
import android.util.Base64;
import android.util.Xml;
import android.view.accessibility.AccessibilityNodeInfo;
import org.xmlpull.v1.XmlSerializer;
import java.io.ByteArrayOutputStream;

public class Probe extends Instrumentation {
  public void onCreate(Bundle args) { super.onCreate(args); start(); }
  private static String val(CharSequence value) { return value == null ? "" : value.toString(); }
  private void visit(XmlSerializer xml, AccessibilityNodeInfo n, int depth) throws Exception {
    if (n == null || depth > 60) return;
    Rect r = new Rect();
    n.getBoundsInScreen(r);
    xml.startTag(null, "node");
    xml.attribute(null,"package",val(n.getPackageName()));
    xml.attribute(null,"class",val(n.getClassName()));
    xml.attribute(null,"text",n.isPassword() ? "" : val(n.getText()));
    xml.attribute(null,"content-desc",val(n.getContentDescription()));
    xml.attribute(null,"enabled",Boolean.toString(n.isEnabled() && n.isVisibleToUser()));
    xml.attribute(null,"clickable",Boolean.toString(n.isClickable()));
    xml.attribute(null,"password",Boolean.toString(n.isPassword()));
    xml.attribute(null,"bounds","["+r.left+","+r.top+"]["+r.right+","+r.bottom+"]");
    for (int i=0;i<n.getChildCount();i++) visit(xml,n.getChild(i),depth+1);
    xml.endTag(null,"node");
  }
  public void onStart() {
    Bundle result = new Bundle();
    try {
      UiAutomation ui = getUiAutomation();
      AccessibilityNodeInfo n = null;
      for(int i=0;i<12;i++) {
        SystemClock.sleep(250);
        n = ui.getRootInActiveWindow();
        if(n!=null && "com.vertex.cortex".equals(val(n.getPackageName())) && n.getChildCount()>0) break;
      }
      if(n != null && "com.vertex.cortex".equals(val(n.getPackageName()))) {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        XmlSerializer xml = Xml.newSerializer();
        xml.setOutput(out,"UTF-8");
        visit(xml,n,0);
        xml.flush();
        result.putString("tree",Base64.encodeToString(out.toByteArray(),Base64.NO_WRAP));
      }
    } catch(Exception e) {result.putString("error",e.toString());}
    finish(-1,result);
  }
}''')
    run('javac','--release','8','-cp',android,'Probe.java')
    run(tools/'d8','--min-api','28','--lib',android,'Probe.class')
    run(tools/'aapt2','link','-I',android,'--manifest','AndroidManifest.xml','-o','probe.apk')
    with zipfile.ZipFile(root/'probe.apk','a') as archive:archive.write(root/'classes.dex','classes.dex')
    run('keytool','-genkeypair','-alias','probe','-keystore','probe.jks','-storepass','android',
        '-keypass','android','-keyalg','RSA','-dname','CN=CI','-validity','2')
    run(tools/'apksigner','sign','--ks','probe.jks','--ks-pass','pass:android','probe.apk')
    run('adb','install','-r','probe.apk')

def read_ui():
    import base64
    raw=sh('am','instrument','-w','-r','test.cortex.probe/.Probe')
    match=re.search(rb'tree=([A-Za-z0-9+/=]+)',raw)
    if not match:
        report(raw[:240])
        return b''
    return base64.b64decode(match[1])

def shot(name,delay=1):
    time.sleep(delay)
    (out/(name+'.png')).write_bytes(adb('exec-out','screencap','-p'))
    ime=[s.strip() for s in sh('dumpsys','input_method').decode(errors='replace').splitlines() if 'mInputShown=' in s or 'mIsInputViewShown=' in s]
    report((name,ime))
    for _ in range(2):
        raw=read_ui()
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
install_probe()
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
def auth(nodes):return find(nodes,r'Password|^Log In$|^Sign Up$|Forgot password|Welcome to Cortex|^Register$')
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
        if find(page,r'^Login$|^Ask anything|Use without internet|Create Image') and int(re.findall(r'\d+',field['bounds'])[1])>320:
            tap(field)
            time.sleep(2)
            sh('input','text','CortexDraftTest')
            page=shot('05-composer',3)
            typed=any('CortexDraftTest' in label(f) for f in fields(page))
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
                else:report('Guest avatar not identified')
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
