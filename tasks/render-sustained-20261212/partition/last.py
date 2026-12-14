from stage import *
job='3e1a1e5fcb6241e49405ffd974d4f13b'
assert b'no quiet window' in sealed('command.log',job)
assert len(json.loads(sealed('B3-cpu.json',job)))==420
assert not (Path('output/local-test-runs')/job/'evidence/B3.json').exists()
assert sealed('main.swift',job).decode()==source()
for tag,s in shader('B3').items():assert s.encode()==sealed('B3-'+tag+'.surface',job)
assert b'Validation Enabled' in sealed('B3check.log',job)
v=json.loads(sealed('B3-remaining.json',job))
assert v['hashes']['restored']==v['hashes']['0'] and len(v['rows'])==121
assert max(r['maxCode'] for r in v['rows'] if r['mode']=='correct')<=1
s=(here/'stage.py').read_text()
exec(once(s,"for mode in ['check','time']:","for mode in ['time']:").split("if __name__")[0])
launch(source(),shader,['last.py'],['B3'])
