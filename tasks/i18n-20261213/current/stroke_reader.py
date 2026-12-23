"""Independent S07 title and follow-up. Read the pilot plan and offline lesson, never write either."""
import argparse
from pathlib import Path

from content import ROOT, SOURCES, validate
from reader_review import RESOURCES, digest, write_sheet

HERE = Path(__file__).resolve().parent
STAGES = ("title", "context")


def generate(code, output):
    def t(en, hant):
        return en if code == "en" else hant

    def candidate(identifier):
        raw = (HERE / "drafts" / code / f"{identifier}.json").read_bytes()
        if identifier == "plan_beginner" and raw != (RESOURCES / f"CuePlan-{code}.json").read_bytes():
            raise ValueError("Plan and distributed pilot differ")
        sources[identifier] = dict(source=SOURCES[identifier][1], draft=digest(raw))
        return validate(identifier, code, raw)

    sources = {}
    drill, plan = candidate("drill_c022"), candidate("plan_beginner")
    title = drill["nameZh"]
    if title != plan["plan_beginner.stage02.lesson01/title"]:
        raise ValueError("Check the plan and drill titles separately")
    grid = (ROOT / "CuePhys/Core/Components/BTSetInputGrid.swift").read_text()
    label = 'countsPocketedBalls ? localized("进球", "進球", "Made") : localized("成功", "成功", "Success")'
    rule = 'self.countsPocketedBalls = unitLabel == "球" && drillID != "drill_c022"'
    if grid.count(label) != 1 or grid.count(rule) != 1:
        raise ValueError("Review the score heading before reusing this contrast")
    sources["grid"] = digest((rule + "\n" + label).encode())

    first = [("title", t("A lesson title", "課程名稱"), [title],
              t("What would you set up and do at the table? What would you watch for? What can’t you tell from the title alone?",
                "看到這個課名，你會怎麼擺球、怎麼打？你會觀察什麼？只看課名還有哪些事無法判斷？"))]
    second = [
        ("score", t("During practice", "練習時"), [title, drill["description"], drill["standardCriteria"]],
         t("On one shot the cue ball retraces its path, passes through its starting point and keeps rolling. On another it returns on a different line but stops near the start. Nothing is pocketed. How would you score each shot and why? How many shots are scheduled for each layout?",
           "第一桿母球沿原路回來，經過起點後繼續滾動。第二桿回程偏離原路，最後停在起點附近。兩桿都沒有球進袋。你會怎麼記這兩桿？為什麼？兩個球形各要練幾桿？")),
        ("heading", t("Entering results", "填寫成績"), [t("Success", "成功")],
         t("What number would you enter under this heading for those two shots? What would you call the column?",
           "如果剛才兩桿的結果要填在這一欄，你會填幾？平常你會怎麼稱呼這一欄？")),
        ("lesson", t("A different lesson", "另一堂課"), [plan["plan_beginner.stage03.lesson02/summary"]],
         t("What happens to the cue ball on a follow shot here? How does that compare with the first exercise?",
           "這裡的「推桿」打完後，母球會怎麼走？和前面那項練習有什麼不同？")),
        ("rules", t("At a 9-ball match", "在九號球比賽中"), [],
         t("A referee calls a push shot. At another table a player announces a push out. What do you understand each to mean? Does either describe the first exercise? Explain any ambiguity in the lesson title. It’s fine to say you don’t know a rule.",
           "球員在開球後宣告「推桿」（push out）。另一桌裁判判了 push shot。你怎麼理解這兩個說法？哪一個能用來說明第一項練習，還是都不適合？課名哪裡可能讓人誤會？不熟悉的規則請直接註明。")),
    ]
    instructions = [
        (t("First impressions", "第一印象"),
         t("Use only the title below. Answer in your own words before opening any other material.",
           "請只看下面的課名，用自己的話作答，先不要打開其他資料。")),
        (t("Reading the lesson", "讀完課程說明後"),
         t("Download your first answer before you begin. Answer in order and leave your first answer unchanged.",
           "請先下載第一份答案，再依序作答。請保留原本的第一份答案。")),
    ]
    for stage, intro, topics in zip(STAGES, instructions, (first, second)):
        proof = dict(locale=code, series="S07", stage=stage, sources=sources, intro=intro)
        write_sheet(code, topics, {}, proof, output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    for locale in ("en", "zh-Hant"):
        generate(locale, args.output)
