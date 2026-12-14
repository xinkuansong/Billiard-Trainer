"""Offline replay of paired GPU and frontend timings, no new renders."""
import sys,json,hashlib
from pathlib import Path
import numpy as np
from pressure import pair_weights,COLUMN,density
from analyze9 import source,read
base=Path(__file__).resolve().parent
def save(name,x):
    (base/(name+'.json')).write_text(json.dumps(x,indent=1,allow_nan=False)+'\n')
def stats(rows,order,ids,extra):
    ratios={};raw={};encode={};drift=[]
    for j,seq in enumerate(order):
        group=[r for r in rows if r['round']==j]
        assert [r['arm'] for r in group]==seq and order[j^1]==seq[::-1]
        assert all(r['index']==i and r['thermal']<2 and len(r['gpu'])==48 and min(r['gpu'])>0 for i,r in enumerate(group))
        avg=[]
        for r in group:
            k=r['arm']
            g=np.array(r['gpu'])[ids]
            avg.append(g.mean())
            raw.setdefault(k,[]).extend(g)
            encode.setdefault(k,[]).extend(np.array(r['encode'])[ids])
        anchors=[i for i,x in enumerate(seq) if x=='W']
        assert len(anchors)==4
        for a,b in zip(anchors,anchors[1:]):
            if b==a+1:drift.append(abs(1-avg[b]/avg[a]))
            for i in range(a+1,b):
                ratios.setdefault(seq[i],[]).append(avg[i]/np.interp(i,[a,b],[avg[a],avg[b]]))
    assert len(order)==12 and len(drift)==12
    limit=max(.05,2*np.median(drift))
    ratios={k:np.array(x) for k,x in ratios.items()}
    strict=max(limit,2*np.median(abs(ratios['L']-1)))
    out=dict(threshold=limit,stress=strict,tests={},noise=drift)
    for name,values in [('gpu',raw),('encode',encode)]:
        out[name]={k:np.percentile(x,[50,95]).tolist() for k,x in values.items()}
    pairs=[(k,'W') for k in ratios]+extra
    ratios['W']=np.ones(12)
    for k,ref in pairs:
        gains=1-ratios[k]/ratios[ref]
        sides=[np.median(gains[j::2]) for j in [0,1]]
        median=np.median(gains)
        wins=int(sum(gains>0))
        minimum=min(np.median(np.delete(gains,[j,j+1])) for j in range(0,12,2))
        out['tests'][k+'-'+ref]=dict(gain=median,order=sides,wins=wins,dropPairMin=minimum,
            signal=bool(median>limit and min(sides)>0),strong=bool(median>strict and min(sides)>0 and minimum>.05),pairs=gains.tolist())
    return out
