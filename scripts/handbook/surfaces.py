"""I01/I04: offline static evidence only. --inventory I01|I04 prints JSON to stdout."""
import argparse
import csv
import hashlib
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

ROUTES = 'docs/design/v47/route-coverage.csv'
SHOTS = 'docs/design/v47/baseline-screenshots.sha256'
BASELINE = 'docs/design/v47/route-surface-signatures.sha256'
BRAND = 'docs/design/CuePhys品牌视觉标准.md'
NAV = 'CuePhys/App/MainTabView.swift'
HOME = 'CuePhys/Features/Training/Views/TrainingHomeView.swift'
PREF = 'CuePhys/Data/Services/UserPreferences.swift'
PROFILE = 'CuePhys/Features/Profile/Views/'
SET = PROFILE + 'SettingsView.swift'
OFFER = PROFILE + 'ProOffer.swift'
SCENE = 'CuePhys/Core/Scene/'
FPS = SCENE + 'AngleSceneView.swift'
FPS_DOC = 'tasks/performance-control/LAUNCH-60-20261219.md'
FRONT = 'CuePhys/Features/PositionPlay/ViewModels/DailyClearanceController.swift'
INV = 'tasks/app-interface-redesign/inventory/B01-'
CATALOG = 'CuePhys/Features/AngleTraining/Theory/TheoryCatalog.swift'
ROOT = Path(__file__).resolve().parents[2]
PBX = 'CuePhys.xcodeproj/project.pbxproj'
ANGLE = 'CuePhys/Features/AngleTraining/Views/AngleHomeView.swift'
HISTORY = 'CuePhys/Features/History/Views/HistoryCalendarView.swift'
ROUTER = 'CuePhys/App/AppRouter.swift'
LANG = 'CuePhys/Core/Localization/CueLanguage.swift'
SIGNATURES = 'scripts/verify_v47_ui_baseline.py'
GATES = {'TrainingRoute': 'CuePhys/Features/Training/Views/PlanListView.swift',
         'HistoryRoute': HISTORY, 'AngleRoute': ANGLE, 'TheoryPageID': CATALOG}

# Editorial labels for navigation, distinct from the literal on-device title.
LABELS = dict(x.split(' ', 1) for x in """RootView 启动与身份分流
MainTabView 五个 Tab 与全局训练浮钮
TrainingHomeView 训练首页
PlanListView 训练计划列表
PlanDetailView 训练计划详情
CustomPlanBuilderView 自定义训练模板
ActiveTrainingView 训练进行中
DrillRecordView 练习记分
TrainingNoteView 训练心得编辑
TrainingSummaryView 训练总结
TrainingShareView 训练分享
DrillListView 动作库
FavoriteDrillsView 收藏动作
DrillDetailView 动作详情
DrillTutorialView 图文精讲
AngleHomeView 练习首页
HistoryCalendarView 记录日历
StatisticsView 训练统计
TrainingDetailView 训练记录详情
AngleSessionDetailView 认知练习记录详情
TrainingDataEditorView 训练数据编辑
ProfileView 我的首页
LoginView 登录
PhoneLoginView 手机号登录保留页
OnboardingView 首次引导与产品介绍
PersonalInfoView 个人信息
AvatarCropView 头像裁剪
TrainingGoalView 训练目标
SettingsView 通用设置、数据管理与账号安全
AboutView 关于与反馈
SubscriptionView 购买永久会员
SubscriptionStatusView 已购权益与会员管理
AimingPrincipleView 瞄准原理
AimingMethodsView 瞄准方法
AimingCorrectionView 瞄准修正
SpinAndEnglishView 旋转与加塞
SeparationAngleAtlasView 分离角图谱
CushionEnglishAtlasView 库边加塞图谱
AngleDynamicView 动态角度
BallFeelView 浅谈球感
ContactPointTableView 瞄准点对照表
TheoryIndexView 球理目录
GeometricAngleQuizView 几何角度答题
SceneAimingView 场景瞄准
AimPointTrainingView 瞄准点训练
AimPointSceneTrainingView 场景瞄准点
ShotSimulationView 击球模拟旧宿主
PositionPlayComposerView 走位编排台
FreePlayView 每日清台与共享击球页
BallExtractionView 拍照提取球形
BatchDrillStudioView 批量出片工作室
BatchBallExtractionView 批量提取球形
BatchAuthoringView 批量编排
SiluTrainerView 思路训练
PlanThreeView 三球规划
BankShotView 翻袋线路
DiamondSystemView 颗星系统
V57PracticeCountFixtureHost 练习次数测试夹具
TodayCourseSelectionView 今日选课
TrainingNotesView 训练心得列表
ManualTrainingView 手动补记训练
TrainingReminderView 训练提醒
TrainingHelpView 训练帮助
TrainingNoteCollectionDetail 心得日详情
BallStickerSettingsView 球贴纸
TableStyleSelectionView 球桌风格
ClothColorSelectionView 台呢颜色
RoomStyleSelectionView 球房风格
SnakePracticeView 蛇彩专项练习
FirstRunProfileView 首次个人资料
CustomFormationPracticeView 自定义球形
OnboardingStyleLab 引导风格试验
TwoBallPracticeView 双球练习
MultiBallPracticeView 多球练习
AccuracyPracticeView 准度练习
SeparationPracticeView 分离角练习
ThreeBallPracticeView 三球练习
KBallPracticeView K 球练习
KBallPracticeSettings K 球练习设置
KickPracticeView 解球练习
KickPracticeSettings 解球练习设置
BankPracticeView 翻袋练习
BankPracticeSettings 翻袋练习设置
DefensePracticeView 防守练习
DefensePracticeSettings 防守练习设置
PocketToleranceView 袋口容错
SpatialPracticeView 空间练习
SpatialQuizView 扎杆与跳球答题
SpatialQuizSettings 空间答题设置""".splitlines())

EXTRA = {
    'CueStyleSettingsView': PROFILE+'CueStyleSettingsView.swift',
    'HistoryCognitiveDetailView': 'CuePhys/Features/History/Views/HistoryCognitiveDetailView.swift',
    'ProOffer': OFFER,
}
HIST = {'MainTabView': 'P01-01', 'PhoneLoginView': 'P38-01', 'BatchDrillStudioView': 'P38-02',
        'RootView': 'P38-03', 'FreePlayView': 'P36'}
