"""Compare native and direct rendering for a visible change after both have paused."""
import json,sys,hashlib
from pathlib import Path
base=Path(__file__).resolve().parent
home=Path(sys.argv[1])
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
rows={}
for arm,suffix in [('VN','-native'),('VC','')]:
    parent=home/arm
    record=parent/'result/state.json'
    d=read(record)
    assert d['status']=='done' and d['pid']==read(parent/'launch.json')['result']['process']['processIdentifier']
    assert all(d['captures'][k] for k in ['idle','changed','awake'])
    assert d['foreground'] and d['hasSnapshot'] if arm=='VC' else d['foreground']
    assert d['rotation']!=d['newRotation'] and d['idlePose']==d['changedPose']==d['awakePose']
    assert not d['wasPlaying'] and d['pausedAgain']
    pix=read(base/('pixels-idle'+suffix+'.json'))
    assert pix['awake']['changed']>0 and d['explicitFrames']>0
    row={k:d[k] for k in ('pid','unassistedFrames','explicitFrames','rotation','newRotation','visibleBalls','idlePose','dimensions','mode')}
    row['sha']=sha(record)
    row['changedPixels']=pix['changed']['changed']
    row['awakePixels']=pix['awake']['changed']
    row['imageSHA256']={k:sha(parent/'result'/(k+'.png')) for k in ('idle','changed','awake')}
    rows[arm]=row
same={k:rows['VN'][k]==rows['VC'][k] for k in ('rotation','newRotation','visibleBalls','idlePose','dimensions','mode')}
seen={k:r['unassistedFrames']>0 and r['changedPixels']>0 for k,r in rows.items()}
(base/'idle.json').write_text(json.dumps(dict(rows=rows,matched=same,automatic=seen),indent=1)+'\n')
print('inputs',same,'automatic',seen)
for k,d in rows.items(): print(k,d['unassistedFrames'],d['explicitFrames'],d['changedPixels'],d['awakePixels'])
assert all(same.values()) and all(seen.values())
