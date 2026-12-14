"""Draw each measurement, keeping paired deltas separate from the p95."""
from pathlib import Path
import json
r=Path(__file__).resolve().parent
s=['''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 950 378" width="950" height="378" role="img" aria-labelledby="title desc">
<title id="title">低机位八方向高光的实际降幅</title>
<desc id="desc">M5 Pro 强制两条原生材质。每行十二轮。降幅中位依次为 5.62%、4.82%、4.00%、2.40%。</desc>
<rect width="950" height="378" rx="16" fill="#f6f9fc"/>
<g font-family="system-ui, PingFang SC, sans-serif" fill="#172838">
<text x="25" y="37" font-size="22" font-weight="650">低机位 · 每组配对的 GPU 耗时降幅</text>
<text x="25" y="65" font-size="14" fill="#52677a">M5 Pro　原生研究球桌　2360 × 1640　4× MSAA　每点为一组，竖线为中位数</text>
<text x="783" y="101" text-anchor="middle" font-size="14">降幅中位</text>
<text x="884" y="101" text-anchor="middle" font-size="14">P95 变化</text>''']
def x(v):return 160+v*80
for i in range(8):
    color='#ad5a09' if i==5 else '#586f82'
    s.append(f'<text x="{x(i)}" y="101" font-size="14" text-anchor="middle" fill="{color}">{i}%</text>')
    s.append(f'<path d="M{x(i)},112v216" stroke="{color}" opacity="{.9 if i==5 else .18}" stroke-dasharray="4 4"/>')
for j,k in enumerate(['W30','B3']):
    t=json.loads((r/(k+'.json')).read_text())['arms']['G']
    for h,(key,name) in enumerate([('five','五球'),('three','三球')]):
        a=t[key]; y=138+54*(j*2+h)
        color=('#087867','#3656ad')[j]
        s.append(f'<text x="26" y="{y+5}" font-size="16" font-weight="620" fill="{color}">{k}　{name}</text>')
        used=[]
        for value in sorted(a['pairs']):
            cx=x(value*100)
            cy=next(k for k in [0,10,-10,20,-20]if all((xx-cx)**2+(yy-k)**2>=92 for xx,yy in used))
            used.append((cx,cy))
            s.append(f'<circle cx="{cx:.2f}" cy="{y+cy}" r="4.3" fill="{color}" fill-opacity=".70"><title>{value*100:.3f}%</title></circle>')
        s.append(f'<path d="M{x(a["gain"]*100):.2f},{y-21}v42" stroke="{color}" stroke-width="2.8"/>')
        s.append(f'<text x="783" y="{y+6}" font-size="17" text-anchor="middle" fill="{color}" font-weight="650">{a["gain"]*100:.2f}%</text>')
        delta=a['gpu']['G'][1]-a['gpu']['W'][1]
        ink='#a34511' if delta>0 else '#243e50'
        s.append(f'<text x="884" y="{y+6}" font-size="15" fill="{ink}" text-anchor="middle">{delta:+.3f} ms</text>')
s.append('<text x="25" y="357" font-size="14" fill="#52677a">橙色虚线为本轮 5% 研究筛查线。P95 变化用候选减原版，负数表示慢帧耗时下降。</text></g></svg>')
(r/'gains.svg').write_text('\n'.join(s)+'\n')