SPECIAL = {
    'MainTabView': (
        '训练、动作库、练习、记录、我的按 AppTab 顺序组织。五个 Tab 的光影试验和重排已撤回。',
        '2026-12-20 真机体验后决定保留原版。保留深浅背景、区域位置、分布、间距和海报，环境光与周卡滚动光影不接入。训练全屏会话和最小化胶囊由根容器跨页承接。',
        ['五个Tab', '五个 Tab', '五大标签页', '光影试验', '重排', '原版', 'AppTab'],
        [ROUTER+'#L15-L32', NAV+'#L12-L88', BRAND+'#L44-L52', LANG+'#L5849-L5853'],
        []),
    'TrainingHomeView': (
        '训练首页三球周卡内的「每日清台」按钮进入当天挑战。',
        'trainingHome.dailyClearance 把 TrainingRoute.dailyClearance 加入训练栈。首页依次查草稿和完成记录，区分进行中、已完成和未开始。重新显示或点击入口本身不登记开球。',
        ['训练', '三球周卡', 'trainingHome.dailyClearance', 'TrainingRoute.dailyClearance'],
        [HOME+'#L1825-L1837', ROUTER+'#L68-L77', HOME+'#L2040-L2052', NAV+'#L195-L196', BRAND+'#L48-L50', FRONT+'#L102-L111'],
        ['view.FreePlayView']),
    'FreePlayView': (
        '每日清台由训练首页进入 FreePlayView 的 dailyClearance 模式，首次获准开球才登记挑战。',
        '进入页面不扣次。同局已开球时直接放行。首次开球按实际开球当日登记，前夜打开、次日首次开球归次日。新挑战受当日用量与会员限制。\n\n练习栈原 freePlay 路由显示退役提示。shotSimulation 与 positionPlayComposer 转向编排台。不可据旧路由推断每日清台退役或所有 FreePlayView 都是每日清台。',
        ['每日清台', '自由击球', 'dailyClearance', '首次开球', 'FreePlayEntryMode'],
        [HOME+'#L1825-L1837', ROUTER+'#L68-L77', NAV+'#L195-L196', NAV+'#L318-L330', FRONT+'#L87-L111',
         'tasks/daily-adaptive/CURRENT.md#L1-L9', 'docs/design/table-pages/球桌页面统一规范.md#L1-L5'],
        ['asset.camera','asset.renderFPS']),
    'HistoryCalendarView': (
        '第四个 Tab 简中为「记录」，历史、.history、HistoryCalendarView 可查同一根入口。训练记录详情另有目的地。',
        'MainTabView 使用 historyPath 栈。日历选中训练记录后由弹层展示 TrainingDetailView，HistoryRoute.detail 另有该视图的注册。认知练习走 HistoryCognitiveDetailView。根页面、训练详情和认知详情分开验收。',
        ['历史', '记录', '歷史', '記錄', 'History', '历史日历', '第四个Tab', 'AppTab.history', '.history'],
        [NAV+'#L60-L70', NAV+'#L385-L391', ROUTER+'#L15-L32', LANG+'#L5851-L5852', HISTORY+'#L137-L157'],
        ['view.TrainingDetailView','view.HistoryCognitiveDetailView']),
    'HistoryCognitiveDetailView': (
        '记录日历选择认知练习时用独立的详情宿主。', '由 selectedCognitiveSession 传入会话 ID 和 ownerKey，和训练记录详情分流。',
        ['认知详情', '认知记录'], [HISTORY+'#L154-L157'], []),
    'SettingsView': (
        '我的进入通用设置，数据管理和账号安全另传不同 Page。帧率位于通用设置。',
        '装备区分别打开球房、球桌、台呢、球贴纸、打杆外观和冲杆外观。120 档保留位置但不可选，参见渲染帧率与温控。',
        ['settings.frameRate','装备区','通用设置'],
        [PROFILE+'ProfileView.swift#L112-L119',SET+'#L54-L62', SET+'#L211-L219',SET+'#L238-L259'],
        ['asset.renderFPS','view.CueStyleSettingsView','view.RoomStyleSelectionView']),
    'CueStyleSettingsView': (
        '球房与装备下的打杆外观与冲杆外观分别进入独立列表。冲杆有赤焰、黑曜、极光、雷霆和白夜。',
        '打杆沿用 cueStyle.v1，冲杆用 breakCueStyle.v1，未设置或失效时默认赤焰。',
        ['球杆','打杆外观','冲杆外观','settings.cueStyle.open','settings.breakCueStyle.open'],[SET+'#L238-L259',PROFILE+'CueStyleSettingsView.swift#L67-L124',LANG+'#L2310-L2326','CuePhys/Data/Services/CueStyle.swift#L3-L35'],['asset.cues']),
    'ShotSimulationView': (
        'v47 范围列前缀为 production，同行备注已注明旧宿主退役，练习栈的 shotSimulation 兼容入口打开 PositionPlayComposerView。',
        '旧视图声明仍在，不能按类名推断生产触发。区分登记前缀与完整备注。',
        ['shotSimulation'],[NAV+'#L318-L328'],['view.PositionPlayComposerView'])
}

def safe(root, name):
    path = root / name
    if (Path(name).is_absolute() or _DENY.search(str(name))
            or not path.is_relative_to(root) or '..' in path.parts or path.resolve() != path):
        raise ValueError('拒绝受限、越界或符号链接路径')
    return path

def text(root, name):
    return safe(root, name).read_text(encoding='utf8')

def historical(root):
    by_path = defaultdict(list)
    for code in ('T','P','L'):
        filename = INV+code+'.md'
        for number, line in enumerate(text(root,filename).splitlines(),1):
            old = re.match(r'^\|\s*(P\d\d(?:-\d\d)?)\b',line)
            if not old:
                continue
            for name in set(re.findall(r'QiuJi/(Features/[\w/]+\.swift)',line)):
                by_path['CuePhys/'+name].append((old[1],filename+f'#L{number}'))
    return by_path

def _room_entry(root, scan, path, actual, scope):
    # Match the adopted decision and its implementation record independently.
    refs = []
    for file, heading, size, status, decision in (
        ('tasks/phases/P5-angle-training.md', '### ADR-P5-01 ', 8, "状态**：已采纳",
         '设置「球房风格」入口与外观组合预览的 `#if DEBUG` 去除。'),
        ('tasks/IMPLEMENTATION-LOG.md', '## DR-291 ', 4, 'ADR-P5-01',
         '设置入口与预览去 `#if DEBUG`。'),
    ):
        lines = text(root, file).splitlines()
        starts = [i for i, line in enumerate(lines) if line.startswith(heading)]
        if len(starts) != 1:
            return False, [file, SET]
        i = starts[0]
        block = lines[i:i+size]
        if len(block) != size or status not in ''.join(block[:3]) or decision not in block[-1]:
            return False, [file, SET]
        refs.append(f'{file}#L{i+1}-L{i+size}')
    # Require the general page, the equipment link and the navigation helper
    # in the same unconditional host. Preview calls cannot prove this chain.
    raw = text(root, SET)
    contexts = {}
    _scan_swift(SET, raw, contexts)
    lines = raw.splitlines()
    clean = _code(raw)
    for pattern in (
        r'case \.general:\s+displaySection\s+soundSection\s+equipmentSection\b',
        r'private var equipmentSection: some View \{[^#}]*?equipmentLink\(language\.text\(\.styleRoom\),'
        r'\s*value: prefs\.roomStyle\.displayName\(in: language\),\s*identifier:\s*\)\s*\{\s*RoomStyleSelectionView\(\)\s*\}',
        r'private func equipmentLink<Destination: View>[^{}#]+\{\s*NavigationLink\(destination: destination\)',
    ):
        match = re.search(pattern, clean)
        if not match:
            return False, refs + [SET]
        start = clean.count('\n', 0, match.start()) + 1
        end = clean.count('\n', 0, match.end()) + 1
        if any(contexts.get(n) != ('SettingsView', 'unconditional') for n in range(start, end+1)):
            return False, refs + [SET]
        if 'RoomStyleSelectionView' in match[0]:
            if not (re.search(r'identifier:\s*"settings\.roomStyle"\)\s*\{\s*RoomStyleSelectionView\(\)',
                              '\n'.join(lines[start-1:end])) and
                    any(c['file']==SET and c['host']=='SettingsView' and start<=c['line']<=end for c in actual)):
                return False, refs + [SET]
        refs.append(f'{SET}#L{start}-L{end}')
    target = any(d['name']=='RoomStyleSelectionView' and d['file']==path and d['scope']=='unconditional'
                 for d in scan['declarations'])
    return target and scope in ('debug-only', 'production'), refs


