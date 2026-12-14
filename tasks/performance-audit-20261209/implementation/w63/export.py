"""Extract Power Profiler tables. Originals and failures are retained next to the trace."""
from pathlib import Path
import sys,os,json,subprocess,xml.etree.ElementTree as ET
d=Path(sys.argv[1]).resolve()
toc=ET.parse(d/'toc.xml')
schemas=sorted({t.get('schema') for t in toc.iter('table') if t.get('schema')})
print(schemas)
for name in sys.argv[2:]:
    assert name in schemas
    p=d/(name+'.xml')
    if not p.exists():
        with (d/(name+'.export.log')).open('w')as log:
            rc=subprocess.run(['xcrun','xctrace','export','--input',d/'power.trace','--xpath','/trace-toc/run[@number="1"]/data/table[@schema="'+name+'"]','--output',p],stdout=log,stderr=subprocess.STDOUT,env=dict(os.environ,LIBDISPATCH_COOPERATIVE_POOL_STRICT='1')).returncode
            if rc:print(name,rc);continue
    a=ET.parse(p)
    print(name,sum(1 for _ in a.iter('row')), [n.get('mnemonic') or n.findtext('mnemonic') for n in a.iter('col')])
