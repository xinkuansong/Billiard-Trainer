"""Plot actual shot windows only. Queue counts are taken at each stop, not averaged."""
from pathlib import Path
import json

folder = Path(__file__).resolve().parent
data = json.loads((folder/'game.json').read_bytes())
ink,gray,teal,amber,rule = '#112E40','#50697B','#007569','#AA470C','#D9E4EB'
svg = ['<svg width="1120" height="784" viewBox="0 0 1120 784" xmlns="http://www.w3.org/2000/svg">',
       '<rect width="1120" height="784" fill="#F5F8FA"/>',
       '<g font-family="PingFang SC, Helvetica Neue, sans-serif">']
def text(x,y,s,size=18,color=ink,anchor='start',bold=False):
    svg.append(f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-size="{size}" font-weight="{600 if bold else 400}" fill="{color}">{s}</text>')
def line(x,y,x2,y2,color=rule):
    svg.append(f'<path d="M{x} {y} L{x2} {y2}" stroke="{color}" stroke-width="1.3"/>')
def rect(x,y,w,h,r,c):
    svg.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{c}"/>')

text(44,53,'每日清台 3D  ·  满桌开局后实打 13 杆',32,bold=True)
text(1072,51,'A16 iPad    /    W64 隔离版',19,gray,'end')
text(46,90,'普通杆平均 51.71 FPS，前 8 杆为 49.11 FPS，后 5 杆为 56.78 FPS。',21,gray)
rect(38,115,1044,590,18,'white')
text(67,155,'出杆到停球的平均上屏帧率',22,teal,bold=True)
text(1050,155,'目标 60 FPS',17,gray,'end')
text(67,412,'停球时仍在等待执行的绘制请求',22,amber,bold=True)
text(1050,412,'单位为次',17,gray,'end')
for n in (40,45,50,55,60):
    y = 350-(n-40)*7.25
    line(124,y,1050,y)
    text(106,y+6,n,16,gray,'end')
for n in (0,100,200,300):
    y = 598-n*.46
    line(124,y,1050,y)
    text(106,y+6,n,16,gray,'end')
line(124,646,1050,646)
text(107,633,'杆次',17,gray,'end')
text(107,678,'球数',17,gray,'end')
for i,shot in enumerate(data['shots']):
    x=154+i*72
    fps=shot['shot']['fps']
    y=350-(fps-40)*7.25
    svg.append(f'<circle cx="{x}" cy="{y}" r="6" fill="{teal}"/>')
    text(x,y-14,f'{fps:.1f}',18,teal,'middle',True)
    n=shot['pendingAtStop']
    rect(x-15,598-n*.46,30,n*.46,2,amber)
    text(x,586-n*.46,n,17,amber,'middle',True)
    text(x,633,i+1,18,ink,'middle',True)
    text(x,678,shot['balls'],18,gray,'middle')
text(46,742,'球数取出杆前最近一次采样，含母球。待执行数只统计可追溯至 GPU 完成记录的请求。',17,gray)
text(46,768,'各杆的球位、镜头和动作不同。排队的是绘制请求，绘制时才读取场景，不能按队长推算操作延迟。',17,gray)
svg.append('</g></svg>')
(folder/'game.svg').write_text('\n'.join(svg)+'\n')
