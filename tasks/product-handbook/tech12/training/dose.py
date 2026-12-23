"""Run the actual dose resolver on bundled resource bytes, without a UI or app build."""
from pathlib import Path
import subprocess
from hashlib import sha256

base = Path("CuePhys/Data/Services")
def load(path):
    s = path.read_text()
    print(path, sha256(s.encode()).hexdigest(), flush=True)
    return s

drill = load(base / "DrillContentService.swift")
plan = load(base / "PlanContentService.swift")
dose = load(base / "TrainingDoseResolver.swift")
option = load(Path("CuePhys/Core/Components/BTSetInputGrid.swift"))
def part(text, start, end):
    return text[text.index(start):text.index(end, text.index(start)+1)]

code = plan[:plan.index("\n}", plan.index("struct PlanDrillDose:"))+2]
code += "\n" + part(drill, "struct LoadAxes:", "struct DrillContent:")
code += "struct DrillContent: Decodable { let id: String; let sets: DrillSetsConfig; let isPremium: Bool\n"
code += part(drill,"    struct DrillSetsConfig:", "struct DrillVideo:")
code += part(option, "struct DrillFormationOption:", "    var shortLabel:") + "\n}\n"
code += dose[:dose.index("    static func formationOptions(")] + dose[dose.index("    static func resolve("):]
code += r"""
let folder = URL(fileURLWithPath: "CuePhys/Resources")
let decoder = JSONDecoder()
let course = try decoder.decode(DrillContent.self, from: Data(contentsOf: folder.appendingPathComponent("Drills/positioning/drill_c042.json")))
let plan = try decoder.decode(OfficialPlan.self, from: Data(contentsOf: folder.appendingPathComponent("Plans/plan_positioning2.json")))
precondition(course.id == "drill_c042" && !course.isPremium && plan.id == "plan_positioning2" && plan.isPremium)
func verify(_ label: String, _ dose: PlanDrillDose?, _ balls: Int, _ rounds: Int, _ total: Int) {
    let r = TrainingDoseResolver.resolve(content: course, dose: dose)
    let sets = r.plannedSets
    precondition(r.groups.count == 2 && r.totalBalls == total && r.totalRounds == rounds + 8)
    precondition(sets.count == r.totalRounds && sets.reduce(0, {$0 + $1.targetBalls}) == total)
    for (i, s) in sets.enumerated() {
        precondition(s.formationToken == (i < 8 ? "manual01" : "manual02"))
        precondition(s.mode == (i < 8 ? .repetition : .sequence))
        precondition(s.targetBalls == (i < 8 ? balls : 5))
    }
    print(label, r.totalRounds, r.totalBalls, sets.map { $0.targetBalls })
}
verify("single", nil, 15, 8, 160)
var n = 0
for lesson in plan.lessons {
    for phase in lesson.phases {
        for item in phase.drills where item.drillId == course.id {
            n += 1
            precondition(lesson.id == "plan_positioning2.stage04.lesson0" + String(n))
            precondition(phase.type == (n == 1 ? "focused" : "warmup"))
            precondition(item.dose != nil)
            verify(lesson.id, item.dose, [15,12,10][n-1], [8,6,5][n-1], [160,126,105][n-1])
            if n == 3 {
                let noDecay = PlanDrillDose(formations: item.dose!.formations, decay: false)
                verify("counterfactual-no-decay", noDecay, 15,8,160)
            }
        }
    }
}
precondition(n == 3)
"""
policy = load(base / "StoreKitService.swift")
routes = load(Path("CuePhys/Features/AngleTraining/Views/AngleHomeView.swift"))
pages = load(Path("CuePhys/Features/AngleTraining/Theory/TheoryCatalog.swift"))
code += part(policy, "enum ProAccessPolicy {", "    static func currentProEntitlements") + "}\n"
code += part(pages, "enum TheoryPageID:", "// MARK: - Index grouping")
code += part(routes, "enum AngleRoute:", "extension TheoryPageID")
code += r"""
func access(_ premium: Bool) -> [ProAccessPolicy.Decision] {
    [(false,false,false),(true,false,false),(true,false,true),(true,true,true)].map {
        ProAccessPolicy.decision(requiresPremium:premium, hasSession:$0.0, isPremium:$0.1, hasResolvedEntitlements:$0.2)
    }
}
let paid:[ProAccessPolicy.Decision] = [.requiresLogin,.checkingEntitlements,.requiresPro,.allowed]
precondition(access(AngleRoute.snakePractice.requiresPremium) == paid)
precondition(access(plan.isPremium) == paid)
print("policy snakePractice and positioning2", paid)
let samples: [(String,Bool,[Int])] = [
    ("fundamentals/drill_c010",false,Array(repeating:15,count:7)),
    ("fundamentals/drill_c012",false,Array(repeating:15,count:8)),
    ("positioning/drill_c042",false,Array(repeating:15,count:8)+Array(repeating:5,count:8)),
    ("positioning/drill_c081",false,Array(repeating:4,count:8)),
    ("specialShots/drill_c058",true,[15,15]),
    ("combined/drill_c069",true,Array(repeating:15,count:8)+Array(repeating:10,count:8))
]
for (path,locked,expected) in samples {
    let c = try decoder.decode(DrillContent.self, from:Data(contentsOf:folder.appendingPathComponent("Drills/"+path+".json")))
    precondition(path.hasSuffix("/"+c.id) && c.isPremium == locked)
    let decisions = access(c.isPremium)
    precondition(decisions == (locked ? paid : Array(repeating:.allowed,count:4)))
    let dose = TrainingDoseResolver.resolve(content:c)
    precondition(dose.plannedSets.map(\.targetBalls) == expected)
    print(c.id, dose.totalRounds, dose.totalBalls, decisions)
}
"""
subprocess.run(["swift", "-module-cache-path", "/private/tmp/handbook-tech-training-module-cache", "-"], input=code, text=True, check=True)
