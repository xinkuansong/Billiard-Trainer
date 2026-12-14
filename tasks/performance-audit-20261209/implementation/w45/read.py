"""Read just the two new records. Keep strict pose checks. B has exactly one additional launch flag."""
from pathlib import Path
import sys,json,subprocess,hashlib
here=Path(__file__).resolve().parent
impl=here.parent
mode,role=sys.argv[1:3]
run,root,prior=map(Path,sys.argv[3:6])
ev=run if role=='control' else run/'isolated/evidence'
assert role in ('control','isolated') and (ev/'T1/motion.json').is_file()
dest=here/role
stage=root/role
for p in (stage,dest):p.mkdir(exist_ok=True)
(stage/'run.txt').write_text(str(ev.parent.resolve())+'\n')
sys.path.insert(0,str(impl/'w41'))
def load(p):return json.loads(p.read_bytes())
args=load(prior/'args.json')+(['-w45Hidden']if role=='isolated'else [])
assert load(ev/'args.json')==args
assert (ev/'before.json').read_bytes()==(prior/'before.json').read_bytes()
assert (ev/'gesture.swift').read_bytes()==(prior/'gesture.swift').read_bytes()
assert load(ev/'T1/probe45.json')['isolated']==(role=='isolated')
def invoke(script,target,*extra):
    path=impl/script
    sys.argv=[str(path),str(stage),*extra]
    code=path.read_text()
    if role=='isolated' and path.name=='native_order.py':
        # Validate the exact additional argument, including its position. Everything else is the W41 test.
        k="if p=='T1/rig.json' else (ev/p).read_bytes()==(prior/p).read_bytes()"
        assert code.count(k)==1
        code=code.replace(k,"if p=='T1/rig.json' else read(ev/p)==read(prior/p)+['-w45Hidden'] if p=='args.json' else (ev/p).read_bytes()==(prior/p).read_bytes()")
        code=code.replace('sourceChanged=changed,same=same','sourceChanged=changed,extraArg="-w45Hidden",same=[f for f in same if f!="args.json"]')
    exec(compile(code,str(path),'exec'),dict(__file__=str(target/path.name),__name__='__main__'))
if mode=='trace':
    names=['os-signpost','metal-application-intervals','thread-state','context-switch-sample','context-switch','time-profile','metal-io-surface-access']
    subprocess.run([sys.executable,'-B',str(impl/'w39/export.py'),str(stage),*names],check=True)
    for k in ['alignment','blocked','onset']:invoke('w42/'+k+'.py',dest)
elif mode=='gesture':
    invoke('w41/read.py',here,'--app-only')
    invoke('w41/native_order.py',here,str(prior))
else:raise ValueError(mode)
