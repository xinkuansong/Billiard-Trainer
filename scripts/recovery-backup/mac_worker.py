#!/usr/bin/python3
import argparse
import datetime as dt
import fcntl
import json
import os
import pathlib
import secrets
import shutil
import subprocess
import sys
import tempfile
import time

from common import NAME, append_json_event, atomic_json, checksum, prune, read_json, sync_dir

ROOT = pathlib.Path.home()/'.local/share/cuephys-backups/managed'
ARCHIVES = ROOT/'archives'
TARGET = 'cuephysbackup@106.54.3.210'
MIN_FREE_BYTES = 20 * 1024**3
MIN_RESERVE_BYTES = 2 * 1024**3
SMALL_ARCHIVE_BYTES = 8 * 1024**2
REMOTE_RETRY_DELAYS = (2, 5)
ATTEMPTS = ROOT/'attempts.json'


def error_detail(error):
    stderr = getattr(error, 'stderr', b'')
    if isinstance(stderr, bytes):
        stderr = stderr.decode('utf-8', 'replace')
    return {'type': type(error).__name__, 'message': str(error).strip()[-1000:],
            'stderr': str(stderr).strip()[-1000:]}


def remote(*args, output=subprocess.PIPE):
    command = [
        '/usr/bin/ssh','-F','/dev/null','-T','-o','BatchMode=yes','-o','IdentitiesOnly=yes',
        '-S',str(ROOT/'backup.sock'),'-o','ControlMaster=auto','-o','ControlPersist=180',
        '-o','StrictHostKeyChecking=yes','-o','UserKnownHostsFile='+str(ROOT/'known_hosts'),
        '-o','ConnectTimeout=8','-o','ServerAliveInterval=10','-o','ServerAliveCountMax=2',
        '-i',ROOT/'transport-key',TARGET,*args
    ]

    def run(cmd):
        # launchd reaps the worker's process group at exit. The SSH master
        # and its optional nc transport must share a separate session.
        return subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=output,
                              stderr=subprocess.PIPE, timeout=300, check=True,
                              start_new_session=True, env=dict(os.environ, LC_ALL='C')).stdout

    try:
        return run(command)
    except subprocess.CalledProcessError as error:
        # Only retry a local TCP allocation failure before the SSH handshake.
        host = TARGET.split('@')[-1]
        message = f"ssh: connect to host {host} port 22: Can't assign requested address"
        if error.returncode != 255 or message.encode() not in (error.stderr or b'').splitlines():
            raise
        # macOS ephemeral ports are 49152..65535. Bind a random unprivileged
        # source port below that pool. SSH still authenticates the same peer.
        port = 32768 + secrets.randbelow(16384)
        proxy = f'ProxyCommand=/usr/bin/nc -G 8 -p {port} %h %p'
        return run(command[:1] + ['-o',proxy] + command[1:])


def remote_retry(*args):
    for attempt in range(len(REMOTE_RETRY_DELAYS) + 1):
        try:
            return remote(*args)
        except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired):
            if attempt >= len(REMOTE_RETRY_DELAYS):
                raise
            time.sleep(REMOTE_RETRY_DELAYS[attempt])


def remote_get_retry(name, file):
    for attempt in range(len(REMOTE_RETRY_DELAYS) + 1):
        file.seek(0)
        file.truncate(0)
        try:
            remote('get', name, output=file)
            return
        except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired):
            if attempt >= len(REMOTE_RETRY_DELAYS):
                raise
            time.sleep(REMOTE_RETRY_DELAYS[attempt])


def verify_meta(meta, kind):
    match = NAME.fullmatch(meta['name'])
    if not match or match[1] != kind or int(match[2]) != meta['captured'] or int(match[3]) != meta['seq']:
        raise ValueError('归档标识无效')
    if meta['size'] <= 0 or len(meta['sha256']) != 64:
        raise ValueError('归档摘要无效')


def receive(meta, previous):
    name = meta['name']
    destination = ARCHIVES/name
    if previous and (meta['identity'] != previous['identity'] or meta['seq'] < previous['seq']
                     or meta['captured'] < previous['captured']
                     or (meta['seq'] == previous['seq'] and meta['hash'] != previous['hash'])):
        raise ValueError('云端恢复点回退，保留原有备份')
    # Rehash newly obtained or changed files and periodically recheck unchanged files.
    if destination.is_file() and destination.stat().st_size == meta['size']:
        if (previous and previous['name'] == name and previous.get('mtime') == destination.stat().st_mtime_ns
                and time.time()-previous.get('verified',0) < 86400):
            return previous
        if checksum(destination) == meta['sha256']:
            return dict(meta, verified=int(time.time()), mtime=destination.stat().st_mtime_ns)
    free = shutil.disk_usage(ARCHIVES).free
    required = meta['size'] + MIN_RESERVE_BYTES
    if free < required:
        raise OSError('备份空间不足，写入后需保留至少 2 GiB 可用空间')
    small = free < MIN_FREE_BYTES
    if small and meta['size'] > SMALL_ARCHIVE_BYTES:
        raise OSError('超过 8 MiB 的备份需至少 20 GiB 可用空间')
    with tempfile.NamedTemporaryFile(dir=ARCHIVES, prefix='.receiving-', delete=False) as file:
        pending = pathlib.Path(file.name)
        try:
            if small:
                # Only write a size-checked small ciphertext under disk pressure.
                payload = remote_retry('get', name)
                if len(payload) != meta['size']:
                    raise ValueError('密文传输长度不符')
                if shutil.disk_usage(ARCHIVES).free < required:
                    raise OSError('下载期间可用空间不足，保留已有备份')
                file.write(payload)
            else:
                remote_get_retry(name, file)
            file.flush()
            os.fsync(file.fileno())
            if pending.stat().st_size != meta['size'] or checksum(pending) != meta['sha256']:
                raise ValueError('密文传输校验失败')
            os.replace(pending, destination)
            sync_dir(ARCHIVES)
        finally:
            pending.unlink(missing_ok=True)
    return dict(meta, verified=int(time.time()), mtime=destination.stat().st_mtime_ns)


