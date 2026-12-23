"""Verify saved teaching examples from the repository root, without simulating shots."""
from hashlib import sha256
import json
from pathlib import Path

root = Path("CuePhys/Resources")
course = (root / "Drills/positioning/drill_c042.json").read_bytes()
assert sha256(course).hexdigest() == "5ac0b2c025e6ec42d7f2f43c28290683ee07f5bcdf62ab9035ec574a9dbdab73"
drill = json.loads(course)
formations = drill["tutorial"]["formations"]
assert len(formations) == 2
for index, count in enumerate((8, 5)):
    token = f"manual0{index+1}"
    form = formations[index]
    assert form["id"] == token
    keys = [s["image"] for s in form["sections"] if "image" in s]
    suffixes = ["initial"] + [f"s{i+1:02}" for i in range(count)]
    assert keys == [f"drill_c042_{token}_{s}" for s in suffixes]
    for key in keys:
        assert (root / f"TutorialFigures/{key}.heic").stat().st_size > 0
    board, = (root / "DrillBoards").glob(f"drill_c042__{token}-*.json")
    source = Path("content/position_play/sequences") / board.name
    raw = board.read_bytes()
    assert raw == source.read_bytes()
    assert sha256(raw).hexdigest() == (
        "bb40f8f63d47a5db225c371195092c42455597a48188349ef5865bbd94ac32f0", "a79fb5849ab1cf6c84354e98e526d534a647403fdbbadabca283fe88ce52112e"
    )[index]
    data = json.loads(raw)
    steps = data["steps"]
    assert len(steps) == count and data["initial"] == steps[0]["before"]
    if index == 0:
        assert steps[6]["before"] == steps[7]["before"]
        assert len({tuple(s["before"]["onTable"]["cueBall"].items()) for s in steps}) == 7
    for i, step in enumerate(steps):
        target = f"_{i+1}" if index else "_1"
        pocket = ["topCenter","topCenter","bottomCenter","bottomCenter","topLeft"][i] if index else "topCenter"
        assert step["shot"]["targetKey"] == step["analysis"]["firstContact"]["ballKey"] == target
        assert step["shot"]["pocket"] == step["analysis"]["aim"]["pocket"] == pocket
        assert step["objectPocketed"] and step["potted"] == [target] and not step["cuePocketed"]
        if i:
            assert (steps[i-1]["after"] == step["before"]) == bool(index)
        print(keys[i+1], target, pocket, step["after"]["onTable"]["cueBall"])
