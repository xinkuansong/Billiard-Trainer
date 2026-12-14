"""Index original lesson screenshots alongside their XCTest trees, including failed runs."""
import argparse
import hashlib
import html
import json
from pathlib import Path
import struct
import re

SCENES = {
    "browse": "官方计划与难度筛选", "plan": "基本功计划详情", "stage": "第三阶段第一课",
    "dose": "课次与单项训练量", "arrange": "编排今天", "arranged": "返回首页 · 已入日程",
    "saved": "今日已保存的训练", "record": "展开已保存训练", "savedDetail": "查看已保存记录",
    "yesterday": "昨日未完成", "carried": "已加入今天",
    "largePlan": "最大辅助字号 · 计划", "largeArrange": "最大辅助字号 · 编排", "largeSelection": "最大辅助字号 · 选择摘要",
    "diagonal": "第三阶段 · 课名与选择", "templateConfirm": "删除确认 · 保留原名",
    "templateFailure": "模拟保存失败", "templateKept": "回滚后重新打开菜单",
    "sectionSwitch": "正文换语言 · 第四杆",
    "mediaSwitch": "全屏换语言 · 第五杆", "formationSwitch": "第二球形 · 切换语言",
    "suggest": "建议课 · 还未加入", "adding": "展开建议课", "planned": "加入今日安排",

    "progress": "清台进行中", "progressWide": "横屏 · 清台进行中",
    "completed": "今日已完成", "completedWide": "横屏 · 今日已完成",
    "middleWide": "横屏 · 球形 1 左侧中袋", "cornerWide": "横屏 · 球形 2 左下角袋",
    "returnWide": "横屏 · 切回球形 1", "rotatedBack": "恢复竖屏 · 保留球形 1",

    "weekHome": "辅助大字号 · 本周训练", "weekGoal": "周目标与连续天数", "weekSchedule": "今日安排", "weekOpen": "展开首课并定位开始按钮",
    "largeGrid": "逐杆录入 · 第一杆", "largeInput": "键盘输入 2", "largeResult": "完成休息后 · 进入第二杆",
    "home": "默认字号 · 本周训练", "open": "展开首课", "start": "首课开始入口",
    "overview": "训练总览", "grid": "专项表格", "input": "键盘输入",
    "expanded": "普通字号 · 展开首课",
    "draft": "暂停后切换语言 · 未提交成绩与心得",

    "axTraining": "辅助大字号 · 进入专项", "axRest": "辅助大字号 · 开始休息",
    "axExtended": "增加 30 秒", "axPill": "最小化休息", "axDocked": "向上拖动并吸附", "axReturned": "结束休息后返回专项",
    "rowResume": "首页课程行继续训练", "rowRestored": "回到原专项和休息",
    "nativeBack": "切换语言后 · 原生返回按钮", "nativeGeneral": "返回通用设置",
    "restLanguage": "休息期间从设置切换", "restSession": "同一次休息 · 续计",
    "systemRest": "系统通知中心 · 实时活动", "compactRest": "灵动岛 · 收起",
    "islandRest": "灵动岛 · 展开", "deliveredRest": "后台到点 · 系统通知",
    "manual": "手动选择语言", "relaunch": "手选英语后重启",
    "systemTW": "跟随系统 · zh-TW", "systemHK": "跟随系统 · zh-HK",
    "systemEnglish": "跟随系统 · en", "systemSecond": "跟随系统 · 法语后选 zh-TW",
    "fallback": "双球形 · 未提供英文译文", "middle": "球形 1 · 左侧中袋",
    "corner": "球形 2 · 左下角袋", "return": "切回球形 1",
    "summaryWide": "横屏 · 训练总结", "detailWide": "横屏 · 记录详情", "editorWide": "横屏 · 编辑数据",
    "summaryFailure": "首次写入失败", "summaryRetry": "关闭失败提示再试",
    "summaryPreview": "分享图预览", "summarySaved": "预览返回 · 本课已保存",
    "historyArrival": "跳转历史后的首屏",
    "originalLayouts": "记录当时的两个球形", "editLayouts": "编辑 · 来源已改名或删除",
    "savedLayouts": "再保存 · 旧球形名",
    "score": "专项录入", "note": "课后心得", "summary": "训练总结", "summaryNotes": "总结中的心得",
    "history": "保存并重启后的记录", "detail": "来源与项目顺序", "results": "专项成绩与心得",
    "editor": "编辑数据", "change": "改为 4/15", "reopened": "再次重启后的成绩",
    "unsaved": "未保存就退出", "restart": "重新启动过程（不作首页证据）", "reentry": "重开原课",
    "guide": "第四杆正文", "full": "第四杆全屏", "next": "第五杆全屏",
}
LANGS = {"zh-Hans": "简体中文", "zh-Hant": "繁體中文", "en": "English"}
CSS = """
body{font:16px/1.55 system-ui;background:#f5f6f7;color:#162329;margin:2rem auto;max-width:1500px;padding:0 3%}
nav{display:flex;gap:8px 20px;flex-wrap:wrap}a{color:#146744}h1{font-size:1.7rem}h2{margin-top:2rem}
section{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(285px,100%),1fr));gap:1rem}
figure{margin:0;background:white;padding:10px;border-radius:14px}img{width:100%;height:auto;display:block}
figcaption{padding:.3rem .25rem .7rem;display:flex;justify-content:space-between}small{color:#55666a}
"""

