"""Lease-free decoder for a future isolated W76 origin trace. Never approves a performance pair."""
import sys,json,collections,math
from pathlib import Path
if not __debug__:raise RuntimeError('assertions required')
def evaluate(data,marks):
    events=data['events']
    counts=collections.Counter(z['name']for z in events if z['name']!='touch')
    notes=[z['name']for z in events if z['name']!='touch']
    touches=[z for z in events if z['name']=='touch']
    times=[z['t'] for z in events]
    hits=[]; owner=None; called=None; faults=[]
    if data['phase']!='restored' or data['open'] or data['dropped']:faults.append('coverage')
    if not all(map(math.isfinite,times)) or sorted(times)!=times:faults.append('time')
    if dict(counts)!=data['counts']:faults.append('counts')
    for z in events:
        k=z['name']
        if k in ['scriptPlay','pagePlay']:
            if owner is not None:faults.append('overlap')
            owner=k
        elif k=='playCalled':
            if called is not None:faults.append('nested')
            called=z['t']
        elif k=='playAccepted':
            if called is None:faults.append('no entry')
            hits.append(dict(source=owner or 'unattributed',called=called,accepted=z['t']))
            called=None
        elif k in ('scriptReturned','pageReturned'):
            if owner!=k.replace('Returned','Play'):faults.append('unbalanced')
            called=None
            owner=None
    if owner is not None:faults.append('unclosed')
    strikes=[z for z in marks if z['action']=='strike']
    if len(hits)!=len(strikes):faults.append('strike count')
    for entry,z in zip(hits,strikes):
        if entry['called'] is None or not entry['called']<=z['t']<=entry['accepted']:faults.append('strike time')
    if faults:
        for hit in hits:hit['source']='unverified'
    one=['scriptScheduled','run','attached','scriptPlay','playCalled','playAccepted','scriptReturned','detach']
    return dict(received=data['received'],touchRows=len(touches),buttonCalls=counts['pageButton'],calls=counts['playCalled'],
        hits=hits,faults=faults,originOnlyClean=not faults and not data['received'] and not touches and notes==one
        and [z['action']for z in marks if z['action'] in ('strike','contact','stop')]==['strike','contact','stop'])
def test():
    def sample(extra='',touch=False,dup=False,bad=False):
        order='scriptScheduled run attached scriptPlay playCalled playAccepted scriptReturned '+extra+' detach'
        rows=[dict(name=k,t=i)for i,k in enumerate(order.split())]
        d=dict(received=int(touch),open=0,dropped=int(bad),phase='restored',events=rows,
            counts=dict(collections.Counter(z['name'] for z in rows if z['name']!='touch')))
        marks=[dict(action='strike',t=4.5),dict(action='contact',t=6.1),dict(action='stop',t=6.2)]
        if dup:marks += [dict(action='strike',t=next(z['t'] for z in rows if z['name']=='playAccepted' and z['t']>6)-.1)]
        return evaluate(d,marks)
    assert sample()['originOnlyClean']
    assert not sample('touch',True)['originOnlyClean']
    for event,src in [('pageButton pagePlay playCalled playAccepted pageReturned','pagePlay'),
                      ('scriptPlay playCalled playAccepted scriptReturned','scriptPlay'),
                      ('playCalled playAccepted','unattributed')]:
        z=sample(event,dup=True)
        assert not z['originOnlyClean'] and z['hits'][1]['source']==src
    assert not sample('pageButton')['originOnlyClean']
    assert sample(bad=True)['hits'][0]['source']=='unverified'
    print('7 synthetic event sequences checked, no device data')
if __name__=='__main__':
    if sys.argv[1:]==['--examples']:test()
    else:
        folder=Path(sys.argv[1])
        state,block=[json.loads((folder/(k+'.json')).read_bytes())for k in ('state','block')]
        print(json.dumps(evaluate(state['origin76'],block['inputs']),indent=2))
