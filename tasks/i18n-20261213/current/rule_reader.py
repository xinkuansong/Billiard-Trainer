"""Build a private, single-language H07–H12 exercise from the native daily runout."""
import base64
import csv
from html import escape
import json
from pathlib import Path
import sys

from reader_review import DOWNLOAD, STYLE, ROOT, digest, read

HERE = Path(__file__).resolve().parent
PILOT = Path('CuePhys/Core/Localization/CueLanguagePilot.json')
KEYS = ('multiScratch', 'dailyRuleFoul', 'dailyRuleVisitOver', 'dailyRuleHand',
        'dailyRuleCueOff', 'dailyRuleHeadHand', 'dailyRuleShouldHit')


def terms(code):
    entries = read(ROOT / PILOT)[code]
    values = {}
    for file in ('daily-rules.tsv', 'multi-live.tsv'):
        with (HERE / file).open(newline='') as handle:
            for row in csv.DictReader(handle, delimiter='\t'):
                key = row['key']
                if key in KEYS:
                    if key in values or row[code] != entries[key]:
                        raise ValueError(f'Check {code} {key}')
                    values[key] = entries[key]
    if set(values) != set(KEYS):
        raise ValueError('Missing prompt')
    return values


def passed(nodes, method):
    def results(nodes):
        for node in nodes:
            if node.get('nodeType') == 'Test Case' and node['nodeIdentifier'].removesuffix('()') == method:
                yield node['result']
            yield from results(node.get('children', []))
    return list(results(nodes)) == ['Passed']


def verify_label(tree, words):
    labels = [line for line in tree.splitlines() if "identifier: 'dailyClearance.notice'" in line]
    expected = words['dailyRuleFoul'].format(reason=words['multiScratch'], turn=words['dailyRuleVisitOver'],
                                             placement=words['dailyRuleHand'])
    if len(labels) != 1 or 'StaticText,' not in labels[0] or not labels[0].endswith(f"label: '{expected}'"):
        raise ValueError('Expected a single complete ruling in the requested language')
    return expected


def evidence(root, job, code, *, source_root=ROOT):
    case = 'CueLanguageUITests/testDailyRules' + {'en': 'English', 'zh-Hant': 'Traditional'}[code]
    folder = root / f'review-{job}'
    manifest = read(root / f'manifest-{job}.json')
    receipt = read(root / f'remote-{job}/fetch-verification.json')
    if not (receipt['verified'] and receipt['evidence_available'] and
            receipt['snapshot_id'] == manifest['snapshot_id'] and receipt['job_id'].endswith(job)):
        raise ValueError('Unverified result')
    if not passed(read(folder / 'tests.json')['testNodes'], case):
        raise ValueError(case)
    for source in (PILOT, Path('CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift'),
                   Path('CuePhys/Core/Components/BTToast.swift')):
        if digest((source_root / source).read_bytes()) != manifest['files'][str(source)]['sha256']:
            raise ValueError(f'Changed source {source}')
    stem = f'language-daily-scratch-{code}-returned'
    frame, = [x for x in read(folder / 'frames.json') if x['file'] == stem + '.png']
    image = (folder / frame['file']).read_bytes()
    tree = (folder / (stem + '-tree.txt')).read_bytes()
    if digest(image) != frame['sha256'] or digest(tree) != frame['treeHash']:
        raise ValueError('Changed attachment')
    words = terms(code)
    label = verify_label(tree.decode(), words)
    return image, dict(locale=code, batch=job, snapshot=receipt['snapshot_id'], method=case,
                       frame=frame, notice=label, terms=words)


def sheet(root, out, code, *, source_root=ROOT):
    image, proof = evidence(root, 'zddt', code, source_root=source_root)
    def t(en, hant):
        return en if code == 'en' else hant
    words = proof['terms']
    title = t('What happens next?', '下一桿怎麼打？')
    intro = t('Use your own words. Answer in order. If anything is unclear, say so. Save your answers before closing. Nothing is sent.',
              '請依序用自己的話回答。看不懂的地方也請寫下來。關閉前請先下載，內容只留在本機。')
    profile = t('Region, language you use at the table and date', '地區、打球時常用的語言和日期')
    topics = [
        ('rack', t('9-ball', '9 號球'), '',
         t('Read the message on the table. What happened to which ball? What has ended? Explain where you can put the cue ball for the next shot. Which words are hard to read?',
           '請看球檯上的提示。哪顆球怎麼了？什麼結束了？下一桿能把母球擺在哪裡？哪些字看不清楚？')),
        ('off', t('Another shot', '另一桿'), words['dailyRuleCueOff'],
         t('Describe what you would have seen. How does that compare with the first shot?',
           '這一桿你會看到什麼情形？跟第一桿相比呢？')),
        ('zone', t('A different rule', '換一種規則'), words['dailyRuleHeadHand'],
         t('Point out where you would place the cue ball on a table. Describe the boundary. How does your choice compare with the first situation?',
           '請在球檯上指出可以擺母球的範圍，說明界線在哪裡。跟第一題相比，你會怎麼擺？')),
        ('first', t('Explain the call', '解釋判決'), words['dailyRuleShouldHit'].format(ball=3),
         t('What was required of the player? What, if anything, does this message tell you about pocketing the 3 ball?',
           '這一桿要求球員做到什麼？光看這句話，你能判斷 3 號球是否一定要進袋嗎？為什麼？')),
        ('usage', t('At your table', '平常打球時'), '',
         t('How would you make each call to a teammate? Which words would you change?',
           '平常你會怎麼跟球友說明這幾個判決？有哪些說法你會改？')),
    ]
    proof.update(questions=topics, profile=profile, title=title, intro=intro)
    rev = digest(json.dumps(proof, sort_keys=True).encode())[:16]
    html = [f'<!doctype html><html lang="{code}"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
            f'<title>CuePhys · {title}</title><style>{STYLE}section{{display:block}}img{{max-width:none}}'
            'blockquote{font-size:1.2rem}label{display:block}</style>',
            f'<body data-rev="{rev}"><header><b>CuePhys / {rev}</b><h1>{title}</h1>{intro}'
            f'<p><label>{profile}<input id="region" autocomplete="off"></label></p></header>']
    for i, (key, heading, quote, question) in enumerate(topics, 1):
        html.append(f'<section><h2>{i} / 5 · {heading}</h2>')
        if i == 1:
            src = base64.b64encode(image).decode()
            html.append(f'<img alt="{escape(proof["notice"], quote=True)}" src="data:image/png;base64,{src}">')
        if quote:
            html.append(f'<blockquote>{escape(quote)}</blockquote>')
        html.append(f'<label>{escape(question)}<textarea id="{key}" rows="4"></textarea></label></section>')
    html.append('<footer><button type="button">'+t('Download answers', '下載作答內容')+'</button></footer>')
    html.append(f'<script>{DOWNLOAD}</script></body></html>')
    path = out/f'rules-{code}.html'
    path.write_text('\n'.join(html))
    proof.update(revision=rev, pageSHA256=digest(path.read_bytes()))
    path.with_suffix('.json').write_text(json.dumps(proof, ensure_ascii=False, indent=2))
    print(code, rev, proof['method'])


if __name__ == '__main__':
    root, out = map(Path, sys.argv[1:])
    out.mkdir(parents=True, exist_ok=True)
    for code in ('en', 'zh-Hant'):
        sheet(root, out, code)
