"""Verify new receipts and keep archival disagreement explicit."""
from pathlib import Path
base=(Path(__file__).resolve().parent.parent/'deep/evidence.py').read_text()
exec(base[:base.index('early=audit')])
a=audit('a7e8248e88c845c995929a94a1405c44')
d=audit('e9359abb3e19436ba15df4b5437c8761')
for src,files in [(a,['A.py']),(d,['D.py','D.swift'])]:
    for file in files: assert (here/file).read_bytes()==(src/file).read_bytes()
assert (here/'A.metal').read_text() in (a/'A.metal').read_text()
diffs={}
for frame in read(d/'audit.json')['frames']:
    assert frame['before']==frame['after']==frame['filtered']
    assert not frame['mask']['changedPixels'] and frame['archived']
    assert all(z['diff']['changedPixels']>0 for z in frame['absent'])
part=base[base.index('out=dict(numeric'):base.index('def verify_files')]
part=part.replace("assert [x['a'] for x in arc]==hashes['W']", """diffs[key]=[i for i,x in enumerate(arc) if x['a']!=hashes['W'][i]]""")
exec(part.replace("out=dict(numeric","out=dict(archiveMismatch=diffs,numeric").replace('light.json','A.json'))
print('archive mismatch',diffs)
old=Path('output/local-test-runs/87c55e4f33ad49a3ab2a9ec0acfbfa3e')
manifest=read(old/'run.json')
def previous(k):
    data=(old/'evidence'/k).read_bytes()
    assert hashlib.sha256(data).hexdigest()==manifest['evidence_sha256'][k]
    return data
for k,ids in diffs.items():
    for arm in 'WT':
        name=k+'-time.json'
        current=read(a/name)['hashes'][arm]
        historic=json.loads(previous(name))['hashes'][arm]
        assert [i for i,x in enumerate(current) if historic[i]!=x]==ids
    for j in ids:
        file=f'{k}-T-{j}-time.delta'
        assert previous(file)==(a/file).read_bytes()
mask=audit('91080934f60b421c951d4df5468b973b')
c=audit('de20cc3920e34571b85ede54bea1a889')
ref=audit('f820d82779234a7690d2d8970ccd98ce')
audit('e1c84bc7219b4272a24882768e1667ca',False,False)
for row in read(mask/'audit.json')['frames']:
    assert row['mask']['changedPixels']==row['allOut']['changedPixels']==0<row['off']['changedPixels']
summary={'coverage':read(d/'audit.json')['frames'],'lights':read(mask/'audit.json')['frames']}
for r in summary['coverage']:
    for z in ['after','filtered']:del r[z]
    r['absent']=[x['diff']['changedPixels'] for x in r['absent']]
(here/'D.json').write_text(json.dumps(summary,indent=2)+'\n')
frames=read(c/'C.json')['frames']
assert frames['base']==frames['restore']
assert frames['roll']['changed']>0 and frames['roll']['alpha']==0<frames['yaw']['alpha']
import shutil,subprocess,sys
for f in ['C.json','C.png']:shutil.copyfile(c/f,here/f)
shutil.copyfile(ref/'Cref.json',here/'Cref.json')
b=json.loads(subprocess.check_output([sys.executable,'-B',here/'B.py']))
assert b==read(here/'B.json')
assert sum(v['saved'] for k,v in b.items() if 'eye' in v)==b['all']['saved']
tex=audit('27bbeeffb4f44bfbae56613803c9c1a3')
shutil.copyfile(tex/'Ctextures.json',here/'Ctextures.json')
for ev,files in [(mask,['Dmask.py','Dmask.swift']),(c,['C.py','C.metal','C.swift']),(ref,['Cref.py','Cref.swift']),(tex,['Ctextures.py'])]:
    for f in files: assert (ev/f).read_bytes()==(here/f).read_bytes()
audit('e7c9a327bac9441ba7ab18c99ffe28ca',False,False)
filters=audit('d414a4dbc0a74bc8b553ac2c81f6cfdb')
face=audit('5b65ed22ee3f42ff874eb07614fe576a')
for ev,name in [(filters,'Cfilter'),(face,'Cface')]:
    assert (here/(name+'.py')).read_bytes()==(ev/(name+'.py')).read_bytes()
    shutil.copyfile(ev/(name+'.json'),here/(name+'.json'))
    data=read(ev/(name+'.json'))
    assert data['covered']==read(ref/'Cref.json')['covered'] and data['different']==2
assert sum(data['rows05'].values())==sum(data['cols05'].values())==data['twoSided']['over05']
assert len((face/'large.csv').read_text().splitlines())==data['twoSided']['over05']+1
(here/'receipts.json').write_text(json.dumps(reports,indent=2)+'\n')
print('receipts',len(reports),sum(reports.values()))
