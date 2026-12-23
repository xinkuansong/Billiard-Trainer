"""Local inventories for I07 (markets/languages) and I08 (decisions/acceptance)."""
import csv
import re
from pathlib import Path

LAUNCH = "tasks/launch-20261110/2027-01-01/"
MARKET = "tasks/launch-20261110/international-privacy-20261219/"
ASC = "tasks/launch-20261110/ASC-商店与内购配置-20261211.md"
TEST = "tasks/test-plans/TP-P8-CuePhys-1.0.md"
BRAND = "docs/design/CuePhys品牌视觉标准.md"
DISCUSSION = "docs/00-讨论记录.md"
LOG = "tasks/IMPLEMENTATION-LOG.md"
WEB = "website/docs/R5-CANDIDATE.md"


def reference(path, first, last=None):
    return f"{path}#L{first}" + (f"-L{last}" if last else "")


def card(id, volume, title, value, refs, conditions, kind="原件", exceptions=None, aliases=None):
    return dict(id=id, volume=volume, title=title, summary=value,
                aliases=aliases or [], sources=refs, body=f"{value}\n\n适用范围：{conditions}",
                related=[], state="待核", claims=[
                    dict(key=id, value=value, sources=refs, conditions=conditions,
                         kind=kind, exceptions=exceptions or [])])


def market_entries(root):
    yield card("inventory.market.policy", "V12", "全球发行决定与暂缓依据",
               "2026-12-19 上海单区方案初筛覆盖175个地区，建议暂缓6个、现行依据不足21个、其余148个逐项核查。没有正式批准市场。",
               [reference(MARKET+"CURRENT.md", 9, 13), reference(MARKET+"CURRENT.md", 46)],
               "现有游客、Apple/微信登录、永久会员和可选同步架构；当地法律与实际商店供应仍待核。",
               "原件", ["历史4、9、39数字不能继续作为首发名单。"], ["全球首发", "上海单区", "地区暂缓"])
    with (root / MARKET / "markets.tsv").open(encoding="utf-8", newline="") as source:
        rows = csv.DictReader(source, delimiter="\t")
        for row in rows:
            code = row["地区代码"]
            country = row["国家或地区"]
            value = f"{country}：原分组{row['主要分组']}；当前流程评估{row['当前流程评估']}；发行决定{row['发行决定']}。"
            yield card(f"inventory.market.{code.lower()}", "V12", f"{country}发行评估", value,
                       [reference(MARKET+"markets.tsv", rows.line_num)],
                       "地区原表的当前流程评估及发行决定字段，作为2026-12-19底稿，不作实时法律判断。",
                       exceptions=["详查同行的开放前条件和公开资料；具体法律适用、当地链路、支付与批准须另取证。"],
                       aliases=[code, country, row["主要分组"]])


