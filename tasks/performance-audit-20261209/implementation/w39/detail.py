from pathlib import Path
import sys,json,struct
root=Path(__file__).resolve().parent
def ff(v):return struct.unpack('f',struct.pack('I',v))[0]
for arm in sys.argv[1:]:
 data=json.loads((root/(arm+'.json')).read_text())
 ev=json.loads((Path(data['result']['raw'])/'motion.json').read_text())['events']
 for n,m in enumerate(data['result']['modes']):
  a=m['origin'];ms=lambda t: (t-a)*1000
  print(arm,n,'active')
  print('first inputs',[(round(i['source'],2),round(i['entry'],2),round(i['end'],2)) for i in m['inputs'][:5]])
  print('display gaps',[(round(v,1),round(w-v,2))for v,w in zip(m['onsMs'],m['onsMs'][1:]) if w-v>25])
  for f in m['frames39'][:6]:
   p=next(v['pose'] for v in ev if v['k']=='will' and f['start']<=ms(v['t'])<=f['encoded'])
   x=next((i+1 for i,model in enumerate(m['poses']) if p[12:15]==model[12:15]),None)
   print(f['j'], 'eye',x,'samePre',p[12:15]==m['before']['pose'][12:15], 'matrixMax',max(abs(ff(c)-ff(d)) for c,d in zip(p,m['poses'][(x or 1)-1])),
    'issues/queued/get',*(round(f[k],3)for k in ('issued','queued','fetch')))
  for r in ev:
   if r['k']=='span' and r['main'] and r['name'] in ('renderUpdate','updateFramePacing','playing','delivery','nudgeP01TableFreeAim','updateUIView') and a<=r['t']<=a+.115:
    print(r['name'],*[round(ms(r[k]),2) for k in ('t','end')],round(r['cpu'],2))
