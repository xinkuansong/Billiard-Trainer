"""Index original lesson screenshots alongside their XCTest trees, including failed runs."""
import argparse
import hashlib
import html
import json
from pathlib import Path
import struct
import re

ACCOUNT_SCENES = {
    "help-0": "如何安排训练", "help-target-0": "训练计划",
    "help-1": "忘记记录", "help-target-1": "补记训练",
    "help-2": "回看心得", "help-target-2": "训练心得",
    "help-3": "没有收到提醒", "help-target-3": "训练提醒",
    "help-4": "换手机后恢复记录", "help-target-4": "游客的数据管理",
    "help-account": "已登录时查看恢复说明", "help-sync": "账号的同步选项",
    "help-offline": "离线时查看恢复说明", "help-offline-data": "离线账号的数据管理",
    "login-age": "仅限本机训练 · 从游客头像查看限制",
    "pro-age": "仅限本机训练 · 会员功能限制",
    "restore-age": "仅限本机训练 · 从恢复购买查看限制",
    "login-local": "可登录但旧记录保留在本机 · 登录选项",
    "journal-no-match": "搜索无结果", "journal-match": "命中一条心得", "journal-pair": "同一天的两次训练",
    "membership-failed-inline": "加载失败 · 方案区", "membership-reloaded-inline": "方案区重试后",
    **{f"membership-catalog-{mode}-{stage}": f"{fault} · {label}"
       for mode, fault in (("stall", "商品加载超时"), ("throw", "商品请求抛错"), ("empty", "商品列表为空"))
       for stage, label in (("waiting", "加载中"), ("retry", "可重试"), ("offer", "重试后"),
                            ("no-bar", "未找到加载按钮"), ("stuck", "仍未出现重试"))},
    **{f"membership-{term}-{stage}": f"{plan} · {label}"
       for term, plan in (("monthly", "原月订阅"), ("yearly", "原年订阅"))
       for stage, label in (("profile", "我的"), ("status", "权益与到期日"), ("upgrade", "查看升级方案"))},
    "membership-failed-footer": "加载失败 · 底部操作区", "membership-reloaded-footer": "底部重试后",
    "membership-unexpected-inline": "未出现方案区重试", "membership-unexpected-footer": "未出现底部重试",
    **{f"{route}-{mode}": f"{state} · {page}" for route, page in
       (("help", "帮助"), ("sync", "数据管理"), ("profile", "我的"))
       for mode, state in (("age", "仅限本机训练"), ("local", "游客记录保留在本机"))},
    "multi-settings-plan": "多球练习 · 走位规划", "multi-settings-count": "多球练习 · 球数选择",
    "volume": "多球练习 · 免费局数与解锁",
    "layout-legacy-copy": "布局编辑 · 保留旧版与新副本",
    "layout-more": "每日清台 · 更多菜单", "layout-aids": "每日清台 · 瞄准选择",
    "layout-moved": "布局编辑 · 移动上一步", "layout-applied": "退出编辑 · 已应用的控件位置",
    "layout-selected": "布局编辑 · 已选控件", "layout-personal": "布局编辑 · 个人模版",
    "layout-legacy": "布局编辑 · 旧版恢复", "layout-legacy-save": "布局编辑 · 恢复后保存",
    "angles": "统计 · 角度区间", "cohorts": "统计 · 成绩分组",
    "angle-empty": "统计 · 当前题型无结果",
    "back-about": "关于与反馈 · 返回", "back-general": "通用设置 · 返回",
    "back-help": "帮助 · 返回", "back-info": "个人信息 · 返回", "back-security": "账号安全 · 返回",
    "appearance-light": "通用设置 · 浅色", "appearance-dark": "通用设置 · 深色",
    "appearance-view": "默认视角 · 切回 2D",
    "stats-week": "统计 · 周", "stats-month": "统计 · 月", "stats-year": "统计 · 年",
    "cognitive-detail": "历史 · 单次认知成绩", "stats-rates": "统计 · 分类成功率",
    "stats-chart": "统计 · 时长与均值",
    "v4-home": "旧模版升级 · 今日唯一安排", "v4-expanded": "旧模版 · 展开与次数",
    "v4-overview": "旧模版 · 训练顺序与剂量", "v4-drill": "旧模版 · 进入指定动作",
    "owner-guest": "游客初始设置", "owner-chosen": "手动选择英语", "owner-account": "模拟登录后",
    "owner-signed-out": "退登回到游客", "owner-relaunch": "重启后", "owner-restored": "恢复原设置",
    "builder-help": "首页使用帮助",
    "builder-plans": "训练计划列表",
    "builder-edit": "编辑原名模版",
    "builder-picker": "已选动作与计量",
    "builder-rounds": "训练设置与遍数",
    "builder-save": "保存选项",
    "builder-updated": "调整遍数后 · 保存菜单入口",
    "builder-reopened": "保存后重开",
    "library-replay-ready": "示范 · 播放前", "library-replay": "示范 · 第一杆读数",
    "library-search": "动作库 · 跨语言搜索", "library-detail": "定杆停点 · 横桌详情",
    "library-criteria": "横桌 · 达标目标", "library-guide": "竖图 · 精讲入口",
    "library-shot": "竖图 · 第一杆", "library-favorite": "返回后再进 · 收藏状态",
    "library-add": "加入训练 · 模版建议名",
    **{f"binding-{screen}-{state}": f"{title} · {label}"
       for screen, title in (("info", "个人信息"), ("security", "账号安全"))
       for state, label in (("wechat", "仅微信"), ("returned", "切回简中"), ("apple", "仅 Apple · 未安装微信"),
                            ("installed", "仅 Apple · 已安装微信"), ("both", "双绑定"),
                            ("large", "辅助字号 · 仅 Apple"), ("tip-large", "辅助字号 · 仅微信"),
                            ("large-wide", "辅助字号横屏 · 仅 Apple"), ("tip-large-wide", "辅助字号横屏 · 仅微信"))},
    "binding-picker": "切换语言 · 返回通用设置", "binding-general": "通用设置 · 返回我的",
    "binding-tip-large": "辅助字号 · Apple 绑定提示", "binding-tip-large-wide": "横屏 · Apple 绑定提示",
    "binding-menu-guest": "游客菜单", "binding-info-guest": "游客资料",
    "binding-menu-offline": "离线账号菜单", "binding-info-offline": "离线账号资料",
    "style-settings": "通用设置 · 当前搭配", "style-sound": "通用设置 · 声音",
    "style-room": "球房", "style-table": "球桌", "style-cloth": "台呢",
    "style-ball": "球面图案", "style-cue": "球杆", "style-changed": "更换台呢后重进",
    "style-restored": "恢复原台呢", "about-top": "关于与反馈 · 版本", "about-bottom": "反馈与法律入口",
    "membership-offer": "永久会员 · 商品与价格", "membership-benefits": "权益目录 · 每日清台",
    "membership-empty": "恢复购买 · 无记录", "membership-active": "永久会员 · 已开通",
    "membership-restored": "恢复购买 · 已开通", "membership-return": "恢复购买 · 返回我的",
    "training-menu-journal": "训练首页 · 训练心得", "training-menu-reminder": "训练首页 · 训练提醒",
    "membership-large": "辅助字号 · 购买页",
    "membership-price-large": "辅助字号 · 商品卡", "membership-legal-large": "辅助字号 · 法律说明",
    "membership-login-consent": "模拟登录后选择同步",
    "membership-login-return": "模拟登录后返回原方案",
    "membership-login-large": "辅助字号 · 游客恢复前登录",
    "menu-guest-top": "游客菜单 · 顶部", "menu-guest-bottom": "游客菜单 · 关于行可点时",
    "menu-account-top": "已登录 · 月概览", "menu-account-bottom": "已登录 · 关于行可点时",
    **{f"tour-{i}": f"引导 · {title}" for i, title in enumerate(("瞄准", "分离角", "加塞", "走位", "清台", "训练计划与记录"))},
    "caption-0": "图外说明 · 瞄准", "caption-1": "图外说明 · 分离角", "caption-5": "图外说明 · 训练计划与记录",
    "legacy-sport": "个人信息 · 旧球种",
    "first-sport": "首次填写 · 球种", "first-years": "首次填写 · 球龄", "first-age": "首次填写 · 年龄段",
    "profile": "个人信息", "nickname": "昵称长度校验", "sync": "选择是否开启同步",
    "merge": "选择是否合并游客记录", "sync-failure": "恢复失败", "deleted": "注销后事项",
}

