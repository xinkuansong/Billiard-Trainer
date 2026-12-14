"""Generate results.svg from the two native audits with python3 -B results.py."""
from pathlib import Path
import json,statistics as st
p=Path(__file__).parent
read=lambda f:json.loads((p/f).read_bytes())
a=read('native.json')
d=read('aim.json')
assert set(a)==set(d)=={'A1','B1','B2','A2'}
print("""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1050 527" role="img" aria-labelledby="title desc">
<title id="title">A16 iPad 两种操作的原生实测</title>
<desc id="desc">R21 的两次满桌单杆均改善。运杆起步和前段滚动仍有长间隔。第一人称拖瞄不同方向数两对变化不一致。</desc>
<style>text {font-family:'PingFang SC','Noto Sans CJK SC',sans-serif;font-variant-numeric:tabular-nums}</style>
<rect width="1050" height="527" rx="18" fill="#f5f7f6"/>""")
dark='#102c36'
muted='#49616c'
base='#768b9b'
green='#087468'
rust='#975323'
def label(x,y,s,size=16,c=dark,weight=400,anchor='start'):
    print(f'<text x="{x}" y="{y}" font-size="{size}" font-weight="{weight}" fill="{c}" text-anchor="{anchor}">{s}</text>')
def line(x,y,z,v,c,w=1,dash='none'):
    print(f'<path d="M{x} {y}L{z} {v}" stroke="{c}" stroke-width="{w}" stroke-dasharray="{dash}"/>')
def dot(x,y,c):
    print(f'<circle cx="{x}" cy="{y}" r="6" fill="{c}"/>')
label(34,44,'满桌单杆改善，运杆仍最慢',26,dark,650)
label(1014,42,'A16 iPad   /   原生 60 Hz   /   两组反向对照',16,muted,500,'end')
label(35,82,'第三人称击球',19,dark,600)
label(201,82,'实际显示间隔 ≤ 20 ms 的比例',16,muted)
dot(676,76,base)
label(690,82,'原版',16,muted)
dot(766,76,green)
label(780,82,'R21',16,green,600)
label(1014,82,'两杆平均 FPS',16,muted,500,'end')
def axis(v):return 219+(v-50)*11.8
for x in (50,60,70,80,90,100):
    line(axis(x),124,axis(x),323,'#dbe3e4')
    label(axis(x),113,f'{x}%',13,muted,400,'middle')
line(axis(95),124,axis(95),323,'#b76d42',1.6,'4 4')
label(axis(95),113,'95%',13,rust,650,'middle')
for j,(key,title) in enumerate([('stroke','运杆（含起步）'),('early','触球后 0.2–2.2 秒'),('late','2.2 秒后至停球'),('shot','整杆（含起步）')]):
    y=[151,202,253,309][j]
    if j==3:line(34,279,1015,279,'#c4d3d3')
    pair=lambda k:[st.mean(a[arm+i][key][k] for i in '12')for arm in 'AB']
    u,v=pair('share')
    left,right=axis(u),axis(v)
    label(35,y+6,title,16,dark,600 if j==3 else 450)
    line(left,y,right,y,'#a9c7c4',4)
    dot(left,y,base)
    dot(right,y,green)
    label(left-13,y+5,format(u,'.1f')+'%',15,muted,500,'end')
    label(right+13,y+5,format(v,'.1f')+'%',15,green,650)
    x,z=pair('fps')
    label(1014,y+6,f'{x:.1f} → {z:.1f}',17,dark,600,'end')
label(35,354,'虚线为首轮 95% 参考值。子区间只统计两端均在窗口内的间隔。短窗口边界可使帧数除以时长略超 60。',14,muted)
print('<rect x="18" y="374" width="1014" height="135" rx="13" fill="#173845"/>')
label(36,407,'第一人称拖瞄',19,'#ffffff',600)
label(201,407,'每段输入 79 笔，按呈现相机位置统计松手前不同方向的数量',16,'#e2edf0')
for j,i in enumerate('12'):
    u,v=(d[arm+i]['uniquePresentationPositions']for arm in 'AB')
    label(36+j*244,452,'第一对' if j==0 else '第二对',16,'#daeaee')
    label(111+j*244,453,f'{u} → {v}',26,'#ffffff',600)
label(1008,452,'两对变化方向不同，跟手收益待证',18,'#ffdaa9',600,'end')
label(36,489,'W69 与 W71 为独立诊断包。相机位置不能替代轨迹代次核对。未在这里测量整机耗电或温升。',14,'#c8dce0')
print('</svg>')
