"""Post-hoc only. Compare an analytic rail visibility estimate with resolved markers."""
from report12 import root,read,save,source,np,hashlib
from benefit import HALF,BED,density,quadrature
from projection10 import camera
def horizon(x,i,low):
    a=(i-5.5)*.033
    c,s=np.cos(a),np.sin(a)
    eye=np.array([-1.72,.909,-.31]) if low else camera[3,:3].astype(float)
    origin=np.array([eye[0]*c+eye[2]*s,-eye[0]*s+eye[2]*c])
    q=(1.02*x[:,None]+np.array([[-1,-1],[-1,1],[1,-1],[1,1]])*HALF/np.sqrt(3)).reshape(-1,2)
    w=density(low,q,i)*(abs(q)<BED).all(1)*HALF.prod()
    radius=.028575+.05715/(2.2-.05715)*(np.linalg.norm(x,axis=1)+3.093134633)
    m=(((q[:,None]-x)**2).sum(2)<radius**2).sum(1)
    n=(abs(q[:,None]-1.02*x)<HALF).all(2).sum(1)
    gain=w*(m/n-.38)
    assert abs(gain.sum()-quadrature(x,i,low,2)['score'])<1e-9
    # Ignore pockets and chamfers. Estimates only, never cull a light.
    cut=q+(origin-q)*(.036594/(eye[1]-.8))
    clear=(abs(cut)<BED).all(1)
    return dict(raw=gain.sum(),cap=np.minimum(gain.reshape(-1,4).sum(1),.005).sum(),
                visible=gain@clear,blockedWeight=gain@(~clear))
def splice(rows,phase,choose):
    # GPU anchor interpolation at each tick, no selector/pipeline switch cost.
    gains=[]
    for j in range(12):
        line=[v for v in rows if v['round']==j]
        t=next(v['index'] for v in line if v['arm']=='R')
        w=[v['index'] for v in line if v['arm']=='W']
        a=max(i for i in w if i<t);b=min(i for i in w if i>t)
        g=lambda i:np.array(line[i]['gpu'])[phase*24:phase*24+24]
        base=(g(a)*(b-t)+g(b)*(t-a))/(b-a)
        gains.append((base-g(t))@np.r_[choose,choose[::-1]]/base.sum())
    return np.median(gains)
def main():
    p=source('e5953c69eeca42a38253d93a8b800e13')
    a=read(p/'work.json')
    assert a.pop('restore')==a['entry0']
    assert read(p/'restore-validate.json')['images']==read(p/'entry0-validate.json')['images']
    old=read(root/'observed.json')['poses']
    assert (p/'I.metal').read_bytes()==(source(read(root/'observed.json')['job'])/'I.metal').read_bytes()
    frames=[];groups={}
    for tag,run in [('entry','first'),('rolling','second'),('window','third'),('break',None),('mixed',None),('turn',None),('late',None),('straight',None)]:
        balls=read((root if run else root.parent/'adaptive')/(tag+'.json'))['balls']
        if run:
            frames.extend(balls)
            archive=read(root/(run+'.json'))
            job=source(archive['job'])
            assert 'Array(0..<12)+Array((0..<12).reversed())+Array(12..<24)+Array((12..<24).reversed())' in (job/'main.swift').read_text()
            rows=read(job/'sweep-time.json')['rows']
        for phase in [0,1]:
            low=bool(run) or tag in ('turn','late','straight') or (tag=='break')==(phase==0)
            values=[]
            for i in (range(12) if run else [0,5,10]):
                k=12*phase+i
                b=np.array(balls[k])
                obs=(a if run else old)[tag+str(k)]
                values.append(dict(**horizon(b[b[:,3]>0,:2],i,low),resolved=obs['slots']/(2360*1640*64),lights=obs['lights']))
            mean={k:np.mean([v[k] for v in values]) for k in values[0]}
            bits={k:np.array([v[k] for v in values])>=(.025 if k=='cap' else .03) for k in ('raw','cap','visible','resolved')}
            out=dict(mean=mean,states=values,choices={k:''.join('R' if b else 'W' for b in x) for k,x in bits.items()})
            if run:
                assert out['choices']['raw']==''.join(archive['picks'][phase*12:phase*12+12])
                out['splice']={k:splice(rows,phase,v) for k,v in bits.items()}
                assert abs(splice(rows,phase,np.ones(12))-archive['metrics'][['early','late'][phase]]['tests']['R-W']['gain'])<1e-9
            groups[tag+str(phase)]=out
            print(tag,phase,*(round(mean[k]*100,3) for k in ('raw','cap','visible','resolved')),round(mean['lights']/1e6,2),*(int(sum(v)) for v in bits.values()),*[round(v*100,2) for v in out.get('splice',{}).values()])
    assert (p/'frames.bin').read_bytes()==np.array(frames+[frames[0]],'<f4').tobytes()
    errors={}
    for title,subset in [('new',list(groups.values())[:6]),('old',list(groups.values())[6:])]:
        allrows=[v for r in subset for v in r['states']]
        errors[title]={k:np.mean([abs(v[k]-v['resolved']) for v in allrows]) for k in ('raw','visible')}
    print(errors)
    save('horizon',dict(job=p.parent.name,resolved=a,meanAbsoluteError=errors,groups=groups))
if __name__=='__main__':main()

def sight():
    p=source('aedf69c0bc9d4b85ad6ec2d2b4bd9279')
    a=read(p/'work.json')
    assert a.pop('restore')==a['sight0']
    assert read(p/'restore-validate.json')['images']==read(p/'sight0-validate.json')['images']
    assert (p/'I.metal').read_bytes()==(source(read(root/'observed.json')['job'])/'I.metal').read_bytes()
    g=read(root/'sight.json')
    y=g['balls']
    assert (p/'frames.bin').read_bytes()==np.array(y+y[:1],'<f4').tobytes()
    out=dict(job=p.parent.name,poses=a,groups=[])
    for j,seg in enumerate(g['segments']):
        markers=[a['sight'+str(i+12*j)] for i in range(12)]
        vals=[v['slots']/(2360*1640*64) for v in markers]
        s=seg['measures']
        group=dict(raw=np.mean([r['raw'] for r in s]),visible=np.mean([r['visible'] for r in s]),
                   resolved=np.mean(vals),slotRange=[min(vals),max(vals)],
                   slots=np.mean([v['slots'] for v in markers]),lights=np.mean([v['lights'] for v in markers]))
        print(group)
        out['groups'].append(group)
    save('sight-count',out)
if __name__=='__main__':sight()
