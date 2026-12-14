#!/usr/bin/env python3
"""Freeze the independently audited cleaned synthetic DB and stage native controls."""
from pathlib import Path
import os, json, plistlib, sqlite3, subprocess, shutil

r=Path(__file__).resolve().parents[3]
run=json.loads((r/'tasks/startup-performance-v78/run.json').read_text())
evidence=Path(run['evidence']); udid=os.environ['QIUJI_SIMULATOR_UDID']
data=Path.home()/'Library/Developer/CoreSimulator/Devices'/udid/'data/Containers/Data/Application'
def container(bundle):
    matches=[p.parent for p in data.glob('*/.com.apple.mobile_container_manager.metadata.plist')
             if plistlib.loads(p.read_bytes()).get('MCMMetadataIdentifier')==bundle]
    assert len(matches)==1
    return matches[0]
source=container('com.youbilliards.cuephys.v78tests')/'Documents/v78-r2-L3'
report=json.loads((source/'result.json').read_text())
assert report['rawIntegrityPassed'] and report['summaryCount']==32850 and report['reopenScanned']==0
# Do not suppress the separate known statistics failure in the stage receipt.
original=sqlite3.connect('file:'+str(source/'original/default.store')+'?mode=ro',uri=True)
working=sqlite3.connect('file:'+str(source/'working/default.store')+'?mode=ro',uri=True)
columns=[row[1] for row in original.execute('pragma table_info(ZTRAININGREADRECORD)') if row[1]!='Z_OPT']
select=','.join('"'+c+'"' for c in columns)
old={row[columns.index('ZKEY')]:row for row in original.execute('select '+select+' from ZTRAININGREADRECORD')}
new={row[columns.index('ZKEY')]:row for row in working.execute('select '+select+' from ZTRAININGREADRECORD')}
assert all(new.get(key)==row for key,row in old.items()), 'Every old summary/cursor must remain byte-identical'
extra=set(new)-set(old)
assert len(extra)==1 and all('PracticeReplayRetentionV1' in key for key in extra)
sizes={}
for name,connection,folder in [('before',original,'original'),('after',working,'working')]:
    sizes[name]={'payloadBytes':connection.execute('select sum(length(ZSOURCEPAYLOADSNAPSHOT)) from ZTRAININGSESSION').fetchone()[0],
                 'pageCount':connection.execute('pragma page_count').fetchone()[0],
                 'freePages':connection.execute('pragma freelist_count').fetchone()[0],
                 'files':{p.name:p.stat().st_size for p in (source/folder).glob('default.store*') if p.is_file()}}
original.close();working.close()
dest=evidence/'r2-frozen-L3-cleaned'
assert not dest.exists()
subprocess.run(['cp','-cR',str(source/'working'),str(dest)],check=True)
shutil.copy2(source/'result.json',dest/'replay-audit.json')
native=container('com.youbilliards.cuephys.v78native')/'Documents/v76'
destinations=[]
for mode in ['control','restore']:
    profile=native/('v9-v78-r2-live-'+mode+'-32850')
    assert not profile.exists()
    subprocess.run(['cp','-cR',str(dest),str(profile)],check=True)
    subprocess.run(['cp','-cR',str(evidence/'w4-frozen-D2'),str(profile/'remote')],check=True)
    destinations.append(str(profile))
receipt={'source':str(source),'frozen':str(dest),'destinations':destinations,'allOldDerivedRowsIdentical':len(old),
         'maintenanceMarkersAdded':len(extra),'sizes':sizes,'statisticsEqual':report['statisticsEqual'],
         'scope':'synthetic only; pre-cleaned controls for ten-minute restore comparison; separate cleanup test retained'}
(evidence/'r2-native-staged.json').write_text(json.dumps(receipt,indent=2))
print(json.dumps(receipt,indent=2))
