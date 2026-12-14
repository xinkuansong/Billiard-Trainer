"""Read-only W67 frame budget. Run with --svg to emit the vector figure."""
from pathlib import Path
import math, statistics, sys, json, hashlib
src=Path(__file__).resolve().parents[2]/'performance-audit-20261209/implementation/w67/timeline.json'
assert hashlib.sha256(src.read_bytes()).hexdigest()=='33687ee45dfeb430a29a05489fd41d14ec8c165e0f0b0f7e8f6dc5ff8e8dd96c'
data=json.loads(src.read_bytes())
contact,stop=data['contact'],data['stop']
rows=[v for v in data['rows'] if 0<v['display']<stop]
goal=1000/60
assert len(rows)==325 and [v['i'] for v in rows if not v.get('agrees')]==[236]
groups=[('运杆',200,contact),('滚动全段',contact+200,stop),('滚动前段',contact+200,contact+2200),('滚动后段',contact+2200,stop)]
def stats(label,a,b):
    times=sorted(e['fragment'] for e in rows if a<=e['display']<b)
    p95=times[math.ceil(.95*len(times))-1]
    return dict(label=label,displayStart=a,displayEnd=b,count=len(times),min=times[0],mean=statistics.mean(times),
                median=statistics.median(times),p95=p95,max=times[-1],requiredPct=100*(1-goal/p95),
                underBudgetIfUniformReduction={k:sum(t*(1-k/100)<=goal for t in times)
                       for k in (0,5,10,15,20,25,30,35)})
summary=[stats(*g) for g in groups]
assert [g['count'] for g in summary]==[35,281,96,185]
if '--svg' not in sys.argv:
    print(json.dumps(summary,indent=2,ensure_ascii=False))
    raise SystemExit

ink='#122e37'
muted='#45616b'
dark='#094a4d'
green='#0a7d61'
orange='#bb4b1d'
print(f"""<svg xmlns="http://www.w3.org/2000/svg" width="1120" height="616" viewBox="0 0 1120 616" role="img" aria-labelledby="title desc">
<title id="title">A16 iPad，满桌单杆原生 GPU 片元处理时间</title>
<desc id="desc">持续运杆 35 帧和滚动 281 帧的片元处理时长均超过 16.67 毫秒。另标触球和首段。</desc>
<style>text {{font-family:'PingFang SC','Noto Sans CJK SC',sans-serif; font-variant-numeric:tabular-nums}}</style>
<rect width="1120" height="616" rx="18" fill="#f5f7f6"/>""")
def label(x,y,s,size=16,color=ink,bold=400,align='start'):
    print(f'<text x="{x}" y="{y}" fill="{color}" font-size="{size}" font-weight="{bold}" text-anchor="{align}">{s}</text>')
def box(x,y,w,h,fill):
    print(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}"/>')
def line(x1,y1,x2,y2,color,w=1,dash='none'):
    print(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="{w}" stroke-dasharray="{dash}"/>')
label(42,48,'满桌单杆的 GPU 片元处理时间',29,ink,650)
label(1075,46,'A16 iPad   /   W67 原生   /   1640 × 2360   /   4× MSAA',16,muted,500,'end')
label(43,81,'每个点代表一个有正上屏回执的画面。灰色区为每段开头 200 毫秒，单列于持续段统计之外。',17,muted)
X=lambda t:round(91+963*t/stop,2)
Y=lambda ms:round(335-18*(ms-15),2)
box(91,120,963,215,'white')
for a in [0,contact]:
    box(X(a),120,X(a+200)-X(a),215,'#e3e9e7')
for y in (16,18,20,22,24,26):
    label(73,Y(y)+5,str(y),14,muted,400,'end')
    line(91,Y(y),1054,Y(y),'#d7e1e1')
for t in range(7):
    label(X(t*1000),357,str(t),14,muted,400,'middle')
label(38,117,'毫秒',14,muted)
label(1054,357,'秒',14,muted,400,'end')
line(X(contact),120,X(contact),335,orange,1.5,'5,3')
label(X(contact)+8,140,'触球',15,orange,600)
line(91,Y(goal),1054,Y(goal),green,2,'6,4')
label(1043,Y(goal)-9,'60 帧预算    16.67 ms',15,green,600,'end')
for e in rows:
    assert 15<e['fragment']<26.9
    col=orange if e['display']<contact else dark
    print('<circle cx="{}" cy="{}" r="2.2" fill="{}"/>'.format(X(e['display']),Y(e['fragment']),col))
for i,g in enumerate([summary[0],summary[2],summary[3]]):
    left=45+i*350
    if i: line(left-19,390,left-19,531,'#c9d6d1')
    label(left,403,g['label']+'     '+str(g['count'])+' 帧',19,ink,600)
    label(left,440,'平均   {:.2f} ms      P95   {:.2f} ms'.format(g['mean'],g['p95']),16,muted)
    label(left,489,'{:.1f}%'.format(g['requiredPct']),36,orange if not i else dark,650)
    label(left,519,'让 P95 进入预算所需的等比例降幅',16,muted)
line(43,543,1075,543,'#c9d6d1')
label(42,572,'滚动前段取触球后 0.2 至 2.2 秒。全滚动持续段 P95 为 22.00 ms，所需降幅约 24.2%。',15,muted)
label(42,597,'该估算只改变片元处理时长。实际呈现、系统合成、跟手、电量和温升仍须分别验证。',15,muted)
print('</svg>')
