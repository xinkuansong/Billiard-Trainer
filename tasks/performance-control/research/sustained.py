"""Plot serial offscreen command times on their own clocks; never infer on-screen FPS."""
from pathlib import Path
from statistics import median
import json,hashlib,sys
if not __debug__:raise RuntimeError('assertions required')
root=Path('output/local-test-runs')
sessions=[
 ('W68 滚动','1efc32fbb17f49d9aac2a8a581c5ab4b'),
 ('W75 运杆与滚动','2590fb1c33ee47baa5bed3896ecdce7d'),
 ('W68 转镜','ef5443c79c4d408ea5dc80deb8044415'),
 ('R20 材质定位','1543aab53b734b9cb1cdc7a32e6aecac'),
 ('W70 固定机位','34e5d576c81344f6bca19c33c77286c2')]
def session(uid):
    base=root/uid/'evidence/Lamps'
    s=json.loads((base/'started.json').read_bytes())
    blob=(base/'result.json').read_bytes()
    d=json.loads(blob)
    assert d['pid']==s['pid']
    data=[]
    for row in d['samples']:
        for e in row.get('time',row.get('times')):
            t,end=e[:2]
            assert end>t and (not data or t>=data[-1][1])
            data.append((t,end,(end-t)*1000,row['arm'],row['thermal']))
    start=data[0][0]
    data=[(t-start,end-start,span,arm,thermal)for t,end,span,arm,thermal in data]
    boundary=len(data)
    while boundary and data[boundary-1][2]>30:boundary-=1
    def cut(v):
        return dict(count=len(v),over30=sum(r[2]>30 for r in v),
            medianMS={tag:round(median(x[2]for x in v if x[3]==tag),4) for tag in sorted(set(x[3] for x in v))},
            costMS=round(sum(x[2]for x in v),4),thermal=sorted(set(r[4] for r in v)))
    full=cut(data)
    full.update(job=uid,sha=hashlib.sha256(blob).hexdigest(),beginAfterMarker=round(start-s['time'],4),
                seconds=round(data[-1][1],4),beforeTail=cut(data[:boundary]),tail=cut(data[boundary:]))
    if boundary<len(data):
        full.update(at=round(data[boundary][0],5),first=boundary+1,afterMarker=round(data[boundary][0]+start-s['time'],5))
    return full,data
def graph(reports):
    elements=[]
    put=elements.append
    def txt(x,y,content,size=13,weight=400,color='#1d3448',anchor='start'):
        put(f'<text x="{x}" y="{y}" font-size="{size}" text-anchor="{anchor}" font-weight="{weight}" fill="{color}">{content}</text>')
    def line(x,y,r,b,stroke='#dae4ea',extra=''):
        put(f'<line x1="{x}" y1="{y}" x2="{r}" y2="{b}" stroke="{stroke}" {extra}/>')
    put('<svg viewBox="0 0 1080 795" width="1080" height="795" xmlns="http://www.w3.org/2000/svg" font-family="PingFang SC, sans-serif"><rect width="1080" height="795" fill="#f8fbfd"/>')
    txt(34,44,'A16 离屏整帧耗时',27,650)
    txt(34,76,'含滚动的两组测试都在连续计时约 10 秒后出现长帧。其他三组在各自时长内未出现同样的连续慢段。',15)
    colors={'A':'#176abb','N':'#8396a6','B':'#058371','C':'#058371'}
    for j,(tag,label)in enumerate([('A','基线'),('N','同版'),('B','候选或定位程序')]):
        put(f'<circle cx="{725+j*91}" cy="38" r="4" fill="{colors[tag]}"/>')
        txt(736+j*91,43,label)
    X=lambda t:200+51*t
    for j,(name,(d,rows))in enumerate(reports.items()):
        b=213+123*j
        Y=lambda ms:b-1.36*ms
        put(f'<rect x="200" y="{b-98}" width="816" height="98" fill="white"/>')
        txt(34,b-68,name,16,600)
        txt(34,b-42,str(len(rows))+' 帧',13,400,'#51677d')
        if 'first'in d:txt(34,b-18,'末段连续 '+str(d['tail']['count'])+' 帧',13,600,'#ad4424')
        else:txt(34,b-18,str(d['seconds'])+' 秒',13,400,'#51677d')
        for m in [0,30,70]:
            line(200,Y(m),1016,Y(m));txt(189,Y(m)+4,m,12,400,'#687d8c','end')
        for t in range(0,17,2):
            line(X(t),b-98,X(t),b,'#e3eaf0' if t!=10 else '#cd7249','stroke-dasharray="4 3"' if t==10 else '')
            if j==4:txt(X(t),b+22,t,13,400,'#51677d','middle')
        for t,end,ms,tag,thermal in rows:
            put(f'<circle cx="{X(t):.1f}" cy="{Y(ms):.1f}" r="1.6" fill="{colors[tag]}"><title>{tag}　{t:.3f} 秒　{ms:.2f} ms</title></circle>')
        if 'first' in d:
            txt(719,b-82,'起点 %.3f s'%d['at'],12,600,'#ad4424')
    txt(200,758,'横轴为各组第一条计时命令开始后的秒数，纵轴为每条 GPU 命令起止间隔（毫秒）。',14)
    txt(200,781,'每组着色程序、姿态和时长均可能不同。图中未测系统频率或实机显示间隔。',13,400,'#51677d')
    return '\n'.join(elements+['</svg>'])
if __name__=='__main__':
    results={name:session(uid) for name,uid in sessions}
    if sys.argv[1:]==['svg']:print(graph(results))
    else:print(json.dumps({n:v for n,(v,_)in results.items()},ensure_ascii=False,indent=1))
