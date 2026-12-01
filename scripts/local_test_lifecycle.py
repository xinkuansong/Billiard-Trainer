#!/usr/bin/env python3
"""Own local disposable test workspaces and reclaim them at successful completion."""
import argparse
import contextlib
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import time
import uuid

DEFAULT_ROOT = Path(__file__).resolve().parents[1] / 'output/local-test-runs'


def evidence_plan(run, paths, reason, days=30):
    """Register reviewed, disposable files; unlisted evidence is always retained."""
    if not reason.strip() or not 0 <= days <= 365:
        raise ValueError('Require a reason and retention of 0..365 days')
    with locked(run):
        r = record(run)
        if r['state'] != 'reclaimed' or r.get('hold') or r.get('exit_code') != 0:
            raise ValueError('Only closed successful runs without a hold are eligible')
        plan_path = run / 'evidence-retention.json'
        if plan_path.exists():
            raise ValueError('Retention already registered; do not replace its audit trail')
        activity(run)
        expected = fingerprint(run / 'evidence')
        if expected != r['evidence_sha256']:
            raise ValueError('Evidence changed or missing')
        if not isinstance(paths, list) or not paths or len(set(paths)) != len(paths):
            raise ValueError('Require a nonempty exact list of distinct relative file paths')
        identities = {}
        for name in paths:
            p = Path(name)
            if (p.is_absolute() or str(p) != name or '..' in p.parts
                    or name not in expected or name == 'command.log'
                    or any(x.endswith('.xcresult') or x == '.git' for x in p.parts)):
                raise ValueError('Unsafe or raw-result target: ' + str(name))
            f = checked(run / 'evidence' / name)
            if f.stat().st_dev != run.stat().st_dev:
                raise ValueError('Mounted evidence target')
            identities[name] = identity(f)
        if not set(expected) - set(paths) - {'command.log'}:
            raise ValueError('Keep reports/final evidence besides the command log')
        plan = dict(schema=1, state='pending', reason=reason, created_at=time.time(),
                    not_before=time.time() + days * 86400, run_identity=identity(run),
                    targets=identities, expected=expected)
        write(plan_path, plan)
        return plan


def retire_evidence(run, apply=False):
    """Fail closed on drift/hold/activity. No globbing, raw bundles or age-only deletion."""
    with locked(run):
        r = record(run)
        path = checked(run / 'evidence-retention.json')
        if not path.exists():
            return {'id': run.name, 'retention': 'unregistered'}
        plan = json.loads(path.read_text())
        if plan['state'] == 'retired':
            return {'id': run.name, 'retention': 'retired'}
        if (plan.get('schema') != 1 or plan['run_identity'] != identity(run)
                or r['state'] != 'reclaimed' or r.get('hold') or r.get('exit_code') != 0):
            raise ValueError('Run reopened, held, failed or identity changed')
        if plan['not_before'] > time.time():
            return {'id': run.name, 'retention': 'waiting', 'not_before': plan['not_before']}
        expected = plan['expected']
        final = {k: v for k, v in expected.items() if k not in plan['targets']}
        if r['evidence_sha256'] not in [expected, final]:
            raise ValueError('Evidence registration changed')
        current = fingerprint(run / 'evidence')
        missing = set(expected) - set(current)
        # Only an already-started transaction may resume its own missing targets.
        if (set(current) - set(expected) or any(current[k] != expected[k] for k in current)
                or missing and (plan['state'] != 'applying' or not missing <= set(plan['targets']))):
            raise ValueError('Evidence changed or missing')
        for name, ident in plan['targets'].items():
            f = checked(run / 'evidence' / name)
            if name in current and identity(f) != ident:
                raise ValueError('Target identity changed')
        activity(run)
        result = {'id': run.name, 'retention': 'eligible', 'files': len(plan['targets'])}
        if not apply:
            return result
        before = shutil.disk_usage(run).free
        plan['state'] = 'applying'
        write(path, plan)  # durable intent before unlink; restartable after interruption
        for name, ident in plan['targets'].items():
            if name in missing:
                continue
            f = checked(run / 'evidence' / name)
            if identity(f) != ident:
                raise ValueError('Target replaced during cleanup')
            with f.open('rb') as stream:
                if hashlib.file_digest(stream, 'sha256').hexdigest() != expected[name]:
                    raise ValueError('Target changed during cleanup')
            f.unlink()
        if fingerprint(run / 'evidence') != final:
            raise ValueError('Retained evidence verification failed')
        r['evidence_sha256'] = final
        write(run / 'run.json', r)
        plan.update(state='retired', retired_at=time.time(),
                    free_space_delta=shutil.disk_usage(run).free - before)
        write(path, plan)
        return dict(result, retention='retired', free_space_delta=plan['free_space_delta'])


