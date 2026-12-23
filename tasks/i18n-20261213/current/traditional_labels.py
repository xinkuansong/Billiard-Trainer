"""Review possible simplified forms in traditional AX captures without rewriting any text."""
from argparse import ArgumentParser
import json
from pathlib import Path
import subprocess

from english_labels import HAN, render, scan


def is_traditional_frame(name):
    tokens = name.removesuffix('.png').split('-')
    return (name.endswith('.png') and 'en' not in tokens and tokens.count('zh') == 1
            and tokens[tokens.index('zh') + 1:][:1] == ['Hant'])


def character_changes(chars):
    # Isolated characters only. Do not use regional vocabulary or a glossary as a denylist.
    if not chars:
        return {}
    program = r"""
import Foundation
let input = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
for scalar in input.unicodeScalars {
    let s = String(scalar)
    guard let other = s.applyingTransform(StringTransform("Hans-Hant"), reverse: false) else {
        fatalError("Unable to check character")
    }
    if other != s { print(s, other, separator: "\t") }
}
"""
    output = subprocess.run(['swift', '-e', program], input=''.join(sorted(chars)), text=True,
                            capture_output=True, check=True).stdout
    return dict(line.split('\t', 1) for line in output.splitlines())


def collect_leads(root, transform=character_changes):
    counts, rows = scan(root, accept_frame=is_traditional_frame)
    changes = transform({ch for r in rows for ch in HAN.findall(r['fields'])})
    leads = []
    for row in rows:
        hits = {ch: changes[ch] for ch in row['fields'] if ch in changes}
        if hits:
            leads.append(dict(row, characters=hits))
            counts['线索·' + row['area']] += 1
    return counts, leads


def render_leads(counts, rows):
    return render(counts, rows, title='繁中页面简体字线索', scope=(
        '只选独立 zh-Hant 标记的截图，排除跨语言文件名。按系统简繁转换逐字筛选，保留原文。'
        '「占」「沉」等用字可能符合语境。同形字、地区词义和图片文字需另查。'))


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    root = parser.parse_args().root
    counts, rows = collect_leads(root)
    print(counts)
    (root/'traditional-labels.json').write_text(json.dumps(dict(counts=counts, rows=rows), ensure_ascii=False))
    (root/'traditional-labels.html').write_text(render_leads(counts, rows))
