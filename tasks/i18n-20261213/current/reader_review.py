"""Generate standalone, single-language comprehension sheets from verified M1 evidence."""
import argparse
import base64
from hashlib import sha256
from html import escape
import json
from pathlib import Path

from content import ROOT, validate
from reader_input import ANSWER_CHECK

RESOURCES = ROOT / "CuePhys/Resources/LanguagePilot"
FRAMES = (("f", "dose"), ("e", "sectionSwitch"), ("e", "mediaSwitch"), ("d", "diagonal"))


def digest(data):
    return sha256(data).hexdigest()


def read(path):
    return json.loads(path.read_bytes())


def review_frames(base, locale, batch):
    if batch is None:
        return FRAMES
    if not batch.isascii() or not batch.isalpha() or not batch.islower():
        raise ValueError("Invalid evidence batch")
    audit = read(base / "native-audit.json")[batch]
    manifest = read(base / f"manifest-{batch}.json")
    if audit["snapshot"] != manifest["snapshot_id"]:
        raise ValueError("Reader results do not match the snapshot")
    suffix = {"en": "English", "zh-Hant": "Traditional"}[locale]
    for case in ("PlanHome" + suffix, "DiagonalLessonTitlesInComposer", "ReaderChangesLanguageWhilePresented"):
        method = "CueLanguageUITests/test" + case
        if audit["results"].get(method) != "Passed":
            raise ValueError(f"Missing passing reader evidence for {method}")
    return tuple((batch, scene) for _, scene in FRAMES)


