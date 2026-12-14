"""Draw the actual timeline and independent metrics, using measured records only."""
from pathlib import Path
import json,html
h=Path(__file__).resolve().parent
d=json.loads((h/'compare.json').read_bytes())['results']
f={a['k']:a for a in json.loads((h/'surface-planes.json').read_bytes())['rows']}
ink='#122e40';muted='#486276';pale='#e6edf2';teal='#007965';blue='#2964af';rust='#b6451e'
out=['<svg xmlns="http://www.w3.org/2000/svg" width="1160" height="770" viewBox="0 0 1160 770" role="img" aria-labelledby="title desc"><title id="title">每日清台 3D 持续调瞄的等待和显示延迟</title><desc id="desc">第 28 帧错过刷新，第 29 帧按时显示但仍落后一帧，第 30 帧才追上。下方比较原生、页面局部、分离绘制、组合四次记录。</desc><g font-family="PingFang SC, Helvetica Neue, sans-serif">']
def rect(x,y,w,h,c,r=0):out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{c}" rx="{r}"/>')
def text(x,y,s,size=17,fill=ink,weight=400,anchor='start'):out.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{fill}" font-weight="{weight}" text-anchor="{anchor}">{html.escape(s)}</text>')
def line(x1,y1,x2,y2,c=pale):out.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{c}" stroke-width="1.3"/>')
rect(0,0,1160,770,'#ffffff')
rect(36,32,6,32,teal,3)
text(57,57,'恢复 60 帧后，画面何时追上手指？',30,ink,700)
text(1123,57,'每日清台 3D    /    A16 iPad    /    第一人称',16,muted,500,'end')
text(38,98,'W61 仅分离绘制，连续四帧的实际时间线',19,ink,600)
for x,c,s in [(553,blue,'取景至球桌 GPU 完成'),(790,'#e18d31','等待合成读取'),(959,teal,'读取至显示')]:
    rect(x,85,13,13,c,3);text(x+21,98,s,15,muted)
X=lambda x:142+(x-450)*6.8
for u in [459.997,476.661,493.328,509.99677,526.66010,543.326,559.991]:
    x=X(u)
    line(x,140,x,337,rust if round(u)==510 else pale)
    text(x,132,f'{u:.2f}',15,rust if round(u)==510 else muted,500,'middle')
text(38,132,'时间 / ms',15,muted)
text(979,132,'显示间隔',15,muted,500,'middle')
text(1082,132,'画面延迟',15,muted,500,'middle')
for i in range(27,31):
    z=f[i];y=167+(i-27)*48
    text(38,y+6,f'第 {i} 帧',17,ink,600)
    for a,b,c in [('will','end',blue),('end','sampled','#e18d31'),('sampled','swap',teal)]:
        rect(X(z[a]),y-8,X(z[b])-X(z[a]),16,c)
    rect(X(z['swap'])-2,y-12,4,24,ink,2)
    text(979,y+6,f"{z['gap']:.2f}",18,rust if i==28 else ink,600,'middle')
    text(1082,y+6,f"{z['age']:.2f}",18,rust if i in (28,29) else teal,600,'middle')
rect(36,353,1088,43,'#f1f6f9',7)
text(49,381,'第 28 帧在 496.12 ms 画完，系统到 510.76 ms 才读取。第 29 帧间隔恢复，画面仍晚一拍。第 30 帧才追上。',17)
text(38,438,'持续段实测',21,ink,650)
text(1123,438,'首个绘制回调 300 ms 后到松手前，约 1.1 秒',16,muted,400,'end')
for x,label in [(38,'隔离场景'),(284,'输入处理 P95'),(485,'回调到显示中位'),(770,'新方向数'),(954,'长间隔 / 确认帧')]:text(x,477,label,16,muted,500)
for i,(key,name) in enumerate([('59-native','原生对照  W59'),('page','仅页面局部  W61'),('surface','仅分离绘制  W61'),('54-core','组合记录  W54')]):
    z=d[key];v=z['values'];y=510+i*43
    line(38,y-20,1120,y-20)
    text(38,y+6,name,17,ink,500)
    for x,val,k,c in [(284,v['cost']['p95'],3,blue),(485,v['fromPan']['med'],1.9,teal),(770,z['strictFirst'],1.6,blue)]:
        rect(x,y-6,max(2,val*k),12,c,2);text(x+11+max(2,val*k),y+6,f'{val:.2f}' if x!=770 else str(val),16)
    text(956,y+6,str(v['long'])+' / '+str(v['age']['n']),17,rust if v['long']else ink,600)
line(38,660,1120,660)
text(38,697,'时间单位为毫秒。长间隔超过 25 ms。新方向要求输入、相机矩阵、应用回执与系统交换一致，首次显示计一次。',16,muted)
text(38,727,'四次输入不完全相同。W54 是历史组合记录，新接入候选的固定方向对照只验证结果一致性。',16,muted)
out.append('</g></svg>')
(h/'timing.svg').write_text('\n'.join(out)+'\n')
