"""Find Han text in archived English AX captures. A hit is a lead, never a verdict."""
from argparse import ArgumentParser
from collections import Counter, defaultdict
from hashlib import sha256
from html import escape
import json
from pathlib import Path
import re
from urllib.parse import quote

from evidence_index import fixture_label, read, results


FRAME = re.compile(r"\{\{(-?[\d.]+), (-?[\d.]+)\}, \{([\d.]+), ([\d.]+)\}\}")
HAN = re.compile(r"[\u3400-\u9fff\uf900-\ufaff\U00020000-\U000323af]")


def candidates(tree):
    window = None
    for n, line in enumerate(tree.splitlines(), 1):
        node = line.partition(',')[0].strip().lstrip('→').strip()
        box = FRAME.search(line)
        # Keyboard and overlay windows can precede or follow the main window.
        # A label containing "Window (Main)" is not a window declaration.
        if node in {'Window', 'Window (Main)'}:
            window = tuple(map(float, box.groups())) if box else None
        if not box:
            continue
        x, y, w, h = map(float, box.groups())
        fields = re.search(r"(?:label|value|placeholderValue): .+", line)
        if not fields or not HAN.search(fields[0]):
            continue
        identifier = re.search(r"identifier: '([^']*)'", line)
        area = "窗口未知"
        if window:
            left, top, width, height = window
            overlaps = min(w, h, width, height) > 0 and x+w > left and y+h > top and x < left+width and y < top+height
            area = "与窗口相交" if overlaps else "窗外或零尺寸"
        yield n, identifier[1] if identifier else "", fields[0], node, area


def navigation_contexts(tree):
    """Use the tree hierarchy, including iOS 17 buttons with no BackButton ID."""
    bars = []
    contexts = {}
    for n, line in enumerate(tree.splitlines(), 1):
        if not line.strip():
            continue
        indent = len(line) - len(line.lstrip())
        while bars and indent <= bars[-1][0]:
            bars.pop()
        node = line.partition(',')[0].strip().lstrip('→').strip()
        if node == 'NavigationBar':
            title = re.search(r"identifier: '([^']*)'", line)
            bars.append((indent, title[1] if title and title[1] else "无标题"))
        if bars:
            contexts[n] = bars[-1][1]
    return contexts


def is_english_frame(name):
    # The capture helpers put the locale before or after the scenario name.
    # A name containing two locales does not tell us which one is on screen.
    tokens = name.removesuffix('.png').split('-')
    return name.endswith('.png') and 'en' in tokens and 'zh' not in tokens


def scan(root, *, accept_frame=is_english_frame):
    selected = {}
    counts = Counter()
    for catalog in sorted(root.glob("wave*/review-*/frames.json")):
        review = catalog.parent
        if not re.fullmatch(r"wave\d+/review-[a-z]+", review.relative_to(root).as_posix()):
            continue
        frames = [f for f in read(catalog) if accept_frame(f['file'])]
        if not frames:
            continue
        # results validates the receipt against the job, the log and the result bundle.
        list(results(review))
        summary = read(review/'summary.json')
        device = summary['devicesAndConfigurations'][0]['device']
        code = review.name.removeprefix('review-')
        job = read(review.parent/f'remote-{code}'/'job.json')
        for item in frames:
            name = item['file']
            if Path(name).name != name:
                raise ValueError(name)
            image = review/name
            tree = image.with_name(image.stem+'-tree.txt')
            for file, key in [(image, 'sha256'), (tree, 'treeHash')]:
                if sha256(file.read_bytes()).hexdigest() != item[key]:
                    raise ValueError(f'Changed attachment: {file}')
            counts['pairs'] += 1
            key = name, device['modelName'], device['osVersion'], fixture_label(job)
            stamp = summary['finishTime']
            if key in selected and selected[key][0] > stamp:
                continue
            selected[key] = stamp, tree, job['spec']['snapshot_id'], summary['result']
    counts['latest'] = len(selected)
    rows = []
    for (name, model, os, variant), (_, tree, snapshot, result) in sorted(selected.items()):
        content = tree.read_text()
        if 'Element subtree:' not in content:
            counts['unreadable'] += 1
            continue
        bars = navigation_contexts(content)
        for line, identifier, fields, node, area in candidates(content):
            counts[area] += 1
            rows.append(dict(screen=name, device=model, runtime=os, snapshot=snapshot, suite=result, variant=variant,
                             tree=tree.relative_to(root).as_posix(), line=line, identifier=identifier,
                             fields=fields, node=node, area=area, navigation=bars.get(line, "")))
    return counts, rows


