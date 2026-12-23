"""Exercise the offline I01/I04 collector. No app, scheme, network or signing tools."""
import copy
import hashlib
import json
from collections import Counter
from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
sys.path.insert(1,str(HERE.parent))
import kb
import surfaces as s
import verify_v47_ui_baseline as v47


def collect(domain):
    raw = subprocess.check_output([sys.executable,'-B',str(HERE/'surfaces.py'),'--inventory',domain])
    result = json.loads(raw)
    assert result['domain']==domain and result['scope']=='WORK'
    print(domain, 'stdout_sha256',hashlib.sha256(raw).hexdigest(), 'inputs',len(result['inputs']),
          'summary',result.get('summary', result.get('totals')), 'status',result['status'],flush=True)
    return result


class I01(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = collect('I01')
        cls.cards = s.entries(s.ROOT)
        cls.rows = {item['id']:item for item in cls.data['entries']}

    def test_signatures_equal_original_verifier(self):
        actual = {d['path']:d['current'] for d in self.data['signatures'] if d['current']}
        self.assertEqual(v47.current_route_signatures(),actual)
        self.assertTrue(v47.REQUIRED_VIEWS <= {r['name'] for r in self.rows.values()})

    def test_all_working_copy_cards_and_sources(self):
        kb.validate(self.cards)
        refs = set(ref for c in self.cards for ref in c['sources'])
        self.assertEqual([], sorted(ref for ref in refs if kb.stamp(ref)=='missing'))
        self.assertEqual([],self.data['missing'])
        self.assertTrue(all(self.data['inputs'].values()))

    def test_slices_cover_tracked_and_unregistered_once(self):
        for section, bunches in [('entries','slices'),('unindexed','unindexed_slices')]:
            ids = [row['id'] for row in self.data[section]]
            self.assertEqual(len(ids),len(set(ids)))
            self.assertTrue(all(1<=len(row['ids'])<=10 for row in self.data[bunches]))
            self.assertCountEqual(ids,[i for row in self.data[bunches] for i in row['ids']])
        self.assertEqual(len(self.rows),sum(self.data['status'].values()))
        self.assertEqual(len(self.data['declarations']),self.data['summary']['declarations'])
        self.assertEqual('待核',self.rows['view.PhoneLoginView']['status'])

    def test_room_history_and_current_entry(self):
        row = self.rows['view.RoomStyleSelectionView']
        self.assertEqual(('debug-only','已核','已映射'),
                         (row['registered_scope'],row['card_state'],row['status']))
        card = next(c for c in self.cards if c['id']==row['id'])
        self.assertIn('ADR-P5-01',card['body'])
        self.assertIn('DR-291',card['body'])
        self.assertIn('R01、R03',card['body'])
        self.assertIn('settings.roomStyle',card['summary'])

    def test_room_entry_drift_reopens_review(self):
        original = s.text
        scan = s.discover(s.ROOT)
        for file, before, after in (
            (s.ROUTES,'RoomStyleSelectionView,profile','OldRoomView,profile'),
            (s.SET,'equipmentSection\n','#if DEBUG\nequipmentSection\n#endif\n'),
            (s.SET,'identifier: "settings.roomStyle"','identifier: "settings.other"'),
            (s.SET,'RoomStyleSelectionView()', 'OtherView()'),
            (s.SET,'NavigationLink(destination: destination)', 'EmptyView()'),
            ('tasks/phases/P5-angle-training.md','设置「球房风格」入口','已撤回'),
            ('tasks/IMPLEMENTATION-LOG.md','设置入口与预览去','保留'),
        ):
            with self.subTest(change=before):
                src = original(s.ROOT,file)
                self.assertIn(before,src)
                changed = src.replace(before,after)
                def read(root, path):
                    return changed if path==file else original(root,path)
                with patch.object(s,'text',read), patch.object(s,'discover',return_value=scan):
                    row = next(r for r in s.route_inventory(s.ROOT)['entries'] if r['id']=='view.RoomStyleSelectionView')
                    self.assertEqual(('待核','待核'),(row['card_state'],row['status']))
        for item in scan['calls']['RoomStyleSelectionView']:
            if item['host']=='SettingsView':
                item['scope']='debug'
        card = next(c for c in s.view_data(s.ROOT,scan) if c['id']=='view.RoomStyleSelectionView')
        self.assertEqual('待核',card['state'])

    def test_roots_history_labels_profile_routes(self):
        tabs = [item for item in self.data['navigation'] if item['kind']=='tab']
        self.assertEqual(['训练','动作库','练习','记录','我的'],[r['title'] for r in tabs])
        self.assertEqual('HistoryCalendarView',tabs[3]['host'])
        self.assertEqual('history',tabs[3]['key'])
        self.assertTrue({'历史','记录'} <= set(next(c['aliases'] for c in self.cards if c['id']=='view.HistoryCalendarView')))
        profile = {r['key']:r for r in self.data['profile']}
        self.assertEqual('SubscriptionStatusView',profile['subscriptionStatus']['destination'])
        self.assertEqual('dynamic',profile['default']['status'])
        self.assertEqual({'fixture','debug-simulator','unconditional'},{r['scope'] for r in self.data['navigation']
                                                                      if r['name']=='MainTabView'})

    def test_destinations_are_function_scoped(self):
        routes = {r['id']:r for r in self.data['routes']}
        self.assertTrue(all(r['status']=='mapped' for r in routes.values()))
        for key, target in [('HistoryRoute.detail','TrainingDetailView'),('TrainingRoute.dailyClearance','FreePlayView'),
                            ('AngleRoute.freePlay','ContentUnavailableView'),('AngleRoute.shotSimulation','PositionPlayComposerView')]:
            self.assertEqual([target],[d[0] for d in routes[key]['destination']])
        # Home owns the control. The router now appends the route inside pushTable.
        entry = [row for row in self.data['identifiers']
                 if row['value']=='trainingHome.dailyClearance' and row['file']==s.HOME]
        self.assertEqual(len(entry),1)
        home = s._code(s.text(s.ROOT,s.HOME)).splitlines()
        end = entry[0]['line'] - 1
        self.assertIn('router.openDailyClearance()', '\n'.join(home[max(0,end-14):end]))
        launch = [row for row in routes['TrainingRoute.dailyClearance']['launch'] if row['file']==s.ROUTER]
        self.assertEqual(len(launch),1)
        router = s._code(s.text(s.ROOT,s.ROUTER)).splitlines()
        line = launch[0]['line'] - 1
        self.assertIn('func openDailyClearance()', '\n'.join(router[max(0,line-3):line]))
        self.assertIn('trainingPath.append(TrainingRoute.dailyClearance)', router[line])
        self.assertEqual('requiresPremium=true',routes['AngleRoute.positionPlaySolver']['policy'])
        self.assertEqual('requiresPremium=false',routes['AngleRoute.freePlay']['policy'])
        self.assertFalse(self.data['unmatched_launch'])

    def test_navigation_missing_and_moved_case(self):
        files={p:s.text(s.ROOT,p) for p in [s.NAV,*s.GATES.values()]}
        files[s.NAV]='\n\n'+files[s.NAV].replace('TrainingDetailView(sessionId: sessionId, ownerKey: ownerKey)','')
        cases={r['id']:r for r in s.navigation(files)}
        self.assertEqual('pending',cases['HistoryRoute.detail']['status'])
        old=next(r for r in self.data['routes'] if r['id']=='TrainingRoute.dailyClearance')
        self.assertEqual(old['line']+2,cases['TrainingRoute.dailyClearance']['line'])

    def test_shared_offer_both_entries_and_new_consumer(self):
        hosts = {'view.SubscriptionView','view.SubscriptionStatusView'}
        self.assertEqual(hosts,set(kb.touched(self.cards,['ProOffer'])[1]))
        self.assertTrue(hosts<=set().union(*kb.touched(self.cards,[s.OFFER])))
        scan=s.discover(s.ROOT)
        states={i['id']:i['state'] for i in self.cards}
        self.assertEqual('已核',states['view.ProOffer'])
        src='''struct ThirdHost: View {
  let sample = "ProOffer(status: false)"
  // ProOffer(status: true)
  /* ProOffer(status: false) */
  var body: some View { ProOffer.init(status: false) }
}
#Preview { ProOffer(status: true) }
'''
        name='CuePhys/Features/Profile/Views/ThirdHost.swift'
        decls, calls, _=s._scan_swift(name,src)
        self.assertEqual(['unconditional','preview'],[c[3] for c in calls if c[0]=='ProOffer'])
        scan['declarations'].extend(decls)
        for target,file,line,scope,host,status in calls:
            if target=='ProOffer':
                scan['calls'][target].append(dict(file=file,line=line,scope=scope,host=host,status=status))
        changed = s.view_data(s.ROOT,scan)
        self.assertEqual(hosts|{'view.ThirdHost'},set(kb.touched(changed,['ProOffer'])[1]))
        self.assertEqual('待核',next(c['state'] for c in changed if c['id']=='view.ProOffer'))
        scan=copy.deepcopy(scan)
        scan['calls']['ProOffer']=[c for c in scan['calls']['ProOffer'] if c['host']!='SubscriptionView']
        changed = s.view_data(s.ROOT,scan)
        self.assertEqual({'view.ThirdHost','view.SubscriptionStatusView'},set(kb.touched(changed,['ProOffer'])[1]))
        self.assertEqual('待核',next(c['state'] for c in changed if c['id']=='view.ProOffer'))

    def test_path_guards(self):
        for bad in ('../file',str(s.ROOT/'project.yml'),'CuePhys/private/file','CuePhys/FAKE_PRIVATE_X.swift','.hidden'):
            with self.assertRaises(ValueError):
                s.safe(s.ROOT,bad)


class I04(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = collect('I04')
        cls.rows = {p['path']:p for p in cls.data['entries']}

    def test_disjoint_families_and_fingerprints(self):
        self.assertEqual(self.data['totals']['files'],len(self.rows))
        self.assertEqual(len(self.rows),sum(self.data['status'].values()))
        self.assertEqual({r['id'] for r in s.asset_data(s.ROOT)},{r['id'] for r in self.data['slices']})
        self.assertEqual(Counter(p['family'] for p in self.rows.values()),
                         Counter({b['id']:b['file_count'] for b in self.data['slices'] if b['file_count']}))
        self.assertFalse(self.data['missing'])
        self.assertTrue(all(self.data['inputs'].values()))
        self.assertTrue(all(len(self.data['inputs'][name])==64 for name in self.rows))
        self.assertTrue(all(p['status']=='待核' or p['project_evidence'] for p in self.rows.values()))
        print('unassigned',[(o['path'],o['files']) for o in self.data['other'] if o['owner']=='未归属'])

    def test_manifests_originals_and_consumers(self):
        self.assertFalse(any(self.data['figures'].values()))
        images = [p for p in self.rows.values() if p['family']=='asset.tutorial']
        originals = {Path(p['path']).name:p for p in self.rows.values() if p['family']=='asset.originals'}
        self.assertTrue(images)
        for p in images:
            self.assertTrue(p['consumers'] and p['identity'])
            raw = originals[p['origin']]
            self.assertEqual(Path(p['path']).name,raw['output'])
            self.assertTrue(raw['identity'])
            self.assertEqual('排除',raw['status'])
        self.assertEqual(len(images),self.data['totals']['matched_master'])
        self.assertTrue(any('drill_c042' in p['consumers'] for p in images))

    def test_main_extension_and_models(self):
        for family,target in [('asset.catalog','CuePhys'),('asset.activity','CuePhysLiveActivityExtension')]:
            bucket=[f for f in self.rows.values() if f['family']==family]
            self.assertTrue(bucket)
            self.assertEqual({target},{p['target'] for p in bucket})
            self.assertEqual({'catalog'},{p['rule'] for p in bucket})
        self.assertEqual('排除',self.rows['CuePhys/Resources/TaiQiuZhuo.usdz']['status'])
        models = [p for p in self.rows.values() if p['family']=='asset.models']
        self.assertEqual(2,len(models))
        self.assertTrue(all(p['identity'] and p['status']=='已映射' for p in models))

    def test_excluded_claim_rejects_generated_project_drift(self):
        phases, refs, excludes = s._packaging(s.ROOT)
        phases['CuePhys']['DrillTutorials']=1
        test=s._membership('CuePhys/Resources/DrillTutorials/sample.png','DrillTutorials',(phases,refs,excludes))
        self.assertEqual('冲突',test['status'])
        phases['CuePhys'].pop('TutorialFigures')
        test=s._membership('CuePhys/Resources/TutorialFigures/sample.heic','TutorialFigures',(phases,refs,excludes))
        self.assertEqual('待核',test['status'])


if __name__=='__main__':
    unittest.main()