def inputs(base, locale, batch=None):
    tables = {}
    sources = {}
    for drill in ("drill_c001", "drill_c010", "plan_beginner"):
        filename = ("CuePlan" if drill.startswith("plan") else "CueDrill-" + drill) + f"-{locale}.json"
        raw = (RESOURCES / filename).read_bytes()
        tables[drill] = validate(drill, locale, raw)
        sources[filename] = digest(raw)
    frames, captures = {}, {}
    for batch, scene in review_frames(base, locale, batch):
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
.missing{display:block;color:#852817;font-weight:600;margin:.4rem 0}
[aria-invalid=true]{border-color:#852817;scroll-margin-top:6rem}
footer{margin-bottom:2rem}button:focus-visible,input:focus-visible,textarea:focus-visible{outline:3px solid #b07715}
@media(max-width:630px){section{grid-template-columns:1fr;gap:1rem;padding:1rem}img{max-width:320px;margin:auto}}
@media print{body{font-size:11pt}section{break-before:page;grid-template-columns:38% 1fr}footer{display:none}}
"""
DOWNLOAD = r"""
const fields = [...document.querySelectorAll('input,textarea')];
__ANSWER_CHECK__
function clearWarning(field) {
 field.removeAttribute('aria-invalid');
 field.removeAttribute('aria-describedby');
 document.getElementById(field.id + '-warning')?.remove();
}
for (const field of fields) {
 field.addEventListener('input', () => {
  if (field.hasAttribute('aria-invalid') && hasAnswer(field)) clearWarning(field);
 });
}
document.querySelector('button').addEventListener('click', () => {
 const answers = Object.fromEntries(fields.map(el => [el.id, el.value]));
 const incomplete = fields.filter(el => !hasAnswer(el));
 const en = document.documentElement.lang === 'en';
 for (const field of fields) clearWarning(field);
 if (incomplete.length) {
  const field = incomplete[0];
  const warning = document.createElement('span');
  warning.id = field.id + '-warning';
  warning.className = 'missing';
  warning.setAttribute('role', 'alert');
  field.setAttribute('aria-invalid', 'true');
  field.setAttribute('aria-describedby', warning.id);
  field.closest('label').after(warning);
  warning.textContent = en
   ? 'Draft only. Fill in this field, then download your answers again. If anything is unclear, say so in your own words.'
   : '這份是草稿。請填寫這一欄，再重新下載作答內容。若有看不懂的地方，請直接寫下來。';
  field.focus();
  field.scrollIntoView({block: 'center'});
 }
 const data = JSON.stringify({revision: document.body.dataset.rev, language: document.documentElement.lang,
                              answers}, null, 2);
 const a = document.createElement('a');
 a.href = URL.createObjectURL(new Blob([data], {type:'application/json'}));
 a.download = 'cuephys-' + document.documentElement.lang + '-' + document.body.dataset.rev +
              (incomplete.length ? '-draft.json' : '.json');
 a.click();
 setTimeout(() => URL.revokeObjectURL(a.href), 3000);
});
""".replace("__ANSWER_CHECK__", ANSWER_CHECK)


def generate(base, code, *, batch=None, output=None):
    tables, images, proof = inputs(base, code, batch)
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
    write_sheet(code, topics, images, proof, output or base)


def follow_up_scenes(code, *, readouts):
    """Use both layouts for the scoring question and two shots of layout 1 for the tip question."""
    layout = "Layout " if code == "en" else "球形 "
    scenes = [(layout + str(i), "bothSides", f"gallery-{i}-large") for i in (1, 2)]
    if readouts:
        for i in (1, 2):
            label = f"Layout 1 · Shot {i}" if code == "en" else f"球形 1 · 第 {i} 桿"
            scenes.append((label, "tip", f"sidespin-1-{i}"))
    return scenes


def gallery(base, code, batch, *, readouts=False):
    """Bind both layouts to the same successful run and the distributed c076 text."""
    if not batch.isascii() or not batch.isalpha() or not batch.islower():
        raise ValueError("Invalid gallery batch")
    audit = read(base / "native-audit.json")[batch]
    snapshot = read(base / f"manifest-{batch}.json")["snapshot_id"]
    receipt = read(base / f"remote-{batch}/fetch-verification.json")
    suffix = {"en": "English", "zh-Hant": "Traditional"}[code]
    method = f"CueLanguageUITests/testSidespinGallery{suffix}AtLargeSize"
    if not receipt["verified"] or not receipt["snapshot_id"] == audit["snapshot"] == snapshot:
        raise ValueError("Unverified gallery snapshot")
    if audit["results"].get(method) != "Passed":
        raise ValueError(f"Missing passing gallery evidence for {method}")
    name = f"CueDrill-drill_c076-{code}.json"
    if read(base / f"bundle-{batch}.json")["files"][name] != digest((RESOURCES / name).read_bytes()):
        raise ValueError("Gallery text changed")
    folder = base / f"review-{batch}"
    frames = read(folder / "frames.json")
    captures, images = {}, {}
    scenes = follow_up_scenes(code, readouts=readouts)
    for label, question, scene in scenes:
        stem = f"lesson-{scene}-{code}"
        meta, = (f for f in frames if f["file"] == stem + ".png")
        data = (folder / meta["file"]).read_bytes()
        tree = (folder / (stem + "-tree.txt")).read_bytes()
        if digest(data) != meta["sha256"] or digest(tree) != meta["treeHash"]:
            raise ValueError(f"Gallery hash mismatch for {stem}")
        lines = tree.decode().splitlines()
        layout = label.split(" · ")[0]
        if not any(f"label: '{layout} · " in line and ", Selected" in line for line in lines):
            raise ValueError(f"Wrong selected layout for {stem}")
        if question == "tip":
            shot = int(scene.rsplit("-", 1)[1])
            key = f"tutorialMediaParams_drill_c076_manual01_s0{shot}"
            side = (("Left ", "Right ") if code == "en" else ("左", "右"))[shot - 1]
            power = "Soft" if code == "en" else "輕"
            reading = f"{side}50%, {power} · 1.5 m/s"
            for identifier, value in ((key, reading), ("tutorialMediaPosition", f"{shot + 1} / 15")):
                if not any(f"identifier: '{identifier}', label: '{value}'" in line for line in lines):
                    raise ValueError(f"Wrong full-screen readout for {stem}: {identifier}")
        captures[label] = dict(batch=batch, snapshot=snapshot, **meta)
        images[label] = base64.b64encode(data).decode("ascii")
    if len(set(images.values())) != len(scenes):
        raise ValueError("Duplicate gallery captures")
    return captures, images


def follow_up(code, output, *, base=None, batch=None, readouts=True):
    """Keep these contrast questions separate until the first answers are saved."""
    proof = dict(locale=code, sources={}, captures={})

    def excerpt(identifier, field, *, offline=False):
        if offline:
            path = Path(__file__).parent / "drafts" / code / (identifier + ".json")
        else:
            path = RESOURCES / f"CueDrill-{identifier}-{code}.json"
        raw = path.read_bytes()
        table = validate(identifier, code, raw)
        proof["sources"][str(path.relative_to(ROOT))] = digest(raw)
        return table[field]

    def t(en, hant):
        return en if code == "en" else hant

    topics = [
        ("contact", t("Follow the cue ball", "母球接下來怎麼走"),
         [excerpt("drill_c010", "description"), excerpt("drill_c029", "description", offline=True)],
         t("Describe the cue ball’s path just after it hits the 8 ball in each drill. What accounts for the difference? If a player strikes below center, will the cue ball always come back? Why?",
           "兩項練習中，母球剛碰到 8 號球後各會怎麼走？為什麼會有差別？打在球心下方，母球就一定會往回走嗎？為什麼？")),
        ("bothSides", t("Check the practice record", "核對練習紀錄"),
         [excerpt("drill_c076", "standardCriteria")],
         t("Name the pocket for each layout. A player pockets the 8 ball twice with left sidespin from every position in both layouts. Have they passed? What, if anything, remains to be done?",
           "兩個球形各要打進哪個袋口？有人在兩個球形的每個位置都用左塞打進兩次，這樣算達標嗎？還需要補打嗎？請說明理由。")),
        ("tip", t("Show a practice partner", "示範給球友看"), [],
         t("Show where you would strike the cue ball for the shot with right sidespin. Rotate the diagram a quarter turn. What changes about the shot? How would you explain the amount of spin to a partner using the cue tip and the on-screen readout?",
           "請指出打右塞時皮頭碰到母球的位置。把球桌圖轉 90 度，這一桿的打法有什麼改變？你會怎麼用皮頭和畫面上的讀數跟球友說明加塞的量？")),
    ]
    layouts = {}
    if batch:
        proof["captures"], layouts = gallery(base, code, batch, readouts=readouts)
        if readouts:
            proof["readouts"] = True
            topics[-1] = ("tip", topics[-1][1], [], t(
                "Compare the two shots. Which one uses right sidespin? Show where the tip contacts the cue ball. If you rotate the diagram a quarter turn, what changes about the shot? Explain how you would describe the amount of sidespin using the cue tip and the on-screen readout.",
                "比較這兩桿，哪一桿用了右塞？請指出皮頭碰到母球的位置。把球桌圖轉 90 度，這一桿的打法有什麼改變？你會怎麼用皮頭和畫面上的讀數跟球友說明加塞的量？"))
    write_sheet(code, topics, {}, proof, output, layouts=layouts)


def write_sheet(code, topics, images, proof, output, *, layouts=None):
    def t(en, hant):
        return en if code == "en" else hant

    proof["questions"] = topics
    rev = digest(json.dumps(proof, sort_keys=True).encode())[:16]
    heading = t("Explain the drills in your own words", "用自己的話說明練習")
    if not images:
        heading = t("Compare the shots", "比較兩種打法")
    instructions = (t("Work through these in order. Use only the text and simulator screenshots shown. Mark anything unclear.",
                      "請依序作答，只參考這裡的文字和模擬器截圖。看不懂的地方請直接註明。")
                    if images else
                    t("Save your first answers before starting. For the last question, use the two layouts in Small-Angle Cuts with Sidespin. Mark anything unclear.",
                      "請先下載第一份作答內容，再做這份補充題。最後一題請對照「小角度加側旋」的兩個球形。看不懂的地方請直接註明。"))
    if "intro" in proof:
        heading, instructions = map(escape, proof["intro"])
    if proof.get("readouts"):
        instructions = t("Save your first answers before starting. Use the pictures beside each question. Mark anything unclear.",
                         "請先下載第一份作答內容，再依各題附圖作答。看不懂的地方請直接註明。")
    page = [f'<!doctype html><html lang="{code}"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
            f'<title>CuePhys · {heading}</title><style>{STYLE}</style><body data-rev="{rev}">',
            f'<header><b>CuePhys　/　{code}　/　{rev}</b><h1>{heading}</h1>',
            instructions + t(" Your answers stay on this page until you download them. Closing or reloading loses unsaved answers.",
                             "作答內容只留在這一頁，關閉或重新整理前請先下載。"),
            '<p><label>', t("Region, usual language at the table and date", "地區、平常打球使用的語言與日期"),
            '<input id="region" autocomplete="off"></label></p></header>']
    for index, (name, title, excerpts, prompt) in enumerate(topics, 1):
        illustration = f'<img alt="{escape(title)}" src="data:image/png;base64,{images[name]}">' if name in images else "<div></div>"
        layout = "" if images else ' style="grid-template-columns:1fr"'
        page.append(f'<section{layout}>{illustration if images else ""}<div><small>{index:02} / {len(topics):02}</small><h2>{escape(title)}</h2>')
        for excerpt in excerpts:
            page.append(f'<blockquote>{escape(excerpt)}</blockquote>')
        if layouts and (name == "bothSides" or (name == "tip" and proof.get("readouts"))):
            page.append('<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,270px),1fr));gap:1rem">')
            for label, question, _ in follow_up_scenes(code, readouts=proof.get("readouts")):
                if question != name:
                    continue
                data = layouts[label]
                page.append(f'<figure style="margin:0"><figcaption>{escape(label)}</figcaption>'
                            f'<img alt="{escape(label)}" src="data:image/png;base64,{data}"></figure>')
            page.append('</div>')
        page.append(f'<label>{escape(prompt)}<textarea id="{name}" rows="5"></textarea></label></div></section>')
    page.append('<footer><button type="button">' + t("Download answers", "下載作答內容") + '</button></footer>')
    page.append(f'<script>{DOWNLOAD}</script></body></html>')
    output.mkdir(parents=True, exist_ok=True)
    stem = proof.get("stage", "reader" if images else "follow-up")
    path = output / f"{stem}-{code}.html"
    path.write_text("\n".join(page))
    proof.update(revision=rev, pageSHA256=digest(path.read_bytes()))
    path.with_suffix(".json").write_text(json.dumps(proof, ensure_ascii=False, indent=2) + "\n")
    print(code, rev, len(topics), "questions", len(proof.get("captures", {})), "verified captures")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("--batch", help="Require all four captures from this verified native batch")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--follow-up", action="store_true", help="Only write the three follow-up questions")
    args = parser.parse_args()
    for locale in ("en", "zh-Hant"):
        if args.follow_up:
            follow_up(locale, args.output or args.base, base=args.base, batch=args.batch)
        else:
            generate(args.base, locale, batch=args.batch, output=args.output)
