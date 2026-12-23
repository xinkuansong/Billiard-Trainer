"""P2. Exercise actual Swift fractions and names on macOS, without launching an app."""
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[3]
CORE = ROOT / 'CuePhys/Core'
ANGLE = ROOT / 'CuePhys/Features/AngleTraining'
CALC = CORE / 'Scene/AngleSceneCalculator.swift'
SCENE = CORE / 'Scene/AngleSceneView.swift'
DYNAMIC = ANGLE / 'Views/AngleDynamicView.swift'
CHART = ANGLE / 'Views/ContactPointTableView.swift'
THEORY = ANGLE / 'Theory/TheoryT01View.swift'
GEOMETRY = CORE / 'Geometry/AimPointGeometry.swift'
LANGUAGE = CORE / 'Localization/CueLanguage.swift'
PILOT = CORE / 'Localization/CueLanguagePilot.json'
RULE = ROOT / '.cursor/rules/45-aiming-principles.mdc'
FILES = (CALC, SCENE, DYNAMIC, CHART, THEORY, GEOMETRY, LANGUAGE, PILOT)
NAMES = {
    'zh-Hans': ['全球', '3/4 球', '半球', '1/4 球', '极薄球'],
    'zh-Hant': ['全厚', '3/4 顆球', '半顆球', '1/4 顆球', '極薄球'],
    'en': ['Full hit', 'Three-quarter-ball hit', 'Half-ball hit', 'Quarter-ball hit', 'Extremely thin cut'],
}
SHORT = dict(NAMES, en=['Full hit', '3/4 ball', '1/2 ball', '1/4 ball', 'Very thin'])
POINTS = {
    'zh-Hans': ['F 瞄准点', 'G 假想球心', '接触点'],
    'zh-Hant': ['F 瞄準點', 'G 假想球心', '接觸點'],
    'en': ['F · Aim point', 'G · Ghost center', 'Contact point'],
}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_rule(text):
    table = text.split('## 4.')[1].split('## 5.')[0]
    rows = [[s.strip() for s in row.strip('|').split('|')]
            for row in table.splitlines() if re.match(r'^\| \d', row)]
    names = ['全球（满球）', '—', '—', '3/4 球', '半球（1/2 球）', '1/4 球', '极薄球']
    expected = []
    for angle, name in zip([0, 7.5, 10, 14.5, 30, 48.6, 90], names):
        fraction = math.sin(math.radians(angle))
        expected.append([f'{angle}°', f'{2*fraction:.2f}', f'{fraction:.0%}', f'{1-fraction:.0%}', name])
    if rows != expected:
        raise ValueError(f'Rule §4 disagrees with D1: {rows}')


def check_labels(row):
    code = row['code']
    short = SHORT[code]
    half = 'Half ball' if code == 'en' else short[2]
    prefix = {'zh-Hans': '约 ', 'zh-Hant': '約 ', 'en': '≈ '}[code]
    expected = {'names': NAMES[code], 'spoken': NAMES[code], 'compact': short,
                'points': POINTS[code], 'theory': [short[3], prefix+'48.6°', half, short[1], prefix+'14.5°']}
    for key, value in expected.items():
        if row[key] != value:
            raise ValueError(f'{code} {key}: {row[key]} != {value}')


def extract(path, start, end):
    src = path.read_text()
    if src.count(start) != 1:
        raise ValueError(f'Ambiguous Swift fragment: {start}')
    a = src.index(start)
    return src[a:src.index(end, a)]


def probe():
    # Only pure methods. The iOS scene renderer and SwiftUI are not part of this probe.
    source = '\n'.join([
        'import Foundation', 'enum AngleSceneCalculator {',
        extract(CALC, '    static let ballRadius: Float', '\n'),
        extract(CALC, '    static func lateralDisplacement(', '    // MARK: - Pocket geometry'),
        extract(CALC, '    // MARK: - Ball thickness', '\n}'), '}',
        extract(SCENE, 'extension AngleSceneCalculator.NamedBallThickness {', '\n}'), '}',
        'extension CueLanguage {', extract(DYNAMIC, '    func dynamicThickness(', '    func dynamicMessage('), '}',
        'struct Chart {', extract(CHART, '    private struct AngleEntry:', '    var body:'),
        '    var entries: [[String]] { standardAngles.map { [String($0.angle), $0.commonName ?? ""] } }', '}',
        Path(__file__).with_name('aim_terms.swift').read_text(),
    ])
    with tempfile.TemporaryDirectory() as tmp:
        main = Path(tmp) / 'main.swift'
        main.write_text(source)
        exe = main.with_name('probe')
        shutil.copy2(PILOT, tmp)
        subprocess.run(['xcrun','swiftc','-DDEBUG','-swift-version','5', LANGUAGE, GEOMETRY, main, '-o', exe],
                       check=True)
        run = subprocess.run([exe], check=True, capture_output=True, text=True)
        if run.stderr:
            raise ValueError(run.stderr)
        return json.loads(run.stdout)


def verify(result):
    if [r['code'] for r in result['languages']] != list(NAMES):
        raise ValueError('missing or duplicate language')
    for row in result['languages']:
        check_labels(row)
    expected = {0:'全球', 14.5:'3/4 球', 30:'半球', 90:'极薄球'}
    chart = [(a, expected.get(a, '')) for a in sorted([*range(0,91,5),14.5])]
    if [(float(a), n) for a,n in result['chart']] != chart:
        raise ValueError('chart angles or names changed')
    theory = re.sub(r'\s+', '', THEORY.read_text())
    for name, angle in [('Quarter','language.text(.theoryT01CutQuarter)'), ('Half','"30°"'),
                        ('ThreeQuarters','language.text(.theoryT01CutThreeQuarters)')]:
        if theory.count(f'.init(language.text(.theoryT01{name}),[{angle},') != 1:
            raise ValueError(f'Check T01 cut column for {name}')
    if result['legacy'] != ['—','—']:
        raise ValueError('legacy 7.5°/10° aliases')
    expected = [[1,0,0],[.75,14.5,.5],[.5,30,1],[.25,48.6,1.5],[0,90,2]]
    if result['fractions'] != expected or result['lookups'] != NAMES['zh-Hans']:
        raise ValueError('wrong overlap, angle, d/R or reverse lookup')
    if result['cases'] != 183*2*3 or result['maxError'] > 1e-10:
        raise ValueError('geometry mismatch or missing orientation')


if __name__ == '__main__':
    check_rule(RULE.read_text())
    result = probe()
    verify(result)
    result['sha256'] = {str(f.relative_to(ROOT)): sha(f) for f in (*FILES, RULE)}
    print(json.dumps(result, ensure_ascii=False, indent=2))