def view_data(root, scan=None):
    scan = scan if scan is not None else discover(root)
    rows = list(csv.DictReader(text(root, ROUTES).splitlines()))
    if any(not re.fullmatch(r'CuePhys/[\w/.-]+\.swift',r['source']) or
           not re.fullmatch(r'\w+',r['view']) for r in rows):
        raise ValueError('无效的视图或源路径')
    views = {r['view']:r['source'] for r in rows}
    if len(views)!=len(rows):
        raise ValueError('duplicate route view')
    views.setdefault('RoomStyleSelectionView', PROFILE+'RoomStyleSelectionView.swift')
    views.update(EXTRA)
    offers = [call for call in scan['calls'].get('ProOffer', [])
              if call['scope'] not in ('preview', 'fixture')]
    for call in offers:
        if call['host'] and call['host'] not in views:
            views[call['host']] = call['file']
    expected = {'SubscriptionView': 'false', 'SubscriptionStatusView': 'true'}
    confirmed = (len(offers) == len(expected)
                 and all(any(c['host']==name and c['status']==value and c['scope']=='unconditional'
                             for c in offers) for name,value in expected.items()))
    indexed = {r['view']:(n,r) for n,r in enumerate(rows,2)}
    labels = dict(LABELS, CueStyleSettingsView='打杆与冲杆外观',ProOffer='会员方案共享组件')
    for tag, title in re.findall(r'id: \.(\w+),\s*title: "([^"]+)"', text(root,CATALOG)):
        labels['Theory'+tag[:1].upper()+tag[1:]+'View'] = title
    old = historical(root)
    screen_set = {line.split('  ',1)[1].rsplit('/',1)[-1] for line in text(root,SHOTS).splitlines() if '  ' in line}
    delegates = defaultdict(list)
    for route in scan['routes']:
        for view, line in route['destination']:
            delegates[view].append((route, line))
    output = []
    for name, path in views.items():
        declaration = any(d['name']==name and d['file']==path for d in scan['declarations'])
        status = '待核'
        aliases = [name]
        links = []
        sources = [path] if safe(root,path).is_file() else []
        notes = []
        summary = '尚未单独纳入 v47 覆盖表。'
        calls = scan['calls'].get(name, [])
        actual = [c for c in calls if c['scope']=='unconditional']
        if name == 'ProOffer':
            status = '已核' if confirmed else '待核'
            summary = ('购买页和已购权益页共用 ProOffer，两个入口都要复核。'
                       if confirmed else 'ProOffer 调用与原有两个入口不同，需逐处核实。')
            aliases += ['会员权益对比', '购买前', '购买后', 'ProOffer']
            sources += [OFFER+'#L4-L30']
            notes.append('## 静态调用点')
            for call in offers:
                point = call['file']+'#L'+str(call['line'])
                notes.append(f"{call['host'] or '未解析宿主'} · status={call['status']} · {call['scope']} · {point}")
                sources.append(point)
            notes.append('status 区分购买前与已购展示，实际解锁取会员状态。改共享组件后分入口核对权益、语言、弹层。不能由页面调用推断交易通过。')
        elif any(c['host']==name for c in offers):
            links.append('view.ProOffer')
            notes.append('当前构造 ProOffer，改动共享展示需同步复核本入口。')
        if name in ('SubscriptionView','SubscriptionStatusView'):
            notes.append('我的 → 会员入口。会员身份由 ProfileView 分流。已购时从 subscriptionStatus 进入，购买前经 MembershipPresentation，iPad 全屏、其他设备以 sheet 呈现。')
            sources += [PROFILE+'ProfileView.swift#L109-L111',PROFILE+'ProfileView.swift#L137',
                        PROFILE+'ProfileView.swift#L360-L385']
        if name in indexed:
            n, row = indexed[name]
            sources += [ROUTES+f'#L{n}']
            summary = '覆盖表登记在 '+row['family']+'，适用范围标记为 '+row['scope'].split(';')[0]+'。'
        if name in SPECIAL:
            summary,detail,alt,refs,refs_to = SPECIAL[name]
            notes.append(detail)
            aliases += alt
            sources += refs
            links += refs_to
            if declaration:
                status = '已核'
        if name == 'RoomStyleSelectionView':
            line, registration = indexed.get(name, (None, {}))
            verified, room_refs = _room_entry(root, scan, path, actual, registration.get('scope'))
            room_refs.append(ROUTES+f'#L{line}' if line else ROUTES)
            sources += room_refs
            aliases += ['球房', 'settings.roomStyle']
            links.append('asset.room')
            if verified:
                status = '已核'
                summary = '通用设置的装备区通过 settings.roomStyle 打开球房风格，静态入口已去除调试限制。'
                notes.append('ADR-P5-01 与 DR-291 已将设置入口和组合预览转正。v47 的 debug-only 是历史口径。')
            else:
                summary = '球房风格的决定记录、覆盖范围或设置入口已变化，需复核。'
            notes.append('由 R01、R03 另核正式候选包和真机可达性。')
        if not declaration:
            status = '待核'
            notes.append('登记源码未定位到同名声明，需核视图改名、内嵌或合并。')
        if name in ('DrillTutorialView','DrillListView','BallStickerSettingsView','TableStyleSelectionView','ClothColorSelectionView','OnboardingView'):
            links.append('asset.'+dict(DrillTutorialView='tutorial',DrillListView='thumbnails',BallStickerSettingsView='stickers',
                                    TableStyleSelectionView='styles',ClothColorSelectionView='cloth',OnboardingView='brand')[name])
        if name.startswith('Theory') and name != 'TheoryIndexView':
            sources += [CATALOG]
        if delegates[name]:
            routes = []
            for route,line in delegates[name]:
                member = route['id']
                aliases.extend([member, member.split('.')[-1]])
                sources += [NAV+f'#L{line}']
                if route['declaration']:
                    sources.append(route['declaration'])
                if member.startswith('AngleRoute.'):
                    sources += [ANGLE+'#L65-L78', NAV+'#L218-L220']
                label = member
                if 'requiresPremium' in route.get('policy',''):
                    label += ' · ' + route['policy']
                for entry in route.get('cards',[]):
                    sources.append(entry['ref'])
                    label += ' · 练习卡 ' + ' / '.join(entry['keys'])
                routes.append(label)
            notes += ['## 导航分支', *routes,
                      '路由值仅描述入口要求。页面内仍可能有单独的计次、登录或权益检查。']
        if calls:
            counts = Counter(c['scope'] for c in calls)
            notes.append('构造位置按源码条件统计 · '+'、'.join(f'{key} × {n}' for key,n in sorted(counts.items()))
                         +'。unconditional 仅表示未检测到编译条件。')
            points = [c['file']+'#L'+str(c['line']) for c in (actual or calls)]
            sources += points
            notes.append('可从以下调用方继续查找 · ' + '、'.join(dict.fromkeys(
                (c['host'] or Path(c['file']).stem) for c in (actual or calls))))
        else:
            notes.append('未匹配直接构造调用。复核间接调用、类型别名和退役状态。')
            status = '待核'
        if name in indexed:
            states = row['states'].split(';')
            shots = row['screenshot'].split(';')
            matched = [s for s in shots if s in screen_set]
            notes.append('## 复查线索\n\n原表状态 '+str(len(states))+' 项　'+' · '.join(states[:12])+(' …' if len(states)>12 else '')+
                         '\n\n原表测试　'+' · '.join(row['test'].split(';')[:4]))
            if matched:
                notes.append('旧 Light 截图清单有同名项　'+'、'.join(matched)+'。')
                sources.append(SHOTS)
            else:
                notes.append('截图或计划线索　'+' · '.join(shots[:2]))
        legacy = old[path]
        if name in HIST:
            legacy = [(HIST[name], INV+'SHELL.md#L9-L16')]
        if legacy:
            codes = sorted(set(pair[0] for pair in legacy))
            notes.append('原页面族交叉引用　'+'、'.join(codes)+'。旧编号按源文件关联，不等于当前布局。')
            sources += [ref for _,ref in legacy]
            aliases += codes
        notes.append('范围为工作区静态导航。旧截图及测试名只供定位，未对候选包逐项核实身份、设备、横竖屏、语言、外观与实际可达性。')
        claims=[]
        if name=='ProOffer':
            refs=[OFFER+'#L4-L30']+[c['file']+'#L'+str(c['line']) for c in offers]
        elif name == 'RoomStyleSelectionView':
            refs=room_refs
        elif name in SPECIAL:
            refs=list(SPECIAL[name][3])
            if name == 'ShotSimulationView' and name in indexed:
                refs.append(ROUTES+f'#L{indexed[name][0]}')
        elif name in indexed:refs=[ROUTES+f'#L{n}']
        else:refs=sources[:1]
        claims.append(dict(key='entry',kind='索引',value=summary,sources=list(refs or sources[:1]),
                           conditions='按源码与登记表静态定位，旧页面名或状态可能变化',
                           exceptions=['不证明实际导航、购买或候选实测。']))
        if calls:
            claims.append(dict(key='consumers',kind='原件',value=f'匹配 {len(points)} 个优先检查的构造位置。',sources=points,
                               conditions='优先无编译条件的调用，未命中时保留预览及测试等线索',
                               exceptions=['不据此推断运行时可达性。']))
        output.append(dict(id='view.'+name,claims=claims, volume='V03',title=labels.get(name,name), summary=summary,
                           aliases=list(dict.fromkeys(aliases)),sources=list(dict.fromkeys(sources)),
                           body='\n\n'.join(notes),related=links,state=status))
    return output

