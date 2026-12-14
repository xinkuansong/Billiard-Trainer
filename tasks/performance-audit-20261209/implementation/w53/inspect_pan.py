"""Print first intervals for direct rendering. No assumption of a unique MTL drawable ID across launches."""
from pathlib import Path
import json,sys,collections
r=json.load(open(sys.argv[1])); ev=r['frames'];print(r['environment'],r['rest'],r['current'],collections.Counter(e['event']for e in ev))
frames=lambda name:sorted([e for e in ev if e['event']==name],key=lambda e:e['id'])
g=frames('get');w=frames('will');done=frames('gpu53'); p={e['id']:e['time'] for e in frames('shown')}
b=w[0]['time']
print(len(g),len(set(e['drawable'] for e in g)),len(done))
print('k issue entered get ready will submit gStart gEnd presented | capture-to-display GPU postGPU')
for i,z in enumerate(g[:22]):
 m=next((e for e in done if z['drawable']==e['drawable']),{})
 if not m:continue
 col=[m['issued'],m['entered'],z['start'],z['time'],w[i]['time'],m['submit'],m['gpuStart'],m['gpuEnd'],p[z['id']]]
 print(i+1,*[round(1000*(t-b),1) if t else '-' for t in col],'|',*[round((a-c)*1000,1) if a else '-' for a,c in [(col[-1],col[4]),(col[-2],col[-3]),(col[-1],col[-2])]])
