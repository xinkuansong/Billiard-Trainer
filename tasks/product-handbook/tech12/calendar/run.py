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
body = lines(t,780,824)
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
    lines('Features/Profile/Views/TrainingGoalView',6,69),'}',
    lines(h+'StatisticsViewModel',5,9),'struct RequestProbe { let timeRange: StatisticsTimeRange',
    lines(h+'StatisticsViewModel',91,105),'}',
    '@MainActor final class ClockProbe { let zero = ContinuousClock.now; var clockNow: Date = .distantPast; init() { trainingNow = { [unowned self] in zero + .seconds(clockNow.timeIntervalSince(start)) } }; var restAppActive = true; func refreshRestTimer(now:Date) {}',
    lines(t,381,383).replace('@Published ',''), lines(t,387,387).replace('@Published ',''),
    lines(t,474,474), lines(t,489,492),body,lines(t,845,856),
    'func oneBlock() -> Int { let index = 0, recordedIndices = [0], totalWeight = 1; let range = 0..<1; var assignedMinutes = 0',
    lines(t,1558,1560),'return assignedMinutes } }',
    lines('Data/Models/ActiveVisitClock',31,39),
    'extension SimClock {', lines('Features/AccuracyPractice/AccuracyPracticeViewModel',871,885),'}',
    'func duration(_ record: SimRecord) -> Int { return ' + lines('Data/Repositories/Local/LocalAccuracyPracticeRepository',69,69).split(' = ')[1] + '}',
    (here / 'probe.swift.in').read_text()
]

def invoke(code):
    p = subprocess.run(['/usr/bin/swift','-module-cache-path','/private/tmp/handbook-tech-training-module-cache','-'],
                       input=code,text=True,stdout=subprocess.PIPE,check=True)
    return p.stdout

if '--xctest' in sys.argv:
    lib = Path(subprocess.check_output(['xcode-select','-p'],text=True).strip())/'Platforms/MacOSX.platform/Developer/Library'
    flags = ['-module-cache-path','/private/tmp/handbook-tech-training-module-cache','-F',str(lib/'Frameworks'),'-I',str(lib.parent/'usr/lib')]
    probe = pieces[-1]
    tests = [
        'import XCTest',
        'enum DeviceGuestIdentity { static func ownerKey() -> String { "fixture" } }',
        'enum OwnerKey { static let unassigned = "unassigned" }',
        'struct DrillEntry {}',
        lines('Data/Models/TrainingSession',5,27),lines('Data/Models/TrainingSession',29,46),
        lines(s+'UtilityStore',11,20),
        probe[probe.index('struct TrainingReadLease'):probe.index('let zone =')],
        '@MainActor final class Methods: XCTestCase {',
        'func makeVMWithDrills(count:Int) -> ClockProbe { ClockProbe() }',
        lines('../CuePhysTests/ActiveTrainingViewModelTests',153,171),
        lines('../CuePhysTests/StatisticsViewModelTests',9,29),'}'
    ]
    preamble = '\n'.join(pieces[:-1]).replace('let zero = ContinuousClock.now; var clockNow: Date = .distantPast; init() { trainingNow = { [unowned self] in zero + .seconds(clockNow.timeIntervalSince(start)) } };','')
    program = preamble + '\n' + '\n'.join(tests) + '\n'
    subprocess.run(['/usr/bin/swiftc','-typecheck',*flags,'-'],input=program,text=True,check=True)
    print('PASS swiftc -typecheck 2 extracted XCTest methods with macOS XCTest framework',flush=True)
    sys.exit(0)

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
