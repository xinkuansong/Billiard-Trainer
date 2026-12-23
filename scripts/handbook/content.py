"""Read-only V04 material for the internal handbook. All facts refer to WORK."""
from __future__ import annotations

from collections import Counter, defaultdict
import hashlib
import gzip
import json
from pathlib import Path
import re

R = 'CuePhys/Resources'
SEQ = 'content/position_play/sequences'
FIG = 'content/tutorial-figures-manifest.json'
DETAIL = 'CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift'
LOAD = 'CuePhys/Data/Services/DrillContentService.swift'
HOME = 'CuePhys/Features/AngleTraining/Views/AngleHomeView.swift'
MAIN = 'CuePhys/App/MainTabView.swift'
RELEASE = 'tasks/launch-20261110/2027-01-01'
CHECK = 'tasks/test-plans/TP-P8-CuePhys-1.0.md'
PHASE = {'ritual': '开场', 'warmup': '热身', 'focused': '专项训练', 'review': '复盘记录', 'combined': '综合/实战'}
CONTRACT = '.kiro/steering/content-data-contract.md'
PLAN_VIEW = 'CuePhys/Features/Training/Views/PlanDetailView.swift#L404-L424'
SCHEDULE = 'CuePhys/Data/Services/TodayTrainingScheduleService.swift#L287-L300'
PHASES = 'CuePhys/Data/Services/PlanContentService.swift#L195-L214'
LANG = f'{R}/LanguagePilot'
REGISTER = f'{LANG}/CueContentIndex.json'
PLAN_TEXT = 'CuePhys/Data/Services/CuePlanText.swift'
DRILL_TEXT = 'CuePhys/Data/Services/CueDrillText.swift'
THEORY = 'CuePhys/Features/AngleTraining/Theory'
FAILURES = (ValueError, OSError, KeyError, TypeError, AttributeError, IndexError, EOFError)
RET = 'content/retired-drills'
CATEGORY = {'fundamentals': '基础', 'accuracy': '准度', 'cueAction': '杆法', 'separation': '分离角',
            'positioning': '走位', 'forceControl': '控力', 'specialShots': '特殊球路', 'combined': '综合球形'}


def _file(root, relative):
    path = root / relative
    if Path(relative).is_absolute() or '..' in Path(relative).parts or root == path or path.resolve() != path:
        raise ValueError('内容路径须在仓库内，且不可经过符号链接')
    return path


def _json(root, name):
    return json.loads(_file(root, name).read_bytes())


def _check(condition, message):
    if not condition:
        raise ValueError(message)


def _sha(raw):
    return hashlib.sha256(raw).hexdigest()


def _unique(values):
    return list(dict.fromkeys(x for x in values if x))


def _card(uid, title, summary, parts, sources, aliases=(), related=(), state='已核'):
    return dict(id=uid, volume='V04', title=title, summary=summary,
                aliases=_unique(a for a in aliases if a != title), sources=_unique(sources),
                body='\n\n'.join(x for x in parts if x), related=_unique(related), state=state)


def _claim(key, value, sources, conditions, kind='原件', exceptions=()):
    return dict(key=key, kind=kind, value=value, sources=list(sources),
                conditions=conditions, exceptions=list(exceptions))


def _identity(item, path):
    return _claim('resource', f"{item['id']} · {item['nameZh']} · isPremium={str(item['isPremium']).lower()}",
                  [path], '工作区当前 JSON 的原名与权限字段',
                  exceptions=['不代表正式收费结论、教学正确性、实际包或线上配置。'])


def _plan_refs(root, path, plan):
    by_id = defaultdict(list)
    # Keep the exact lesson/phase and every repetition. Verify the line mapping
    # against decoded fields so a format change cannot silently move a citation.
    matches = iter((ln, item) for ln, line in enumerate(_file(root, path).read_text(encoding='utf8').splitlines(), 1)
                   for item in re.findall(r'"drillId"\s*:\s*"([^"]+)"', line))
    for stage in plan['stages']:
        for lesson in stage['lessons']:
            for phase in lesson['phases']:
                for drill in phase['drills']:
                    uid = drill['drillId']
                    line, literal = next(matches, (None, None))
                    if uid != literal:
                        raise ValueError(f'计划与原件定位不一致 {path}')
                    place = (f"第{stage['order']}阶段第{lesson['order']}课「{lesson['title']}」"
                             f"{PHASE[phase['type']]}（{phase['type']}，第{line}行）")
                    by_id[uid].append((place, f'{path}#L{line}', lesson['id'], drill.get('dose', {})))
    if next(matches, None):
        raise ValueError(f'计划包含未解析的课程引用 {path}')
    return by_id


SNAKE_DECISION = 'docs/handbook-decisions/snake-access.md#L3-L5'
SNAKE_HISTORY = 'tasks/phases/P18-release-convergence.md#L267'
SNAKE_DETAIL = [f'{DETAIL}#L76-L78', f'{DETAIL}#L207']
SNAKE_PRACTICE = [f'{HOME}#L65-L70', f'{HOME}#L351', f'{HOME}#L674-L682',
                  f'{MAIN}#L219', f'{MAIN}#L272-L273']


def _snake_lines(root, ref):
    name, span = ref.split('#L')
    bounds = [int(n) for n in span.split('-L')]
    return [line.strip() for line in _file(root, name).read_text().splitlines()[bounds[0] - 1:bounds[-1]]]


