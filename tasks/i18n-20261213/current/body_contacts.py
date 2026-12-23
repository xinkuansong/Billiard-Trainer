"""Audit explicit object-ball numbers in shot prose, keyed by board, step and field.

The first contact comes from the recorded sequence, never the first numeral in
a sentence. A changed sequence requires review even if it is just a pronoun.
"""
from collections import Counter
import csv
from hashlib import sha256
import json
from pathlib import Path
import re
import sys

from check_content_map import BOARDS, check_board
from content import SOURCES, fields, tutorial_groups, unique, validate
from crossrefs import DRAFTS, TARGETS
from title_contacts import source_numbers

BASELINE = Path(__file__).with_name('body-numbers.tsv')
DIGITS = re.compile(r'\d+')
# Only supported phrases in the frozen prose. Unrecognized numeric contexts
# are reported separately so a future spelling cannot silently bypass review.
CHINESE = re.compile(r'(?:\s*、\s*\d+)*\s*[号號]')
ENGLISH = re.compile(r"\b(?:the(?: hanging)?|your|opponent['’]s)\s+(?:\d+\s+and\s+)?$", re.I)
UNIT = re.compile(r'^\s*(?:[°%]|公尺|米|m/s|mm\b|cm\b|meters?\b|degrees?\b|rails?\b|shots?\b|balls\b)', re.I)
SHOT = re.compile(r'\b(?:shots?|layout)\s+(?:\d+\s+and\s+)?$', re.I)
FIELD = re.compile(r'tutorial/([^/]+)/([^/]+_s\d+)/(?:content|items/[^/]+/(?:text|label))$')


def scan(text):
    hits, unknown = [], []
    for m in DIGITS.finditer(text):
        left, right = text[:m.start()], text[m.end():]
        if (re.search(r'\d\.$', left) or re.match(r'\.\d', right)
                or UNIT.match(right) or SHOT.search(left)
                or re.search(r'(?:第|球形)\s*$', left) and not CHINESE.match(right)):
            continue
        if (CHINESE.match(right) or ENGLISH.search(left)
                or re.match(r'[\s‑-]+ball\b', right, re.I)
                or re.search(r'\bball\s+$', left, re.I)):
            hits.append(m)
        else:
            unknown.append(m[0])
    return hits, unknown


def numbers(text):
    return tuple(int(m[0]) for m in scan(text)[0])


def classify(source, target, title):
    # An absent mention can be supplied by the title. Other numbers can
    # legitimately refer to the preceding shot, an obstacle or a starting spot.
    if any(n not in range(1, 16) for n in target):
        return 'invalid'
    if source == target:
        return 'same'
    if set(source) == set(target):
        return 'reordered' if Counter(source) == Counter(target) else 'repeated'
    if set(source) - set(target) <= set(title) and set(target) - set(source) <= set(title):
        return 'title-context'
    return 'check-context'


def collect():
    for key, (file, _) in sorted(SOURCES.items()):
        if not key.startswith('drill_'):
            continue
        raw = file.read_bytes()
        source = fields(key, raw)
        drafts = {lang: validate(key, lang, (DRAFTS/lang/(key+'.json')).read_bytes()) for lang in TARGETS}
        by_image = {}
        for path in source:
            match = FIELD.fullmatch(path)
            if match:
                by_image.setdefault(match.groups(), []).append(path)
        for token, group in tutorial_groups(key, json.loads(raw, object_pairs_hook=unique)):
            if token == 'rules':
                continue
            info = check_board(key, token, group)
            board = (BOARDS/info['file']).read_bytes()
            if sha256(board).hexdigest() != info['sha256']:
                raise ValueError('board changed during audit')
            steps = json.loads(board, object_pairs_hook=unique)['steps']
            images = [s['image'] for s in group['sections'] if s.get('image')][1:]
            contacts = [(s['analysis'].get('firstContact') or {}).get('ballKey', '') for s in steps]
            for i, (image, step) in enumerate(zip(images, steps, strict=True)):
                title = f'tutorial/{token}/{image}/title'
                if int(image.rsplit('_s', 1)[1]) != i + 1:
                    raise ValueError('step out of order: ' + image)
                ids, _ = source_numbers(source[title], step)
                for path in by_image.pop((token, image), []):
                    original = numbers(source[path])
                    for lang, texts in drafts.items():
                        hits, unknown = scan(texts[path])
                        target = tuple(int(m[0]) for m in hits)
                        yield dict(path=path, language=lang, source=original, target=target,
                                   result=classify(original, target, ids),
                                   other=scan(source[path])[1]+unknown,
                                   first=contacts[i], previous=contacts[i-1] if i else '',
                                   following=contacts[i+1] if i+1 < len(steps) else '',
                                   board=info['file'], boardSHA=info['sha256'], step=step['id'],
                                   title=source[title], localizedTitle=texts[title],
                                   original=source[path], candidate=texts[path])
        if by_image:
            raise ValueError(f'no corresponding recorded step: {by_image}')


def projection(rows):
    # Keep only numbers, without the teaching text or personal information.
    result = {}
    for row in rows:
        entry = result.setdefault(row['path'], {})
        if row['language'] in entry:
            raise ValueError('duplicate path for language: ' + row['path'])
        entry[row['language']] = ' '.join(map(str, row['target'])) or '-'
    return [(path, *(entry[t] for t in TARGETS)) for path, entry in sorted(result.items())]


def check(rows, reference=BASELINE):
    with reference.open(encoding='utf-8') as f:
        expected = list(csv.reader(f, delimiter='\t'))
    if expected[0] != ['path', *TARGETS] or len(expected) != len({r[0] for r in expected}):
        raise ValueError('invalid number reference')
    saved = {r[0]: tuple(r[1:]) for r in expected[1:]}
    actual = {r[0]: r[1:] for r in projection(rows)}
    return sorted(p for p in saved.keys() | actual.keys() if saved.get(p) != actual.get(p))


if __name__ == '__main__':
    rows = list(collect())
    out = csv.DictWriter(sys.stdout, fieldnames=list(rows[0]), delimiter='\t', lineterminator='\n')
    out.writeheader()
    out.writerows(rows)
    print(Counter((r['language'], r['result']) for r in rows), file=sys.stderr)
    changed = check(rows)
    for r in rows:
        if r['result'] == 'invalid' or r['other']:
            changed.append(r['path'])
    if changed:
        raise SystemExit('Check ball references:\n' + '\n'.join(sorted(set(changed))))
