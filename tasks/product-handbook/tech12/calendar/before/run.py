"""Extract only the production Swift bodies under test and run against synthetic dates."""
from pathlib import Path
import hashlib, subprocess, functools, sys
here = Path(__file__).resolve().parent
app = here.parents[3] / "CuePhys"
@functools.cache
def source(path):
    file = app / (path + ".swift")
    data = file.read_bytes()
    print(hashlib.sha256(data).hexdigest(), file.relative_to(app), flush=True)
    return data.decode()

def lines(path, a=1, b=None):
    return "\n".join(source(path).splitlines()[a-1:b])

s = 'Data/Services/Training'
t = 'Features/Training/ViewModels/ActiveTrainingViewModel'
h = 'Features/History/ViewModels/'
body = lines(t,778,820)
assert body.count('Date()') == 4
body = body.replace('timerStartDate = Date()', 'timerStartDate = clockNow').replace('Int(Date().timeIntervalSince(start))','Int(clockNow.timeIntervalSince(start))')
pieces = [
    lines('Core/Training/TrainingProject',1,27), '}',
    lines('Data/Models/TrainingSessionKind'), lines('Data/Models/TodayTrainingSchedule',4,8),
    lines(s+'ReadContract',1,343), lines(s+'ReadContract',372),
    'enum DrillCategory:' + source('Data/Services/DrillContentService').split('enum DrillCategory:')[1].split('    var nameZh:')[0], '}',
    lines(s+'StatisticsProjection'), lines(s+'OverviewRead'), lines(s+'UtilityStore',5,9),
    lines(s+'SimulationReadInput',1,15), lines(s+'SimulationReadInput',120,129),'}', lines(s+'SimulationReadInput',179),
    'enum SceneTrainingMetrics {', lines('Features/AngleTraining/Views/SceneTrainingSettings',513,516),
    lines(h+'HistoryViewModel',141,171),'}',
    lines(s+'SummaryBuilder',1,135),
    'private static func decodeSimulation(_ source: TrainingSummarySource) throws -> Simulation { fatalError("requires prepared input") } }',
    lines('Features/Training/Views/PlanListView',6,24),
    lines('Features/Profile/Views/TrainingGoalView',6,66),'}',
    lines(h+'StatisticsViewModel',5,9),'struct RequestProbe { let timeRange: StatisticsTimeRange',
    lines(h+'StatisticsViewModel',91,105),'}',
    '@MainActor final class ClockProbe { var clockNow: Date = .distantPast; var restAppActive = true; func refreshRestTimer(now:Date) {}',
    lines(t,381,383).replace('@Published ',''), lines(t,387,387).replace('@Published ',''),
    lines(t,474,474), lines(t,489,490),body,lines(t,841,852),
    'func oneBlock() -> Int { let index = 0, recordedIndices = [0], totalWeight = 1; let range = 0..<1; var assignedMinutes = 0',
    lines(t,1554,1556),'return assignedMinutes } }',
    lines('Data/Models/ActiveVisitClock',31,39),
    'extension SimClock {', lines('Features/AccuracyPractice/AccuracyPracticeViewModel',871,885),'}',
    'func duration(_ record: SimRecord) -> Int { return ' + lines('Data/Repositories/Local/LocalAccuracyPracticeRepository',69,69).split(' = ')[1] + '}',
    (here / 'probe.swift.in').read_text()
]

def invoke(code):
    p = subprocess.run(['/usr/bin/swift','-module-cache-path','/private/tmp/handbook-tech-training-module-cache','-'],
                       input=code,text=True,stdout=subprocess.PIPE,check=True)
    return p.stdout

out, data = invoke('\n'.join(pieces)).split('SUMMARY_INPUT ')
print(out,end='',flush=True)
probe = pieces[-1]
resume = probe[:probe.index('let clock = ClockProbe()')] + 'typealias Row = TrainingRecordSummary\n'
resume += probe[probe.index('func scope('):probe.index('let persisted =')]
resume += 'let persisted = Data(base64Encoded:"' + data.strip() + '")!\n'
resume += probe[probe.index('for tz in [zone,west,zone]'):probe.index('let sun =')]
result = invoke('\n'.join(pieces[:-1] + [resume]))
assert result == out[out.index('Asia/Shanghai week'):out.index('2027-01-02 firstWeekday')]
print('RESTART: independent Swift process decoded the same summary rows and matched all 24 projection lines.')
