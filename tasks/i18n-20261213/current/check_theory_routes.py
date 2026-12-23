"""Compare fixed theory links with their destinations and the actual Swift access policy."""
import csv
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[3] / 'CuePhys'
ANGLE = ROOT / 'Features/AngleTraining'
PAGES = ANGLE / 'Theory'
# Ordered targets. T09 separates spin at contact from aiming corrections.
LINKS = {
    't01': 'shotSimulation t02 t03 separationAngleAtlas aimingPrinciple',
    't02': 'shotSimulation t03 t01 separationAngleAtlas',
    't03': 'shotSimulation spinAndEnglish separationAngleAtlas t01 t02',
    't04': 'shotSimulation t01 t03 separationAngleAtlas',
    't05': 't08 t06 t07 t03',
    't06': 't05 t07 t08 t01',
    't07': 't08 t05 t06 t10 t04',
    't08': 't10 t06',
    't09': 'spinAndEnglish aimingCorrection cushionEnglishAtlas t03',
    't10': 't08 t07 t03 t04',
    'flow': 'quickRef t08 t05 t06 t07 t10 t03 t04 t09',
    'quickRef': 'flow',
}
PRACTICE = {
    'shotSimulation': ('PositionPlayComposerView', 'practiceHomeComposer'),
    'separationAngleAtlas': ('SeparationAngleAtlasView', 'practiceHomeSeparationChart'),
    'aimingPrinciple': ('AimingPrincipleView', 'practiceHomeAiming'),
    'aimingCorrection': ('AimingCorrectionView', 'practiceHomeCorrection'),
    'spinAndEnglish': ('SpinAndEnglishView', 'practiceHomeSpin'),
    'cushionEnglishAtlas': ('CushionEnglishAtlasView', 'practiceHomeRailChart'),
}
PREMIUM = {'separationAngleAtlas', 'cushionEnglishAtlas'}
LANGS = ('zh-Hans', 'zh-Hant', 'en')
CALL = re.compile(
    r'(PracticeCTA|LearnDocTextLink)\(\s*title: language.text\(\.(\w+)\),\s*'
    r'(destination|subtitle): language.text\(\.(\w+)\)'
    r'(?:\s*\.replacingOccurrences\(of: "{page}", with: language.text\(\.(\w+)\)\))?,\s*'
    r'route: \.(\w+)(?:\(\.(\w+)\))?\s*\)')


def destinations(home, main, views):
    if 'ProAccessGate(requiresPremium: route.requiresPremium' not in main or (
            'case .theoryPage(let pageID):\n            theoryDestination(for: pageID)' not in main):
        raise ValueError('review route authorization or theory dispatch')
    targets = {}
    for page in LINKS:
        view = 'Theory' + page[0].upper() + page[1:] + 'View'
        keys = re.findall(r'\.theoryPageChrome\(title: language.text\(\.(\w+)\)', views[view])
        if len(keys) != 1 or f'case .{page}: (.{keys[0]},' not in home or not re.search(
                rf'case \.{page}:\s*{view}\(\)', main):
            raise ValueError('article destination ' + page)
        targets[page] = view, keys[0]
    for route, (view, key) in PRACTICE.items():
        card = 'positionPlayComposer' if route == 'shotSimulation' else route
        if not re.search(rf'\.init\(route: \.{card}, [^\n]*keys: \(\.{key},', home):
            raise ValueError('practice card ' + route)
        if card != route:
            call = 'PositionPlayComposerView(cameraPolicy: .p01Replayable, onBack: closeComposer)'
            if not all(f'case .{r}:\n            {call}' in main for r in (card, route)):
                raise ValueError('composer routes')
            marker = 'return language.text(.practiceHomeComposer)'
        else:
            if not re.search(rf'case \.{route}:\s*{view}\(\)', main):
                raise ValueError('practice destination ' + route)
            marker = ('titleLabel: ' if route in PREMIUM else
                      '.navigationTitle(' if route == 'aimingPrinciple' else '.learnReadingNavigation(title: ')
            marker += 'language.text(.' + key + ')'
        if marker not in views[view]:
            raise ValueError('practice title ' + route)
        targets[route] = view, key
    return targets


