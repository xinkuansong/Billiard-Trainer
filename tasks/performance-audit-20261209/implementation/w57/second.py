"""One common input, both camera matches and both display confirmations required."""
from pathlib import Path
import json
from html import escape
p=Path(__file__).resolve().parent/'gate'
read=lambda f:json.loads((p/f).read_bytes())
r={a['mode']:a['rows'][1]for a in read('timing.json')['runs']}
inputs=read('visible.json')['modes']
v=['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1100 505" width="1100" height="505" role="img" aria-label="第二笔方向从发出到上屏，按主线程、球桌与合成拆解">','<rect width="1100" height="505" fill="#f7fafc"/><g font-family="PingFang SC, system-ui, sans-serif">']
navy='#15344c';soft='#476170';accent='#ad481b';cyan='#006b68'
def label(x,y,s,z=14,c=navy,w=400,a='start'):
    v.append(f'<text x="{x}" y="{y}" text-anchor="{a}" font-size="{z}" font-weight="{w}" fill="{c}">{escape(s)}</text>')
def rect(x,y,width,height,color,rad=0):
    v.append(f'<rect x="{x}" y="{y}" width="{width}" height="{height}" fill="{color}" rx="{rad}"/>')
def x(t):return 157+t*12
colors=['#a4511a','#cc926a','#00766f','#356498','#c8d4e1']
label(31,39,'同一笔瞄准方向，为什么处理早了，上屏却晚了？',25,navy,650)
label(31,68,'A16 iPad  ·  第一人称  ·  零点为第二笔实际发出  ·  刻度与读数均为毫秒',15,soft)
for k,(xx,n) in enumerate(zip([32,203,384,596,835],['主线程排队','接收到提交','提交至球桌画完','球桌画完至合成结束','合成结束至实际换帧'])):
    rect(xx,93,20,10,colors[k],2);label(xx+28,104,n)
for t in range(0,71,10):
    label(x(t),139,str(t),13,soft,400,'middle')
    rect(x(t),149,1,181,'#dbe4ea')
for i,y in enumerate([188,283]):
    b=r[i]
    a=inputs[str(i)]['inputs'][1]
    assert b['k']==2 and b['input']==a['i']==2 and b['appMatch'] and b['swap']==a['exact']['swap']
    knots=[0]+[t-a['sent']for t in [a['arrival'],b['submit'],b['end'],b['compEnd'],b['swap']]]
    label(31,y+5,['按下局部刷新','再隔离早期通知'][i],15,navy,610)
    for k,(left,right) in enumerate(zip(knots,knots[1:])):
        assert right>=left
        rect(x(left),y-13,x(right)-x(left),26,colors[k])
    for idx,desc,dy,c in [(1,'收到',-22,accent),(3,'画完',36,cyan),(5,'上屏',-22,navy)]:
        label(x(knots[idx]),y+dy,desc+f' {knots[idx]:.2f}',14,c,620,'middle')
    target=x(b['targetRefresh']-a['sent'])
    v.append(f'<path d="M{target},{y-16} v37" stroke="#28384b" stroke-width="2" stroke-dasharray="4 3"/>')
    label(target,y+38,'目标刷新 '+format(b['targetRefresh']-a['sent'],'.2f'),13,soft,500,'middle')
rect(28,349,1044,126,'#e7eff5',8)
label(48,377,'第二笔排队少了 20.44 ms，球桌画完提前 15.96 ms，实际显示晚了 13.19 ms。',18,navy,650)
label(48,408,'候选的合成 GPU 区间在目标刷新前 0.09 ms 结束，命令完成记录在刷新后 0.16 ms。实际换帧落在下一拍。',15)
label(48,440,'同一进程各一段。色块表示时间点之间的间隔，包含等待与并行工作，不能据此换算 GPU 占用或长期帧率。',14,soft)
v.append('</g></svg>')
(p/'second.svg').write_text('\n'.join(v)+'\n')
