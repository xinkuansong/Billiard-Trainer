"""Run with python3 -IB from the repository root. Never applies a patch to the project."""
import hashlib
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tempfile

proposal = Path(__file__).resolve().parent
patch = proposal / 'write.patch'
gate = Path('scripts/verify_v47_ui_baseline.py')
inventory = Path('docs/design/v47/write-surface-files.txt')
audit = Path('docs/design/v47/write-surface-audit.md')
test = Path('scripts/test_verify_v47_write_surfaces.py')
files = [gate, inventory, audit]
def hashes():
    return {str(path.resolve().relative_to(Path.cwd())): hashlib.sha256(path.read_bytes()).hexdigest() for path in files + [patch]}

initial = hashes()
for path, value in initial.items():
    print(value, path)
assert not test.exists()
subprocess.run(['git','apply','--check','--whitespace=error',str(patch)],check=True)
original = runpy.run_path(str(gate))
for name in ('verify_routes','verify_write_surfaces'):
    try:
        original[name]()
    except SystemExit as exc:
        assert exc.code == 1
        print('main tree',name,'exit',exc.code)
    else:
        raise AssertionError('Review drift before reusing this evidence')
with tempfile.TemporaryDirectory(dir=proposal) as directory:
    root = Path(directory)
    for file in files:
        (root/file).parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(file,root/file)
    for option in (['--check'], []):
        subprocess.run(['git','--git-dir=.no-repository','--work-tree=.','apply','--no-index','--whitespace=error',*option,str(patch)],cwd=root,check=True)
    assert (root/test).is_file()
    result = subprocess.run([sys.executable,'-B',str(test),'-v'],cwd=root,check=True,stderr=subprocess.STDOUT,stdout=subprocess.PIPE,text=True)
    print(result.stdout.strip())
    candidate = runpy.run_path(str(root/gate))
    verify = candidate['verify_write_surfaces']
    # Read the real Swift files and stale marker. Keep the candidate inventory in the sandbox.
    verify.__globals__['ROOT'] = Path.cwd()
    assert verify.__globals__['WRITE_SURFACES'] == root/inventory
    before = inventory.read_text().splitlines()
    after = (root/inventory).read_text().splitlines()
    assert after == [line for line in before if line != 'CuePhysTests/V29W6HistoryStatisticsKindTests.swift']
    assert 'CuePhysTests/BTShotHUDBarRenderTests.swift' in after
    assert 'CuePhysUITests/V29W6HistoryKindUITests.swift' in after
    count = verify()
    current = original['current_write_surface_files']()
    assert set(after)-set(current) == {'CuePhysTests/BTShotHUDBarRenderTests.swift'}
    assert (len(before),len(current),count) == (222,220,221)
    print('main inventory 222, main probe 220, candidate inventory and probe',count)
    print('candidate verify_write_surfaces PASS (including ScreenshotTour)')
assert hashes()==initial and not test.exists()
print('original files unchanged; isolated copies released')
