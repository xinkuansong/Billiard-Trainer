"""Check v1 numbered shot titles against the recorded first contact, not just the aim selection."""
from collections import Counter
import csv
from hashlib import sha256
import json
import re
import sys

from check_content_map import BOARDS, check_board
from content import SOURCES, fields, tutorial_groups, unique, validate
from crossrefs import DRAFTS, STEP, TARGETS, ball_numbers, inspect_field


def source_numbers(title, step):
    # This snapshot names the first contact first and uses 号 after every ball number.
    ids = [int(n) for n in re.findall(r'(\d+)\s*号', title)]
    if ids != ball_numbers(title) or (not ids and '母球' not in title):
        raise ValueError('unrecognized source title')
    expected = '_' + str(ids[0]) if ids else None
    contact = step['analysis'].get('firstContact')
    if (contact['ballKey'] if contact is not None else None) != expected:
        raise ValueError('recorded first contact differs from title')
    aim = step['shot']
    if aim['targetKey']:
        if aim['targetKey'] != expected:
            raise ValueError('selected target differs from title')
        kind = 'selected'
    else:
        if not aim.get('freeAim'):
            raise ValueError('neither selected target nor free aim')
        kind = 'free-contact' if expected else 'cue-only'
    return ids, kind


def verify_title(path, original, ids, value):
    # Independently compare every numeral. Future titles with any other numbers require review.
    number = int(STEP.search(path)[1])
    matches = list(re.finditer(r'\d+', value))
    if ([int(m[0]) for m in matches] != [number, *ids] or ball_numbers(value) != ids
            or not re.match(r'^(?:Shot\s+\d+\b|第\s*\d+\s*桿)', value, re.I)):
        raise ValueError('check ordinal and ball sequence')
    changes = Counter()
    for m in matches[1:]:
        other = value[:m.start()] + str(int(m[0]) % 15 + 1) + value[m.end():]
        issues = [level for level, code, *_ in inspect_field(path, original, other) if code == 'target-ball']
        if issues != ['blocked' if len(ids) == 1 else 'review']:
            raise ValueError('single-number mutation missed or misclassified')
        changes.update(issues)
    return changes


def collect():
    for key, (file, _) in sorted(SOURCES.items()):
        if not key.startswith('drill_'):
            continue
        raw = file.read_bytes()
        source = fields(key, raw)
        tables = {lang: validate(key, lang, (DRAFTS/lang/(key+'.json')).read_bytes()) for lang in TARGETS}
        for token, group in tutorial_groups(key, json.loads(raw, object_pairs_hook=unique)):
            if token == 'rules':
                continue
            info = check_board(key, token, group)
            board = (BOARDS/info['file']).read_bytes()
            if sha256(board).hexdigest() != info['sha256']:
                raise ValueError('board changed during audit')
            steps = json.loads(board, object_pairs_hook=unique)['steps']
            frames = [s['image'] for s in group['sections'] if s.get('image')][1:]
            for n, (image, step) in enumerate(zip(frames, steps, strict=True), 1):
                path = f'tutorial/{token}/{image}/title'
                if int(STEP.search(path)[1]) != n:
                    raise ValueError('image and step order differ ' + image)
                try:
                    ids, mode = source_numbers(source[path], step)
                    counts = Counter()
                    for lang, texts in tables.items():
                        counts.update(verify_title(path, source[path], ids, texts[path]))
                except (KeyError, ValueError) as e:
                    raise ValueError(f'{path}: {e}') from e
                yield [image, mode, step['id'], step['shot']['targetKey'],
                       (step['analysis'].get('firstContact') or {}).get('ballKey', ''),
                       ' '.join(map(str,ids)), source[path], *(t[path] for t in tables.values()),
                       counts['blocked'], counts['review'], info['file'], info['sha256']]


if __name__ == '__main__':
    records = list(collect())
    if len(records) != 612 or len(set(r[0] for r in records)) != 612:
        raise ValueError('expected 612 distinct shot figures')
    out = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    out.writerow(['image','mode','stepID','selected','contact','numbers','zh-Hans',*TARGETS,
                  'blocked','review','board','sha256'])
    out.writerows(records)
    print(len(records), Counter(r[1] for r in records), 'boards', len(set(r[-2] for r in records)),
          'mutations blocked', sum(r[-4] for r in records), 'review', sum(r[-3] for r in records), file=sys.stderr)