def links(page, source, targets):
    matches = list(CALL.finditer(source))
    if page == 'quickRef':
        if source.count('route: .theoryPage(row.page)') != 1:
            raise ValueError('review dynamic quick reference links')
    if source.count('route:') != len(matches) + int(page == 'quickRef') or len(matches) != len(LINKS[page].split()):
        raise ValueError('incomplete links ' + page)
    for target, match in zip(LINKS[page].split(), matches):
        kind, title, field, detail, embedded, route, article = match.groups()
        expected = ('theoryPage', target) if target in LINKS else (target, None)
        if (route, article) != expected or (embedded or title) != targets[target][1]:
            raise ValueError(f'wrong link {page} -> {target}')
        if page == 't09' and target in ('spinAndEnglish', 'aimingCorrection'):
            expected_detail = 'theoryLinkSpinEffects' if target == 'spinAndEnglish' else 'theoryLinkAimEffects'
            if detail != expected_detail:
                raise ValueError(f'wrong explanation {page} -> {target}')
        if (kind == 'PracticeCTA') != bool(embedded) or bool(embedded) != (field == 'destination'):
            raise ValueError('missing destination name ' + page)
        yield page, target, title, detail, match[0]


def verify(rows, calls, targets, table):
    expected = [(lang, page, target) for lang in LANGS for page, target, *_ in calls]
    if [(r['language'], r['source'], r['target']) for r in rows] != expected:
        raise ValueError('missing, reordered or extra records')
    for index, row in enumerate(rows):
        lang, page, target = expected[index]
        _, _, title, detail, _ = calls[index % len(calls)]
        if row['premium'] != (target in PREMIUM) or row['headline'].strip() == '' or not row['detail'].strip():
            raise ValueError(f'access or label {lang} {page} {target}')
        if any(token in row[k] for token in ('{', '}', '\ufffd') for k in ('headline', 'detail', 'name')):
            raise ValueError('unresolved template ' + page)
        placement = 'detail' if title != targets[target][1] else 'headline'
        if not row['name'].strip() or row[placement].count(row['name']) != 1:
            raise ValueError(f'destination name {page} {target} {lang}')
        if lang != 'zh-Hans':
            name = table[lang][targets[target][1]]
            if (row['name'], row['headline'], row['detail']) != (
                    name, table[lang][title], table[lang][detail].replace('{page}', name)):
                raise ValueError(f'unexpected fallback {page} {target} {lang}')


def audit():
    home = (ANGLE / 'Views/AngleHomeView.swift').read_text()
    main = (ROOT / 'App/MainTabView.swift').read_text()
    catalog = (PAGES / 'TheoryCatalog.swift').read_text()
    views = {p.stem: p.read_text() for p in PAGES.glob('*View.swift')}
    for view, _ in PRACTICE.values():
        folder = ROOT / 'Features/PositionPlay' if view == 'PositionPlayComposerView' else ANGLE
        views[view] = (folder / 'Views' / (view + '.swift')).read_text()
    targets = destinations(home, main, views)
    calls = [call for page in LINKS for call in links(page, views[targets[page][0]], targets)]
    code = 'import Foundation\n' + catalog[catalog.index('enum TheoryPageID:'):catalog.index('// MARK: - Index grouping')]
    code += home[home.index('enum AngleRoute:'):home.index('// MARK: - Topic Filter Model')]
    # Only replace the view constructors. Keep their argument expressions, enum and access rules.
    code += """
struct Link { let title, text: String; let route: AngleRoute }
func LearnDocTextLink(title: String, subtitle: String, route: AngleRoute) -> Link {
    Link(title: title, text: subtitle, route: route)
}
func PracticeCTA(title: String, destination: String, route: AngleRoute) -> Link {
    Link(title: title, text: destination, route: route)
}
struct Result: Encodable {
    let language, source, target, headline, detail, name: String
    let premium: Bool
}
var results = [Result]()
for language in [CueLanguage.simplified, .traditional, .english] {
    func emit(_ page: String, _ link: Link, _ key: CueLanguage.Key) {
        let target: String
        if case .theoryPage(let id) = link.route { target = id.rawValue }
        else { target = String(describing: link.route) }
        results.append(Result(language: language.rawValue, source: page, target: target,
                              headline: link.title, detail: link.text, name: language.text(key),
                              premium: link.route.requiresPremium))
    }
"""
    for page, target, _, _, expression in calls:
        code += f'emit("{page}", {expression}, .{targets[target][1]})\n'
    code += '}\nFileHandle.standardOutput.write(try JSONEncoder().encode(results))\n'
    folder = ROOT / 'Core/Localization'
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        pilot = Path(shutil.copy2(folder / 'CueLanguagePilot.json', work))
        (work / 'main.swift').write_text(code)
        subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', '-DDEBUG', folder / 'CueLanguage.swift',
                        work / 'main.swift', '-o', work / 'read'], check=True)
        rows = json.loads(subprocess.check_output([work / 'read']))
        verify(rows, calls, targets, json.loads(pilot.read_bytes()))
    return rows


if __name__ == '__main__':
    import sys
    result = audit()
    writer = csv.DictWriter(sys.stdout, fieldnames='language source target name premium headline detail'.split(),
                            delimiter='\t', lineterminator='\n')
    writer.writeheader()
    writer.writerows(result)
