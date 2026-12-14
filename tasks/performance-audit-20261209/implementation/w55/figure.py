"""Show the observed order of work without inventing an internal compositor cutoff."""
from pathlib import Path
from html import escape
import sys
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import read,xml,group,val,fmt,sha
parts=['<svg xmlns="http://www.w3.org/2000/svg" width="1020" height="570" viewBox="0 0 1020 570" style="font-family:-apple-system,PingFang SC,sans-serif"><rect width="100%" height="100%" fill="#f4f8f7"/>']
def label(x,y,text,size=15,color='#163937',weight=450):
    parts.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" font-weight="{weight}">{escape(text)}</text>')
label(34,36,'第二帧为什么晚了一拍',25,weight=650)
label(34,64,'A16 iPad　·　每日清台 3D 　·　每段以第二帧的目标刷新为 0，单位 ms。条带表示 GPU 追踪区间。',15)
def x(t):return 917+t*53
def rect(a,b,y,color,title,height=16):
    parts.append(f'<rect x="{x(a):.2f}" y="{y}" width="{(b-a)*53:.3f}" height="{height}" fill="{color}"><title>{escape(title)}　{a:.3f} 至 {b:.3f} ms</title></rect>')
for j,k in enumerate(('stills','core')):
    y=90+j*202
    d=Path(sys.argv[1])/k/'gesture'
    p=read(d/'pipeline.json')
    r,n=p['rows'][1:3]
    path=d/'metal-gpu-intervals.xml'
    assert sha(path)==p['xml']['gesture/'+path.name]
    gpu=group(xml(path),'cmdbuffer-id')
    def frags(ids):
        return sorted([((val(z,'start')-p['origin'])/1e6-r['targetRefresh'],(val(z,'start')+val(z,'duration')-p['origin'])/1e6-r['targetRefresh'])for cid in ids for z in gpu[cid]if fmt(z,'channel-name')=='Fragment'])
    parts.append(f'<rect x="25" y="{y}" width="970" height="192" rx="10" fill="#fff"/>')
    label(43,y+29,['截图对照　·　当次交换','候选 D　·　晚一拍交换'][j],18,weight=640)
    label(677,y+29,'合成命令余量　%.2f ms'%(r['targetRefresh']-r['compComplete']),16,['#007269','#aa3936'][j],590)
    for idx,title in enumerate(['第二帧球桌','第二帧系统合成','第三帧球桌']):
        label(43,y+75+idx*37,title,14)
    for u in range(-14,1,2):
        parts.append(f'<path d="M{x(u)} {y+56}v104" stroke="'+('#ba423d'if u==0 else '#dfe8e7')+'" stroke-dasharray="4,3"/>')
        label(x(u)-7,y+179,str(u),13)
    for a,b in frags([r['table']]):
        if b>-14:rect(max(-14,a),b,y+61,'#73878c','第二帧球桌，可见区间')
    for a,b in frags([n['table']]):
        if b>-14 and a<1:rect(max(-14,a),min(1,b),y+135,'#416ccb','第三帧球桌，可见区间')
    for i,(a,b) in enumerate(frags(r['commands'])):
        rect(a,b,y+98,'#cc7026' if i<17 else '#00887a',f'合成片元 {i+1}')
    label(178,y+28+23,['', ''][j])
    label(44,y+51,'',12)
    label(347,y+29,['前 17 段共 1.05 ms，重叠 0','前 17 段共 4.57 ms，全部重叠'][j],14,'#924413',530)
label(37,522,'橙色为读取页面前的 17 段合成片元，绿色为其余合成片元，蓝色为第三帧球桌片元。图中只显示刷新附近的工作。',14)
label(37,549,'两次输入有差异。重叠不等于可以消除的耗时。第二帧的应用回执均为零，交换时刻来自独立系统记录。',14)
(h/'second.svg').write_text(''.join(parts)+'</svg>\n')
