"""Generate separate, offline P2 reading sheets after the M1 first reading."""
import base64
from html import escape
import json
from pathlib import Path
import re
import sys

from check_aim_terms import ROOT, FILES, ANGLE, NAMES, sha
from reader_review import STYLE, DOWNLOAD, digest

CAPTIONS = {
    'en': ['Contact', 'Ghost ball', 'Aim point'],
    'zh-Hans': ['接触点', '假想球', '瞄准点'],
    'zh-Hant': ['接觸點', '假想球', '瞄準點'],
}


def evidence(root, batch, *, source_root=ROOT):
    manifest = json.loads((root/f'manifest-{batch}.json').read_bytes())
    for source in (*FILES, ANGLE/'Views/AimingPrincipleView.swift'):
        relative = source.relative_to(ROOT)
        if sha(source_root / relative) != manifest['files'][str(relative)]['sha256']:
            raise ValueError(f'{batch} differs from source: {source_root / relative}')
    folder = root/f'review-{batch}'
    frames = json.loads((folder/'frames.json').read_bytes())
    result = {}
    for code in NAMES:
        for task in ['terms', 'practice']:
            name = f'aim-{task}-{code}.png'
            meta, = [f for f in frames if f['file'] == name]
            tree = folder/(name[:-4] + '-tree.txt')
            if sha(folder/name) != meta['sha256'] or sha(tree) != meta['treeHash']:
                raise ValueError(f'Image or accessibility tree does not match: {name}')
            # Use screen coordinates. Offscreen glossary entries must not count.
            visible = []
            for line in tree.read_text().splitlines():
                match = re.search(r"StaticText, .*?\{\{([\d.-]+), ([\d.-]+)\}, \{([\d.-]+), ([\d.-]+)\}\}.*?label: '(.*)'$", line)
                if not match:
                    continue
                x,y,w,h = map(float, match.groups()[:4])
                scale = 2 if batch == 'zddh' else 3
                if x>=0 and y>=0 and w>0 and h>0 and (x+w)*scale<=meta['width'] and (y+h)*scale<=meta['height']:
                    visible.append(match[5])
            if task == 'terms':
                if not set(CAPTIONS[code]).issubset(visible):
                    raise ValueError(f'Check diagram labels {name}: {visible}')
            else:
                for index, reading in [(1,'14.5° | d/R 0.50'), (2,'30° | d/R 1')]:
                    if (NAMES[code][index], reading) not in zip(visible,visible[1:]):
                        raise ValueError(f'Check card name and reading {name}: {visible}')
            result[name] = meta
    return dict(snapshot=manifest['snapshot_id'], frames=result)


def sheet(root, out, batch, verified, code):
    def t(en, hant):
        return en if code == 'en' else hant

    title = t('Explain these two diagrams', '請說說這兩張圖')
    intro = t('Use your own words. Tell us which labels you would use at the table and which are unclear. Download before closing. Nothing is sent.',
              '請用自己的話說明，指出平常打球時會用的說法和看不懂的標示。關閉前請先下載，內容只留在本機。')
    profile = t('Region, usual language at the table and date', '地區、平常打球時用的語言和日期')
    topics = [
        ('terms', t('The shot at 32°', '切角 32°'),
         t('Show a teammate where the two balls touch and where the cue ball’s center is at that instant. What does the red dot by the 1 ball represent? What would you call each of these three places?',
           '請指給球友看，兩顆球在哪裡相碰？這時母球中心在哪裡？1 號球旁邊的紅點代表什麼？你平常怎麼稱呼這三個位置？')),
        ('practice', t('Compare two hits', '比較兩種厚度'),
         t('For 14.5° and 30°, explain what the fraction in the name measures. What does d/R measure? A teammate says “1/4 ball.” Would you aim closer to the center of the object ball or farther away than at 30°? Why?',
           '看 14.5° 和 30° 這兩張圖，名稱裡的分數量的是什麼？d/R 又量的是什麼？如果球友說要打「1/4 顆球」，和 30° 相比，你會瞄得離目標球中心更近還是更遠？為什麼？')),
    ]
    captures = {key: verified['frames'][f'aim-{key}-{code}.png'] for key,_,_ in topics}
    proof = dict(locale=code, batch=batch, snapshot=verified['snapshot'], captures=captures, questions=topics)
    rev = digest(json.dumps(proof, sort_keys=True).encode())[:16]
    page = [f'<!doctype html><html lang="{code}"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
            f'<title>CuePhys · {title}</title><style>{STYLE}</style><body data-rev="{rev}">',
            f'<header><b>CuePhys / {rev}</b><h1>{title}</h1>{intro}<p><label>{profile}',
            '<input id="region" autocomplete="off"></label></p></header>']
    for key, heading, prompt in topics:
        data = (root/f'review-{batch}'/captures[key]['file']).read_bytes()
        if digest(data) != captures[key]['sha256']:
            raise ValueError(key)
        src = base64.b64encode(data).decode()
        page.append(f'<section><img alt="{heading}" src="data:image/png;base64,{src}"><div><h2>{heading}</h2>'
                    f'<label>{escape(prompt)}<textarea rows="7" id="{key}"></textarea></label></div></section>')
    page.append('<footer><button type="button">'+t('Download answers','下載作答內容')+'</button></footer>')
    page.append(f'<script>{DOWNLOAD}</script></body></html>')
    path = out/f'aim-{code}.html'
    path.write_text('\n'.join(page))
    proof.update(revision=rev, pageSHA256=sha(path))
    path.with_suffix('.json').write_text(json.dumps(proof, indent=2, ensure_ascii=False))


if __name__ == '__main__':
    root = ROOT/'output/i18n-20261213/wave14'
    out = Path(sys.argv[1])
    batches = {batch:evidence(root,batch) for batch in ['zddh','zddi']}
    if len({e['snapshot'] for e in batches.values()}) != 1:
        raise ValueError('Mixed build snapshots')
    out.mkdir(parents=True, exist_ok=True)
    (out/'frames.json').write_text(json.dumps(batches, ensure_ascii=False, indent=2))
    for code in ['en','zh-Hant']:
        sheet(root, out, 'zddh', batches['zddh'], code)
