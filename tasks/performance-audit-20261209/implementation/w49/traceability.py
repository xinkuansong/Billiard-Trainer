"""Preserve the successful build inputs before releasing the managed workspace."""
import sys,json,hashlib,pathlib,shutil
from pathlib import Path
home=Path(sys.argv[1]).resolve()
base=Path(__file__).resolve().parent
run=Path((home/'run.txt').read_text().strip())
src=run/'work/source'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
evidence={}
for tag in ('.','short','early','stage'):
    p=home/tag
    assert '** BUILD SUCCEEDED **' in (p/'build.log').read_text()
    evidence[tag]={'digest':read(p/'summary.json')['digest'],'delta':sha(p/'delta.json'),'build':sha(p/'build.log')}
    if tag!='stage':
        assert (p/'before.txt').read_bytes()==(p/'after.txt').read_bytes()
        evidence[tag]['appsRestored']=True
    else:
        args=read(p/'current.json')
        delta=read(p/'delta.json')
        files=['CuePhys/Core/Scene/AngleSceneView.swift','CuePhys/Core/Scene/AngleTrainingScene.swift',
            'CuePhys/Core/Scene/PocketLeatherMarker.swift','CuePhys/Core/Geometry/AimCloseupCoords.swift',
            'CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift',
            'CuePhys/Features/PositionPlay/Views/FreePlayView.swift','CuePhys/Core/Scene/P01CameraMotion.swift']
        hashes={}
        for k in files:
            f=src/k
            assert sha(f)==delta.get(k,args[k])['sha256']
            if k.endswith(('FreePlayView.swift','P01CameraMotion.swift')):assert sha(f)==args[k]['sha256']
            hashes[k]={'input':args[k]['sha256'],'built':sha(f),'currentWhenChecked':sha(Path(k))}
            dest=p/'inputs'/k
            dest.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(f,dest)
        evidence[tag]['files']=hashes
        evidence[tag]['patch']=sha(p/'candidate.patch')
        shutil.copy2(p/'candidate.patch',base/'integration.patch')
(base/'builds.json').write_text(json.dumps(evidence,indent=1)+'\n')
print('current changes since staging:',[k for k,v in hashes.items() if v['input']!=v['currentWhenChecked']])
