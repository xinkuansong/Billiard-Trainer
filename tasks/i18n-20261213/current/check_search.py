"""Compare the enrolled search index and isolated partial registries with the reviewed catalogue."""
import csv
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

from check_projection import HERE, compile_reader
from content import ROOT, SOURCES, validate

LANGS = ('zh-Hant', 'en')
SCENARIOS = {'active': LANGS, 'proposed': LANGS, 'references': (), 'addEnglish': ('en',), 'addHant': ('zh-Hant',)}
COLUMNS = tuple(prefix + view for prefix in SCENARIOS for view in ('Library', 'Picker'))
REGIONS = ('zh_CN', 'zh_TW', 'zh_HK', 'en_US', 'tr_TR', 'az_AZ')


def inputs(catalog):
    drills = {k: v for k, v in SOURCES.items() if k.startswith('drill_')}
    expected = {(key, lang) for key in drills for lang in LANGS}
    with catalog.open(encoding='utf-8-sig') as handle:
        rows = [r for r in csv.DictReader(handle) if r['ID'].startswith('drill_')]
    index = {(r['ID'], r['语种']): r for r in rows}
    if len(index) != len(rows) or index.keys() != expected or not expected:
        raise ValueError('missing, extra or duplicate catalogue entry')
    records, queries = [], {}
    for key, (source, revision) in sorted(drills.items()):
        raw = source.read_bytes()
        if hashlib.sha256(raw).hexdigest() != revision:
            raise ValueError('source drift: ' + key)
        dto = json.loads(raw)
        queries[key, 'legacy'] = dto['nameEn']
        queries[key, 'zh-Hans'] = dto['nameZh']
        translations = {}
        for lang in LANGS:
            row = index[key, lang]
            packet = HERE / 'drafts' / lang / (key + '.json')
            data = packet.read_bytes()
            digest = row['译稿SHA256']
            if row['源SHA256'] != revision or hashlib.sha256(data).hexdigest() != digest:
                raise ValueError('catalogue drift: ' + key + '/' + lang)
            title = validate(key, lang, data)['nameZh']
            translations[lang] = dict(file=str(packet), digest=digest, title=title)
            queries[key, lang] = title
        records.append(dict(id=key, category=source.parent.name, revision=revision,
                            source=str(source), translations=translations))
    return records, queries


# Already referenced by the enrolled guide and plan. These terms must still resolve
# even before the corresponding drill's own translation is enrolled.
REFERENCES = {('drill_c009', 'zh-Hant'), ('drill_c014', 'zh-Hant'), ('drill_c014', 'en'),
              ('drill_c022', 'zh-Hant'), ('drill_c022', 'en'),
              ('drill_c023', 'zh-Hant'), ('drill_c023', 'en')}


def verify(hits, queries):
    ids = {k for k, _ in queries}
    seen, owners = set(), {}
    for (key, _), value in queries.items():
        if owners.setdefault(value.lower(), key) != key:
            raise ValueError(f'conflicting complete title: {value}')
    for hit in hits:
        key, lang = pair = (hit['id'], hit['kind'])
        query = hit['query']
        if pair in seen or not query.strip() or queries.get(pair) != query:
            raise ValueError(f'invalid search input {pair}')
        seen.add(pair)
        for prefix, additions in SCENARIOS.items():
            for view in ('Library', 'Picker'):
                col = prefix + view
                values = hit.get(col)
                if not isinstance(values, list) or len(values) != len(set(values)) or not set(values) <= ids:
                    raise ValueError(f'invalid result set: {pair} {col}')
                required = lang in additions or lang not in LANGS or pair in REFERENCES
                if required and key not in values:
                    raise ValueError(f'owner missing: {pair} {col}')
        for view in ('Library', 'Picker'):
            for prefix in ('addEnglish', 'addHant'):
                if not set(hit['references' + view]) <= set(hit[prefix + view]) <= set(hit['proposed' + view]):
                    raise ValueError(f'alias regression: {pair} {prefix}{view}')
    if seen != queries.keys():
        raise ValueError('incomplete search output')


