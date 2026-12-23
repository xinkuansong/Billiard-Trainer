"""Show flagged pilot sentences alongside their original headings and Swift display readings.

Run from the project root. No review flag or packet is removed or approved.
"""
from collections import Counter
from hashlib import sha256
import json
import re
from content import ROOT, SOURCES, fields, unique, validate
from crossrefs import audit, ball_numbers, pockets, TARGETS
from directions import collect, production_mapping
from progress import PILOT, rows

DRILL = 'drill_c076'
FIRST_SIDE = re.compile(r'\b(left|right) (?:side ?spin|english)\b|([左右])塞', re.I)


def first_side(text):
    # Only this lesson's frozen instructions precede the contrast with the other stroke.
    m = FIRST_SIDE.search(text)
    if not m:
        return None
    return m[1].lower() if m[1] else {'左': 'left', '右': 'right'}[m[2]]


def check_instruction(title, body, pocket, side):
    if pockets(title) != [pocket] or ball_numbers(title) != [8]:
        raise ValueError("wrong or missing target in heading")
    if first_side(body) != side:
        raise ValueError("first stroke cue differs from Swift display")


def shots():
    cases = [c for c in collect() if c['drill'] == DRILL]
    expected = {f'{DRILL}_manual{layout:02}_s{n:02}' for layout in (1, 2) for n in range(1, 15)}
    if len(cases) != len(expected) or {c['image'] for c in cases} != expected:
        raise ValueError('review the new shot inventory')
    results = {}
    for c, (portrait, landscape) in zip(cases, production_mapping(cases), strict=True):
        name = c['image']
        left = int(name[-2:]) % 2 == 1
        tip = '左50%' if left else '右50%'
        locations = ('左中袋', '上中袋') if c['token'] == 'manual01' else ('左下角袋', '左上角袋')
        if (portrait[0], landscape[0]) != locations or portrait[3] != tip or landscape[3] != tip:
            raise ValueError('unexpected pocket or tip ' + name)
        results[name] = dict(layout=c['token'], portrait=portrait[0], landscape=landscape[0],
                             tip=tip, side='left' if left else 'right')
    return results


def registered(report):
    tables = {}
    for file in sorted(PILOT.glob('Cue*.json')):
        if not file.name.startswith(('CueDrill-', 'CuePlan-')):
            continue
        raw = file.read_bytes()
        obj = json.loads(raw, object_pairs_hook=unique)
        lang, key = obj['language'], obj['id']
        if sha256(raw).hexdigest() != report['candidateSHA256'].get(lang + '/' + key):
            raise ValueError(f'draft does not match pilot {file.name}')
        if (key, lang) in tables:
            raise ValueError(f'duplicate table {file.name}')
        tables[key, lang] = validate(key, lang, raw)
    ids = set(SOURCES)
    if tables.keys() != {(key, lang) for key in ids for lang in TARGETS}:
        raise ValueError('pilot scope changed')
    return tables


def review():
    report = audit(required={r['内容包'] for r in rows('content-queue.csv')})
    if report['blocked'] or report['deferred']:
        raise ValueError('resolve incomplete cross-references first')
    tables = registered(report)
    actual = shots()
    source = fields(DRILL, SOURCES[DRILL][0].read_bytes())
    for image, entry in actual.items():
        base = f"tutorial/{entry['layout']}/{image}/"
        for lang, texts in [('zh-Hans', source), *((lang, tables[DRILL, lang]) for lang in TARGETS)]:
            try:
                check_instruction(texts[base+'title'], texts[base+'content'], entry['portrait'], entry['side'])
            except ValueError as e:
                raise ValueError(f'{lang} {image}: {e}') from e
    details = []
    for item in report['review']:
        key, lang, path = item['identifier'], item['locale'], item['field']
        if (key, lang) not in tables:
            continue
        row = dict(item)
        if key == DRILL and path.endswith('/content'):
            image = path.split('/')[-2]
            if image in actual:
                row.update(actual[image], image=image, title=tables[key,lang][path.removesuffix('content')+'title'])
        details.append(row)
    return dict(shotCount=len(actual), titlesAndInstructions=3*len(actual), pilotFlags=len(details),
                byCode=dict(Counter(i['code'] for i in details)), evidence=details)


if __name__ == '__main__':
    print(json.dumps(review(), ensure_ascii=False, indent=2))
