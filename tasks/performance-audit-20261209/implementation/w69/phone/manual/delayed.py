"""Accept a changed container after a timed-out upload only with fresh matching live journal receipts.
Never reinstall over a late success. Check the independent bundle ID before any launch."""
from gate import *
import gate as g
import time
ev=g.ev=out/'device'
prior,=read(ev/'timeout180/version.json')['result']['apps']
updated,=read(ev/'version.json')['result']['apps']
assert prior['bundleIdentifier']==updated['bundleIdentifier']==bid
assert prior['bundleContainerPath']!=updated['bundleContainerPath']
assert 'timeout of 180' in (ev/'timeout180/install.log').read_text()
assert (ev/'installed.txt').read_text()==(ev/'before.txt').read_text()==(ev/'timeout180/before.txt').read_text()
base=Path((out/'run.txt').read_text().strip())
identity=read(base/'evidence/app.json')
assert identity['id']==bid and identity['sha'].startswith('c7ee5fca')
if (base/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app/CuePhys').exists():
    assert hashlib.sha256((base/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app/CuePhys').read_bytes()).hexdigest()==identity['sha']
assert read(base/'run.json')['evidence_sha256']['hands.patch']==hashlib.sha256((base/'evidence/hands.patch').read_bytes()).hexdigest()
save(ev/'changed.json',dict(bid=bid,attemptedBinary=identity['sha'],timeout=True,secondUpload=False,bundleChanged=True,
     oldPath=prior['bundleContainerPath'],newPath=updated['bundleContainerPath'],inventoryUnchanged=True))
def launchCheck():
    device(ev/'current.txt','info apps','--bundle-id',bid,'--include-container-paths','--json-output',str(ev/'current.json'))
    assert read(ev/'current.json')['result']['apps']==[updated]
def receipt(tag,folder=None):
    folder=folder or tag
    success=read(ev/folder/'confirmed.json')
    assert success['head']['mode']==tag
    pid=success['head']['pid']
    proc=device(ev/(folder+'-identity.txt'),'info processes','--search','CuePhys.app/CuePhys')
    assert any(line.split()[0]==str(pid) and line.strip().endswith(updated['bundleContainerPath']+'/CuePhys.app/CuePhys')for line in proc.splitlines()if line.strip())
    assert success['head']['seq']>=1
    if tag=='manual':
        save(ev/('retained.json' if folder==tag else folder+'-retained.json'),dict(id=bid,display=updated['name'],allExistingPreserved=True,attemptedSHA=identity['sha'],
             timedOut=True,confirmedBy='live process and new journal',mode=tag,pid=pid))
if __name__=='__main__':launchCheck()