def _snake(root, drill, path, usages, translations, lang_files):
    plan_path = f'{R}/Plans/plan_positioning2.json'
    plan = _json(root, plan_path)
    course = drill['id']
    premium = drill['isPremium']
    access = 'Pro 课程' if premium else '免费课程'
    plan_access = 'Pro 计划' if plan['isPremium'] else '免费计划'
    policy = (_snake_lines(root, SNAKE_DECISION) == [
        '动作库单课「初级蛇彩」（drill_c042）免费，保留 isPremium=false。',
        '「走位Ⅱ·多库与蛇彩」计划（plan_positioning2）需要 Pro，单课免费不解锁整份计划。',
        '练习栏的「蛇彩练习」专项（snakePractice）需要 Pro，独立于同名课程。',
    ] and '要求已废止' in _snake_lines(root, SNAKE_HISTORY)[0])
    locked, tryout = [_snake_lines(root, ref) for ref in SNAKE_DETAIL]
    detail = ('return drill.isPremium && !subscriptionManager.isPremium' in locked
              and tryout == ['ProAccessGate(requiresPremium: destination.drill.isPremium) {'])
    rule, entry, action, gate, destination = [_snake_lines(root, ref) for ref in SNAKE_PRACTICE]
    practice = ('var requiresPremium: Bool {' in rule and 'switch self {' in rule
                and re.search(r'case [^:]+\.snakePractice\b[^:]*: return true$', ' '.join(rule))
                and '.init(route: .snakePractice,' in entry[0]
                and 'let decision = subscriptionManager.accessDecision(requiresPremium: entry.route.requiresPremium)' in action
                and 'guard decision != .requiresLogin && decision != .requiresPro else {' in action
                and re.fullmatch(r'ProAccessGate\(requiresPremium: route\.requiresPremium'
                                 r'(?: && route != \.\w+)*\) \{', gate[0])
                and '.snakePractice' not in gate[0]
                and destination == ['case .snakePractice:', 'SnakePracticeView()'])
    outline, today = [_snake_lines(root, ref) for ref in (PLAN_VIEW, SCHEDULE)]
    schedule = ('let isPremiumLocked = plan.isPremium && !subscriptionManager.isPremium' in outline
                and 'let freePreviewCount = 1' in outline and 'if isPremiumLocked {' in outline
                and 'plan.stages.prefix(freePreviewCount)' in ' '.join(outline)
                and 'try access.require(plan.isPremium)' in today
                and today[-1].startswith('try access.requireDrills(requested.flatMap'))
    matches = premium is False and plan['isPremium'] is True and plan['id'] == 'plan_positioning2'
    state = '已核' if policy and detail and practice and schedule else '待核'
    decision = ('动作库「初级蛇彩」单课免费，走位Ⅱ整份计划和练习栏的蛇彩专项均需 Pro。旧任务 T-P18-29 的单课改收费要求已废止。'
                if policy else '权限决定或旧任务的依据有变化，须重新核对。')
    if policy and not matches:
        state = '冲突'
        decision += '当前课程或计划资源与决定不符。'
    detail_text = ('课程要求 Pro 且查看者没有 Pro 时锁定详情。试打另经 ProAccessGate。'
                   if detail else '详情和试打门槛待复核。')
    practice_text = ('snakePractice 独立练习经 ProAccessGate 进入 SnakePracticeView，需要 Pro。'
                     if practice else 'snakePractice 路由或门槛有变化，待复核。')
    plan_text = (f"{plan['id']} 为{plan_access}。" + (
        '非会员可预览会员计划第一阶段大纲，今日编排依次检查计划与课程权限。'
        if schedule else '大纲预览和编排权限待复核。'))
    refs = usages.get(plan['id'], [])
    materials, figures, filenames = [], [], []
    manifest = _json(root, FIG)['figures']
    for formation in drill['tutorial']['formations']:
        token = formation['id']
        _check(re.fullmatch('[A-Za-z0-9_]+', token), '初级蛇彩球形 ID 异常')
        seq, = _file(root, SEQ).glob(f'{course}__{token}-*.json')
        board = f'{R}/DrillBoards/{seq.name}'
        src = seq.relative_to(root).as_posix()
        filenames.append(seq.name)
        raw = _file(root, src).read_bytes()
        count = len(json.loads(raw)['steps'])
        imgs = [x['image'] + '.heic' for x in formation['sections'] if x.get('image')]
        ok = len(imgs) == len(set(imgs)) == count + 1 and all(
                 _sha(_file(root, f'{R}/TutorialFigures/{name}').read_bytes())
                 == manifest[name]['sha256'] for name in imgs)
        if raw != _file(root, board).read_bytes() or not ok:
            raise ValueError(f'初级蛇彩序列或成图有漂移 {token}')
        figures.append(f"{formation['title']}（{token}），{count} 条录制步骤，精讲引用 {len(imgs)} 张图。来源文件 {seq.name}")
        materials.extend([src, board, *(f'{R}/TutorialFigures/{image}' for image in imgs)])
    placements = [f'{key} · {row[0]}' for key, rows in usages.items() for row in rows]
    sources = [
        path, f'{R}/Drills/index.json#L75', *SNAKE_DETAIL,
        f'{LOAD}#L601-L626', SNAKE_DECISION, SNAKE_HISTORY,
        f'{RELEASE}/AUDIT.md#L57', f'{RELEASE}/README.md#L60',
        PLAN_VIEW, SCHEDULE, PHASES, f'{plan_path}#L2-L8',
        *(r[1] for rows in usages.values() for r in rows),
        *SNAKE_PRACTICE,
        f'{CHECK}#L19', f'{CHECK}#L25', *lang_files, *materials,
        f'{R}/DrillThumbnails/{course}.png', FIG, 'project.yml#L42-L43',
    ]
    card = _card(course, drill['nameZh'],
        f"当前课程资源标为{access}（isPremium={str(premium).lower()}）。{decision}",
        [
            '## 三个不同入口',
            f"动作库 → 初级蛇彩（{course}）。DrillContentService 从分类目录解码课程。{detail_text}",
            _names(drill, translations),
            f"训练计划 → {plan['nameZh']}。{plan_text}plan_positioning2.json 共 {len(refs)} 处引用，不能用计划权限推断单课权限。",
            *placements,
            '练习 → ' + practice_text,
            '## 球形与精讲',
            *figures,
            '上述录制与同名 DrillBoards 按字节核对，精讲图按清单逐张比对 SHA-256。第一组是多种首杆示范，第二组是连续击球。训练量另取 sets.perFormation 或计划 dose，不能按示范步数代填。',
            '## 权限决定与复核', decision,
            '按 T02 验证搜索、收藏、精讲、训练到历史的完整路径，按 T08 对照游客、免费与 Pro 的入口和权益。这里只核工作区资源与代码，未确认候选包表现、教学质量、实机结果或线上权益。'
        ], sources, [drill['nameEn'], *translations, 'c042', '蛇彩', *filenames], usages, state)
    card['claims'] = [
        _identity(drill, path),
        _claim('detail', detail_text, SNAKE_DETAIL, '动作库课程详情和试打入口', '实现' if detail else '待核'),
        _claim('practice', practice_text, SNAKE_PRACTICE, '练习页独立专项', '实现' if practice else '待核'),
        _claim('planAccess', plan_text, [f'{plan_path}#L2-L8', PLAN_VIEW, SCHEDULE],
               '指定官方计划及加入今日编排入口', '实现' if schedule else '待核'),
        _claim('planRefs', f'当前计划共引用 {len(placements)} 次。' + '、'.join(placements),
               [r[1] for rows in usages.values() for r in rows] or [f'{R}/Plans/index.json'],
               '官方计划引用按实际出现位置计数'),
        _claim('formations', '。'.join(figures), [path, *materials, FIG],
               '录制步骤和同名试打文件、HEIC 清单摘要对照', exceptions=['未验教学质量与真机显示。']),
        _claim('rightsDecision', decision,
               [SNAKE_DECISION, SNAKE_HISTORY, path, f'{plan_path}#L2-L8'],
               '初级蛇彩三个入口的产品决定与资源对照', '待核' if not policy else '决定' if matches else '冲突'),
        _claim('checks', 'T02 课程流程与 T08 权益需分别验收。', [f'{CHECK}#L19', f'{CHECK}#L25'],
               '发布复验范围', '索引', ['未在本次采集中执行。'])]
    return card


