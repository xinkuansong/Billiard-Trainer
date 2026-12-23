"""D0 read-only revision review. Never issue a new translation header or approve a packet."""
import argparse
from collections import defaultdict
from hashlib import sha1, sha256
import json
from pathlib import Path
import subprocess
import sys

from content import ROOT, SOURCES, PLAIN, unique, fingerprint, tutorial_groups, _display_paths
from crossrefs import references
from progress import rows


BASE = 'b92019aaa7ee15f9814d7d030779b01e11ad9b96'
RESOURCES = Path('CuePhys/Resources')
PACKS = {row['ID']: row['内容包'] for row in rows('content-queue.csv')}


def git(*args):
    return subprocess.check_output(['git', '-C', str(ROOT), *args])


def originals():
    """Require all 86 pinned source revisions even when the working files changed."""
    names = {k: str(path.relative_to(ROOT)) for k, (path, _) in SOURCES.items()}
    data = {}
    for key, name in names.items():
        raw = git('show', BASE + ':' + name)
        if sha256(raw).hexdigest() != SOURCES[key][1]:
            raise ValueError(f'{key}: Git baseline differs from content-queue.csv')
        data[key] = raw
    return data


def asset_changes(root):
    """Compare bytes to Git blobs, including unstaged and untracked additions."""
    folders = {'TutorialFigures': '.heic', 'DrillBoards': '.json'}
    tree = git('ls-tree', '-rz', BASE, '--', *(str(RESOURCES / d) for d in folders))
    old = {}
    for entry in tree.split(b'\0'):
        if entry:
            header, name = entry.split(b'\t', 1)
            path = Path(name.decode()).relative_to(RESOURCES)
            if path.suffix == folders[path.parts[0]]:
                old[str(path)] = header.split()[2].decode()
    new = {}
    for folder, suffix in folders.items():
        for file in (root / folder).rglob('*' + suffix):
            raw = file.read_bytes()
            new[str(file.relative_to(root))] = sha1(b'blob %d\0' % len(raw) + raw).hexdigest()
    return {k: [old.get(k), new.get(k)] for k in sorted(old.keys() | new.keys()) if old.get(k) != new.get(k)}


def index(key, raw):
    """Separate semantic identity, visible text, sequence and non-textual facts."""
    obj = json.loads(raw, object_pairs_hook=unique)
    if obj['id'] != key:
        raise ValueError(f"wrong ID {obj['id']}")
    # JSON permits neither NaN nor infinities. Catch them before comparing fields.
    json.dumps(obj, allow_nan=False)
    text = _display_paths(key, obj, None)
    if not text.get('nameZh'):
        raise ValueError('missing nameZh')
    facts, order, links, images = {}, {}, {}, {}
    def extras(prefix, record, mapped):
        # Preserve new nested fields even if an unrelated known field changed too.
        other = {k: v for k, v in record.items() if k not in mapped}
        if other:
            facts[prefix + '/unmapped'] = other

    def sequence(path, identifiers):
        values = list(identifiers)
        if any(not isinstance(x, str) or not x or '/' in x for x in values) or len(set(values)) != len(values):
            raise ValueError(f'{path}: invalid or duplicate identity')
        order[path] = values

    if key.startswith('plan_'):
        sequence('stages', (s['id'] for s in obj['stages']))
        for stage in obj['stages']:
            sid = stage['id']
            if sid + '/title' not in text:
                raise ValueError(f'{sid}: missing stage title')
            extras(sid, stage, {'id', 'title', 'goal', 'order', 'lessons'})
            facts[sid + '/order'] = stage['order']
            sequence(sid + '/lessons', (lesson['id'] for lesson in stage['lessons']))
            for lesson in stage['lessons']:
                lid = lesson['id']
                if lid in links:
                    raise ValueError(f'duplicate lesson {lid}')
                extras(lid, lesson, {'id', 'title', 'summary', 'order', 'phases'})
                facts[lid + '/order'] = lesson['order']
                facts[lid + '/phases'] = lesson['phases']
                links[lid] = [r['drillId'] for phase in lesson['phases'] for r in phase['drills']]
                if not links[lid] or any(d not in SOURCES or not d.startswith('drill_') for d in links[lid]):
                    raise ValueError(f'{lid}: missing or invalid drill reference')
                if lid + '/title' not in text:
                    raise ValueError(f'{lid}: missing lesson title')
    else:
        groups = tutorial_groups(key, obj)
        sequence('coaching', map(fingerprint, obj['coachingPoints']))
        sequence('tutorial', (token for token, _ in groups))
        facts['tutorialKind'] = obj['tutorial'].get('tutorialKind')
        if 'formations' in obj['tutorial']:
            extras('tutorial', obj['tutorial'], {'tutorialKind', 'formations'})
        for token, group in groups:
            prefix = f'tutorial/{token}/'
            mapped = {'id', 'title', 'sections'}
            if group is obj['tutorial']:
                mapped.add('tutorialKind')
            extras(prefix[:-1], group, mapped)
            facts[prefix + 'id'] = group.get('id')
            sections = group['sections']
            sequence(prefix + 'sections', (s.get('image') or PLAIN[s['title']] for s in sections))
            for section in sections:
                name = section.get('image') or PLAIN[section['title']]
                base = prefix + name + '/'
                mapped = {'title', 'content', 'caption', 'items'}
                if section.get('image'):
                    mapped.update({'image', 'params'})
                    images[name] = token
                    facts[base + 'params'] = section.get('params')
                extras(base[:-1], section, mapped)
                for item in section.get('items', []):
                    extras(base + 'items/' + fingerprint(item['label']), item, {'label', 'text'})
                sequence(base + 'items', (fingerprint(item['label']) for item in section.get('items', [])))
    mapped = {'nameZh', 'description', 'standardCriteria'}
    mapped.update({'stages'} if key.startswith('plan_') else {'tutorial', 'coachingPoints'})
    for k, value in obj.items():
        if k not in mapped:
            facts[k] = value
    return dict(obj=obj, text=text, facts=facts, order=order, links=links, images=images)


