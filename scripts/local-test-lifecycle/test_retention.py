import importlib.util
import json
import os
from pathlib import Path
import shutil
import tempfile
import time
import sys
from types import SimpleNamespace
import unittest
from unittest.mock import patch

spec=importlib.util.spec_from_file_location('retention_lifecycle',Path(__file__).resolve().parents[1]/'local_test_lifecycle.py')
l=importlib.util.module_from_spec(spec);spec.loader.exec_module(l)

class RetentionTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.root=Path(self.tmp.name).resolve()
        self.run=self.root/('a'*32);self.ev=self.run/'evidence';self.ev.mkdir(parents=True)
        for name in ['command.log','final.json','failure.png','intermediate.png','old.mp4']:
            (self.ev/name).write_text(name)
        l.write(self.run/'run.json',dict(id=self.run.name,run_identity=l.identity(self.run),state='reclaimed',hold=None,exit_code=0,evidence_sha256=l.fingerprint(self.ev)))
        self.real_activity=l.activity
        self.activity=patch.object(l,'activity');self.mock_activity=self.activity.start()
    def tearDown(self):
        self.activity.stop();self.tmp.cleanup()
    def plan(self,days=0):
        return l.evidence_plan(self.run,['intermediate.png','old.mp4'],'superseded passed iteration; final report and failure screenshot retained',days)
    def test_preview_expiry_exact_deletion_idempotency(self):
        self.plan(30);self.assertEqual(l.retire_evidence(self.run,True)['retention'],'waiting')
        p=self.run/'evidence-retention.json';d=json.loads(p.read_text());d['not_before']=0;l.write(p,d)
        self.assertEqual(l.retire_evidence(self.run)['retention'],'eligible')
        self.assertTrue((self.ev/'old.mp4').exists())
        self.assertEqual(l.retire_evidence(self.run,True)['retention'],'retired')
        self.assertEqual(set(l.fingerprint(self.ev)),{'command.log','final.json','failure.png'})
        self.assertEqual(l.record(self.run)['evidence_sha256'],l.fingerprint(self.ev))
        self.assertEqual(l.retire_evidence(self.run,True)['retention'],'retired')
    def test_changed_retained_evidence_blocks_every_deletion(self):
        self.plan();(self.ev/'final.json').write_text('changed')
        with self.assertRaisesRegex(ValueError,'changed'):l.retire_evidence(self.run,True)
        self.assertTrue((self.ev/'old.mp4').exists())
    def test_added_evidence_blocks(self):
        self.plan();(self.ev/'new.png').write_text('new')
        with self.assertRaises(ValueError):l.retire_evidence(self.run,True)
    def test_active_or_held_or_failed_runs_are_never_deleted(self):
        self.plan();self.mock_activity.side_effect=RuntimeError('busy')
        with self.assertRaises(RuntimeError):l.retire_evidence(self.run,True)
        self.mock_activity.side_effect=None;l.change(self.run,'protect','review reopened')
        with self.assertRaises(ValueError):l.retire_evidence(self.run,True)
        l.change(self.run,'complete','review finished');r=l.record(self.run);r['exit_code']=1;l.write(self.run/'run.json',r)
        with self.assertRaises(ValueError):l.retire_evidence(self.run,True)
        self.assertTrue((self.ev/'old.mp4').exists())
    def test_raw_results_traversal_and_symlinks_rejected(self):
        for paths in [['../outside'],['/tmp/outside'],['command.log'],['missing'],['old.mp4','old.mp4']]:
            with self.assertRaises(ValueError):l.evidence_plan(self.run,paths,'reason',0)
        (self.ev/'tests.xcresult').mkdir();(self.ev/'tests.xcresult/data').write_text('raw')
        r=l.record(self.run);r['evidence_sha256']=l.fingerprint(self.ev);l.write(self.run/'run.json',r)
        with self.assertRaises(ValueError):l.evidence_plan(self.run,['tests.xcresult/data'],'reason',0)
        (self.ev/'link').symlink_to(self.ev/'old.mp4')
        with self.assertRaises(ValueError):self.plan()
    def test_replaced_directory_identity_blocks(self):
        self.plan();r=l.record(self.run);r['run_identity'][1]+=1;l.write(self.run/'run.json',r)
        with self.assertRaises(ValueError):l.retire_evidence(self.run,True)
    def test_partial_unlink_resumes_without_losing_remaining_evidence(self):
        self.plan();unlink=Path.unlink
        def interrupted(p,*a,**kw):
            if p.name=='old.mp4':raise OSError('interrupted')
            return unlink(p,*a,**kw)
        with patch.object(Path,'unlink',interrupted):
            with self.assertRaises(OSError):l.retire_evidence(self.run,True)
        self.assertFalse((self.ev/'intermediate.png').exists())
        self.assertEqual(l.retire_evidence(self.run,True)['retention'],'retired')
        self.assertTrue((self.ev/'failure.png').exists())
    def test_unregistered_runs_are_untouched(self):
        self.assertEqual(l.retention_sweep(self.root,True),[])
        self.assertTrue((self.ev/'old.mp4').exists())
    def test_future_plan_does_not_rehash_gigabytes_on_every_new_run(self):
        self.plan(30)
        with patch.object(l,'fingerprint',side_effect=AssertionError('unnecessary rehash')):
            self.assertEqual(l.retire_evidence(self.run,True)['retention'],'waiting')
    def test_next_owned_run_automatically_applies_due_reviewed_plan(self):
        self.plan()
        self.assertEqual(l.execute(self.root,'next',[sys.executable,'-c','print("done")']),0)
        self.assertFalse((self.ev/'old.mp4').exists())
        self.assertTrue((self.ev/'final.json').exists())
    def test_other_process_state_lock_still_blocks(self):
        opened=SimpleNamespace(returncode=0,stderr='',stdout='p99999999\nn'+str(self.run/'state.lock')+'\n')
        with patch.object(l.subprocess,'run',return_value=opened), patch.object(l.subprocess,'check_output',return_value=''):
            with self.assertRaisesRegex(RuntimeError,'referenced'):self.real_activity(self.run)
    def test_real_activity_allows_only_our_own_state_lock(self):
        self.plan()
        with patch.object(l,'activity',self.real_activity):
            self.assertEqual(l.retire_evidence(self.run,True)['retention'],'retired')
    def test_new_test_is_blocked_when_space_is_critically_low(self):
        usage=shutil._ntuple_diskusage(100,99,1)
        with patch.object(l.shutil,'disk_usage',return_value=usage):
            with self.assertRaisesRegex(RuntimeError,'5 GiB'):l.execute(self.root,'new',['not-started'])