def international_entries(root):
    yield card("inventory.language.client", "V10", "App 客户端三语开关与回退",
               "CueLanguage 声明简中、繁中、英语，DEBUG 开放三语，其他构建只开放简中；选择已启用语言优先，否则按系统语言顺序匹配，再按英语、简中、繁中回退。",
               [reference("CuePhys/Core/Localization/CueLanguage.swift", 3, 15),
                reference("CuePhys/Core/Localization/CueLanguage.swift", 25, 56)],
               "当前源码声明；系统语言是显示用途，不用于地区、时区和训练单位。",
               "实现", ["正式三语签名包尚需独立验证。"], ["简体中文", "繁體中文", "English"])
    yield card("inventory.language.store", "V10", "商店主要语言、宣传页及首启",
               "商店主要语言待恢复后台后读回，优先评估英语美国；三语宣传分别配置，实际首启与商店回退逐店核查。候选素材六组共60张海报、18条视频和18张封面。",
               [reference(ASC, 40, 49)], "仅为12-19本地候选计划；待1.0定稿及用户恢复授权。",
               exceptions=["素材数量不代表已上传；App 正式语言须以包验收为准。"])
    yield card("inventory.brand.identity", "V10", "CuePhys 品牌定位和名称",
               "2026-11-09决定统一 CuePhys 产品、桌面、商店和对外办理名称；品牌面向全球台球爱好者，强调专业、真实和精致。",
               [reference(DISCUSSION, 105, 107), reference(BRAND, 3, 5)],
               "已记录的名称和视觉选择；权利、备案和上线另核。", "决定", aliases=["球迹", "品牌命名"])
    yield card("inventory.brand.visual", "V10", "品牌绿、金色 Pro 与真实台球视觉",
               "App 采用 F5 掠风贯通版，C 上沿保留原长，带剑纹的球杆贯通至圆环球。主画面将 F5 置于 CuePhys 字标上方。商店沿用品牌绿，App 深色模式有独立品牌色，Pro 用香槟金标志。使用真实球桌、球房和有物理依据的击球。真人摄影方案已放弃。",
               [reference(BRAND, 7, 13)], "2026-12-23 更新 App 标志。商店和官网的发布状态另核。", "决定", aliases=["F5", "掠风贯通版"])
    yield card("inventory.brand.surfaces", "V10", "启动、引导、资料、海报和 Pro",
               "海报视频在前并保留设备框；启动进度按加载状态，六页引导静音短片保留控制，四页资料只换背景，Pro两页权益一致。",
               [reference(BRAND, 17, 34)], "品牌原件记录；正式构建截图和交易须另核。",
               "决定", ["图中价格及数量为当时示例。12 月 22 日球房换景素材仅为候选，不能据此认定商店已更新。"])
    yield card("inventory.brand.tab", "V10", "五 Tab 保留原版的视觉决定",
               "2026-12-20 用户真机体验后保留五 Tab 原深浅背景和原生布局；环境光、周卡光影及配套图片撤回，既有海报、封面与缩略图原样保留。",
               [reference(BRAND, 44, 52)], "2026-12-20 五个 Tab 的视觉决定。后续换景素材按独立候选核实。", "决定")
    yield card("inventory.web.rfive", "V12", "独立官网 R5 发布与历史候选",
               "记录称 R5 于2026-12-20 03:37:09 北京时间切换上线，公开简中默认，繁中英语查询参数切换。三份简中法律原文保留，法律译稿未上传。",
               [reference(WEB, 3, 7), reference(WEB, 12, 14)],
               "官网独立构建和发布快照；默认构建 R4，R5 用专门正式命令。",
               "原件", ["官网发布不代表 App 已发行；未在本轮刷新线上。"], ["R5", "官网三语"])
    yield card("inventory.web.evidence", "V12", "官网 R5 发布验证与回退记录",
               "记录称199文件的新站与146文件的旧站对照，69地址公网验证，18组三语首屏、24组其他路由；保留旧版及回退预检。",
               [reference(WEB, 8, 10)], "2026-12-20既有发布回执；Safari为上线前同版。",
               "实测", ["未重新请求网站；法律翻译和实际 App 下载另核。"])
    yield card("inventory.service.privacy", "V12", "上海账号服务与生产整改边界",
               "12月19日记录现有账号服务在上海，虽然训练同步可选，账号和头像处理仍存在。私有接口缓存与日志模板等措施尚未部署，轮转、供应商合同、快照和恢复补删待验。",
               [reference(MARKET+"CURRENT.md", 11, 13), reference(MARKET+"CURRENT.md", 40, 46)],
               "本地专项记录；具体生产版本和部署回执另查。", "原件",
               ["不根据官网 R5 发布推定后端整改生效。"])
    yield card("inventory.store.pause", "V12", "商店暂停、恢复条件和历史快照",
               "12月11日用户决定暂停商店后台；保存既有配置和候选截图。1.0范围稳定并明确要求恢复后才锁候选、核后台；12月11日快照需重新读回。",
               [reference(ASC, 3, 12)], "用户批准的商店操作边界。", "决定",
               ["上次配置范围不能当本次批准发行地区。"])
    yield card("inventory.store.reviewaccess", "V12", "审核访问备选方案与未核事实",
               "12月12日用户决定暂不加账号密码登录，原专用演示账号建议撤回为非实施项；先验现有Apple登录和沙盒，咨询稿备后备且未发送。",
               [reference(ASC, 14), reference(LAUNCH+"README.md", 82)],
               "审核访问尚待候选、实际审核认可及用户授权。", "决定")
    yield from market_entries(root)


def task_rows(root, path, prefix, volume, label, test=False):
    for number, line in enumerate((root/path).read_text(encoding="utf-8").splitlines(), 1):
        match = re.match(r"^\| (" + prefix + r"\d{2}) (.*?) \|", line)
        if not match:
            continue
        code, topic = match.groups()
        cells = [cell.strip() for cell in line.strip("|").split("|")]
        # The original row is the authority for exact criteria, dependencies and links.
        if test:
            value = f"{code} {topic}：候选测试流程为{cells[1]}。"
            conditions = "候选包验收计划；实际记录栏尚无本次候选证据。同行第三列为验收条件。"
            sources = [reference(path, number), reference(path, 44, 48)]
        else:
            value = f"{code} {topic}：总控台账状态为{cells[1]}。工作范围为{cells[2]}。"
            conditions = "2026-12-19上线总控工作表；同行验收列列明证据及依赖。"
            sources = [reference(path, number)]
        yield card(f"inventory.{label}.{code.lower()}", volume, f"{code} {topic}", value,
                   sources, conditions, exceptions=["计划、历史状态和本次实际验收分别核实。"], aliases=[code])


