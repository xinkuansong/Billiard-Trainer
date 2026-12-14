"""Apply exactly the T1 pairing rules to G1. Keep G1 results separate."""
from pathlib import Path
import json,sys,subprocess,hashlib
from xml.etree import ElementTree as ET
h=Path(__file__).resolve().parent
prev=h.parent/'w39'
dst=Path(sys.argv[1])
ev=Path((dst/'run.txt').read_text().strip())/'evidence'
assert ev.parent.name!=json.loads((prev/'T1.json').read_text())['run']
def check_poi():
    tree=ET.parse(dst/'os-signpost.xml')
    idx={e.get('id'):e for e in tree.iter() if e.get('id') is not None}
    def at(e):return idx[e.get('ref')] if 'ref' in e.attrib else e
    cols=[e.text for e in tree.findall('./node/schema/col/mnemonic')]
    assert len(cols)==13 and cols[0]=='time'
    tracks=[]
    for n in tree.iter('node'):
        events=[]
        for r in n.findall('row'):
            assert len(r)==len(cols)
            v=dict(zip(cols,map(at,r)))
            if v['name'].text=='WakeFrame':
                assert v['category'].text=='PointsOfInterest'
                events.append(tuple((v[k].text,v[k].get('fmt'))for k in ['time','thread','process','message','category','subsystem','name']))
        if events:tracks.append(events)
    assert tracks and all(t==tracks[0] for t in tracks)
    print('Identical POI tracks',len(tracks),'events per track',len(tracks[0]))
    return cols
def run(script):
    # Only the result directory changes. The isolated app retains T1's folder and command labels.
    source=prev/script
    code=source.read_text()
    assert code.count('home=Path(__file__).resolve().parent')==1
    code=code.replace('home=Path(__file__).resolve().parent','home=output_dir')
    if script=='system.py':
        cols=check_poi()
        # Multi-table XML has one shared schema. Only take one verified identical POI stream.
        token="if not labels:continue"
        assert code.count(token)==1
        code=code.replace(token,"""if name=='os-signpost':
            labels="""+repr(cols)+"""
            if not any(at(r[6]).text=='WakeFrame' for r in n.findall('row')):continue
        if not labels:continue""").replace('            yield dict(zip(labels,[at(q) for q in r]))',"""            yield dict(zip(labels,[at(q) for q in r]))
        if name=='os-signpost':return""")
    exec(compile(code,str(source),'exec'),dict(__file__=str(source),output_dir=h))
if '--join-only' not in sys.argv:run('onset.py')
schemas=json.loads((prev/'system.json').read_text())['schemas']+['metal-resource-allocations','metal-current-allocated-size',
        'metal-wired-sysmem-level-interval','metal-object-label','metal-residency-set-interval','metal-residency-set-resource-event']
subprocess.run([sys.executable,'-B',str(prev/'export.py'),str(dst),*schemas],check=True)
run('system.py')
subprocess.run([sys.executable,'-B',str(h/'memory.py'),'G1',str(dst)],check=True)
