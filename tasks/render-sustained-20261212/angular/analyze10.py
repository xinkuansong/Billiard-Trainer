from pathlib import Path
import json,sys,numpy as np
root=Path(__file__).resolve().parent
sys.path.insert(0,str(root.parent/'factor'))
from analyze9 import source,read
def save(k,x):(root/(k+'.json')).write_text(json.dumps(x,indent=1,allow_nan=False)+'\n')
def timing(job,title):
    p=source(job)
    n=len(read(p/'orders.json')[0])
    s=(root.parent/'moments/timing.py').read_text().split('if __name__')[0]
    s=s[:s.index("+[(a,'P2')")]+s[s.index(':\n        gain='):]
    env={}
    exec(s.replace("len(seq)==11","len(seq)=="+str(n)).replace('ids[-1]==10','ids[-1]=='+str(n-1)),env)
    out=dict(job=job,poses={},load=read(p/'cpu.json')[-4:],busy=(p/'busy.txt').exists())
    old=source('c23ee936d47c4752bb433ab0dfe52555')
    assert (old/'H.metal').read_bytes()==(p/'W.metal').read_bytes()
    assert read(old/'proxy.json')==read(p/'proxy.json')
    for pose,im in read(p/'images.json').items():
        t=env['measure'](p,pose)
        img=read(p/(pose+'-time.json'))['images']
        hashes=read(old/(pose+'-time.json'))['images']
        out['poses'][pose]=dict(t=t,im=im,same=img['W']==hashes['H'])
        print(pose,round(t['threshold']*100,2),t['thermal'],img['W']==hashes['H'], ' '.join(f"{k}:{v['median']*100:.2f}"+('+' if v['signal'] else '') for k,v in sorted(t['tests'].items())))
        print([(k,v['changed'],round(v['peak']*1e6)) for k,v in im.items()])
        if 'M' in img:print('equal AM',img['A']==img['M'])
    save(title,out)