def receive_and_ack(kind, meta, saved):
    verify_meta(meta, kind)
    saved[kind] = receive(meta, saved.get(kind))
    atomic_json(ROOT/'verified.json', saved)
    remote_retry('ack',meta['name'],meta['sha256'])


def backup():
    for pending in ARCHIVES.glob('.receiving-*'):
        if pending.is_file() and not pending.is_symlink():
            pending.unlink()
    remote_retry('pulse')
    manifest = json.loads(remote_retry('status'))['manifest']
    saved = read_json(ROOT/'verified.json', {})
    issues = []
    backup.last_details = []
    for kind, label in [('proof','注销记录'), ('full','业务库')]:
        try:
            meta = manifest[kind]
            try:
                receive_and_ack(kind, meta, saved)
            except subprocess.CalledProcessError:
                # The server may publish a newer generation during download or ACK.
                current = json.loads(remote_retry('status'))['manifest'][kind]
                if current['name'] == meta['name']:
                    raise
                receive_and_ack(kind, current, saved)
        except Exception as error:
            issues.append(label+'传输或确认失败（'+type(error).__name__+'）')
            backup.last_details.append({'kind': kind, **error_detail(error)})
    if 'full' in saved and 'proof' in saved:
        # Protect the latest verified recovery pair during an extended outage.
        keep = {saved[k]['name'] for k in ('full','proof')}
        prune(ARCHIVES, keep, 30, 7)
    return issues


def banner(message):
    script = 'on run argv\n display notification (item 1 of argv) with title "CuePhys 备份"\nend run'
    subprocess.run(['/usr/bin/osascript','-e',script,message], check=True, capture_output=True, timeout=12)


def warn_low_space():
    statefile = ROOT/'space-warning.json'
    now = int(time.time())
    if shutil.disk_usage(ARCHIVES).free < MIN_FREE_BYTES:
        if now - read_json(statefile, {}).get('notified', 0) >= 86400:
            banner('Mac mini 可用空间低于 20 GiB，当前仅接收不超过 8 MiB 的备份。请留出空间。')
            atomic_json(statefile, {'notified': now})
    else:
        statefile.unlink(missing_ok=True)


def notify(issues, statefile, *, test=False, incidents=()):
    now = int(time.time())
    state = read_json(statefile, {})
    reported = state.get('reported', state.get('issues', []))
    seen = state.get('incident_at', 0)
    missed = [event for event in incidents if event['at'] > seen]
    due = issues != reported or (issues and now-state.get('notified',0) >= 3600)
    state.update(at=now, issues=issues)
    if due or (missed and not issues):
        body = '；'.join(issues) if issues else '备份连接和异机回执已恢复'
        if missed and not issues:
            event = missed[-1]
            when = dt.datetime.fromtimestamp(event['at']).strftime('%m-%d %H:%M')
            body = when+' 曾发生：'+'；'.join(event['issues'])+'。当前已恢复。'
        try:
            banner(('演练 · ' if test else '')+body)
        except (OSError,subprocess.SubprocessError) as error:
            state['reported'] = reported
            state['notification_error'] = type(error).__name__
            atomic_json(statefile, state)
            raise
        state.update(notified=now, reported=issues)
        state.pop('notification_error',None)
    if missed:
        state['incident_at'] = missed[-1]['at']
    atomic_json(statefile, state)


def tick(role, local_pull=False):
    issues = []
    if role == 'pull':
        started = int(time.time())
        try:
            issues.extend(backup())
        except Exception as error:
            issues.append('Mac mini 无法取得备份（'+type(error).__name__+'）')
            details = [error_detail(error)]
        else:
            details = getattr(backup, 'last_details', [])
        finished = int(time.time())
        status = {'at': finished, 'started': started, 'duration': finished-started, 'issues': issues}
        if details:
            status['details'] = details
        atomic_json(ROOT/'pull-status.json', status)
        append_json_event(ATTEMPTS, {'at': finished, 'role': role, 'ok': not issues,
                                     'duration': finished-started, 'issues': issues,
                                     'details': details}, limit=100)
        return bool(issues)
    if local_pull:
        state = read_json(ROOT/'pull-status.json', {})
        issues.extend(state.get('issues', []))
        if time.time()-state.get('at',0) > 600:
            issues.append('本机备份进程超过 10 分钟未完成检查')
    incidents = []
    try:
        server = json.loads(remote_retry('status'))
        issues.extend(server['issues'])
        incidents = server.get('incidents', [])
    except Exception as error:
        issues.append('无法联系腾讯云备份监控（'+type(error).__name__+'）')
    notify(issues,ROOT/'status.json',incidents=incidents)
    if local_pull and not issues:
        warn_low_space()
    return bool(issues)


if __name__ == '__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('role',choices=['pull','observe'])
    parser.add_argument('--local-pull',action='store_true')
    parser.add_argument('--test-alert',action='store_true')
    args=parser.parse_args()
    os.umask(0o077)
    with (ROOT/(args.role+'.lock')).open('a') as lock:
        try:
            fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        except BlockingIOError:
            sys.exit(0)
        if args.test_alert:
            notify(['模拟：注销记录超过 10 分钟未收到异机回执'],ROOT/'test-status.json',test=True)
        else:
            sys.exit(int(tick(args.role,args.local_pull)))
