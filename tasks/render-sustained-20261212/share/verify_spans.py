from rows import spans, STEP, N
from review import audit, here, np, rows, json, Path
from shadow import transmission
import shutil, os, subprocess, statistics, hashlib
if not __debug__:raise RuntimeError("checks required")
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
for name in ['PLAN.md','review.py','shadow.py','rows.py','verify_spans.py','spans.swift','spans.metal']:
    shutil.copyfile(here/name,ev/name)
keys=[Path(p) for p in audit['inputs'] if p.endswith('/balls.bin')]
states=[rows(p,4) for p in keys]
assert keys[3].parent.name=='rack-overview' and keys[4].parent.name=='scatter-overview'
extra=states[3].copy()
extra[0,2]=.2
extra[1,3]=.5
extra[2,0]=2
extra[3]=0
states.append(extra)
changed=extra.copy()
changed[7]=states[4][7]
states.append(changed)
np.asarray(states,dtype='<f4').tofile(work/'states.f32')
subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'spans.swift','-o',work/'spans'],check=True)
def invoke(mode):
    with (ev/(mode+'.log')).open('w') as log:
        subprocess.run([work/'spans',ev,work,mode],env=dict(os.environ,MTL_DEBUG_LAYER=str(int(mode=='validate'))),stderr=log,check=True)
    log=(ev/(mode+'.log')).read_text().lower()
    assert 'error:' not in log and ('validation enabled' in log)==(mode=='validate')
invoke('validate')
def unpack(u):
    return np.unpackbits(u.copy().view('u1'),axis=-1,bitorder='little').astype(bool)
output=[]
for mode in ('false','true'):
    for si,balls in enumerate(states):
        raw=(work/f'{mode}-{si}.bin').read_bytes()
        buf=np.frombuffer(raw,'<u4').reshape(16,N,N,2,2)
        if si==5: previous=buf
        if si==6:
            assert np.flatnonzero((previous!=buf).any(axis=(1,2,3,4))).tolist()==[7]
        if si<5:
            base=keys[si].parent
            a=rows(base/'samples.bin',12)
            p,n=a[:,:3],a[:,4:7].copy()
            n/=np.linalg.norm(n,axis=1)[:,None]
            y=rows(next(f for f in audit['inputs'] if f.endswith(base.name+'/aa/reference-diagnostic.bin')),16)
            sel=(abs(p[:,1]-.8)<.00002)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.97)&(y[:,3]==1)
            pts=p[sel]
            mask=y[sel,7].astype(int)
            pending=np.zeros((len(pts),64),int)
            black=np.zeros_like(pending,bool)
        mismatches=invalid=candidates=0
        for j,b in enumerate(balls):
            maybe=unpack(buf[j,:,:,:,0])
            dark=unpack(buf[j,:,:,:,1])
            assert not (dark&~maybe).any()
            if not (b[3]==np.float32(.85) and abs(b[2]-.028575)<=1e-7 and abs(b[0])<=1.27 and abs(b[1])<=.635):
                assert maybe.all() and not dark.any()
                invalid+=1
                continue
            for flag,bits in [(False,maybe),(True,dark)]:
                ref=spans(b,flag)[2].transpose(1,2,0)
                mismatches+=int((bits!=ref).sum())
            if si>=5:continue
            active=np.flatnonzero(mask&(1<<j))
            if not len(active):continue
            x,z,h,w=b
            truth=transmission(pts[active],np.array([x,.8+h,z]),w)
            col,row=np.floor((pts[active][:,[0,2]]-[x,z])/STEP+N/2).astype(int).T
            assert min(col.min(),row.min())>=0 and max(col.max(),row.max())<N
            outer,inner=maybe[row,col],dark[row,col]
            assert not ((~outer&(truth!=1))|(inner&(truth!=0))).any()
            candidates+=truth.size
            pending[active]+=outer&~inner
            black[active]|=inner
        output.append(dict(fast=mode=='true',state=si,sha=hashlib.sha256(raw).hexdigest(),
                           classificationBitDifferences=mismatches,invalid=invalid,
                           ballRays=candidates,uncertain=int(pending[~black].sum()) if si<5 else None))
        print(mode,si,'different bits',mismatches,'tested rays',candidates,flush=True)
(ev/'classification.json').write_text(json.dumps(output,indent=2))
invoke('time')
time=json.loads((ev/'time.json').read_bytes())
for count in (1,16):
    ms=[r['ms'] for r in time['msPerCommand'] if r['slots']==count and r['thermal']<2]
    assert len(ms)==16 and min(ms)>0
    print(count,'slots',statistics.median(ms),'ms median',max(ms),'ms max')
