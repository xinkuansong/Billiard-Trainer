"""Bind the three authored captions to independently reconstructed direct shots."""
import csv
from hashlib import sha256
import json
from pathlib import Path
import sys

from check_content_map import BOARDS, check_board
from check_cut_pairs import geometry
from content import SOURCES, fields, tutorial_groups, unique, validate
from crossrefs import DRAFTS


def expected(index, angle):
    ordinal = (f'第{index}杆', f'Shot {index}', f'第 {index} 桿')
    if angle is None:
        return ordinal
    value = f'{abs(angle):.1f}°'
    return (ordinal[0]+'：瞄准角约 '+value, ordinal[1]+' · Cut angle ≈ '+value, ordinal[2]+' · 切角約 '+value)


def check(step, ordinal, captions):
    if step['shot'].get('freeAim'):
        if step['shot']['targetKey'] or step['analysis'].get('aim'):
            raise ValueError('ambiguous free aim')
        calculated = (None,None,None)
    else:
        calculated = geometry(step)
    if captions != expected(ordinal,calculated[0]):
        raise ValueError(f'unexpected captions {captions}, angle {calculated[0]}')
    return calculated


def collect():
    for key in sorted(SOURCES):
        if not key.startswith('drill_'):
            continue
        source = SOURCES[key][0].read_bytes()
        tables = [fields(key,source)]
        for lang in ['en','zh-Hant']:
            tables.append(validate(key,lang,(DRAFTS/lang/(key+'.json')).read_bytes()))
        for tok,group in tutorial_groups(key,json.loads(source,object_pairs_hook=unique)):
            if tok=='rules':
                continue
            info = check_board(key,tok,group)
            raw = (BOARDS/info['file']).read_bytes()
            if sha256(raw).hexdigest()!=info['sha256']:
                raise ValueError('board changed')
            steps = json.loads(raw,object_pairs_hook=unique)['steps']
            images = [sec['image'] for sec in group['sections'] if sec.get('image')][1:]
            for n,(step,img) in enumerate(zip(steps,images,strict=True),1):
                if not img.endswith(f'_s{n:02}'):
                    raise ValueError(img)
                path = f'tutorial/{tok}/{img}/caption'
                captions = tuple(table[path] for table in tables)
                try:
                    values = check(step,n,captions)
                except (ValueError,KeyError) as e:
                    raise ValueError(f'{img}: {e}') from e
                yield (img,info['sha256'],*values,*captions)


if __name__ == '__main__':
    rows = list(collect())
    with Path(sys.argv[1]).open('w',newline='') as file:
        out = csv.writer(file,delimiter='\t')
        out.writerow(['image','boardSHA','signedCut','ghostErrorMeters','cutErrorDegrees','zh-Hans','en','zh-Hant'])
        out.writerows(rows)
    direct = [r for r in rows if r[2] is not None]
    print(len(rows),len(direct),len(rows)-len(direct),max(r[3] for r in direct),max(r[4] for r in direct))
