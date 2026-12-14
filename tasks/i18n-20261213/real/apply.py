"""Translate visible copy only in the disposable simulator clone."""
from pathlib import Path
import sys,json,difflib
n=Path(__file__).resolve().parent
lang,ws,dest=sys.argv[1:]
w=Path(ws).resolve()
base=w/'base'
app=w/'src/CuePhys'
assert w.name=='work' and base.is_dir() and app.is_dir() and (app/'Features').is_dir()
idx=['zh-Hans','zh-Hant','en'].index(lang)
pairs={}
for row in (n/'phrases.tsv').read_text().splitlines():
    if not row: continue
    v=row.split('\t')
    assert len(v)==3,row
    pairs[v[0]]=v[idx]
data=json.loads(next(base.rglob('drill_c010.json')).read_text())
guide=json.loads((n.parent/'native/Guide.json').read_text())
titles=['principle','setup']+['shot']*7+['trouble','after']
for i,section in enumerate(data['tutorial']['sections']):
    if idx==0:break
    pairs[section['title']]=guide[titles[i]][idx-1].replace('%d',str(i-1))
    pairs[section['content']]=guide['body'+str(i)][idx-1]
    if i==1:pairs[section['caption']]=guide['intro'][idx-1]
    if 2<=i<=8:
        cap=section['caption']
        pairs[cap]=('第 %d 桿 · ' if idx==1 else 'Shot %d · ')%(i-1)+guide['aim'][idx-1].replace('%@',cap.split('约 ')[-1].rstrip('°'))
def quote(t):return json.dumps(t,ensure_ascii=False)
mapping='\n\nfunc proofCopy(_ value: String) -> String {\n    switch value {\n'+''.join('    case '+quote(k)+': return '+quote(v)+'\n' for k,v in pairs.items() if '\\' not in k and k!=v)+'    default: return value\n    }\n}\n'
def translate(name,src):
    lines=[]
    for line in src.splitlines(keepends=True):
        # Keep enum raw values, predicates, measurement and fixture keys intact.
        if (name not in ('DrillTutorialView','AngleSceneView') and
            not line.lstrip().startswith(('case "', '//','if ','guard ','private static let section')) and
            (name!='ActiveTrainingViewModel' or 'parts.append(' in line) and
            (name!='TrainingHomeView' or 'Text("训练计划")' not in line)):
            for k,v in pairs.items():
                if k in ('中','一','二','三','四','五','六','日') and 'weekdayLabels' not in line:continue
                if k in ('基本功','定杆停点') or (k=='完成' and name=='BTSetInputGrid'):continue
                line=line.replace('"'+k+'"','"'+v+'"')
        lines.append(line)
    s=''.join(lines)
    if name=='DrillTutorialView':
        for token in ['drill.nameZh','section.title','caption']:
            s=s.replace('Text('+token+')','Text(proofCopy('+token+'))')
        s=s.replace('.navigationTitle(drill.nameZh)', '.navigationTitle(proofCopy(drill.nameZh))')
        s=s.replace('paragraphs(content)','paragraphs(proofCopy(content))')
        s=s.replace('paramChip(SpinDisplay.readout(spinX: params.spinX, spinY: params.spinY))','paramChip(proofCopy(SpinDisplay.readout(spinX: params.spinX, spinY: params.spinY)))')
        s=s.replace('PowerDisplay.name(params.velocity)','proofCopy(PowerDisplay.name(params.velocity))')+mapping
    if name=='DrillDetailView':
        s=s.replace('drill?.nameZh ??','drill.map { proofCopy($0.nameZh) } ??')
        s=s.replace('Text(DrillCategory(rawValue: drill.category)?.nameZh ?? drill.category)','Text(proofCopy(DrillCategory(rawValue: drill.category)?.nameZh ?? drill.category))')
        s=s.replace('Text(Self.ballTypeDisplayNames[ball] ?? ball)','Text(proofCopy(Self.ballTypeDisplayNames[ball] ?? ball))')
    if name in ('DrillDetailView','DrillRecordView'):
        s=s.replace('(DrillCopyDisplay.text(', '(proofCopy(DrillCopyDisplay.text(').replace('orientation: .landscape))','orientation: .landscape)))')
    if name=='TrainingHomeView':
        s=s.replace('Text(type)','Text(proofCopy(type))').replace('Text(name)','Text(proofCopy(name))').replace('title: plan.nameZh,','title: proofCopy(plan.nameZh),')
        s=s.replace('label: { $0.rawValue }','label: { proofCopy($0.rawValue) }').replace('title: filter.rawValue,','title: proofCopy(filter.rawValue),')
    if name=='ActiveTrainingView':
        s=s.replace('Text(viewModel.trainingTitle)','Text(proofCopy(viewModel.trainingTitle))')
    if name=='BTExerciseRow':
        s=s.replace('Text(drillName)','Text(proofCopy(drillName))')
    if name=='BTLevelBadge':
        s=s.replace(r'\(level.displayName)',r'\(proofCopy(level.displayName))')
    if name=='BTShotInstrumentColumn':
        s=s.replace('Text("击球点")','Text("'+pairs['击球点']+'")')
    if name=='AngleSceneView':
        s=s.replace('? "静止" : text)', '? "'+pairs['静止']+'" : text)')
    return s
files='AppRouter TrainingHomeView TrainingDetailView ActiveTrainingView ActiveTrainingViewModel DrillRecordView BTExerciseRow BTSetInputGrid DrillDetailView DrillTutorialView SubscriptionView BTPlanCover FreePlayView BTShotPageChrome BTShotInstrumentColumn AngleSceneView BTLevelBadge DrillSceneView'.split()
diff=[]
for name in files:
    f,=base.rglob(name+'.swift')
    target=app/f.relative_to(base)
    plain=f.read_text()
    result=translate(name,plain) if idx else plain
    if target.read_text()!=result: target.write_text(result)
    diff.extend(difflib.unified_diff(plain.splitlines(True),result.splitlines(True),'a/'+str(f.relative_to(base)),'b/'+str(f.relative_to(base))))
Path(dest,'copy.diff').write_text(''.join(diff))
