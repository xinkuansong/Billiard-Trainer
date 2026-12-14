"""Plot measured input dispatch and display moments on a single relative clock."""
from pathlib import Path
from html import escape
import json
p=Path(__file__).resolve().parent
read=lambda n:json.loads((p/(n+'.json')).read_bytes())
raw=read('delivery')
waits=raw['effects']['rows']+raw['row']['rows']
runs=read('timing')['runs']+read('row-timing')['runs']
labels=['原 D','白色渐变改覆盖','光斑单独绘制','球号栏独立','球号栏独立并缓存']
v=['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1120 522" width="1120" height="522" role="img" aria-label="W56 第二笔等待和实际交换，不同输入可能合并上屏">','<rect width="1120" height="522" fill="#f8fafb"/>','<g font-family="PingFang SC, system-ui, sans-serif">']
def txt(x,y,value,size=15,color='#152c3d',weight=400,anchor='start'):
    v.append(f'<text x="{x}" y="{y}" fill="{color}" font-size="{size}" font-weight="{weight}" text-anchor="{anchor}">{escape(str(value))}</text>')
def rect(x,y,w,height,color,r=3):
    v.append(f'<rect x="{x}" y="{y}" width="{w}" height="{height}" rx="{r}" fill="{color}"/>')
def dot(x,y,c):
    v.append(f'<circle cx="{x}" cy="{y}" r="5.4" fill="{c}" stroke="white" stroke-width="1.4"/>')
def x(ms):return 188+ms*7.6
navy='#16446b';amber='#b55713';teal='#007565';soft='#526b79'
txt(30,40,'第二笔输入在主线程排队，第二帧未必显示第二笔',24,navy,650)
txt(30,69,'A16 iPad  ·  每日清台第一人称  ·  以首笔回调进入主线程为零点，单位 ms',15,soft)
rect(33,91,20,8,amber);txt(62,101,'第二笔从发出到主线程接收',14)
dot(350,95,navy);txt(362,101,'第一帧交换',14)
dot(492,95,teal);txt(504,101,'第二帧交换及对应输入',14)
for n in range(0,111,10):
    rect(x(n),142,1,284,'#dde6eb',0)
    txt(x(n),132,n,12,soft,400,'middle')
for i,(r,d) in enumerate(zip(runs,waits,strict=True)):
    assert i==d['mode']==r['mode']
    y=169+i*57
    txt(30,y+5,labels[i],15,navy,550)
    u=d['secondSent'];w=d['secondReceived']
    a,b=r['rows'][:2]
    assert a['appMatch'] and b['appMatch'] and a['input']==1
    rect(x(0),y-1,x(b['swap'])-x(0),2,'#b5c8d3')
    rect(x(u),y-5,x(w)-x(u),10,amber)
    txt(x((u+w)/2),y-11,format(d['wait'],'.2f'),13,amber,600,'middle')
    dot(x(a['swap']),y,navy);dot(x(b['swap']),y,teal)
    txt(x(a['swap']),y-11,format(a['swap'],'.2f'),13,navy,600,'middle')
    txt(x(b['swap'])+11,y+5,format(b['swap'],'.2f')+' · 第 '+str(b['input'])+' 笔',14,teal,600)
rect(26,444,1068,56,'#e9f1f4',6)
txt(40,466,'五段各一次。前三段与后两段分别来自两个进程。只有球号栏独立且不开缓存时，两张对照图逐像素相同。',14,soft)
txt(40,488,'计时从调瞄回调算起，不包括真实触控识别。同一组计划输入的实际调度时刻会变化，不能据此排定方案快慢。',14,soft)
v.append('</g></svg>')
(p/'onset.svg').write_text('\n'.join(v)+'\n')
