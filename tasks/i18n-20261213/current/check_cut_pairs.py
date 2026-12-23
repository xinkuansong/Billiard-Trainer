"""Recompute c076–078 diagram geometry and compare actual spin instructions by shot."""
import csv
from hashlib import sha256
import json
import math
from pathlib import Path
import re
import sys

from check_content_map import BOARDS, check_board
from content import ROOT, SOURCES, fields, tutorial_groups, unique, validate
from crossrefs import DRAFTS

# CuePhys/Core/Scene/AngleSceneCalculator.swift, normalizedToScene. Units are metres.
def world(point):
    return ((point['x'] - 0.5) * 2.54, (point['y'] - 0.25) * 2.54)


def geometry(step):
    balls = step['before']['onTable']
    aim = step['analysis']['aim']
    target = step['shot']['targetKey']
    if target != aim['targetBallKey'] or target != step['analysis']['firstContact']['ballKey']:
        raise ValueError('wrong object ball')
    if aim['pocket'] != step['shot']['pocket']:
        raise ValueError('pocket mismatch')
    cx,cz = world(balls['cueBall'])
    tx,tz = world(balls[target])
    pocket = aim['pocketAimPointMeters']
    px,pz = pocket['x']-tx, pocket['z']-tz
    diameter = 0.05715
    scale = diameter/math.hypot(px,pz)
    gx,gz = tx-px*scale, tz-pz*scale
    actual = aim['ghostCenterMeters']
    offset = math.hypot(gx-actual['x'],gz-actual['z'])
    if not offset < 1e-6:
        raise ValueError('ghost center')
    ux,uz = gx-cx,gz-cz
    # Positive/negative here denotes a change of side in XZ, never a tip direction.
    angle = math.degrees(math.atan2(ux*pz-uz*px,ux*px+uz*pz))
    error = abs(abs(angle)-aim['aimAngleDegrees'])
    if not error < 0.001:
        raise ValueError('cut angle')
    return angle,offset,error


def spin_words(code, shot, en, hant):
    # First instruction only. Some descriptions then compare the other side.
    left = shot['spinX'] > 0
    if not abs(shot['spinX']) > 0.01:
        raise ValueError('unclassified sidespin')
    if code == '078':
        high = shot['spinY'] > 0
        if not abs(shot['spinY']) > 0.01 or high != left:
            raise ValueError('wrong diagonal')
        expected = ('high left', '高桿左塞') if high else ('low right', '低桿右塞')
        patterns = (r'\b(?:low|high) (?:left|right)\b', r'[高低]桿[左右]塞')
    else:
        expected = ('left sidespin', '左塞') if left else ('right sidespin', '右塞')
        patterns = (r'\b(?:left|right) sidespin\b', r'[左右]塞')
    for pattern, text, term in zip(patterns,(en,hant),expected):
        match = re.search(pattern,text,re.I)
        if match is None or match[0].lower() != term:
            raise ValueError(f'check first spin instruction: expected {term} in {text}')
    return expected


def positions(code, steps, angles):
    size = 1 if code=='077' else 2
    if len(steps) != {'076':14,'077':5,'078':16}[code] or len(angles)!=len(steps):
        raise ValueError('step count')
    for i in range(0,len(steps),size):
        a = steps[i]
        if size == 1:
            if a['shot']['spinX'] >= 0:
                raise ValueError('expected right sidespin')
            continue
        b = steps[i+1]
        if (a['before']['onTable'] != b['before']['onTable'] or a['shot']['pocket'] != b['shot']['pocket']
                or abs(angles[i]-angles[i+1]) > 1e-6):
            raise ValueError('not the same setup')
        if not a['shot']['spinX'] > 0 > b['shot']['spinX']:
            raise ValueError('spin order')
        v,w = (s['shot']['velocity'] for s in (a,b))
        if not (v==w if code=='076' else v<w):
            raise ValueError('speed comparison')
    return angles[::size]


