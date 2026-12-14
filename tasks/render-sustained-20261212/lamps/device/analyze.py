"""Analyze the captured, losslessly compressed BGRA8. Standard Python, ffmpeg for PNG exports."""
from pathlib import Path
import json,sys,zlib,hashlib,statistics,math,subprocess

folder=Path(sys.argv[1])
out=Path(sys.argv[2])
out.mkdir(parents=True,exist_ok=True)
median=statistics.median
def read(name):return json.loads((folder/(name+'.json')).read_text())
def diff(a,b,w):
    if a==b:return dict(pixels=0,max=0)
    count=high=0
    bounds=[w,len(a)//4//w,0,0]
    first=[]
    points=[]
    hist={}
    for i,(x,y) in enumerate(zip(memoryview(a).cast('I'),memoryview(b).cast('I'))):
        if x==y:continue
        u,v=i%w,i//w
        left,right=a[i*4:i*4+4],b[i*4:i*4+4]
        d=max(abs(k-l) for k,l in zip(left,right))
        count+=1
        if count<=64:points.append([u,v,list(left),list(right)])
        hist[d]=hist.get(d,0)+1
        if d>high:high=d;first=[]
        if d==high and len(first)<5:first.append([u,v,list(left),list(right)])
        bounds=[min(bounds[0],u),min(bounds[1],v),max(bounds[2],u),max(bounds[3],v)]
    return dict(pixels=count,max=high,peak=first,hist=hist,bounds=bounds,points=points)
def analyze(label):
    cfg=read(label+'-config')
    row=read(label)
    raw=row['samples']
    assert len(raw)==18 and all(len(r['ms'])==8 and min(r['ms'])>0 and r['thermal']<2 for r in raw)
    seq=['AA','AB','BA','BA','AA','AB','AB','BA','AA']
    changes={'AA':[],'AB':[],'BA':[]}
    frames={'A':[],'B':[]}
    for j,order in enumerate(seq):
        x,y=raw[j*2:j*2+2]
        assert (x['pair'],y['pair'],x['side'],y['side'],x['arm']+y['arm'])==(j,j,0,1,order)
        if order=='BA':x,y=y,x
        changes[order].append((1-sum(y['ms'])/sum(x['ms']))*100)
        if order!='AA':frames['A']+=x['ms'];frames['B']+=y['ms']
    costs={a:dict(median=median(f),p95=sorted(f)[math.ceil(len(f)*.95)-1],mean=statistics.mean(f)) for a,f in frames.items()}
    noise=median(map(abs,changes['AA']))
    gains=changes['AB']+changes['BA']
    gate=max(5,2*noise)
    ok=median(gains)>gate and min(median(changes[k]) for k in ['AB','BA'])>0
    w,h=cfg['w'],cfg['h']
    cache={}
    images={}
    for entry in row['images']:
        sha=entry['sha']
        if sha not in cache:
            blob=(folder/f'{label}-{sha}.deflate').read_bytes()
            try:buf=zlib.decompress(blob,-15)
            except zlib.error:buf=zlib.decompress(blob)
            assert len(buf)==w*h*4 and hashlib.sha256(buf).hexdigest()==sha
            cache[sha]=buf
        key=entry['key']
        images[key]=cache[sha]
        if key in ['before','candidate']:
            subprocess.run(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','bgra','-s',f'{w}x{h}','-i','pipe:0','-frames:v','1',str(out/f'{label}-{key}.png')],input=cache[sha],check=True)
    checks={k+'-'+l:diff(images[k],images[l],w) for k,l in [('before','same'),('same','candidate'),('before','restore'),('before','endA'),('candidate','endB'),('endA','endB')]}
    return dict(ms=costs,savingsPercent=median(gains),wins=sum(x>0 for x in gains),noisePercent=noise,thresholdPercent=gate,byOrder=changes,passesTiming=ok,diff=checks)
result={}
for f in sorted(folder.glob('*.json')):
    row=json.loads(f.read_text())
    assert row.pop('pid')==read('started')['pid']
    result[f.stem]=row
for label in ['third','first']:
    if label in result:result[label]['analysis']=analyze(label)
(out/'report.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')

points={label:sorted(result[label]['analysis']['diff']['same-candidate']['points'],
                     key=lambda row:-max(abs(x-y) for x,y in zip(row[2],row[3]))) for label in ['third','first']}
template=Path(__file__).with_name('compare.html').read_text()
(out/'compare.html').write_text(template.replace('DATA_HERE',json.dumps(points)))
