"""Move only exported tables into the evidence directory. Read an APFS clone, retain the source."""
from pathlib import Path
import json,sys,subprocess,shutil
h=Path(__file__).resolve().parent
d=Path(sys.argv[1]).resolve()
assert shutil.disk_usage(d).free>5*1024**3
source=(h.parent/'w51/export.py').read_text()
exec(source[:source.index('schemas={')])
schemas={t.get('schema','') for t in toc.findall('.//table')}
want=['os-signpost','metal-io-surface-access','ca-client-present-request','metal-application-command-buffer-submissions',
      'metal-gpu-intervals','metal-command-buffer-completed','display-surface-swap','display-surface-queue','display-vsyncs-interval',
      'thread-state','context-switch-sample','context-switch','time-profile']
print('not available',set(want)-schemas,flush=True)
print('thread data',sorted(k for k in schemas if 'thread' in k or 'switch'in k),flush=True)
for name in want:
    if name not in schemas:continue
    if shutil.disk_usage(d).free<5*1024**3:break
    try:export(name,['--xpath',f'/trace-toc/run[@number="1"]/data/table[@schema="{name}"]'])
    except (subprocess.CalledProcessError,subprocess.TimeoutExpired) as e:print(name,e,flush=True)