SCENES = {
    "librarySaved": "动作库 · 收藏、搜索词和难度", "libraryScroll": "动作库 · 切语前后滚动位置",
    "languageUnreadable": "历史 · 只有不可读记录", "languageMixedTools": "历史 · 默认标题和原始笔记",
    "languageMixedToolsLight": "历史 · 浅色外观下的工具记录",
    "photoDenied": "模拟拒绝相册权限", "photoRestricted": "模拟相册访问受限", "photoFailed": "模拟相册写入失败",
    "c076-side": "小角度带塞 · 左侧中袋", "c076-corner": "小角度带塞 · 左下角袋",
    "browse": "官方计划与难度筛选", "plan": "基本功计划详情", "stage": "第三阶段第一课",
    "dose": "课次与单项训练量", "arrange": "编排今天", "arranged": "返回首页 · 已入日程",
    "saved": "今日已保存的训练", "record": "展开已保存训练", "savedDetail": "查看已保存记录",
    "priorDay": "跨日前 · 在列", "overnight": "跨日回前台 · 等待确认", "overnightCarried": "跨日 · 确认加入后",
    "yesterday": "昨日未完成", "carried": "已加入今天",
    "largePlan": "最大辅助字号 · 计划", "largeArrange": "最大辅助字号 · 编排", "largeSelection": "最大辅助字号 · 选择摘要",
    "diagonal": "第三阶段 · 课名与选择", "templateConfirm": "删除确认 · 保留原名",
    "templateName": "模版内的动作名", "templateFailure": "模拟保存失败", "templateKept": "回滚后重新打开菜单",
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
    "totalStart": "总球数改动前",
    "totalDraft": "编辑总球数 · 末位删除",
    "totalConfirm": "收起键盘后 · 核对杆号与成绩",
    "totalBlocked": "结束训练前的错误提示",
    "totalRefocus": "再次编辑 · 英文提示与键盘",
    "totalReturn": "从总览返回出错的动作",
    "totalCorrected": "总球数修正为 12",
    "totalAdvanced": "确认成绩后进入下一杆",
    "restResumed": "切语后恢复 · 核对时长、选项和表头",
    "restFolded": "核对球台示意的展开状态",
    "draft": "暂停后切换语言 · 未提交成绩与心得",

    "axTraining": "辅助大字号 · 进入专项", "axRest": "辅助大字号 · 开始休息",
    "axExtended": "增加 30 秒", "axPill": "最小化休息", "axDocked": "向上拖动并吸附", "axReturned": "结束休息后返回专项",
    "rowResume": "首页课程行继续训练", "rowRestored": "回到原专项和休息",
    "nativeBack": "切换语言后 · 原生返回按钮", "nativeGeneral": "返回通用设置",
    **{name + size: label + suffix
       for name, label in (("restPicker", "休息时长 · 初始值"), ("restLongest", "休息时长 · 最长值"),
                           ("restUpdated", "返回训练 · 120 秒"), ("restColumns", "恢复计时和成功率"),
                           ("restTable", "球台示意 · 重新展开"))
       for size, suffix in (("", ""), ("-large", " · 最大辅助字号"))},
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
    "accountNotice": "微信不可用 · 授权返回",
    "missingTop": "精讲首屏与语言提示", "missingCard": "缺图占位与原图注",
    "missingEnd": "跳到末尾 · 最后一段", "missingExpanded": "回到顶部 · 展开后的完整技术原理",
    "missingFirst": "首杆正文及读数", "missingShot1": "全屏 1 / 7 · 第一杆",
    "missingShot4": "全屏 4 / 7 · 第四杆", "missingShot7": "全屏 7 / 7 · 第七杆",
    "missingReturn": "关闭精讲 · 计时状态和组号", "missingScrollError": "未能定位目标控件",
    "trainingPortrait": "训练中 · 竖屏", "trainingLandscape": "训练中 · 横屏",
    "readerInitial": "训练内打开精讲", "readerFirstDrag": "第一次滚动后", "readerSecondDrag": "第二次滚动后",
    "guide": "第四杆正文", "full": "第四杆全屏", "fullLandscape": "横屏 · 第四杆全屏", "next": "第五杆全屏",
}
LANGS = {"zh-Hans": "简体中文", "zh-Hant": "繁體中文", "en": "English"}
CSS = """
body{font:16px/1.55 system-ui;background:#f5f6f7;color:#162329;margin:2rem auto;max-width:1500px;padding:0 3%}
nav{display:flex;gap:8px 20px;flex-wrap:wrap}a{color:#146744}h1{font-size:1.7rem}h2{margin-top:2rem}
section{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(285px,100%),1fr));gap:1rem}
figure{margin:0;background:white;padding:10px;border-radius:14px}img{width:100%;height:auto;display:block}
figcaption{padding:.3rem .25rem .7rem;display:flex;justify-content:space-between}small{color:#55666a}
"""

