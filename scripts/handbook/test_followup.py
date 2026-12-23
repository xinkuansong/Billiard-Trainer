"""Pending categories are orthogonal to source review and edition history."""
import csv, io, json, sys, unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import followup, test_workflow


class Routing(unittest.TestCase):
    def test_snapshot_keeps_old_classification_and_all_six_reasons(self):
        entries = [('guide.V03', followup.TECH), ('inventory.releasecheck.r03', followup.PRODUCT),
                   ('fps', followup.DEVICE), ('pro.recheck', followup.MATERIAL),
                   ('inventory.releasecheck.r12', followup.RELEASE), ('release', followup.RECEIPT)]
        data = dict(items=[dict(id=key, state='待核') for key,_ in entries], stale=[])
        data['items'] += [dict(id='ok', state='已核'), dict(id='conflict',state='冲突')]
        followup.snapshot(data)
        self.assertEqual(followup.current(data,set()), dict(entries))
        self.assertEqual(list(followup.summary(data,set())['stage_counts'].values()), [1]*6)
        self.assertFalse(followup.summary(data,set())['unassigned'])
        self.assertEqual(followup.current({'items':data['items']},set()),{})
        self.assertEqual(followup.select(data,{'fps'},followup.DEVICE), [])
        with self.assertRaises(ValueError):
            followup.mapping({'A':['R01'],'B':['inventory.releasecheck.r01']})

    def test_registration_matches_working_pending_assessments(self):
        folder = Path(__file__).resolve().parents[2]/'docs/handbook/assessments'
        assigned = followup.mapping(followup.GROUPS)
        missing = {name for p in folder.glob('*.json')
                   for name, row in json.loads(p.read_text()).items()
                   if row['result']=='pending' and name not in assigned}
        self.assertFalse(missing, missing)


class Queue(test_workflow.Scenario):
    def test_cli_and_exports(self):
        self.card('fps',[])
        self.card('release',[])
        g = self.cli('build','--site')['generation']
        page=self.cli('todo','--limit','2')
        self.assertEqual(sum(page['stage_counts'].values()),7)
        self.assertEqual(len(page['unassigned']),5)
        self.assertEqual(self.cli('todo', '--stage', followup.TECH)['total'],5)
        self.assertEqual(self.cli('todo',followup.RECEIPT)['queue'][0]['id'],'release')
        self.assertEqual(self.cli('todo','fps','--stage',followup.TECH)['total'],0)
        self.assertEqual(self.cli('find',followup.DEVICE)['matches'][0]['stage'],followup.DEVICE)
        self.assertEqual(self.cli('show','fps')['matches'][0]['stage'],followup.DEVICE)
        self.cli('todo','--stage','bad',bad=True)
        folder=self.doc/'editions'/g
        for name in ('catalog.tsv','pending.tsv'):
            rows=csv.DictReader(io.StringIO((folder/name).read_text()),delimiter='\t')
            self.assertEqual({r['id']:r['stage'] for r in rows}['fps'], followup.DEVICE)
        site=(folder/'index.html').read_text()
        for stage in followup.GROUPS:self.assertIn(stage,site)
        (self.raw/'fps.swift').write_text('new')
        self.assertEqual(self.cli('todo',followup.DEVICE)['total'],0)
        self.assertNotIn('stage',self.cli('show','fps')['matches'][0])
        self.assertEqual(self.cli('todo','过期')['queue'][0]['id'],'fps')
        self.cli('sync')
        self.assertEqual(self.cli('todo','--at','edition/'+g,'--stage',followup.DEVICE)['total'],1)
        self.assertTrue(self.cli('verify')['equivalent'])
