"""Read the four new native attachments. Make review thumbnails in a managed work directory."""
from pathlib import Path
import json,hashlib,struct,subprocess,os,sys
folder=Path(sys.argv[1])/'attachments'
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
record={}
for test in json.loads((folder/'manifest.json').read_bytes()):
    for row in test['attachments']:
        key=row['suggestedHumanReadableName'].split('_')[0]
        if key not in ('ready-firstPerson','ready-thirdPerson','released-firstPerson','released-thirdPerson'):
            continue
        assert not row['isAssociatedWithFailure'] and key not in record
        p=folder/row['exportedFileName']
        raw=p.read_bytes()
        assert raw[:8]==b'\x89PNG\r\n\x1a\n' and len(raw)>100000
        w,h=struct.unpack_from('>II',raw,16)
        assert sorted((w,h))==[2064,2752]  # fixed hardware raster, verify stage orientation separately
        thumb=ev/(key+'.png')
        subprocess.run(['sips','-Z','720',str(p),'--out',str(thumb)],stdout=subprocess.DEVNULL,check=True)
        record[key]=dict(path=str(p),width=w,height=h,bytes=len(raw),sha=hashlib.sha256(raw).hexdigest(),
                         device=row['deviceId'],timestamp=row['timestamp'])
assert len(record)==len(set(v['sha'] for v in record.values()))==4
assert len(set(v['device'] for v in record.values()))==1
(ev/'images.json').write_text(json.dumps(record,indent=2))
print('Four unique native captures',w,h,ev)