def _packet(key, language):
    # CuePlanText.load uses the unqualified name only for the original pilot.
    prefix = 'CuePlan' if key.startswith('plan_') else 'CueDrill'
    suffix = '' if key == 'plan_beginner' else '-' + key
    return f'{LANG}/{prefix}{suffix}-{language}.json'


def _translations(root, path, item, registry, issues):
    key = item['id']
    checksum = _sha(_file(root, path).read_bytes())
    files, names = [], []
    for language in ('en', 'zh-Hant'):
        dest = _packet(key, language)
        try:
            raw = _file(root, dest).read_bytes()
            record = registry[key]
            entry = json.loads(raw)
            _check((entry['language'], entry['id'], entry['sourceSHA256']) == (language, key, checksum)
                   and record['source'] == checksum, '原件、译本与登记表不一致')
            _check(type(entry['schema']) is int and entry['schema'] == 1
                   and _sha(raw) == record['languages'][language]['sha256'], '译本版本或摘要不一致')
            title = entry['strings']['nameZh']
            _check(isinstance(title, str) and title.strip(), '译名缺失')
        except FAILURES as exc:
            issues.append((key, dest, '译本待核 ' + type(exc).__name__))
            names.append(None)
        else:
            names.append(title)
            files.append(dest)
    return names, files


def _names(item, translations):
    return (f"原件英文名 {item['nameEn']}。英文译本 {translations[0] or '待核'}，繁中译本 {translations[1] or '待核'}。"
            "仅列通过原件和译本摘要核对的译名。Release 工程配置排除试点资源，未验实际包、翻译质量或界面。")


def _parse_sources(root, issues):
    drills, plans = {}, {}
    for folder, pattern, dest in [('Drills', '*/*.json', drills), ('Plans', '*.json', plans)]:
        for f in sorted(_file(root, f'{R}/{folder}').glob(pattern)):
            name = f.relative_to(root).as_posix()
            if folder == 'Plans' and f.name == 'index.json':
                continue
            try:
                _check(re.fullmatch(r'drill_c\d+' if folder == 'Drills' else r'plan_[a-z0-9_]+', f.stem),
                       '未登记名称')
                item = _json(root, name)
                uid = item['id']
                _check(uid == f.stem and uid not in dest and type(item['isPremium']) is bool
                       and isinstance(item['nameZh'], str) and item['nameZh'], 'ID 或权限异常')
                if dest is drills:
                    _check(item['category'] == f.parent.name, '课程目录不同')
            except FAILURES as exc:
                issues.append((f.stem, name, '未归属或无法解析 ' + type(exc).__name__))
                continue
            dest[uid] = (item, name)
    drill_index = _json(root, f'{R}/Drills/index.json')
    plan_index = _json(root, f'{R}/Plans/index.json')
    index = [(uid, cat['category']) for cat in drill_index['categories'] for uid in cat['drills']]
    actual = Counter((uid, item['category']) for uid, (item, _) in drills.items())
    for uid, cat in sorted((Counter(index) - actual) + (actual - Counter(index))):
        issues.append((uid, f'{R}/Drills/index.json', f'目录与原件有差异 {cat}'))
    listed = Counter(p['id'] for p in plan_index['plans'])
    for uid in sorted(listed.keys() | plans.keys()):
        if listed[uid] != 1 or uid not in plans:
            issues.append((uid, f'{R}/Plans/index.json', '计划目录与原件有差异'))
    for row in plan_index['plans']:
        if row['id'] in plans and any(row.get(k) != plans[row['id']][0].get(k)
                                      for k in ('nameZh', 'isPremium', 'targetLevel')):
            issues.append((row['id'], f'{R}/Plans/index.json', '计划字段与目录有差异'))
    return drills, plans


def _plans(root, plans, drills, localized):
    for uid, (plan, path) in plans.items():
        refs = _plan_refs(root, path, plan)
        if set(refs) - set(drills):
            raise ValueError('计划引用了在架目录之外的动作')
        stages = plan['stages']
        names, translations = localized[uid]
        lessons = [lesson for st in stages for lesson in st['lessons']]
        rate = 'Pro 计划' if plan['isPremium'] else '免费计划'
        schedule = []
        for stage in stages:
            progress = []
            for lesson in stage['lessons']:
                phases = lesson['phases']
                duration = sum(ph['durationMinutes'] for ph in phases
                               if ph.get('countsTowardMinutes', ph['type'] != 'ritual'))
                drills_by_phase = ['{} · {}'.format(PHASE[ph['type']], '、'.join(
                    drills[entry['drillId']][0]['nameZh'] for entry in ph['drills']))
                    for ph in phases if ph['drills']]
                progress.append(f"第{lesson['order']}课「{lesson['title']}」{duration} 分钟，" + '，'.join(drills_by_phase))
            schedule.append(f"## 第{stage['order']}阶段 · {stage['title']}\n\n" + '\n'.join(progress))
        parts = [plan['description'], '时长以各课阶段字段累计，开场默认不计入课时，显式标记优先。'
                 '详情大纲对未开通的 Pro 计划仅预览第一阶段。加入今日编排另查计划和课程各自权限。',
                 *schedule, '## 课程反查', '以下为课程 ID、原件位置及出现次数。同一课程可在不同课次或环节重复出现。',
                 *[f"{drills[ref][0]['nameZh']}（{ref}） · {len(rows)} 处\n" + '\n'.join(r[0] for r in rows)
                   for ref, rows in refs.items()], _names(plan, names)]
        item = _card(uid, plan['nameZh'],
                     f"{rate}，{plan['targetLevel']}。{len(stages)} 个阶段，共 {len(lessons)} 课，"
                     f"使用 {len(refs)} 门不同动作，{sum(map(len, refs.values()))} 次编排引用。",
                     parts, [path, f'{R}/Plans/index.json', *translations, PHASES, PLAN_VIEW, SCHEDULE],
                     [plan['nameEn'], *names, *(l['id'] for l in lessons)], refs)
        yield item, refs


