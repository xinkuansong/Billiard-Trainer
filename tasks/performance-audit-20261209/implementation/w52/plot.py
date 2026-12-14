"""Plot all late surface swaps on a common timeline. No interpolated samples."""
from trace52 import *
from html import escape
r=[z for z in read(base/'direct.json')['rows'] if z['kind']=='long']
assert len(r)==17
r.sort(key=lambda x:x['target']>0)
out=['<svg xmlns="http://www.w3.org/2000/svg" width="1100" height="836" viewBox="0 0 1100 836" role="img" aria-label="A16 的 17 次长间隔，球桌、系统合成和实际显示时刻"><rect width="1100" height="836" fill="#fafbfc"/>','<g font-family="PingFang SC, sans-serif" fill="#122134">']
def add(s):out.append(s)
def text(x,y,s,size=14,color='#122134',align='start',w=400):
    add(f'<text x="{x}" y="{y}" font-size="{size}" font-weight="{w}" fill="{color}" text-anchor="{align}">{escape(str(s))}</text>')
def line(x,y,u,v,c,a=1):add(f'<path d="M{x} {y} L{u} {v}" stroke="{c}" stroke-width="{a}" />')
def point(x,y,c,rect=False):
    if rect:add(f'<rect x="{x-5}" y="{y-5}" width="10" height="10" rx="1.6" fill="{c}"/>')
    else:add(f'<circle cx="{x}" cy="{y}" r="5" fill="{c}"/>')
def pos(t):return round(512+20*t,2)
colors=['#00695c','#2563c2','#c44e15','#162b42']
text(34,44,'球桌已经画完，为什么还要多等一次刷新？',26,w=650)
text(35,76,'每日清台 · 第一人称  /  A16 iPad  /  W51 直绘  /  每行对应一次 33.33 ms 的显示间隔',15,'#496075')
for label,x,c in zip(['球桌 GPU 结束','系统期望呈现','合成命令全部完成','实际显示交换'],[40,256,475,722],colors):
    point(x,112,c,c==colors[1]);text(x+15,117,label,15)
for t in [-15,-10,-5,0,5,10,15]:
    text(pos(t),157,'中间刷新 0' if not t else f'{t:+} ms',13,'#44576a','middle')
    line(pos(t),167,pos(t),740,'#768aa0'if not t else'#dfe6ec',1.8 if not t else 1)
text(35,157,'段 / 帧',13);text(970,157,'合成完成时间',13,align='middle')
for i,x in enumerate(r):
    y=188+i*31+26*(i>=14)
    if i==14:
        line(35,y-30,1060,y-30,'#bdc7d2')
        text(35,y-13,'以下 3 次的期望时刻已经在下一拍',13,'#225bb1')
    text(36,y+5,f"{x['n']} / {x['idx']:02d}")
    line(pos(x['tableEnd']),y,pos(x['actual']),y,'#b2c1d1',1.3)
    for k,c in zip(['tableEnd','target','completeAll','actual'],colors):
        point(pos(x[k]),y,c,k=='target')
    text(970,y+5,f"{x['completeAll']:+.2f} ms",14,colors[2],'middle')
text(35,778,'14 次合成晚于系统期望时刻，其中 10 次也晚于中间刷新。下方 3 次的调度原因仍需区分。',15,w=550)
text(35,807,'时间均相对中间刷新点。期望呈现字段不等于硬件截止线。圆点是记录的事件，连线仅用于阅读。',14,'#486176')
add('</g></svg>')
file=base/'intervals.svg'
file.write_text('\n'.join(out))
et.parse(file)
