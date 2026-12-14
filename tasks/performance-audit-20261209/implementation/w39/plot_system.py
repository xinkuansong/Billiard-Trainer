"""One wake, two independent clocks. All times are taken from the joined T1 sample."""
from pathlib import Path
import json,html
h=Path(__file__).resolve().parent
data=json.loads((h/'system.json').read_text())
f=data['frames']
a=json.loads((h/'T1.json').read_text())['frames']
out=['<svg xmlns="http://www.w3.org/2000/svg" width="1180" height="692" viewBox="0 0 1180 692" role="img" aria-labelledby="title desc">',
     '<title id="title">第一人称启动的首四帧</title><desc id="desc">第一个系统显示交换在 83 毫秒，首个 App 正值呈现时间在 116 毫秒。两次零回执都有对应的屏幕交换。</desc>',
     '<rect width="1180" height="692" fill="#f8faf8"/><g font-family="PingFang SC,Helvetica,sans-serif">']
def text(x,y,s,size=15,c='#173830',weight=400,anchor='start'):
 out.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{c}" font-weight="{weight}" text-anchor="{anchor}">{html.escape(str(s))}</text>')
def line(x,y,u,v,c,w=1,dashed=False):
 dash='stroke-dasharray="3 4"' if dashed else ''
 out.append(f'<path d="M{x} {y}L{u} {v}" stroke="{c}" stroke-width="{w}" {dash}/>')
def at(t):return 200+t*6.35
def dot(x,y,c):
 out.append(f'<circle cx="{x}" cy="{y}" r="5" fill="{c}" stroke="white" stroke-width="1.4"/>')
def band(x1,x2,y,c,width=7):line(at(x1),y,at(x2),y,c,width)
navy='#235989'; gold='#b8761b'; purple='#765abb'; red='#b9462f'; green='#007463'; slate='#516e66'
text(30,41,'首次调瞄后，球桌画面什么时候出现？',26,weight=650)
text(1146,39,'T1    /    A16 iPad    ·    第一人称    ·    单次采集',16,slate,500,'end')
text(31,76,'系统在 83.05 ms 交换了带有首笔机位的合成画面。App 首个正值时间出现在 116.38 ms，对应第 4 笔机位。',17)
for i,(name,c) in enumerate([('等待纹理',gold),('驱动处理',purple),('GPU 执行跨度',navy),('系统屏幕交换',green),('App 时间为零',red)]):
 x=40+i*221
 if i<3:line(x-8,115,x+8,115,c,7)
 elif i==3:dot(x,115,c)
 else:
    for j in [-1,1]:line(x-5,115-j*5,x+5,115+j*5,c,2)
 text(x+16,120,name,15,slate)
text(31,160,'首笔投递后 / ms',14,slate)
for t in range(0,141,10):
 text(at(t),160,t,13,slate,400,'middle')
 line(at(t),170,at(t),550,'#d8e2de')
for n,r in enumerate(f):
 p=a[n]; y=215+n*94; end=at(r['display'])
 text(30,y-5,'绘制 '+str(n+1)+'    ·    第 '+str(r['eye'][0])+' 笔',17,weight=600)
 text(30,y+20,'纹理 '+str(r['surface'])+'  →  屏幕 '+str(r['destination']),14,slate)
 if n:line(26,y-45,1154,y-45,'#c3d1cb')
 line(at(p['issue']),y,end,y,'#829c92',1,True)
 if p['ready']-p['get']>.5:band(p['get'],p['ready'],y-13,gold,7)
 band(*r['driver'],y-4,purple,7)
 band(*r['gpu'],y+5,navy,8)
 if r['appShown']==None:
    x=at(r['appCallback'])
    for j in [-1,1]:line(x-5,y+20-j*5,x+5,y+20+j*5,red,2)
    text(x+11,y+25,'零回执',13,red)
 dot(end,y,green)
 text(end+8,y-9,f"{r['display']:.2f}",15,green,600)
 if r['appShown']!=None:text(end+8,y+19,'回执吻合',13,slate)
text(30,586,'首帧驱动处理 16.11 ms，包含 397 次 Wire Memory，合计 7.59 ms。首帧 GPU 跨度 33.23 ms，其中片元执行合计 28.59 ms。',15)
text(30,620,'系统交换按每笔命令的纹理写入、合成依赖与内建屏幕记录匹配。红叉标在 App 回调到达时刻，无法单独判断是否丢帧。',15,slate)
text(30,652,'时间段可重叠。该次采集只含 6 笔脚本输入，不代表手指触屏到发光的延迟。',15,slate)
out.append('</g></svg>')
(h/'system.svg').write_text('\n'.join(out))
