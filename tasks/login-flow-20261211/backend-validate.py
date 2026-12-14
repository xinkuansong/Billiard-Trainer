import argparse, os, subprocess
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--work',required=True);p.add_argument('--evidence',required=True);a=p.parse_args()
work=Path(a.work);ev=Path(a.evidence);root=Path(__file__).resolve().parents[2]
env=os.environ.copy();env.update(NODE_ENV='test',AUTH_TEST_RUNTIME=str(work/'runtime'),AUTH_TEST_WORK=str(work),AVATAR_STORAGE_DIR=str(work/'avatars'),MONGOMS_DOWNLOAD_DIR=str(work/'mongo-binaries'))
with (ev/'install.log').open('w') as out:
 subprocess.run(['npm','install','--prefix',str(work/'runtime'),'--no-audit','--no-fund','mongodb-memory-server@10'],env=env,stdout=out,stderr=subprocess.STDOUT,check=True)
(ev/'runtime-lock.json').write_bytes((work/'runtime/package-lock.json').read_bytes())
with (ev/'integration.log').open('w') as out:
 result=subprocess.run(['node','--test','backend/test/support/authSessionsIntegration.cjs'],cwd=root,env=env,stdout=out,stderr=subprocess.STDOUT)
raise SystemExit(result.returncode)
