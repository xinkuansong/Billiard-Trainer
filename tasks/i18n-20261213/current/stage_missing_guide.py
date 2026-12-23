"""Create an isolated test source snapshot with the first lesson's opening HEIC absent."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
import mac_mini_queue as queue

OMIT = 'CuePhys/Resources/TutorialFigures/drill_c010_initial.heic'
SUITE = 'CuePhysUITests/CueLanguageUITests.swift'


def stage(source, destination):
    # Never edit an existing directory, checkout, frozen bundle or simulator.
    source = source.resolve()
    destination = destination.resolve()
    if source in destination.parents and source / 'output' not in destination.parents:
        raise ValueError("Stage only outside the repository or in output/")
    if destination.exists():
        raise FileExistsError(destination)
    files = queue.working_files(source, queue.ROOTS)
    figures = [name for name in files if name.startswith('CuePhys/Resources/TutorialFigures/') and name.endswith('.heic')]
    if len(figures) != 704 or OMIT not in files or SUITE not in files:
        raise ValueError('Expected the intact pilot and its test suite')
    original = (source / SUITE).read_bytes()
    if b'func testMissingGuide' in original:
        raise ValueError('Source already contains the negative scenario')
    extension = (HERE / 'MissingGuideTests.swift').read_bytes()
    destination.mkdir(parents=True, exist_ok=False)
    combined = original + b'\n' + extension
    for name in files:
        if name == OMIT:
            continue
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if name == SUITE:
            with target.open('xb') as stream:
                stream.write(combined)
        else:
            queue.copy_file(source / name, target)
    expected = files.copy()
    excluded = expected.pop(OMIT)
    expected[SUITE] = dict(sha256=sha256(combined).hexdigest(), executable=False)
    if queue.working_files(destination, queue.ROOTS) != expected or files != queue.working_files(source, queue.ROOTS):
        raise RuntimeError('Snapshot differs from the two requested changes')
    return dict(omitted=OMIT, sha256=excluded['sha256'], extended=SUITE, figures=len(figures) - 1)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('destination', type=Path)
    print(json.dumps(stage(ROOT, parser.parse_args().destination)))
