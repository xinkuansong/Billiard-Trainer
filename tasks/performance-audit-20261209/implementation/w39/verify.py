"""Check recorded candidate identity, wake packet ordering and business invariants. No device access."""
from pathlib import Path
import sys,json,hashlib
h=Path(__file__).resolve().parent
for arm in sys.argv[1:]:
 d=json.loads((h/(arm+'.json')).read_text())
 g=d['result'];p=Path(g['raw']).parent
 assert d['sha']['motion.json']==hashlib.sha256((p/arm/'motion.json').read_bytes()).hexdigest()
 assert json.loads((p/arm/'started.json').read_text())['pid']==g['status']['pid']
 assert 'BUILD SUCCEEDED' in (p/'build0.log').read_text()
 status=(p/'after.txt').read_text()
 assert 'com.youbilliards.cuephys ' in status and 'com.youbilliards.lampmotion1212' not in status
 for k,c in d['comparison'].items():
    assert not c['changes'] and c['argsIdentical']
    for a in c['pair']:
        assert a['poses']==a['aims']==72 and a['prePose'] and a['postPose'] and a['postDirection']
        if k=='E1':assert a['preState']==a['postState']==[],a
 for n,m in enumerate(g['modes']):
    for key in ['before','after']:
        v=m[key]
        assert v['first']==(n==0) and v['lines']==3 and v['paths']==(25 if n==0 else 26) and v['balls']==5
        assert all(v[x] for x in ['pointOfView','surface38','paused','visible','stick','viewport','complete','free','inWindow','foreground','finalMatch'])
        assert not v['pending'] and not v['ortho'] and not v['playing'] and v['detail']=='full'
    wake=m['wake39']; frames=m['frames39']; t=frames[0]
    assert len(wake['kicks'])==1 and wake['kicks'][0]['sent'] and t['j']==wake['kicks'][0]['j']
    assert wake['commits'][-1]<=wake['kicks'][0]['t']<=t['issued']<=wake['kicks'][0]['returned']<=wake['returned']
    assert t['byAim'] and not any(x['byAim'] for x in frames[1:])
    assert t['firstEye'] and m['state39']['unexpectedRenderer']==0
    assert m['active']['actualDeltasOK'] and m['active']['originalViewPlaying60']==72
    assert m['final']['lastAimMatchesAfter'] and m['final']['lastModelMatchesAfter'] and m['final']['lastEyeMatch']
    assert m['preIdleDrawCount']==m['postIdleDrawCount']==m['state39']['issuedInFinalIdle']==0
    print(arm,n,'first pose-match',t['fullFirstPose'],'first position-match',t['firstEye'],'valid time',t['on'],
       'zeros',m['state39']['zeroIds'],'late intervals',m['active']['gaps25'],'stable',m['active']['same200to1200'])
 print(arm,'source & business checks only, not performance or gesture acceptance')
