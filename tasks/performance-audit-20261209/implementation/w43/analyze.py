"""Reuse the frozen W41 and W42 readers with new outputs only. The exact-pose test remains strict."""
import sys,subprocess
from pathlib import Path
home=Path(__file__).resolve().parent
stage=Path(sys.argv[1])
mode=sys.argv[2]
prior=Path(sys.argv[3]) if len(sys.argv)>3 else None
sys.path.insert(0,str(home.parent/'w41'))
def reuse(folder,name,args):
    original=home.parent/folder/name
    sys.argv=[str(original),str(stage),*args]
    # The readers route their outputs from __file__. Keep historic inputs read-only.
    exec(compile(original.read_text(),str(original),'exec'),dict(__file__=str(home/name),__name__='__main__'))
if mode=='trace':
    names=['os-signpost','metal-application-intervals','thread-state','context-switch-sample','context-switch','time-profile','metal-io-surface-access']
    subprocess.run([sys.executable,'-B',str(home.parent/'w39/export.py'),str(stage),*names],check=True)
    for script in ['alignment.py','blocked.py','onset.py']:reuse('w42',script,[])
elif mode=='gesture':
    assert prior is not None
    reuse('w41','read.py',['--app-only'])
    reuse('w41','native_order.py',[str(prior)])
else:raise ValueError(mode)
