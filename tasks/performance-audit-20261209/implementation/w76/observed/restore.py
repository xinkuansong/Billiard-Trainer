"""Resolve only exact W76 inputs, in memory until the managed workspace exists."""
from pathlib import Path
import sys,json,subprocess,hashlib
sys.path.insert(0,'scripts')
import mac_mini_queue as q
archive=Path('output/local-test-runs/67372793dbc146baa488c7d70ffa3d5d')
load=lambda p:json.loads(p.read_bytes())
ev0=archive/'evidence'
def resolve(root,now):
    orig=load(archive/'run.json')
    assert orig['state']=='reclaimed' and not (archive/'work').exists()
    for key in ['exactSources.json','before.json','probe.patch','frozen.json','tools.json']:
        assert q.digest(ev0/key)==orig['evidence_sha256'][key]
    assert len(now)==4979 and now==load(ev0/'before.json')
    actual=q.working_files(root,q.ROOTS)
    assert actual.keys()==now.keys()
    replacements=load(ev0/'exactSources.json')
    replacements['CuePhysTests/CueLanguageTests.swift']='output/i18n-20261213/wave8/BeforeCueLanguageTests.swift'
    data={}
    for k in ['CuePhys/Core/Physics/CollisionDetector.swift','CuePhys/Core/Components/BTDrillCard.swift','CuePhysTests/PhysicsEngineTests.swift']:
        spec='c9a35029451b7648a63532272dfed29173fceeea:'+k
        data[k]=subprocess.check_output(['git','show',spec])
        replacements[k]='git:'+spec
        assert hashlib.sha256(data[k]).hexdigest()==now[k]['sha256']
    assert now['CuePhys/Core/Physics/CollisionDetector.swift']['sha256']=='3cc684c24121c775dc93bbb12b3402f96c9535b1658e777bcc3abc82fc5876aa'
    for k,p in replacements.items():
        if k not in data:
            assert not (root/p).is_symlink() and q.digest(root/p)==now[k]['sha256']
    drift={k:actual[k] for k in now if actual[k]!=now[k]}
    assert drift.keys()<=replacements.keys(),drift.keys()-replacements.keys()
    return replacements,data,drift
if __name__=='__main__':
    z=resolve(Path.cwd(),load(ev0/'before.json'))
    print(len(z[0]),len(z[2]))