# Each key owns a mutually exclusive set of top-level resources. Empty groups
# document runtime policies without implying that a binary asset exists.
ASSETS = {
    'renderFPS': ([], '球桌帧率 · 设置、渲染请求与温控',
        'DR-507 保留 30 和默认 60 帧。120 枚举仍在，首发选项禁用。旧 120 帧偏好读取为 60，主动选 30 或 60 才写回。',
        '通用设置用 isSelectable 禁用选项，UserPreferences 读取 effective。AngleSceneView 还受设备上限、热态、低电量和活动状态影响，设置数值不保证每帧实显。\n\n旧手机固定两杆一度 119.98 Hz，长局前 21 杆 109.02 Hz，第 22 杆进入 serious。不同场景不可直接外推。取消重复写入的整机节电量未实测。复开时核对旧偏好、设置说明、共享渲染与播放、同机同负载长局。',
        [SET+'#L210-L219', PREF+'#L81-L87',PREF+'#L213-L221',FPS+'#L163-L166',FPS+'#L1439-L1448',FPS_DOC+'#L3-L17'],
        ['120','DR-507','高刷','renderFrameRate','requestedFPS','温控','整机能耗','旧偏好','低电量']),
    'camera': ([], '摄像机与球桌视角',
        'AngleTrainingScene 创建 CameraRig。共享机位变化需回查各页面允许的手势和切换规则。',
        'DR-511 采用俯身 1.025 秒、起身 0.95 秒的基准时长。长按看线依据转角和距离调整，松手还原，击球后额外退台暂缓。检查 TwoViewCamera、CameraSurface 和对应页面卡。每日清台以独立 CURRENT 为入口，不能把它的全部交互套到教学、答题和只读球桌。',
        [SCENE+'AngleTrainingScene.swift#L1281',SCENE+'CameraRig.swift#L40-L125',SCENE+'P01CameraMotion.swift#L382','tasks/camera-stance/ROLLOUT.md#L3-L13','docs/00-讨论记录.md#L13-L21',SCENE+'CameraSurface.swift#L22-L30',
         SCENE+'TwoViewCamera.swift#L7','tasks/daily-adaptive/CURRENT.md#L1-L9','tasks/table-page-adaptation/PAGE-INVENTORY.md#L1-L10'],
        ['CameraRig','DR-511','切镜','第一人称','临时俯视','TwoViewCamera','CameraSurface']),
    'models': (['ModelTrial20261010_TaiQiuZhuo.usdz','ModelTrial20261010_CueUV.usdz'], '球桌、球杆生产模型',
        'ModelTrial20261010 前缀保留用于生产查找，不能按 Trial 字样判断为试作。',
        'ModelAssetTrial 绑定 TaiQiuZhuo 与 CueUV 的生产名和摘要。桌体经 TableModelLoader 读取，杆体经 CueStyleModel 读取。替换时应核 LFS 实体、资源声明、包内模型校验和真实渲染。',
        [SCENE+'ModelAssetTrial.swift#L3-L29', SCENE+'TableModelLoader.swift#L115',SCENE+'CueStyleModel.swift#L25-L28',
         'scripts/verify_model_packaging.py#L32-L43','scripts/verify_model_packaging.py#L66-L107'], ['USDZ','ModelAssetTrial']),
    'legacy': (['LegacyModels','TaiQiuZhuo.usdz'], '退役球桌和球杆原件',
        '退役原件留存，工程配置排除，不能按仓库中存在推定入包。',
        '项目配置排除旧桌体和 LegacyModels。verify_model_packaging 同时核生成工程和打包内容。',
        ['project.yml#L72-L80','scripts/verify_model_packaging.py#L85-L113'], ['旧模型']),
    'catalog': (['Assets.xcassets'], '主应用图标、品牌、颜色及封面目录',
        '资源目录交给编译器，源图片可见不能证明 Assets.car 可用。',
        'F5 贯通版的 AppIcon 保留渐变方形绿底。BTBrandLogo 与 CueBrand 共用透明底 BrandLogoMark。五个 Tab 保留原布局与裁切。包装检查按必需的颜色、品牌和封面名核编译资源。',
        ['project.yml#L188-L191','CuePhys/Core/DesignSystem/BTBrandLogo.swift#L3-L24',
         'scripts/verify_model_packaging.py#L9-L32',BRAND+'#L7-L13',BRAND+'#L44-L52'],['BrandLogoMark','Assets.car','Assets.xcassets','F5']),
    'activity': (['@extension'], '锁屏与灵动岛资源目录',
        '休息计时的活动扩展有独立资源目录，验收需区分主应用与扩展。',
        'CuePhysLiveActivityExtension 的工程配置单独登记。复查静态、动态岛状态及真机呈现，主 App 截图不能覆盖系统显示。',
        ['project.yml#L247-L265','CuePhysLiveActivity/RestTimerLiveActivity.swift'],['Live Activity','CuePhysLiveActivityExtension']),
    'brand': (['BrandFilms'], '品牌影片与海报',
        'CueBrand 从 BrandFilms 子目录取 JPG、PNG 海报及 MP4 影片。',
        '原生海报与视频分别查 BrandPoster 和 BrandFilm。核对语言、调用场景、授权及 App 内实际显示，使用旧帧不得替代正式截图。',
        [PROFILE+'BrandPresentation.swift#L17-L22',PROFILE+'BrandPresentation.swift#L48',PROFILE+'BrandPresentation.swift#L96',
         'project.yml#L144-L146',BRAND+'#L44-L52'],['BrandPoster','BrandFilm','CueBrand']),
    'audio': (['Audio'], '音效、背景音乐与提醒',
        '击球、操作反馈、静台音乐和组间提醒共用 Audio 资源树。两条本地通知声另按根路径登记。',
        '击球回放按事件选择样本，操作反馈独立加载，静台为本地原创。击杆、碰球、落袋的历史试听与正式接入要按时间分开，不能把推荐 CC0 链接当作所用样本的商用许可。由发布专项核每项来源和权利。',
        ['project.yml#L135-L143','CuePhys/Core/Audio/ShotSound.swift#L25-L36','CuePhys/Core/Audio/ShotSoundBank.swift#L160-L169',
         'CuePhys/Core/Audio/ShotSoundBank.swift#L320-L339','CuePhys/Core/Audio/TrainingMusicPlayer.swift#L61',
         'CuePhys/Resources/Audio/CREDITS.md#L78-L98','CuePhys/Resources/Audio/CREDITS.md#L142-L149',
         'CuePhys/Resources/Audio/Music/CREDITS.md#L1-L5'],['ShotSoundBank','Quiet Table','静台','许可','CC0']),
    'cues': (['CueStyles'],'球杆贴图','CueStyleModel 读取 CueStyles 中的 PNG。开球时临时显示专用冲杆，停稳或取消恢复打杆。','五款冲杆独立选择，默认赤焰，不改打杆偏好和物理参数。更新打杆款式需核预览、桌内映射及旧偏好。',
        [SCENE+'CueStyleModel.swift#L67-L77',SCENE+'CueStick.swift#L427-L454','CuePhys/Data/Services/CueStyle.swift#L3-L20','CuePhys/Core/Rack/BreakFlowRunner.swift#L200-L208',
         'CuePhys/Core/Rack/BreakFlowRunner.swift#L582-L588','CuePhys/Core/Rack/BreakFlowRunner.swift#L659-L664',
         SCENE+'CueStyleModel.swift#L25-L28',SCENE+'CueStyleModel.swift#L145-L146','project.yml#L132-L134'],['CueStyleModel','冲杆','开球']),
    'stickers': (['BallStickers'],'球贴纸与 UV 框',
        '球面贴图与 BallStickerUVFrames 对应。','BallStickerAppearance 分别取 PNG 和 JSON，替换时同步校对球号、UV 和设置页。',
        [SCENE+'BallStickerAppearance.swift#L27',SCENE+'BallStickerAppearance.swift#L108','project.yml#L129-L131'],['球皮','BallStickerAppearance']),
    'styles': (['TableStyles'],'球桌风格与木纹',
        'TableStylePreview 与 TableWood 用途不同。','TableAppearance 通过样式值查预览和木纹。替换后同时复核设置页、实际桌体和星点开关。',
        [SCENE+'TableAppearance.swift#L72-L96',SET+'#L245-L246'],['TableAppearance']),
    'cloth': (['ClothColors'],'台呢颜色预览',
        'ClothPreview 按色名取图，实时球桌单独着色。',
        '经典绿在实时球桌上采用 C 版饱满绿，仅在台面显示阶段调色。库边、袋口、球面反射和其他五色沿用原处理。设置页预览图仍为原资源。',
        [SCENE+'ClothAppearance.swift#L17-L22',SCENE+'ClothAppearance.swift#L77-L89',SET+'#L248-L249',
         SCENE+'MobileReferenceLighting.swift#L593-L596',SCENE+'MobileReferenceLighting.swift#L844-L865',
         SCENE+'RoomReflectionProbe.swift#L491-L499',SCENE+'LiveTableLighting.swift#L185-L190'],['ClothAppearance','经典绿','饱满绿']),
    'room': (['TrainingRoom'],'训练球房、灯光与反射',
        '房间显示用灯光图和球体反射校准资源分别维护。',
        '三款房间采用 shell 与 floor，按灯光状态选显示贴图。入口绿植的 406 片叶和 21 朵暖白花随主灯改变明暗。'
        '休息区边几上的设备使用静态截图。赛事房 iPad 显示每日清台 3D，木质房手机显示训练首页，东方房手机显示走位求解。'
        '两端的沙发、抱枕、球杆与杆架同款，边几与设备只在一侧。两端共用开关灯贴图。调整 UV 布局时应成套替换外壳和两张 perimeter 贴图。球面反射沿用独立的 perimeter 模型和无 on/off 后缀的贴图。平面四片吊灯在首次 3D 显示时创建，固定与临时俯视隐藏。灯具不改变实际照明或反射。',
        ['CuePhys/Resources/TrainingRoom/README.md#L3-L27','tasks/ROOM-LIGHTS-20261217.md#L5-L27',
         'tasks/ROOM-LIGHTS-20261217.md#L65-L67',
         'tasks/table-page-adaptation/ROOM-PENDANT-20261221.md#L7-L11',SCENE+'BakedTrainingRoom.swift',
         SCENE+'AngleTrainingScene.swift','scripts/verify_model_packaging.py#L35-L53'],['BakedTrainingRoom','球房灯光','入口绿植','花叶','平面四片灯','吊灯','休息区','边几','杆架']),
    'decal': (['TableBranding'],'球桌标识',
        'TableBranding 通过网格与蒙版安装贴花。','TableAppearance 负责安装与换肤，AngleTrainingScene 按视角模式控制显隐。复核袋口、库边和 2D/3D 切换。',
        [SCENE+'TableBranding.swift#L25-L27',SCENE+'TableAppearance.swift#L151',SCENE+'AngleTrainingScene.swift#L1924'],['TableBranding']),
    'materials': (['TableMaterials'],'球桌表面材质',
        '库边木纹粗糙度、皮革法线及粗糙度由 TableSurfaceTextures 统一读取。','TableModelLoader 有预加载点。换图需核纹理通道及表面着色器的消费方式。',
        [SCENE+'TableSurfaceTextures.swift#L9-L11',SCENE+'TableModelLoader.swift#L99-L103'],['TableSurfaceTextures']),
    'lighting': (['ClothSpecularLTC-v1.bin','StaticClothIrradiance-v1.bin','MobileRailDirectVisibility-v1.bin',
                  'MobilePocketOcclusion.png','MobilePocketOcclusionBounds.json','MobileRailOcclusion.png','MobileTableSoftbox.hdr'],
        '移动端球桌光照与遮蔽','台呢光照、库边可见性、袋口遮蔽与柔光环境图依赖模型及烘焙条件。',
        'MobileTableRendering 加载环境 HDR 与袋口蒙版边界。MobileRailAppearance 另绑定模型标识。改灯、改模型或替换二进制查找表，应先核原摘要与回退路径。',
        [SCENE+'ClothSpecularLTC.swift#L12-L36',SCENE+'StaticClothIrradiance.swift#L16-L30',SCENE+'MobileRailAppearance.swift#L11-L13',
         SCENE+'MobileTableRendering.swift#L34',SCENE+'MobileTableRendering.swift#L358-L359'],['LTC','HDR','台呢光照','遮蔽']),
    'pipe': (['PocketPipe'],'袋口网格查表',
        'DefensePipeTable 按一对 JSON 和 BIN 读取。','同步核对元数据、二进制表及项目校验脚本，照片或渲染图无法证明计算结果。',
        [SCENE+'DefensePipeTable.swift#L19-L20','project.yml#L66-L70','project.yml#L108-L110'],['DefensePipeTable']),
    'tutorial': (['TutorialFigures'],'随包精讲配图',
        '精讲使用 TutorialFigures 中的 HEIC 发布图。','由 PNG 母版结合精讲引用生成，按图名回查内容清单、引用缺口和孤儿。只核项目入包规则，正式包另验。',
        ['project.yml#L160-L168','scripts/publish_tutorial_figures.py#L227-L238',
         'CuePhys/Data/Services/DrillContentService.swift#L281','content/tutorial-figures-manifest.json'],['精讲图','HEIC']),
    'originals': (['DrillTutorials'],'精讲 PNG 母版',
        '母版仅用于生产，不整目录打入 App。','保留未被引用的原件。按课程和球形核对发布脚本与 HEIC 清单，工程注释中的历史数量不代表当前文件数。',
        ['project.yml#L94-L98','project.yml#L160-L168','scripts/publish_tutorial_figures.py#L227-L238'],['精讲母版']),
    'thumbnails': (['DrillThumbnails'],'动作缩略图',
        'BTBakedDrillTable 使用课程 ID 取 PNG。','预烘焙缩略图随包，修改球形或封面时应核动作列表与真实消费者，不能用它取代教学步骤图。',
        ['CuePhys/Core/Components/BTBakedDrillTable.swift#L11','project.yml#L157-L159',BRAND+'#L52'],['BTBakedDrillTable']),
    'previews': (['Previews','Videos'],'历史逐帧预览与视频',
        '旧逐帧预览和动作示范视频目录已从打包规则中排除。','区分界面上的品牌片与退役的课程示范视频，历史目录保留不表示当前播放或可删除。',
        ['project.yml#L93-L105','project.yml#L150-L156','project.yml#L169-L176'],['旧视频','示范视频']),
}

