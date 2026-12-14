"""Sample only the isolated native app on the managed simulator used by its test."""
from pathlib import Path
import json
import subprocess
import time

root = Path(__file__).resolve().parents[3]
run = json.loads((root / 'tasks/startup-performance-v78/run.json').read_text())
out = Path(run['evidence']) / 'w4-year-sampling01'
out.mkdir(exist_ok=False)
device = 'AE86244C-EE61-4585-882F-E39B892214DB'
deadline = time.monotonic() + 90
while True:
    lines = subprocess.check_output(['ps', '-axo', 'pid=,args='], text=True).splitlines()
    matches = [line.strip().split(None, 1) for line in lines
               if '/CoreSimulator/Devices/' + device + '/' in line and '/CuePhys.app/CuePhys' in line]
    if matches:
        assert len(matches) == 1, matches
        pid, command = matches[0]
        # Verify this installed executable is the test receipt's native binary.
        binary = Path(command.split(' -', 1)[0])
        import hashlib
        receipt = json.loads((Path(run['work']) / 'native-build-receipt.json').read_text())
        expected = [v['sha256'] for k, v in receipt['binaries'].items() if k.endswith('/CuePhys.app/CuePhys')]
        assert hashlib.sha256(binary.read_bytes()).hexdigest() in expected
        (out / 'process.json').write_text(json.dumps({'pid': pid, 'command': command, 'device': device}, indent=2))
        with (out / 'sample-command.log').open('w') as log:
            result = subprocess.run(['/usr/bin/sample', pid, '20', '1', '-file', str(out / 'sample.txt')], stdout=log, stderr=subprocess.STDOUT)
        raise SystemExit(result.returncode)
    if time.monotonic() >= deadline:
        raise RuntimeError('No matching isolated simulator app; did not sample another process')
    time.sleep(1)
