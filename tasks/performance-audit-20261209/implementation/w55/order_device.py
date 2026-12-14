"""Isolate the four failures with W52C only. Use frozen signed-build inputs in a fresh managed run."""
import difflib,subprocess,time,shutil,json
from pathlib import Path
import device as dev
from device import q,ev,src,work,here,b,uid,read,save,device,inventory,bid
prev=Path((b/'run.txt').read_text().strip())
old=prev/'evidence'
def main():
    assert not (b/'order-run.txt').exists()
    (b/'order-run.txt').write_text(str(ev.parent)+'\n')
    for f in ('order_device.py','Order.swift.in','device.py'):
        shutil.copy2(here/f,ev/f)
    assert q.digest(here/'device.py')==q.digest(old/'device.py')
    state=read(here/'results.json')
    assert list(state['stepDifferences'])==['3','7','12','13']
    args=read(old/'W52C/args.json')
    assert '-w55UseD' not in args and '-w55Fixed' in args and '-v50.inMemoryStore' in args
    steps=[]
    for arm in ('W52C','D'):
        f=old/arm/'state.json'
        assert q.digest(f)==state['runs'][arm]['sha']
        steps.append(read(f)['steps'])
    cases=[]
    for k in map(int,state['stepDifferences']):
        a,c=[x[k-1]['direction'] for x in steps]
        assert a==c
        cases.append('(%d,"%s",%s)'%(k,'_8' if k<10 else '_1',json.dumps(a)))
    manifest=read(old/'before.json')|read(old/'delta.json')
    for k,row in manifest.items():
        f=src/k
        f.parent.mkdir(parents=True,exist_ok=True)
        q.copy_file(prev/'work/source'/k,f)
        f.chmod(0o755 if row['executable'] else 0o644)
    assert q.working_files(src,q.ROOTS)==manifest
    k='CuePhys/Core/Scene/AngleSceneView.swift'
    f=src/k
    text=f.read_text()
    custom=(here/'Order.swift.in').read_text().replace('CASES55','['+','.join(cases)+']')
    new=text[:text.index('    private func replay55(')]+custom+text[text.index('\n    static let shared=Follow51()'):]
    (ev/'order.patch').write_text(''.join(difflib.unified_diff(text.splitlines(True),new.splitlines(True),'a/'+k,'b/'+k)))
    f.write_text(new)
    manifest[k]['sha256']=q.digest(f)
    save(ev/'before.json',manifest)
    cmd=[v.replace(str(prev/'work'),str(work))for v in read(old/'command.json')]
    assert cmd[0]=='make' and not any(str(prev) in v for v in cmd)
    save(ev/'command.json',cmd)
    with (ev/'build.log').open('w')as log:
        subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
    app=work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
    dev.verify(app)
    detail=device(ev/'device.txt','info details')
    assert 'Transport Type: localNetwork' in detail and 'Pairing State: paired' in detail and 'iPad (A16)' in detail
    before=inventory('before.txt')
    assert bid not in before and before== (old/'after.txt').read_text()
    dev.unlocked('lock.txt')
    save(ev/'args.json',args)
    try:
        device(ev/'install.log','install app',str(app),'--json-output',str(ev/'install.json'),timeout=185)
        assert bid in inventory('installed.txt').split()
        device(ev/'launch.log','process launch','--json-output',str(ev/'launch.json'),bid,'--',*args,timeout=40)
        pid=read(ev/'launch.json')['result']['process']['processIdentifier']
        time.sleep(14)
        for i in range(6):
            path=ev/('read%d.json'%i)
            dev.pull(ev,'W51/direct.json',path)
            state=read(path)
            assert state['pid']==pid
            if state['status']!='entered': break
            time.sleep(3)
        save(ev/'state.json',state)
        print(pid,state['status'],len(state.get('runs',[])),flush=True)
        dev.pull(ev,'W52C',ev/'result')
        assert state['status']=='order'
    finally:
        if bid in inventory('cleanup-inventory.txt').split():device(ev/'remove.log','uninstall app',bid,timeout=60)
        assert inventory('after.txt')==before
if __name__=='__main__':main()
