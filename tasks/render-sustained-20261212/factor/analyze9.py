from pathlib import Path
import numpy as np, json, sys, hashlib
p=Path(__file__).resolve().parent
sys.path.insert(0,str(p.parent/'reduced'))
from report import read,source
def save(name,obj):
    (p/(name+'.json')).write_text(json.dumps(obj,indent=1,allow_nan=False)+'\n')
def timing(job,out,extra):
    r=source(job)
    seq=read(r/'orders.json')
    n=len(seq[0])
    src=(p.parent/'moments/timing.py').read_text().split("if __name__")[0]
    src=src[:src.index("+[(a,'P2')")]+'+extra'+src[src.index(':\n        gain='):]
    env=dict(extra=extra)
    exec(src.replace('len(seq)==11','len(seq)=='+str(n)).replace('ids[-1]==10','ids[-1]=='+str(n-1)),env)
    result=dict(job=job,busy=(r/'busy.txt').exists(),load=read(r/'cpu.json')[-4:],poses={})
    print(out,result['busy'])
    images=read(r/'images.json')
    if out=='timing':
        images=read(p/'initial.json')
        result['failure']=images.pop('failure')
    for k,diff in images.items():
        if k=="base" and out=="resume":continue
        row=read(r/(k+'-time.json'))
        t=env['measure'](r,k)
        result['poses'][k]=dict(stats=t,images=diff)
        print(k,round(t['base'],3),round(100*t['threshold'],2),t['thermal'],' '.join(f"{name}={s['median']*100:.2f}"+('+' if s['signal'] else '') for name,s in sorted(t['tests'].items())))
        print('   p95',*(a+':'+str(round(s[1],3)) for a,s in sorted(t['times'].items())),'peak',max(d['peak'] for d in diff.values()))
        if out in ('timing','resume'):
            assert row['images']['W']==read(Path('output/local-test-runs/26bcdc669ce643e8a725697ff85b1fec/evidence')/(k+'-time.json'))['images']['Y']
    save(out,result)
if __name__=='__main__':
    save('geometry',dict(job='f2025482c6d0468f94606321e285454f',data=read(source('f2025482c6d0468f94606321e285454f')/'geometry.json')))
    timing('7b0f0f6c853746a0a2f7497fce5b0684','timing',[('B','F'),('R','H')])
    timing('9356988d27094055b264300f80d3f467','resume',[('B','F'),('R','H')])
    if len(sys.argv)>1 and sys.argv[1]!="-":
        r=source(sys.argv[1])
        d=read(r/'checks.json')
        assert d['base']==d.pop('restore')
        for k in d['base']:
            print(k,*[(n,round(1e6*max(v[k][n]['peak'] for v in d.values()),3),sum(v[k][n]['over'] for v in d.values())) for n in ['E','S']])
        save('checks',dict(job=sys.argv[1],poses=d))
    if len(sys.argv)>2:
        timing(sys.argv[2],'visible',[('B','F'),('R','H')])
        r=source(sys.argv[2])
        d=read(p/'visible.json')['poses']
        for k,v in d.items():
            v['samples']=read(r/(k+'-covered.json'))
            print(k,'samples',[(a,v['samples'][a][-1]) for a in 'WVK'],'K differences',v['images']['K']['changed'])
        save('samples',{k:v['samples'] for k,v in d.items()})
    if len(sys.argv)>3:
        r=source(sys.argv[3])
        for k in 'WHR':
            assert (source(sys.argv[2])/(k+'.metal')).read_bytes()==(r/(k+'.metal')).read_bytes()
        raw=read(r/'sweep-time.json')
        assert len(set(raw['views']))==12
        m=(p.parent/'moments/timing.py').read_text().split('if __name__')[0]
        m=m[:m.index("+[(a,'P2')")]+m[m.index(':\n        gain='):]
        env={}
        exec(m.replace('len(seq)==11','len(seq)==7').replace('ids[-1]==10','ids[-1]==6').replace("len(q['gpu'])==10","len(q['gpu'])==24"),env)
        t=env['measure'](r,'sweep')
        im=read(r/'images.json')
        assert (r/'Q.metal').read_bytes()==(r/'W.metal').read_bytes()
        stability=read(r/'stability.json')
        assert len(stability['failures'])==len(raw['drift'])
        save('sweep',dict(job=sys.argv[3],stats=t,images=im,load=read(r/'cpu.json')[-4:],stability=stability))
        print('sweep',t['times'],t['threshold'],t['thermal'])
        for k in 'HRQ':
            info=t['tests'][k+'-W']
            print(k,info['median'],info['sides'],info['signal'],[max(z[k][a] or 0 for z in im.values()) for a in ['changed','peak','temp']])
        a=t['tests']
        pair=1-(1-np.asarray(a['H-W']['pairs']))/(1-np.asarray(a['Q-W']['pairs']))
        print('H/Q normalized median',float(np.median(pair)))
        first=source('cef89c688f9242858bda58717286141e')
        def drift(p1,p2):
            v,w=[np.fromfile(u,'<f2').reshape(-1,4).astype('f') for u in [p1,p2]]
            z=abs(v-w)
            return dict(pixels=int((z.max(axis=1)>0).sum()),peak=float(z.max()),alpha=float(z[:,3].max()))
        failed=drift(first/'original-sweep-W.rgba',first/'drift-sweep-W.rgba')
        assert failed['pixels']==16 and failed['alpha']==0
        for record in stability['failures'][:2]:
            name=record['file']
            z=drift(r/name,r/(name.split('-')[1]+'0.rgba'))
            assert all(record[k]==v for k,v in z.items())
        first=source('7b0f0f6c853746a0a2f7497fce5b0684');second=source('9356988d27094055b264300f80d3f467')
        assert read(first/'orders.json')==read(second/'orders.json')
        for k in ['W','A','B','F','C','H','R','U','scaled']:
            assert (first/(k+'.metal')).read_bytes()==(second/(k+'.metal')).read_bytes()
        d=drift(first/'original-low-B.rgba',first/'drift-low-B.rgba')
        assert d['pixels']==15 and d['peak']==read(p/'initial.json')['failure']['peak']
        save('drift',dict(first=failed,low=d,relativeHQ=float(np.median(pair))))
