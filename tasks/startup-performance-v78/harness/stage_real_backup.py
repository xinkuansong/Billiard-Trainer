#!/usr/bin/env python3
"""Offline-only copy: source backup unchanged, no credentials/network state staged."""
from pathlib import Path
import json,hashlib,os,plistlib,subprocess
root=Path(__file__).resolve().parents[3];r=json.loads((root/'tasks/startup-performance-v78/run.json').read_text())
backup=root/'output/private-device-backups/v78-20261130-quiescent';manifest=json.loads((backup/'manifest.json').read_text())['files']
udid=os.environ['QIUJI_SIMULATOR_UDID'];b=Path.home()/'Library/Developer/CoreSimulator/Devices'/udid/'data/Containers/Data/Application'
c=[p.parent for p in b.glob('*/.com.apple.mobile_container_manager.metadata.plist') if plistlib.loads(p.read_bytes()).get('MCMMetadataIdentifier')=='com.youbilliards.cuephys.v78tests'];assert len(c)==1
out=c[0]/'Documents/v78-real-backup'
if out.exists():
 assert not (out/'staged.json').exists(), 'Never overwrite a successfully staged input'
 archived=out.with_name('v78-real-backup-preflight-failed');assert not archived.exists();out.rename(archived)
out.mkdir(mode=0o700)
source=backup/'container/Library/Application Support';identity={}
for name in ['default.store','default.store-wal']:
 p=source/name
 if not p.exists():continue
 assert p.is_file()
 rel=str(p.relative_to(backup/'container'));sha=hashlib.file_digest(p.open('rb'),'sha256').hexdigest();assert sha==manifest[rel]['sha256']
 identity[p.name]=sha
 for kind in ['original','working']:
  dest=out/kind;dest.mkdir(mode=0o700,exist_ok=True);q=dest/p.name;subprocess.run(['cp','-c',str(p),str(q)],check=True);q.chmod(0o600)
receipt={'scope':'offline database-only copy; no account credentials or real sync; backup unchanged','sha256':identity,'sharedMemory':'SHM is regenerated in the isolated copy; original DB and WAL match the stopped-backup manifest','sourceBackup':str(backup),'destination':str(out)}
(out/'staged.json').write_text(json.dumps(receipt,indent=2));(Path(r['evidence'])/'real-backup-staged.json').write_text(json.dumps(receipt,indent=2));print('Verified and staged database only')
