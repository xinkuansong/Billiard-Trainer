"""Lossless PNG copies of the verified device buffers and a local A/B viewer."""
from pathlib import Path
import hashlib,json,subprocess,zlib
import numpy as np

here=Path(__file__).resolve().parent
report=json.loads((here/'device.json').read_text())
source=Path('output/local-test-runs')/report['run']/'evidence/Lamps'
out=Path('output/render-response-a16-20261212')
out.mkdir(exist_ok=True)
points={}
coverage={}
for pose in ['third','first']:
    frames=[]
    for arm in ['before','candidate']:
        sha=report[pose]['images'][arm]
        raw=(source/f'{pose}-{sha}.deflate').read_bytes()
        try:
            buf=zlib.decompress(raw,-15)
        except zlib.error:
            buf=zlib.decompress(raw)
        if hashlib.sha256(buf).hexdigest()!=sha:raise ValueError(sha)
        target=str(out/f'{pose}-{arm}.png')
        cmd=['ffmpeg','-loglevel','error','-y']
        fmt=['-f','rawvideo','-pix_fmt','bgra']
        subprocess.run(cmd+fmt+['-s','2360x1640','-i','-','-frames:v','1',target],input=buf,check=True)
        if subprocess.check_output(cmd+['-i',target]+fmt+['-'])!=buf:raise ValueError(target)
        frames.append(np.frombuffer(buf,np.uint8).reshape(1640,2360,4))
    a,b=frames
    diff=np.abs(b.astype(int)-a)
    y,x=np.where(diff.max(axis=2)>0)
    assert len(x)==report[pose]['pixels']
    print(pose,'xy range',x.min(),x.max(),y.min(),y.max(),'mean abs RGB',diff[:,:,:3].mean())
    # Descriptive screen-space proxy only. No material IDs in the device color buffers.
    green=a[:,:,1].astype('i2')-np.maximum(a[:,:,0],a[:,:,2])
    coverage[pose]={}
    for t in [30,50,70,90]:
        mask=green>=t
        coverage[pose][t]=dict(count=int(mask.sum()),fraction=float(mask.mean()),
                              fractionOfChanged=float(mask[y,x].mean()))
    points[pose]=[]
    # Sample across the image, always picking a changed pixel.
    for i in np.array_split(np.argsort(x,kind='stable'),5):
        j=i[np.argmax(diff[y[i],x[i]].sum(axis=1))]
        u,v=int(x[j]),int(y[j])
        points[pose].append([u,v,a[v,u].tolist(),b[v,u].tolist()])
(here/'coverage.json').write_text(json.dumps(coverage,indent=2)+'\n')
html=(here.parent/'lamps/device/compare.html').read_text()
html=html.replace('两种灯光配置','台呢光照').replace('每日清台 · 灯光对照','每日清台 · 台呢光照对照')
html=html.replace('原版保留两盏强度为零的旧灯，候选只解除这两盏灯的引用。','两版都保留双面光。候选预计算无遮挡高光和台面漫反射。第三人称有 3.18% 的像素变化，第一人称为 2.85%，最大单通道差均为 1 / 255。')
html=html.replace('第三人称 · 3 处','第三人称').replace('第一人称 · 2 处','第一人称')
html=html.replace('DATA_HERE',json.dumps(points))
(out/'compare.html').write_text(html)