def retention_sweep(root, apply=False):
    results = []
    for path in sorted(root.glob('*/evidence-retention.json')):
        if not re.fullmatch(r'[0-9a-f]{32}', path.parent.name):
            continue
        try:
            results.append(retire_evidence(checked(path.parent), apply))
        except (ValueError, OSError, RuntimeError, KeyError) as exc:
            results.append({'id': path.parent.name, 'retention': 'deferred', 'reason': str(exc)})
    return results


def storage_status(root):
    """Cheap inventory; never hash or add up cloned evidence directories here."""
    states, held, plans, errors = {}, [], {}, []
    for path in sorted(root.glob('*/run.json')):
        if not re.fullmatch(r'[0-9a-f]{32}', path.parent.name):
            continue
        try:
            r = json.loads(path.read_text())
            state = r.get('state', 'unknown')
            states[state] = states.get(state, 0) + 1
            if r.get('hold'):
                held.append({'id': path.parent.name, 'task': r.get('task'), 'reason': r['hold']})
            p = path.parent / 'evidence-retention.json'
            if p.exists():
                s = json.loads(p.read_text()).get('state', 'unknown')
                plans[s] = plans.get(s, 0) + 1
        except (OSError, ValueError) as exc:
            errors.append({'id': path.parent.name, 'error': str(exc)})
    base = root if root.exists() else root.parent
    return {'free_GiB': shutil.disk_usage(base).free / 1024**3,
            'warning_below_GiB': 50, 'new_test_minimum_GiB': 5,
            'run_states': states, 'registered_retention': plans, 'holds': held, 'errors': errors,
            'note': 'Reclaimed means work removed; unregistered evidence is retained. Shared sizes are not summed.'}


def write(path, value):
    temporary = path.with_suffix('.tmp')
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n')
    temporary.replace(path)


def checked(path):
    path = Path(os.path.abspath(path))
    if path.resolve() != path:
        raise ValueError('Symlinked lifecycle path: ' + str(path))
    return path


def identity(path):
    s = path.stat()
    return [s.st_dev, s.st_ino]


@contextlib.contextmanager
def locked(run):
    checked(run)
    with checked(run / 'state.lock').open('a') as stream:
        fcntl.flock(stream, fcntl.LOCK_EX)
        yield


def record(run):
    r = json.loads(checked(run / 'run.json').read_text())
    if r['id'] != run.name or r['run_identity'] != identity(run):
        raise ValueError('Workspace identity changed')
    return r


def fingerprint(path):
    files = {}
    checked(path)
    for base, dirs, names in os.walk(path):
        for name in dirs + names:
            f = Path(base) / name
            if f.is_symlink():
                raise ValueError('Evidence contains a symlink')
        for name in names:
            f = Path(base) / name
            h = hashlib.sha256()
            with f.open('rb') as source:
                for block in iter(lambda: source.read(1024 * 1024), b''):
                    h.update(block)
            files[str(f.relative_to(path))] = h.hexdigest()
    return files


def activity(work):
    ps = subprocess.check_output(['ps', '-axo', 'pid=,args=', '-ww'], text=True, errors='replace')
    opened = subprocess.run(['/usr/sbin/lsof', '-nP', '-a', '-u', str(os.getuid()), '-Fpn'],
                            capture_output=True, text=True, errors='replace')
    if opened.returncode or opened.stderr.strip() or not opened.stdout.strip():
        raise RuntimeError('Cannot inspect open files; cleanup deferred')
    # A retention transaction holds this run's state lock itself. Ignore only
    # that exact descriptor owned by this PID, never other holders or files.
    pid, lines = None, []
    for line in opened.stdout.splitlines():
        if line.startswith('p'):
            pid = line[1:]
        if pid == str(os.getpid()) and line == 'n' + str(work / 'state.lock'):
            continue
        lines.append(line)
    if re.search(re.escape(str(work)) + r'(?=/|\s|$)', ps + '\n' + '\n'.join(lines)):
        raise RuntimeError('Workspace still referenced by a process/open file')