def attachment_stem(name):
    """Strip XCTest metadata without truncating e.g. drill_c023-en-tree."""
    path = Path(name)
    base = re.sub(r"_\d+_[\da-fA-F]{8}(?:-[\da-fA-F]{4}){3}-[\da-fA-F]{12}$", "", path.stem)
    # Xcode may treat the part after a dot in an attachment name as its extension.
    # Keep zoneFigure and flowFigure distinct and normalize to the new scene names.
    if (base.startswith("language-theory-") and base != path.stem
            and re.fullmatch(r"\.[A-Za-z0-9]+Figure(?:-[\w-]+)?", path.suffix)):
        return base + "-" + path.suffix[1:]
    return base


def shared_scenes(base):
    """Link to originals by XCTest method when a scene name is reused across tests."""
    archive = base / "all"
    manifest = archive / "manifest.json"
    if not manifest.is_file():
        return ""
    scenes = {}
    for test in json.loads(manifest.read_bytes()):
        pairs = {}
        for item in test["attachments"]:
            name = attachment_stem(item.get("suggestedHumanReadableName", ""))
            file = item.get("exportedFileName", "")
            if not name or not re.fullmatch(r"[\w.-]+\.(png|txt)", file) or not (archive / file).is_file():
                continue
            kind = Path(file).suffix
            if kind == ".txt":
                name = name.removesuffix("-tree").removesuffix("-accessibility")
            pairs.setdefault(name, {}).setdefault(kind, []).append(file)
        for name, files in pairs.items():
            if ".png" in files:
                scenes.setdefault(name, []).append((test["testIdentifier"], files))
    rows = []
    for name, entries in sorted(scenes.items()):
        if len(entries) < 2:
            continue
        for method, files in entries:
            links = [f'<a href="all/{file}">{label}</a>' for ext, label in
                     ((".png", "原图"), (".txt", "控件树")) for file in files.get(ext, [])]
            rows.append(f'<li>{html.escape(name)} · {html.escape(method)} · {" · ".join(links)}</li>')
    return '<ul style="overflow-wrap:anywhere">' + "".join(rows) + '</ul>' if rows else ""


