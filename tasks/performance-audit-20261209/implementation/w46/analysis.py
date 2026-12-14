"""Reuse the W45 extraction rules on the new evidence only."""
from pathlib import Path
import sys
h=Path(__file__).resolve().parent
source=h.parent/'w45'
mode=sys.argv[1]
base,root=sys.argv[2:4]
def call(file,*argv):
    path=source/(file+'.py')
    sys.argv=[str(path),*argv]
    code=path.read_text()
    if file=='metrics':
        code=code.replace('loupe=w[','delivery=w[').replace("'loupe',","'delivery',")
    exec(compile(code,str(path),'exec'),dict(__file__=str(h/path.name),__name__='__main__'))
if mode in ('control','isolated'):
    call('metrics',base,mode)
    call('bounds',mode)
    call('early',root,mode)
elif mode=='joint':
    call('groups')
    call('reads',root)
else:raise ValueError(mode)