if __name__=='__main__':
    timing('ad3dfe179402471ba7f9a5276d296b15','time')
    check=source('60dd8fdd57774ff1a02561f2ed72ddbd')
    audit=read(check/'audit.json')
    assert audit['base']==audit.pop('restore')
    save('audit',dict(job=check.parent.name,poses=audit))
    src=source('ad3dfe179402471ba7f9a5276d296b15')
    for pose in read(root/'time.json')['poses']:
        img=read(src/(pose+'-time.json'))['images']
        assert img['A']==img['M']
        assert read(src/(pose+'-covered.json'))['W']==read(source('c23ee936d47c4752bb433ab0dfe52555')/(pose+'-covered.json'))['H']
    for k in audit['base']:
        rows=[x[k] for x in audit.values()]
        assert all(x['miss']==x['negative']==x['S']['over']==x['E']['over']==0 for x in rows)
        print(k,'miss',sum(x['miss'] for x in rows),'negative',sum(x['negative'] for x in rows),
            *(max(x[c]['peak'] for x in rows) for c in ['E','S']))
    end=source('49a47a6922da458394cb6823790c2702')
    validate=read(end/'confirm.json')
    assert validate['base']==validate.pop('restore')
    assert all(x['miss']==x['negative']==x['S']['over']==x['E']['over']==0 for pose in validate.values() for x in pose.values())
    save('confirm',dict(job=end.parent.name,poses=validate))
    last=source('3a64621247574385bbd1eb0a3fe25ddf')
    slots=read(last/'slots.json')
    assert slots['base']==slots.pop('restore')
    save('slots',dict(job=last.parent.name,poses=slots))
    assert all(x['miss']==x['negative']==x['S']['over']==x['E']['over']==0 for pose in slots.values() for x in pose.values())
    if len(sys.argv)<2:sys.exit()
    for ix,job in enumerate(sys.argv[1:]):
        p=source(job)
        run=read(p/'sweep-time.json')
        assert len(set(run['views']))==(12 if ix>=2 else 24)
        check=read(p/'images.json')
        assert len(check)==24
        assert all(z['peak']<=.001 and (z['temp'] or 0)<=.001 for row in check.values() for z in row.values())
        if ix==1:
            first=source(sys.argv[1])
            old=read(first/'sweep-time.json')
            assert old['views']==run['views'] and old['balls']!=run['balls']
            assert (first/'P.metal').read_bytes()==(p/'P.metal').read_bytes()
        assert (p/'W.metal').read_bytes()==(p/'L.metal').read_bytes()
        for k in (['W'] if ix==4 else ['W','M'] if ix else ['W','M','Q']):
            assert (src/(k+'.metal')).read_bytes()==(p/(k+'.metal')).read_bytes()
        order=read(p/'orders.json')
        for row in run['rows']:
            assert len(row['gpu'])==48 and min(row['gpu'])>0
        report=dict(job=p.parent.name,load=read(p/'cpu.json')[-4:],stability=read(p/'stability.json'),images=check,metrics={})
        assert len(run['drift'])==len(report['stability']['failures'])
        n=len(order[0])
        report['duplicate_pixels']={k:z['L']['changed'] for k,z in check.items() if z['L']['changed']}
        report['same_as_duplicate']=all(z['sha']==run['images']['L'] for z in report['stability']['failures'])
        if ix==4:
            boundary=read(source(sys.argv[4])/'sweep-time.json')
            assert run['views']==boundary['views'] and run['balls']==boundary['balls']
            report['UJ_diff']=[i for i in range(24) if run['images']['U'+str(i)]!=run['images']['J'+str(i)]]
        elif ix>=2:
            assert run['views'][:12]==run['views'][12:]==read(source(sys.argv[1])/'sweep-time.json')['views'][:12]
            report['selector_diff']=[i for i in range(24) if run['images']['T'+str(i)]!=run['images'][('M' if (i<12 if ix==2 else i%12<6) else 'W')+str(i)]]
            report['encode']={k:np.percentile([x for row in run['rows'] if row['arm']==k for x in row['encode']],[50,95]).tolist() for k in 'WMTL'}
        else:report['MP_diff']=[i for i in range(24) if run['images']['M'+str(i)]!=run['images']['P'+str(i)]]
        names=[('low','moving'),('low16','normal5'),('near','far'),('open','tight'),('open','tight')][ix]
        groups={name:list(range(24*j,24*j+24)) for j,name in enumerate(names)}
        if ix==3:
            for name,ids in list(groups.items()):
                groups[name+'-M']=ids[:6]+ids[-6:]
                groups[name+'-W']=ids[6:18]
        for name,ids in groups.items():
            s=(root.parent/'moments/timing.py').read_text().split('if __name__')[0]
            s=s[:s.index("+[(a,'P2')")]+s[s.index(':\n        gain='):]
            s=s.replace("len(seq)==11","len(seq)=="+str(n)).replace('ids[-1]==10','ids[-1]=='+str(n-1)).replace("len(q['gpu'])==10","len(q['gpu'])=="+str(len(ids)))
            env={}
            if ix>=2:s=s.replace("len(ages)==12","len(ages)==24")
            exec(s,env)
            subset=dict(rows=[dict(r,gpu=[r['gpu'][j] for j in ids]) for r in run['rows']])
            env['read']=lambda f:order if f.name=='orders.json' else subset
            t=report['metrics'][name]=env['measure'](p,'sweep')
            print(name,'thermal',t['thermal'],'threshold',round(t['threshold']*100,2))
            for k,m in sorted(t['tests'].items()):
                print(k,round(m['median']*100,2),m['signal'],m['faster'],[round(a*100,2) for a in m['sides']], [round(a,4) for a in t['times'][k[0]]])
            print('W',t['times']['W'])
        print('stability',report['stability']['exact'],len(run['drift']))
        save(['motion','cross','holdout','boundary','incidence'][ix],report)
