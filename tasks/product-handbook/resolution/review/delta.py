"""Offline evidence comparison. Only emit drafts after matching this review's approved pair."""
import json
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT / 'scripts/handbook'))
import kb as k
import maintenance as m
import assess

k.setup(ROOT)
OLD = '0e5dbcfd2eefaa534793'
NEW = '914a612884b077a23e69'
REVIEWER = 'qa.delta.1221'
SEMANTIC = {'drill_c042','guide.V04','inventory.releasecheck.r01',
            'inventory.releasecheck.r03','view.RoomStyleSelectionView'}
RULINGS = {'guide.V04','inventory.releasecheck.r01','inventory.releasecheck.r03'}
EXCEPTIONS = SEMANTIC | {'release','plan_positioning2','view.SettingsView'}
FILES = {'docs/00-讨论记录.md','docs/handbook/cards/V04/guide.V04.md',
         'tasks/launch-20261110/2027-01-01/AUDIT.md','tasks/launch-20261110/2027-01-01/README.md',
         'tasks/phases/P18-release-convergence.md'}
ADDED = {'docs/handbook-decisions/snake-access.md','CuePhys/Features/AngleTraining/Views/AngleHistorySection.swift',
         'CuePhysTests/BTShotHUDBarRenderTests.swift','tasks/phases/P5-angle-training.md'}

def check(ok, message):
    if not ok:
        raise ValueError(message)

def compare():
    # Both manifests pin exact before/after file and fragment hashes, generator bytes and ledger.
    old, new = map(k.load_edition, (OLD, NEW))
    a,b = map(lambda x:m.ledger(k,x), (old,new))
    left,right = map(lambda x:k.table(x['items']), (old,new))
    rows,receipts = assess.load(k)
    check(not old['stale'] and not old['missing'] and not new['missing'], 'coverage')
    check(left.keys()==right.keys() and new['generator']==k.generator(), 'inventory or scripts')
    check(k.source_diff(old['generator'],new['generator'])=={'content.py','surfaces.py'}, 'rules')
    h = new['hashes']
    check(k.fingerprint(h)[0]==h and 'missing' not in h.values(),'source drift')
    check(k.source_diff(old['hashes'],h) & {s for s in h.keys()|old['hashes'].keys() if '#' not in s}
          == FILES|ADDED and ADDED=={s for s in h.keys()-old['hashes'].keys() if '#' not in s},'file scope')
    prior = {i:x['assessment'] for i,x in left.items() if 'assessment' in x}
    for ed,rs in [(old,prior),(new,rows)]:
        check(assess.tags(k,rs,receipts)==ed['rulings'] and
              assess.proofs(k,rs,ed['hashes'])==ed['proofs'],'ruling, proof or receipt drift')
    check(k.source_diff(prior,rows)==RULINGS and all(rows[i]['result']=='pending' for i in RULINGS),'decisions')
    check(k.source_diff(a['signals'],b['signals'])=={'drill_c042','guide.V04','plan_positioning2','inventory.releasecheck.r03'},'signals')
    for i,x in left.items():
        for c in x['claims']:
            r=a['reviews'][c['id']]
            check(c['review_state']=='已复核' and k.contract.approved(c,r) and r['reviewer']!=REVIEWER, c['id'])
        if i in prior:
            t=receipts[i]
            check(t['reviewer'] and t['reviewer']!=REVIEWER and t['base'] and
                  t['digest']==assess.signature(k,x,prior[i],old['hashes']),i)
    changed = {i for i in left if m.comparable(left[i])!=m.comparable(right[i])}
    check(changed==SEMANTIC,'semantic change')
    upstream=set(k.closure(old['items'],changed))|set(k.closure(new['items'],changed))
    check(upstream==EXCEPTIONS-{'release'},'dependency change')
    queue,renew,report=[],[],[]
    for i,x in sorted(right.items()):
        refs=set(x['sources']+rows.get(i,{}).get('evidence',[]))
        refs.update(s for c in x['claims'] for s in c['sources'])
        touched=[]
        for s in sorted(refs):
            e=new['evidence'][s]
            check(e.get('mode') not in ('changed','ambiguous','missing') and
                  e['fragment']==h[s] and e['file']==h[s.split('#')[0]],s)
            if old['evidence'].get(s)!=e:
                touched.append(s)
                if i not in EXCEPTIONS:
                    check(s.split('#')[0] in FILES and '#' in s and
                          dict(old['evidence'][s],file=e['file'])==e, i+' '+s)
        if i not in EXCEPTIONS:
            check(i not in upstream and rows.get(i)==prior.get(i) and
                  b['signals'].get(i)==a['signals'].get(i),i)
        ids=[]
        for c in x['claims']:
            cid=c['id']
            if cid not in b['pending']:
                check(a['reviews'][cid]==b['reviews'][cid] and k.contract.approved(c,b['reviews'][cid]),cid)
                continue
            check(c['review_state']=='待核' and i in new['stale'],cid)
            ids.append(cid)
            queue.append(dict(claim=cid,input=c['input'],sources=c['sources'],decision='accept'))
        if i in rows and receipts[i]['digest']!=assess.signature(k,x,rows[i],h):
            check(i in new['stale'] and (rows[i]['result']=='pending' or
                  all(c['kind'] not in ('冲突','待核') for c in x['claims'])),i)
            renew.append(i)
        if i in new['stale']:
            report.append(dict(item=i,individual=i in EXCEPTIONS,claims=ids,changedRefs=touched,
                          finding=rows[i]['result'] if i in renew else None))
    check(len(report)==340 and len(queue)==1001 and {x['claim'] for x in queue}==set(b['pending']),'queue')
    check(len(renew)==100 and set(renew)==k.source_diff(old['proofs'],new['proofs']),'renewal')
    return queue,renew,report

if __name__=='__main__':
    queue,renew,report=compare()
    print(len(report),len(queue),len(renew))
    if sys.argv[1:]==['--draft']:
        check(k.pointer()['generation']==NEW,'wrong edition')
        for name,obj in [('review.json',dict(scope='WORK',id='QA.delta.1221.review',base=NEW,reviewer=REVIEWER,reviews=queue)),
                         ('delta.json',report),('findings.json',renew)]:
            with (HERE/name).open('x') as f:
                print(json.dumps(obj,ensure_ascii=False,indent=2),file=f)
