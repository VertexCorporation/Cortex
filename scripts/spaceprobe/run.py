import subprocess as sp, re, time, pathlib, xml.etree.ElementTree as ET
def adb(*args):
 return sp.check_output(['adb',*args], text=True,errors='replace',timeout=35)
def shell(*args):
 return adb('shell',*args)
def log():
 return adb('logcat','-d','-s','flutter:I')
def wait(msg):
 for i in range(65):
  data=log()
  if 'PROBE: ERROR' in data: raise RuntimeError(data[-1800:])
  if 'PROBE: '+msg in data: return
  time.sleep(1)
 raise RuntimeError(log()[-1200:])
def dump():
 shell('uiautomator','dump','/sdcard/probe.xml')
 return ET.fromstring(shell('cat','/sdcard/probe.xml'))
def tap(n):
 a,b,c,d=map(int,re.findall('[0-9]+',n.get('bounds')))
 shell('input','tap',str((a+c)//2),str((b+d)//2))
def pick(name):
 wait('pick '+name)
 for i in range(18):
  time.sleep(1)
  try: root=dump()
  except Exception: continue
  labels=[n.get('text') for n in root.iter('node') if n.get('text')]
  print('picker',labels[:18],flush=True)
  if 'Wait' in labels:
   tap(next(n for n in root.iter('node') if n.get('text')=='Wait'))
   continue
  for n in root.iter('node'):
   if n.get('text') in [name,name+'.pdf']:
    tap(n)
    return
  if 'Downloads' in labels:
   for n in root.iter('node'):
    if n.get('text')=='Downloads' and n.get('enabled')=='true':
     tap(n)
     break
  else:
   for n in root.iter('node'):
    if 'root' in n.get('content-desc','').lower() or 'navigation' in n.get('content-desc','').lower():
     tap(n)
     break
 raise RuntimeError('No test PDF in picker')
def scan(name):
 shell('am','broadcast','-a','android.intent.action.MEDIA_SCANNER_SCAN_FILE','-d','file:///sdcard/Download/'+name+'.pdf')
def start():
 adb('logcat','-c')
 shell('am','start','-n','com.vertex.spaceprobe/.MainActivity')
time.sleep(12)
for name in ['Alpha','Beta']:
 data=b'%PDF-1.4\n%'+name.encode()+b'\n'
 offsets=[]
 for obj in [b'<< /Type /Catalog /Pages 2 0 R >>',b'<< /Type /Pages /Kids [3 0 R] /Count 1 >>',b'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 300] >>']:
  offsets.append(len(data)); data+=str(len(offsets)).encode()+b' 0 obj\n'+obj+b'\nendobj\n'
 pos=len(data)
 data+=b'xref\n0 4\n0000000000 65535 f \n'+b''.join(('%010d 00000 n \n'%n).encode() for n in offsets)+b'trailer\n<< /Size 4 /Root 1 0 R >>\nstartxref\n'+str(pos).encode()+b'\n%%EOF\n'
 pathlib.Path(name+'.pdf').write_bytes(data)
 adb('push',name+'.pdf','/sdcard/Download/'+name+'.pdf')
 scan(name)
print(adb('install','/tmp/spaceprobe/build/app/outputs/flutter-apk/app-debug.apk'))
start()
pick('Alpha')
pick('Beta')
wait('visible')
print(log()[-600:])
shell('am','force-stop','com.vertex.spaceprobe')
start()
wait('visible')
print('source persisted across process restart')
shell('rm','/sdcard/Download/Beta.pdf')
scan('Beta')
wait('PASS')
assert 'Alpha.pdf' in shell('ls','/sdcard/Download')
print('PASS: Alpha remains in Downloads, Beta removed from Space while durable copy remains')