def decision_entries(root):
    yield card("inventory.decision.launch", "V01", "产品首发目标、延期与放行",
               "用户确认2027年元旦为公开上线目标，尽量全球同步；问题市场可暂缓。范围稳定后由用户决定恢复后台与授权上传内测，再确认开放市场、提审和最终放行。120帧、新桌型、非必要动效、Android占位、软著和未要求真实发布的朋友圈可延期。",
               [reference(DISCUSSION, 45, 47), reference(LAUNCH+"README.md", 3, 6),
                reference(LAUNCH+"README.md", 25, 28), reference(LAUNCH+"README.md", 78, 86)], "2026-12-19首发总控；安排为目标日期。",
               "决定", ["未验项不能归作P2。"])
    yield card("inventory.decision.phone", "V01", "首版永久会员、登录与暂缓手机号",
               "首版仅一次性永久会员，月/年订阅和手机号密码、验证码暂缓；游客可练习，Apple 与微信绑定同一账号。",
               [reference(DISCUSSION, 109, 119)], "2026-11-09决定；当时售价待定，后继定价及验证须回实际商品记录。", "决定")
    yield card("inventory.decision.rest", "V01", "DR-506 组间休息表盘的撤回和保留",
               "12-19用户澄清仅改倒计时样式，撤销新增全屏磨砂和底部占位，恢复原卡片、遮罩、位置、间距、按钮、文案；中间方案表盘保留。",
               [reference(LOG, 44, 52)], "DR-506后继决定，以改版前工作区为基准。", "决定", aliases=["DR-506"])
    yield card("inventory.decision.camera", "V01", "DR-504 看进球线的逐步决定",
               "先在每日清台第三人称确认库边位置，后明确保持按下时眼高；第一人称按住准星观察、松手恢复贴杆位置朝向，经 iPhone 试用授权推广至兼有功能的3D页面。",
               [reference(DISCUSSION, 53, 63)], "2026-12-17至18日后继决定；各页实际接入另查。",
               "决定", aliases=["DR-504"])
    yield card("inventory.decision.framerate", "V01", "DR-507 首发球桌档位取舍",
               "用户决定首发保留30和默认60，120暂时置灰；旧120按60运行且保留原偏好；高刷持续性留后验。",
               [reference(DISCUSSION, 49, 51), reference(LOG, 39, 42)], "2026-12-19首发决定。",
               "决定", ["不由档位决定推出真实能耗已验证。"], ["DR-507"])
    yield card("inventory.decision.summary", "V01", "DR-501 训练总结历史入口",
               "未保存时保存并查历史，失败留原页；已保存直接查看；重复操作不增加记录或推进课次。",
               [reference(DISCUSSION, 71, 73)], "用户确认的总结页规则。", "决定", aliases=["DR-501"])
    yield card("inventory.decision.personal", "V01", "个人信息字段取舍",
               "移除手机号占位和当前水平，保留球龄和主打球种；绑定复用账号列表，旧字段仅兼容，球龄不推断能力。",
               [reference(DISCUSSION, 81, 83)], "2026-12-06产品决定。", "决定")
    yield card("inventory.decision.quota", "V01", "DR-490 免费与Pro训练量",
               "12类普通答题免费每日5题，Pro每轮15题或持续；多球免费每日1局，Pro每轮5局或持续。v3替换未实施的多球5/15提案。",
               [reference(DISCUSSION, 85, 87)], "2026-12-03决定；实际限制入口另核。", "决定", aliases=["DR-490"])
    yield card("inventory.decision.spatial", "V01", "跳球扎杆目标条件和示范替代",
               "成功为碰目标后任一球吃库或目标直接进袋，障碍固定黑八；示范成功一次或累计三杆后出现，撤换首答失败即开放示范方案。",
               [reference(DISCUSSION, 89, 93)], "2026-11-26方案决定，原件明确当时未改App和运行验收。", "决定")
    yield card("inventory.evidence.retention", "V11", "原始测试证据保护和指纹",
               "仅已收尾的成功运行且无hold可登记待退役文件，需理由及0至365天周期；未登记证据保留。证据指纹逐文件SHA-256并拒绝符号链接。",
               [reference("scripts/local_test_lifecycle.py", 21, 31),
                reference("scripts/local_test_lifecycle.py", 184, 199)],
               "本地测试生命周期实现；实际清理未执行。", "实现")
    yield card("inventory.evidence.gate", "V11", "2026-12-19 门禁失败与本地测试范围",
               "旧取样总门禁退出2，最后导航签名失败；本地后端54/54，身份校验脚本5项OK。签名归档、生产验证与真实交易待验。",
               [reference(LAUNCH+"AUDIT.md", 5), reference(LAUNCH+"AUDIT.md", 47), reference(LAUNCH+"AUDIT.md", 13, 18), reference("scripts/Makefile", 365, 371)],
               "2026-12-19审查快照；现有门禁入口源码。", "实测",
               ["脚本通过无法代替实际Archive或线上服务验证。"])
    yield card("inventory.evidence.visual", "V11", "跨尺寸视觉、运动与原机验收",
               "候选测试需简繁英、深浅、读屏、大字号、小屏键盘、iPad横竖分屏，动画和交互首末帧；覆盖备份升级与新装分别登记，旧失败原机复验。",
               [reference(TEST, 34, 48)], "横向候选验收要求，实际结果待执行。")
    yield from task_rows(root, LAUNCH+"README.md", "R", "V12", "releasecheck")
    yield from task_rows(root, TEST, "T", "V11", "testcase", True)


def entries(root: Path):
    yield from international_entries(root)
    yield from decision_entries(root)
    import chronicle
    yield from chronicle.entries(root)
