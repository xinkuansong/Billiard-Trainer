"""First 150 ms. Draw only observed events in each arm, no reconstructed on-screen timestamps."""
from pathlib import Path
from html import escape
import json
home=Path(__file__).resolve().parent
def read(k):return json.loads(k.read_bytes())
s=['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1120 764" width="1120" height="764" font-family="PingFang SC, sans-serif"><title>首次拖动 150 毫秒</title><rect width="1120" height="764" fill="#f6f9fc"/>']
def text(x,y,label,size=15,c='#20384a',weight=400,anchor='start'):
    s.append(f'<text x="{x}" y="{y}" font-size="{size}" font-weight="{weight}" fill="{c}" text-anchor="{anchor}">{escape(label)}</text>')
def rect(x,y,w,h,c,info='',r=0):
    s.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{c}"><title>{escape(info)}</title></rect>')
def at(t):return 184+t*5.9
def bar(y,a,b,c,name):
    if a<150 and b>0:rect(at(max(a,0)),y-6,max(.8,at(min(b,150))-at(max(a,0))),12,c,f'{name}   {a:.3f} – {b:.3f} ms')
text(32,43,'每日清台 3D   ·   第一次拖动后的 150 毫秒',26,weight=650)
text(32,74,'A16 iPad   /   第一人称   /   两次原生自动化手势，按首次回调对齐。圆点为有效调瞄，数字为绘制请求序号。',15,'#50687e')
for i,role in enumerate(['control','isolated']):
    h=home/role
    m=read(h/'metrics.json');q=read(h/'intervals.json');o=read(h/'order.json');b=read(h/'blocked.json')
    top=94+i*285
    rect(22,top,1076,273,'white',r=12)
    text(40,top+31,['原通知','隐藏时隔离'][i],18,weight=630)
    text(184,top+31,'前三次绘制请求    '+'   /   '.join(f'{v["issue"]:.2f}'for v in o['frames'][:3])+' ms',15,'#385978',540)
    for t in range(0,151,30):
        text(at(t),top+60,'90 ms' if t==90 else str(t),13,'#a75b23' if t==90 else '#587389',anchor='middle')
        rect(at(t),top+69,1,186,'#a75b23' if t==90 else '#dfe9f1')
    for k,name in enumerate(['有效调瞄','3D 绘制请求','快照 / 页面求值','界面根命令','其中队列等待','求解回传等待','合成器首次读取']):
        y=top+83+k*27
        text(40,y+5,name,14)
        rect(184,y-1,885,2,'#f0f4f8')
    for row in o['inputs']:
        if row['enter']<=150:
            s.append(f'<circle cx="{at(row["enter"])}" cy="{top+83}" r="5" fill="#126bab"><title>调瞄 {row["i"]} · {row["enter"]:.3f} ms</title></circle>')
    for j,row in enumerate(o['frames']):
        if row['issue']<=150:
            x=at(row['issue'])
            rect(x-10,top+100,20,20,'#265079',f'{row["issue"]:.3f} ms',5)
            text(x,top+115,str(j+1),13,'white',600,'middle')
    for r in read(h/'window.json')['writes']:
        if r['at']<=150:
            rect(at(r['at'])-1,top+127,2,9,'#008479' if r['published'] else '#8997a6', f"写入 {r['at']:.3f} ms · 通知 {r['published']} 次")
    for r in q['labels']:
        if r['label']=='page' and r['t']<=150:rect(at(r['t'])-2,top+138,4,8,'#1e598d',f"页面求值 {r['t']:.3f} ms",1)
    for r in b['roots']:bar(top+164,r['a'],r['b'],'#aebecd','界面')
    for r in b['blocked']:
        if r['imageQueue']:bar(top+191,r['start'],r['end'],'#dc6735','队列')
    for r in q['solves']:bar(top+218,r['end'],r['received'],'#7448bf','回传')
    for j,row in enumerate(read(h/'reads.json')['frames']):
        t=row['firstRead']
        if t is not None and t<=150:
            x=at(t)
            rect(x-10,top+235,20,20,'#007565',f"第 {j+1} 份 3D 表面首次合成读取 · {t:.3f} ms",5)
            text(x,top+250,str(j+1),13,'white',600,'middle')
text(34,694,'快照上排绿色为写入并通知，灰色为仅写入。密集写入会重叠。下排蓝线为页面求值。竖线标出 90 ms。',15,'#42617b')
text(34,718,'橙色队列等待包含在灰色界面命令内，可能与紫色回传等待重叠，不能相加。',14,'#607789')
text(34,742,'末行数字对应前四次绘制请求。首次合成读取仅表明系统已读取这份画面，实际屏幕显示时间仍未确认。',14,'#42617b')
(home/'onset.svg').write_text('\n'.join(s+['</svg>'])+'\n')
