"""Visualize the fixed first 60 actual GPU spans in each measured pair, including first write."""
from pathlib import Path
from statistics import median
import json,html
d=Path(__file__).resolve().parent
read=lambda k:json.loads((d/(k+'.json')).read_bytes())
window=read('joint')
color='#153448';mute='#496279';line='#dfebef';green='#00785d';blue='#236ab6';bad='#ba4721'
w=['<svg xmlns="http://www.w3.org/2000/svg" width="1160" height="730" viewBox="0 0 1160 730" role="img" aria-labelledby="title"><title id="title">W62 台呢和直绘的合并收益</title><rect width="1160" height="730" fill="white"/><g font-family="PingFang SC, Helvetica Neue, sans-serif">']
def text(x,y,t,size=16,c=color,weight=400,anchor='start'):
    w.append(f'<text x="{x}" y="{y}" font-size="{size}" font-weight="{weight}" text-anchor="{anchor}" fill="{c}">{html.escape(str(t))}</text>')
def rule(x,y,r,b,c=line):w.append(f'<path d="M{x} {y} L{r} {b}" stroke="{c}"/>')
text(36,49,'台呢优化和直绘合并后，收益能持续多久？',29,color,700)
text(1120,48,'A16 iPad   /   每日清台 3D   /   W62',17,mute,500,'end')
text(36,86,'每帧 GPU 耗时的配对降幅，按帧分段取四对的中位数。正数表示比 W61 使用原台呢时更快。',17,mute)
for side,(key,label,c) in enumerate([('first','第一人称拖瞄  ·  40 方向高光',blue),('third','第三人称固定镜头  ·  单次读表',green)]):
    x=36+side*554;v=read(key)
    text(x,141,label,21,color,600)
    runs=v['runs']
    def gpu(index):
        a=runs[index-runs[0]['n']]
        return [q['gpu']for q in a['rows'] if 0<=q['will']<=a['duration']]
    edges=[(0,20),(20,60),(-30,None),(0,None)]
    labels=['前 20 帧','第 21–60 帧','最后 30 帧','整段']
    y0=358
    for lvl in [20,15,10,5,0,-5]:
        y=y0-8.7*lvl
        rule(x+55,y,x+520,y,'#91a9b3' if lvl==0 else line)
        text(x+45,y+5,f'{lvl}%',14,mute,400,'end')
    for n,(lo,hi) in enumerate(edges):
        changes=[]
        for p in v['pairs']:
            a,b=[gpu(p[z])[lo:hi]for z in 'ab']
            changes.append(100*(1-(sum(b)/len(b))/(sum(a)/len(a))))
        val=median(changes)
        assert abs(val-[v['medians']['early'],window[key]['medians']['mean21to60'],window[key]['medians']['meanFinal30'],v['medians']['gain']][n])<.0002
        pos=x+116+n*115
        col=c if val>0 else bad
        y=y0-val*8.7
        w.append(f'<rect x="{pos-29}" y="{min(y,y0)}" width="58" height="{max(1,abs(y-y0))}" fill="{col}"><title>4 对降幅为 '+', '.join('%.2f%%'%v for v in changes)+'</title></rect>')
        text(pos,y-10 if val>0 else y+23,f'{val:+.2f}%',16,col,650,'middle')
        text(pos,429,labels[n],15,mute,400,'middle')
    a,b=v['arms'].values()
    for idx,(name,values) in enumerate([('GPU 慢帧 P95',[a['gpu']['p95'],b['gpu']['p95']]),('回调到显示中位' if side==0 else '取景到显示中位',[z['age' if side else 'lag']['p50']for z in [a,b]])]):
        y=482+41*idx;rule(x,y-27,x+520,y-27)
        text(x,y,name,17,mute,500)
        text(x+513,y,'%.2f  →  %.2f ms'%tuple(values),19,bad if idx==0 else color,600,'end')
    text(x,577,'未见跟手性收益' if side==0 else '绘制更快，慢帧耗时上升',20,c,600)
rule(36,607,1120,607)
text(36,644,'每组 4 对，交替先后顺序。第一人称复用相同的 79 笔输入，第三人称固定球位，首帧建表计入耗时。',16,mute)
text(36,675,'各时间段有重叠，整段帧数不同。P95 越低越好。两项候选均未达到更换默认研究基线的条件。',16,mute)
text(36,704,'数据来源为同一签名包内的 GPU 命令和屏幕显示回执。未测量耗电和温升。',15,mute)
w.append('</g></svg>')
(d/'results.svg').write_text('\n'.join(w)+'\n')
