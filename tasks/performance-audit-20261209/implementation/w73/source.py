"""Resolve W71's original bytes in a fresh managed copy without touching active development."""
from pathlib import Path
import sys,json
sys.path.insert(0,'scripts')
import mac_mini_queue as q
def inputs(root,frozen):
    pool=root/'output/i18n-20261213/wave8'
    now=q.working_files(root,q.ROOTS)
    assert now.keys()==frozen.keys(),now.keys()^frozen.keys()
    replacements={}
    for name in sorted(frozen):
        if now[name]==frozen[name]:continue
        matches=[folder/('Before'+Path(name).name) for folder in [pool,pool/'reader',pool/'home',pool/'plan']]
        if name.startswith('CuePhys/Resources/LanguagePilot/CuePlan-'):
            matches.append(pool.parent/'wave2/d1'/Path(name).name)
        found=[p for p in matches if p.is_file()and not p.is_symlink() and q.digest(p)==frozen[name]['sha256']]
        assert len(found)==1,('no exact W71 bytes',name)
        replacements[name]=str(found[0].relative_to(root))
    return replacements
if __name__=='__main__':
    ref=Path('output/local-test-runs/67bd817f619d433c9db97b7d20332e1e/evidence/before.json')
    print(inputs(Path.cwd(),json.loads(ref.read_bytes())))
