import unittest
from check_cut_pairs import collect, comparison, positions, spin_words


class CutPairTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = list(collect())

    def test_compared_rows(self):
        self.assertEqual(len(self.rows),49)
        self.assertEqual([r['image'] for r in self.rows if r['comparison']=='fuller'],
                         ['drill_c076_manual01_s03','drill_c076_manual01_s05','drill_c076_manual02_s03'])
        self.assertEqual([r['image'] for r in self.rows if r['comparison']=='thinner'],
                         ['drill_c076_manual01_s11','drill_c076_manual02_s09',
                          'drill_c076_manual02_s11','drill_c076_manual02_s13',
                          'drill_c077_s02','drill_c077_s03','drill_c077_s04','drill_c077_s05',
                          'drill_c078_s03','drill_c078_s09','drill_c078_s11','drill_c078_s15'])

    def test_reversed_meaning(self):
        with self.assertRaisesRegex(ValueError,'fuller'):
            comparison('Take a fuller hit','再切薄一點',0.12)
        with self.assertRaisesRegex(ValueError,'thinner'):
            comparison('A thinner hit','更薄',0.12)

    def test_tip_before_comparison(self):
        shot = {'spinX':0.25,'spinY':0.0}
        self.assertEqual(spin_words('076',shot,'left sidespin, then right sidespin','先左塞再右塞')[1],'左塞')
        with self.assertRaisesRegex(ValueError,'first spin'):
            spin_words('076',shot,'right sidespin, then left sidespin','先左塞再右塞')

    def test_pair_setup_change(self):
        steps = [dict(before={'onTable':{'cueBall':i}},shot={'pocket':'topCenter'}) for i in range(14)]
        with self.assertRaisesRegex(ValueError,'same setup'):
            positions('076',steps,[30.0]*14)

    def test_two_spins_share_geometry_only(self):
        a,b = self.rows[:2]
        self.assertEqual(a['signedCut'],b['signedCut'])
        self.assertEqual(a['overlapPercent'],b['overlapPercent'])
        self.assertNotEqual(a['spinEN'],b['spinEN'])
        self.assertGreater(abs(a['contact']-b['contact']),1.5)


class CutCaptionTests(unittest.TestCase):
    def test_caption_inventory(self):
        from check_cut_captions import collect as captions
        rows = list(captions())
        self.assertEqual(len(set(row[0] for row in rows)),612)
        self.assertEqual(len(set(row[1] for row in rows)),92)
        self.assertEqual(sum(row[2] is None for row in rows),55)

    def test_free_aim_is_not_zero_degrees(self):
        from check_cut_captions import check, expected
        step = {'shot':{'freeAim':True,'targetKey':None},'analysis':{}}
        self.assertEqual(check(step,3,expected(3,None)),(None,None,None))
        for i in range(3):
            labels = list(expected(3,None))
            labels[i] = expected(3,0)[i]
            with self.assertRaisesRegex(ValueError,'unexpected captions'):
                check(step,3,tuple(labels))

    def test_changed_ghost_is_rejected(self):
        from check_cut_pairs import geometry
        target = {'x':0.5,'y':0.25}
        step = {'before':{'onTable':{'cueBall':{'x':0.25,'y':0.25},'_8':target}},
                'shot':{'targetKey':'_8','pocket':'right'},
                'analysis':{'firstContact':{'ballKey':'_8'},
                            'aim':{'targetBallKey':'_8','pocket':'right',
                                   'pocketAimPointMeters':{'x':1,'z':0},
                                   'ghostCenterMeters':{'x':-0.05715,'z':0},'aimAngleDegrees':0}}}
        self.assertAlmostEqual(geometry(step)[0],0)
        step['analysis']['aim']['ghostCenterMeters']['x'] *= -1
        with self.assertRaisesRegex(ValueError,'ghost center'):
            geometry(step)
