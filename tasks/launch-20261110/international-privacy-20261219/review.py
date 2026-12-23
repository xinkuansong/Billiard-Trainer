"""Offline audit of the local review packet. Never contacts a store or a production API."""
from pathlib import Path
import csv
import json
import re
import sys
from collections import Counter

if not __debug__:
    sys.exit('请启用 Python 断言检查。')
base = Path(__file__).resolve().parent
with (base / 'markets.tsv').open() as source:
    rows = list(csv.DictReader(source, delimiter='\t'))
assert len(rows) == len({row['地区代码'] for row in rows}) == len({row['Apple 英文名称'] for row in rows}) == 175
for row in rows:
    assert row['发行决定'] in ('未确认','开放','暂缓'), row
    if row['发行决定'] == '开放':
        assert row['证据链接'] and row['证据链接'].strip() not in ('', '待补'), row
        assert row['复核人及日期'] and re.search(r'\S+.+\d{4}-\d{2}-\d{2}', row['复核人及日期']), row
        assert row['初筛进度'] == '已复核', row
print('各地区进度', Counter(r['初筛进度'] for r in rows), Counter(r['发行决定'] for r in rows))

if '--release' in sys.argv:
    # Only evaluates the proposed distribution list. A complete list is not legal approval.
    if any(r['发行决定']=='未确认' for r in rows) or not any(r['发行决定']=='开放' for r in rows):
        sys.exit('地区范围未定，不能据此清单发行。')
    print('拟开放', [r['地区代码'] for r in rows if r['发行决定']=='开放'])
    sys.exit(0)

review = Path(sys.argv[1])
metrics = json.loads((review/'evidence/metrics.json').read_text())
assert len(metrics)==24
assert {(r['path'],r['lang'],r['width']) for r in metrics} == {
    (p,l,w) for p in ('privacy','terms') for l in ('zh-CN','zh-Hant','en') for w in (320,390,768,1440)}
assert all(r['w']<=r['width'] and r['unique'] and abs(r['y'])<2 and r['id']=='#'+r['lang'] for r in metrics)
dist = review/'dist'
for kind in ('privacy','terms'):
    relative = Path(f'legal/cuephys-{kind}/index.html')
    preview=(dist/relative).read_text()
    release=(review/'dist-release'/relative).read_text()
    for marker in ['Draft for review', '審閱草案', 'legal-preview.css']:
        assert marker in preview and marker not in release
    if kind=='privacy':
        for text in ('中国大陆','中國大陸','mainland China','IP ','OpenID','180','30','14','contact@youbilliards.com'):
            assert text in preview, text
    # Portable copies keep section anchors, local cross-links and reviewed typography.
    body = re.search('<main[^>]*>.*?</main>',preview,re.S)[0]
    body = body.replace('/legal/cuephys-privacy/','privacy.html').replace('/support/','https://youbilliards.com/support/')
    css = '\n'.join((dist/f).read_text() for f in ('style.css','night.css','legal-preview.css'))
    head = preview.split('<link rel="icon"')[0]
    page = head+'<style>'+css+'</style></head><body class="law" id="top">'+body+'</body></html>'
    (review/f'{kind}.html').write_text(page)
for kind in ('privacy','terms'):
    html=(review/f'{kind}.html').read_text()
    for href in re.findall(r'href="([^"]+)"',html):
        if href.startswith(('https://','mailto:')): continue
        path,_,fragment=href.partition('#')
        assert path in ('','privacy.html'),href
        if fragment: assert f'id="{fragment}"' in ((review/path).read_text() if path else html)
print('24 review views and two offline files checked')
