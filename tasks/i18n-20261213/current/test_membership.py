import json
import unittest

from check_membership import inspect, PATHS, ROOT


class MembershipPreflight(unittest.TestCase):
    def setUp(self):
        self.files = {key:(ROOT / path).read_text() for key, path in PATHS.items()}

    def test_real_catalog_preserves_group_and_item_names(self):
        result = inspect(self.files)
        self.assertEqual(result['sharedNames'], ['position'])
        self.assertEqual(len(result['groups']['position']), 4)

    def test_renamed_product_or_reordered_benefits_need_review(self):
        catalog = json.loads(self.files['catalog'])
        catalog['products'][0]['type'] = 'Consumable'
        with self.assertRaises(AssertionError):
            inspect({**self.files, 'catalog': json.dumps(catalog)})
        offer = self.files['offer'].replace('id: "snake"', 'id: "photo"')
        with self.assertRaises(AssertionError):
            inspect({**self.files, 'offer': offer})

    def test_either_page_bypassing_shared_benefits_fails(self):
        for page, marker in [('offer', 'ProOffer(status: false'), ('status', 'ProOffer(status: true'),
                             ('shared', 'ProBenefitsSections(isUnlocked: unlocked)'),
                             ('offer', 'ForEach(ProBenefits.groups(in: language))')]:
            with self.subTest(page=page, marker=marker), self.assertRaises(AssertionError):
                inspect({**self.files, page: self.files[page].replace(marker, 'missing')})

    def test_offer_price_and_member_restore(self):
        for expression in ('Text(product.displayPrice).font(.btProHeadline)',
                           'Text(product.displayPrice).font(.btProBody)',
                           'with: product.displayPrice', '.accessibilityLabel(subscribeButtonText)'):
            with self.subTest(expression=expression), self.assertRaises(AssertionError):
                inspect({**self.files, 'offer': self.files['offer'].replace(expression, 'placeholder')})
        status = self.files['status'].replace('subscriptionManager.restoreResult().noticeKey', 'false')
        with self.assertRaises(AssertionError):
            inspect({**self.files, 'status': status})