def differences(before, after):
    # JSON booleans must remain distinct from numeric 0/1.
    def encode(value):
        return json.dumps(value, sort_keys=True, ensure_ascii=False, allow_nan=False)
    return {k: 'removed' if k not in after else 'added' if k not in before else 'changed'
            for k in sorted(before.keys() | after.keys())
            if k not in before or k not in after or encode(before[k]) != encode(after[k])}


def compare(baseline, candidate, assets=None):
    old = {k: index(k, raw) for k, raw in baseline.items()}
    new = dict(old)
    changes, failures = {}, {}
    for key in sorted(baseline.keys() | candidate.keys()):
        if key not in baseline or key not in candidate:
            failures[key] = 'new source outside inventory' if key in candidate else 'missing source'
            continue
        if baseline[key] == candidate[key]:
            continue
        try:
            new[key] = index(key, candidate[key])
        except (KeyError, AttributeError, IndexError, TypeError, ValueError) as exc:
            failures[key] = f'remap before review: {exc}'
    # Invalid candidates retain only the previous dependency edges. No guessed positional pairing.
    for key in sorted(baseline):
        if baseline[key] == candidate.get(key):
            continue
        change = dict(sourceSHA256=sha256(baseline[key]).hexdigest(),
                      nextSHA256=sha256(candidate[key]).hexdigest() if key in candidate else None)
        if key not in failures:
            for group in ('text', 'order', 'facts'):
                change[group] = differences(old[key][group], new[key][group])
            if not any(change[k] for k in ('text', 'order', 'facts')):
                same = not differences(old[key]['obj'], new[key]['obj'])
                change['other'] = 'serialization only' if same else 'unmapped data, review manually'
        changes[key] = change

    pages, dependencies, figures = defaultdict(set), defaultdict(set), defaultdict(set)
    by_drill = defaultdict(set)
    for version in (old, new):
        for k, record in version.items():
            for lid, drills in record['links'].items():
                for drill in drills:
                    by_drill[drill].add(lid)
        objects = {k: v['obj'] for k, v in version.items()}
        texts = {k: v['text'] for k, v in version.items()}
        for owner, field, target, _ in references(objects, texts):
            if target in failures or 'nameZh' in changes.get(target, {}).get('text', {}):
                dependencies[target].add(f'{owner}/{field}')

    for k, entry in changes.items():
        paths = set(entry.get('text', {})) | set(entry.get('facts', {})) | set(entry.get('order', {}))
        if k in failures or entry.get('other') == 'unmapped data, review manually':
            pages[k].update(old[k]['links'])
            figures[k].update(old[k]['images'])
        for version in (old, new):
            if k.startswith('plan_'):
                for stage in version[k]['obj']['stages']:
                    if 'stages' in paths or any(path.startswith(stage['id'] + '/') for path in paths):
                        pages[k].update(lesson['id'] for lesson in stage['lessons'])
            for lid in version[k]['links']:
                if any(path.startswith(lid + '/') for path in paths):
                    pages[k].add(lid)
            for image, token in version[k]['images'].items():
                base = f'tutorial/{token}/'
                if any(path.startswith(base + image + '/') or path in {
                        base + 'id', base + 'sections', base + 'unmapped', 'tutorial/unmapped', 'tutorial', 'tutorialKind'}
                       for path in paths):
                    figures[k].add(image)
    for path in assets or {}:
        name = Path(path).stem
        matched = False
        for version in (old, new):
            for key, record in version.items():
                if path == f'TutorialFigures/{name}.heic' and name in record['images']:
                    figures[key].add(name)
                    matched = True
                if path.startswith('DrillBoards/') and name.startswith(key + '__'):
                    for image, token in record['images'].items():
                        if name.startswith(key + '__' + token + '-'):
                            figures[key].add(image)
                            matched = True
        if not matched:
            failures[path] = 'unmapped asset'
    for key in sorted(changes.keys() | figures.keys() | dependencies.keys()):
        info = changes.setdefault(key, {})
        info['pack'] = PACKS[key]
        if info.get('other') != 'serialization only' or figures.get(key):
            pages[key].update(by_drill.get(key, ()))
        info['lessons'] = sorted(pages.get(key, ()))
        info['figures'] = sorted(figures.get(key, ()))
        info['referencingFields'] = sorted(dependencies.get(key, ()))
    return dict(changes=changes, unresolved=failures, assets=assets or {})


