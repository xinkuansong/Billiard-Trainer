"""A16 same-process timeline in milliseconds, with a common origin at the second callback."""
from pathlib import Path
import json,sys,html
base=Path(__file__).resolve().parent
raw=json.loads((Path(sys.argv[1])/'probe/state.json').read_bytes())
summary=json.loads((base/'correspondence.json').read_bytes())
svg=['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1080 560" width="1080" height="560" role="img" aria-label="第二笔前后 3 次调瞄的绘制与呈现时序">',
     '<rect width="1080" height="560" rx="16" fill="#f7fafc"/>','<g font-family="PingFang SC, sans-serif" fill="#17344d">']
def label(x,y,s,size=15,color='#17344d',weight=400,align='start'):
    svg.append(f'<text x="{x}" y="{y}" font-size="{size}" font-weight="{weight}" fill="{color}" text-anchor="{align}">{html.escape(str(s))}</text>')
def line(x,y,X,Y,c,w=1):
    svg.append(f'<line x1="{x}" y1="{y}" x2="{X}" y2="{Y}" stroke="{c}" stroke-width="{w}" stroke-linecap="round"/>')
def x(t):return round(305+7.6*t,2)
label(32,42,'第二笔方向在第 3 个绘制请求中首次出现',25,weight=600)
label(32,73,'A16 iPad  ·  每日清台 3D 第一人称  ·  以第二笔移动回调开始为 0 ms',16)
for left,text,c in [(35,'第 3 个请求到编码前','#b66b19'),(285,'编码到提交前','#735bb0'),(493,'提交前到呈现','#087864'),(720,'第一笔机位的前两次呈现','#8194a6')]:
    line(left,103,left+21,103,c,6)
    label(left+32,109,text,15)
for t in range(-20,91,10):
    line(x(t),151,x(t),478,'#9aadc0' if t==0 else '#dee6ec',2 if t==0 else 1)
    label(x(t),140,str(t),14,align='middle')
label(1028,140,'ms',14)
for i,(s,row) in enumerate(zip(raw['samples'],summary['rows'])):
    frames=[f for f in raw['frames'] if f['sample']==s['n']]
    a,b=s['changes']
    t=b['time']
    y=200+i*111
    label(32,y+6,'第'+str(i+1)+'段',18,weight=600)
    delay=row['secondMS']
    label(x(delay)+13,y+6,f'{delay:.2f} ms',17,'#087864',600)
    ts=[(frames[2][k]-t)*1000 for k in ('issue','encode','submit','present')]
    for j,c in enumerate(('#b66b19','#735bb0','#087864')):
        line(x(ts[j]),y,x(ts[j+1]),y,c,9)
    label(x(ts[0]),y-15,f'请求 {ts[0]:+.1f}',14,'#95591a',500,'middle')
    label(x(ts[2]),y-15,f'提交 {ts[2]:.1f}',14,'#624599',500,'middle')
    for f in frames[:2]:
        dt=(f['present']-t)*1000
        line(x(dt),y+14,x(dt),y+23,'#8194a6',5)
        label(x(dt),y+44,f'{dt:.1f}',14,'#465e72',400,'middle')
label(32,509,'第 2、3 段的请求早于输入。SceneKit 在输入后才读取相机，两段都显示了第二笔方向。',16,weight=500)
label(32,536,'按同帧模型、呈现姿态和 drawable 正值回执对应。未测手指按下或整页合成完成时间。',15,'#465e72')
print('\n'.join(svg+['</g></svg>']))
