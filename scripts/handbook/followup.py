"""Primary blocker for each pending item. Classification never grants approval."""
from collections import Counter

# The stable ids survive renames. New pending items enter technical triage.
# Pick only the next missing prerequisite; other conditions stay in the gap.
TECH, PRODUCT, DEVICE, MATERIAL, RELEASE, RECEIPT = (
    '待技术核实', '待产品决定', '待真机验证', '待外部材料', '待发布阶段', '待正式发行回执')
GROUPS = {
    TECH: ('guide.V03', 'guide.V04', 'guide.V11', 'sync.coverage', 'archive.dr.511.01', 'R01', 'R10',
           'T01', 'T02', 'T03', 'T04', 'T08', 'T13', 'T15'),
    PRODUCT: ('R03', 'R17'),
    DEVICE: ('fps', 'guide.V09', 'inventory.evidence.visual', 'R11', 'R13', 'R14',
             'T05', 'T06', 'T07', 'T09', 'T10', 'T11', 'T12', 'T14'),
    MATERIAL: ('engineering.pro.restore', 'pro.recheck', 'guide.V08', 'inventory.service.privacy',
               'R04', 'R05', 'R06', 'R07', 'R08'),
    RELEASE: ('guide.V10', 'inventory.evidence.gate', 'inventory.language.store',
              'R02', 'R09', 'R12', 'R15', 'R16'),
    RECEIPT: ('release', 'guide.V12', 'R18', 'R19'),
}


def mapping(groups):
    by_id = {}
    for label, keys in groups.items():
        for key in keys:
            if len(key) == 3 and key[1:].isdigit() and key[0] in ('R', 'T'):
                prefix = 'releasecheck' if key[0] == 'R' else 'testcase'
                key = f'inventory.{prefix}.{key.lower()}'
            if key in by_id:
                raise ValueError('duplicate follow-up id ' + key)
            by_id[key] = label
    return by_id


def snapshot(data):
    """Persist the rule result, so old editions never borrow current classifications."""
    by_id = mapping(GROUPS)
    stale = set(data['stale'])
    pending = {x['id'] for x in data['items'] if x['state'] == '待核' and x['id'] not in stale}
    data['followup'] = dict(labels=list(GROUPS),
                            stages={key: by_id.get(key, TECH) for key in sorted(pending)},
                            unassigned=sorted(pending - by_id.keys()))


def current(data, stale):
    # No categories are retrofitted to historical editions.
    stages = data.get('followup', {}).get('stages', {})
    return {k: v for k, v in stages.items() if k not in stale}


def summary(data, stale):
    plan = data.get('followup', {})
    counts = Counter(current(data, stale).values())
    return dict(stage_counts={k: counts[k] for k in plan.get('labels', [])},
                unassigned=[k for k in plan.get('unassigned', []) if k not in stale])


def select(data, stale, query):
    if query in data.get('followup', {}).get('labels', []):
        stages = current(data, stale)
        return [x for x in data['items'] if stages.get(x['id']) == query]
    return None
