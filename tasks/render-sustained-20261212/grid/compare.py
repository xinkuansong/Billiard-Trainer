"""Export lossless A16 framebuffer captures and a switchable pixel inspector."""
from pathlib import Path
import json, hashlib, zlib, subprocess
import numpy as np

if not __debug__:raise RuntimeError('checks disabled')
here=Path(__file__).resolve().parent
data=json.loads((here/'device.json').read_bytes())
root=Path('output/local-test-runs')/data['run']
report=json.loads((root/'run.json').read_bytes())
assert report['exit_code']==0 and 'Smith.swift' in report['evidence_sha256']
out=Path('output/render-grid-20261213')/data['run']
out.mkdir(exist_ok=True,parents=True)
points={}
for key in ['third','first']:
    row=data[key]
    captures=[]
    for arm in ['before','candidate']:
        digest=row['images'][arm]
        name=f'Lamps/{key}-{digest}.deflate'
        blob=(root/'evidence'/name).read_bytes()
        assert hashlib.sha256(blob).hexdigest()==report['evidence_sha256'][name]
        try:raw=zlib.decompress(blob,-15)
        except zlib.error:raw=zlib.decompress(blob)
        assert hashlib.sha256(raw).hexdigest()==digest
        img=out/(key+'-'+arm+'.png')
        ff=['ffmpeg','-v','error']
        subprocess.run(ff+['-y','-f','rawvideo','-pix_fmt','bgra','-s','2360x1640','-i','pipe:0','-frames:v','1',str(img)],input=raw,check=True)
        assert subprocess.check_output(ff+['-i',str(img),'-f','rawvideo','-pix_fmt','bgra','pipe:1'])==raw
        captures.append(np.frombuffer(raw,'u1').reshape(1640,2360,4))
    a,b=captures
    assert np.array_equal(a[:,:,3],b[:,:,3])
    diff=abs(a.astype('i2')-b).max(2)
    y,x=np.where(diff)
    assert (len(x),int(diff.max()))==(row['pixels'],row['peak'])
    ids=np.argsort(-diff[y,x],kind='stable')[:64]
    points[key]=[[int(x[i]),int(y[i]),a[y[i],x[i]].tolist(),b[y[i],x[i]].tolist()] for i in ids]
    print(key,len(x),int(diff.max()),'RGBA roundtrip exact, alpha stable')
t=(here.parent/'lamps/device/compare.html').read_text()
t=t.replace('两种灯光配置原图对照','双灯积分原图对照').replace('每日清台 · 灯光对照','每日清台 · 双灯积分')
t=t.replace('原版保留两盏强度为零的旧灯，候选只解除这两盏灯的引用。','两版均保留两盏面光、全部阴影和原采样数。切换查看原版 W30 和候选 S。每个机位最多列出 64 个差异点，按通道差降序展示。')
for key,label,count in [('third','第三人称',3),('first','第一人称',2)]:
    t=t.replace(f'{label} · {count} 处',f'{label} · {data[key]["pixels"]} 处')
t=t.replace('const points=data[pose], [x,y,left,right]=points[index]','const points=data[pose]')
t=t.replace(" buttons('points',",''' for(const el of document.querySelectorAll('h2,h2+p,.grid,#points'))el.style.display=points.length?'':'none'
 if(!points.length){ get('detail').textContent='此机位逐像素相同。';return }
 const [x,y,left,right]=points[index]
 buttons('points',''')
assert t.count('DATA_HERE')==1 and 'points[index]' in t and '只解除' not in t
(out/'index.html').write_text(t.replace('DATA_HERE',json.dumps(points)))
print(out/'index.html')