def _sequences(root, issues):
    groups = defaultdict(dict)
    trials = []
    for f in sorted(_file(root, SEQ).glob('*.json')):
        name = f.relative_to(root).as_posix()
        match = re.fullmatch(r'(drill_c\d+)__([A-Za-z0-9_]+)-.+\.json', f.name)
        if not match:
            if f.name.startswith('seq_'):
                trials.append(name)
                continue
            issues.append(('content.sequences', name, '未归类序列'))
            continue
        did, token = match.groups()
        board = f'{R}/DrillBoards/{f.name}'
        try:
            data = _file(root, name).read_bytes()
            _check(token not in groups[did] and _file(root, board).read_bytes() == data, '试打材料不匹配')
            groups[did][token] = (name, board, len(json.loads(data)['steps']))
        except FAILURES as exc:
            issues.append((did, name, '试打球形缺失、重复或字节不同 ' + type(exc).__name__))
    actual = {f.name for f in _file(root, f'{R}/DrillBoards').glob('*.json')}
    _delta('content.sequences', f'{R}/DrillBoards',
           [Path(s[1]).name for group in groups.values() for s in group.values()], actual, issues)
    return groups, trials


def _figures(drill):
    tutorial = drill['tutorial']
    for form in tutorial.get('formations', [tutorial]):
        for section in form['sections']:
            if 'image' in section:
                name = section['image']
                if not re.fullmatch(r'[a-zA-Z0-9_]+', name):
                    raise ValueError('精讲图 ID 含有意外字符')
                yield name + '.heic'


def _drill(root, drill, path, seqs, usages, plans, localized):
    uid = drill['id']
    thumbnail = f'{R}/DrillThumbnails/{uid}.png'
    names, translations = localized[uid]
    pics = list(_figures(drill))
    srcs = [path, f'{R}/Drills/index.json', thumbnail, f'{DETAIL}#L76-L78',
            f'{LOAD}#L601-L626', *translations]
    aliases = [uid.split('_', 1)[1], drill['nameEn'], *names]
    title = drill['nameZh']
    info = drill['sets']
    blocks = [drill['description'], '## 训练配置与素材']
    if seqs:
        rows = {f['token']: f for f in info['perFormation']}
        if set(rows) != set(seqs):
            raise ValueError('训练配置与球形标识不一致 ' + uid)
        forms = drill['tutorial'].get('formations', [drill['tutorial']])
        for token, (record, board, count) in seqs.items():
            settings = rows[token]
            form, = [f for f in forms if len(seqs) == 1 or any(
                sec.get('image', '').startswith(f'{uid}_{token}_') for sec in f['sections'])]
            selected = [sec['image'] for sec in form['sections'] if 'image' in sec]
            if len(selected) != count + 1 or len(set(selected)) != count + 1:
                raise ValueError('逐杆图与示范步数不一致 ' + uid)
            mode = {'repetition': '重复训练', 'sequence': '连续训练'}[settings['mode']]
            label = form.get('title', '单球形')
            mapping = f"精讲分组 {form['id']}，" if 'id' in form and form['id'] != token else ''
            blocks.append(f"{label}（{token}）。{mode}，默认 {settings['defaultRounds']} 轮，每轮 "
                          f"{settings['ballsPerRound']} 球。{mapping}录制 {count} 步，引用 {len(selected)} 张图。"
                          f"\n{Path(record).name}")
            srcs.extend([record, board])
            aliases.extend([Path(record).stem, token])
        srcs.extend(f'{R}/TutorialFigures/{p}' for p in pics)
        blocks.append('精讲原文和配图键取自课程 JSON。示范文件与同名试打球形按字节一致。默认训练量取 sets.perFormation，计划可另设轮次和球数。')
    else:
        section_titles = '、'.join(s['title'] for s in drill['tutorial']['sections'])
        blocks.append(f"规则课。原件设置 {info['defaultSets']} 组，每组 {info['defaultBallsPerSet']} 球。"
                      f"无对应多杆录制，按章节查阅精讲。\n{section_titles}")
    blocks.append('## 训练计划引用')
    if not usages:
        blocks.append('本次成功解析的计划未直接引用本课。仍需检查覆盖缺口。')
    for p, row in usages.items():
        blocks.append(f"{plans[p][0]['nameZh']}（{p}）\n" + '\n'.join(x[0] for x in row))
        srcs.extend(r[1] for r in row)
    blocks.append(_names(drill, names))
    blocks.append('仅核资源、标记和引用关系。教学准确性、正式包内素材及设备实际体验仍需专项确认。')
    access = 'Pro 课程' if drill['isPremium'] else '免费课程'
    return _card(uid, title,
                 f"{CATEGORY[drill['category']]} · {drill['level']} · 难度 {drill['difficulty']}，{access}。"
                 f"{len(seqs)} 份录制，{len(pics)} 张精讲图，{sum(map(len, usages.values()))} 处计划引用。",
                 blocks, srcs, aliases)


def _delta(owner, base, expected, found, issues):
    for name in sorted(set(expected) - set(found)):
        issues.append((owner, base + '/' + name, '预期原件缺失'))
    for name in sorted(set(found) - set(expected)):
        issues.append((owner, base + '/' + name, '未登记原件'))


def _registered(root, objects, issues):
    paths = {_packet(k, lang) for k in objects for lang in ('en', 'zh-Hant')}
    actual = [p.name for kind in ('CueDrill', 'CuePlan')
              for p in _file(root, LANG).glob(kind + '-*.json')]
    _delta('content.languages', LANG, [Path(x).name for x in paths], actual, issues)
    try:
        raw = _file(root, REGISTER).read_bytes()
        swift = _file(root, DRILL_TEXT).read_text()
        _check(f'digest(data) == "{_sha(raw)}"' in swift, '登记表摘要变化')
        registry = json.loads(raw)
        _check(isinstance(registry, dict), '登记表类型无效')
    except FAILURES as exc:
        issues.append(('content.languages', REGISTER, type(exc).__name__))
        registry = {}
    for key in sorted(registry.keys() - objects.keys()):
        issues.append(('content.languages', REGISTER, '存在未映射条目 ' + key))
    localized = {k: _translations(root, path, obj, registry, issues) for k, (obj, path) in objects.items()}
    for k in ('drill_c001', 'drill_c010', 'drill_c076', 'plan_beginner'):
        if k not in registry:
            continue
        entry = registry[k]
        packet_hashes = [entry['languages'][lang]['sha256'] for lang in ('en', 'zh-Hant')]
        override = PLAN_TEXT if k == 'plan_beginner' else DRILL_TEXT
        swift = _file(root, override).read_text()
        if any(f'"{h}"' not in swift for h in [entry['source'], *packet_hashes]):
            issues.append((k, override, '试点原件或译本独立摘要变化'))
            localized[k] = ([None, None], [])
    return localized


