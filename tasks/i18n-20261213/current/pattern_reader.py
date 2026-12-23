"""Build a single-language, offline pattern-play reading from original native screenshots."""
import argparse
import base64
import json
from pathlib import Path

from check_theory_steps import digest, locate, strings, SECTIONS
from reader_review import write_sheet

FIELDS = {
    "order": ("theoryT05", "LastDetail", "ChainAX"),
    "finish": ("theoryT06", "Lead", "LayerAX"),
    "backup": ("theoryT07", "PairDetail", "PhaseAX"),
}


def questions(code):
    if code == "en":
        return [
            ("Planning a runout",
             "Which way do you read the arrows to plan? In what order would you shoot the balls? "
             "In nine-ball, if the 3, 5 and 9 are left, what limits your choice on an ordinary offensive shot?"),
            ("Playing the last three balls",
             "In eight-ball you plan to pocket the 13, then the 10, then the 8. "
             "What job does each of the first two balls do? Which one would you call the key ball here? "
             "What would you call the other one?"),
            ("After opening a cluster",
             "You pocket the 12 and the cue ball opens a cluster. The 11 is near a pocket but the cue ball "
             "has no clear path to it. The 14 is an easy legal shot. Which ball could be your backup, and why? "
             "What do you call that ball when you play?"),
        ]
    if code == "zh-Hant":
        return [
            ("安排清檯路線",
             "規劃時，圖中的箭頭要怎麼看？實際出桿時，會照什麼順序打？打九號球，桌上還有 3、5、9 號球，正常進攻時，選球有什麼限制？"),
            ("最後三顆球",
             "打八號球，你打算依序打進 13、10、8 號球。前兩顆球各有什麼作用？照這一頁的說法，哪一顆是關鍵球？你平常怎麼稱呼另一顆？"),
            ("撞開球堆後",
             "打進 12 號球後，母球順勢撞開球堆。11 號球靠近袋口，但母球到它的直線被擋住了。14 號球可以直接打，也很容易打進。"
             "你會留哪一顆當備用？為什麼？平常打球時，你怎麼稱呼這顆球？"),
        ]
    raise ValueError(code)


def generate(base, source, output, code):
    table = strings(source)[code]
    inventory = json.loads((base / "frames.json").read_bytes())
    captures, topics, images = {}, [], {}
    for (name, (page, body, caption)), (title, prompt) in zip(FIELDS.items(), questions(code), strict=True):
        figure = SECTIONS[page][0]
        stem = f"language-theory-pattern-{code}-{page}-{figure}"
        image, tree = base / (stem + ".png"), base / (stem + "-tree.txt")
        meta, = [entry for entry in inventory if entry["file"] == image.name]
        if digest(image) != meta["sha256"] or digest(tree) != meta["treeHash"]:
            raise ValueError(f"Changed evidence: {stem}")
        lines = tree.read_text().splitlines()
        locate(lines, table[page + caption])
        if not any(f"identifier: '{page}.{figure}', label: '{table[page + caption]}'" in line for line in lines):
            raise ValueError(f"Wrong diagram: {stem}")
        if not any("label: '" + table[page + body] + "'" in line for line in lines):
            raise ValueError(f"Unknown excerpt: {stem}")
        captures[name] = meta
        images[name] = base64.b64encode(image.read_bytes()).decode()
        topics.append((name, title, [table[page + body]], prompt))
    intro = (["Planning the next shots", "Use the screenshots and excerpts. Explain your choices in your own words. "
              "Tell us which terms sound unfamiliar at your table."] if code == "en" else
             ["接下來幾桿怎麼打", "請看截圖和摘錄，用自己的話說說你會怎麼打。哪些說法平常打球時很少聽到，也請寫下來。"])
    write_sheet(code, topics, images, dict(stage="patterns", locale=code, intro=intro,
                                         captures=captures), output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    for locale in ("en", "zh-Hant"):
        generate(args.frames, args.source, args.output, locale)
