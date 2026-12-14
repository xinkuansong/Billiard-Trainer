"""Build the two same-scale recognizer timelines without inferring missing frames."""
from pathlib import Path
import json,sys,html
base=Path(__file__).resolve().parent
d=Path(sys.argv[1])/'gesture'
from events import match
def marks(r):
    pans,aim,receipts,frames,t,seen,on,intervals=match(r)
    return r['release']-t,[i['t']-t for i in aim],[i['at']-t for i in seen.values()]
svg=['<svg xmlns="http://www.w3.org/2000/svg" width="1120" height="585" viewBox="0 0 1120 585" role="img" aria-label="同一次系统拖动脚本的输入与可匹配方向呈现时间">',
     '<rect width="1120" height="585" rx="20" fill="#f8fafc"/>','<g font-family="PingFang SC, sans-serif">']
def text(x,y,z,px=15,c='#19344f',w=400,anchor='start'):
    svg.append(f'<text x="{x}" y="{y}" font-size="{px}" fill="{c}" font-weight="{w}" text-anchor="{anchor}">{html.escape(z)}</text>')
def line(x,y,x1,y1,c,w=1):
    svg.append(f'<line x1="{x}" y1="{y}" x2="{x1}" y2="{y1}" stroke="{c}" stroke-width="{w}" stroke-linecap="round"/>')
def xpos(t):return round(168+550*t,2)
text(35,48,'拖动时，新瞄准方向多久出现一次？',29,w=650)
text(35,82,'A16 iPad  ·  每日清台 3D  ·  第一人称  ·  相同系统手势脚本各一次',17)
for p,t in enumerate(range(0,1601,200)):
    x=xpos(t/1000)
    text(x,128,str(t),14,'#57708b',anchor='middle')
    line(x,142,x,470,'#dbe4ed')
text(1070,128,'ms',14)
for n,(title,mode) in enumerate([('原生','native'),('E1 + F1','direct')]):
    r=json.loads((d/(mode+'.json')).read_bytes())
    duration,aim,shown=marks(r)
    stats=json.loads((base/'gesture.json').read_bytes())[mode]
    assert len(aim)==stats['accepted'] and len(shown)==stats['matched']
    y=169+171*n
    text(35,y,title,20,'#1c3957',650)
    text(170,y,'方向首次呈现间隔中位数  %.2f ms   ·   拖动 %.2f 秒'%(stats['changedGaps']['median'],duration),16,'#1c3957',600)
    for j,(c,items,label) in enumerate([('#3c65a9',aim,'调瞄回调'),('#008370',shown,'匹配的新方向')]):
        y0=y+42+48*j
        text(35,y0+4,label,15,c,500)
        line(168,y0,xpos(duration),y0,'#c2cfd8',1.5)
        for tx in items:line(xpos(tx),y0-12,xpos(tx),y0+12,c,3.5)
        text(1078,y0+5,str(len(items)),17,c,650,'end')
text(35,512,'每条短线代表一次实际记录。两次都从手势识别开始计时，时间轴未拉伸。',16)
text(35,543,'绿色只计松手前能唯一匹配输入的正值呈现回执。首次零回执、重复画面和无法认领的姿态未计入。',15,'#556c83')
print('\n'.join(svg+['</g></svg>']))
