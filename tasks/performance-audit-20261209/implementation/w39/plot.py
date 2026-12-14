"""Generate a timing-only SVG from recorded requests and receipts, never from simulated clocks."""
from pathlib import Path
import json,sys,math,html
h=Path(__file__).resolve().parent
names=['E1']+sys.argv[1:]
rows=[]
for arm in names:
 data=json.loads(((h.parent/'w38' if arm=='E1' else h)/(arm+'.json')).read_text())
 for n,m in enumerate(data['result']['modes']):
    fr=m.get('frames39',m.get('frames38'))
    rows.append((n,arm,m['active']['firstOnMs'],fr[:4]))
rows.sort(key=lambda row:(row[0],names.index(row[1])))
ceil=math.ceil(max(max(max(f['on'] or f['callback'],f['gpuEnd']) for f in fr) for _,_,_,fr in rows)/25)*25
w=1180;rowHeight=146;height=170+rowHeight*len(rows)
out=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{height}" viewBox="0 0 {w} {height}">',
     '<rect width="100%" height="100%" fill="#f7f8f5"/><g font-family="PingFang SC, Helvetica, sans-serif" fill="#113b37">']
def label(x,y,s,pt=15,c='#113b37',wt=400,align='start'):
 out.append(f'<text x="{x}" y="{y}" font-size="{pt}" text-anchor="{align}" fill="{c}" font-weight="{wt}">{html.escape(s)}</text>')
def line(x,y,xx,yy,c,width=1,more=''):
 out.append(f'<path d="M{x:.2f} {y:.2f} L{xx:.2f} {yy:.2f}" stroke="{c}" fill="none" stroke-width="{width}" {more}/>')
def at(v):return 181+v/ceil*909
def dot(x,y,r,c):out.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}"/>')
label(26,39,'每日清台 3D   /   首次拖动后的四次绘制',25,wt=600)
label(1140,37,'A16 iPad     ·     毫秒',16,align='end')
for j,(s,c) in enumerate([('发出绘制请求','#193f41'),('等待纹理','#b97d20'),('GPU 命令跨度','#7588cb'),('零回执回调','#bf5548'),('正值呈现时间','#008372')]):
 x=32+j*209
 if j==3:
    for k in (-1,1):line(x-5,69+k*5,x+5,69-k*5,c,2)
 elif j in (0,4):dot(x,69,5,c)
 else:line(x-8,69,x+8,69,c,7)
 label(x+16,74,s,16)
step=25 if ceil<=225 else 50
for t in range(0,ceil+1,step):
 label(at(t),108,str(t),14,'#4b6462',400,'middle')
 line(at(t),118,at(t),height-51,'#d5e0da')
for n,(mode,arm,first,fr) in enumerate(rows):
 y=143+n*rowHeight
 if n:line(22,y-25,1155,y-25,'#b5c9bf')
 label(25,y+9,arm+' · '+['第一人称','第三人称'][mode],17,wt=600)
 label(25,y+44,'首个正值时间',14,'#536d67')
 label(25,y+70,f'{first:.1f} ms' if first else '未见',20,'#008372',600)
 for k,f in enumerate(fr):
    yy=y+k*30
    label(158,yy+5,str(k+1),13,'#657673')
    line(at(f['issued']),yy,at(f['on'] or f['callback']),yy,'#9daba9',1,'stroke-dasharray="3 3"')
    line(at(f['get']),yy,at(f['ready']),yy,'#b97d20',5)
    line(at(f['gpuStart']),yy+5,at(f['gpuEnd']),yy+5,'#7588cb',6)
    dot(at(f['issued']),yy,4,'#193f41')
    if f['on']:
        dot(at(f['on']),yy,5,'#008372')
        label(at(f['on'])+10,yy+4,f"{f['on']:.1f}",13,'#008372')
    else:
        for j in (-1,1):line(at(f['callback'])-5,yy+j*5,at(f['callback'])+5,yy-j*5,'#bf5548',2)
label(26,height-19,'时间零点为首笔输入投递。绿色圆点是系统报告的呈现时间，红叉仅代表收到了零时间回执，无法据此判定丢帧。GPU 命令可重叠。',14,'#536d67')
out.append('</g></svg>')
(h/'wake.svg').write_text('\n'.join(out))
