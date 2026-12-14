"""Build a local, read-only index of unmodified XCUITest attachments for the M1 lesson."""
import argparse
import hashlib
import html
import json
from pathlib import Path
import re
import struct

LANGUAGES = {"zh-Hans": "简体中文", "zh-Hant": "繁體中文", "en": "English"}
SCENES = {"home": "课程收起", "open": "展开后的原始位置", "start": "点击开始前", "overview": "训练概览",
          "grid": "计数录入", "input": "输入 2 后"}
LESSON = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"


def frame(tree, identifier):
    rect = r"\{\{(-?[\d.]+), (-?[\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}"
    hits = re.findall(rect + r", identifier: '" + re.escape(identifier) + "'", tree)
    return list(map(float, hits[0])) if len(hits) == 1 else None


def overlap(a, b):
    return [round(max(0, min(a[i]+a[i+2], b[i]+b[i+2]) - max(a[i], b[i])), 2) for i in (0, 1)]


def media_checks(tree, language, shot):
    """Use the foreground media surface only. The sheet behind it also has readings."""
    identifiers = {"position": "tutorialMediaPosition", "close": "tutorialMediaClose",
                   "zoom": "tutorialMediaZoom", "readout": f"tutorialMediaParams_drill_c010_s{shot:02d}"}
    frames = {key: frame(tree, value) for key, value in identifiers.items()}
    zoom = {"zh-Hans": ("精讲媒体", "缩放"), "zh-Hant": ("精講媒體", "縮放"), "en": ("Guide media", "Zoom")}
    name, scale = zoom[language]
    percent = {4: 48, 5: 63}[shot]
    text = f"Low {percent}%, Medium" if language == "en" else f"低{percent}%, 中"
    checks = {}
    for key, expected in {
        "zoom": f"label: '{name}', value: {scale} 100%",
        "readout": f"label: '{text} · 2.2 m/s'",
        "position": f"label: '{shot+1} / 8'",
    }.items():
        checks[key] = bool(frames[key]) and f"identifier: '{identifiers[key]}', {expected}" in tree
    if all(frames.values()):
        checks["separate"] = all(0 in overlap(frames["zoom"], frames[k]) for k in ("position", "close", "readout"))
    else:
        checks["separate"] = None
    return {"frames": frames, "checks": checks}


