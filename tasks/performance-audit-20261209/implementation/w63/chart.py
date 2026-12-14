"""Compact figure based solely on exported W63 JSON. No inferred temperature axis."""
from pathlib import Path
import math,json,html
h=Path(__file__).resolve().parent
r=json.loads((h/'drag.json').read_bytes())

A=r['windows'];p=r['power']['windows']
mins=['m'+str(n+1)for n in range(8)if 'm'+str(n+1) in A]
ink='#142d40';gray='#526878';teal='#007967';gold='#a05d04';blue='#2158a6';line='#d8e3e6'
svg=['<svg width="1200" height="920" viewBox="0 0 1200 920" xmlns="http://www.w3.org/2000/svg">','<rect width="1200" height="920" fill="#f4f8fa"/>','<g font-family="PingFang SC, Helvetica Neue, sans-serif">']
def t(x,y,text,size=20,color=ink,anchor='start',weight=400):
    svg.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" text-anchor="{anchor}" font-weight="{weight}">{html.escape(str(text))}</text>')
def l(x1,y1,x2,y2,c=line,w=1):
    svg.append(f'<path d="M {x1} {y1} L {x2} {y2}" stroke="{c}" stroke-width="{w}"/>')
def card(x,y,w,z):
    svg.append(f'<rect x="{x}" y="{y}" width="{w}" height="{z}" rx="16" fill="white" stroke="{line}"/>')
def f(x):return f'{x:.1f}'
def pt(x,y,c):
    svg.append(f'<circle cx="{x}" cy="{y}" r="5" fill="{c}"/>')
t(48,58,'每日清台 3D   /   A16 iPad 持续负载',34,ink,weight=650)
t(1152,53,'2026.12.14     W62-A',19,gray,'end')
t(48,96,'真实上屏回执  ·  60 Hz 目标  ·  2360 × 1640  ·  HDR  ·  4× MSAA  ·  无线采样',21,gray)
card(46,124,1108,304)
t(78,170,'持续拖瞄  ·  前 8 个完整分钟',25,ink,weight=600)
for x,c,label in [(595,teal,'球桌上屏帧 / 秒'),(855,blue,'相机姿态变化次数 / 秒')]:
    pt(x,162,c);t(x+14,168,label,18,c)
xx=lambda i:165+i*126
yy=lambda a:367-a*2.55
for a in (0,20,40,60):
    l(119,yy(a),1103,yy(a));t(101,yy(a)+6,a,17,gray,'end')
for field,c,delta in [('fps',teal,-12),('poseChangesPerSec',blue,24)]:
    for i,mi in enumerate(mins):
        x=xx(i);val=A[mi][field];y=yy(val)
        if i:l(xx(i-1),yy(A[mins[i-1]][field]),x,y,c,3)
        pt(x,y,c);t(x,y+delta,f(val),17,c,'middle',600)
for i,mi in enumerate(mins):t(xx(i),401,str(i+1),17,gray,'middle')
t(1120,401,'分钟',16,gray,'end')
card(46,446,1108,203)
t(78,489,'拖瞄期间整机耗电速率',24,ink,weight=600)
t(1117,488,'单位为每小时消耗满电的百分比',17,gray,'end')
vals=[p[mi]['system']['mean']for mi in mins]
for i,val in enumerate(vals):
    x=xx(i);ht=84*val/(max(vals)*1.1)
    svg.append(f'<rect x="{x-25}" y="{604-ht}" width="50" height="{ht}" rx="4" fill="#ffe0ab"/>')
    t(x,596-ht,f(val)+'%',17,gold,'middle',550);t(x,630,str(i+1),17,gray,'middle')
t(1120,630,'分钟',16,gray,'end')
card(46,666,1108,185)
full=A['continuous']
data=[('连续拖瞄',f(full['fps'])+' FPS','相机姿态每秒变化 '+f(full['poseChangesPerSec'])+' 次'),('超过 25 ms',str(full['over25'])+' 次','最长间隔 '+f(full['gap']['maximum'])+' ms'),('整机能耗',f(p['continuous']['system']['batteryPercent'])+'%','按满电容量估计'),('系统热状态','正常','用户反馈背面有点温热')]
for i,(label,val,sub) in enumerate(data):
    x=192+270*i
    if i:l(x-135,694,x-135,824)
    t(x,713,label,20,gray,'middle')
    t(x,768,val,33,ink,'middle',600)
    t(x,812,sub,16,gray,'middle')
t(49,891,'汇总取前 521 秒。第 523 秒拖瞄中断。功耗按整机估计，系统热状态无法换算成外壳温度。',18,gray)
svg+=['</g>','</svg>']
(h/'results.svg').write_text('\n'.join(svg))
