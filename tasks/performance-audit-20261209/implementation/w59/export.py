"""Retain the raw app result, and export the new trace from a clone using W51."""
import sys,json,subprocess
from pathlib import Path
p=Path(__file__).resolve().parent.parent/'w51'
src=Path(sys.argv[1]).resolve()
d=src/'timing'
d.mkdir(exist_ok=True)
if not (d/'first.trace').exists():(d/'first.trace').symlink_to(src/'first.trace')
raw=json.loads((src/'state.json').read_bytes())
assert raw['status']=='gesture' and not raw['direct'] and raw['native']
x=[e for e in raw['events'] if e['type']=='aim']
raw['samples']=[dict(n=1,release=raw['release'],inputs=[{'sent':e['t']}for e in x])]
(d/'state.json').write_text(json.dumps(raw))
for schemas in [[],['display-surface-queue','metal-gpu-intervals','metal-command-buffer-completed','metal-driver-intervals','metal-object-dependency-chain-driver']]:
    subprocess.run([sys.executable,'-B',p/'export.py',d,*schemas],check=True)
