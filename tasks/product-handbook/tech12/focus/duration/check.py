"""From repo root. Verify archived score evidence only, print ordered TSV."""
import hashlib, json, re
from pathlib import Path

base = Path('output/product-handbook/tech12/plus/edge')
review = base / 'review-edge'
manifest = json.loads((base/'manifest-edge.json').read_text())['files']
for name in ['ActiveTrainingViewModel', 'TrainingSummaryView', 'TrainingDetailView',
             'TrainingCompletionDraft', 'TrainingDataEditorView']:
    path, = [k for k in manifest if k.endswith('/'+name+'.swift')]
    assert hashlib.sha256(Path(path).read_bytes()).hexdigest() == manifest[path]['sha256']
log = (base/'remote-edge/evidence/tests.log').read_text().splitlines()
assert "testBookScoreReturnCommitEditAndStatistics]' passed" in log[9007]
frames = {}
for item in json.loads((review/'frames.json').read_text()):
    name=item['name']
    if not name.startswith('score-'): continue
    assert name not in frames
    frames[name]=item['fn']
    assert hashlib.sha256((review/'all'/item['fn']).read_bytes()).hexdigest()==item['sha']
assert len(frames)==28
print('log_line','test_s','frame','tree','png','display','rows',sep='\t')
seen=[]
for line_no,line in enumerate(log[8448:9008],8449):
    found=re.search(r"t = +([\d.]+)s Added attachment named '(score-.*)-tree'",line)
    if not found: continue
    time,key=found.groups()
    seen.append(key)
    file=frames[key+'-tree']
    s=(review/'all'/file).read_text()
    data=''
    if key in ('score-invalid','score-retained','score-corrected'):
        display='训练时间 00:00:04'
        assert "identifier: 'activeTraining.timer', label: '"+display+"'" in s
        assert "identifier: 'activeTraining.timerToggle', label: '继续计时'" in s
        data=re.findall(r"label: '杆(\d+), (\d+/\d+)球'",s)
        assert data==[(str(i),'0/15' if i>1 else '2/15' if 'corrected' in key else '2/1') for i in range(1,8)]
    elif key.startswith('score-statistics'):
        display='0、分钟'
        assert '1 天 · 12 组' in s and display in s
    elif key in ['score-summary','score-failed']:
        display='不足 1 分钟'
        assert "label: '训练时长', value: "+display in s
    else:
        display='12 组 · 0 分钟 · 22:39-22:39'
        assert s.count("identifier: 'history.drill'")==1 and display in s
    if key in ['score-summary','score-failed','score-retry-detail','score-edited']:
        summary=key in ['score-summary','score-failed']
        labels=re.findall(r"StaticText, .*?label: '([^']+)'",s)
        data=[]
        for i,t in enumerate(labels):
            match=re.fullmatch(r'第 *(\d+) *组',t)
            if match: data.append((title,int(match[1]),labels[i+1]))
            if t in ('半台直线球','定杆停点'): title=t
        warm=[('半台直线球',i,'0/10') for i in range(1,6)]
        focus=[('定杆停点',i,'0/15' if i>1 else '4/15' if key=='score-edited' else '2/15') for i in range(1,8)]
        assert data==(focus+warm if summary else warm+focus),key
    if key.startswith('score-editor'):
        secs=[l for l in s.splitlines() if "identifier: 'editSetDuration_" in l]
        assert len(secs)==12 and all('value:' not in l for l in secs)
        data=re.findall(r"identifier: 'editSetMade_(\d+)'.*?value: (\d+)",s)
        made='99' if key.endswith(('invalid','rejected')) else '4' if key.endswith('corrected') else '2'
        assert data==[(str(i),'0') for i in range(1,6)]+[(str(i),made if i==1 else '0') for i in range(1,8)]
    print(line_no,time,key,file,frames[key],display,' '.join('/'.join(map(str,row)) for row in data),sep='\t')
assert len(set(seen))==14
