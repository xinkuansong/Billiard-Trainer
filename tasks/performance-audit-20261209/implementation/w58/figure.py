"""Separate confirmed pose timestamps from system composition stage counts."""
from pathlib import Path
from html import escape
import json,math
p=Path(__file__).resolve().parent
def read(name):return json.loads((p/(name+'.json')).read_bytes())
x=read('visible')['modes']
runs={r['mode']:r['rows']for r in read('layers')['runs']}
quality={r['mode']:r for r in read('quality')['modes']}
c=['#245371','#087462']
muted='#4a6371';ink='#132f41'
v=['<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="504" viewBox="0 0 1080 504" role="img" aria-label="首次调瞄的前四帧工作量和各笔方向的显示延迟">','<rect width="1080" height="504" fill="#f8fbfc"/><g font-family="PingFang SC,system-ui,sans-serif">']
def rect(x,y,w,h,col,r=0):
    v.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{col}"/>')
def text(x,y,val,size=15,col=ink,weight=400,a='start'):
    v.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{col}" font-weight="{weight}" text-anchor="{a}">{escape(str(val))}</text>')
text(32,41,'第二帧合成与实际瞄准方向上屏',26,ink,650)
text(32,73,'每日清台 3D  ·  A16 iPad  ·  第一人称固定六笔输入',15,muted)
for i,label in enumerate(('原高光','只缓存高光')):
    rect(738+i*140,56,21,13,c[i],2);text(767+i*140,68,label)
text(32,123,'系统合成片元区间数',18,ink,600)
text(495,123,'从每笔实际发出到同方向上屏（毫秒）',18,ink,600)
for k in range(4):
    y=152+61*k
    text(34,y+23,'第 '+str(k+1)+' 帧',15,muted)
    for i in [0,1]:
        a=runs[i][k].get('passes')
        if a is not None:rect(113,y+i*20,6.6*a,14,c[i],2)
        text(121+(6.6*a if a is not None else 0),y+12+i*20,a if a is not None else '未确认',14,c[i],550)
peak=max(row['exact']['fromSent']for m in x.values()for row in m['inputs']if row['exact'])
for k in range(6):
    y=153+40*k
    text(495,y+19,'第 '+str(k+1)+' 笔',14,muted)
    for i in [0,1]:
        row=x[str(i)]['inputs'][k]
        delay=row['exact']['fromSent'] if row['exact']else None
        w=395*delay/peak if delay else 0
        if w:rect(567,y+15*i,w,10,c[i],2)
        text(577+w,y+10+i*15,f'{delay:.2f}' if delay else '未单独确认',13,c[i],500)
rect(32,411,1015,72,'#e8f1f4',8)
q=quality[1]['screens']
text(48,440,'整窗对照  ·  静止差异 '+format(q['idle']['changed'],',')+' 像素，按住差异 '+format(q['down']['changed'],',')+' 像素。每张共 3,870,400 像素。',16,ink,600)
text(48,466,'每组一段。区间数不代表 GPU 占用率。未单独确认表示该笔未匹配到完整的绘制、交换和回执。',14,muted)
v.append('</g></svg>')
(p/'result.svg').write_text('\n'.join(v)+'\n')