def evidence(base, name, title, items):
    png, tree = base/(name+".png"), base/(name+"-tree.txt")
    if not png.exists() or not tree.exists():
        return ""
    raw = png.read_bytes()
    assert raw.startswith(b"\x89PNG\r\n\x1a\n") and tree.stat().st_size
    width, height = struct.unpack(">II", raw[16:24])
    hierarchy = tree.read_text()
    if "Element subtree:" not in hierarchy:
        title += " · 控件树未响应"
    items.append(dict(file=png.name, width=width, height=height, sha256=hashlib.sha256(raw).hexdigest(),
                      treeHash=hashlib.sha256(tree.read_bytes()).hexdigest()))
    return (f'<figure><figcaption>{title} <a href="{tree.name}">控件树</a></figcaption>'
            f'<a href="{png.name}"><img loading="lazy" src="{png.name}" alt="{title}"></a>'
            f'<small>{width} × {height} px</small></figure>')

def page(base, device, before, transition=False, early_banner=False):
    result = json.loads((base/"summary.json").read_text())
    device = html.escape(device)
    header = "改动前简中对照" if before else "首课保存与历史读回"
    if (base/"lesson-fallback-en.png").is_file() and not (base/"lesson-score-en.png").is_file():
        header = "精讲双球形切换与回退"
    rest = any(base.glob("lesson-axTraining-*.png")) or any(base.glob("lesson-axRest-*.png")) or any(base.glob("lesson-restSession-*.png"))
    if any(base.glob("lesson-nativeBack-*.png")):
        header = "语言设置与原生返回"
    if rest:
        header = "组间休息与语言切换"
    detail = "辅助大字号与跨语言连续计时分开执行。系统画面取自模拟器 SpringBoard。" if rest else "课程与动作快照沿用保存时原文，心得为测试输入。"
    if any(base.glob("lesson-nativeBack-*.png")):
        detail = "切换后保留系统导航栏，逐语点击返回并核对上一级标题。" if not result["failedTests"] else "本次失败，保留旧辅助名称的原始证据。"
    if any(base.glob("lesson-weekHome-*.png")) or any(base.glob("lesson-home-*.png")):
        header = "训练首页与专项录入"
        detail = "首课由测试日程载入。默认字号停在键盘输入，辅助字号检查提交、休息与第二杆。"
    if any(base.glob("lesson-progress-*.png")):
        header = "训练首页与双球形精讲"
        detail = "清台两种状态由本地测试数据载入。精讲入口语言为英语，未译动作保留简中原文。"
    if any(base.glob("lesson-suggest-*.png")):
        header = "今日安排与专项训练"
        detail = "激活计划后先查看建议课，点按加入后核对唯一日程项与主操作。"
    if any(base.glob("lesson-plan-*.png")) or any(base.glob("lesson-saved-*.png")):
        header = "首课计划与训练记录"
        detail = "正式界面，隔离日程与历史记录。已保存内容的名称取自快照。"
    if any(base.glob("lesson-diagonal-*.png")):
        header = "计划用语、模板回滚与精讲"
        detail = "删除仅针对隔离内存库中的固定模板，模拟保存失败。"
    if any(base.glob("lesson-mediaSwitch-*.png")) or any(base.glob("lesson-formationSwitch-*.png")):
        detail += " 精讲使用内部模拟器手势切换偏好，正式界面无此入口。"
    if result["failedTests"]:
        detail += " 本次包含失败用例，已取得的中间画面仅用于定位问题。"
    parts = ['<!doctype html><html lang="zh-Hans"><meta charset="utf-8">',
             '<meta name="viewport" content="width=device-width,initial-scale=1">',
             f'<title>{header} · {device}</title><style>{CSS}</style><body><h1>{header}</h1>',
             f'<p>{device} 模拟器 · <a href="summary.json">本次测试通过 {result["passedTests"]}/{result["totalTestCount"]}</a> · '
             '<a href="tests.json">逐项结果</a> · <a href="frames.json">原图摘要</a> · <a href="geometry.json">控件边界</a></p>',
             f'<p>点图片打开 XCTest 原图。页面只列出已取得原图和控件树的步骤。{detail}</p>']
    cards, links, items = [], [], []
    for scene, label in SCENES.items():
        frames = evidence(base, "lesson-before-"+scene, "简体中文 · 改动前", items) if before else "".join(
            evidence(base, f"lesson-{scene}-{code}", lang, items) for code, lang in LANGS.items())
        if not before:
            for route, action in (("direct", "保存并查看历史"), ("preview", "生成分享图后查看历史")):
                frames += "".join(evidence(base, f"lesson-{scene}-{route}-{code}", f"{lang} · {action}", items)
                                  for code, lang in LANGS.items())
            if scene == "history" and any(base.glob("lesson-history-direct-*.png")):
                label = "历史列表"
        if scene == "axTraining" and transition:
            label = "转场原帧 · 不计入场验收"
        if scene == "deliveredRest" and early_banner:
            label = "横幅展开前 · 此帧仅控件树可证送达"
        if scene == "manual" and not before:
            frames = "".join(evidence(base, "language-"+code, lang, items) for code, lang in LANGS.items())
        if scene == "relaunch" and not before:
            frames = evidence(base, "language-relaunch", "English", items)
        if scene == "expanded" and not before:
            frames = evidence(base, "lesson-expanded", "首课开始入口", items)
        if scene == "draft" and not before:
            frames = evidence(base, "lesson-draft-before", "简体中文 · 切换前", items) + frames
            frames += evidence(base, "lesson-draft-system", "跟随系统 · 简体中文", items)
        if frames:
            links.append(f'<a href="#{scene}">{label}</a>')
            cards.append(f'<h2 id="{scene}">{label}</h2><section>{frames}</section>')
    if (base / "lesson-unreachable.png").exists():
        links.append('<a href="#unreachable">滚动失败现场</a>')
        diagnostic = evidence(base, "lesson-unreachable", "定位失败时的视口", items)
        cards.append(f'<h2 id="unreachable">滚动失败现场</h2><section>{diagnostic}</section>')
    parts += ["<nav>", *links, "</nav>", *cards, "</body></html>"]
    geometry = {}
    rect = r"\{\{(-?[\d.]+), (-?[\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}"
    for item in items:
        name = Path(item["file"]).stem
        text = (base/(name+"-tree.txt")).read_text()
        window = re.search(r"Window \(Main\), .*?"+rect, text)
        if not window:
            geometry[name] = {"tree": "unavailable"}
            continue
        left, top, width, height = map(float, window.groups())
        metrics = {}
        for line in text.splitlines():
            key = re.search(r"identifier: '((?:trainingNote|trainingSummary|trainingDetail)[.][a-zA-Z]+|dataEditorSave|dataEditorCancel|activeTraining[.][a-zA-Z]+|activeTrainingSetProgress|(?:trainingHome|planDetail)[.][a-zA-Z.0-9_-]+|planStage-[a-zA-Z.0-9_-]+|planPoster-plan_beginner|filterChip_入门|tutorial(?:LanguageSwitch|MediaPosition|MediaZoom|TranslationFallback|FormationPicker)|setInput(?:Made|Total|Complete|Menu|Row)[.]1|setNumberKeyboard[.](?:2|完成)|minimizedTraining[.]resume|[+]30S)'",line)
            if key and any(kind in line for kind in ("Button,", "TextField,", "StaticText,", "Other,")):
                control = key.group(1)
            elif "Button," in line and (action := re.search(r"label: '(完成休息|結束休息|End rest|最小化组间休息|最小化組間休息|Minimize rest timer)'", line)):
                control = "finishRest" if action.group(1) in ("完成休息", "結束休息", "End rest") else "minimizeRest"
            elif "StaticText," in line and re.search(r"label: '\d\d:\d\d–\d\d:\d\d'", line):
                control = "timeRange"
            else:
                continue
            match = re.search(rect, line)
            if not match:
                continue
            x,y,w,h = map(float,match.groups())
            metrics[control] = dict(frame=[x,y,w,h],
                                    inWindow=x>=left and y>=top and x+w<=left+width and y+h<=top+height)
        geometry[name] = dict(window=[left,top,width,height], controls=metrics)
    (base/"geometry.json").write_text(json.dumps(geometry, ensure_ascii=False, indent=2)+"\n")
    (base/"frames.json").write_text(json.dumps(items, ensure_ascii=False, indent=2)+"\n")
    (base/"index.html").write_text("\n".join(parts))
    print(base, len(items), "screenshot/tree pairs")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("base", type=Path)
    parser.add_argument("device")
    parser.add_argument("--before", action="store_true")
    parser.add_argument("--transition", action="store_true", help="mark early entry captures as transition frames")
    parser.add_argument("--early-banner", action="store_true", help="mark the notification screenshot as pre-animation")
    args = parser.parse_args()
    page(args.base, args.device, args.before, args.transition, args.early_banner)
