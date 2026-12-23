"""Run offline Swift checks using selected production declarations."""
from pathlib import Path
import hashlib
import subprocess
import tempfile

here = Path(__file__).resolve().parent
app = here.parents[3] / "CuePhys"

def read(path):
    data = path.read_bytes()
    print(hashlib.sha256(data).hexdigest(), path.name, flush=True)
    return data.decode()

def part(text, begin, end):
    return text[text.index(begin):text.index(end, text.index(begin))]

service = app / "Data/Services"
core = app / "Core/Training"
contract = read(service / "TrainingReadContract.swift")
project = read(core / "TrainingProject.swift")
access = read(app / "Features/History/Views/HistoryAccessController.swift")
pieces = [
    part(project, "import Foundation", "    func historyTitle"),
    part(project, "    static func from(route:", "extension TablePreferencePage"),
    read(core / "TrainingQuotaLedger.swift").split("extension TrainingQuotaLedger.Failure")[0],
    part(access, "struct HistoryAccessController", "    static func isAccessible(_"),
    access[access.index("    static func isAccessible(date:"):],
    part(read(service / "TrainingSimulationReadInput.swift"), "enum TrainingSimulationFacts", "    init(_ r: AccuracyPracticeRecord)"), "}",
    part(contract, "struct TrainingRecordKey", "struct TrainingReadScope"),
    part(contract, "enum TrainingStatisticsRange", "enum TrainingReadPurpose"),
    part(contract, "struct TrainingReadResult", "struct TrainingHistoryReadPage"),
    part(contract, "struct TrainingStatisticsReadSummary", "struct TrainingCognitiveReadSummary"),
    part(contract, "enum TrainingReadProjection", "    static func home("),
    contract[contract.index("    static func monthly("):],
    part(read(service / "DrillContentService.swift"), "enum DrillCategory:", "    var nameZh:"), "}",
    read(service / "TrainingStatisticsProjection.swift"),
    read(here / "checks.swift"),
]
with tempfile.TemporaryDirectory() as work:
    source = Path(work) / "main.swift"
    source.write_text("\n".join(pieces))
    subprocess.run(["/usr/bin/swiftc", "-module-cache-path", "cache", "main.swift", "-o", "checks"], cwd=work, check=True)
    for stage in ("seed", "east", "west", "return"):
        subprocess.run(["./checks", stage], cwd=work, check=True)
    print("PASS four independent processes", flush=True)
