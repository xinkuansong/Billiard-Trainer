"""Same timing chain for two opt-ins. Renderer and host must agree before and after."""
from pathlib import Path
import json,sys,subprocess
h=Path(__file__).resolve().parent
old=h.parent/'w59'
d=Path(sys.argv[1]).resolve()
assert d.name in ('page','surface')
r=json.loads((d/'state.json').read_bytes())
direct=d.name=='surface'
assert r['status']=='gesture' and r['direct']==r['finalDirect61']==direct
assert r['native']!=direct and r['page61']!=direct and r['msaa'] and r['rate']==60 and not r['cached']
assert all(v['native']!=direct for v in r['frames']if v['event']in ('will','did'))
for name,src in [('export',d),('join',d/'timing')]:
    body=(old/(name+'.py')).read_text().replace('w59checks','w61checks')
    if name=='export':
        body=body.replace("not raw['direct'] and raw['native']","raw['direct']=="+str(direct)+" and raw['native']!="+str(direct))
    else:
        body=body.replace("assert not raw['direct'] and raw['native']","assert raw['direct']=="+str(direct)+" and raw['native']!="+str(direct))
        body=body.replace("exec(compile(a,str(p/'link.py')","a=edit(a,\"int(fmt(m,'message').split(' ')[-1])\",\"int(fmt(m,'message').split(' ')[-1].replace(',', ''))\")\nexec(compile(a,str(p/'link.py')")
    path=old/(name+'.py')
    with (d/(name+'.log')).open('w')as log:
        subprocess.run([sys.executable,'-B','-u','-c','__file__='+repr(str(path))+'\n'+body,str(src)],check=True,stdout=log,stderr=subprocess.STDOUT)
subprocess.run([sys.executable,'-B',h/'steady.py',d,h/(d.name+'.json')],check=True)
