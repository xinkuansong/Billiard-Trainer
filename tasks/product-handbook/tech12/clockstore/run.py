"""Combine existing T13 samples with a disk-backed, synthetic accuracy archive."""
from pathlib import Path
import hashlib, os, subprocess, tempfile, json, base64, sys
here=Path(__file__).resolve().parent
app=here.parents[3]/'CuePhys'
work=Path(tempfile.mkdtemp(prefix='clockstore-'))
print(work,flush=True)
def lines(name,a=1,b=None):
    return '\n'.join((app/(name+'.swift')).read_text().splitlines()[a-1:b])
def part(text,start,end):
    return text[text.index(start):text.index(end,text.index(start))]
calendar=(here.parent/'calendar/probe.swift.in').read_text()
s='Data/Services/Training'
m='Data/Models/'
h='Features/History/'
t='Core/Training/Training'
b=t+'QuestionBank'
v='Features/Training/ViewModels/ActiveTrainingViewModel'
a='Features/AccuracyPractice/AccuracyPracticeRecord'
clock=part(calendar,'final class SimClock','let zone =').replace('SimRecord','AccuracyPracticeRecord')
repo='Data/Repositories/Local/LocalAccuracyPracticeRepository'
physics='Core/Physics/BTPhysicsConstants'
d=s+'CompletionDraft'
pieces=[
    'import Foundation\nimport SwiftData',
    lines(m+'OwnerIdentity',1,37),lines(m+'TrainingSessionKind'),lines(m+'TodayTrainingSchedule',4,8),
    *(lines(m+n) for n in ['TrainingSession','DrillEntry','DrillSet','SyncPendingItem']),
    lines(d,1,18),lines(d,27,54),
    'func stage(_ context:ModelContext, end:Date) { var lastSessionDate:Date?',
    lines(d,120,144),'session.date = end',lines(d,159,161),'precondition(lastSessionDate != nil) } }',
    lines(t+'Project',1,31),'}',lines(t+'Project',85,129),lines(t+'Project',136,144),
    lines(t+'QuotaLedger').split('extension TrainingQuotaLedger.Failure')[0],
    lines(b,7,9),lines(b,12,61),'}',lines(b,101,107),'}',lines(b,296,298),'}',
    lines('Features/AngleTraining/SceneTrainingRules',6,67),lines('Features/AngleTraining/SceneTrainingRules',70,171),'}',
    lines('Features/AccuracyPractice/AccuracyTipSelector',6,21),
    'enum ShotTuning {',lines(physics,219,219),'} enum CuePhysics {',lines(physics,268,268),'}',
    'enum CameraRig {',lines('Core/Scene/CameraRig',1987,1993),'} }',
    lines(a,4,12),'}',lines(a,36,45),lines(a,57,109),'}',
    lines(s+'ReadContract',1,343),lines(s+'ReadContract',372),
    'enum DrillCategory:'+lines('Data/Services/DrillContentService').split('enum DrillCategory:')[1].split('    var nameZh:')[0],'}',
    lines(s+'StatisticsProjection'),lines(s+'UtilityStore',5,20),lines(s+'ReadSnapshot',1,32),
    lines(s+'SimulationReadInput',1,28),'}',lines(s+'SimulationReadInput',120,133),'}',lines(s+'SimulationReadInput',179),
    'enum SceneTrainingMetrics {',lines('Features/AngleTraining/Views/SceneTrainingSettings',513,516),
    lines(h+'ViewModels/HistoryViewModel',141,171),'}',lines(s+'SummaryBuilder',1,146),'default: throw Failure.invalid } } }',
    lines(h+'ViewModels/StatisticsViewModel',5,9),'struct RequestProbe { let timeRange: StatisticsTimeRange',
    lines(h+'ViewModels/StatisticsViewModel',91,105),'}',
    lines('Features/Training/Views/PlanListView',6,24),lines('Features/Profile/Views/TrainingGoalView',6,69),'}',
    lines('Core/Localization/CueLanguage',4,5),lines(h+'Views/HistorySummaryRow',8,10),'}',
    'struct Dates { let calendar:Calendar; let selectedDate:Date; var currentMonth:Date {selectedDate}',
    lines(h+'ViewModels/HistoryViewModel',598,604),'}',
    'struct Header { let vm:Dates; let language:CueLanguage',
    lines(h+'Views/HistoryCalendarView',51,54),lines(h+'Views/HistoryCalendarView',416,424),
    'var titles:[String] { [monthTitle,selectedDateTitle] } }',
    'protocol TrainingPracticeWriteAccess {}',
    'struct CurrentOwnerContext { let ownerKey:String; static let shared = Self(ownerKey:"fixture") }',
    'extension ModelContext { func deleteTrainingModel<T:PersistentModel>(_ item:T) { delete(item) } }',
    'enum TrainingReadCommit { static func save(_ c:ModelContext,simulations:[TrainingRecordKey:TrainingSimulationReadInput],persist:(ModelContext)throws->Void)throws { precondition(simulations.count==1 && simulations.values.first!.hasAnswers);try persist(c) } }',
    lines(repo,1,106),'}',
    lines(m+'ActiveVisitClock',31,39),clock,'extension SimClock {',lines('Features/AccuracyPractice/AccuracyPracticeViewModel',871,885),'}',
    '@MainActor final class Course { var restAppActive=true; func refreshRestTimer(now:Date){}',
    lines(v,381,383).replace('@Published ',''),lines(v,387,387).replace('@Published ',''),lines(v,474,474),lines(v,489,492),lines(v,780,824),
    'func minutes() -> Int { let index=0, recordedIndices=[0], totalWeight=1, range=0..<1; var assignedMinutes=0',
    lines(v,1558,1560),'return assignedMinutes } }',
    'typealias Row=TrainingRecordSummary',
    part(calendar,'func scope(','func goals('),part(calendar,'func activity(','let persisted ='),
    (here/'probe.swift').read_text()
]
src='\n'.join(pieces).replace('} enum CuePhysics','}\nenum CuePhysics')
(work/'main.swift').write_text(src)
print('Swift',hashlib.sha256(src.encode()).hexdigest(),flush=True)
rows=json.loads((app.parent/'CuePhysTests/Fixtures/V78Replay/v78-replay-records.json').read_text())
row=next(r for r in rows if r['kind']=='simulatedAccuracy')
data=base64.b64decode(row['payload'])
assert hashlib.sha256(data).hexdigest()==row['sha256']
record=json.loads(data)
assert len(record['attempts'])==3 and len(record['questions'])==15 and 'viewBookmark' not in record
print('archive',row['sha256'],flush=True)
record.update(ownerKey='fixture',activeSeconds=0)
from datetime import datetime
start=int((datetime.fromisoformat('2026-12-31T15:59:00')-datetime(2001,1,1)).total_seconds())
record.update(startedAt=start,updatedAt=start+120)
for i,shot in enumerate(record['attempts']):
    shot['submittedAt']=start+10*(i+1)
(work/'accuracy').write_text(json.dumps(record))
subprocess.run(['/usr/bin/swiftc','-module-cache-path',sys.argv[1] if len(sys.argv)>1 else str(work/'cache'),'-parse-as-library','main.swift','-o','clock'],cwd=work,check=True)
for stage in ('write','east','west','return'):
    out=subprocess.run(['./clock',stage],stdout=subprocess.PIPE, text=True,cwd=work,check=True,env=dict(os.environ,TZ='America/Los_Angeles' if stage=='west' else 'Asia/Shanghai')).stdout
    print(out,end='',flush=True)
    if stage=='east': first=out
    if stage=='return': assert first==out.replace('return PASS','east PASS')
print('PASS same east and return output')
