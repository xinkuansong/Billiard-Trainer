"""Render recorded ball-centre paths, excluding the post-capture centre snap."""
from pathlib import Path
import json, math, re

root=Path(__file__).resolve().parents[2]
out=root/'output/frozen-direct-strike-20261103'
data=json.loads((out/'direct.json').read_text())
rows=[r for r in data['rows'] if r['angleDegrees']==0]
source=(root/'QiuJi/Core/Physics/TableGeometry+QiuJi.swift').read_text()
section=source.split('private static let measuredCornerLip:')[1].split('private static let measuredMiddleLip:')[0]
lip=[tuple(map(float,p)) for p in re.findall(r'SIMD2\(([\d.]+), ([\d.]+)\)',section)]
svg=['<svg xmlns="http://www.w3.org/2000/svg" width="1800" height="1800" viewBox="0 0 1800 1800">',
 '<rect width="1800" height="1080" fill="#f6f8fb"/>',
 '<style>text{font-family:PingFang SC, sans-serif;fill:#17283d}.muted{fill:#586b80}</style>']
def text(x,y,s,size=24,fill=None):
    svg.append(f'<text x="{x}" y="{y}" font-size="{size}"'+(f' style="fill:{fill}"' if fill else '')+f'>{s}</text>')
text(60,65,'直接击打贴库目标球：不同力度的实际结果',38)
text(60,108,'只有一颗球 · 中杆无塞 · 固定沿库方向 · 原物理参数不变 · 以下力度均为杆头速度',23)
for i,r in enumerate(rows):
    x=60+i*140;ok=r['pocket']=='pocket_3';color='#087e67' if ok else '#c34349'
    svg.append(f'<rect x="{x}" y="145" width="125" height="100" rx="15" fill="{color}"/>')
    text(x+19,184,f'{r["cueSpeed"]:.1f} m/s',22,'white')
    text(x+35,225,'进袋' if ok else '未进',25,'white')
text(60,293,'同一袋口局部放大：图中曲线为球心轨迹，三幅使用相同比例',26)
for panel,speed in enumerate([1.2,1.4,6]):
    row=next(r for r in rows if abs(r['cueSpeed']-speed)<1e-5)
    left=60+panel*570; top=325
    ok=row['pocket']=='pocket_3';color='#087e67' if ok else '#c34349'
    svg.append(f'<rect x="{left}" y="{top}" width="540" height="625" rx="20" fill="white" stroke="#d7e0eb"/>')
    text(left+25,top+45,f'{speed:.1f} m/s  ·  '+('进袋' if ok else '未进'),29,color)
    text(left+25,top+80,f'目标球起速 {row["initialBallSpeed"]:.2f} m/s',21)
    x0=left+25;y0=top+110;scale=3150
    def xy(p): return x0+(p[0]-1.205)*scale,y0+(.715-p[1])*scale
    def points(ps): return ' '.join('%.2f,%.2f'%xy(p) for p in ps)
    svg.append(f'<defs><clipPath id="p{panel}"><rect x="{x0}" y="{y0}" width="490" height="435"/></clipPath></defs><g clip-path="url(#p{panel})">')
    svg.append(f'<polygon points="{points(lip)}" fill="#dceeff" stroke="#6499d2" stroke-width="1.5"/>')
    cx,cy=xy((1.312,.677))
    svg.append(f'<circle cx="{cx}" cy="{cy}" r="{.042*scale}" fill="#dceeff" fill-opacity=".65" stroke="#6499d2" stroke-width="1.5"/>')
    # Production pocket_3 CAD arcs and faces, in world XZ metres.
    for cx,cz,a,b in [(1.1671106,.740,270,315),(1.375,.5321106,135,180)]:
        ps=[(cx+.105*math.cos(math.radians(a+(b-a)*i/90)),cz+.105*math.sin(math.radians(a+(b-a)*i/90))) for i in range(91)]
        svg.append(f'<polyline points="{points(ps)}" fill="none" stroke="#637387" stroke-width="5"/>')
    for ps in [[(1.2413568,.6657538),(1.2823015,.7066985)],[(1.3007538,.6063568),(1.3416985,.6473015)]]:
        svg.append(f'<polyline points="{points(ps)}" fill="none" stroke="#637387" stroke-width="5"/>')
    capture=next((e['t'] for e in row['events'] if 'pocket' in e),math.inf)
    frames=[f for f in row['frames'] if f['t']<capture]
    svg.append(f'<polyline points="{points([f["p"] for f in frames])}" fill="none" stroke="{color}" stroke-width="3" stroke-linejoin="round"/>')
    contacts=[e for e in row['events'] if e.get('cushion',-1)>=6]
    for event in contacts:
        f=min(frames,key=lambda f:abs(f['t']-event['t']))
        assert abs(f['t']-event['t'])<1e-5
        x,y=xy(f['p']);svg.append(f'<circle cx="{x}" cy="{y}" r="5" fill="{color}" stroke="white" stroke-width="1"/>')
    # Show the real radius at the first contact to explain why the centre path
    # is offset from the physical jaw outline.
    first=min(frames,key=lambda f:abs(f['t']-contacts[0]['t']))
    x,y=xy(first['p']);svg.append(f'<circle cx="{x}" cy="{y}" r="{.028575*scale}" fill="none" stroke="{color}" stroke-opacity=".32" stroke-width="1.5" stroke-dasharray="5 4"/>')
    end=frames[-1]['p'];x,y=xy(end)
    svg.append(f'<rect x="{x-5}" y="{y-5}" width="10" height="10" fill="{color}"/>')
    svg.append('</g>')
    text(left+25,top+565,f'袋角碰撞 {len(contacts)} 次',23,color)
    text(left+25,top+600,'末端方点：'+('入袋前最后记录点' if ok else '最终停点（袋口外）'),20)
text(60,995,'蓝色区域＝当前捕获区域　灰线＝袋角轮廓　圆点＝碰库时球心　虚圆＝真实球半径',21)
text(60,1034,'进袋轨迹已去除捕获后“球心归到袋中心”的记录，未把该跳变画成真实运动；这是模拟数据，不是实拍。',20)
svg.append('</svg>')
(out/'direct-comparison.svg').write_text(''.join(svg))
