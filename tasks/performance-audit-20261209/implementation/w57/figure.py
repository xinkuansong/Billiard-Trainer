"""First confirmed appearance of each exact pose in the shared trace, no interpolation."""
import json,math,sys
from html import escape
from pathlib import Path
p=Path(__file__).resolve().parent
gate=len(sys.argv)>1 and sys.argv[1]=='gate'
if gate:p=p/'gate'
data=json.loads((p/'visible.json').read_text())['modes']
v=['<svg xmlns="http://www.w3.org/2000/svg" width="1120" height="534" viewBox="0 0 1120 534" role="img" aria-label="两种刷新方案下实际输入等待与对应方向上屏时间">','<rect width="1120" height="534" fill="#f7fafb"/><g font-family="PingFang SC, system-ui, sans-serif">']
navy='#16446b';amber='#b55713';teal='#007565';soft='#526b79'
def label(x,y,s,size=15,c=navy,w=400,a='start'):
    v.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{c}" font-weight="{w}" text-anchor="{a}">{escape(str(s))}</text>')
def bar(x,y,x2,c,w):
    v.append(f'<path d="M{x},{y} H{x2}" stroke="{c}" stroke-width="{w}"/>')
def dot(x,y,c):
    v.append(f'<circle cx="{x}" cy="{y}" r="5" fill="{c}" stroke="white"/>')
stop=max(x['exact']['swap']for m in data.values() for x in m['inputs']if x['exact'])
step=10 if stop<140 else 20
duration=step*math.ceil((stop+5)/step)
def x(t):return 192+t*812/duration
label(32,42,'输入进入主线程后，哪一笔方向真正显示了？',25,navy,650)
label(32,70,'A16 iPad  ·  每日清台第一人称  ·  两段各六笔  ·  零点为各自第一笔进入主线程，单位 ms',15,soft)
bar(34,99,58,amber,7);label(68,105,'发出至接收',14,amber)
dot(194,99,navy);label(206,105,'进入主线程',14)
dot(330,99,teal);label(342,105,'对应方向首次确认上屏',14,teal)
label(593,105,'虚线表示该方向未单独确认上屏',14,soft)
for n in range(0,duration+1,step):
    label(x(n),136,n,13,soft,400,'middle')
    v.append(f'<path d="M{x(n)},145 V462" stroke="#dee5ea"/>')
for seq,mode in enumerate(('0','1')):
    for row in data[mode]['inputs']:
        y=156+seq*165+(row['i']-1)*26
        if row['i']==1:label(31,y+5,(('局部刷新','含早期通知') if gate else ('整页 D','局部刷新'))[seq],16,navy,650)
        label(116,y+5,'第 %d 笔'%row['i'],13,soft)
        bar(x(row['sent']),y,x(row['arrival']),amber,7)
        if row['exact']:
            t=row['exact']['swap']
            bar(x(row['arrival']),y,x(t),teal,1.5)
            dot(x(t),y,teal)
            label(x(t)+10,y+4,f'{t:.2f}',13,teal,600)
        else:
            v.append(f'<path d="M{x(row["arrival"])}, {y} h42" stroke="#91a4b2" stroke-dasharray="4 4"/>')
            label(x(row['arrival'])+50,y+4,'未确认',13,soft)
        dot(x(row['arrival']),y,navy)
bar(30,481,1088,'#dee5ea',1)
label(32,510,('早期通知隔离先测。' if gate else '局部刷新先测。')+'输入时间取自后台发送和主线程回调，显示由系统交换与 App 回执交叉确认。未包含手指触控识别。',14,soft)
v.append('</g></svg>')
(p/'visible.svg').write_text('\n'.join(v)+'\n')
