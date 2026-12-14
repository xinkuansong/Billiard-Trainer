from pathlib import Path
import json,sys
home=Path(__file__).resolve().parent
read=lambda p:json.loads(p.read_text())
x=read(home/(sys.argv[1]+'.json'))
print(x['events'],x['result']['context'])
base=read(home.parent/'w36/summary.json')['results']['B2']
prior=read(home.parent/'w38/E1.json')['result']
def f(a):return '—' if a==None else f'{a:.2f}'
for name,g in [('B2',base),('E1',prior),(x['arm'],x['result'])]:
 for n,m in enumerate(g['modes']):
    a=m['active'];q=m['stats']['mainQueue']
    fr=m.get('frames39',m.get('frames38'))
    print('|',' | '.join((name,'一三'[n],f(fr[0]['issued']) if fr else '—',f(a['firstOnMs']),str(a['firstMatchedInput']),
          str(a['nonpositive']),f(q['p50'])+' / '+f(q['p95']),str(m['samplesCaptured']),str(a['same1200'])+' / '+str(a['same200to1200']),
          str(a['gaps25']),f(m['after']['mem']/2**20))),'|')
for name,c in x['comparison'].items():
 print(name,c['changes'],c['argsIdentical'])
 for p in c['pair']:
    print(p['aims'],p['poses'],p['postDirection'],p['prePose'],p['postPose'],p['preState'],p['postState'],p['eyePairs'],f(p['sameIDsFrom']['p50']),f(p['sameIDsTo']['p50']))
for n,m in enumerate(x['result']['modes']):
 print('mode',n,m['wake39'],m['state39'])
 print('clock',m['wakeTrace'],'queue',[(k,*[f(v[tag]) for tag in ['p50','p95','maximum']]) for k,v in m['queue39'].items()])
 print('overlap',m['overlap39'],'end',m['final'])
 for p in m['frames39'][:6]:
    print('frame',p['j'],p['fullFirstPose'],*[f(p.get(k)) for k in 'issued ready will commit scheduled gpuStart gpuEnd completed callback on'.split()])
 print('active',m['active'])
 print('state', [{k:r[k] for k in 'thermal first gestures paths lines paused viewport pointOfView surface38 pending complete finalMatch'.split()}for r in [m['before'],m['after']]])
print(x['gestures'])
if x['landmarks']: print('pose',sum(r['will'] for r in x['landmarks']),sum(r['referencePose'] for r in x['landmarks']),max(r['distance'] for r in x['landmarks']))
