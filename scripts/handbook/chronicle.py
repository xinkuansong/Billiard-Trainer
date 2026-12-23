"""Offline DR/FL finding aid. A dated mention does not establish current policy."""
from collections import Counter, defaultdict
from hashlib import sha256
from pathlib import Path
import re


SOURCES = {
    "docs/00-讨论记录.md": "讨论记录",
    "tasks/IMPLEMENTATION-LOG.md": "实施日志",
    "tasks/FAILURE-LOG.md": "失败日志",
    "tasks/UI-IMPLEMENTATION-SPEC.md": "界面实施规范",
}
NUMBER = re.compile(r"(?<![A-Za-z0-9_])(?:DR|FL)-[0-9]{3,6}(?![0-9])")
HEADING = re.compile(r"^#{1,6}\s+(.+)")
TASK = re.compile(r"^-\s*\*\*任务\*\*[：:]\s*(.+)")
ARCHIVED = re.compile(r"(?:[\w-]*PROGRESS|00-讨论记录|(?:FAILURE|IMPLEMENTATION)-LOG|UI-IMPLEMENTATION-SPEC)"
                      r"[\w.-]*\.md", re.I)
# A packet may include the raw source line. Withhold both entry and locator if unsafe.
RESTRICTED = re.compile(
    r"FAKE_PRIVATE_|PRIVATE KEY-----|/(?:Users|home|private|Volumes)/|(?:https?|file|javascript):|"
    r"\b(?:Bearer|Basic)\s+\S{12,}|[\w.+-]+@[\w.-]+\.\w+|(?<!\d)1[3-9]\d{9}(?!\d)|"
    r"\b(?:\d{1,3}\.){3}\d{1,3}\b|\b[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}\b|"
    r"\b(?:[a-f0-9]{32,}|gh[pousr]_\w{20,}|github_pat_\w+|AKIA[A-Z0-9]{16}|sk_live_\w+)\b|"
    r"(?:api[_-]?key|password|token|secret|密钥|密码|订单号|设备标识)"
    r"[\x22']?\s*[:=：]\s*\S|\.p12\b|<\s*/?\s*[a-zA-Z]|[\x00-\x08\x0b-\x1f]", re.I)


def sources(root):
    """Only named ledgers and their local archives, never arbitrary task files."""
    root = Path(root).absolute()
    if root.is_symlink():
        raise ValueError("unsafe history root")
    root = root.resolve()
    for name, label in SOURCES.items():
        p = root / name
        if p.resolve() != p:
            raise ValueError("unsafe history path")
        yield p, name, label
    for base in ("tasks", "docs"):
        folder = root / base / "archive"
        if folder.resolve() != folder:
            raise ValueError("unsafe history archive")
        if not folder.is_dir():
            continue
        for p in sorted(folder.glob("*.md")):
            if not ARCHIVED.fullmatch(p.name):
                continue
            if p.resolve() != p:
                raise ValueError("unsafe history file")
            yield p, p.relative_to(root).as_posix(), "历史归档"


def _label(line, archived):
    heading = HEADING.match(line)
    if heading:
        return "标题", heading[1]
    text = re.sub(r"^(?:>\s*)?(?:[-+]\s+)?(?:\*\*)?", "", line)
    if text.startswith("<!--") or text.startswith("Changelog "):
        return "变更记载", re.sub(r"^(?:<!--\s*)?(?:Changelog\s*)?", "", text).removesuffix("-->").strip()
    if NUMBER.match(text):
        return "编号补记", re.split(r"\*\*|[：:。]", text, maxsplit=1)[0]
    if archived:
        # A progress note may cite an unrelated decision in its body.
        title = re.split(r"\*\*|[：:。]", text, maxsplit=1)[0]
        if NUMBER.search(title):
            return "归档题名", title
        return "归档提及", "正文出现编号，关系待核"
    return None, None


def scan(root, gaps=None):
    """Emit each numbered occurrence with its own evidence, including repeated notes."""
    if gaps is None:
        gaps = []
    for path, name, label in sources(root):
        if not path.is_file():
            gaps.append((name, 0, "原件缺失"))
            continue
        lines = path.read_text(encoding="utf-8").splitlines()
        fence = ""
        for n, raw in enumerate(lines, 1):
            line = raw.strip()
            if fence:
                if re.fullmatch(re.escape(fence[0]) + "{%d,}" % len(fence), line):
                    fence = ""
                continue
            marker = re.match(r"^(`{3,}|~{3,})", line)
            if marker:
                fence = marker[1]
                continue
            if not NUMBER.search(line):
                continue
            kind, title = _label(line, label == "历史归档")
            if not kind:
                continue
            if RESTRICTED.search(raw):
                gaps.append((name, n, "受限行"))
                continue
            codes = tuple(dict.fromkeys(NUMBER.findall(title if kind in ("标题", "编号补记") else line)))
            if not codes:
                continue
            ref = f"{name}#L{n}"
            if NUMBER.fullmatch(title) and kind == "标题" and n < len(lines):
                task = TASK.match(lines[n])
                if task and not RESTRICTED.search(lines[n]):
                    title += " · " + task[1]
                    ref += f"-L{n+1}"
                else:
                    gaps.append((name, n, "仅编号，无可用题名"))
            if kind == "变更记载":
                title = re.split(r"[。；]", title, maxsplit=1)[0]
            title = " ".join(title.replace("**", "").replace("`", "").split())
            if len(title) > 132:
                title = title[:131] + "…"
            yield (codes, label, kind, title, ref)


def entries(root):
    groups = defaultdict(list)
    for row in scan(root):
        primary = row[0][0]
        # Fixed tens prevent a newly prepended DR-508 shifting all earlier cards.
        start = (int(primary[3:]) - 1) // 10 * 10 + 1
        groups[primary[:2], start].append(row)
    for (prefix, start), rows in sorted(groups.items()):
        category, volume = ("决定与实施", "V01") if prefix == "DR" else ("失败与复验", "V11")
        rows.sort(key=lambda row: int(row[0][0][3:]))
        for offset in range(0, len(rows), 10):
            page = offset // 10 + 1
            batch = rows[offset:offset+10]
            names = list(dict.fromkeys(k for codes, *_ in batch for k in codes))
            claims, seen = [], Counter()
            for codes, source, kind, title, ref in batch:
                key = codes[0] + "." + sha256((ref.split("#")[0] + title).encode()).hexdigest()[:12]
                seen[key] += 1
                value = f"{source} · {kind} · {title}"
                if kind == "归档提及" or any(code not in title for code in codes):
                    value += "（" + "、".join(codes) + "）"
                claims.append(dict(key=f"{key}.{seen[key]}", kind="索引", value=value, sources=[ref],
                                   conditions="仅供定位原件，生效范围、责任人与构建另核",
                                   exceptions=["同列编号不推定替代关系"] if len(codes) > 1 else []))
            yield dict(id=f"archive.{prefix.lower()}.{start:03d}.{page:02d}", schema=2,
                       scope="WORK", visibility="internal", volume=volume, state="待核",
                       kind="index", owner="I08", related=[], relations=[],
                       title=f"{category}历史索引 · {prefix} {start:03d}–{start+9:03d} · 第 {page} 页",
                       summary=f"本页有 {len(batch)} 处历史记录。按原件核实后继决定、适用版本及验收结果。",
                       aliases=["编号 " + code for code in names], claims=claims,
                       sources=[claim["sources"][0] for claim in claims],
                       body="\n".join(f"- {c['value']} （{c['sources'][0]}）" for c in claims))