def _training(root, rows, issues):
    drills, plans = _parse_sources(root, issues)
    groups, trials = _sequences(root, issues)
    _check(drills and plans, '课程或计划为空')
    refs = defaultdict(dict)
    retired = {p.stem: p.relative_to(root).as_posix()
               for p in sorted(_file(root, RET + '/Drills').glob('*/*.json'))}
    for did in sorted((groups.keys() - drills.keys() - retired.keys()) | (drills.keys() & retired.keys())):
        issues.append((did, SEQ, '录制归属不明或与退役目录冲突'))
    inactive = []
    for did, path in retired.items():
        obj = _json(root, path)
        _check(obj['id'] == did, '退役 ID 与原件不符')
        records = groups.get(did, {})
        inactive.append(f"{did} · {obj['nameZh']} · {len(records)} 份录制")
        rows.append(('retired', did, '排除', len(records), '已下架'))
    for name in trials:
        rows.append(('trial', Path(name).stem, '排除', len(_json(root, name)['steps']), '试录'))
    if retired or trials:
        yield _card('content.excluded', '下架动作与未绑定的试录',
                    f'{len(retired)} 门下架课和 {len(trials)} 份试录单列，不计入在架课程或计划引用。',
                    ['## 下架课程', *inactive, '## 试录', *[Path(n).name for n in trials],
                     '录制原件留存与课程在架分开核对。试打目录包含部分下架课的同名文件，不代表仍有入口。'],
                    [RET + '/README.md', *retired.values(), *trials,
                     *(f for did in retired for record in groups.get(did, {}).values() for f in record[:2]),
                     'project.yml#L178-L181'], retired.keys())
    localized = _registered(root, {**drills, **plans}, issues)
    for uid, pair in plans.items():
        try:
            card, links = next(_plans(root, {uid: pair}, drills, localized))
        except FAILURES as exc:
            issues.append((uid, pair[1], '计划解析失败 ' + type(exc).__name__))
            rows.append(('plan', uid, '待核', 0, '未解析引用'))
            continue
        card['sources'].extend([REGISTER, PLAN_TEXT, DRILL_TEXT, 'project.yml#L42-L43'])
        card['claims'] = [_identity(pair[0], pair[1])]
        for did, occurrences in links.items():
            refs[did][uid] = occurrences
        rows.append(('plan', uid, '已映射', sum(map(len, links.values())), f'{len(links)} 门课'))
        yield card

    manifest = _json(root, FIG)['figures']
    derived = {p.name for p in _file(root, f'{R}/TutorialFigures').glob('*.heic')}
    images = [p for obj, _ in drills.values() for p in _figures(obj)]
    _delta('content.media', f'{R}/TutorialFigures', images, derived, issues)
    _delta('content.media', FIG, images, manifest.keys(), issues)
    _delta('content.media', f'{R}/DrillThumbnails', [f'{k}.png' for k in drills],
           [p.name for p in _file(root, f'{R}/DrillThumbnails').glob('*.png')], issues)
    for uid, (drill, path) in drills.items():
        seqs = groups.get(uid, {})
        pics = list(_figures(drill))
        try:
            _check(bool(seqs) == bool(drill['sets'].get('perFormation')), '球形与配置不对应')
            _check(_file(root, f'{R}/DrillThumbnails/{uid}.png').is_file(), '缩略图不存在')
            for image in pics:
                info = manifest[image]
                _check(_file(root, f'{R}/DrillTutorials/' + info['src']).is_file(), '缺少母版')
                _check(_sha(_file(root, f'{R}/TutorialFigures/{image}').read_bytes()) == info['sha256'],
                       '成图摘要变化')
            card = _drill(root, drill, path, seqs, refs[uid], plans, localized)
            if uid == 'drill_c042':
                _check(len(seqs) == len(drill['tutorial']['formations']), '试点序列与精讲数量不同')
                card = _snake(root, drill, path, refs[uid], *localized[uid])
                if set(refs[uid]) != {'plan_positioning2'} or len(refs[uid].get('plan_positioning2', [])) != 3 or len(seqs) != 2:
                    issues.append((uid, path, '相较试点的计划引用或序列有变化，已按实列出'))
            card['sources'] = _unique([*card['sources'], REGISTER, DRILL_TEXT, 'project.yml#L42-L43', FIG])
        except FAILURES as exc:
            issues.append((uid, path, '课程素材待核 ' + type(exc).__name__))
            card = _card(uid, drill['nameZh'], f"原件 isPremium={str(drill['isPremium']).lower()}，关联材料待核。",
                         ['请核对精讲、序列、缩略图及成图来源。'], [path], state='待核')
        card.setdefault('claims', [_identity(drill, path)])
        rows.append(('drill', uid, '已映射', sum(map(len, refs[uid].values())),
                     f'{len(seqs)} 份录制，{len(pics)} 张图，{len(localized[uid][1])} 份译本'))
        yield card


def _theory(root):
    catalog = f'{THEORY}/TheoryCatalog.swift'
    source = _file(root, catalog).read_text()
    home = _file(root, HOME).read_text()
    main = _file(root, MAIN).read_text().split('private func theoryDestination(', 1)[1]
    contract = f'{R}/Theory/contracts'
    vendor = _json(root, contract + '/theorem-tags.json')
    tags = {r['id']: r for r in vendor['theorems']}
    group = dict(re.findall(r'case (\w+) = "([^"]+)"', source))
    cases = re.findall(r'case \.(\w+):\s*(Theory\w+View)\(\)', main)
    destinations = dict(cases)
    pages = re.findall(r'\.init\(\s*id: \.(\w+),\s*title: "([^"]+)",\s*subtitle: "([^"]+)",'
                       r'\s*cardSubtitle: "[^"]+",\s*group: \.(\w+),\s*isPublished: (true|false)', source)
    listed = [row[0] for row in pages]
    visible = [name for block in re.findall(r'theoryEntries\(for: \[([^\]]+)\]', home)
               for name in re.findall(r'\.(\w+)', block)]
    _check(pages and Counter(listed) == Counter(visible) == Counter(k for k, _ in cases)
           and len(destinations) == len(listed), '目录、练习入口和路由不一致')
    _check({i.upper() for i in listed if i.startswith('t')} == set(tags), '旧标签与目录有差异')
    for key, title, brief, family, status in pages:
        view = destinations[key]
        body = f'{THEORY}/{view}.swift'
        swift = _file(root, body).read_text()
        _check(f'struct {view}: View' in swift and 'var body:' in swift, '理论正文缺失 ' + key)
        related, names = [], [key, view, f'theoryPage(.{key})']
        inputs = [catalog, body, f'{THEORY}/TheoryIndexView.swift', HOME, MAIN,
                  f'{R}/Theory/README.md', 'project.yml#L183-L186']
        if key == 'quickRef':
            related = ['theory.' + target for target in re.findall(r'page: \.(\w+),', swift)]
            _check(set(related) == {'theory.' + k for k in listed if k != key}, '速查链接缺失')
        elif key == 'flow':
            inputs.append(contract + '/run-out-flow.json')
            _check(_json(root, inputs[-1])['total_steps'] > 0, '流程契约缺失')
        else:
            inputs.append(contract + '/theorem-tags.json')
            names.append(tags[key.upper()]['name_en'])
        yield _card('theory.' + key, title, f'练习 → {group[family]}。{brief}',
                    [f'目录标记 isPublished={status}。AngleHomeView 传入 .theoryPage(.{key})，'
                     f'MainTabView.theoryDestination 定位到 {view}。正文以对应 SwiftUI 视图为准。',
                     'Theory/contracts 是历史资料快照，不能直接替代现行目录与正文。'
                     '这里只核静态入口、路由及文件，未验设备显示或理论准确性。'],
                    inputs, names, related, '已核' if status == 'true' else '待核')


