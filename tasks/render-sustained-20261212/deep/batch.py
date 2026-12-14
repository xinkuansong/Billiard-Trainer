"""Rescale only short-command timing. Reuse validated source and full selection."""
from inputs import *
import os,shutil,subprocess
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
for f in ['batch.py','inputs.py','block.py','rate.swift','PLAN.md']:
    shutil.copyfile(here/f,ev/f)
driver=(here/'rate.swift').read_text()
driver=driver.replace('let test=CommandLine.arguments[3]=="validate"','let test=false\nlet reps=Int(CommandLine.arguments[3])!')
driver=driver.replace('let orders=test ? ["012"]:','let orders=').replace('for (idx,order) in orders.enumerated(){','for (idx,order) in (orders+orders).enumerated(){')
driver=driver.replace('        e.dispatchThreads','        for _ in 0..<reps { e.dispatchThreads').replace('        e.endEncoding()','        }\n        e.endEncoding()')
# First triplet warms pipelines and becomes the intra-run reference.
driver=driver.replace('if test {try buf.write','if idx==0 {try buf.write')
(ev/'batch.swift').write_text(driver)
subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'batch.swift','-o',work/'run'],check=True)
result={}
for key,reps,old in [('rate',64,'0ae27dde1652410ebe47c03127a68b98'),('screen',12,'dc2b101b32fa49f3b44b2b135f406898')]:
    original=Path('output/local-test-runs')/old/'evidence'
    folder=ev/key
    folder.mkdir()
    for f in [key+'.py','inputs.py','block.py','rate.swift',key+'.metal']:
        assert (here/f).read_bytes()==(original/f).read_bytes()
    shutil.copyfile(here/(key+'.metal'),folder/'rate.metal')
    setup=(here/(key+'.py')).read_text()
    scope={'__file__':str(here/(key+'.py')),'ev':folder,'work':work}
    exec('from inputs import *\n'+setup[setup.index('module='):setup.index('subprocess.run')],scope)
    if key=='rate':
        prior=Path('output/local-test-runs/7be02ea5c5244ab28198073fb6db63c6')
        log=json.loads((prior/'run.json').read_bytes())
        assert log['exit_code']==1
        for f in ['batch.swift','rate/timing.json','rate/rate.metal']:
            b=(prior/'evidence'/f).read_bytes()
            assert hashlib.sha256(b).hexdigest()==log['evidence_sha256'][f]
            if f.endswith('timing.json'):(ev/f).write_bytes(b)
            else:assert b==(ev/f).read_bytes()
    else:
        subprocess.run([work/'run' ,folder,work,str(reps)],env=dict(os.environ,MTL_DEBUG_LAYER='0'),check=True)
        ref=scope['ref']
        proxy=abs(abs(np.fromfile(work/'2.bin','<f4')[:len(ref)])-ref)*scope['factor']
        assert proxy.max()==json.loads((original/'result.json').read_bytes())['2']['maximum']
    rows=json.loads((folder/'timing.json').read_bytes())
    assert [r["i"] for r in rows]==[i for i in range(1,32) for _ in range(3)] and max(r['thermal'] for r in rows)<2
    groups=[[r for r in rows if r['i']==j] for j in range(32) if j%16]
    control=[];pairs=[];before=[]
    for g in groups:
        seq=[r['method'] for r in g]
        if seq==[0,0,0]:
            control.append(100*(1-g[2]['ms']/g[0]['ms']))
        else:
            assert sorted(seq)==[0,1,2]
            before.append(seq.index(0)<seq.index(2))
            pairs.append([g[seq.index(i)]['ms']/reps for i in range(3)])
    assert len(control)==6 and len(pairs)==24
    p=np.array(pairs);delta=100*(1-p/p[:,:1])
    limit=max(5,2*np.median(abs(np.array(control))))
    sides=[float(np.median(delta[np.array(before)==b,2])) for b in [True,False]]
    gain=float(np.median(delta[:,2]))
    result[key]=dict(repetitions=reps,ms=np.median(p,axis=0).tolist(),saved=np.median(delta,axis=0).tolist(),wins=(delta>0).sum(0).tolist(),control=control,limit=limit,orders=sides,signal=bool(abs(gain)>limit and min(np.array(sides)*gain)>0))
    print(key,result[key],flush=True)
(ev/'result.json').write_text(json.dumps(result,indent=2))
