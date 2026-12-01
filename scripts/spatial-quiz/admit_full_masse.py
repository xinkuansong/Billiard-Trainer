#!/usr/bin/env python3
"""Freeze the complete research pool; admit only a complete current-engine audit.

prepare never touches App resources. audit.json is emitted by
SpatialMasseFullAdmissionTests/testAuditFrozenCandidates on the iOS simulator.
"""
import argparse
import gzip
import hashlib
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TASK = ROOT / 'tasks/spatial-masse-full-20261127'
BANK = ROOT / 'CuePhys/Resources/SpatialQuizBank'


def sha(data):
    return hashlib.sha256(data).hexdigest()


def encode(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'), allow_nan=False).encode()


def save(path, value):
    path.write_bytes(encode(value) + b'\n')


def prepare():
    snapshot = TASK / 'snapshot'
    snapshot.mkdir(parents=True, exist_ok=False)
    pointer = json.loads((ROOT / 'research/masse-jump-capability-20261122/masse-full-current.json').read_bytes())
    source = Path(pointer['evidence'])
    identity = pointer['runIdentity']
    files = {}
    for name in ['question-candidates.jsonl', 'candidate-audit.json', 'manifest.json', 'summary.json', 'job-state.json']:
        data = (source / name).read_bytes()
        (snapshot / name).write_bytes(data)
        files[name] = sha(data)
    summary = json.loads((snapshot / 'summary.json').read_bytes())
    assert summary['completed'] == summary['requested'] == 10000
    original = [json.loads(line) for line in (snapshot / 'question-candidates.jsonl').read_bytes().splitlines()]
    review = json.loads((snapshot / 'candidate-audit.json').read_bytes())['reviewRequired']
    assert len(original) == 5331 and len(review) == 88
    rows = {r['sourceSampleIndex']: (r, 'researchAccepted', None) for r in original}
    for item in review:
        i = item['sampleIndex']
        assert i not in rows
        packet = json.loads(gzip.decompress((source / f'shapes/{i:05d}.json.gz').read_bytes()))
        s, shape = packet['solution'], packet['source']
        assert packet['runIdentity'] == identity and packet['sampleIndex'] == i
        rows[i] = (dict(id=f'research-masse-{i:05d}', sourceLayoutID=shape['sourceLayoutID'],
            cue=shape['cue'], target=shape['target'], pocket=shape['pocket'],
            obstacle=s['obstacle'], answer={k:v for k,v in s.items() if k != 'trajectory'},
            runIdentity=identity), 'researchReview', item['reason'])
    questions, provenance = [], []
    numbers = [*range(1,8), *range(9,16)]
    (snapshot / 'shapes').mkdir()
    for index, (r, origin, reason) in sorted(rows.items()):
        name = f'shapes/{index:05d}.json.gz'
        data = (source / name).read_bytes()
        packet = json.loads(gzip.decompress(data))
        assert packet['runIdentity'] == r['runIdentity'] == identity
        assert packet['sampleIndex'] == index and packet['source']['sourceLayoutID'] == r['sourceLayoutID']
        assert {k:v for k,v in packet['solution'].items() if k != 'trajectory'} == r['answer']
        assert packet['source']['cue'] == r['cue'] and packet['source']['target'] == r['target']
        (snapshot / name).write_bytes(data)
        files[name] = sha(data)
        a, o = r['answer'], r['obstacle']
        elevation, speed, spin_x, spin_y = a['parameter']
        identifier = 'spatial-v1-masse-' + r['sourceLayoutID']
        question = dict(id=identifier, mode='masse', sourceLayoutID=r['sourceLayoutID'], sourceID=r['id'],
            runIdentity=identity, sourcePacketSHA256=files[name], cue=r['cue'], target=r['target'],
            obstacle=o['center'], targetNumber=numbers[int(sha(('spatial-ball-v1:'+identifier).encode())[:16],16)%14],
            s=o['s'], q=o['q'], side=o['side'], distance=math.hypot(r['cue']['x']-r['target']['x'],r['cue']['z']-r['target']['z']),
            reference=dict(yaw=a['yawRadians'], speed=speed, spinX=spin_x, spinY=spin_y, elevation=elevation),
            referencePocket=r['pocket'])
        questions.append(question)
        provenance.append(dict(id=identifier, sampleIndex=index, origin=origin, previousReviewReason=reason))
    assert len(questions) == len({q['id'] for q in questions}) == 5419
    current = json.loads(gzip.decompress((BANK / 'masse.json.gz').read_bytes()))
    by_id = {q['id']:q for q in questions}
    assert all(q == by_id[q['id']] for q in current), 'Existing question input drift'
    for name in ['masse.json.gz', 'masse-manifest.json', 'jump.json.gz', 'jump-manifest.json']:
        (snapshot / ('previous-' + name)).write_bytes((BANK / name).read_bytes())
    save(TASK / 'candidates.json', questions)
    save(TASK / 'provenance.json', provenance)
    production = {str(p.relative_to(ROOT)):sha(p.read_bytes()) for p in (ROOT/'CuePhys').rglob('*.swift')}
    save(TASK / 'identity.json', dict(source=str(source.relative_to(ROOT)), runIdentity=identity, rule='spatial-quiz-v4',
        planned=5419, previousCount=len(current), candidateSHA256=sha((TASK/'candidates.json').read_bytes()),
        dependencies=files, production=production))
    print(f'Frozen {len(questions)} candidates; existing {len(current)} inputs exactly retained')


def admit():
    identity = json.loads((TASK/'identity.json').read_bytes())
    for name, expected in identity['dependencies'].items():
        assert sha((TASK/'snapshot'/name).read_bytes()) == expected, name
    for name, expected in identity['production'].items():
        assert sha((ROOT/name).read_bytes()) == expected, 'Production code changed: '+name
    data = (TASK/'candidates.json').read_bytes()
    assert sha(data) == identity['candidateSHA256']
    questions = json.loads(data)
    audit_bytes = (TASK/'audit.json').read_bytes()
    audit = json.loads(audit_bytes)
    assert audit['rule'] == identity['rule'] and audit['fingerprint'] == sha(data)
    assert audit['planned'] == audit['completed'] == len(questions)
    assert audit['profileSamples'] > 0
    rows = audit['rows']
    assert len(rows) == len({r['id'] for r in rows}) == len(questions)
    assert {r['id'] for r in rows} == {q['id'] for q in questions}
    for row in rows:
        assert row['accepted'] == (row['accessible'] and row['complete'] and row['succeeded'] and row['playable'])
    admitted = {r['id'] for r in rows if r['accepted']}
    assert audit['passed'] == len(admitted)
    assert audit['unconfirmed'] == sum(not r['complete'] for r in rows)
    assert audit['failed'] == sum(r['complete'] and not r['accepted'] for r in rows)
    assert audit['passed'] + audit['failed'] + audit['unconfirmed'] == len(questions)
    old_bytes = (TASK/'snapshot/previous-masse.json.gz').read_bytes()
    old = json.loads(gzip.decompress(old_bytes))
    # An old admission regression requires explicit diagnosis, not silent deletion.
    assert {q['id'] for q in old} <= admitted
    output = [q for q in questions if q['id'] in admitted]
    compressed = gzip.compress(encode(output), mtime=0)
    manifest = json.loads((TASK/'snapshot/previous-masse-manifest.json').read_bytes())
    manifest['previousAdmissionV4Partial'] = {k:manifest[k] for k in ['count','judgement','sha256','verification']}
    manifest.update(count=len(output), sha256=sha(compressed), sourceSHA256=identity['dependencies']['question-candidates.jsonl'],
        distanceBins=sorted({int(q['distance']*2) for q in output}), sValues=sorted({q['s'] for q in output}), qValues=sorted({q['q'] for q in output}),
        verification=dict(candidateSHA256=sha(data), auditSHA256=sha(audit_bytes), **{k:audit[k] for k in ['planned','completed','passed','failed','unconfirmed']}),
        fullAdmission=dict(sourceCount=5331, reviewCount=88, provenanceSHA256=sha((TASK/'provenance.json').read_bytes()),
            identitySHA256=sha((TASK/'identity.json').read_bytes()), report='tasks/spatial-masse-full-20261127/RESULTS.md'))
    for name in ['jump.json.gz','jump-manifest.json']:
        assert (BANK/name).read_bytes() == (TASK/'snapshot'/('previous-'+name)).read_bytes()
    current = (BANK/'masse.json.gz').read_bytes()
    assert current in (old_bytes, compressed), 'Concurrent bank modification'
    (BANK/'masse.json.gz').write_bytes(compressed)
    save(BANK/'masse-manifest.json',manifest)
    save(TASK/'excluded-inputs.json',[q for q in questions if q['id'] not in admitted])
    print(f'Admitted {len(output)} / {len(questions)}; previous {len(old)}; SHA256 {sha(compressed)}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['prepare','admit'])
    args = parser.parse_args()
    globals()[args.action]()
