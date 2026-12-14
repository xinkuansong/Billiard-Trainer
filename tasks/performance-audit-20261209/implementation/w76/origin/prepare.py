"""Prepare a diagnostic delta on the W76 materialized, SHA-checked inputs in memory. No build or device."""
from pathlib import Path
import hashlib,json,sys,subprocess,difflib,tempfile,os
if not __debug__:raise RuntimeError('assertions required')
h=Path(__file__).resolve().parent
r=Path('output/local-test-runs/67372793dbc146baa488c7d70ffa3d5d')
read=lambda p:json.loads(p.read_bytes())
sha=lambda b:hashlib.sha256(b).hexdigest()
def sealed(name):
    b=(r/'evidence'/name).read_bytes()
    assert sha(b)==read(r/'run.json')['evidence_sha256'][name]
    return b
v=json.loads(sealed('verified.json'))
assert v['patch']==sha(sealed('probe.patch')) and v['bundle']=='com.youbilliards.r23native'
def once(t,old,new):
    assert t.count(old)==1,(old,t.count(old))
    return t.replace(old,new)
def after(t,key,y):return once(t,key,key+'\n'+y)
def apply(root,raw):
    subprocess.run(['patch','-s','-p1','-F','0','-f'],input=raw,cwd=root,check=True)
def swift(src):
    return {k:sha((src/k).read_bytes())for k in v['inputs']}
def verify(overlay):
    with tempfile.TemporaryDirectory(prefix='w76-only-',dir='output/performance-daily-wave76-20261214')as name:
        root=Path(name)
        for k,dig in v['inputs'].items():
            raw=Path(k).read_bytes()
            assert sha(raw)==dig
            (root/k).parent.mkdir(parents=True,exist_ok=True)
            (root/k).write_bytes(raw)
        apply(root,sealed('probe.patch'))
        assert swift(root)==v['output']
        diff=''
        for k in v['inputs']:
            x=y=(root/k).read_text()
            if k.endswith('/AngleSceneView.swift'):
                y=after(y,'        meta["status"]=status','        meta["origin76"]=W76Origin.shared.result()')
                y=after(y,'async {\n        UIDevice.current.isBatteryMonitoringEnabled=true','        W76Origin.shared.note("run")')
                line='        meta["native"]=String(describing:type(of:v))'
                y=after(y,line,'        W76Origin.shared.install(v.window)\n        defer { W76Origin.shared.finish(v.window) }')
                y=once(y,'        model.play()','        W76Origin.shared.note("scriptPlay")\n        model.play()\n        W76Origin.shared.note("scriptReturned")')
                y=after(y,'        logging63=false','        W76Origin.shared.finish(v.window)')
                y+='\n'+overlay
            elif k.endswith('/FreePlayView.swift'):
                y=after(y,'                Native66.shared.started=true','                W76Origin.shared.note("scriptScheduled")')
                y=once(y,'                            daily3DDiagnostics?.input(.strike)\n                            vm.cancelPowerRelease()', '                            W76Origin.shared.note("pageButton")\n                            daily3DDiagnostics?.input(.strike)\n                            vm.cancelPowerRelease()')
                y=once(y,'else if !isDailyClearance || dailyController.canStartShot() { vm.play() }',
                       'else if !isDailyClearance || dailyController.canStartShot() {\n                                W76Origin.shared.note("pagePlay")\n                                vm.play()\n                                W76Origin.shared.note("pageReturned")\n                            }')
            elif k.endswith('/PositionPlayViewModel.swift'):
                y=after(y,'    func play() {','        W76Origin.shared.note("playCalled")')
                y=after(y,'        Native66.shared.mark("strike")','        W76Origin.shared.note("playAccepted")')
            if y!=x:
                diff+=''.join(difflib.unified_diff(x.splitlines(True),y.splitlines(True),'a/'+k,'b/'+k,n=3))
        apply(root,diff.encode())
        dest=swift(root)
        changed=[k for k in dest if dest[k]!=v['output'][k]]
        assert {Path(k).name for k in changed}=={'AngleSceneView.swift','FreePlayView.swift','PositionPlayViewModel.swift'}
        subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',*[str(root/k)for k in changed]],check=True)
        sample=root/'OriginProbe.swift'
        sample.write_text('enum Surface69 {static let arm:String?="B"}\n'+overlay)
        sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
        subprocess.run(['xcrun','swiftc','-typecheck','-swift-version','5','-D','DEBUG','-target','arm64-apple-ios17.0',
            '-sdk',sdk,'-module-cache-path',str(root/'module-cache'),str(sample)],check=True)
        (h/'extra.patch').write_text(diff)
        return dict(probe=v['patch'],extra=sha(diff.encode()),observer=sha(overlay.encode()),changed=changed,inputs=v['output'],output=dest,sdk=sdk,syntax=True,observerTypeCheck=True,runtime=False)
result=verify((h/'Origin.swift.in').read_text())
(h/'offline.json').write_text(json.dumps(result,indent=1)+'\n')
print('offline delta',result['extra'],len(result['changed']))
