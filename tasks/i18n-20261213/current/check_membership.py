"""E2 read-only checks for the local catalog and shared benefits. No StoreKit calls."""
from hashlib import sha256
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[3]
SERVICE = 'CuePhys/Data/Services/'
VIEWS = 'CuePhys/Features/Profile/Views/'
PATHS = dict(store=SERVICE+'StoreKitService.swift', manager=SERVICE+'SubscriptionManager.swift',
             shared=VIEWS+'ProOffer.swift', offer=VIEWS+'SubscriptionView.swift', status=VIEWS+'SubscriptionStatusView.swift',
             catalog='CuePhys/Resources/Products.storekit')


# Current IDs and ordering are shared with the two screens. Recheck against the
# actual benefits catalog when a feature is added or retired.
BENEFITS = {
    'training': ['daily', 'plans'],
    'library': ['drills'],
    'accuracy': ['aiming'],
    'control': ['atlases'],
    'position': ['position', 'positionPractice', 'snake', 'photo'],
    'advanced': ['bank', 'advancedPractice'],
    'records': ['history', 'statistics']
}


def inspect(files):
    source = files['store']
    products = json.loads(files['catalog'])
    local = products['products'] + [row for g in products['subscriptionGroups'] for row in g['subscriptions']]
    names = dict(re.findall(r'static let (\w+ID)\s*=\s*"([^"]+)"', source))
    assert len(local) == len({p['productID'] for p in local}) == 3
    lookup = {p['productID']: p for p in local}
    visible = {}
    for kind in ('lifetime', 'monthly', 'yearly'):
        current = kind + 'ID'
        legacy = 'legacy' + kind.title() + 'ID'
        item = lookup[names[current]]
        assert item['type'] == ('NonConsumable' if kind == 'lifetime' else 'RecurringSubscription')
        assert names[legacy] != names[current]
        assert f'case {legacy}: return {current}' in source
        visible[kind] = dict(product=names[current], old=names[legacy], type=item['type'],
                             localLanguages=sorted(x['locale'] for x in item['localizations']))
    assert len({names[key] for key in names if key.startswith('legacy')}) == 3
    assert re.findall(r'Product\.products\(for:\s*\[([^\]]+)\]', source) == ['Self.lifetimeID']
    assert 'productID == StoreKitService.lifetimeID' in files['manager']
    offer = files['offer']
    assert 'Text(product.displayPrice).font(.btProHeadline)' in offer
    assert 'Text(product.displayPrice).font(.btProBody)' in offer
    assert 'language.text(.proPrice).replacingOccurrences(of: "{price}", with: product.displayPrice)' in offer
    assert '.accessibilityLabel(subscribeButtonText)' in offer
    assert 'ProBenefitsSections(isUnlocked: unlocked)' in files['shared']
    assert 'ForEach(ProBenefits.groups(in: language))' in offer
    for page, status in [('status', 'true'), ('offer', 'false')]:
        assert f'ProOffer(status: {status}, unlocked: subscriptionManager.isPremium,' in files[page]
        assert 'subscriptionManager.restoreResult().noticeKey' in files[page]
    # Group and item IDs exist in separate namespaces. In particular, both use "position".
    groups = {}
    group = None
    for row in files['offer'].split('static let groups:', 1)[1].split('static var premium:', 1)[0].splitlines():
        entry = re.match(r'\s*\.init\(id: "([^"]+)"', row)
        if not entry:
            continue
        key = entry[1]
        if 'subtitle:' in row:
            assert group is not None, row
            groups[group].append(key)
        else:
            assert key not in groups
            group = key
            groups[group] = []
    items = [i for ids in groups.values() for i in ids]
    assert list(groups.items()) == list(BENEFITS.items()), groups
    assert len(set(items)) == len(items), items
    return dict(products=visible, newPurchases=['lifetime'], groups=groups,
                sharedNames=sorted(set(groups) & set(items)),
                sourceSHA256={PATHS[k]: sha256(v.encode()).hexdigest() for k,v in files.items()})


if __name__ == '__main__':
    print(json.dumps(inspect({k:(ROOT / path).read_text() for k,path in PATHS.items()}), indent=2))
