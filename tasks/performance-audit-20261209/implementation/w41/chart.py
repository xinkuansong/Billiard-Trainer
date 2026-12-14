"""Show the first native drag on one time axis. Auxiliary display matches are open circles."""
from pathlib import Path
from history import read
p=Path(__file__).resolve().parent/'native'
w,o,c=[read(p/(k+'.json'))for k in ('window','order','chain')]
assert w['run']==c['run']==o['run']
f=o['frames'][:4]
a,b=f[1]['issue'],f[2]['issue']
peak=max(w['native']['layer'],key=lambda r:r['ms'])
s=w['solve'][0]
X=lambda v:165+6.05*v
ink='#192e42'; grey='#526a80'; blue='#245699'; teal='#006d67'; red='#a74113'
svg=['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 590" width="1200" height="590" font-family="PingFang SC, sans-serif"><title>每日清台第一人称，首次手势回调后 160 毫秒</title><rect width="1200" height="590" fill="#f8fafc"/>']
def label(x,y,text,size=16,color=ink,anchor='start',weight=400):
    svg.append(f'<text x="{x:.2f}" y="{y}" text-anchor="{anchor}" fill="{color}" font-size="{size}" font-weight="{weight}">{text}</text>')
def line(x1,y1,x2,y2,color,width=1):
    svg.append(f'<path stroke="{color}" stroke-width="{width}" d="M{x1:.2f} {y1} L{x2:.2f} {y2}"/>')
def point(x,y,color,filled=True):
    svg.append(f'<circle cx="{x:.2f}" cy="{y}" r="5" fill="{color if filled else "white"}" stroke="{color}" stroke-width="2.5"/>')
def block(a,b,y,fill):
    svg.append(f'<rect x="{X(a):.2f}" y="{y-13}" width="{X(b)-X(a):.2f}" height="26" rx="5" fill="{fill}"/>')
label(34,43,'第二帧取到新机位后，下一次绘制请求隔了 63 毫秒',26,ink,weight=600)
label(34,76,'每日清台 3D   /   A16 iPad   /   E1 + F1 隔离版   /   一次自动化拖动，首次手势回调为 0 ms',16,grey)
for t in range(0,161,20):
    line(X(t),112,X(t),485,'#d5dee7')
    label(X(t),106,str(t),14,grey,'middle')
for y,text in [(145,'机位提交'),(213,'绘制请求'),(275,'主线程图层'),(330,'后台求解'),(387,'3D GPU'),(462,'内屏交换')]:
    label(34,y+5,text,16,ink,weight=600)
    line(X(0),y,X(160),y,'#d5dee7')
for i in o['inputs'][:7]:
    t=i['commit']
    if t>159:break
    point(X(t),145,teal)
    label(X(t),132,'第'+str(i['i'])+'笔',14,teal,'middle')
line(X(a),189,X(a),304,red);line(X(b),189,X(b),304,red)
line(X(a),189,X(b),189,red,2);label(X((a+b)/2),181,f'{b-a:.2f} ms',16,red,'middle',600)
for r in f:
    point(X(r['issue']),213,blue)
    label(X(r['issue']),237,f"#{r['seq']}   {r['issue']:.2f}",14,blue,'middle')
for r in w['native']['layer']:
    if r['start']>160:break
    if r['ms']>1:block(r['start'],r['end'],275,red if r==peak else '#e6ac84')
    else:line(X(r['start']),268,X(r['start']),282,red,2)
label(X((peak['start']+peak['end'])/2),281,f"RBLayer   {peak['ms']:.2f} ms",15,'white','middle',600)
block(s['start'],s['end'],330,teal)
label(X((s['start']+s['end'])/2),335,'首笔计算',14,'white','middle')
block(s['end'],s['received'],330,'#f7dfce')
label(X((s['end']+s['received'])/2),335,f"等主线程接收   {s['received']-s['end']:.2f} ms",14,red,'middle')
for i,r in enumerate(f):
    y=378+30*(i%2)
    block(*r['gpu'],y,blue)
    label(X(sum(r['gpu'])/2),y+5,'#'+str(r['seq']),14,'white','middle')
for r,d in zip(c['auxiliary'],c['strict']):
    t=next(x['at']for x in r['consumers']if 'at'in x)
    point(X(t),462,teal,d['status']=='PASS')
    label(X(t),446,'#'+str(r['seq']),14,teal,'middle')
    label(X(t),486,f'{t:.2f}',14,grey,'middle')
line(34,507,1165,507,'#d5dee7')
label(34,535,'空心点为合成读写和交换记录的旁证，前两帧 App 时间均为零。实心点有直接显示依赖。每帧只标首次关联。',16,grey)
label(34,563,'RBLayer 为界面图层的编码区间。区间与等待重叠，尚未确定阻塞点。GPU 条带表示起止跨度，可相互重叠。',16,grey)
(p/'onset.svg').write_text('\n'.join(svg+['</svg>'])+'\n')
