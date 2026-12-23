import pathlib
import hashlib
import tempfile
import unittest
import io
import subprocess
from unittest.mock import patch

import common
import exchange
import mac_worker as mac


class BackupChecks(unittest.TestCase):
    def test_port_exhaustion_retries_same_pinned_ssh_with_new_source_port(self):
        host = mac.TARGET.split('@')[-1]
        error = subprocess.CalledProcessError(255, ['ssh'], stderr=(
            f"ssh: connect to host {host} port 22: Can't assign requested address\r\n").encode())
        with patch.object(mac.subprocess,'run',side_effect=[
                error, subprocess.CompletedProcess([],0,stdout=b'{}')]) as run:
            self.assertEqual(mac.remote('status'), b'{}')
        normal, fallback = [call.args[0] for call in run.call_args_list]
        self.assertTrue(all(call.kwargs['start_new_session'] for call in run.call_args_list))
        self.assertIn('ControlMaster=auto', normal)
        self.assertIn(str(mac.ROOT/'backup.sock'), normal)
        self.assertIn('StrictHostKeyChecking=yes', normal)
        self.assertIn('UserKnownHostsFile='+str(mac.ROOT/'known_hosts'), normal)
        self.assertEqual(normal[-2:], [mac.TARGET,'status'])
        self.assertEqual(fallback[:1]+fallback[3:], normal)
        self.assertEqual(fallback[1], '-o')
        self.assertRegex(fallback[2], r'^ProxyCommand=/usr/bin/nc -G 8 -p [0-9]+ %h %p$')
        self.assertIn(int(fallback[2].split()[-3]),range(32768,49152))

    def test_no_network_fallback_on_host_key_auth_or_remote_failure(self):
        for code,reason in [(255,b'Host key verification failed.'),
                            (255,b'Permission denied (publickey).'),
                            (1,b'archive changed; refresh manifest')]:
            error = subprocess.CalledProcessError(code,['ssh'],stderr=reason)
            with self.subTest(reason=reason), patch.object(mac.subprocess,'run',side_effect=error) as run:
                with self.assertRaises(subprocess.CalledProcessError):
                    mac.remote('status')
                run.assert_called_once()

    def test_append_json_event_is_bounded(self):
        with tempfile.TemporaryDirectory() as temp:
            path = pathlib.Path(temp) / 'events.json'
            for index in range(3):
                common.append_json_event(path, {'id': index}, limit=2)
            self.assertEqual(common.read_json(path), [{'id': 1}, {'id': 2}])

    def test_named_archives_expire_at_boundary(self):
        now = 1800000000
        with tempfile.TemporaryDirectory() as temp:
            root = pathlib.Path(temp)
            def name(kind, age, seq=2):
                return f'{kind}-{now-age}-{seq}.cms'
            keep = [name('proof',15*common.DAY), name('full',40*common.DAY)]
            expired = [name('full',30*common.DAY), name('proof',7*common.DAY)]
            remain = keep+[name('full',30*common.DAY-1),name('proof',7*common.DAY-1),'recovery.cms','not-a-backup']
            for f in expired+remain:
                (root/f).touch()
            (root/name('proof',9*common.DAY)).symlink_to(root/'recovery.cms')
            self.assertEqual(common.prune(root,set(keep),30,7,now),2)
            self.assertTrue(all((root/f).exists() for f in remain))
            self.assertTrue(all(not (root/f).exists() for f in expired))
            self.assertTrue((root/name('proof',9*common.DAY)).is_symlink())

    def test_daily_boundary(self):
        boundary = common.dt.datetime(2026,11,11,3,15,tzinfo=common.BJT).timestamp()
        self.assertNotEqual(common.period(boundary-1),common.period(boundary))
        self.assertEqual(common.period(boundary),common.period(boundary+86400-1))

    def test_monitor_thresholds(self):
        now=1800000000
        full={'name':'full-new','captured':now}
        proof={'name':'proof-new','captured':now}
        manifest={'full':full,'proof':proof,'tick':now}
        ack={'pulse':{'at':now},'proof':{'name':'proof-new','at':now},'full':{'name':'full-new','at':now}}
        self.assertEqual(exchange.health(manifest,ack,now),[])
        ack['proof']={'name':'proof-old','at':now-601}
        self.assertIn('注销记录超过 10 分钟未收到异机回执',exchange.health(manifest,ack,now))
        ack['pulse']['at']=now-601
        self.assertIn('Mac mini 超过 10 分钟未连接',exchange.health(manifest,ack,now))
        manifest.update(tick=now-241,error='read failure')
        self.assertIn('云端定时任务超过 4 分钟未更新',exchange.health(manifest,ack,now))
        self.assertIn('云端备份生成失败',exchange.health(manifest,ack,now))

    def test_bad_ciphertext_cannot_replace_local_copy(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(mac,'ARCHIVES',pathlib.Path(temp)):
            name='full-1794283525-2.cms'
            target=pathlib.Path(temp)/name
            target.write_bytes(b'old')
            meta=dict(name=name,size=5,sha256='a'*64,seq=2,identity='sample',hash='b'*64,captured=1794283525)
            usage = type('Usage', (), {'free': mac.MIN_FREE_BYTES + 1024})()
            with patch.object(mac.shutil,'disk_usage',return_value=usage), \
                 patch.object(mac,'remote',side_effect=lambda *args,output: output.write(b'wrong')) as remote:
                with self.assertRaises(ValueError):
                    mac.receive(meta,{})
                remote.assert_called_once()
            self.assertEqual(target.read_bytes(),b'old')
            self.assertEqual(list(target.parent.iterdir()),[target])

    def test_low_disk_space_blocks_large_archive_before_download(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(mac, 'ARCHIVES', pathlib.Path(temp)):
            name='full-1794283525-2.cms'
            meta=dict(name=name,size=mac.SMALL_ARCHIVE_BYTES+1,sha256='a'*64,seq=2,identity='sample',hash='b'*64,captured=1794283525)
            usage = type('Usage', (), {'free': mac.MIN_FREE_BYTES - 1})()
            with patch.object(mac.shutil, 'disk_usage', return_value=usage), patch.object(mac, 'remote') as remote:
                with self.assertRaisesRegex(OSError, '至少 20 GiB'):
                    mac.receive(meta,{})
            remote.assert_not_called()

    def test_small_backup_under_pressure_verifies_before_ack(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(mac,'ROOT',pathlib.Path(temp)), \
             patch.object(mac,'ARCHIVES',pathlib.Path(temp)):
            payload = b'valid'
            name = 'full-1794283525-2.cms'
            digest = hashlib.sha256(payload).hexdigest()
            meta=dict(name=name,size=len(payload),sha256=digest,seq=2,identity='sample',hash='b'*64,captured=1794283525)
            low = type('Usage', (), {'free':mac.MIN_FREE_BYTES-1})()
            insufficient = type('Usage', (), {'free':mac.MIN_RESERVE_BYTES+len(payload)-1})()
            target = pathlib.Path(temp)/name
            target.write_bytes(b'old')
            for space, data, error in [([insufficient],payload,OSError), ([low,insufficient],payload,OSError),
                                       ([low],payload+b'x',ValueError), ([low,low],b'wrong',ValueError)]:
                with patch.object(mac.shutil,'disk_usage',side_effect=space), \
                     patch.object(mac,'remote',return_value=data) as remote:
                    with self.assertRaises(error):
                        mac.receive_and_ack('full',meta,{})
                    self.assertEqual(target.read_bytes(),b'old')
                    self.assertEqual([c.args[0] for c in remote.call_args_list],
                                     [] if space[0] is insufficient else ['get'])
                    self.assertEqual(list(target.parent.iterdir()),[target])
            with patch.object(mac.shutil,'disk_usage',return_value=low), \
                 patch.object(mac,'remote',return_value=payload) as remote:
                mac.receive_and_ack('full',meta,{})
                self.assertEqual(target.read_bytes(),payload)
                self.assertEqual(common.read_json(mac.ROOT/'verified.json')['full']['sha256'],digest)
                self.assertEqual([c.args for c in remote.call_args_list],[('get',name),('ack',name,digest)])

    def test_low_space_warning_throttled_separately_from_backup_failure(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(mac,'ROOT',pathlib.Path(temp)), \
             patch.object(mac.shutil,'disk_usage') as usage, patch.object(mac,'banner') as banner:
            usage.return_value.free = mac.MIN_FREE_BYTES-1
            mac.warn_low_space()
            mac.warn_low_space()
            banner.assert_called_once()
            self.assertFalse((mac.ROOT/'status.json').exists())
            usage.return_value.free = mac.MIN_FREE_BYTES
            mac.warn_low_space()
            self.assertFalse((mac.ROOT/'space-warning.json').exists())

    def test_remote_get_retries_and_truncates_partial_output(self):
        payload = b'complete'
        failures = [subprocess.CalledProcessError(1, ['ssh'], stderr=b'temporary network'),
                    subprocess.CalledProcessError(1, ['ssh'], stderr=b'temporary network')]
        def fake_remote(*args, output=subprocess.PIPE):
            if failures:
                output.write(b'partial')
                raise failures.pop(0)
            output.write(payload)
        with patch.object(mac, 'remote', side_effect=fake_remote), patch.object(mac.time, 'sleep') as sleep:
            target = io.BytesIO()
            mac.remote_get_retry('full-1794283525-2.cms', target)
        self.assertEqual(target.getvalue(), payload)
        self.assertEqual(sleep.call_count, 2)

    def test_notification_throttle_and_recovery(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(mac,'banner') as banner:
            state=pathlib.Path(temp)/'status.json'
            mac.notify(['异常'],state)
            mac.notify(['异常'],state)
            mac.notify([],state)
            mac.notify([],state)
            self.assertEqual(banner.call_count,2)
            self.assertIn('恢复',banner.call_args.args[0])

    def test_offline_alert_delivered_once_on_reconnect(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(mac,'banner') as banner:
            state=pathlib.Path(temp)/'status.json'
            incident={'at':1794283387,'issues':['Mac mini 超过 10 分钟未连接']}
            mac.notify([],state,incidents=[incident])
            mac.notify([],state,incidents=[incident])
            self.assertEqual(banner.call_count,1)
            self.assertIn('当前已恢复',banner.call_args.args[0])


if __name__=='__main__':
    unittest.main()