def comparison(en, hant, delta):
    # Limited to explicit comparisons in these four sequences. Exclude a comparison
    # with the other spin on the same layout, e.g. "nearly straight" in c076/02/07.
    tests = {
        'fuller': (r'\bfuller\b', r'碰得厚一點|碰厚一些|打厚一點'),
        'thinner': (r'\b(?:thinner|thinnest)\b', r'打薄一點|打薄一些|更薄|再切薄一點|最薄'),
    }
    found = set()
    for name,(english,traditional) in tests.items():
        a,b = re.search(english,en,re.I),re.search(traditional,hant)
        if a or b:
            if not a or not b or delta == 0 or (name=='fuller') != (delta>0):
                raise ValueError(f'check {name}: {en} / {hant}')
            found.add(name)
    return next(iter(found), '')


def collect():
    for code,layout,peak in [('076','manual01',5),('076','manual02',3),('077','manual01',1),('078','manual01',1)]:
        key = 'drill_c'+code
        source = SOURCES[key][0].read_bytes()
        base = fields(key,source)
        texts = []
        for lang in ['en','zh-Hant']:
            draft = (DRAFTS/lang/(key+'.json')).read_bytes()
            strings = validate(key,lang,draft)
            if code=='076':
                live = (ROOT/'CuePhys/Resources/LanguagePilot'/f'CueDrill-{key}-{lang}.json').read_bytes()
                if validate(key,lang,live) != strings:
                    raise ValueError('pilot and draft differ')
            texts.append(strings)
        groups = dict(tutorial_groups(key,json.loads(source,object_pairs_hook=unique)))
        group = groups[layout]
        info = check_board(key,layout,group)
        raw = (BOARDS/info['file']).read_bytes()
        if sha256(raw).hexdigest()!=info['sha256']:
            raise ValueError('board changed')
        steps = json.loads(raw,object_pairs_hook=unique)['steps']
        images = [sec['image'] for sec in group['sections'] if sec.get('image')][1:]
        if any(step['shot']['targetKey'] != '_8' for step in steps):
            raise ValueError('wrong object ball')
        angles = [geometry(step)[0] for step in steps]
        cuts = positions(code,steps,angles)
        overlap = [1-math.sin(math.radians(abs(angle))) for angle in cuts]
        for i in range(1,len(cuts)):
            if not (overlap[i]>overlap[i-1] if i<peak else overlap[i]<overlap[i-1]):
                raise ValueError(f'{key}/{layout}: check thicker/thinner at position {i+1}')
        swaps = [i+1 for i in range(1,len(cuts)) if cuts[i-1]*cuts[i]<0]
        if swaps != ([peak] if code=='076' else []):
            raise ValueError('cut direction change')
        for i,(image,step,angle) in enumerate(zip(images,steps,angles,strict=True)):
            if not image.endswith(f'_s{i+1:02}'):
                raise ValueError(image)
            pos = i if code=='077' else i//2
            path = f'tutorial/{layout}/{image}/'
            en,hant = (s[path+'content'] for s in texts)
            terms = spin_words(code,step['shot'],en,hant)
            # Use the authored geometric reading, never the actual compensated contact.
            value = step['analysis']['aim']['aimAngleDegrees']
            captions = [f'Shot {i+1} · Cut angle ≈ {value:.1f}°',f'第 {i+1} 桿 · 切角約 {value:.1f}°']
            if [s[path+'caption'] for s in texts] != captions:
                raise ValueError(image+' captions')
            # Compare to the preceding distinct setup, even for the second spin.
            delta = overlap[pos]-overlap[pos-1] if pos else 0
            word = comparison(en,hant,delta)
            yield dict(image=image,comparison=word,boardSHA=info['sha256'],position=pos+1,signedCut=round(angle,5),
                       overlapPercent=round(100*overlap[pos],3),change='start' if not pos else
                       ('fuller' if delta>0 else 'thinner'),spinEN=terms[0],spinHant=terms[1],
                       speed=round(step['shot']['velocity'],2),contact=step['analysis']['firstContact']['actualCutAngleDegrees'],
                       original=base[path+'content'],english=en,traditional=hant)


if __name__ == '__main__':
    records = list(collect())
    with Path(sys.argv[1]).open('w',newline='') as file:
        out = csv.DictWriter(file,fieldnames=records[0],delimiter='\t')
        out.writeheader()
        out.writerows(records)
    print(len(records),'shots')
