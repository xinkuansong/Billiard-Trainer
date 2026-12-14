"""Continue after a CPU-load timeout. Never replay the completed image pass."""
from stage import *
job='8a871307f1ec4f07b03ea481211fd786'
assert b'no quiet window' in sealed('command.log',job)
assert len(json.loads(sealed('W30-cpu.json',job)))==420
assert not (Path('output/local-test-runs')/job/'evidence/W30.json').exists()
assert sealed('main.swift',job).decode()==source()
assert sealed('stage.py',job)==(here/'stage.py').read_bytes()
for tag,s in shader('W30').items():assert s.encode()==sealed('W30-'+tag+'.surface',job)
assert b'Validation Enabled' in sealed('W30check.log',job)
v=json.loads(sealed('W30-remaining.json',job))
assert v['hashes']['restored']==v['hashes']['0'] and len(v['rows'])==121
assert max(r['maxCode'] for r in v['rows'] if r['mode']=='correct')<=1
s=(here/'stage.py').read_text()
exec(once(s,"for mode in ['check','time']:","for mode in (['time'] if route=='W30' else ['check','time']):").split("if __name__")[0])
launch(source(),shader,['resume.py'],[])