def catalog_entries(folder, catalog):
    """Validate the required Swift index fields before comparing duplicated values."""
    def require(obj, path, key, kind):
        if not isinstance(obj, dict) or type(obj.get(key)) is not kind:
            raise ValueError(f"{path}.{key}: expected {kind.__name__}")
        return obj[key]

    require(catalog, folder, 'version', int)
    if folder == 'Plans':
        for i, row in enumerate(require(catalog, folder, 'plans', list)):
            path = f'plans[{i}]'
            key = require(row, path, 'id', str)
            for field, kind in [('nameZh', str), ('targetLevel', str), ('isPremium', bool)]:
                require(row, f'{path} ({key})', field, kind)
            yield key, row
    else:
        for i, row in enumerate(require(catalog, folder, 'categories', list)):
            path = f'categories[{i}]'
            category = require(row, path, 'category', str)
            for j, key in enumerate(require(row, path, 'drills', list)):
                if not isinstance(key, str):
                    raise ValueError(f'{path}.drills[{j}]: expected str')
                yield key, {'category': category}


def catalog_changes(root, data):
    """Keep index files separate from packets and validate their duplicated fields."""
    result = {}
    for folder in ('Drills', 'Plans'):
        path = folder + '/index.json'
        previous = git('show', BASE + ':' + str(RESOURCES / path))
        try:
            current = (root / path).read_bytes()
            catalog = json.loads(current, object_pairs_hook=unique)
            entries = list(catalog_entries(folder, catalog))
            prefix = 'drill_' if folder == 'Drills' else 'plan_'
            ids = [key for key, _ in entries]
            expected = {key for key in SOURCES if key.startswith(prefix)}
            duplicates = sorted({key for key in ids if ids.count(key) > 1})
            issues = [{'missing': sorted(expected - set(ids)), 'new': sorted(set(ids) - expected),
                       'duplicate': duplicates}] if set(ids) != expected or duplicates else []
            for key, fields in entries:
                if key not in data:
                    issues.append({'missingSource': key})
                    continue
                obj = json.loads(data[key], object_pairs_hook=unique)
                mismatch = differences(fields, {k: obj[k] for k in fields if k in obj})
                if mismatch:
                    issues.append({'id': key, 'mismatches': mismatch})
            if current != previous or issues:
                result[path] = dict(changed=current != previous, issues=issues)
        except (KeyError, TypeError, ValueError, OSError) as exc:
            result[path] = dict(error=str(exc))
    return result


def audit(root):
    baseline = originals()
    paths = {path.relative_to(ROOT / RESOURCES): k for k, (path, _) in SOURCES.items()}
    actual = {p.relative_to(root): p.read_bytes() for d in ('Drills','Plans') for p in (root/d).rglob('*.json')
              if p != root / d / 'index.json'}
    data = {paths.get(path, str(path)): raw for path, raw in actual.items()}
    result = compare(baseline, data, asset_changes(root))
    result['catalogs'] = catalog_changes(root, data)
    result['baseline'] = BASE
    result['sources'] = len(baseline)
    result['fieldsPerLanguage'] = sum(len(index(k, raw)['text']) for k, raw in baseline.items())
    result['requiresReview'] = bool(result['changes'] or result['unresolved'] or result['assets'] or result['catalogs'])
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--resources', type=Path, default=ROOT / RESOURCES)
    args = parser.parse_args()
    report = audit(args.resources)
    print(json.dumps(report, ensure_ascii=False, indent=2))
    sys.exit(1 if report['requiresReview'] else 0)
