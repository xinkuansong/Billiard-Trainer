"""Keep each direct contrast in its own paired experiment. Never subtract between builds."""
from pathlib import Path
import json
folder=Path(__file__).resolve().parent
def read(k):return json.loads((folder/k).read_bytes())
def collate(c,o):
    out={'jobs':{'cloth':c['job'],'other':o['job']}}
    for label in ('third','first'):
        initial,corrected=c[label],o[label]
        assert not any(r['opaque']for r in initial['inv']['materials'])
        assert all(initial['coverage'][t]['count']==0 for t in 'BNWOXUZ')
        assert initial['coverage']['F']['sha']==initial['coverage']['T']['sha']
        assert initial['union']['I']['xor']==0
        for data in [initial,corrected]:
            assert data['inv']['visible']==5
            assert data['coverage']['N']['count']==0
            balls=[v for v in data['inv']['materials'] if v['ball']]
            assert len(balls)==16 and all(v['filtered'] and v['response'] and v['R']for v in balls)
        for field in ('camera','w','h','exposure','aa','format','hdr'):
            assert initial['cfg'][field]==corrected['cfg'][field], field
        assert initial['inv']['geo']==corrected['inv']['geo']
        assert initial['inv']['sha']==corrected['inv']['sha']
        assert any(r.get('X') for r in corrected['inv']['materials'])
        s={'timings':{},'coverage':{},'batch':{},'limits':{}}
        for batch,tags,r in [('cloth','PSITN',initial),('other','BWOFXULV',corrected)]:
            s['limits'][batch]=r['limit']
            for t in tags:
                s['batch'][t]=batch
                s['timings'][t]=r['timings'][t]
                s['coverage'][t]=r['coverage'][t]
        s['coverage']['Z']=corrected['coverage']['Z']
        out[label]=s
    return out
if __name__=='__main__':
    raw=collate(read('cloth.json'),read('other.json'))
    (folder/'results.json').write_text(json.dumps(raw,allow_nan=False,separators=(',',':'))+'\n')