def audit(root: Path):
    """Return legacy cards, mechanical evidence and explicit coverage gaps."""
    root = Path(root).resolve()
    cards, rows, issues = [], [], []
    for group, collect in [('content.training', _training(root, rows, issues)),
                           ('content.theory', _theory(root))]:
        try:
            batch = list(collect)
            _check(batch, '未获取资料')
            cards.extend(batch)
            if group == 'content.theory':
                rows.extend(('theory', c['id'], '已映射', len(c['related']), c['title']) for c in batch)
        except FAILURES as exc:
            issues.append((group, CONTRACT, '采集异常 ' + type(exc).__name__))
            if group == 'content.training':
                rows.clear()
    cards.extend(_banks(root, rows, issues))
    valid = {card['id'] for card in cards}
    for card in cards:
        for key in sorted(set(card['related']) - valid):
            issues.append((card['id'], key, '缺失关联对象'))
            card['related'].remove(key)
    pending = defaultdict(list)
    for uid, path, problem in issues:
        pending[uid].append(f'{problem}。{path}')
    for card in cards:
        if card['id'] in pending:
            if card['state'] != '冲突':
                card['state'] = '待核'
            card['summary'] += ' 部分资料待核，反查不完整。'
            card['body'] += '\n\n' + '\n'.join(pending[card['id']])
    rows = [(kind, key, '待核' if key in pending else status, value, note)
            for kind, key, status, value, note in rows]
    kinds = Counter(x[0] for x in rows)
    cards.append(_card('content.coverage', '课程、计划、理论与题库的采集范围',
                       f"已读取 {kinds['drill']} 门课程、{kinds['plan']} 份计划、"
                       f"{kinds['theory']} 篇理论和 {kinds['bank']} 组题库。"
                       + (f'发现 {len(issues)} 项缺口，反查不完整。' if issues else '仅核工作区静态材料。'),
                       ['该统计描述原件及读取路径，不评判教学、解题、实际包或线上状态。'
                        '退役课程、试录、预览与视频单列或排除。', *[' · '.join(r) for r in issues[:24]],
                        '其他缺口请查完整采集记录。' if len(issues) > 24 else ''],
                       [CONTRACT, 'project.yml', f'{R}/Drills/index.json', f'{R}/Plans/index.json'],
                       ['课程覆盖率', '题库覆盖率', '译本待核'], state='待核' if issues else '已核'))
    coverage = cards[-1]
    coverage['claims'] = [
        _claim('catalog', f"课程 {kinds['drill']} 门，计划 {kinds['plan']} 份。",
               [f'{R}/Drills/index.json', f'{R}/Plans/index.json'], '已解析的目录和对应原件'),
        _claim('theory', f"理论 {kinds['theory']} 篇。",
               [f'{THEORY}/TheoryCatalog.swift', HOME, MAIN], '已映射的静态正文和路由'),
        _claim('banks', f"题库 {kinds['bank']} 组。",
               _unique(c['sources'][0] for c in cards if c['id'].startswith('bank.')) or [CONTRACT],
               '各类题库读取成功的分组数', exceptions=['不包含出题验证或答题判定。'])]
    if issues:
        coverage['claims'].append(_claim('gaps', coverage['summary'], [CONTRACT],
                                         '部分材料缺失，禁止断言完整', '待核'))
    return cards, rows, issues


def entries(root: Path):
    for item in audit(root)[0]:
        if not item.get('claims'):
            is_bank=item['id'].startswith('bank.')
            item['claims']=[_claim('catalog',item['summary'],item['sources'],
                    '逐份解析题库并核静态加载位置' if is_bank else '静态资料与入口登记',
                    '原件' if is_bank else '索引',['不据此认定教学正确性、版本发布或试录生效。'])]
        yield item

def _check_ids(records):
    _check(records and len(records) == len({r['id'] for r in records}), 'ID 缺失、重复或库存为空')
    return len(records)


def _grid(root, masks):
    path = f'{R}/training-grid-bank.json'
    meta = f'{R}/training-grid-bank-manifest.json'
    manifest = _json(root, meta)
    raw = _file(root, path).read_bytes()
    _check(_sha(raw) == manifest['contentSHA256'], '网格指纹不符')
    payload = json.loads(raw)
    combos = payload['combinationTable']
    _check(manifest['schema'] == payload['schema'] == 'layout-bank-grid-v2-combination-ids'
           and len(payload['distanceSamples']) == 11 and _check_ids(combos) == 270
           and manifest['qualification'] == {'corner': 'geometry-candidate', 'middle': 'center-direct-five-v4'},
           '网格清单、组合或条件不符')
    totals = Counter()
    for t in payload['targets']:
        target = t['inventoryTargetIndex']
        _check(target not in masks and target >= 0 and len(t['masks']) == 171
               and all(0 <= m < 1 << 11 for m in t['masks']), '网格掩码异常')
        masks[target] = t['masks']
        codes = t['combinationIndices']
        pocket = int(t['pocket'] >= 4)
        _check(0 <= t['pocket'] <= 5 and sum(bin(m).count('1') for m in t['masks']) == len(codes)
               and all(0 <= n < len(combos) and combos[n]['pocketType'] == pocket for n in codes),
               '掩码与组合不匹配')
        totals['middle' if pocket else 'corner'] += len(codes)
    _check(totals == payload['counts'] == manifest['counts'] and masks, '网格与清单计数不符')
    return sum(totals.values()), [path, meta], (
        f"共 {len(masks)} 个目标配置，角袋 {totals['corner']}、中袋 {totals['middle']}。"
        '角袋是几何候选，中袋经过中杆直进筛选。generationAngle 用于分档，'
        '实际题目角度按有效入袋点重算，对应 angle 与 actualAngle。不能由库存推断真实命中率。')