def render(counts, rows, *, title="英文页面中文线索", scope="收录文件名中有独立 en 标记且无 zh 标记的截图。"):
    groups = defaultdict(list)
    for r in rows:
        groups[r['area'], r['identifier'], r['fields'], r['node']].append(r)
    sections = []
    for (area, identifier, text, node), matches in sorted(groups.items(), key=lambda g: (
        g[0][0] != "与窗口相交", not g[0][1], g[0][1], g[0][2])):
        items = []
        for row in matches:
            tree = quote(row['tree'])
            image = quote(str(Path(row['tree']).with_name(row['screen'])))
            caption = escape(f"{row['device']} · {row['runtime']} · {row['screen']} · {row['snapshot'][:10]}")
            if row.get("variant"):
                caption = escape(row["variant"]) + " · " + caption
            status = "批次通过" if row["suite"] == "Passed" else "批次未通过"
            bar = row.get("navigation", "")
            context = f" · 导航栏「{escape(bar)}」" if bar else ""
            items.append(f'<li data-bar="{int(bool(bar))}"><a href="{image}">{caption}</a>　<a href="{tree}">控件树第 {row["line"]} 行</a>{context} · {status}</li>')
        sections.append(f'<details data-area="{escape(area)}" data-node="{escape(node)}">'
                        f'<summary>{escape(node)} · {escape(identifier or "无标识")} · {escape(text)}'
                        f' <small>{area} · <span>{len(matches)}</span> 处</small></summary><ul>{"".join(items)}</ul></details>')
    nodes = sorted({r['node'] for r in rows})
    options = ''.join(f'<option>{escape(node)}</option>' for node in nodes)
    return f"""<!doctype html><html lang="zh-Hans"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>{escape(title)}</title>
<style>body{{font:16px/1.6 system-ui;max-width:64rem;margin:auto;padding:1rem;color:#20332b;overflow-wrap:anywhere}}
a,small{{color:#116443}}summary{{padding:.6rem 0;cursor:pointer}}details{{border-bottom:1px solid #ccc}}
input,select{{width:100%;box-sizing:border-box;font:inherit;padding:.5rem}}li{{margin:.5rem 0}}
.filters{{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,15rem),1fr));gap:.75rem}}
label{{min-width:0}}summary{{min-height:44px;box-sizing:border-box}}</style>
<h1>{escape(title)}</h1>
<p>{escape(scope)}按文件名、机型、系统和精讲测试包，分别从 {counts['pairs']} 对图和树中选最近 {counts['latest']} 对，
其中 {counts['unreadable']} 对未返回控件树。不同截图可能来自不同版本。</p>
<p>控件坐标与窗口相交不代表文字可见或已被读出。需对照原图，区分系统标签、旧记录、用户原文、回退、调试探针与漏译。窗外项目另列。无命中也需检查图片内文字。</p>
<p>导航栏范围按控件树层级判断，含没有标识的按钮、搜索框和菜单。栏标题取自系统标识，实际显示以原图为准。</p>
<div class="filters"><label>文字、标识、截图、机型或栏标题<input type="search"></label>
<label>控件类型<select id="node"><option value="">全部类型</option>{options}</select></label>
<label>位置<select id="area"><option value="">全部位置</option><option>与窗口相交</option>
<option>窗外或零尺寸</option><option>窗口未知</option></select></label>
<label>导航栏范围<select id="bar"><option value="">全部范围</option><option value="1">导航栏内</option><option value="0">导航栏外</option></select></label></div><p id="count" role="status"></p>
{"".join(sections)}
<script>
const search=document.querySelector('input'), node=document.querySelector('#node'), area=document.querySelector('#area');
const bar=document.querySelector('#bar');
const groups=[...document.querySelectorAll('details')].map(group=>({{
 group, title:group.querySelector('summary').firstChild.textContent.toLowerCase(),
 count:group.querySelector('span'), items:[...group.querySelectorAll('li')].map(el=>[el,el.textContent.toLowerCase()])
}}));
function filter() {{
 const term=search.value.toLowerCase().trim();
 let total=0, hits=0;
 for(const {{group,title,count,items}} of groups) {{
   if((node.value && node.value!==group.dataset.node) || (area.value && area.value!==group.dataset.area)) {{
     group.hidden=true;continue;
   }}
   const whole=title.includes(term) || group.dataset.area.includes(term);
   let n=0;
   for(const [el,caption] of items) {{
     el.hidden=(bar.value!=='' && bar.value!==el.dataset.bar) || (!whole && !caption.includes(term));
     if(!el.hidden)n++;
   }}
   group.hidden=!n;
   count.textContent=n;
   if(n)total++;
   hits+=n;
 }}
 document.getElementById('count').textContent=total+' 组线索，'+hits+' 处';
}}
search.addEventListener('input',filter);
for(const selector of [node,area,bar])selector.addEventListener('change',filter);
filter();
</script></html>"""


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    args = parser.parse_args()
    counts, rows = scan(args.root)
    print(counts)
    (args.root/'english-labels.json').write_text(json.dumps(dict(counts=counts, rows=rows), ensure_ascii=False))
    (args.root/'english-labels.html').write_text(render(counts, rows))
