from pathlib import Path
import sys
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'workload'))
from report12 import read,source,np,json,stats,hashlib
def report(job,name,extra):
    p=source(job)
    x=read(p/'sweep-time.json')
    images=read(p/'images.json')
    assert (p/'W.metal').read_bytes()==(p/'L.metal').read_bytes()==(source('c23ee936d47c4752bb433ab0dfe52555')/'H.metal').read_bytes()
    assert hashlib.sha256((p/'frames.bin').read_bytes()).hexdigest()==x['balls']
    assert len(images)==24 and len(set(x['views']))==12 and x['views'][:12]==x['views'][12:]
    assert x['picks']==read(p/'sweep-validate.json')['picks']
    assert 'error:' not in (p/'validate.log').read_text().lower()
    out=dict(job=job,device=x['device'],input=x['balls'],drift=read(p/'stability.json'),rows=x['picks'],images=images,metrics={},load=read(p/'cpu.json')[-4:])
    print(name,out['load'][-1],len(x['drift']))
    for k in images['0']:
        print(k,*[max(r[k][v] or 0 for r in images.values()) for v in ['peak','temp','coverage','changed']])
    order=read(p/'orders.json')
    for key,ids in [('early',np.arange(24)),('late',np.arange(24,48)),('all',np.arange(48))]:
        t=stats(x['rows'],order,ids,extra)
        out['metrics'][key]=t
        print(key,round(t['stress']*100,2),' '.join('%s %.2f%s'%(k,100*v['gain'],'*' if v['strong'] else '+' if v['signal'] else '') for k,v in sorted(t['tests'].items())))
        print('p95',' '.join('%s %.3f'%(k,v[1]) for k,v in sorted(t['gpu'].items())))
    (here/(name+'.json')).write_text(json.dumps(out,allow_nan=False,indent=1)+'\n')
if __name__=='__main__':
    report('fc4d9e59b9114b3593dfeb3023dd525f','stripes',[('F','C'),('F','L'),('U','L')])
    report('daaee79478ad4bf89a1ced6c9cc95b36','moments',[('B','R'),('O','R'),('B','O'),('R','L')])
    p=source('ef41a426036344e2b210171fa7bf1132')
    v=read(p/'raw13.json')
    assert v.pop('restore')==v['rows0']
    assert read(p/'restore-validate.json')['images']==read(p/'rows0-validate.json')['images']
    assert len(v)==36
    for k in ['B','O']:
        data=[x[k] for x in v.values()]
        print(k,sum(r['accepted'] for r in data),sum(r['negative'] for r in data),sum(r['over'] for r in data),*(max(r[m] for r in data) for m in ['peakE','peakS','hitS']))
    print('audit',sum(r['full'] for r in v.values()),max(r['maxStrip'] for r in v.values()),max(r['maxGrid'] for r in v.values()))
    for start in (0,12):
        u=[v['rows'+str(i)] for i in range(start,start+12)]
        print('rows',start,*(sum(i[k] for i in u)/sum(i['full'] for i in u) for k in ['stripe','grid','near']))
    (here/'audit.json').write_text(json.dumps(dict(job=p.parent.name,restore=True,states=v),indent=1,allow_nan=False)+'\n')
