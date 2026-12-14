"""Copy only validated numerical evidence into the W3 package. Leave xcresults locally."""
import json
import shutil
import sys
from pathlib import Path
from matrix import read,sha,require
from verify_matrix import verify

e, dest = map(Path,sys.argv[1:])
require(not dest.exists() or not any(dest.iterdir()),'refusing to overwrite an existing export')
dest.mkdir(parents=True,exist_ok=True)
for name in ('shards.json','matrix.jsonl.gz','replay.json','sources.sha256'):
    shutil.copyfile(e/name,dest/name)
meta = {name: read(e/(name+'.json')) for name in ('seed','resume','matrix')}
meta['run'] = e.parent.name
meta['tests'] = [read(e/(stage+'.summary.json')) for stage in ('Seed','Resume','Matrix','Replay')]
meta['toolchain'] = (e/'toolchain.txt').read_text()
meta['manifestSHA'] = sha((e/'sources.sha256').read_bytes())
meta['compiledSHA'] = sha((e/'compiled.swift').read_bytes())
require(sha((e/'sources.sha256').read_bytes()+meta['toolchain'].encode())==meta['matrix']['build'],'frozen source')
(dest/'run.json').write_text(json.dumps(meta,ensure_ascii=False,indent=2)+'\n')
verify(dest)
