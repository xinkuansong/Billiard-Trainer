import subprocess as sp,os,shutil,json
from pathlib import Path
here=Path(__file__).resolve().parent
work,ev=[Path(os.environ['QIUJI_TEST_'+k]) for k in ('WORK','EVIDENCE')]
for n in ('probe.swift','probe.py'):shutil.copyfile(here/n,ev/n)
compiler=['xcrun','swiftc','-suppress-warnings','-module-cache-path',str(work/'cache'),str(ev/'probe.swift'),'-o',str(work/'test')]
sp.run(compiler,check=True)
for tag in ['control','write','read_write']:
    p=sp.run([work/'test',tag],timeout=30,env=dict(os.environ,MTL_DEBUG_LAYER='1'),stdout=sp.PIPE,stderr=sp.STDOUT)
    (ev/(tag+'.log')).write_bytes(p.stdout)
    print(tag,p.returncode,p.stdout.decode(errors='replace')[-500:],flush=True)
