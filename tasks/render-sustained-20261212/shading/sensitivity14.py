"""Reanalyse the two native comparisons without drawing. No cross-run timing ratios."""
from native_report import here, source, np, read, json
from PIL import Image
import hashlib

table = read(here/'table14.json')
plane = read(here/'plane14.json')
assert plane['sameW'] == list(range(24))
assert all(all(x['restore'].values()) for x in (table, plane))
p = source(plane['job'])
a = np.array(Image.open('output/render-lowdim-20261113/native-scene-guardcombo-package-r2/assets/rail-ao.png').convert('RGBA'))[:,:,0]
b = np.fromfile(p/'joint14.bin', np.uint8).reshape(64,128,4)[:,:,0]
assert np.array_equal(a,b)
out = dict(railRed=hashlib.sha256(a.tobytes()).hexdigest(), arms={})
assert out['railRed'] == read(here/'material14.json')['ao']['shaRed']
for run, arms in [(table, {'P': table}), (plane, plane['arms'])]:
    data = read(source(run['job'])/'table14.json')
    for tag, values in arms.items():
        t = out['arms'][tag] = dict(job=run['job'])
        for h, key in enumerate(['five','three']):
            pairs = np.array(values.get('segments',values)[key]['pairs'])
            gains = []
            for i in range(12):
                rows = [r for r in data['rows'] if r['round']==i and r['segment']==h]
                j = [r['tag'] for r in rows].index(tag)
                assert rows[j-1]['tag']==rows[j+1]['tag']=='W'
                g = np.array([r['gpu'] for r in rows])
                gains.append(1 - 2*g[j]/(g[j-1]+g[j+1]))
                assert abs(1 - 2*g[j].sum()/(g[j-1]+g[j+1]).sum()-pairs[i]) < 1e-10
            leave = [np.median(np.delete(pairs,i)) for i in range(12)]
            frames = values['frames'][h*12:h*12+12]
            t[key] = dict(leaveOneOut=leave, byPose=np.median(gains,axis=0).tolist(),
                          changed=sum(f['changed'] for f in frames), worstP999=max(f['p999'] for f in frames),
                          worstFrame=h*12+int(np.argmax([f['peak'] for f in frames])))
            print(tag,key,min(leave),max(leave),t[key]['worstP999'])
# Conditions for transferring each delta to the current app, without a GPU run.
from pathlib import Path
from itertools import combinations
core = Path('CuePhys/Core/Scene')
surface = hashlib.sha256((p/'W30-W.surface').read_bytes()).hexdigest()
streaming = (core/'StaticClothIrradiance.swift').read_text().split('enum StreamingClothIrradiance {')[1]
assert f'outputSHA256 = "{surface}"' in streaming
assert 'page == .dailyClearance && supportsFloatFiltering == false' in streaming
image = Path('CuePhys/Resources/MobileRailOcclusion.png').read_bytes()
assert image == Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2/assets/rail-ao.png').read_bytes()
assert 'scene.allBallNodes.sorted { $0.key < $1.key }' in (core/'MobileTableRendering.swift').read_text()
names = sorted(['cueBall'] + ['_'+str(i) for i in range(1,16)])
assert names[-1]=='cueBall'
out['app'] = dict(w30=surface, railPNG=hashlib.sha256(image).hexdigest(), defaultOrder=names, withCue={})
for count in [3,5]:
    layouts = [(*c,15) for c in combinations(range(15),count-1)]
    out['app']['withCue'][count] = dict(layouts=len(layouts),fitsFirstFive=sum(max(c)<5 for c in layouts))
print(out['app'])
(here/'sensitivity14.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
