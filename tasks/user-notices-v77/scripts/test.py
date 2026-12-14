from pathlib import Path
import argparse,json,subprocess,hashlib,threading,time,shutil
root=Path(__file__).resolve().parents[3];r=json.loads((root/'tasks/user-notices-v77/run.json').read_text());work=Path(r['work']);source=Path(r['source'])
p=argparse.ArgumentParser();p.add_argument('stage');p.add_argument('udid');p.add_argument('--scheme',default='CuePhysNoticeTests');p.add_argument('--only',action='append');a=p.parse_args()
e=Path(r['evidence'])/a.stage;e.mkdir(exist_ok=False)
devices=json.loads(subprocess.check_output(['xcrun','simctl','list','devices','--json']))['devices'];device=next(d for ds in devices.values() for d in ds if d['udid']==a.udid)
(e/'device.json').write_text(json.dumps(device,indent=2))
app=work/'DerivedData/Build/Products/Debug-iphonesimulator/CuePhys.app'
binary=app/'CuePhys';expected=hashlib.sha256(binary.read_bytes()).hexdigest()
(e/'app-sha.json').write_text(json.dumps({'sha256':expected}))
if device['state']=='Shutdown':subprocess.run(['xcrun','simctl','boot',a.udid],check=True)
subprocess.run(['xcrun','simctl','bootstatus',a.udid,'-b'],check=True,stdout=subprocess.DEVNULL)
result=e/'tests.xcresult'
cmd=['xcodebuild','-project',str(source/'CuePhys.xcodeproj'),'-scheme',a.scheme,'-configuration','Debug','-derivedDataPath',str(work/'DerivedData'),'-destination','platform=iOS Simulator,id='+a.udid,'-parallel-testing-enabled','NO','-collect-test-diagnostics','never','-enableCodeCoverage','NO','CODE_SIGNING_ALLOWED=NO','-resultBundlePath',str(result),'test-without-building']
for only in a.only or []:cmd.append('-only-testing:'+only)
(e/'command.json').write_text(json.dumps(cmd,indent=2))
seen=set();identities=[];stop=threading.Event()
def watch():
 while not stop.is_set():
  for l in subprocess.check_output(['ps','-axo','pid=,command='],text=True).splitlines():
   v=l.strip().split(None,1)
   if len(v)!=2 or a.udid not in v[1] or '/CuePhys.app/CuePhys' not in v[1] or v[0] in seen:continue
   for f in subprocess.run(['lsof','-Fn','-p',v[0]],capture_output=True,text=True).stdout.splitlines():
    if f.startswith('n/') and f.endswith('/CuePhys.app/CuePhys'):
     sha=hashlib.sha256(Path(f[1:]).read_bytes()).hexdigest();identities.append({'pid':v[0],'sha256':sha,'matches':sha==expected});seen.add(v[0])
  stop.wait(.5)
def restore_injected_files():
 container=subprocess.run(['xcrun','simctl','get_app_container',a.udid,'com.youbilliards.cuephys.v77test','data'],capture_output=True,text=True)
 if container.returncode:return
 base=Path(container.stdout.strip()).resolve()
 manifest=base/'Documents/v77-file-injection.json'
 if not manifest.exists():return
 records=json.loads(manifest.read_text())
 (e/'file-injection.json').write_text(json.dumps(records,indent=2))
 for record in reversed(records):
  path=Path(record['path']).resolve()
  assert path.is_relative_to(base) and (path.name=='layouts-v2.json' or path.suffix=='.progress')
  assert path.is_file() and path.read_bytes()==b'v77 isolated failure','Injection changed unexpectedly; preserve for inspection'
  path.unlink()
  if record['preserved']:
   saved=Path(record['preserved']).resolve()
   assert saved.is_relative_to(base) and saved.name.startswith(path.name+'.v77-preserved-')
   saved.rename(path)
 manifest.unlink()
 (e/'file-injection-restored.json').write_text(json.dumps({'restored':len(records)}))
thread=threading.Thread(target=watch,daemon=True);thread.start()
try:
 with (e/'tests.log').open('w') as f:
  proc=subprocess.Popen(cmd,cwd=source,stdout=f,stderr=subprocess.STDOUT)
  while proc.poll() is None:
   if shutil.disk_usage(work).free<2*1024**3:proc.terminate();raise RuntimeError('disk safety floor')
   time.sleep(1)
finally:
 stop.set();thread.join(10);(e/'runtime-identities.json').write_text(json.dumps(identities,indent=2))
 restore_injected_files()
 if device['state']=='Shutdown':subprocess.run(['xcrun','simctl','shutdown',a.udid],check=True)
summary=json.loads(subprocess.check_output(['xcrun','xcresulttool','get','test-results','summary','--path',str(result),'--compact']))
(e/'summary.json').write_text(json.dumps(summary,indent=2))
subprocess.run(['xcrun','xcresulttool','export','attachments','--path',str(result),'--output-path',str(e/'attachments')],check=True,stdout=subprocess.DEVNULL)
print(json.dumps({k:summary.get(k) for k in ['result','passedTests','failedTests','skippedTests','totalTestCount']},ensure_ascii=False),flush=True)
assert proc.returncode==0 and summary['passedTests']>0 and summary['failedTests']==summary['skippedTests']==0
assert identities and all(i['matches'] for i in identities),'actual app identity not verified'
