"""Reverse-order, native, same-process scheduling of the 51 actual W59 baseline angle callbacks."""
from pathlib import Path
import json,struct,hashlib,sys,subprocess,difflib
h=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
run=Path((home/'run.txt').read_text().strip())
work=run/'work'
src=work/'source'
ev=run/'evidence'
out=home/'matched'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert read(run/'run.json')['hold'] and read(h/'reuse.json')['select']
out.mkdir()
base=home/'baseline/state.json'
assert sha(base)==read(h/'gesture.json')['baseline']['sha']
raw=read(base)
x=[z for z in raw['events'] if z['type']=='aim']
pans=[z for z in raw['events'] if z['type']=='pan'][:-1]
assert len(x)==len(pans)==51
offset=[z['t']-pans[0]['t']for z in pans]
bits=[struct.unpack('<I',struct.pack('<f',z['delta']))[0]for z in x]
s='CuePhys/Core/Scene/AngleSceneView.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
l=h.parent/'w51'
def plus(p,a,b):
    text='\n'.join(v[1:] for v in p.read_text().splitlines()if v.startswith('+'))
    return text[text.index(a):text.index(b,text.index(a))]
co=plus(l/'measurement.patch','extension AngleSceneView.Coordinator {','import os.signpost')
states=plus(h.parent/'w55/replay-on-w47.patch','    private func vector(_ v:SCNVector3)','    // This fixture measures equivalence')
follow=(l/'Follow.swift.in').read_text()
move=follow[follow.index('    private func move('):follow.index('    private func burst(')]
reset=(h.parent/'w56/device56.py').read_text().split("vm+='''")[1].split("'''")[0]
code=(h/'Matched.swift.in').read_text().replace('BITS59',json.dumps(bits)).replace('TIME59',json.dumps(offset))
patch=''
for k in (s,vm):
    file=src/k
    a=file.read_text()
    if k==s:
        assert (h/'Reuse.swift.in').read_text() in a
        b=a.replace((h/'Reuse.swift.in').read_text(),states+move+code)+'\n'+co
        b=b.replace('        guard armed,model === liveModel else {return}','        acceptedBits.append(delta.bitPattern)\n        guard armed,model === liveModel else {return}')
        b=b.replace('as? Int == 1}', 'as? Int != 9}')
        assert b.count('acceptedBits.append')==1 and 'as? Int != 9}'in b
    else:
        assert sha(file)==read(ev/'delta.json')[k]['sha256']
        b=a+reset
    patch+=''.join(difflib.unified_diff(a.splitlines(True),b.splitlines(True),'a/'+k,'b/'+k))
    file.write_text(b)
(out/'fixed.patch').write_text(patch)
subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',s,vm],cwd=src,check=True)
cmd=read(ev/'common.json')+['TEST_ACTION=build-for-testing','TEST_LOG='+str(out/'build.log'),'TEST_JUNIT='+str(out/'build.xml')]
with (out/'make.log').open('w')as log:subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
print('Matched native build complete')
