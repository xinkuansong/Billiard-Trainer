"""Generate standalone, single-language comprehension sheets from verified M1 evidence."""
import base64
from hashlib import sha256
from html import escape
import json
from pathlib import Path
import sys

from content import ROOT, validate

RESOURCES = ROOT / "CuePhys/Resources/LanguagePilot"
FRAMES = (("f", "dose"), ("e", "sectionSwitch"), ("e", "mediaSwitch"), ("d", "diagonal"))


def digest(data):
    return sha256(data).hexdigest()


def read(path):
    return json.loads(path.read_bytes())


def inputs(base, locale):
    tables = {}
    sources = {}
    for drill in ("drill_c001", "drill_c010", "plan_beginner"):
        filename = ("CuePlan" if drill.startswith("plan") else "CueDrill-" + drill) + f"-{locale}.json"
        raw = (RESOURCES / filename).read_bytes()
        tables[drill] = validate(drill, locale, raw)
        sources[filename] = digest(raw)
    frames, captures = {}, {}
    for batch, scene in FRAMES:
        bundle = read(base / f"bundle-{batch}.json")
        if not sources.items() <= bundle["files"].items():
            raise ValueError(f"Text changed since capture {batch}")
        verified = read(base / f"remote-{batch}/fetch-verification.json")
        if not verified["verified"] or verified["snapshot_id"] != read(base / f"manifest-{batch}.json")["snapshot_id"]:
            raise ValueError(f"Unverified batch {batch}")
        folder = base / f"review-{batch}"
        name = f"lesson-{scene}-{locale}"
        meta, = (r for r in read(folder / "frames.json") if r["file"] == name + ".png")
        data = (folder / meta["file"]).read_bytes()
        tree = (folder / (name + "-tree.txt")).read_bytes()
        if digest(data) != meta["sha256"] or digest(tree) != meta["treeHash"]:
            raise ValueError(f"Capture hash mismatch for {name}")
        captures[scene] = dict(batch=batch, snapshot=verified["snapshot_id"], **meta)
        frames[scene] = base64.b64encode(data).decode("ascii")
    return tables, frames, dict(locale=locale, sources=sources, captures=captures)


STYLE = """
:root{font:17px/1.6 system-ui;color:#18352c;background:#f3f5ef}
body{max-width:940px;margin:auto;padding:1rem}h1,h2{line-height:1.18;letter-spacing:-.02em}
h1{font-size:clamp(2rem,5vw,3.2rem);max-width:20em;margin:.4em 0}
header{padding:1.5rem 0}small,header b{color:#416857;letter-spacing:.05em}
section{display:grid;grid-template-columns: minmax(170px,31%) 1fr;gap:2rem;
padding:1.5rem;background:white;margin:0 0 1.2rem;border-radius:18px;break-inside:avoid}
img{width:100%;display:block;height:auto}h2{margin:.3rem 0 1rem}
blockquote{margin:1rem 0;border-left:3px solid #4e8466;padding-left:1rem;color:#305641}
textarea,input{font:inherit;color:inherit;box-sizing:border-box;padding:.7rem;border:1px solid #91a69b;
border-radius:6px;width:100%;background:#fbfcf9}textarea{margin-top:1rem;resize:vertical}
button{background:#195739;color:white;font:inherit;font-weight:600;padding:.65rem 1.4rem;border:0;border-radius:9px}
footer{margin-bottom:2rem}button:focus-visible,input:focus-visible,textarea:focus-visible{outline:3px solid #b07715}
@media(max-width:630px){section{grid-template-columns:1fr;gap:1rem;padding:1rem}img{max-width:320px;margin:auto}}
@media print{body{font-size:11pt}section{break-before:page;grid-template-columns:38% 1fr}footer{display:none}}
"""
DOWNLOAD = """
document.querySelector('button').addEventListener('click', () => {
 const fields = document.querySelectorAll('input,textarea');
 const answers = Object.fromEntries([...fields].map(el => [el.id, el.value.trim()]));
 const data = JSON.stringify({revision: document.body.dataset.rev, language: document.documentElement.lang,
                              answers}, null, 2);
 const a = document.createElement('a');
 a.href = URL.createObjectURL(new Blob([data], {type:'application/json'}));
 a.download = 'cuephys-' + document.documentElement.lang + '-' + document.body.dataset.rev + '.json';
 a.click();
 setTimeout(() => URL.revokeObjectURL(a.href), 3000);
});
"""


