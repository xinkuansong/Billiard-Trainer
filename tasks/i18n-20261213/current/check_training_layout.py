"""Check captured training controls at AX XXXL. This does not verify rendered glyphs or speech."""
import argparse
import hashlib
import json
from pathlib import Path
import re

LANGUAGES = ("zh-Hans", "zh-Hant", "en")
NUMBER = re.compile(
    r"StaticText, .*?\{\{(-?[\d.]+), (-?[\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}, label: '(2|15)'"
)


def submitted(tree):
    # The accessible row includes 2/15 even when both visible number labels are offscreen.
    _, _, rest = tree.read_text().partition("identifier: 'setInputRow.1'")
    card = rest.partition("identifier: 'setInputRow.2'")[0]
    if "2/15" not in card.split("\n", 1)[0]:
        raise ValueError(f"{tree.name} missing first shot result")
    numbers = {}
    for match in NUMBER.finditer(card):
        x, y, width, height = map(float, match.groups()[:4])
        numbers[match[5]] = x, y, x + width, y + height
    if set(numbers) != {"2", "15"} or numbers["2"][2] > numbers["15"][0]:
        raise ValueError(f"{tree.name} unexpected score fields {numbers}")
    return numbers


def check(base, languages):
    geometry = json.loads((base / "geometry.json").read_bytes())
    inventory = {item["file"]: item for item in json.loads((base / "frames.json").read_bytes())}
    for code in languages:
        for scene in ("weekGoal", "largeGrid", "largeInput", "largeResult"):
            key = f"lesson-{scene}-{code}"
            png = base / (key + ".png")
            tree = base / (key + "-tree.txt")
            image = inventory[png.name]
            for path, field in [(png, "sha256"), (tree, "treeHash")]:
                if hashlib.sha256(path.read_bytes()).hexdigest() != image[field]:
                    raise ValueError(f"{path.name} digest mismatch")
            controls = geometry[key]["controls"]

            def rect(name, tap=False):
                control = controls[name]
                x, y, width, height = control["frame"]
                if not control["inWindow"] or (tap and min(width, height) < 44):
                    raise ValueError(f"{key} {name} invalid bounds {control}")
                return x, y, x + width, y + height

            def above(a, b):
                if a[3] > b[1]:
                    raise ValueError(f"{key} vertical overlap {a} {b}")

            if scene == "weekGoal":
                goal = rect("trainingHome.weeklyProgress")
                above(goal, rect("trainingHome.startTraining", tap=True))
                print(key, "goal", goal)
                continue

            top = rect("activeTraining.rest", tap=True)
            if scene == "largeResult":
                row = rect("setInputRow.1")
                numbers = submitted(tree)
                print(key, "submitted row", row, "values", numbers)
                above(top, row)
                for value in numbers.values():
                    above(row, value)
                    above(value, rect("activeTraining.minimize", tap=True))
                continue

            if scene == "largeInput":
                bottom = rect("setNumberKeyboard.2", tap=True)
                rect("setNumberKeyboard.完成", tap=True)
            else:
                bottom = rect("activeTraining.minimize", tap=True)
            made, total = rect("setInputMade.1", tap=True), rect("setInputTotal.1", tap=True)
            if made[2] > total[0]:
                raise ValueError(f"{key} score fields overlap")
            for field in (made, total):
                above(top, field)
                above(field, bottom)
            print(key, "made", made, "total", total, "lower control starts", bottom[1])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("--language", choices=LANGUAGES, action="append")
    args = parser.parse_args()
    check(args.base, args.language or LANGUAGES)
