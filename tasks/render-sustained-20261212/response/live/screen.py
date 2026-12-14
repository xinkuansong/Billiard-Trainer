"""Decode the two pairs of device PNGs for statistics, preserve originals for the viewer."""
import json,sys,shutil,subprocess,hashlib
from pathlib import Path
import numpy as np
root=Path(sys.argv[1]).resolve()
here=Path(__file__).resolve().parent
out=Path('output/render-response-live-20261212')
out.mkdir(exist_ok=True)
hashes=json.loads((root.parent/'run.json').read_bytes())['evidence_sha256']
report={}
for label in ['first','third']:
    def load(key):
        name=key+label+'.png'
        p=root/name
        data=p.read_bytes()
        assert hashlib.sha256(data).hexdigest()==hashes[name]
        w,h=[int.from_bytes(data[j:j+4],'big') for j in [16,20]]
        assert (w,h)==(1640,2360),(w,h)
        pixels=subprocess.check_output(['ffmpeg','-loglevel','error','-i',str(p),'-f','rawvideo','-pix_fmt','rgb24','-'])
        # iPad records native portrait pixels with the game sideways. Only reorient.
        subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(p),'-vf','transpose=cclock',str(out/name)],check=True)
        restored=subprocess.check_output(['ffmpeg','-loglevel','error','-i',str(out/name),'-vf','transpose=clock','-f','rawvideo','-pix_fmt','rgb24','-'])
        assert pixels==restored
        return np.frombuffer(pixels,'u1').reshape(h,w,3).astype('i2')
    a,b=load('A2'),load('B2')
    difference=np.abs(b-a).max(axis=2)
    green=a[:,:,1]-np.maximum(a[:,:,0],a[:,:,2])>=50
    def stats(d):
        y,x=np.nonzero(d>1)
        return dict(changed=int((d>0).sum()),peak=int(d.max()),overOne=len(x),
                    boundsOverOne=[int(x.min()),int(y.min()),int(x.max()),int(y.max())] if len(x) else None)
    # Landscape coordinates. Keep complete images and report all regions.
    d=difference.T[::-1]
    y,x=np.ogrid[:1640,:2360]
    status=(y<60)&(x<520)
    ball=(x>=1100)&(x<1260)&(y>=1030)&(y<1220)
    report[label]=dict(allPixels=stats(d),greenA=stats(np.where(green,difference,0).T[::-1]),
                       status=stats(np.where(status,d,0)),cue=stats(np.where(ball,d,0)),
                       rest=stats(np.where(status|ball,0,d)),
                       greenCount=int(green.sum()),over3=int((difference>3).sum()))
print(report)
(here/'screen.json').write_text(json.dumps(report,indent=2)+'\n')
shutil.copyfile(here/'comparison.html',out/'index.html')
