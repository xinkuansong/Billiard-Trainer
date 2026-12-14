"""Read-only comparison of full user columns from owned device backup copies."""
from pathlib import Path
import hashlib
import json
import shutil
import sqlite3

root = Path(__file__).resolve().parents[3]
run = json.loads((root / 'tasks/user-notices-v77/run.json').read_text())
evidence = Path(run['evidence']) / 'w8-device'
source = evidence / 'application-support-after'
dest = Path(run['work']) / 'w8-after-check'
dest.mkdir(exist_ok=False)
hashes = {}
for path in source.glob('default.store*'):
    hashes[path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
    shutil.copy2(path, dest / path.name)
db = sqlite3.connect((dest / 'default.store').as_uri() + '?mode=ro', uri=True)
assert db.execute('pragma integrity_check').fetchall() == [('ok',)]
before = json.loads((evidence / 'user-fields-before.json').read_text())
after = {}
def encode(value):
    if isinstance(value, bytes):
        return {'blobSHA256': hashlib.sha256(value).hexdigest(), 'length': len(value)}
    return value
for table in before:
    columns = [row[1] for row in db.execute('pragma table_info("' + table + '")')
               if row[1] not in ['Z_PK', 'Z_ENT', 'Z_OPT']]
    rows = db.execute('select ' + ','.join('"' + col + '"' for col in columns)
                      + ' from "' + table + '"').fetchall()
    encoded = sorted(json.dumps([encode(v) for v in row], ensure_ascii=False,
                                 separators=(',', ':')) for row in rows)
    after[table] = {'rows': len(rows), 'columns': columns,
                    'userFieldsSHA256': hashlib.sha256('\n'.join(encoded).encode()).hexdigest()}
db.close()
assert all(hashlib.sha256((source / name).read_bytes()).hexdigest() == sha
           for name, sha in hashes.items())
(evidence / 'user-fields-after.json').write_text(json.dumps(after, indent=2))
# Derived read cache and the sync delivery queue are not user source records.
exceptions = {'ZTRAININGREADRECORD': 'derived read cache',
              'ZSYNCPENDINGITEM': 'sync delivery queue'}
differences = {name: {'before': before[name], 'after': after[name]}
               for name in before if before[name] != after[name]}
unexpected = [name for name in differences if name not in exceptions]
result = {'integrity': 'ok', 'allUserColumnsUnchanged': not unexpected,
          'tableCounts': {k: v['rows'] for k, v in after.items()},
          'differences': differences, 'allowedDerivedTables': exceptions,
          'unexpectedChangedTables': unexpected, 'sourceHashesUnchanged': True}
(evidence / 'post-install-data-validation.json').write_text(json.dumps(result, indent=2))
print(json.dumps({k: v for k, v in result.items() if k != 'differences'}))
assert not unexpected, unexpected
