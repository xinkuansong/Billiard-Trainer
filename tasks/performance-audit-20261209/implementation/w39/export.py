"""Export from a clone only. Use the diagnostic stage dir, then zero or more schema names."""
import json, os, sys, subprocess
from pathlib import Path
from xml.etree import ElementTree as et
out=Path(sys.argv[1]).resolve()
ev=Path((out/'run.txt').read_text().strip())/'evidence'
clone=out/'first.trace'
if not clone.exists():
    subprocess.run(['cp','-cR',str(ev/'first.trace'),str(clone)],check=True)
def export(name,args):
    file=out/(name+'.xml')
    if not file.exists():
        with (out/(name+'.log')).open('w') as log:
            subprocess.run(['xcrun','xctrace','export','--input',str(clone),'--output',str(file),*args],
                           stdout=log,stderr=subprocess.STDOUT,check=True,timeout=140,
                           env=dict(os.environ,LIBDISPATCH_COOPERATIVE_POOL_STRICT='1'))
    print(name,file.stat().st_size,flush=True)
    return file
toc=et.parse(export('toc',['--toc']))
tables=toc.findall('.//table')
schemas=sorted({t.get('schema','') for t in tables})
if not sys.argv[2:]:
    print(schemas)
    if (ev/'T1/done.json').exists():
        pid=json.loads((ev/'T1/done.json').read_text())['pid']
        print(pid,[(t.tag,t.attrib) for t in toc.iter() if t.get('pid')==str(pid)][:2])
for schema in sys.argv[2:]:
    assert schema in schemas
    export(schema,['--xpath',f'/trace-toc/run[@number="1"]/data/table[@schema="{schema}"]'])
