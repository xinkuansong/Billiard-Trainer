"""Run unchanged W57 timing logic with local W58 output paths. Never write under w57."""
import json,sys,subprocess,hashlib
from pathlib import Path
here=Path(__file__).resolve().parent
w57=here.parent/'w57'
t=Path(sys.argv[1]).resolve()
assert t.name=='performance-daily-wave58-20261214'
e=Path((t/'run.txt').read_text().strip())/'evidence'
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
def call(f,*args):subprocess.run([sys.executable,'-B',str(f),*args],check=True)
def local(name):
    src=w57/(name+'.py')
    # __file__ is used by the inherited analyzer to resolve its output directory.
    code=src.read_text()
    exec(compile(code,str(src),'exec'),{'__file__':str(here/src.name),'__name__':'__main__'})
assert all(sha(e/name)==sha(w57/name)for name in ['onset.patch','Onset.swift.in','Press.swift.in','gate57.py','device57.py'])
assert sha(e/'gate.patch')==sha(w57/'gate/gate.patch') and sha(e/'glint.patch')==sha(here/'glint.patch')
call(w57/'extract.py',t)
local('associate')
local('visible')
local('delivery')
local('settled')
local('chain')
call(w57.parent/'w51/export.py',t/'timing','metal-driver-intervals','metal-object-dependency-chain-driver','metal-gpu-submission-to-command-buffer-id')
call(here/'layers.py',t)
files=[w57/(f+'.py')for f in ('extract','associate','visible','delivery','settled','chain')]
(here/'inputs.json').write_text(json.dumps({p.name:sha(p)for p in [*files,e/'state.json',e/'gate.patch',e/'glint.patch',e/'onset.patch',t/'timing/identity.json',here/'timing.json']},indent=1)+'\n')
