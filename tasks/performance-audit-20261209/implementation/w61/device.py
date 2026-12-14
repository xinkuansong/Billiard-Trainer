"""Arm exactly one new combination, leaving the two pre-existing cells untouched."""
from pathlib import Path
import sys
here=Path(__file__).resolve().parent
d=Path(sys.argv[1])/sys.argv[3]
assert not d.exists()
def edit(s,x,y):
    assert s.count(x)==1,(x,s.count(x))
    return s.replace(x,y)
body=(here.parent/'w59/collect.py').read_text().replace('W59','W61').replace('w59','w61')
body=edit(body,"assert mode in ('baseline','cached')","assert mode in ('surface','page')\nuseDirect = mode=='surface'")
body=edit(body,"shutil.copy2(__file__,ev/'collect.py')","(ev/'collect.py').write_text(body)")
body=edit(body,"(['-cache59'] if mode=='cached' else [])","(['-daily.directRenderingTrial'] if useDirect else ['-w61Page'])")
body=edit(body,"'-daily.directRenderingTrial' not in args","('-daily.directRenderingTrial' in args)==useDirect and ('-w61Page' in args)!=useDirect")
body=edit(body,"raw['native'] and not raw['direct'] and raw['cached']==(mode=='cached')","raw['native']!=useDirect and raw['direct']==raw['finalDirect61']==useDirect and raw['page61']!=useDirect and not raw['cached']")
exec(compile(body,str(here/'device.py'),'exec'),{'body':body,'__file__':str(here/'device.py')})