def reclaim(run):
    """Only delete the fresh workspace this runner created, never caller-owned paths."""
    with locked(run):
        r = record(run)
        if r['state'] != 'complete' or r.get('hold'):
            return r
        work = checked(run / 'work')
        try:
            if fingerprint(run / 'evidence') != r['evidence_sha256']:
                raise ValueError('Evidence changed or missing')
            if work.exists():
                if identity(work) != r['work_identity']:
                    raise ValueError('Workspace directory replaced')
                activity(work)
                for base, dirs, _ in os.walk(work, followlinks=False):
                    p = Path(base)
                    if p.stat().st_dev != run.stat().st_dev or os.path.ismount(p):
                        raise ValueError('Mounted directory in workspace')
                before = shutil.disk_usage(run).free
                # rmtree does not follow nested symlinks; read-only build folders are writable first.
                for base, _, _ in os.walk(work, followlinks=False):
                    p = Path(base)
                    mode = p.stat().st_mode
                    # Native iOS-on-Mac wrappers can reject even a no-op chmod.
                    # Only read-only snapshot directories need permission repair.
                    if mode & 0o700 != 0o700:
                        p.chmod(mode | 0o700)
                shutil.rmtree(work)
                r['free_space_delta'] = shutil.disk_usage(run).free - before
            r.update(state='reclaimed', reclaimed_at=time.time())
            r.pop('cleanup_deferred', None)
        except (ValueError, OSError, RuntimeError) as exc:
            r['cleanup_deferred'] = str(exc)
        write(run / 'run.json', r)
        return r


def sweep(root):
    results = []
    if root.exists():
        for run in sorted(root.iterdir()):
            if re.fullmatch(r'[0-9a-f]{32}', run.name) and run.is_dir():
                try:
                    results.append(reclaim(checked(run)))
                except (ValueError, OSError, RuntimeError) as exc:
                    results.append({'id': run.name, 'cleanup_deferred': str(exc)})
    return results


def change(run, action, reason):
    if not reason.strip():
        raise ValueError('A reason is required')
    with locked(run):
        r = record(run)
        if r['state'] == 'reclaimed':
            # Work is gone, but its remaining evidence can still be protected.
            if action == 'protect':
                r['hold'] = reason
            elif r.get('hold'):
                r.update(hold=None, completion_reason=reason)
            else:
                raise ValueError('Workspace already reclaimed')
            write(run / 'run.json', r)
            return r
        if action == 'protect':
            r['hold'] = reason
        else:
            # Explicit completion may close failed runs, but never a live runner.
            if r['state'] == 'running':
                try:
                    os.kill(r['pid'], 0)
                except ProcessLookupError:
                    pass
                else:
                    raise ValueError('Runner is still active')
            r.update(state='complete', hold=None, completion_reason=reason,
                     evidence_sha256=fingerprint(run / 'evidence'))
        write(run / 'run.json', r)
    return reclaim(run) if action == 'complete' else r


