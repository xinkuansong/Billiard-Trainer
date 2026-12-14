"""Plot measured transfer times and camera selection. All coordinates are relative to each sample's source."""
from pathlib import Path
import json,html
h=Path(__file__).resolve().parent
seq=json.loads((h/'sequence.json').read_text())
res={'T1':json.loads((h.parent/'w39/system.json').read_text()),'G1':json.loads((h/'system.json').read_text())}
w=1100
out=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="634" viewBox="0 0 1100 634" role="img" aria-labelledby="title desc">',
'<title id="title">提前准备纹理后的首帧对照</title><desc id="desc">两段记录均在第五次刷新首次交换。第二次读取机位的时序不同。</desc>',
'<rect width="1100" height="634" fill="#f8faf9"/><g font-family="PingFang SC,Helvetica,sans-serif">']
ink='#153b36'; gray='#44625e'; green='#007965'; purple='#7052aa'; blue='#305f9e'; gold='#ab6417'
def label(x,y,t,n=15,c=ink,b=400,a='start'):
 out.append(f'<text x="{x}" y="{y}" font-size="{n}" font-weight="{b}" fill="{c}" text-anchor="{a}">{html.escape(str(t))}</text>')
def line(x,y,xx,yy,c,s=1):
 out.append(f'<path d="M{x} {y} L{xx} {yy}" stroke="{c}" stroke-width="{s}" fill="none"/>')
def dot(x,y,c,r=5):
 out.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}"/>')
label(32,40,'提前准备纹理后，首帧仍在第 5 次刷新出现',26,b=650)
label(1064,38,'每日清台 3D    /    第一人称    ·    A16 iPad',15,gray,a='end')
label(32,74,'时间以各自首笔调瞄投递为零点。主图标出实测刷新时刻，圆点代表球桌画面进入系统交换。',16,gray)
for i,(text,color) in enumerate([('驱动处理',purple),('GPU 执行跨度',blue),('屏幕刷新','#96b2ac'),('首帧交换',green)]):
 x=38+i*195
 if i==2:line(x,97,x,111,color,2)
 elif i==3:dot(x,104,color)
 else:line(x-6,104,x+7,104,color,7)
 label(x+16,110,text)
label(1062,110,'单位  ms',14,gray,a='end')
for i,key in enumerate(['T1','G1']):
 y=181+104*i
 r=seq[key];f=res[key]['frames'][0]
 x=lambda t:185+9.35*t
 label(32,y,key,20,b=650)
 label(32,y+25,['保留 F1','提前准备 6 张纹理'][i],15,gray)
 for j,t in enumerate(r['pulses'][:5]):
    line(x(t),y-19,x(t),y+30,'#adc1bc',1.3)
    label(x(t),y-26,f'{j+1}  /  {t:.2f}',14,green if j==4 else gray,600 if j==4 else 400,'middle')
 line(x(0),y-19,x(0),y+30,gray)
 label(x(0),y-26,'0',14,gray,a='middle')
 line(x(0),y+6,x(f['display']),y+6,'#c9d8d3')
 for delta,k,c in [(-4,'driver',purple),(15,'gpu',blue)]:
    start,end=f[k]
    line(x(start),y+delta,x(end),y+delta,c,17)
    label((x(start)+x(end))/2,y+delta+5,f'{end-start:.2f}',13,'white',600,'middle')
 dot(x(f['display']),y+6,green,6)
 label(x(f['display'])+14,y+12,f"{f['display']:.2f}",17,green,600)
line(30,347,1070,347,'#cad9d4')
label(32,385,'第二帧读到哪一笔机位？',21,b=600)
label(32,413,'局部放大  /  以第 2、3 笔相机事务提交结束与第二次绘制读取时刻比较。',15,gray)
for i,key in enumerate(['T1','G1']):
 y=469+75*i;r=seq[key]
 x=lambda t:166+(t-32)*139
 label(32,y+5,key,18,b=600)
 line(x(32),y,x(38),y,'#adbfba')
 for j,t in enumerate([r['inputs'][1]['commit'],r['inputs'][2]['commit'],r['frames'][1]['will']]):
    c=gold if j==2 else blue
    dot(x(t),y,c)
    label(x(t),y+(25 if j==2 else -13),(['第 2 笔提交','第 3 笔提交','读取机位'][j])+f'  {t:.2f}',14,c,500,'middle')
 label(175,y-10,'读到第 '+str(r['frames'][1]['eye'][0])+' 笔',16,green,600)
label(32,611,'两段分别只采一次。提交顺序和输入抵达时刻有差异，不能据此认定提前驻留让操作更跟手。',15,gray)
out.append('</g></svg>')
(h/'onset.svg').write_text('\n'.join(out))
