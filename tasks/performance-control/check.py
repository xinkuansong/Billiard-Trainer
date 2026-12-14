"""Read-only handoff and index audit. Run with Python 3 from any directory."""
from collections import Counter
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
TASKS = HERE.parent
RENDER = TASKS / 'render-sustained-20261212'
IMPL = TASKS / 'performance-audit-20261209' / 'implementation'


def review(here=HERE):
    issues = []
    docs = {str(p.relative_to(here)): p.read_text(encoding='utf-8') for p in here.rglob('*.md')}
    required = {'GOAL.md', 'README.md', 'DECISIONS.md', 'WORKFLOW.md', 'HISTORY.md', 'ipad.md', 'render.md'}
    issues.extend(f'缺少 {name}' for name in sorted(required - docs.keys()))
    history = docs.get('HISTORY.md', '')
    refs = Counter()
    for name, body in docs.items():
        for link in re.findall(r'\]\(([^)]+)\)', body):
            path, _, anchor = link.partition('#')
            if not path or '://' in path:
                continue
            target = ((here / name).parent / path).resolve()
            if not target.exists():
                issues.append(f'{name} 找不到 {link}')
            elif target.name in ('ipad.md', 'render.md') and anchor:
                if not re.search(r'^## ' + re.escape(anchor) + r'$', target.read_text(), re.M | re.I):
                    issues.append(f'{name} 交接标题缺失 {link}')
            refs[name] += 1

    received = []
    for name, prefix in [('ipad.md', 'W'), ('render.md', 'R')]:
        for title in re.findall(r'^## (.+)$', docs.get(name, ''), re.M):
            if not re.fullmatch(prefix + r'\d+-\d{2,}', title):
                issues.append(f'{name} 交接编号异常 {title}')
            else:
                received.append(title)
    for key, count in Counter(received).items():
        if count > 1:
            issues.append(f'重复交接 {key}')
    decisions = Counter(re.findall(r'^### \x60([WR]\d+-\d{2,})\x60', docs.get('DECISIONS.md', ''), re.M))
    issues.extend(f'重复主控决定 {key}' for key, n in decisions.items() if n > 1)
    resolved = set(decisions)
    issues.extend(f'待主控复核 {key}' for key in sorted(set(received) - resolved))
    issues.extend(f'缺少原交接 {key}' for key in sorted(resolved - set(received)))

    waves = sorted(IMPL.glob('DAILY-3D-WAVE[0-9]*-*.md'))
    if not waves:
        issues.append('未发现性能报告')
    issues.extend(f'未列入历史 {p.name}' for p in waves if '/'+p.name+')' not in history)
    plan = (RENDER / 'PLAN.md').read_text(encoding='utf-8').split('## 2.', 1)[0]
    numbers = re.findall(r'^(\d+)\. ', plan, re.M)
    indexed = re.findall(r'\[(\d+)\]\(\.\./render-sustained-20261212/', history)
    if Counter(numbers) != Counter(indexed) or not numbers:
        issues.append(f'渲染决策编号须核对。遗漏 {Counter(numbers)-Counter(indexed)}，多出 {Counter(indexed)-Counter(numbers)}')
    print(f'交接 {len(received)}，主控已记录 {len(resolved)}，性能报告 {len(waves)}，渲染决策 {len(numbers)}，本地链接 {sum(refs.values())}')
    return issues


if __name__ == '__main__':
    pending = review()
    for message in pending:
        print(message)
    sys.exit(bool(pending))