FRAME_RECT = r"\{\{(-?[\d.]+), (-?[\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}"
MAIN_WINDOW = re.compile(r"Window \(Main\), .*?" + FRAME_RECT)


def evidence(base, name, title, items):
    png, tree = base/(name+".png"), base/(name+"-tree.txt")
    if not png.exists() or not tree.exists():
        return ""
    raw = png.read_bytes()
    assert raw.startswith(b"\x89PNG\r\n\x1a\n") and tree.stat().st_size
    width, height = struct.unpack(">II", raw[16:24])
    hierarchy = tree.read_text()
    # XCUIScreen can encode portrait pixels with a rotation tag on iPad.
    # Use the app window for layout, retaining IHDR dimensions for the archive.
    size = f"PNG 编码 {width} × {height} px"
    if window := MAIN_WINDOW.search(hierarchy):
        w, h = map(float, window.groups()[2:])
        size = f"主窗口 {w:g} × {h:g} pt · {size}"
    if "Element subtree:" not in hierarchy:
        title += " · 控件树未响应"
    items.append(dict(file=png.name, width=width, height=height, sha256=hashlib.sha256(raw).hexdigest(),
                      treeHash=hashlib.sha256(tree.read_bytes()).hexdigest()))
    return (f'<figure><figcaption>{title} <a href="{tree.name}">控件树</a></figcaption>'
            f'<a href="{png.name}"><img loading="lazy" src="{png.name}" alt="{title}"></a>'
            f'<small>{size}</small></figure>')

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
    if (base / "lesson-guide-en.png").is_file() and all(
            path.stem in {"lesson-expanded", "lesson-guide-en", "lesson-full-en", "lesson-next-en"}
            for path in base.glob("lesson-*.png")):
        header = "常规包 · 英语精讲"
        detail = "开局图在内的八张图按原顺序读取，复核第四杆正文和第四、五杆的全屏读数。"
    if any(base.glob("lesson-missing*.png")):
        header = "首课缺图 · 定杆停点"
        detail = "隔离构建移除了开局图，保留其余七张逐杆图。标题、图注和打点读数按原课核对。"
    if any(base.glob("lesson-missingEnd-*.png")):
        detail = "缺图专项复核。展开训练中的精讲弹层，点按右下方的箭头读到最后一段，再回到顶部。"
    if any(base.glob("login-unavailable-*.png")):
        header = "登录页 · 微信不可用"
        detail = "模拟器强制展示微信入口，点按后按实际安装状态失败。未登录真实账号。"
    if transition and any(base.glob("lesson-missingEnd-*.png")):
        header = "精讲滚动中 · 仅作定位"
        detail = "这组截图和控件树先于稳定位置断言，均不能证明目标段落可读。"
    account = any(any(base.glob(f"language-{scene}-*.png")) for scene in ACCOUNT_SCENES)
    if account:
        header = "个人信息与账号提示"
        detail = "使用模拟器隔离数据。"
        if any(base.glob("language-binding-*.png")):
            header = "个人信息与账号安全"
            detail = "隔离身份，登录和微信安装状态均由测试指定。未发起真实授权。"
        if any(base.glob("language-style-*.png")) or any(base.glob("language-about-*.png")):
            header = "通用设置、外观与关于" + (" · 账号绑定" if any(base.glob("language-binding-*.png")) else "")
            detail = "使用隔离账号。外观预览按实际场景读取。未打开评分、邮件和法律链接。"
        if any(base.glob("language-owner-*.png")):
            header = "本机语言偏好与账号切换"
            detail = "在隔离模拟器中使用本地模拟账号。每张图仅代表当前步骤，完整结果以对应测试为准。"
        if any(base.glob("language-library-*.png")):
            header = "动作库与精讲" + (" · 本机语言偏好" if any(base.glob("language-owner-*.png")) else "")
            detail = "隔离模拟器。详情使用横桌，精讲使用竖图，袋口文字随页面变化。账号流程使用本地替身。"
        if any(base.glob("language-membership-*.png")):
            header = "购买与已开通权益"
            detail = "App 原生模拟器，使用本地 StoreKit 和隔离账号。保留截图时的滚动位置。系统语言为简中，辅助字号仅测英语。"
        if any(base.glob("language-membership-catalog-*.png")):
            header = "会员商品加载与重试"
            detail = "模拟器隔离副本仅给首次请求注入故障，重试读取本地 StoreKit 商品。未发起购买。"
            if any(base.glob("language-membership-catalog-empty-*.png")):
                detail += "空列表使用设备分支的提示，未连接生产环境。"
        if any(base.glob("language-membership-monthly-*.png")) or any(base.glob("language-membership-yearly-*.png")):
            header = "原订阅的到期日与升级方案"
            detail = "模拟身份、本地 StoreKit 测试交易。核对到期日与可见的升级方案，未真实购买或管理订阅。"
        if any(base.glob("language-help-*.png")) or any(base.glob("language-journal-*.png")):
            header = "训练帮助、心得与数据管理"
            detail = "测试使用隔离的模拟身份与本地记录。用户笔记保留原文，未连接真实账号。"
        if any(base.glob("language-sync-*.png")):
            detail += "同步使用离线响应，未执行线上注销。"
        if any(base.glob("language-menu-*.png")):
            detail += "“关于行可点时”按可操作性取图，不保证已到页面最底端。"
        if (base / "lesson-draft-before.png").exists():
            header = "首次引导、个人菜单与训练中切换"
            detail = "模拟器隔离数据。首课在暂停时录入成绩和心得，从个人菜单进入设置，切换语言后返回原课。“关于行可点时”不保证已到页面最底端。"
    if any(base.glob("language-builder-*.png")) or any(base.glob("template-*.png")) or any(base.glob("09*-custom-*.png")):
        header = "训练模版与遍数设置"
        detail = "使用隔离测试数据。模版名按输入原样显示。"
        if any(base.glob("lesson-*.png")):
            header += "及训练、精讲回归"
    if any(base.glob("lesson-totalDraft-*.png")):
        header = "训练记录 · 总球数编辑"
        detail = "在首课专项第一杆录入两个进球，再把总数从 15 改到 1。对照收起键盘前后的杆号与总成绩。"
    if any(base.glob("lesson-readerInitial-*.png")):
        header = "训练与精讲" if not account else header + "及训练内精讲"
        detail += " 精讲首屏和两次滚动取图分列，半高弹层允许继续展开阅读。"
    if any(base.glob("language-volume-*.png")):
        header = "练习额度"
        detail = "仅核对共用训练量区域。测试账号使用隔离额度，未发起购买。多球设置的其他内容分批接入。"
    if any(base.glob("language-multi-settings-*.png")):
        header = "多球练习设置"
        detail = "模拟器隔离数据。按原顺序核对玩法、训练模式、数量和重置。"
    if any(base.glob("language-layout-*.png")):
        header = "球桌布局与旧版模版恢复"
        detail = "模拟器隔离偏好。旧版恢复使用测试模版，保留自定义名称。"
    if any(base.glob("lesson-librarySaved-*.png")):
        header = "动作库切语" + ("与球桌布局" if any(base.glob("language-layout-*.png")) else "")
        detail = "从设置切换语言，核对同一动作的收藏和查询条件。布局编辑使用隔离偏好。"
    if any(base.glob("lesson-languageMixedTools*.png")) or any(base.glob("lesson-languageUnreadable-*.png")):
        header = "历史可用性与工具读数"
        detail = "历史样本来自隔离内存库。工具记录中的原始笔记保持原文。"
    if any(base.glob("lesson-photoDenied-*.png")):
        header = "分享保存失败与历史记录"
        detail = "相册授权和写入失败由测试模拟，未写入真实相册。"
    if any(base.glob("lesson-c076-*.png")):
        header = "小角度带塞 · 双球形和语言切换"
        detail = "模拟器使用精讲内的调试切换入口。缺包回退与正常读取分开核对。"
    if any(base.glob("language-v4-*.png")):
        header = "旧自建模版升级与重启" + ("、遍数与编辑" if any(base.glob("language-builder-*.png")) else "")
        detail = "用独立 V4 文件库迁移。第一次用英语，后续重启不再造数，分别核对繁中和简中。"
    if any(base.glob("language-three-*.png")) or any(base.glob("language-twoBall-*.png")):
        header = "小屏练习、统计与账号切换"
        detail = "模拟器固定题及隔离账号。设置、题目、得分和重试按实际取得的画面列出。"
    if any(base.glob("language-appearance-*.png")):
        header = "通用设置与统计时段"
        detail = "外观在同一游客会话中切换。统计页使用隔离样本。控件树读值与真机读屏分开验收。"
    if any(base.glob("lesson-restPicker-*.png")):
        header = "首课 · 休息时长和训练记录"
        detail = "通过日程进入首课。核对时长滚轮、计时与成功率、球台示意和成绩更正。"
    if any(base.glob("lesson-restFolded-*.png")):
        header = "首课 · 训练选项与切语恢复"
        detail = "简中先关闭每组计时、成功率并收起球台。经设置切换语言，恢复后核对实际开关、列和球台。未执行的步骤保留空缺。"
    safety = {
        'safety-rail': '靠库后的选择与一库解球',
        'safety-control': '控制落点与解球机会',
        'safety-check': '防守自检',
        'safety-opponent': '评估对手的解球能力',
        'safety-alternatives': '检查对手还能怎样打',
        't10': '防守课开篇',
        'theoryT10-dimensionFigure': '防守的三个面向',
        'theoryT10-ladderFigure': '简化防守目标',
    }
    safety_run = any(base.glob('language-theory-nav-en-safety-*.png'))
    if safety_run:
        header = "英文防守课 · 解球选择和借库路线"
        detail = "从练习页打开防守课，逐段滚动核对。用不同画面检查解球选择、特定的一库解球和对手能力。"
    tabs = any(base.glob("lesson-tabs-*.png"))
    if tabs:
        header = "五个标签页切语前后"
        detail = "从月统计进入我的，在通用设置切换语言后逐级返回。依次使用英语、繁体中文，再恢复跟随简中系统。"
    if result["failedTests"]:
        detail += " 本次包含失败用例，已取得的中间画面仅用于定位问题。"
    parts = ['<!doctype html><html lang="zh-Hans"><meta charset="utf-8">',
             '<meta name="viewport" content="width=device-width,initial-scale=1">',
             f'<title>{header} · {device}</title><style>{CSS}</style><body><h1>{header}</h1>',
             f'<p>{device} 模拟器 · <a href="summary.json">本次测试通过 {result["passedTests"]}/{result["totalTestCount"]}</a> · '
             '<a href="tests.json">逐项结果</a> · <a href="frames.json">原图摘要</a> · <a href="geometry.json">控件边界</a></p>',
             f'<p>点图片打开 XCTest 原图。页面只列出已取得原图和控件树的步骤。{detail}</p>']
    cards, links, items = [], [], []
    if tabs:
        groups = [("profile", "我的 · 从设置返回"), ("stats", "记录 · 月统计"),
                  ("practice", "练习 · 走位"), ("drills", "动作库 · 入门"), ("training", "训练首页")]
        for key, label in [("start", "初始状态 · 月统计"), *groups]:
            if key == "start":
                frames = evidence(base, "lesson-tabs-start", "简体中文 · 切换前", items)
            else:
                frames = "".join(evidence(base, f"lesson-tabs-{key}-{code}", title, items) for code, title in
                                 [("en", "English"), ("zh-Hant", "繁體中文"), ("system", "跟随系统 · 简体中文")])
            if frames:
                links.append(f'<a href="#tabs-{key}">{label}</a>')
                cards.append(f'<h2 id="tabs-{key}">{label}</h2><section>{frames}</section>')
    for scene, label in {**ACCOUNT_SCENES, **SCENES, "weekly-streak": "首页 · 连续天数",
                         "history-metrics": "历史 · 认知与工具读数"}.items():
        frames = evidence(base, "lesson-before-"+scene, "简体中文 · 改动前", items) if before else "".join(
            evidence(base, f"lesson-{scene}-{code}", lang, items) for code, lang in LANGS.items())
        if not before:
            for route, action in (("direct", "保存并查看历史"), ("preview", "生成分享图后查看历史")):
                frames += "".join(evidence(base, f"lesson-{scene}-{route}-{code}", f"{lang} · {action}", items)
                                  for code, lang in LANGS.items())
            if scene == "history" and any(base.glob("lesson-history-direct-*.png")):
                label = "历史列表"
        if transition and scene in ("missingEnd", "missingExpanded"):
            label = "滚动中 · 不作完整阅读证据"
        if scene == "axTraining" and transition:
            label = "转场原帧 · 不计入场验收"
        if scene == "deliveredRest" and early_banner:
            label = "横幅展开前 · 此帧仅控件树可证送达"
        if scene in ("weekly-streak", "history-metrics"):
            frames = "".join(evidence(base, f"{scene}-{code}", lang, items) for code, lang in LANGS.items())
        if scene in ACCOUNT_SCENES:
            frames = "".join(evidence(base, f"language-{scene}-{code}", lang, items) for code, lang in LANGS.items())
        if scene == "manual" and not before:
            frames = "".join(evidence(base, "language-"+code, lang, items) for code, lang in LANGS.items())
        if scene == "relaunch" and not before:
            frames = evidence(base, "language-relaunch", "English", items)
        if scene == "accountNotice" and not before:
            frames = "".join(evidence(base, f"login-unavailable-{code}", lang, items) for code, lang in LANGS.items())
        if scene == "expanded" and not before:
            frames = evidence(base, "lesson-expanded", "首课开始入口", items)
        if scene == "draft" and not before:
            frames = evidence(base, "lesson-draft-before", "简体中文 · 切换前", items) + frames
            frames += evidence(base, "lesson-draft-system", "跟随系统 · 简体中文", items)
        if frames:
            links.append(f'<a href="#{scene}">{label}</a>')
            cards.append(f'<h2 id="{scene}">{label}</h2><section>{frames}</section>')
    for scene, label in (("minimized", "语言设置 · 悬浮入口"), ("restored", "回到原课 · 计时状态")):
        frames = "".join(evidence(base, f"{scene}-{code}", lang, items) for code, lang in
                         [("zh-Hant", "繁體中文"), ("en", "English"), ("system", "跟随系统 · 简体中文")])
        if frames:
            links.append(f'<a href="#{scene}">{label}</a>')
            cards.append(f'<h2 id="{scene}">{label}</h2><section>{frames}</section>')
    extras = {"09-custom-plan-rounds-stepper": "双球形 · 一遍", "09b-custom-plan-two-passes": "双球形 · 两遍"}
    for path in sorted(base.glob("template-*.png")):
        if re.fullmatch(r"template-(trainingHome|planList)-[0-9]+", path.stem):
            source = "首页" if "trainingHome" in path.stem else "计划列表"
            extras[path.stem] = f"{source} · {path.stem.split('-')[-1]} 个动作"
    for scene, label in extras.items():
        frames = evidence(base, scene, "简体中文", items)
        if frames:
            links.append(f'<a href="#{scene}">{label}</a>')
            cards.append(f'<h2 id="{scene}">{label}</h2><section>{frames}</section>')
    if (base / "lesson-unreachable.png").exists():
        links.append('<a href="#unreachable">滚动失败现场</a>')
        diagnostic = evidence(base, "lesson-unreachable", "定位失败时的视口", items)
        cards.append(f'<h2 id="unreachable">滚动失败现场</h2><section>{diagnostic}</section>')
    # New native suites place the language code either before or after the step.
    # Do not drop valid pairs when the same job also has an older named scene.
    indexed = {item["file"] for item in items}
    groups = {}
    for path in sorted(base.glob("language-*.png")):
        if path.name in indexed or path.stem.startswith("language-library-reference-drill_") or not (base / (path.stem + "-tree.txt")).exists():
            continue
        stem = path.stem.removeprefix("language-")
        match = re.search(r"(?:^|-)(zh-Hans|zh-Hant|en)(?=-|$)", stem)
        if not match:
            continue
        code = match.group(1)
        name = (stem[:match.start()] + stem[match.end():]).strip("-")
        groups.setdefault(name, {})[code] = path.stem
    for i, (group, files) in enumerate(groups.items()):
        prefix = 'theory-nav-en-'
        scene = files.get('en', '').removeprefix('language-' + prefix)
        label = html.escape(safety.get(scene, group) if safety_run else group)
        frames = "".join(evidence(base, files[code], title, items) for code, title in LANGS.items() if code in files)
        links.append(f'<a href="#extra-{i}">{label}</a>')
        cards.append(f'<h2 id="extra-{i}">{label}</h2><section>{frames}</section>')
    # Keep previously published scene numbers. Some document suites use
    # their own prefix, and extraction used to lose IDs at the first "_".
    indexed = {item["file"] for item in items}
    extra = []
    for path in sorted(base.glob("*.png")):
        if path.name in indexed or not (base / (path.stem + "-tree.txt")).is_file():
            continue
        if not re.fullmatch(r"(?:aim|methods|adjustments|lesson|chart|ghost|routine)-[\w-]+|language-history-(?:facts|disk)-result|language-library-reference-drill_c[0-9]+-(?:en|zh-Hant|zh-Hans)",
                            path.stem):
            continue
        extra.append(evidence(base, path.stem, html.escape(path.stem), items))
    if extra:
        links.append('<a href="#additional">其他图文与步骤</a>')
        cards.append('<h2 id="additional">其他图文与步骤</h2><section>' + ''.join(extra) + '</section>')
    shared = shared_scenes(base)
    if shared:
        links.insert(0, '<a href="#shared">按测试查看同名原件</a>')
        cards.append('<h2 id="shared">按测试查看同名原件</h2>' + shared)
    parts += ["<nav>", *links, "</nav>", *cards, "</body></html>"]
    geometry = {}
    for item in items:
        name = Path(item["file"]).stem
        text = (base/(name+"-tree.txt")).read_text()
        window = MAIN_WINDOW.search(text)
        if not window:
            geometry[name] = {"tree": "unavailable"}
            continue
        left, top, width, height = map(float, window.groups())
        metrics = {}
        for line in text.splitlines():
            key = re.search(r"identifier: '((?:drillDetail|settings|firstRun|personalInfo|onboarding|profile|subscription)[.][a-zA-Z0-9._+-]+|(?:trainingNote|trainingSummary|trainingDetail)[.][a-zA-Z]+|drillPlayButton|drillScene[.](?:step|cameraMode|renderViewport)|drillShotHUDBar|librarySearchField|drillCard_drill_c0(?:01|10)|addToTrainingButton|newPlanNameField|createPlanAndAddButton|bottomTryoutButton|dataEditorSave|dataEditorCancel|activeTraining[.][a-zA-Z]+|activeTrainingSetProgress|(?:trainingHome|planDetail)[.][a-zA-Z.0-9_-]+|planStage-[a-zA-Z.0-9_-]+|planPoster-plan_beginner|filterChip_入门|training[.]tutorial[.]close|tutorial(?:LanguageSwitch|ScrollTopButton|ScrollBottomButton|MediaPosition|MediaClose|MediaZoom|MediaParams_drill_c010_s0[1-7]|TranslationFallback|FormationPicker)|setInput(?:Made|Total|Complete|Menu|Row)[.]1|setNumberKeyboard[.](?:2|完成)|minimizedTraining[.]resume|[+]30S)'",line)
            if key and any(kind in line for kind in ("Button,", "TextField,", "StaticText,", "Other,", "ScrollView,", "Link,")):
                control = key.group(1)
            elif any(f"label: '{label}'" in line for label in ("配图暂缺", "暫無配圖", "Image unavailable")):
                control = "tutorialMissing"
            elif "Button," in line and (action := re.search(r"label: '(完成休息|結束休息|End rest|最小化组间休息|最小化組間休息|Minimize rest timer)'", line)):
                control = "finishRest" if action.group(1) in ("完成休息", "結束休息", "End rest") else "minimizeRest"
            elif "StaticText," in line and re.search(r"label: '\d\d:\d\d–\d\d:\d\d'", line):
                control = "timeRange"
            else:
                continue
            match = re.search(FRAME_RECT, line)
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
