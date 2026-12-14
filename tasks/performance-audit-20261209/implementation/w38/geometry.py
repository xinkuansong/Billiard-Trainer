"""Projection diagnostic, using measured landmarks only. No table image synthesis."""
from pathlib import Path
import json,sys,struct,math
h=Path(__file__).resolve().parent
ff=lambda i:struct.unpack('f',struct.pack('I',i))[0]
for arm in sys.argv[1:]:
 d=json.loads((h/(arm+'.json')).read_text())
 frames=[p for p in json.loads((Path(d['result']['raw'])/'motion.json').read_text())['events'] if p['k']=='projection']
 if not frames:print(arm,'no projections');continue
 print(arm,'projection frames',len(frames),'native pose max',max(abs(ff(a)-ff(b)) for p in frames for a,b in zip(p['world'],p['nativePose'])))
 print('xy max',max(math.dist(a[:2],b[:2]) for f in frames for a,b in zip(f['points'],f['native'])))
 print('z max',max(abs(a[2]-b[2]) for f in frames for a,b in zip(f['points'],f['native'])))
 assert all(p[6][0]>p[5][0] and p[7][1]<p[5][1] for f in frames for p in (f['points'],f['native']))
 result=['<svg xmlns="http://www.w3.org/2000/svg" width="1120" height="400" viewBox="0 0 1120 400"><rect width="1120" height="400" fill="#f6f7f4"/>',
 '<g font-family="PingFang SC, Helvetica, sans-serif" fill="#193c39"><text x="28" y="34" font-size="21" font-weight="bold">W38 · '+arm+'    /    投影对照 · 第四帧</text><text x="28" y="61" font-size="15">灰色为窗口范围　·　圆环为原生投影，绿点为直绘投影　·　橙线指向机位右方与上方</text>']
 for n,group in enumerate(d['result']['modes']):
  j=group['frames38'][3]['j']
  f=next(v for v in frames if v['seq']==j)
  x0,y0=555*n+27,109
  pts=f['points'];ref=f['native']
  xmin=min(0,min(v[0] for v in pts));xmax=max(f['size'][0],max(v[0] for v in pts))
  ymin=min(0,min(v[1] for v in pts));ymax=max(f['size'][1],max(v[1] for v in pts))
  k=min(500/(xmax-xmin),261/(ymax-ymin))
  def xy(p):return (x0+(p[0]-xmin)*k,y0+(p[1]-ymin)*k)
  a,b=xy([0,0])
  result.append(f'<text font-size="16" x="{x0}" y="92">{["第一","第三"][n]}人称   /   绘制 #{j}</text><rect x="{a}" y="{b}" width="{k*f["size"][0]}" height="{k*f["size"][1]}" fill="#dde3e2"/>')
  poly=' '.join('%f,%f'%xy(pts[i]) for i in [0,1,3,2])
  result.append(f'<polygon points="{poly}" fill="#a4dbce" fill-opacity=".65" stroke="#258473" stroke-width="1.4"/>')
  for a,b in zip(pts,ref):
   x,y=xy(a);p,q=xy(b)
   result.append(f'<circle cx="{p}" cy="{q}" r="5" fill="none" stroke="#1d3938"/><circle cx="{x}" cy="{y}" r="2.6" fill="#006f61"/>')
  u,v=xy(pts[5])
  for t in (6,7):
   x,y=xy(pts[t])
   result.append(f'<line x1="{u}" y1="{v}" x2="{x}" y2="{y}" stroke="#b96119" stroke-width="2.3"/>')
 result.append('</g></svg>')
 (h/(arm+'-landmarks.svg')).write_text(''.join(result))
