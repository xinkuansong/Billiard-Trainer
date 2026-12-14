from inputs12 import root12 as root,quadrature,np,json
from report11 import stats,source,read,hashlib
def save(name,data):
    (root/(name+'.json')).write_text(json.dumps(data,indent=1,allow_nan=False)+'\n')
def counters(job):
    p=source(job)
    a=read(p/'work.json')
    assert a.pop('restore')==a['break0']
    assert read(p/'restore-validate.json')['images']==read(p/'break0-validate.json')['images']
    out=dict(job=job,poses=a,groups={})
    for tag in ('break','mixed','turn','late','straight'):
        frames=read(root.parent/'adaptive'/(tag+'.json'))['balls']
        for j in [0,1]:
            indices=[i+12*j for i in [0,5,10]]
            rows=[a[tag+str(i)] for i in indices]
            low=tag in ('turn','late','straight') or (tag=='break')==(j==0)
            q=[]
            for i in indices:
                b=np.array(frames[i]);q.append(quadrature(b[b[:,3]>0,:2],i%12,low,2)['score'])
            slots=np.mean([r['slots'] for r in rows])
            classes=np.mean([np.array(r['classes']).reshape(2,8).sum(0) for r in rows],0)
            out['groups'][tag+str(j)]=dict(slotFraction=slots/(2360*1640*64),estimate=np.mean(q),
                    slots=slots,lights=np.mean([r['lights'] for r in rows]),classes=classes.tolist())
    save('observed',out)
def report(job,name,stream,excluded=(),extra=()):
    p=source(job)
    x=read(p/'sweep-time.json')
    a=read(p/'images.json')
    g=read(root/(stream+'.json'))
    frames=np.array(g['balls'],'<f4')
    assert hashlib.sha256(frames.tobytes()).hexdigest()==x['balls']
    assert read(p/'sweep-validate.json')['picks']==x['picks']
    assert (p/'W.metal').read_bytes()==(p/'L.metal').read_bytes()==(source('c23ee936d47c4752bb433ab0dfe52555')/'H.metal').read_bytes()
    assert (p/'R.metal').read_bytes()==(source('c86c1904780a4ae3b7eeca96938e1235')/'R.metal').read_bytes()
    assert len(a)==24 and x['views'][:12]==x['views'][12:] and len(set(x['views']))==12
    out=dict(job=job,input=stream,load=read(p/'cpu.json')[-4:],picks=x['picks'],diagnostics=list(excluded),
             images=a,stability=read(p/'stability.json'),metrics={})
    assert len(x['drift'])==len(out['stability']['failures'])
    for arm,k,t in [('A','score',.03),('P','capped',.025)]:
        if arm not in a['0']:continue
        if stream=='sight':k='visible' if arm=='A' else 'cap'
        choices=['R' if m[k]>=t else 'W' for seg in g['segments'] for m in seg['measures']]
        if arm=='A' or name=='cap':assert choices==x['picks']
        if arm=='P' and name=='third':
            assert all(x['images']['P'+str(i)]==x['images']['A'+str(i)] for i in range(24))
            out['invalidP']='P used false and duplicated A. Exclude it. See cap.json for the valid experiment.'
        out[arm+'Diff']=[i for i,r in enumerate(choices) if x['images'][r+str(i)]!=x['images'][arm+str(i)]]
        print(arm,''.join(choices),out[arm+'Diff'])
    print(name,out['load'][-1],len(x['drift']))
    for k in a['0']:
        print(k,*[max(r[k][v] or 0 for r in a.values()) for v in ['peak','temp','coverage']])
    order=read(p/'orders.json')
    for key,ids in [('early',np.arange(24)),('late',np.arange(24,48)),('all',np.arange(48))]:
        s=stats(x['rows'],order,ids,list(extra)+([('A','L'),('A','R')] if 'A' in a['0'] else []))
        if name=='third':
            for k in ['gpu','encode']:del s[k]['P']
            s['tests'].pop('P-W')
        out['metrics'][key]=s
        print(key,round(s['threshold']*100,2),round(s['stress']*100,2),' '.join('%s %.2f%s'%(k,100*v['gain'],'*' if v['strong'] else '+' if v['signal'] else '') for k,v in sorted(s['tests'].items())))
        print('p95',' '.join('%s %.3f'%(k,v[1]) for k,v in sorted(s['gpu'].items())))
    save(name,out)
if __name__=='__main__':
    counters('42f02caf319e40949e31f007cf8f4274')
    report('db6e83c00dce4c7c95481ca52ab9f8a9','first','entry','OIY')
    report('38857fcceec84c40b7a9d6bd71be2bb2','second','rolling','X',[('H','Q')])
    p=source('3ebc61a1bfec46f384ff03c7dc713f03')
    a=read(p/'audit12.json')
    assert a.pop('restore')==a['entry0']
    assert read(p/'restore-validate.json')['images']==read(p/'entry0-validate.json')['images']
    save('audit',dict(job=p.parent.name,poses=a,restore=True))
    for k in 'BH':
        rows=[v[k] for v in a.values()]
        print(k,len(rows),sum(r['negative'] for r in rows),sum(r['accepted'] for r in rows))
        for m in 'ES':
            print(m,max(r[m]['allPeak'] for r in rows),max(r[m]['hitPeak'] for r in rows),sum(r[m]['over'] for r in rows))
    report('f5b1edb095b4483a8f3b060cc26127e0','third','window','P')
    report('5895243d067a4cd785a80c3b472bec07','cap','window',extra=[('P','L'),('P','R')])
    report('e34301009c6e424b8ef118d1cd3cc8b5','rail','sight',extra=[('P','L'),('P','R'),('A','P')])