def verify_region(region, result, queries):
    if list(result) != [region]:
        raise ValueError(f'wrong process locale for {region}: {list(result)}')
    hits = result[region]
    verify(hits, queries)
    # Both consumers share DrillNameQuery. Check the shipped titles independently
    # so a common predicate bug cannot hide extra results or missing secondary hits.
    names = [(key, title.casefold()) for (key, _), title in queries.items()]
    for hit in hits:
        for prefix in SCENARIOS:
            if hit[prefix + 'Library'] != hit[prefix + 'Picker']:
                raise ValueError(f"region {region} {prefix} consumer mismatch: {hit['id']} {hit['kind']}")
        if hit['activeLibrary'] != hit['proposedLibrary']:
            raise ValueError(f"region {region} enrolled results differ: {hit['id']} {hit['kind']}")
        term = hit['query'].casefold()
        expected = {key for key, title in names if term in title}
        if set(hit['activeLibrary']) != expected:
            raise ValueError(f"region {region} unexpected title matches: {hit['id']} {hit['kind']}")
    return hits


def check(catalog, output):
    records, queries = inputs(catalog)
    # Stop on consumer drift instead of silently validating an obsolete predicate.
    features = ROOT / 'CuePhys/Features'
    library = (features / 'DrillLibrary/ViewModels/DrillListViewModel.swift').read_text()
    picker = (features / 'Training/Views/ActiveTrainingView.swift').read_text()
    if not all(piece in library for piece in ('[drill.nameZh, drill.nameEn]', 'CueDrillText.searchAliases(drill)',
               'names.map { $0.lowercased() }', 'let query = DrillNameQuery(searchText)',
               'filtered.filter { query.matches(searchNames[$0.id] ?? []) }')) or not all(
               piece in picker for piece in ('names: DrillListViewModel.searchableNames($0)',
                                             'let query = DrillNameQuery(searchText)',
                                             'drills.filter { query.matches($0.names) }')):
        raise ValueError('search consumers changed, review the offline comparison')
    resources = ROOT / 'CuePhys/Resources'
    with TemporaryDirectory() as temp:
        work = Path(temp)
        start = library.index('struct DrillNameQuery {')
        end = library.index('\n}', start) + 2
        driver = work / 'SearchProjection.swift'
        driver.write_text((HERE / 'SearchProjection.swift').read_text() + '\n' + library[start:end] + '\n')
        compile_reader(work, driver)
        # Use exactly the registered packets for the active lookup.
        for record in records:
            source = Path(record['source'])
            dest = work / source.relative_to(resources)
            dest.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(source, dest)
        (work / 'Plans').mkdir()
        shutil.copyfile(resources / 'Plans/plan_beginner.json', work / 'Plans/plan_beginner.json')
        for file in (resources / 'LanguagePilot').glob('Cue*.json'):
            shutil.copyfile(file, work / file.name)
        request = work / 'input.json'
        request.write_text(json.dumps(records))
        hits = None
        for region in REGIONS:
            result = json.loads(subprocess.check_output([
                work / 'read', request, '-AppleLocale', region, '-AppleLanguages', f"({region.split('_')[0]})"
            ]))
            current = verify_region(region, result, queries)
            if hits is not None and current != hits:
                raise ValueError(f'full title matches differ from {REGIONS[0]} in {region}')
            hits = current
            print(region, len(current), 'full titles verified for library and picker')
    with output.open('w', newline='') as stream:
        writer = csv.writer(stream, delimiter='\t')
        writer.writerow(['id', 'kind', 'query', *COLUMNS])
        for hit in hits:
            writer.writerow([hit['id'], hit['kind'], hit['query'], *[','.join(hit[c]) for c in COLUMNS]])
    for lang in ('zh-Hans', 'legacy', *LANGS):
        subset = [h for h in hits if h['kind'] == lang]
        print(lang, len(subset), {c: sum(h['id'] in h[c] for h in subset) for c in COLUMNS})
    print('multi-hit', sum(len(h['proposedLibrary']) > 1 for h in hits),
          'consumer differences', sum(h['proposedPicker'] != h['proposedLibrary'] for h in hits))


if __name__ == '__main__':
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('catalog', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    check(args.catalog, args.output)