def asset_data(root):
    result = []
    project = _packaging(root)
    for name, (folders, title, desc, body, refs, tags) in ASSETS.items():
        out = []
        sources = list(refs)
        states = Counter()
        for folder in folders:
            relative = 'CuePhysLiveActivity/Assets.xcassets' if folder=='@extension' else 'CuePhys/Resources/'+folder
            path = safe(root, relative)
            files = [path] if path.is_file() else list(_files(root,relative))
            evidence = []
            for file in files:
                membership = _membership(file.relative_to(root).as_posix(),folder,project)
                states[membership['status']] += 1
                evidence += membership['project_evidence']
            sources.extend(list(dict.fromkeys(evidence))[:3])
            stats = Counter(p.suffix.lower() for p in files)
            bucket = 'LiveActivity/Assets.xcassets' if folder=='@extension' else folder
            out.append(bucket+'　'+('、'.join(f'{ext} × {count}' for ext,count in sorted(stats.items())) or ('空目录' if path.is_dir() else '缺失')))
        if out:
            body += '\n\n## 资源目录\n\n'+'\n'.join(out)
            body += '\n\n工程资源阶段按目标、文件名或目录名核对，' + '、'.join(
                f'{k} {v} 项' for k,v in sorted(states.items())) + '。列出代表性工程位置，逐件明细见资源清单。'
            body += '未解码媒体、未验证签名包或逐项权属。'
        claims=[dict(key='source',kind='索引',value=desc,sources=list(refs),
                     conditions='按消费代码和母版清单定位',exceptions=['正式包内容和使用许可另核。'])]
        result.append(dict(id='asset.'+name,claims=claims, volume='V06',title=title, summary=desc, body=body,
                           aliases=list(dict.fromkeys(tags+[f for f in folders if f!='@extension'])),
                           sources=list(dict.fromkeys(sources)),related=[],
                           state='冲突' if states['冲突'] else '待核' if out else '已核'))
    return result

def entries(root: Path):
    root = root.resolve()
    return view_data(root)+asset_data(root)

# Static discovery intentionally keeps registrations, constructions and launches separate.
_VIEW = re.compile(r'\b(?:struct|class|enum)\s+(\w+)[^{\n]*:\s*(?:SwiftUI\.)?View\b')
_INIT = re.compile(r'(?<![\w.])([A-Z]\w*)\s*(?:\.init\s*)?\(')
_PROMPT = re.compile(r'\.(sheet|navigationDestination|popover|fullScreenCover|confirmationDialog|alert)\s*\(|\b(NavigationLink)\s*[\({]')
_LAUNCH = re.compile(r'(?:NavigationLink\s*\(\s*value:\s*|\.append\s*\(\s*)((?:TrainingRoute|AngleRoute|HistoryRoute|TheoryPageID)\.\w+)')
_ACCESS = re.compile(r'\.accessibilityIdentifier\(\s*"([a-zA-Z][\w.-]{0,95})(["\\])')
_COMMENT = re.compile(r'//[^\n]*|/\*[\s\S]*?\*/|"""[\s\S]*?"""|"(?:\\.|[^"\\])*"')
_DENY = re.compile(r'(?i)(?:^|/)(?:\.|private(?:/|$)|secrets?|credentials?|[^\n/]*\.(?:log|key|p12|pem|mobileprovision|sqlite|xcconfig)(?:/|$))|[\x00-\x1f:#?%\\]|FAKE_PRIVATE_')


