from aim import box,root,read,digest
from pathlib import Path
import json
if not __debug__:raise RuntimeError('assertions required')
report=read(Path(__file__).with_name('direct.json'))
buf=[]
put=buf.append
put('<svg width="1110" height="586" viewBox="0 0 1110 586" xmlns="http://www.w3.org/2000/svg" font-family="PingFang SC,sans-serif"><rect width="1110" height="586" fill="#f7fafc"/>')
def txt(x,y,t,size=15,color='#173247',weight=400,align='start'):
    put(f'<text x="{x}" y="{y}" text-anchor="{align}" font-size="{size}" font-weight="{weight}" fill="{color}">{t}</text>')
def line(x,y,r,b,stroke='#d2e1e9'):
    put(f'<line x1="{x}" y1="{y}" x2="{r}" y2="{b}" stroke="{stroke}"/>')
txt(40,50,'持续拖瞄时，每帧是否显示了新方向？',27,weight=650)
txt(40,82,'A16 iPad　第一人称满桌　同一段 79 笔输入　每个点代表持续窗口中的一次正显示回执',16)
for i,(label,color)in enumerate([('首次显示的方向','#03796d'),('已经显示过的方向','#d57128')]):
    put(f'<circle cx="{762+i*150}" cy="42" r="5" fill="{color}"/>')
    txt(774+i*150,47,label,14)
txt(40,129,'同材质对照',14,'#526b7c')
txt(210,129,'从首次取景后 300 毫秒起，按显示先后排列',14,'#526b7c')
txt(900,129,'新方向 / 帧',14,'#526b7c',400,'middle')
txt(1020,129,'中位延迟',14,'#526b7c',400,'middle')
for k,(label,path)in enumerate([('原生 B1',box/'B1'),('原生 B2',box/'B2'),('直绘候选',root/'output/performance-daily-wave74-20261214/device/direct')]):
    rec=report[path.name]
    for f,h in rec['freshness']['sources'].items():assert digest(path/f)==h
    s=read(path/'state.json')
    events=read(path/'block.json')['events']
    pos={tuple(x['pose'][12:15]):x['index']for x in s['steps']}
    ordered=lambda stage:sorted([e for e in events if e['event']==stage],key=lambda e:e['start'])
    w=ordered('will');g=ordered('get')
    stamps={a['id']:a['time'] for a in events if a['event']=='shown'}
    seen=set(); used=[]; count=0
    y=178+77*k
    line(40,y-35,1070,y-35)
    txt(40,y+5,label,18,weight=600)
    for a,b in zip(w,g):
        t=stamps[b['id']]
        if not s['steps'][0]['arrival']<=t<s['lift']:continue
        i=pos[tuple(a['p'][12:15])]
        if a['start']>=w[0]['start']+.3:
            color='#d57128' if i in seen else '#03796d'
            put(f'<circle cx="{215+10.4*count:.2f}" cy="{y}" r="4.25" fill="{color}"><title>{label}　第 {count+1} 帧　对应输入 {i}</title></circle>')
            count+=1
            if i not in seen:used.append(i)
        seen.add(i)
    assert used==rec['will']['steps'] and count==rec['will']['positive']
    txt(900,y+6,f'{len(used)} / {count}',19,'#16354c',650,'middle')
    txt(1020,y+6,"%.1f ms"%rec['will']['received'][0],18,'#16354c' if k!=2 else '#03796d',600,'middle')
line(40,372,1070,372)
txt(40,407,'起步仍有缺口',17,weight=600)
txt(210,407,'第一笔输入到首次正显示为 116.5 毫秒，直绘候选此时已经显示第 5 笔。松手后还有两次约 33 毫秒间隔。',15)
txt(40,445,'求解仍会落后',17,weight=600)
txt(210,445,'拖动中 30 次完整求解里有 29 次完成时已有更新输入。不能由相机方向推断同一帧的轨迹。',15)
line(40,474,1070,474)
txt(40,509,'以取景时间划入持续段，呈现早于松手。中位延迟从主线程接收对应输入算到首次匹配的实际呈现。',14,'#526b7c')
txt(40,539,'两次原生来自历史 W71，直绘为 W74 单次隔离记录。尚未验收同条件实打、节电或温升。',14,'#526b7c')
put('</svg>')
print('\n'.join(buf))
