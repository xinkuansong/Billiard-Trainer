import json,re,sys
from pathlib import Path
root=Path(sys.argv[1]); records=[]
for test in json.loads((root/'attachments/manifest.json').read_text()):
    rows=[]
    for a in test['attachments']:
        p=root/'attachments'/a['exportedFileName'];name=a['suggestedHumanReadableName']
        if p.suffix != '.txt' or 'state' not in name:continue
        s=p.read_text(); m=re.search(r'livePreviewDeliveries=(\d+)',s)
        if m: rows.append(dict(name=name,time=a['timestamp'],deliveries=int(m.group(1))))
    rows.sort(key=lambda r:r['time'])
    for i,row in enumerate(rows):
        if any(x in row['name'] for x in ['continuous-spinPad','continuous-shotStage']):
            prev=rows[i-1]
            records.append(dict(name=row['name'].split('_0_')[0],control=('aimWheel' if 'aimWheel' in row['name'] else 'powerBar' if 'powerBar' in row['name'] else 'spinPad'),deliveries=row['deliveries']-prev['deliveries'],secondsBetweenAttachments=round(row['time']-prev['time'],3)))
(root/'delivery-summary.json').write_text(json.dumps(records,ensure_ascii=False,indent=2))
print(json.dumps(records,ensure_ascii=False,indent=2))
