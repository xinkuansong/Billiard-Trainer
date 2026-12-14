"""Process already-recorded data. Keep coverage changes and quarantine invalid comparisons."""
import sys,hashlib,json,shutil
import numpy as np
from pathlib import Path
root=Path('output/local-test-runs')/sys.argv[1]
ev=root/'evidence'
work=root/'work'
sha=lambda b:hashlib.sha256(b).hexdigest()
src=(ev/'source11.py').read_text()
body=src[src.index("run=json.loads((ev/'sweep-time.json'"):]
body=body.replace('assert np.array_equal(a[:,3],b[:,3])','coverage=int(np.count_nonzero(a[:,3]!=b[:,3]))').replace('dict(peak=float(err.max())','dict(coverage=coverage,peak=float(err.max())')
exec(body)
for k in out[0]:
    print(k,sum(z[k]['coverage'] for z in out.values()),max(z[k]['peak'] for z in out.values()))
