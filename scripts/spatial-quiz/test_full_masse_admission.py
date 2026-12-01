"""Admission guard tests using the frozen real audit, writing only temporary banks."""
import copy
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location('admission', Path(__file__).with_name('admit_full_masse.py'))
admission = importlib.util.module_from_spec(spec)
spec.loader.exec_module(admission)
SOURCE_TASK = admission.TASK


class AdmissionGuards(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        admission.TASK = root / 'task'
        admission.BANK = root / 'bank'
        admission.TASK.mkdir(); admission.BANK.mkdir()
        for name in ['snapshot','identity.json','candidates.json','provenance.json']:
            (admission.TASK/name).symlink_to(SOURCE_TASK/name)
        for name in ['masse.json.gz','masse-manifest.json','jump.json.gz','jump-manifest.json']:
            (admission.BANK/name).write_bytes((SOURCE_TASK/'snapshot'/('previous-'+name)).read_bytes())
        self.audit = json.loads((SOURCE_TASK/'audit.json').read_bytes())
        self.before = {p.name:p.read_bytes() for p in admission.BANK.iterdir()}

    def reject(self):
        admission.save(admission.TASK/'audit.json', self.audit)
        with self.assertRaises(AssertionError):
            admission.admit()
        self.assertEqual(self.before, {p.name:p.read_bytes() for p in admission.BANK.iterdir()})

    def test_partial_audit_is_rejected_without_writes(self):
        self.audit['completed'] -= 1
        self.reject()

    def test_wrong_candidate_identity_is_rejected_without_writes(self):
        self.audit['fingerprint'] = '0'*64
        self.reject()

    def test_duplicate_or_missing_row_is_rejected_without_writes(self):
        self.audit['rows'][-1] = copy.deepcopy(self.audit['rows'][0])
        self.reject()

    def test_unplayable_accepted_reference_is_rejected_without_writes(self):
        row = next(r for r in self.audit['rows'] if r['accepted'])
        row['playable'] = False
        self.reject()

    def test_false_aggregate_is_rejected_without_writes(self):
        self.audit['failed'] += 1
        self.reject()

    def test_valid_complete_audit_admits_only_accepted_questions(self):
        import gzip
        admission.save(admission.TASK/'audit.json', self.audit)
        admission.admit()
        questions = json.loads(gzip.decompress((admission.BANK/'masse.json.gz').read_bytes()))
        self.assertEqual({q['id'] for q in questions}, {r['id'] for r in self.audit['rows'] if r['accepted']})
        for name in ['jump.json.gz','jump-manifest.json']:
            self.assertEqual((admission.BANK/name).read_bytes(), self.before[name])


if __name__ == '__main__':
    unittest.main()
