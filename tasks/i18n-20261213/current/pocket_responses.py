"""Re-display a returned sheet against the exact current prompts. Never score or sign off."""
import argparse
from base64 import b64encode
from datetime import datetime
from hashlib import sha256
from html import escape
import json
from pathlib import Path

from content import unique
from pocket_review import MASTERS, build, encode
from reader_input import require_answer


def validate(data, proof):
    if not isinstance(data, dict) or set(data) != {'revision', 'language', 'region', 'at', 'answers'}:
        raise ValueError("Unexpected response fields")
    if (data['revision'], data['language']) != (proof['revision'], proof['language']):
        raise ValueError("Different question or content revision")
    if data['region'] not in (['US', 'other'] if data['language'] == 'en' else ['TW', 'HK', 'other']):
        raise ValueError("Region and language mismatch")
    if not isinstance(data['at'], str) or datetime.fromisoformat(data['at'].replace('Z', '+00:00')).tzinfo is None:
        raise ValueError("Missing timezone")
    answers = data['answers']
    if not isinstance(answers, list) or len(answers) != 4:
        raise ValueError("Expected four responses")
    for index, answer in enumerate(answers):
        card = proof['cards'][index % 2]
        if not isinstance(answer, dict) or set(answer) != {'drill', 'field', 'prompt', 'marks', 'reply'}:
            raise ValueError("Unexpected answer fields")
        expected = (card['drill'], 'nameZh' if index < 2 else card['key'], card['title' if index < 2 else 'shot'])
        if (answer['drill'], answer['field'], answer['prompt']) != expected:
            raise ValueError("Changed prompt or order")
        require_answer(answer['reply'], index + 1)
        if len(answer['reply'].strip()) > 2400:
            raise ValueError("Expected a verbatim reply")
        if not isinstance(answer['marks'], list):
            raise ValueError("Missing marks")
        for point in answer['marks']:
            if (not isinstance(point, list) or len(point) != 2 or
                    not all(type(x) in (int, float) and 0 <= x <= 1 for x in point)):
                raise ValueError("Invalid image position")


def render(data):
    if not isinstance(data, dict) or data.get('language') not in ('en', 'zh-Hant'):
        raise ValueError("Unknown response language")
    _, proof = build(data['language'])
    if data.get('revision') != proof['revision']:
        # Recompute the original four prompts with the frozen W11 template hash.
        # A changed source, translation, illustration or locale still fails validation.
        prior = dict(language=proof['language'], cards=proof['cards'],
                     template='5744305fbe7185ff45931fcdc175ca2e1b2d2071b781fbb11c06003ded951e4a')
        prior['revision'] = sha256(encode(prior).encode()).hexdigest()
        proof = prior
    validate(data, proof)
    result = ['''<!doctype html><html lang="zh-Hans"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'">
<title>袋口复述对照</title>
<style>body{max-width:920px;background:#f5f6ef;color:#183b32;font:16px/1.6 system-ui;margin:auto;padding:1rem}
section{display:grid;grid-template-columns:1fr 1fr;gap:1rem}article{min-width:0;padding:1rem;background:white;border-radius:1rem}
main{width:90%;max-width:290px;margin:auto;position:relative}img{width:100%;display:block}
b{position:absolute;transform:translate(-50%,-50%);background:#ffcb47;border:2px solid white;border-radius:50%;width:20px;text-align:center;line-height:20px}
p{overflow-wrap:anywhere;white-space:pre-wrap}@media(max-width:580px){section{display:block}article{margin-bottom:1rem}}</style>
<h1>袋口复述对照</h1><p>待人工核对。点位为读者在原图上的标记，文字按原样显示。没有标记时请看文字回答。</p>''',
              f'<p>{data["language"]} · {data["region"]} · {escape(data["at"])} · {proof["revision"][:12]}</p>']
    for i, card in enumerate(proof['cards']):
        image = (MASTERS / (card['drill'] + '_initial.png')).read_bytes()
        result.append('<section>')
        for j, label in [(i, '只看名称'), (i + 2, '看到第一杆说明')]:
            response = data['answers'][j]
            result.append(f'<article><small>{label}</small><h2>{escape(response["prompt"])}</h2>')
            result.append('<main><img alt="原始开局图" src="data:image/png;base64,' + b64encode(image).decode() + '">')
            for n, (x, y) in enumerate(response['marks'], 1):
                result.append(f'<b style="left:{x*100:.5f}%;top:{y*100:.5f}%">{n}</b>')
            result.append('</main><p>' + escape(response['reply']) + '</p></article>')
        result.append('</section>')
    return '\n'.join(result) + '</html>'


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('response', type=Path)
    p.add_argument('output', type=Path)
    args = p.parse_args()
    content = render(json.loads(args.response.read_bytes(), object_pairs_hook=unique))
    with args.output.open('x', encoding='utf-8') as f:
        f.write(content)
