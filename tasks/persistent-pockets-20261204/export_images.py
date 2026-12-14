"""Export native attachments from a disposable copy; retain raw xcresult hashes."""
import importlib.util, json, shutil, subprocess, sys
from pathlib import Path
root = Path(__file__).resolve().parents[2]
phase = sys.argv[1]
assert phase in ('before', 'after', 'after-r2', 'after-r3', 'after-r4')
raw = root / 'output/persistent-pockets-20261204' / (phase + '-raw')
work = root / 'output/persistent-pockets-20261204' / phase
spec = importlib.util.spec_from_file_location('task_queue', root / 'scripts/mac_mini_queue.py')
queue = importlib.util.module_from_spec(spec); spec.loader.exec_module(queue)
if not (work / 'attachments/manifest.json').exists():
    result = work / 'export-copy.xcresult'
    shutil.copytree(raw / 'evidence/tests.xcresult', result, copy_function=queue.copy_file)
    subprocess.run(['xcrun', 'xcresulttool', 'export', 'attachments', '--path', str(result),
                    '--output-path', str(work / 'attachments')], check=True, stdout=subprocess.DEVNULL)
    shutil.rmtree(result)
images = root / 'tasks/persistent-pockets-20261204/images' / phase
images.mkdir(parents=True, exist_ok=True)
index = []
for test in json.loads((work / 'attachments/manifest.json').read_text()):
    for attachment in test.get('attachments', []):
        name = attachment.get('suggestedHumanReadableName', '')
        if not any(s in name for s in ('after-four-seconds', 'temporary-top-down', 'retry-pocket-')):
            continue
        output = images / (name.split('_0_')[0] + '.png')
        shutil.copy2(work / 'attachments' / attachment['exportedFileName'], output)
        index.append({'test': test.get('testName'), 'file': str(output.relative_to(root)), **attachment})
(images / 'index.json').write_text(json.dumps(index, ensure_ascii=False, indent=2))
print(f'{len(index)} unmodified native screenshots exported to {images}')