def build(folder, restored):
    result = json.loads((folder / "summary.json").read_bytes())
    device, = result["devicesAndConfigurations"]
    meta = device["device"]
    subtitle = f'{meta["modelName"]} · {meta["platform"]} {meta["osVersion"]} · {result["passedTests"]}/{result["totalTestCount"]} 测试通过'
    page = ['''<!doctype html><html lang="zh-Hans"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>CuePhys · 基本功第三阶段第一课</title>
<style>
body{margin:2rem auto;padding:0 16px;max-width:1180px;font:16px/1.5 system-ui;background:#f3f5f4;color:#1e3327}
h2{margin:36px 0 0;border-top:1px solid #c4d4cc;padding-top:16px}a{color:#185f39}
section{display:grid;grid-template-columns:repeat(3,1fr);gap:18px}
figure{margin:0}img{width:100%;display:block;margin:8px 0}figcaption{font-size:14px}
@media(max-width:700px){section{grid-template-columns:1fr}}
</style><h1>基本功 · 第三阶段第一课</h1>''', html.escape(subtitle),
            '<p>正式工程内存日程，三种启动语言分开运行。点图打开原始截图。控件边框可能延伸到滚动裁切区之外，需结合原图与实际点击判断。</p>',
            '<a href="summary.json">测试结果</a> · <a href="screens.json">原图摘要和控件边框</a>']
    if (folder / "lesson-draft-before.png").exists():
        page.append('<p>带分数和笔记的实测 · ' + ' · '.join(
            f'<a href="{p.name}">{label}</a>' for code, label in (("before", "输入后"), ("zh-Hant", "繁中"), ("en", "英文"), ("system", "跟随系统"))
            if (p := folder / f"lesson-draft-{code}.png").exists()) + '</p>')
    records = {}
    scenes = dict(SCENES)
    is_pad = "iPad" in meta["modelName"]
    if any(folder.glob("lesson-guide-*.png")) and not any(folder.glob("lesson-home-*.png")):
        scenes = {}
    if is_pad and any(folder.glob("lesson-trainingPortrait-*.png")):
        scenes = {"trainingPortrait": "单项训练 · 竖屏", "trainingLandscape": "同一训练 · 横屏"}
    if any(folder.glob("lesson-guide-*.png")) or any("testGuideEnglish" in t.get("testName", "")
                                                       for t in result.get("testFailures", [])):
        scenes.update(guide="精讲第四杆", full="全屏第四杆 · 第 5 张", next="全屏第五杆 · 第 6 张")
        if is_pad:
            scenes["fullLandscape"] = "全屏第四杆 · 旋转后"
        if result["failedTests"]:
            page.append('<p><strong>有失败用例。下方标题为操作目标，图片保留失败现场，以控件树和原始测试报告为准。</strong></p>')
        page.append('<p>精讲从训练单项打开。第 1 张为开局图。核对第 4 杆低 48% 和第 5 杆低 63%，速度均为 2.2 m/s。点图看完整系统画面。</p>')
    for scene, title in scenes.items():
        page.append(f"<h2>{title}</h2><section>")
        for language, label in LANGUAGES.items():
            stem = f"lesson-{scene}-{language}"
            name = stem
            if scene == "grid" and language in restored:
                name = "restored-" + ("system" if language == "zh-Hans" else language)
            png, tree = folder / (name + ".png"), folder / (name + "-tree.txt")
            page.append(f"<figure><h3>{label}</h3>")
            if not png.exists() or not tree.exists():
                records[stem] = None
                page.append("<p>缺原图或控件树，待验</p></figure>")
                continue
            raw = png.read_bytes()
            assert raw.startswith(b"\x89PNG\r\n\x1a\n")
            entry = dict(pixels=struct.unpack(">II", raw[16:24]), sha256=hashlib.sha256(raw).hexdigest())
            entry["original"] = png.name
            records[stem] = entry
            page.append(f'<a href="{png.name}"><img loading="lazy" src="{png.name}" alt="{title} {label}"></a>')
            page.append(f'<figcaption><a href="{tree.name}">控件树</a> ')
            if scene == "guide" and "tutorialMediaClose" in tree.read_text():
                page.append("· 拍到未预期的全屏预览，未完成本步。")
                entry["unexpectedPreview"] = True
            if scene in ("full", "fullLandscape", "next"):
                entry["media"] = media_checks(tree.read_text(), language, 5 if scene == "next" else 4)
                labels = {"zoom": "缩放辅助名", "readout": "参数", "position": "页码", "separate": "控件框分离"}
                issues = [labels[k] for k, ok in entry["media"]["checks"].items() if not ok]
                page.append("· 待核对" + "、".join(issues) if issues else "· 页码、参数、缩放辅助名及控件框相符")
            if name != stem:
                page.append(f'· 本图来自切换后恢复的暂停训练。<a href="{stem}.png">另存首次进入帧</a>，不作为验收证据。')
            if scene in ("open", "start"):
                text = tree.read_text()
                a = entry["inline"] = frame(text, LESSON + ".start")
                b = entry["floating"] = frame(text, "trainingHome.startTraining")
                if a and b:
                    w, h = entry["intersection"] = overlap(a, b)
                    page.append(f"· 控件框交集 {w:g} × {h:g} pt" if w*h else "· 两个按钮的控件框不相交")
                else:
                    page.append("· 未能唯一定位两个按钮")
            page.append("</figcaption></figure>")
        page.append("</section>")
    (folder / "screens.json").write_text(json.dumps(records, indent=2, ensure_ascii=False))
    (folder / "index.html").write_text("\n".join(page) + "</html>")
    print(subtitle, "原图与控件树", sum(bool(r) for r in records.values()), "/", len(records))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("review", type=Path)
    parser.add_argument("--restored", nargs="*", choices=LANGUAGES, default=[],
                        help="Use the same run's pause/resume screenshots after visual review. Keep links to the entry frames.")
    args = parser.parse_args()
    build(args.review, args.restored)
