"""Inspect only the six W68 observations outside the old marker and W73's _5 witness."""
import zlib
from gates import *
def prior(job):
    x=json.loads(sealed('ResponseProbe.bin',job))
    s=json.loads(sealed('summary21.json',job))
    h=json.loads(sealed('Lamps/result.json',job))['hashes']
    out=[]
    for i,v in s['images'].items():
        if not v['changedOutside']:continue
        def image(t):
            k=t+'-'+i
            b=zlib.decompress(sealed('Lamps/'+k+'.deflate',job),-15)
            assert digest(b)==h[k]
            return np.frombuffer(b,'u1').reshape(2360,1640,4)
        a,b,m=map(image,'ABM')
        y,x0=np.where((a!=b).any(2))
        count=0
        for j,k in zip(y,x0):
            blue,g,r0,_=map(int,m[j,k])
            if max(min(blue,r0)-g,g-max(blue,r0))>64 and abs(m[j,k,:3].astype(int)-a[j,k,:3]).max()>32:continue
            count+=1
            box=np.s_[j-1:j+2,k-1:k+2,:]
            out.append(dict(frame=i,x=int(k),y=int(j),bgra={t:data[j,k].tolist() for t,data in zip('ABM',(a,b,m))},
                        markerEqualsB3x3=bool(np.array_equal(m[box],b[box]))))
        assert count==v['changedOutside']
    return out

def main():
    d=read(here/'points.json')
    f=read(root/'third/images/frozen.json')
    m=matrix(f['eye']);b=bits(f['slots']).reshape(-1,4)
    case=d['third']['points'][2]
    assert (case['x'],case['y'])==(1589,1239)
    out={}
    for j in [1,3,5,8]:
        sub=[]
        for x in range(-j,j+1):
            for y in range(-j,j+1):
                ray=m[:3,:3]@np.array([1589+.5+x-820,1180-1239-.5-y,-d['third']['focalPx']])
                p=m[:3,3]+ray*(.8-m[1,3])/ray[1]
                sub.append([evaluate(p,b)[-1],shadow(p,b,8)])
        limit=np.max(sub,axis=0)*1000
        out[j]=dict(count=len(sub),maxConeMM=limit[0],maxFilterMM=limit[1])
    sources=json.loads(sealed('ResponseProbe.bin','1efc32fbb17f49d9aac2a8a581c5ab4b'))['shaders']
    a=sources['N'];b=sources['B']
    i=a.index('for(int panel=0;panel<2;++panel) {\n // 64 samples')
    j=a.index('// v64ClothNap',i)
    assert b.count('else {\n'+a[i:j]+'}\n'+a[j:])==1
    assert b.startswith(a.split('#pragma body')[0]) and a.split('#pragma body')[1][:i-a.index('#pragma body')-len('#pragma body')] in b
    report=dict(w73square=out,sameFallbackSHA=digest(a[i:j].encode()),sameTailSHA=digest(a[j:].encode()),
           roll=prior('1efc32fbb17f49d9aac2a8a581c5ab4b'),turn=prior('ef5443c79c4d408ea5dc80deb8044415'))
    (here/'extra.json').write_text(json.dumps(report,indent=2)+'\n')
    print([(v['frame'],v['x'],v['y'],v['bgra'],v['markerEqualsB3x3']) for k in ('roll','turn') for v in report[k]])
if __name__=='__main__':main()