def timing(job,name,file,low,extra):
    p=source(job)
    x=read(p/'sweep-time.json')
    a=read(p/'images.json')
    frames=np.array(read(base/(file+'.json'))['balls'],'<f4')
    assert x['balls']==hashlib.sha256(frames.tobytes()).hexdigest()
    assert read(p/'sweep-validate.json')['picks']==x['picks']
    assert (p/'W.metal').read_bytes()==(p/'L.metal').read_bytes()==(source('c23ee936d47c4752bb433ab0dfe52555')/'H.metal').read_bytes()
    out=dict(job=job,stream=file,device=x['device'],load=read(p/'cpu.json')[-4:],views=x['views'],picks=x['picks'],
          stability=read(p/'stability.json'),images=a,metrics={})
    assert len(set(x['views']))==(12 if file in ('turn','late','straight') else 24) and len(a)==24 and len(x['drift'])==len(out['stability']['failures'])
    out['selectorDiff']=[i for i,k in enumerate(x['picks']) if x['images']['A'+str(i)]!=x['images'][k+str(i)]]
    out['pressure']=[]
    for i,balls in enumerate(frames):
        xz=balls[balls[:,3]>0,:2].astype(float)
        m,c=pair_weights(xz,COLUMN)
        a0=density(file in ("turn","late","straight") or low==(i<12),xz,i%12)
        t=float(a0@(m/c))
        f=float(a0.sum())
        predicted='W' if t<=1 else ('R' if name!='first' else ('J' if t>2*f else 'M'))
        if file=='late':
            edge=read(base/'late.json')['segments'][i//12]
            assert abs(t-edge['score'][i%12])<1.e-6
            predicted='R' if edge['smooth'][i%12]>2 else 'W'
        if file=='straight':predicted='R' if t-f>1 else 'W'
        assert predicted==x['picks'][i],(i,predicted,x['picks'][i])
        out['pressure'].append(dict(F=f,T=t))
    if file=='late':
        expected=['W' if v['T']<=2 else 'R' for v in out['pressure']]
        out['hard']=expected
        out['hardDiff']=[i for i,k in enumerate(expected) if x['images']['P'+str(i)]!=x['images'][k+str(i)]]
    if file=='straight':
        expected=['R' if v['T']-v['F']>1 else ('M' if v['T']>2 else 'W') for v in out['pressure']]
        out['alternate']=expected
        out['alternateDiff']=[i for i,k in enumerate(expected) if x['images']['P'+str(i)]!=x['images'][k+str(i)]]
    print('picks',''.join(x['picks']),out['selectorDiff'],len(x['drift']))
    for k in a['0']:
        print(k,*(max(v[k][col] or 0 for v in a.values()) for col in ('peak','changed','temp')))
    order=read(p/'orders.json')
    for label,ids in [('first',np.arange(24)),('second',np.arange(24,48)),('all',np.arange(48))]:
        rep=stats(x['rows'],order,ids,extra)
        if name=='second':
            out['excluded']={'K':'Reserved host label drew occluders after cloth. Invalid.'}
            for field in ('gpu','encode'):rep[field].pop('K')
            for key in list(rep['tests']):
                if 'K' in key:del rep['tests'][key]
        out['metrics'][label]=rep
        print(label,'gate',round(rep['threshold']*100,2),round(rep['stress']*100,2),' '.join('%s %.2f%s'%(k,100*v['gain'],'*' if v['strong'] else '+' if v['signal'] else '') for k,v in sorted(rep['tests'].items())))
        print('p95',' '.join('%s %.3f'%(k,v[1]) for k,v in sorted(rep['gpu'].items())))
    for row in a.values():
        for k,v in row.items():
            if name=='second' and k=='K':continue
            assert v.get('coverage',0)==0 and v['peak']<=.001 and (v['temp'] or 0)<=.001
    save(name,out)
def audit():
    p=source('69c0639d8b3940c7ab7d10f46f5ac9cd')
    a=read(p/'checks11.json')
    assert a['base']==a.pop('restore')
    assert read(p/'base-validate.json')['images']==read(p/'restore-validate.json')['images']
    for row in a.values():
        row.pop('K')
        assert all(v['mask']==v['negative']==v['S']['over']==v['E']['over']==0 for v in row.values())
    save('audit',dict(job=p.parent.name,excluded=['K'],poses=a))
if __name__=='__main__':
    audit()
    timing('c86c1904780a4ae3b7eeca96938e1235','first','break',True,[('C','J'),('R','J'),('A','M'),('A','J'),('A','L')])
    timing('932f88ebbcab4e70bd79ddb8241e8e42','second','mixed',False,[('A','L'),('A','J'),('A','R'),('R','J'),('K','R'),('H','R'),('F','R')])
    timing('be7ce7fc67f94b948d1d426e197e3450','continuous','turn',True,[('A','L'),('A','R'),('S','R')])
    timing('aa218682a61e44d1bbf7ecb4af602ba3','edge','late',True,[('A','L'),('A','P'),('A','R'),('P','R')])
    timing('02dcb03c9ef741c9add6a9d121bd8b5d','straight-time','straight',True,[('A','L'),('A','P'),('A','R'),('P','R'),('P','M')])
