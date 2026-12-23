"""Render a Wave 12 comparison from the exported XCTest attachments only."""
import argparse
from hashlib import sha256
from html import escape
import json
from pathlib import Path

LABELS = {'en': 'English', 'zh-Hant': '繁體中文', 'zh-Hans': '简体中文'}


def render(root):
    indexes = {}
    def figure(snapshot, name, label):
        base = root / ('review-' + snapshot)
        if snapshot not in indexes:
            indexes[snapshot] = {item['file']: item for item in json.loads((base / 'frames.json').read_bytes())}
        item = indexes[snapshot][name + '.png']
        image = base / item['file']
        tree = base / (name + '-tree.txt')
        for path, key in [(image, 'sha256'), (tree, 'treeHash')]:
            if sha256(path.read_bytes()).hexdigest() != item[key]:
                raise ValueError(path)
        src, ax = image.relative_to(root), tree.relative_to(root)
        alt = escape(label)
        return (f'<figure><figcaption>{alt} <a href="{ax}">控件树</a></figcaption>'
                f'<a href="{src}"><img src="{src}" alt="{alt}" width="{item["width"]}" '
                f'height="{item["height"]}" loading="lazy"></a></figure>')

    sections = []
    def section(key, title, note, groups):
        rows = []
        for lang, items in groups.items():
            frames = ''.join(figure(*entry) for entry in items)
            rows.append(f'<div class="grid" data-lang="{lang}">{frames}</div>')
        sections.append((key, title, f'<h2 id="{key}">{title}</h2><p>{note}</p>' + ''.join(rows)))

    for page, title in [(5, '第六页 · 计划与记录'), (0, '第一页 · 瞄准'), (1, '第二页 · 分离角')]:
        section('intro'+str(page+1), title,
                'SE 3 · iOS 17.0。默认字号下，图注在首屏从 4.3 pt 增至 48 pt。原图内简体字仍保留。', {
            lang: [('b', f'language-tour-{page}-{lang}', label+' · 调整前'),
                   ('d', f'language-tour-{page}-{lang}', label+' · 调整后'),
                   ('d', f'language-caption-{page}-{lang}', label+' · 滚动后')]
            for lang,label in LABELS.items() if lang != 'zh-Hans'
        })
    section('menu', '个人菜单与同步', '17 Pro · iOS 26.2。核对弹窗后的月概览和菜单。昵称由测试账号提供，未执行真实同步。', {
        lang: [('a', 'language-sync-'+lang, label+' · 调整前'),
               ('c', 'language-sync-'+lang, label+' · 调整后'),
               ('c', 'language-menu-account-top-'+lang, label+' · 已登录菜单')]
        for lang,label in LABELS.items() if lang != 'zh-Hans'
    })
    section('old', '旧九球偏好', '17 Pro · iOS 26.2。对照原值的独立显示行。保留旧偏好，未自动选中追分。', {
        lang: [('a', 'language-profile-'+lang, label+' · 调整前'),
               ('c', 'language-legacy-sport-'+lang, label+' · 调整后')]
        for lang,label in LABELS.items() if lang != 'zh-Hans'
    })
    section('draft', '从个人菜单返回训练', 'SE 3 · iOS 17.0。核对第一杆 2/15 和输入的心得。暂停后切换语言，未结束进程。', {
        'all': [('d', 'lesson-draft-'+code, label)
                for code,label in [('before','切换前'),('zh-Hant','繁體中文'),('en','English'),('system','跟随系统')]]
    })
    nav = ''.join(f'<a href="#{key}">{label}</a>' for key,label,_ in sections)
    body = ''.join(html for _,_,html in sections)
    return '''<!doctype html><html lang="zh-Hans"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>CuePhys · 第十二轮实拍对照</title>
<style>
body{max-width:1440px;margin:auto;padding:2% 4% 6%;font:16px/1.55 system-ui;color:#152b22;background:#f4f6f5}
h1{font-size:clamp(23px,3vw,34px)}h2{margin:1.8em 0 0;font-size:1.3rem;scroll-margin:1em}
a{color:#11653c;text-underline-offset:3px}nav,figcaption{display:flex;flex-wrap:wrap;gap:8px 18px}
nav{margin:1em 0}select{font:inherit;padding:.25em .55em}p{max-width:65em;color:#456056}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(267px,100%),1fr));gap:16px;margin:16px 0}
.grid[hidden]{display:none}figure{margin:0;background:white;padding:12px;border-radius:14px}
figcaption{justify-content:space-between;margin-bottom:10px}img{display:block;width:100%;max-width:415px;margin:auto;height:auto}
@media(min-width:940px){
body{padding-top:16px}h1{margin:0;font-size:28px}p{margin:6px 0 14px}nav{display:inline-flex;margin:0 0 0 24px}
h2{margin-top:22px}img{max-height:max(475px,calc(100svh - 308px));object-fit:contain}
}
</style><body><h1>CuePhys · 第十二轮实拍对照</h1>
<p>点击任一截图打开原始 PNG。来自不同批次的 iPhone 模拟器，系统语言为简体中文。最后一组为同一次训练。</p>
<label>对照语言 <select><option value="en">English</option><option value="zh-Hant">繁體中文</option>
<option value="all">显示两组</option></select></label>
<nav>''' + nav + '</nav>' + body + '''
<script>
const picker=document.querySelector('select');
function show(){
  for(const group of document.querySelectorAll('[data-lang]')){
    group.hidden=picker.value!=='all' && group.dataset.lang!=='all' && group.dataset.lang!==picker.value;
  }
}
picker.addEventListener('change',show);show();
</script></body></html>'''


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    root = parser.parse_args().root
    (root / 'comparison.html').write_text(render(root))