def execute(root, task, command, hold=''):
    if not command:
        raise ValueError('Missing command')
    root = checked(root)
    root.mkdir(parents=True, exist_ok=True)
    sweep(root)
    for result in retention_sweep(root, apply=True):
        print('Evidence retention: ' + json.dumps(result, ensure_ascii=False), flush=True)
    free = shutil.disk_usage(root).free
    if free < 5 * 1024**3:
        raise RuntimeError('Less than 5 GiB free; clean reviewed artifacts before starting another test')
    if free < 50 * 1024**3:
        print('Storage warning: %.1f GiB free; close completed artifacts before large captures' %
              (free / 1024**3), file=sys.stderr)
    run = root / uuid.uuid4().hex
    staging = root / ('.new-' + run.name)
    staging.mkdir()
    (staging / 'work').mkdir(); (staging / 'evidence').mkdir()
    work, evidence = run / 'work', run / 'evidence'
    argv = [part.replace('{work}', str(work)).replace('{evidence}', str(evidence)) for part in command]
    r = dict(id=run.name, task=task, state='running', pid=os.getpid(), started_at=time.time(),
             hold=hold or None, command=argv, run_identity=identity(staging), work_identity=identity(staging / 'work'))
    write(staging / 'run.json', r)
    staging.rename(run)  # Publish a complete record atomically to concurrent sweeps.
    print('Local test run: ' + str(run), flush=True)
    child, code = None, 127
    old_handlers = {}
    def interrupt(signum, frame):
        raise KeyboardInterrupt
    try:
        for sig in (signal.SIGINT, signal.SIGTERM):
            old_handlers[sig] = signal.signal(sig, interrupt)
        env = dict(os.environ, QIUJI_TEST_WORK=str(work), QIUJI_TEST_EVIDENCE=str(evidence),
                   QIUJI_TEST_RUN_ID=run.name)
        with (evidence / 'command.log').open('wb') as log:
            child = subprocess.Popen(argv, env=env, stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
            code = child.wait()
    except KeyboardInterrupt:
        code = 130
        if child and child.poll() is None:
            os.killpg(child.pid, signal.SIGTERM)
            try:
                child.wait(timeout=10)
            except subprocess.TimeoutExpired:
                os.killpg(child.pid, signal.SIGKILL); child.wait()
    except OSError as exc:
        (evidence / 'launch-error.txt').write_text(str(exc))
    finally:
        for sig, handler in old_handlers.items():
            signal.signal(sig, handler)
        with locked(run):
            r = record(run)  # A concurrent protect must survive completion.
            r.update(exit_code=code, ended_at=time.time(), state='complete' if code == 0 else 'failed')
            try:
                r['evidence_sha256'] = fingerprint(evidence)
            except (ValueError, OSError) as exc:
                r.update(state='evidence-error', cleanup_deferred=str(exc))
            write(run / 'run.json', r)
    r = reclaim(run)
    with (evidence / 'command.log').open('rb') as log:
        log.seek(max(0, log.seek(0, 2) - 8000))
        print(log.read().decode(errors='replace'), end='')
    print('\nLocal workspace: ' + r['state'] + '; evidence: ' + str(evidence), flush=True)
    if r.get('cleanup_deferred'):
        print('Cleanup deferred: ' + r['cleanup_deferred'], file=sys.stderr)
    return code if code >= 0 else 128 - code


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--root', type=Path, default=DEFAULT_ROOT)
    commands = p.add_subparsers(dest='action', required=True)
    run = commands.add_parser('run')
    run.add_argument('--task', required=True)
    run.add_argument('--hold', default='', help='Keep work for review; provide a concrete reason')
    run.add_argument('command', nargs=argparse.REMAINDER)
    for name in ['protect', 'complete']:
        c = commands.add_parser(name)
        c.add_argument('--id', required=True)
        c.add_argument('--reason', required=True)
    commands.add_parser('cleanup')
    commands.add_parser('status')
    commands.add_parser('storage-status')
    ep = commands.add_parser('evidence-plan')
    ep.add_argument('--id', required=True)
    ep.add_argument('--paths', type=Path, required=True, help='JSON array of reviewed intermediate files')
    ep.add_argument('--reason', required=True)
    ep.add_argument('--days', type=int, default=30)
    ec = commands.add_parser('evidence-cleanup')
    ec.add_argument('--apply', action='store_true')
    a = p.parse_args(argv)
    root = checked(a.root)
    if a.action == 'run':
        command = a.command[1:] if a.command[:1] == ['--'] else a.command
        return execute(root, a.task, command, a.hold)
    if a.action == 'storage-status':
        print(json.dumps(storage_status(root), ensure_ascii=False, indent=2))
        return 0
    if a.action == 'evidence-plan':
        if not re.fullmatch(r'[0-9a-f]{32}', a.id):
            raise ValueError('Invalid run ID')
        result = evidence_plan(checked(root / a.id), json.loads(a.paths.read_text()), a.reason, a.days)
        print(json.dumps({k: v for k, v in result.items() if k not in ['expected', 'targets']}, ensure_ascii=False))
        return 0
    if a.action == 'evidence-cleanup':
        result = retention_sweep(root, a.apply)
    elif a.action in ['protect', 'complete']:
        if not re.fullmatch(r'[0-9a-f]{32}', a.id):
            raise ValueError('Invalid run ID')
        result = change(checked(root / a.id), a.action, a.reason)
    elif a.action == 'cleanup':
        result = sweep(root)
    else:
        result = [record(checked(x)) for x in root.iterdir() if re.fullmatch(r'[0-9a-f]{32}', x.name)] if root.exists() else []
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (ValueError, OSError, RuntimeError) as exc:
        print('ERROR: ' + str(exc), file=sys.stderr)
        sys.exit(1)
