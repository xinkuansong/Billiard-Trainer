"""Build a source-only W74 overlay from the two immutable deltas. No project or device commands."""
import difflib,hashlib,json,re,sys,subprocess,tempfile
from pathlib import Path
if not __debug__:raise RuntimeError('assertions required')
root=Path.cwd()
h=Path(__file__).resolve().parent
i=h.parent
r=root/'output/local-test-runs'
v=root/'output/performance-daily-wave71-20261214/device'
a=i/'w61/linked'
b=r/'67bd817f619d433c9db97b7d20332e1e/evidence'
rack=r/'145853ca6f7d4ec4a2422a556bf71e45/evidence'
s='CuePhys/Core/Scene/AngleSceneView.swift'
scene='CuePhys/Core/Scene/AngleTrainingScene.swift'
camera='CuePhys/Core/Scene/CameraRig.swift'
cue='CuePhys/Core/Scene/CueStick.swift'
light='CuePhys/Core/Scene/MobileReferenceLighting.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
view='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
read=lambda p:json.loads(p.read_bytes())
sha=lambda text:hashlib.sha256(text.encode()).hexdigest()
digest=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def sealed(p):
    assert digest(p)==read(p.parent.parent/'run.json')['evidence_sha256'][p.name],p
    return p
def once(t,k,v):
    assert t.count(k)==1,(k,t.count(k))
    return t.replace(k,v)
def parse(path):
    out={}
    for line in path.read_text().splitlines(keepends=True):
        if line.startswith('--- a/'):
            name=line[6:-1]
            assert name not in out and name.startswith('CuePhys/') and '..' not in name
            out[name]=[]
        elif line.startswith('+++ b/'):assert line[6:-1]==name
        elif line.startswith('@@ '):
            start,count,new,after=map(int,re.fullmatch(r'@@ -(\d+),(\d+) \+(\d+),(\d+) @@\n',line).groups())
            old=[];change=[]
            out[name].append((start-1,count,after,old,change))
        else:
            assert line[0] in ' +-'
            if line[0]!='+':old.append(line[1:])
            if line[0]!='-':change.append(line[1:])
    return out
def apply(name,changes):
    lines=(root/name).read_text().splitlines(keepends=True)
    merged=[];idx=0
    for start,count,after,old,new in sorted(changes,key=lambda x:x[0]):
        assert len(old)==count and len(new)==after and old==lines[start:start+count],(name,start)
        if start<idx:
            # Both candidates append to the *same* last three context lines.
            assert name==s and start+count==len(lines)==idx and count==3 and old==new[:3]
            merged.extend(new[count:])
        else:
            merged.extend(lines[idx:start])
            merged.extend(new)
        idx=start+count
    return ''.join(merged+lines[idx:])
def materialize(src):
    assert src!=root and not list(src.iterdir())
    fixed=read(a/'fixed.json')
    gate=read(sealed(b/'frozen.json'))
    assert gate==read(i/'w71/frozen.json')
    direct=a/'candidate.patch'
    native=sealed(b/'probe.patch')
    assert digest(direct)==fixed['clean']==read(i/'w62/joint.json')['manifest']['linked']
    assert digest(native)==gate['overlaySHA']
    a1,b1=map(parse,[direct,native])
    assert set(a1)==set(fixed['base']) and set(b1)==set(gate['production'])
    # W61 target hashes cover the old replay shell. Compare the clean overlay
    # with the actual patch tool, using its own input and output contract.
    with tempfile.TemporaryDirectory() as d:
        for k in a1:
            f=Path(d)/k
            f.parent.mkdir(parents=True,exist_ok=True)
            f.write_bytes((root/k).read_bytes())
        subprocess.run(['patch','-s','-p1','-f','-F','0','-i',direct],cwd=d,check=True)
        for k in a1: assert (Path(d)/k).read_text()==apply(k,a1[k]),k
    before=read(sealed(b/'before.json')); target=read(sealed(b/'delta.json'))
    files=sorted(set(a1)|set(b1)|{cue,camera})
    for k in files:
        assert digest(root/k)==before[k]['sha256']
        if k in a1: assert digest(root/k)==fixed['base'][k]==read(i/'w62/joint.json')['manifest']['source'][k],k
        if k in b1: assert digest(root/k)==gate['production'][k] and sha(apply(k,b1[k]))==target[k]['sha256'],k
        (src/k).parent.mkdir(parents=True,exist_ok=True)
        (src/k).write_text(apply(k,a1.get(k,[])+b1.get(k,[])))
    racktext=sealed(rack/'rack.py').read_text()
    assert racktext==(i/'w63/rack.py').read_text()
    step=racktext[racktext.index("cue='CuePhys/"):racktext.index("t=once(t,'        if model.aimMode")]
    space=dict(t=(src/s).read_text(),src=src)
    exec(step,space)
    (src/s).write_text(space['t'])
    assert read(sealed(rack/'rack.json'))==dict(source=digest(root/cue),candidate=digest(src/cue))
    args=read(v/'B1/args.json')
    assert args==read(v/'B2/args.json') and args[-2:]==['-native66','-w71Arm=B']
    return files,dict(B=gate['B'],N=gate['N'],fixture=gate['inputBits'],board=gate['referenceBoard'],
        args=args[:-1]+['-w74Arm=B','-daily.directRenderingTrial'],inputs={str(k.relative_to(root)):digest(k) for k in
        [direct,native,rack/'rack.py',b/'delta.json',b/'before.json',b/'frozen.json',v/'B1/args.json',v/'B2/args.json']},
        source={k:digest(root/k) for k in files},merged={k:digest(src/k) for k in files})
