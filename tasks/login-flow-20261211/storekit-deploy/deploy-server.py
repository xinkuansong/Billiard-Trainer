"""Run on the production server after uploading the reviewed seven-file release."""
import hashlib, json, os, shutil, subprocess, tarfile, time, urllib.request
from pathlib import Path

root = Path('/opt/qiuji-backend')
release = Path(__file__).resolve().parent
manifest = json.loads((release/'deploy-manifest.json').read_text())
allowed = {'src/models/User.js', 'src/routes/auth.js', 'src/routes/user.js',
           'src/middleware/auth.js', 'src/services/accountDeletion.js',
           'src/utils/jwt.js', 'src/services/authSessions.js'}
assert set(manifest) == allowed
digest = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
def inventory():
    paths = [root/'server.js', root/'package.json', root/'package-lock.json', root/'.env']
    paths += list((root/'src').rglob('*.js'))
    return {str(p.relative_to(root)): digest(p) for p in paths if p.exists()}
def health():
    for attempt in range(15):
        try:
            with urllib.request.urlopen('http://127.0.0.1:3000/health', timeout=2) as r:
                if r.status == 200 and json.load(r)['status'] == 'ok': return
        except (OSError, ValueError): pass
        time.sleep(1)
    raise RuntimeError('API did not become healthy')
def restart():
    subprocess.run(['pm2', 'restart', 'qiuji-api'], check=True, stdout=subprocess.DEVNULL)
    health()

assert not (release/'before.tar.gz').exists(), 'Release already attempted; do not overwrite rollback evidence'
subprocess.run(['npm', 'run', 'preflight:production'], cwd=root, check=True)
before = inventory()
for p, hashes in manifest.items():
    assert before.get(p) == hashes['before'], f'Live file drifted: {p}'
with tarfile.open(release/'payload.tar.gz') as t:
    assert {m.name for m in t.getmembers()} == allowed
    assert all(m.isfile() for m in t.getmembers())
    t.extractall(release/'staged', filter='data')
for p, hashes in manifest.items():
    assert digest(release/'staged'/p) == hashes['after']
    subprocess.run(['node', '--check', str(release/'staged'/p)], check=True)
with tarfile.open(release/'before.tar.gz', 'w:gz') as t:
    for p in allowed:
        if (root/p).exists(): t.add(root/p, arcname=p)
(release/'inventory-before.json').write_text(json.dumps(before, indent=2))
try:
    for p in allowed:
        target = root/p
        tmp = target.with_name(target.name+'.auth-release-new')
        shutil.copy2(release/'staged'/p, tmp)
        os.replace(tmp, target)
    restart()
    after = inventory()
    assert {p:h for p,h in before.items() if p not in allowed} == {p:h for p,h in after.items() if p not in allowed}
    assert all(after[p] == hashes['after'] for p, hashes in manifest.items())
    (release/'inventory-after.json').write_text(json.dumps(after, indent=2))
    result = {'status':'deployed', 'files':len(allowed), 'health':'ok',
              'unrelated_source_and_environment':'unchanged', 'rollback':str(release/'before.tar.gz')}
    (release/'deployment-result.json').write_text(json.dumps(result, indent=2))
    print(json.dumps(result))
except BaseException:
    with tarfile.open(release/'before.tar.gz') as t: t.extractall(root, filter='data')
    for p, hashes in manifest.items():
        if hashes['before'] is None: (root/p).unlink(missing_ok=True)
    restart()
    print(json.dumps({'status':'rolled-back', 'health':'ok'}))
    raise
