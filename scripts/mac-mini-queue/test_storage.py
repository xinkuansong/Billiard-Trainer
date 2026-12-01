import ctypes
import errno
import importlib.util
import os
from pathlib import Path
import sys
import subprocess
import tempfile
import unittest
from unittest.mock import patch, Mock

spec = importlib.util.spec_from_file_location('storage_queue', Path(__file__).resolve().parents[1] / 'mac_mini_queue.py')
q = importlib.util.module_from_spec(spec)
spec.loader.exec_module(q)


class CopyStorageTests(unittest.TestCase):
    def test_real_copy_keeps_bytes_metadata_and_mutations_independent(self):
        with tempfile.TemporaryDirectory() as tmp:
            src, dst = Path(tmp)/'source', Path(tmp)/'copy'
            src.write_bytes(os.urandom(200000)); src.chmod(0o755)
            os.utime(src, ns=(1700000000000000000, 1700000000000000000))
            if sys.platform == 'darwin':
                subprocess.run(['xattr', '-w', 'com.cuephys.test', 'metadata', str(src)], check=True)
            q.copy_file(src, dst)
            self.assertNotEqual(src.stat().st_ino, dst.stat().st_ino)
            self.assertEqual(src.read_bytes(), dst.read_bytes())
            self.assertEqual(src.stat().st_mode, dst.stat().st_mode)
            self.assertEqual(src.stat().st_mtime_ns, dst.stat().st_mtime_ns)
            if sys.platform == 'darwin':
                self.assertEqual(subprocess.check_output(['xattr', '-p', 'com.cuephys.test', str(dst)]).strip(), b'metadata')
            before = src.read_bytes()
            with dst.open('r+b') as f: f.write(b'changed')
            self.assertEqual(src.read_bytes(), before)
            dst_before = dst.read_bytes()
            with src.open('r+b') as f: f.write(b'original changed')
            self.assertEqual(dst.read_bytes(), dst_before)

    def test_refuses_existing_destination_and_symlink_source(self):
        with tempfile.TemporaryDirectory() as tmp:
            src, dst, link = (Path(tmp)/s for s in ['source','copy','link'])
            src.write_text('source');dst.write_text('keep');link.symlink_to(src)
            with self.assertRaises(FileExistsError): q.copy_file(src, dst)
            with self.assertRaises(ValueError): q.copy_file(link, Path(tmp)/'new')
            self.assertEqual(dst.read_text(), 'keep')

    def test_frozen_commit_bytes_win_over_a_changed_live_checkout(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo, frozen = Path(tmp)/'repo', Path(tmp)/'frozen'
            repo.mkdir(); frozen.mkdir()
            original = repo/'large'; target = frozen/'large'
            target.write_bytes(b'A'*200000); original.write_bytes(b'B'*200000)
            q.share_unchanged_inputs(repo, frozen)
            self.assertEqual(target.read_bytes(), b'A'*200000)
            original.write_bytes(b'A'*200000)
            q.share_unchanged_inputs(repo, frozen)
            self.assertEqual(target.read_bytes(), b'A'*200000)
            self.assertNotEqual(target.stat().st_ino, original.stat().st_ino)
            with original.open('r+b') as f: f.write(b'B')
            self.assertEqual(target.read_bytes(), b'A'*200000)

    def test_cross_volume_fallback_but_not_disk_full(self):
        with tempfile.TemporaryDirectory() as tmp:
            src=Path(tmp)/'source';src.write_text('source')
            lib=Mock();lib.clonefile.return_value=-1
            with patch.object(q.sys, 'platform', 'darwin'), patch.object(q.ctypes, 'CDLL', return_value=lib):
                with patch.object(q.ctypes, 'get_errno', return_value=errno.EXDEV):
                    q.copy_file(src, Path(tmp)/'fallback')
                self.assertEqual((Path(tmp)/'fallback').read_text(), 'source')
                with patch.object(q.ctypes, 'get_errno', return_value=errno.ENOSPC):
                    with self.assertRaises(OSError): q.copy_file(src, Path(tmp)/'full')
                self.assertFalse((Path(tmp)/'full').exists())
