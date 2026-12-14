#!/usr/bin/env python3
"""Stage independently verified post-retention inputs; preserve original/failed profiles."""
from pathlib import Path
import hashlib,json,os,plistlib,sqlite3,subprocess
root=Path(__file__).resolve().parents[3]
r=json.loads((root/'tasks/startup-performance-v78/run.json').read_text()); e=Path(r['evidence'])
udid=os.environ['QIUJI_SIMULATOR_UDID']
b=Path.home()/'Library/Developer/CoreSimulator/Devices'/udid/'data/Containers/Data/Application'
containers=[p.parent for p in b.glob('*/.com.apple.mobile_container_manager.metadata.plist') if plistlib.loads(p.read_bytes()).get('MCMMetadataIdentifier')=='com.youbilliards.cuephys.v78native']
assert len(containers)==1
out=e/'w4-v782-verified-native-inputs.json';assert not out.exists()
audit=e/'w4-v782-native-read01/independent-replay-difference.json'
assert all(v['exit']==0 for v in json.loads(audit.read_text()).values())
items=[]
for meta,db,name in [
 ('w3-frozen-D1','w4-v782-native-read01/v9-v78-w3-r3-1280','v9-v78-v782-read-D1-1280'),
 ('w4-frozen-L3-ready','r2-frozen-L3-cleaned','v9-v78-v782-read-L3-snake-combined-32850')]:
 origin=e/db; con=sqlite3.connect('file:'+str(origin/'default.store')+'?mode=ro',uri=True)
 marker=con.execute("select ZSUMMARY from ZTRAININGREADRECORD where ZKEY like '%PracticeReplayRetentionV1%'").fetchall();con.close()
 assert len(marker)==1 and json.loads(marker[0][0])['complete'] is True
 dest=containers[0]/'Documents/v76'/name;assert not dest.exists();dest.mkdir(parents=True)
 copied={}
 # These are original immutable generator expectations, not rewritten expected results.
 for p in (e/meta).iterdir():
  if p.name.startswith(('v78-', 'default.store')):continue
  subprocess.run(['cp','-cR',str(p),str(dest/p.name)],check=True)
 for p in origin.glob('default.store*'):
  subprocess.run(['cp','-cR',str(p),str(dest/p.name)],check=True)
 for p in dest.rglob('*'):
  if p.is_file():copied[str(p.relative_to(dest))]=hashlib.file_digest(p.open('rb'),'sha256').hexdigest()
 items.append({'metadata':str(e/meta),'auditedDatabase':str(origin),'destination':str(dest),'sha256':copied})
out.write_text(json.dumps({'scope':'new synthetic post-retention inputs, prior expectations/failed profiles untouched; same strict business hash checks on new baseline','items':items},indent=2))
print(out)