def _files(root, folder, pattern='*'):
    base = safe(root, folder)
    for f in sorted(base.rglob(pattern)):
        rel = f.relative_to(root).as_posix()
        if f.is_symlink():
            raise ValueError('拒绝符号链接')
        if not _DENY.search(rel) and f.is_file():
            yield safe(root, rel)


def _sha(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for buf in iter(lambda: f.read(262144), b''):
            h.update(buf)
    return h.hexdigest()


def _code(src):
    # Preserve newlines for path:line evidence. A code-shaped literal isn't a call.
    return _COMMENT.sub(lambda m: ' ' + '\n' * m[0].count('\n'), src)


def _scope(flags, preview=False):
    if preview:
        return 'preview'
    if 'DEBUG' in flags and 'simulator' in flags:
        return 'debug-simulator'
    if 'DEBUG' in flags:
        return 'debug'
    if 'simulator' in flags:
        return 'simulator'
    return 'conditional' if flags else 'unconditional'


def _scan_swift(path, src, contexts=None):
    decls, calls, events = [], [], []
    depth, hosts = 0, []
    guards = []
    preview = fixture = None
    cleaned = _code(src)
    lines = cleaned.splitlines()
    raw = src.splitlines()
    for n, line in enumerate(lines, 1):
        branch = re.match(r'^\s*#(if|elseif|else|endif)\b(.*)', line)
        if branch:
            kind, test = branch.groups()
            if kind != 'if':
                if not guards:
                    raise ValueError('未配对的 Swift 条件')
                guards.pop()
            if kind != 'endif':
                guards.append(' '.join(re.findall(r'(?<!!)\b(?:DEBUG|simulator)\b', test)) or 'other')
            continue
        while hosts and depth <= hosts[-1][0]:
            hosts.pop()
        if preview is not None and depth <= preview:
            preview = None
        if '#Preview' in line or re.search(r':\s*PreviewProvider\b', line):
            preview = depth
        if fixture is not None and depth <= fixture:
            fixture = None
        if re.search(r'\bvar\s+uiTestDeepLink\b', line):
            fixture = depth
        scope = _scope(' '.join(guards), preview is not None)
        item = _VIEW.search(line)
        host = re.search(r'\b(?:extension|struct|class|enum|actor)\s+([A-Z]\w*)\b', line)
        if item or host:
            hosts.append((depth,(item or host)[1]))
        owner = hosts[-1][1] if hosts else None
        if fixture is not None or re.match(r'^V\d+\w*(?:Probe|Fixture|Host)', owner or ''):
            scope = 'fixture'
        if contexts is not None:
            contexts[n] = (owner, scope)
        if item:
            decls.append(dict(name=owner, file=path, line=n, scope=scope))
        for match in _INIT.finditer(line):
            name = match[1]
            mode = ''
            if name == 'ProOffer':
                status = re.search(r'\bstatus\s*:\s*(true|false)\b', '\n'.join(lines[n-1:n+2]))
                mode = status[1] if status else 'dynamic'
            calls.append((name, path, n, scope, owner, mode))
        for modal in _PROMPT.finditer(line):
            events.append(dict(host=owner, file=path, line=n, scope=scope,
                               kind=modal[1] or modal[2]))
        for launch in _LAUNCH.finditer(line):
            events.append(dict(host=owner, file=path, line=n, scope=scope,
                               kind='routeLaunch', value=launch[1]))
        if '.accessibilityIdentifier' in line:
            for ident in _ACCESS.finditer(raw[n-1]):
                if not _DENY.search(ident[1]):
                    events.append(dict(host=owner, file=path, line=n, scope=scope,
                                       kind='identifier', value=ident[1], dynamic=ident[2]!='"'))
        depth += line.count('{') - line.count('}')
    if guards:
        raise ValueError('Swift 条件未关闭')
    return decls, calls, events


def navigation(sources):
    """Map enum cases and switch destinations separately. No hard-coded line windows."""
    declared, cases = {}, {}
    for enum, file in GATES.items():
        found = False
        for n, line in enumerate(_code(sources[file]).splitlines(), 1):
            if not found:
                found = bool(re.search(r'\benum\s+'+enum+r'\b',line))
            elif re.match(r'\s*(?:}|(?:static\s+)?(?:var|func|let)\s+)',line):
                break
            elif re.match(r'\s*case\s+', line):
                for term in re.sub(r'\([^)]*\)', '', line.split('case',1)[1]).split(','):
                    member = re.match(r'\s*(\w+)', term)
                    if member:
                        declared[f'{enum}.{member[1]}'] = f'{file}#L{n}'
    owner = route = None
    depth = 0
    for n, line in enumerate(_code(sources[NAV]).splitlines(), 1):
        fn = re.search(r'\bfunc\s+\w+\s*\((.*)',line)
        if fn:
            owner = next((k for k in GATES if re.search(r':\s*'+k+r'\b',fn[1])), None)
            route = None
            depth = 0
        if not owner:
            continue
        depth += line.count('{') - line.count('}')
        if depth <= 0:
            owner = route = None
            continue
        branch = re.match(r'^\s*case\s+\.(\w+)', line)
        if branch:
            route = f'{owner}.{branch[1]}'
            cases[route] = dict(id=route, destination=[], line=n, source=f'{NAV}#L{n}', policy='另核')
        if route:
            for name in re.findall(r'\b([A-Z]\w*View|theoryDestination)\s*[\({]',line):
                cases[route]['destination'].append((name,n))
    gated = re.search(r'var requiresPremium:\s*Bool\s*\{(.*?)\n\s*\}\s*\}', _code(sources[ANGLE]), re.S)
    if gated:
        for expr, required in re.findall(r'case\s+([^:]+):\s*return\s+(true|false)', gated[1]):
            for key in re.findall(r'\.(\w+)',expr):
                row = cases.get('AngleRoute.' + key)
                if row:
                    row['policy'] = 'requiresPremium='+required
    for n, line in enumerate(sources[ANGLE].splitlines(), 1):
        m = re.search(r'\.init\(route:\s*\.(\w+),.*keys:\s*\(\.(\w+),\s*\.(\w+)\)',line)
        if m and not line.lstrip().startswith('//'):
            row = cases.get('AngleRoute.' + m[1])
            if row:
                row.setdefault('cards', []).append(dict(ref=f'{ANGLE}#L{n}', keys=m.groups()[1:]))
    result = []
    for key in sorted(set(declared) | set(cases)):
        row = cases.get(key, dict(id=key, destination=[], source=None))
        row['declaration'] = declared.get(key)
        row['status'] = 'mapped' if row['declaration'] and row['destination'] else 'pending'
        result.append(row)
    return result


def _signature(lines):
    # Match the legacy v47 line-window contract exactly. Conditions and target
    # declarations remain separate observations in the current inventory.
    markers = ('NavigationLink', '.navigationDestination', '.sheet(', '.fullScreenCover(')
    selected = []
    found = False
    for i,line in enumerate(lines):
        tagged = any(marker in line for marker in markers)
        found |= tagged
        if tagged or re.match(r'case\s+[A-Za-z][A-Za-z0-9_]*(?:\([^)]*\))?$',line.strip()) or 'args.contains(' in line or 'hasPrefix("-deeplink' in line:
            selected.extend(x.strip() for x in lines[i:i+7] if x.strip())
    return found, hashlib.sha256('\n'.join(selected).encode()).hexdigest()


def discover(root):
    src = {f.relative_to(root).as_posix(): f.read_text(encoding='utf8')
           for f in _files(root,'CuePhys','*.swift')}
    rows = list(csv.DictReader(text(root, ROUTES).splitlines()))
    registered = {r['view']:r['source'] for r in rows}
    expected = {line.split(maxsplit=1)[1]:line.split()[0] for line in text(root,BASELINE).splitlines()
                if line.strip() and not line.startswith('#')}
    signatures, decls, init, events = {}, [], [], []
    for name, raw in src.items():
        declarations, calls, prompts = _scan_swift(name, raw)
        decls.extend(declarations)
        init.extend(calls)
        events.extend(prompts)
        if name.startswith(('CuePhys/App/','CuePhys/Features/')):
            included, sig = _signature(raw.splitlines())
            if included or name == 'CuePhys/App/RootView.swift':
                signatures[name] = sig
    names = {d['name'] for d in decls}
    usages = defaultdict(list)
    for target, path, line, scope, owner, value in init:
        if target in names:
            usages[target].append(dict(file=path, line=line, host=owner, scope=scope, status=value))
    for d in decls:
        d['indexed'] = registered.get(d['name']) == d['file']
    route_rows = navigation(src)
    launches = [e for e in events if e['kind']=='routeLaunch']
    for r in route_rows:
        r['launch'] = [e for e in launches if e['value']==r['id']]
    return dict(routes=route_rows, declarations=decls, calls=dict(usages),
                identifiers=[e for e in events if e['kind']=='identifier'],
                unmatched_launch=[e for e in launches if not any(r['id']==e['value'] for r in route_rows)],
                presentations=[e for e in events if e['kind'] not in ('identifier','routeLaunch')],
                signatures=[dict(path=p, was=expected.get(p), current=signatures.get(p),
                                 status='removed' if p not in signatures else 'added' if p not in expected else
                                 'same' if signatures[p]==expected[p] else 'changed')
                            for p in sorted(set(signatures) | set(expected))],
                inputs={p:hashlib.sha256(s.encode()).hexdigest() for p,s in src.items()})


def _slices(items, domain):
    result = []
    groups = defaultdict(list)
    for row in items:
        groups[row['family']].append(row['id'])
    for group in sorted(groups):
        ids = sorted(groups[group])
        for start in range(0, len(ids), 10):
            result.append(dict(batch=f'{domain}.{len(result)+1:03}', family=group,
                               ids=ids[start:start+10]))
    return result


def _input_refs(root, paths):
    result = {}
    for path in sorted(set(ref.split('#')[0] for ref in paths)):
        if _DENY.search(path):
            raise ValueError('受限路径')
        f = safe(root, path)
        result[path] = _sha(f) if f.is_file() else None
    return result


def _roots_and_tabs(root, calls):
    members = []
    startup = 'CuePhys/App/RootView.swift'
    for name in ('OnboardingView','LoginView','MainTabView','FirstRunProfileView','IntroWelcomeView'):
        for call in calls.get(name, ()):
            if call['file']==startup:
                members.append(dict(kind='view', name=name, scope=call['scope'],
                                    ref=startup+'#L'+str(call['line'])))
    router = _code(text(root, ROUTER)).splitlines()
    keys = {m[1]:(m[2],f'{ROUTER}#L{n}') for n,line in enumerate(router,1)
            if (m:=re.search(r'\bcase\s+\.(\w+):\s*\.(\w+)\s*$',line))}
    words = {m[1]:(m[2],f'{LANG}#L{n}') for n,line in enumerate(text(root,LANG).splitlines(),1)
             if (m:=re.search(r'^\s*case\s+\.(\w+):\s*return\s+"([\u4e00-\u9fff]{1,20})"',line))}
    lines = _code(text(root,NAV)).splitlines()
    start = 0
    for n,line in enumerate(lines,1):
        tag = re.search(r'\.tag\(AppTab\.(\w+)\)',line)
        if not tag:
            continue
        member = tag[1]
        key, language_ref = keys.get(member,(None,None))
        title, title_ref = words.get(key,(None,None))
        hosts = [(i,match[1]) for i,source in enumerate(lines[start:n],start+1)
                 if (match:=re.search(r'^\s*([A-Z]\w+View|ProfileTabRoot)\(',source))
                 and match[1] not in ('TabView', 'NavigationStack')]
        host = hosts[0] if hosts else None
        members.append(dict(kind='tab', name=member, ref=f'{NAV}#L{n}', key=key, key_ref=language_ref,
                            title=title, title_ref=title_ref, host=host[1] if host else None,
                            host_ref=f'{NAV}#L{host[0]}' if host else None,
                            status='mapped' if host and title else 'pending'))
        start = n
    return members


def _profile_destinations(root):
    path = PROFILE+'ProfileView.swift'
    raw = text(root,path)
    lines = raw.splitlines()
    launches = defaultdict(list)
    rows = {}
    # Bind constant values to a named string switch. Dynamic drill IDs remain explicit.
    active = False
    for n,line in enumerate(_code(raw).splitlines(),1):
        if 'NavigationLink' in line:
            link = re.search(r'NavigationLink\(value:\s*"(\w+)"',lines[n-1])
            if link:
                launches[link[1]].append(f'{path}#L{n}')
        if 'switch destination' in line:
            active = True
        elif active and line.strip()=='}':
            active = False
        elif active and re.match(r'\s*(?:case|default)\b',line):
            key = re.search(r'case "(\w+)"', lines[n-1])
            dest = re.match(r'\s*(\w+View)\(',lines[n]) if n<len(lines) else None
            name = key[1] if key else 'default'
            rows[name] = dict(key=name, ref=f'{path}#L{n}', destination=dest[1] if dest else None,
                              target_ref=f'{path}#L{n+1}' if dest else None)
    output = []
    for key in sorted(set(launches) | set(rows)):
        row = rows.get(key,dict(key=key, ref=None, destination=None))
        row['launch'] = launches[key]
        row['status'] = ('dynamic' if key=='default' else
                         'mapped' if row['destination'] and launches[key] else 'pending')
        output.append(row)
    return output


def route_inventory(root):
    scan = discover(root)
    cards = view_data(root, scan)
    rows = {r['view']:r for r in csv.DictReader(text(root,ROUTES).splitlines())}
    mapped = {(d['name'],d['file']) for d in scan['declarations']}
    tracked, indexes = [], set()
    for item in cards:
        name = item['id'].split('.',1)[1]
        row = rows.get(name, {})
        path = row.get('source') or EXTRA.get(name) or item['sources'][0].split('#')[0]
        indexes.add((name,path))
        declared = (name,path) in mapped
        usages = scan['calls'].get(name, [])
        actual = [c for c in usages if c['scope']=='unconditional']
        status = '已映射' if declared and actual and item['state'] != '冲突' else '待核'
        if name in ('ProOffer','RoomStyleSelectionView') and item['state'] != '已核':
            status = '待核'
        tracked.append(dict(id=item['id'], name=name, title=item['title'], family=row.get('family','增补'),
                            indexed=bool(row), source=path, declaration=declared,
                            registered_scope=row.get('scope'), registered_states=row.get('states','').split(';') if row else [],
                            calls=usages, routes=[r['id'] for r in scan['routes'] if any(v==name for v,_ in r['destination'])],
                            status=status, card_state=item['state']))
    # Comparisons do not treat a helper component as a new production page.
    others = []
    for d in scan['declarations']:
        if (d['name'],d['file']) in indexes:
            continue
        scope = d['scope']
        d['status'] = '另列' if scope in ('preview','fixture','simulator','debug','debug-simulator') else '待核'
        d['reason'] = '非普通构建或夹具' if d['status']=='另列' else '未列 v47，可能是子组件或模块内入口'
        others.append(d)
    tracked_count = Counter(r['status'] for r in tracked)
    scan['inputs'].update(_input_refs(root, [SIGNATURES, BASELINE, ROUTES, SHOTS, BRAND,
                                            'scripts/handbook/surfaces.py',
                                            *(s for i in cards for s in i['sources'] if not s.startswith('CuePhys/'))]))
    members = _roots_and_tabs(root,scan['calls'])
    for d in others:
        d['id'] = d['file']+'#L'+str(d['line'])
        d['family'] = '/'.join(d['file'].split('/')[:3])
    return dict(domain='I01', scope='WORK', inputs=scan['inputs'], entries=tracked,
                slices=_slices(tracked,'I01'), navigation=members, routes=scan['routes'],
                profile=_profile_destinations(root), unindexed_slices=_slices(others,'I01.unindexed'),
                identifiers=scan['identifiers'], unmatched_launch=scan['unmatched_launch'],
                declarations=scan['declarations'], unindexed=others, presentations=scan['presentations'],
                signatures=scan['signatures'], status=tracked_count,
                missing=[r['name'] for r in tracked if not r['declaration']],
                summary=dict(views=len(tracked), registered=len(rows), declarations=len(scan['declarations']),
                             unindexed=len(others), swift=len([p for p in scan['inputs'] if p.endswith('.swift')]),
                             scope_counts=Counter(d['scope'] for d in scan['declarations']),
                             v47_signatures=Counter(sig['status'] for sig in scan['signatures']),
                             routes=Counter(r['status'] for r in scan['routes'])),
                gaps=['同名调用、间接构造、条件和拓展需人工确认。声明位置不等同于独立页面。',
                      '范围限 CuePhys/*.swift 树。未跑 App、模拟器、设备、截图比对和签名包验收。'])


def _pbx_phases(source):
    """Target-specific membership, never search unrelated test targets for a basename."""
    phases, targets = {}, {}
    for m in re.finditer(r'(?ms)^\s*([A-F0-9]{24}) /\* ([^\n]+?) \*/ = \{\s+isa = (PBXNativeTarget|PBXResourcesBuildPhase);(.*?)^\s*\};',source):
        key,name,kind,body=m.groups()
        if kind=='PBXNativeTarget':
            ident = re.search(r'\b([0-9A-F]{24}) /\* Resources \*/',body)
            if ident:
                targets[name] = ident[1]
        else:
            phases[key] = {n:source.count('\n',0,m.start(4)+at.start())+1
                           for at in re.finditer(r'/\* ([^\n]+?) in Resources \*/',body)
                           for n in [at[1]]}
    return {name:phases[targets[name]] for name in ('CuePhys','CuePhysLiveActivityExtension')}


def _packaging(root):
    yaml = text(root,'project.yml').splitlines()
    refs, excludes = {}, {}
    for line_no,raw in enumerate(yaml,1):
        folder = re.match(r'\s*- path: CuePhys/Resources/([^\s]+)\s*$', raw)
        skip = re.match(r'\s*- "Resources/(.+?)(?:/\*\*)?"\s*$',raw)
        if folder:
            refs[folder[1]] = line_no
        if skip:
            excludes[skip[1]] = line_no
    return _pbx_phases(text(root, PBX)),refs,excludes


def _membership(file, folder, project):
    phases, refs, excludes = project
    target = 'CuePhysLiveActivityExtension' if folder=='@extension' else 'CuePhys'
    names = phases[target]
    if target=='CuePhys':
        rel = file.split('CuePhys/Resources/',1)[1]
    else:
        rel = file.split('CuePhysLiveActivity/',1)[1]
    top = rel.split('/',1)[0]
    quoted = [name for name in dict.fromkeys([top,Path(rel).name]) if name in names]
    if top.endswith('.xcassets'):
        rule = 'catalog'
    elif top in refs:
        rule = 'folder' if '/' in rel else 'explicit'
    elif top in excludes:
        rule = 'excluded'
    else:
        rule = 'source'
    evidence = [f'{PBX}#L{names[name]}' for name in quoted]
    evidence.extend('project.yml#L'+str(tab[key]) for tab in (refs,excludes)
                    for key in dict.fromkeys((top,rel)) if key in tab)
    if rule=='excluded':
        state = '冲突' if quoted else '排除'
    elif not quoted:
        state = '待核'
    else:
        state = '已映射'
    return dict(rule=rule, target=target, project_evidence=evidence, status=state)


# Non-I04 domains are enumerated explicitly, so new resources cannot disappear into a catch-all bucket.
OTHER = {
    'I02': ('Drills','DrillBoards','Plans','Theory','KBallBank','TwoBallBank','ThreeBallBank','MultiBallBank',
            'SpatialQuizBank','bank-practice-bank.json','kick-practice-bank.json','defense-free-bank.json.gz',
            'defense-trajectories.bank','training-grid-bank.json','training-grid-bank-manifest.json'),
    'I05': ('Info.plist','ArmOptimizedRoutines-LICENSE.txt'),
    'I06': ('Products.storekit',),
    'I07': ('LanguagePilot',),
}


def _asset_tree(root):
    assigned = {}
    for name, group in ASSETS.items():
        for folder in group[0]:
            if folder in assigned:
                raise ValueError('资源重复归属')
            assigned[folder] = 'asset.' + name
    handoff = {folder:key for key,items in OTHER.items() for folder in items}
    base = safe(root,'CuePhys/Resources')
    observed = {p.name for p in base.iterdir() if not _DENY.search(p.name)}
    observed.add('@extension')
    for folder in sorted(observed | set(assigned)):
        path = 'CuePhysLiveActivity/Assets.xcassets' if folder=='@extension' else 'CuePhys/Resources/'+folder
        base = safe(root,path)
        owner = assigned.get(folder,handoff.get(folder,'未归属'))
        contents = sorted(_files(root,path)) if base.is_dir() else [base] if base.is_file() else []
        yield folder, owner, path, contents, base.exists()


def _figures(root):
    data = json.loads(text(root,'content/tutorial-figures-manifest.json'))
    refs = defaultdict(set)
    for path in _files(root,'CuePhys/Resources/Drills','drill_*.json'):
        payload = json.loads(path.read_bytes())
        blocks = payload['tutorial']
        for form in blocks.get('formations',[blocks]):
            for section in form['sections']:
                if section.get('image'):
                    refs[section['image']+'.heic'].add(payload['id'])
    return data['figures'],refs


def asset_inventory(root):
    project = _packaging(root)
    files, missing, other, summary = [], [], [], []
    meta, references = _figures(root)
    originals = {m['src']:name for name,m in meta.items()}
    models = dict(re.findall(r'"([^"\n]+\.usdz)": "([0-9a-f]{64})"',text(root, SCENE+'ModelAssetTrial.swift')))
    inputs = _input_refs(root,[PBX,'project.yml','scripts/handbook/surfaces.py',
                               'content/tutorial-figures-manifest.json',
                               *(s for a in ASSETS.values() for s in a[4]),
                               *(p.relative_to(root).as_posix() for p in _files(root,'CuePhys/Resources/Drills','drill_*.json'))])
    for folder,owner,base,contents,exists in _asset_tree(root):
        if not owner.startswith('asset.'):
            other.append(dict(path=base, owner=owner, files=len(contents),
                              reason='交原领域盘点' if owner!='未归属' else '需确认归属'))
            continue
        if not exists:
            missing.append(base)
        for file in contents:
            path = file.relative_to(root).as_posix()
            record = _membership(path,folder,project)
            record.update(path=path, family=owner, size=file.stat().st_size)
            md5 = hashlib.md5() if owner=='asset.originals' and file.name in originals else None
            h = hashlib.sha256()
            with file.open('rb') as stream:
                for chunk in iter(lambda:stream.read(262144),b''):
                    if md5 is not None:
                        md5.update(chunk)
                    h.update(chunk)
            inputs[path] = h.hexdigest()
            if owner=='asset.models':
                record['identity'] = inputs[path] == models.get(file.name)
            if owner=='asset.tutorial':
                source = meta.get(file.name,{})
                record.update(identity=inputs[path]==source.get('sha256'), origin=source.get('src'),
                              consumers=sorted(references.get(file.name,())))
                if not record['consumers']:
                    record['status']='待核'
            if owner=='asset.originals':
                generated = originals.get(file.name)
                record['output'] = generated
                if generated:
                    record['identity'] = md5.hexdigest()==meta[generated].get('src_md5')
            if record.get('identity') is False:
                record['status']='冲突'
            files.append(record)
    actual = {Path(f['path']).name for f in files if f['family']=='asset.tutorial'}
    raw = {Path(f['path']).name for f in files if f['family']=='asset.originals'}
    differences = {'referenced_missing':sorted(set(references)-actual),
                   'no_reference':sorted(actual-set(references)),
                   'manifest_missing':sorted(actual-set(meta)),
                   'manifest_extra':sorted(set(meta)-actual), 'missing_png':sorted(set(originals)-raw)}
    for i,(key,(folders,title,desc,body,refs,tags)) in enumerate(ASSETS.items(),1):
        bucket = [p for p in files if p['family']=='asset.'+key]
        summary.append(dict(id='asset.'+key, batch=f'I04.{i:03}', title=title, folders=folders,
                            file_count=len(bucket), by_state=Counter(p['status'] for p in bucket),
                            by_rule=Counter(p['rule'] for p in bucket), evidence=refs,
                            type='文件族' if folders else '运行规则', consumer_note=body))
    return dict(domain='I04',scope='WORK', inputs=inputs, entries=files, slices=summary, other=other,
                missing=missing, figures=differences, status=Counter(f['status'] for f in files),
                totals=dict(files=len(files),families=len(summary),matched_master=len(raw & set(originals)),
                            other_masters=len(raw-set(originals)),models=len(models)),
                gaps=['构建阶段仅按目标的资源项、目录或编译目录匹配。未确认签名包、设备显示或播放。',
                      '各族使用者按源文件取证，未据文件名推断素材权属。未匹配去向和动态名称需专项复核。'])


def inventory(root: Path, domain: str):
    root = root.resolve()
    if domain == 'I01':
        return route_inventory(root)
    if domain == 'I04':
        return asset_inventory(root)
    raise ValueError('请选择 I01 或 I04')


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--inventory',choices=['I01','I04'],required=True)
    options = parser.parse_args()
    print(json.dumps(inventory(ROOT, options.inventory), ensure_ascii=False, sort_keys=True))
