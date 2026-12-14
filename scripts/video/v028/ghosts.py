"""Create a standalone contact-sheet viewer from the 36 original perspective stills."""
import base64,math,sys
from pathlib import Path
from assemble_lesson import media,load,project,check,digest,DEST,ROOT
import json

folder=Path(sys.argv[1]).resolve()
m=load(folder/'ghosts.json')
raw=next(x for x in load(folder/'replay.json')['cases'] if x['id']==m['id'])
check(m['id']=='60_30_100_20_0_0' and m['C']==raw['C'] and m['P']==raw['P'] and
      m['T']==raw['T'] and m['G'][::2]==raw['G'],'shot drift')
check(load(folder/'summary.json')['passedTests']==1,'missing native evidence')
assets={}
errors=[]
poses={}
hashes={}
for f in m['shots']:
    name=f['name']
    rig,layer,index=name.split('-')
    check(not f['ortho'] and f['eye'][1]>f['focus'][1] and
          math.dist(f['eye'][::2],f['focus'][::2])>.1,'not inclined')
    check([f['ring'],f['sphere']]==[int(index)&1!=0,int(index)&2!=0],'bad style')
    pose=[f[k] for k in ('eye','focus','fov','pixel')]
    check(poses.setdefault(rig,pose)==pose,'camera drift')
    errors.append(math.dist(project(f,m['G']),f['pixel']))
    src=folder/(name+'.png')
    hashes[name]=digest(src.read_bytes())
    jpg=media('-i',src,'-frames:v','1','-q:v','2','-pix_fmt','yuvj444p','-c:v','mjpeg','-f','image2pipe','-')
    assets[name]=base64.b64encode(jpg).decode()
check(max(errors)<.1 and len(set(hashes.values()))==36,'projection or duplicate')
check(set(assets)=={f'{rig}-{layer}-{i}' for rig in ('eye','detail','third')
                    for layer in ('clean','lines','pipes') for i in range(4)},'coverage')
page=Path(__file__).with_name('ghosts.template.html').read_text().replace('__DATA__',json.dumps(assets))
(DEST/'ghosts.html').write_text(page)
evidence=dict(source=str(folder.relative_to(ROOT)),shot=m['id'],poses=poses,
              maxErrorPx=max(errors),originalSHA256=hashes,viewerSHA256=digest(page.encode()))
(DEST/'ghosts.json').write_text(json.dumps(evidence,indent=2)+'\n')
print(len(assets),len(page),max(errors))
