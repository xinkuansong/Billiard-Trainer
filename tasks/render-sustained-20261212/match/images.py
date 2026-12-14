"""Inspect existing XCUITest screenshots without launching the app."""
import os,sys,json,struct,hashlib,subprocess
from pathlib import Path

if not __debug__:
    raise RuntimeError("Requires assertions")
root=Path(sys.argv[1])
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
names={f'{a}-{b}Person-{c}' for a in ('ready','released') for b in ('first','third') for c in ('fast','held')}
uid=json.loads((root/'identity.json').read_text())['udid']
found={}
for test in json.loads((root/'attachments/manifest.json').read_text()):
    for row in test['attachments']:
        k=row['suggestedHumanReadableName'].split('_')[0]
        if k not in names: continue
        p=root/'attachments'/row['exportedFileName']
        raw=p.read_bytes()
        assert k not in found and not row['isAssociatedWithFailure'] and row['deviceId']==uid
        assert raw[:8]==b'\x89PNG\r\n\x1a\n' and sorted(struct.unpack_from('>II',raw,16))==[2064,2752]
        found[k]=dict(path=str(p),sha=hashlib.sha256(raw).hexdigest(),t=row['timestamp'])
        subprocess.run(['sips','-Z','480',str(p),'--out',str(ev/(k+'.png'))],stdout=subprocess.DEVNULL,check=True)
assert set(found)==names
for k,v in found.items():
    if not k.startswith('ready-'):continue
    end=found[k.replace('ready-','released-')]
    assert v['sha']!=end['sha'] and v['t']<end['t']
(ev/'images.json').write_text(json.dumps(found,indent=2))
print(len(found),'verified files')
