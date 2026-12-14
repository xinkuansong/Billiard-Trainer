from pathlib import Path
import json,sys
root=Path(__file__).resolve().parent
load=lambda f:json.loads(f.read_text())
b=load(root.parent/'w36/summary.json')['results']
d=load(root.parent/'w37/D1.json')
x=load(root/(sys.argv[1]+'.json'))
print('events',x['events'])
for name,g in [('B2',b['B2']),('C3',b['C3']),('D1',d['result']),(x['arm'],x['result'])]:
 for i,m in enumerate(g['modes']):
  a=m['active']
  pair=lambda k:' / '.join(f"{m['stats'][k][z]:.2f}" for z in ('p50','p95'))
  print('|',' | '.join([name,'一三'[i],pair('mainQueue'),pair('sourceToNudgeEnd'), str(m['samplesCaptured']),f"{a['firstOnMs']:.2f}" if a['firstOnMs'] else '无',str(a['firstMatchedInput']),str(a['nonpositive']),f"{a['same1200']} / {a['same200to1200']}",str(a['gaps25']),f"{m['after']['mem']/2**20:.1f}"]),'|')
for label,rows in x['comparison'].items():
 print(label,rows.get('changed',[])[:2])
 for p in rows['pair']:
  print('identity',p['aims'],p['poses'],p['prePose'],p['postPose'],p['postDirection'],p.get('preState'),p['postState'],'pairs',p['eyePairs'],p['sameIDsFrom']['p50'],p['sameIDsTo']['p50'])
for m in x['result']['modes']:
 print(m['formats38'],m['final'],m['preIdleDrawCount'],m['postIdleDrawCount'],m['wakeTrace'])
 print('wait',m['overlap38'])
 print('clocks',[(k,*[round(v[z],3) for z in ('p50','p95','maximum')]) for k,v in m['timings38'].items()])
 for r in m['frames38'][:4]: print(r['j'],*[round(r[k],3) if r[k]!=None else '-' for k in ('issued','queued','fetch','encode','gpuStart','gpuEnd','on')])
 for name in ('sight','cameraCommit','requestLiveTrajectoryPreview'):
  v=m['inNudge'][name]
  print(name,*[round(v[k],3) for k in ('total','cpu','getOverlap')])
 print('input',m['active']['sourceSlow'],m['releaseWait'])
for p in x['projection']:print('projection',p['seq'],p['willPose'],p['nativePose'],p['right'],p['up'],p['nativeRight'],p['nativeUp'],p['center'],p['nativeCenter'],max(p['xy']),max(p['z']))
for p in x['checks']:print(p['name'],p['axis'],max(abs(r[k]-r[k+3]) for r in p['taps'] for k in (0,1)),len(p['recognizers']))