def _check_grid_id(uid, masks):
    version, target, i, bit = uid.split(':')
    i, bit = int(i), int(bit)
    _check(version == 'grid-v3' and 0 <= i < 171 and 0 <= bit < 11 and masks[int(target)][i] & (1 << bit),
           '分片引用了不存在的网格球形')


def _sharded(root, family, masks):
    base = f'{R}/{family}BallBank'
    manifest = base + ('/manifest.json' if family == 'Three' else '/index.json')
    meta = _json(root, manifest)
    files = [manifest]
    counts = Counter()
    expected = {}
    grid_rows = {}
    if family != 'Three':
        _check_ids(meta['layouts'])
        expected = {(item['shard'], item['line']): item['id'] for item in meta['layouts']}
        schema = 'two-ball-consumer-parameters-v1' if family == 'Two' else 'k-ball-parameters-v1'
        _check(len(expected) == len(meta['layouts']) and meta['schema'] == schema, '索引行号或格式异常')
    else:
        _check(meta['version'] == 1, '三球清单版本异常')
    seen = set()
    for shard in meta['shards']:
        name = shard['file'] if family == 'Three' else shard['name'] + '.jsonl.gz'
        _check(re.fullmatch(r'(?:bank-[0-9]+\.json|[0-9]+\.jsonl)\.gz', name), '分片名称异常')
        path = base + '/' + name
        raw = _file(root, path).read_bytes()
        files.append(path)
        _check(_sha(raw) == shard['sha256'] and len(raw) == shard.get('bytes', len(raw)),
               '分片摘要不符 ' + name)
        inflated = gzip.decompress(raw)
        if family == 'Three':
            data = json.loads(inflated)
            _check(_check_ids(data) == shard['count'], '三球分片计数不符')
            for obj in data:
                board = obj['board']
                _check_grid_id(board['id'], masks)
                group = grid_rows.setdefault(board['id'], dict(target=board['object'], pocket=board['pocket'], rows=[]))
                _check((group['target'], group['pocket']) == (board['object'], board['pocket']), '三球网格条件不一致')
                group['rows'].append(len(seen))
                seen.add(obj['id'])
            counts['questions'] += len(data)
            continue
        lines = inflated.splitlines()
        _check(lines and len(lines) == shard.get('rows', len(lines)), '分片行数不符')
        for i, line in enumerate(lines):
            row = json.loads(line)
            _check(row['id'] == expected.pop((shard['name'], i)), '索引与分片行不符')
            _check_grid_id(row['id'], masks)
            counts['layouts'] += 1
            questions = row['questions']
            counts['questions'] += _check_ids(questions)
            if family == 'K':
                routes = {q['route'] for q in questions}
                _check(len(routes) == len(questions), 'K 球路线重复')
            else:
                routes = {r['id'] for r in row['routes']}
                _check(len(routes) == len(row['routes']) and row['board']['id'] == row['id'], '路线或球形不匹配')
                for q in questions:
                    counts['recommendations'] += len(q['refs'])
                    refs = [q['refs'], q.get('trajectoryRefs', q['refs']),
                            *q.get('trajectoryRefsByAxes', {}).values()]
                    for options in refs:
                        _check(1 <= len(options) <= 5 and len(options) == len(q['refs'])
                               and all(ref in routes and 0 <= p < 6 for ref, p in options), '两球路线引用异常')
            counts['routes'] += len(routes)
    if family == 'Three':
        path = base + '/selection-index.json.gz'
        index = json.loads(gzip.decompress(_file(root, path).read_bytes()))
        _check(index['version'] == 1 and index['manifestSHA256'] == _sha(_file(root, manifest).read_bytes())
               and index['groups'] == [dict(id=k, **v) for k, v in grid_rows.items()], '三球抽题索引与分片不符')
        files.append(path)
    actual = sorted(p.relative_to(root).as_posix() for p in _file(root, base).glob('*.gz'))
    _check(actual and actual == sorted(files[1:]) and not expected, '分片遗漏或未归属')
    if family == 'Three':
        _check(counts['questions'] == meta['count'] == len(seen), '三球题目数或去重数不符')
    else:
        _check(dict(counts) == meta['counts'], '题数、路线或推荐计数与索引不符')
    desc = f"读取并核对 {len(meta['shards'])} 个压缩分片、各分片摘要及网格 ID。"
    if family == 'Three':
        desc += f'另按原始顺序核对 {len(grid_rows)} 个网格的抽题索引、目标球、袋口及清单指纹。'
    if counts['layouts']:
        desc += f"共 {counts['layouts']} 个球形，{counts['routes']} 条路线。"
    if counts['recommendations']:
        desc += f"原始 refs 有 {counts['recommendations']} 处推荐，按打点轴选择的路线另列。"
    return counts['questions'], files, desc


def _multi(root, number):
    meta = f'{R}/MultiBallBank/manifest.json'
    path = f'{R}/MultiBallBank/bank-{number}.json'
    manifest = _json(root, meta)
    record = manifest['files'][f'bank-{number:02}.json.gz']
    raw = _file(root, path).read_bytes()
    _check(_sha(raw) == record['consumerSHA256'] and len(raw) == record['bytes'], '多球消费文件摘要异常')
    entry = json.loads(raw)
    _check(entry['version'] == 1 and entry['count'] == number and entry['threshold'] == 1.2
           and _check_ids(entry['boards']) == record['count']
           and all(len(x['balls']) == number for x in entry['boards']), '多球球数或文件计数异常')
    return record['count'], [path, meta], (
        f'实际加载 bank-{number}.json。原始清单键按两位编号和 .gz 命名，消费层对照 consumerSHA256。'
        '追分按所选球数取库，中八残局以 15 球库存为来源。球形数不能解释为训练局数。')


def _spatial(root, mode, judge):
    path = f'{R}/SpatialQuizBank/{mode}.json.gz'
    meta = f'{R}/SpatialQuizBank/{mode}-manifest.json'
    manifest = _json(root, meta)
    verify = manifest['verification']
    raw = _file(root, path).read_bytes()
    _check(manifest['mode'] == mode and manifest['file'] == Path(path).name and _sha(raw) == manifest['sha256']
           and manifest['physics'] == 'spatialPractice' and manifest['version'] == 1
           and f'''let version = "{manifest['judgement']}"''' in _file(root, judge).read_text(), '空间题库版本异常')
    questions = json.loads(gzip.decompress(raw))
    _check(_check_ids(questions) == manifest['count'] == verify['passed']
           and verify['planned'] == verify['completed'] == sum(verify[x] for x in ('passed', 'failed', 'unconfirmed'))
           and all(q['mode'] == mode and q['runIdentity'] == manifest['runIdentity'] for q in questions),
           '空间题库模式、来源或数量异常')
    return len(questions), [path, meta], (
        f"题包模式 {mode}，采用清单现行判定版本 {manifest['judgement']}。"
        '检查当前包摘要和验证计数。历史准入记录及生成候选不能充当当前包。')