def generate(base, code):
    tables, images, proof = inputs(base, code)
    simple, stop, plan = (tables[key] for key in ("drill_c001", "drill_c010", "plan_beginner"))
    en = code == "en"

    def t(english, traditional):
        return english if en else traditional

    topics = [
        ("dose", t("Plan the session", "安排練習"), [],
         t("In your own words, how many attempts do you take at each position? How many attempts are there in each drill? What do the two numbers on either side of × tell you?",
           "請用自己的話說明每個球位要打幾球，兩項練習各要打幾球。畫面上 × 前後的數字各代表什麼？")),
        ("criteria", t("Decide what counts", "判斷練習結果"),
         [simple["nameZh"], simple["standardCriteria"], stop["nameZh"], stop["standardCriteria"]],
         t("In the first drill, you pocket every ball but the cue ball stops against a rail on the fourth shot. What would you record? In the second drill you have three successes at one distance, with a miss between the second and third. How would you score that distance? Explain your reasoning.",
           "第一項練習每球都進，但第四桿母球停下時緊貼庫邊。你會怎麼判定？第二項練習在某個距離成功三次，第二、三次成功之間失敗了一次。這個距離要怎麼算？請說明理由。")),
        ("sectionSwitch", t("Teach shot 4", "教別人打第四桿"), [],
         t("Tell a practice partner where to aim, where to strike the cue ball and what both balls should do. What does the percentage describe?",
           "請教練習夥伴這一桿要往哪裡打，母球要打在哪裡，兩顆球各自應該怎麼走。百分比代表什麼？")),
        ("mediaSwitch", t("Compare the next diagram", "比較下一張圖"), [],
         t("Which shot is shown? How did the tip position and speed change from the previous shot? What does 6 / 8 tell you?",
           "圖中是第幾桿？跟上一桿相比，擊球點與速度有什麼變化？畫面的 6 / 8 代表什麼？")),
        ("diagonal", t("Choose a lesson", "選擇課程"),
         [plan["plan_beginner.stage03.lesson02/summary"], plan["plan_beginner.stage03.lesson03/summary"]],
         t("Explain how to set up the last two lessons. What changes between attempts? Which result would a scratch give you? Which words, if any, would you use differently at your local pool hall?",
           "說說看最後兩堂課要怎麼擺球。每次嘗試可以改變什麼？如果母球落袋，你會怎麼判定？哪些詞跟你平常在球場的說法不一樣？")),
    ]
    proof["questions"] = topics
    rev = digest(json.dumps(proof, sort_keys=True).encode())[:16]
    heading = t("Explain the drills in your own words", "用自己的話說明練習")
    page = [f'<!doctype html><html lang="{code}"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
            f'<title>CuePhys · {heading}</title><style>{STYLE}</style><body data-rev="{rev}">',
            f'<header><b>CuePhys　/　{code}　/　{rev}</b><h1>{heading}</h1>',
            t("Work through these in order. Use only the text and simulator screenshots shown. Mark anything unclear. Your answers stay on this page until you download them. Closing or reloading loses unsaved answers.",
              "請依序作答，只參考這裡的文字和模擬器截圖。看不懂的地方請直接註明。作答內容只留在這一頁，關閉或重新整理前請先下載。"),
            '<p><label>', t("Region, usual language at the table and date", "地區、平常打球使用的語言與日期"),
            '<input id="region" autocomplete="off"></label></p></header>']
    for index, (name, title, excerpts, prompt) in enumerate(topics, 1):
        illustration = f'<img alt="{escape(title)}" src="data:image/png;base64,{images[name]}">' if name in images else "<div></div>"
        page.append(f'<section>{illustration}<div><small>0{index} / 05</small><h2>{escape(title)}</h2>')
        for excerpt in excerpts:
            page.append(f'<blockquote>{escape(excerpt)}</blockquote>')
        page.append(f'<label>{escape(prompt)}<textarea id="{name}" rows="5"></textarea></label></div></section>')
    page.append('<footer><button type="button">' + t("Download answers", "下載作答內容") + '</button></footer>')
    page.append(f'<script>{DOWNLOAD}</script></body></html>')
    path = base / f"reader-{code}.html"
    path.write_text("\n".join(page))
    proof.update(revision=rev, pageSHA256=digest(path.read_bytes()))
    (base / f"reader-{code}.json").write_text(json.dumps(proof, ensure_ascii=False, indent=2) + "\n")
    print(code, rev, len(topics), "questions", len(images), "verified captures")


if __name__ == "__main__":
    for locale in ("en", "zh-Hant"):
        generate(Path(sys.argv[1]), locale)
