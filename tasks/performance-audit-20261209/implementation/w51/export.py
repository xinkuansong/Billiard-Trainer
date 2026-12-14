"""Read from an APFS clone. Do not change the recorded trace or the app environment."""
from pathlib import Path
import os,sys,subprocess,json
from xml.etree import ElementTree as ET
dst=Path(sys.argv[1]).resolve()
record=dst/'first.trace'
clone=dst/'read.trace'
if not clone.exists():subprocess.run(['cp','-cR',record,clone],check=True)
def export(name,args):
    target=dst/(name+'.xml')
    if not target.exists():
        temp=dst/('out-'+name+'.xml')
        with (dst/(name+'.log')).open('w') as log:
            subprocess.run(['xcrun','xctrace','export','--input',str(clone),'--output',str(temp),*args],stdout=log,stderr=subprocess.STDOUT,check=True,timeout=130,env=dict(os.environ,LIBDISPATCH_COOPERATIVE_POOL_STRICT='1'))
        temp.rename(target)
    print(name,target.stat().st_size,flush=True)
    return target
toc=ET.parse(export('toc',['--toc']))
pid=json.loads((dst/'state.json').read_bytes())['pid']
assert any(r.get('pid')==str(pid) for r in toc.iter()),pid
schemas={t.get('schema','') for t in toc.findall('.//table')}
for schema in sys.argv[2:] or ['os-signpost','metal-io-surface-access','ca-client-present-request','metal-application-command-buffer-submissions','metal-object-dependency-chain-display','displayed-surfaces-interval','display-surface-swap','display-vsyncs-interval']:
    assert schema in schemas,schema
    export(schema,['--xpath',f'/trace-toc/run[@number="1"]/data/table[@schema="{schema}"]'])