def _single(root, kind, loader):
    path = f'{R}/{kind}-practice-bank.json'
    raw = _file(root, path).read_bytes()
    _check(f'let fingerprint = "{_sha(raw)}"' in _file(root, loader).read_text(), '题库摘要与读取器不符')
    bank = json.loads(raw)
    _check(bank['version'] == 1, '题库版本不符')
    return _check_ids(bank['questions']), [path], (
        '以当前读取器登记的题库摘要核对并按题目 ID 去重。'
        + ('翻袋以目标球库序与指定袋为判定对象。' if kind == 'bank' else '解球以母球碰库和首次碰球事件为判定对象。'))


def _defense(root, mode, loader):
    path = f'{R}/defense-' + ('free-bank.json.gz' if mode == 'free' else 'trajectories.bank')
    raw = _file(root, path).read_bytes()
    _check(_sha(raw) in _file(root, loader).read_text(), '防守题库摘要与读取器不符')
    if mode == 'free':
        return _check_ids(json.loads(gzip.decompress(raw))), [path], '自由防守读取单个压缩题库并核对标识。'
    offset = 8 + int.from_bytes(raw[4:8], 'big')
    _check(raw[:4] == b'DFT2' and offset <= len(raw), '轨迹题库头部无效')
    records = json.loads(raw[8:offset])
    cursor = 0
    for entry in records:
        _check(cursor == entry['offset'] and entry['size'] > 0, '轨迹索引断裂')
        data = raw[offset+cursor:offset+cursor+entry['size']]
        record = json.loads(gzip.decompress(data))
        _check(record['id'] == entry['id'] and record['kind'] == entry['kind']
               and len(record['references']) >= 2, '轨迹索引与记录不匹配')
        cursor += entry['size']
    _check(cursor + offset == len(raw), '轨迹归档长度不符')
    return _check_ids(records), [path], '按 DFT2 索引逐题解包，核对偏移、标识、类别和参考数量。'


def _banks(root, rows, issues):
    """One failure per family. A consumer of a broken grid cannot claim complete coverage."""
    masks = {}
    core = 'CuePhys/Core/Training/'
    features = 'CuePhys/Features/'
    quiz = core + 'SpatialQuizJudgement.swift'
    specs = [
        ('grid', '训练网格', core + 'TrainingBankStore.swift', core + 'TrainingQuestionBank.swift',
         _grid, (masks,)),
        ('two', '两球走位', features + 'TwoBallPractice/TwoBallBankStore.swift',
         features + 'TwoBallPractice/TwoBallQuestionPreparer.swift', _sharded, ('Two', masks)),
        ('three', '三球走位', features + 'ThreeBallPractice/ThreeBallBank.swift',
         features + 'ThreeBallPractice/ThreeBallQuestionPreparer.swift', _sharded, ('Three', masks)),
        ('kball', 'K 球练习', features + 'KBallPractice/KBallBankStore.swift',
         features + 'KBallPractice/KBallQuestionPreparer.swift', _sharded, ('K', masks)),
    ]
    for n in (4, 5, 6, 9, 15):
        specs.append(('multi.' + str(n), f'多球走位 · {n} 球', features + 'MultiBallPractice/MultiBallBank.swift',
                      features + 'MultiBallPractice/MultiBallPracticeController.swift', _multi, (n,)))
    for mode, label in [('jump', '跳球'), ('masse', '扎杆')]:
        specs.append(('spatial.' + mode, label, features + 'SpatialQuiz/SpatialQuizBank.swift',
                      quiz, _spatial, (mode, quiz)))
    for mode, label in [('bank', '翻袋'), ('kick', '解球')]:
        base = features + mode.title() + 'Practice/'
        loader = base + mode.title() + 'QuestionPreparer.swift'
        judge = base + 'BankJudgement.swift' if mode == 'bank' else loader
        specs.append((mode, label, loader, judge, _single, (mode, loader)))
    for mode, label in [('trajectory', '轨迹'), ('free', '自由')]:
        loader = features + 'DefensePractice/DefenseQuestionPreparer.swift'
        specs.append(('defense.' + mode, '防守 · ' + label, loader,
                      features + 'DefensePractice/DefenseEffect.swift', _defense, (mode, loader)))

    collected = set()
    for key, title, loader, judge, parse, args in specs:
        uid = 'bank.' + key
        try:
            total, files, desc = parse(root, *args)
            _check(total > 0 and _file(root, loader).is_file() and _file(root, judge).is_file(),
                   '未找到库存、读取或评分依据')
            sources = [*files, loader, judge, CONTRACT + '#L342-L350']
            if key == 'grid':
                sources.extend([core + 'TrainingGridBank.swift', CONTRACT + '#L362'])
            collected.update(files)
            unit = '个球形' if parse in (_multi, _grid) else '道题'
            rows.append(('bank', uid, '已映射', total, f'{title} · {len(files)} 份资源'))
            yield _card(uid, title + '题库', f'工作区 {total} {unit}，对应 {len(files)} 份资源。',
                        [desc, f'加载位置为 {Path(loader).name}。判定或评分另查 {Path(judge).name}。'
                         '静态核对库存、标识及引用，未执行 App 解码、球形生成、物理复算或答题判分。'],
                        sources, [title, Path(loader).stem, Path(files[0]).name],
                        ['bank.grid'] if parse is _sharded else [])
        except FAILURES as exc:
            if key == 'grid':
                masks.clear()
            reason = str(exc) if type(exc) is ValueError else type(exc).__name__
            issues.append((uid, loader, '题库待核 ' + reason))
            rows.append(('bank.pending', uid, '待核', 0, title))
    paths = [p for p in _file(root, R).iterdir()
             if (p.name.endswith('Bank') or '-bank.' in p.name or p.name in
                 ('defense-trajectories.bank', 'training-grid-bank-manifest.json'))]
    for path in sorted(paths):
        _file(root, path.relative_to(root))
        for p in sorted(path.rglob('*')) if path.is_dir() else [path]:
            name = p.relative_to(root).as_posix()
            if not p.name.startswith('.') and not p.is_dir() and name not in collected:
                issues.append(('content.banks', name, '题库未采到或缺少归属'))
