"""G1 offline audit. Run the app's own mappings against the authored pilot shots.

The English/Hant column is for terminology review, never written back to content.
"""
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile

from content import ROOT, SOURCES, unique

# Target-language candidates indexed by *display location*, never by physics ID.
LOCATIONS = {
    "左下角袋": ("左下角袋", "bottom left corner pocket"),
    "左上角袋": ("左上角袋", "top left corner pocket"),
    "右下角袋": ("右下角袋", "bottom right corner pocket"),
    "右上角袋": ("右上角袋", "top right corner pocket"),
    "左中袋": ("左中袋", "left side pocket"),
    "右中袋": ("右中袋", "right side pocket"),
    "上中袋": ("上中袋", "top side pocket"),
    "下中袋": ("下中袋", "bottom side pocket"),
}
CORE = ROOT / "CuePhys/Core"


def production_mapping(cases):
    # Only pure declarations are needed. A renamed/missing declaration fails the check.
    view = (CORE / "Components/BTSpinPad.swift").read_text()
    intent = (CORE / "Physics/ShotIntent.swift").read_text()
    physics = (CORE / "Physics/BTPhysicsConstants.swift").read_text()
    limit, = [line for line in physics.splitlines() if "static let miscueLimitFraction:" in line]
    swift = "import Foundation\nenum CuePhysics {\n" + limit + "\n}\nenum ShotIntent {\n"
    swift += intent[intent.index("    static func pocketIndex(for"):].split("\n}", 1)[0] + "\n}\n"
    swift += view[view.index("enum SpinDisplay {"):].split("\n}", 1)[0] + "\n}\n"
    swift += view[view.index("enum PocketDisplay {"):view.index("private struct PocketDisplayOrientationKey")]
    swift += r"""
struct Entry: Decodable {
    let drill, id, title, description: String
    let spinX, spinY: Double
    let field: String?
}
let entries = try JSONDecoder().decode([Entry].self, from: FileHandle.standardInput.readDataToEndOfFile())
for item in entries {
    let spin = SpinDisplay.readout(spinX: item.spinX, spinY: item.spinY)
    for orientation in [PocketDisplay.Orientation.portrait, .landscape] {
        let name = PocketDisplay.name(id: item.id, orientation: orientation)
        let title = DrillCopyDisplay.text(item.title, drillID: item.drill, field: "title", orientation: orientation)
        let body = DrillCopyDisplay.text(item.description, drillID: item.drill, field: item.field ?? "description", orientation: orientation)
        let result = try JSONEncoder().encode([name, title, body, spin])
        print(String(decoding: result, as: UTF8.self))
    }
}
"""
    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp) / "main.swift"
        path.write_text(swift)
        # PocketDisplay resolves direction keys via the production language table.
        tool = Path(temp) / "directions"
        subprocess.run(["xcrun", "swiftc", "-swift-version", "5", path,
                        CORE / "Localization/CueLanguage.swift", "-o", tool], check=True)
        out = subprocess.check_output([tool], input=json.dumps(cases).encode())
    rows = [json.loads(line) for line in out.splitlines()]
    assert len(rows) == 2 * len(cases)
    return list(zip(rows[::2], rows[1::2]))


def collect():
    cases = []
    for drill in ("drill_c001", "drill_c009", "drill_c010", "drill_c076"):
        path, digest = SOURCES[drill]
        data = path.read_bytes()
        assert hashlib.sha256(data).hexdigest() == digest, path
        source = json.loads(data, object_pairs_hook=unique)
        tutorial = source["tutorial"]
        for group in tutorial.get("formations", [tutorial]):
            token = group.get("id", "manual01")
            board, = (ROOT / "CuePhys/Resources/DrillBoards").glob(f"{drill}__{token}-*.json")
            steps = json.loads(board.read_bytes(), object_pairs_hook=unique)["steps"]
            illustrated = [s for s in group["sections"] if "params" in s]
            sections = {s["image"]: s for s in illustrated}
            assert len(steps) == len(sections) == len(illustrated)
            prefix = f"{drill}_{token}" if "formations" in tutorial else drill
            for number, step in enumerate(steps, 1):
                image = f"{prefix}_s{number:02}"
                section = sections[image]
                shot = step["shot"]
                assert section["params"] == {k: shot[k] for k in ("spinX", "spinY", "velocity")}, image
                if drill == "drill_c009":
                    assert not shot["pocket"] and shot["freeAim"] and not shot["targetKey"]
                elif drill == "drill_c001":
                    assert shot["pocket"] == "topLeft" and shot["targetKey"] == f"_{[1,8,2,3,4][number-1]}", image
                else:
                    assert shot["pocket"] and shot["targetKey"] == "_8", image
                cases.append(dict(drill=drill, token=token, image=image, id=shot["pocket"],
                                  title=section["title"], description=source["description"],
                                  spinX=shot["spinX"], spinY=shot["spinY"]))
    return cases


def audit():
    cases = collect()
    assert len(cases) == 47
    print("image\trawPocket\tportraitHans\tportraitHant\tportraitEN\tlandscapeHans\tlandscapeHant\tlandscapeEN\ttipHans\tpocketSource")
    for case, (portrait, landscape) in zip(cases, production_mapping(cases)):
        image = case["image"]
        assert portrait[3] == landscape[3]
        if case["drill"] == "drill_c009":
            # Free aim has no selected pocket. The authored direction remains a prose fact.
            assert portrait[0] == landscape[0] == "—"
            assert "从左到右" in portrait[2] and "越靠右" in portrait[2]
            assert "从上到下" in landscape[2] and "越靠下" in landscape[2]
            p, l = "右下角袋", "左下角袋"
        elif case["drill"] == "drill_c076" and case["token"] == "manual01":
            p, l = "左中袋", "上中袋"
        else:
            p, l = "左下角袋", "左上角袋"
        for row, name in ((portrait, p), (landscape, l)):
            if case["id"]:
                assert row[0] == name, image
            assert name in row[1].replace("侧中袋", "中袋"), (image, row)
        if case["drill"] == "drill_c076":
            side = "左" if int(image[-2:]) % 2 else "右"
            assert side in portrait[3] and "左右塞" in landscape[2], image
        print(image, case["id"] or "(freeAim)", p, *LOCATIONS[p], l, *LOCATIONS[l], portrait[3],
              "shot.pocket" if case["id"] else "title only, no selected pocket", sep="\t")


if __name__ == "__main__":
    audit()
