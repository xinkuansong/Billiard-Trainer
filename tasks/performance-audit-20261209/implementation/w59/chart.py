"""Plot the first changed direction with zero application receipts clearly separated from physical presentation."""
from pathlib import Path
import json
h=Path(__file__).resolve().parent
read=lambda k:json.loads((h/k).read_bytes())
data=read('latency.json')
parts=['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 604" width="1000" height="604" role="img"><title>W59 原生 3D 第二帧</title><rect width="1000" height="604" rx="15" fill="#112238"/>']
def label(x,y,v,size=17,color='#e7eff9',anchor='start'):
    parts.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" text-anchor="{anchor}" font-family="PingFang SC, system-ui, sans-serif">{v}</text>')
def rect(x,y,w,k,c):
    parts.append(f'<rect x="{x}" y="{y}" width="{w}" height="{k}" rx="2" fill="{c}"/>')
label(36,46,'真实手势快一帧，固定输入却慢一帧',28)
label(36,80,'每日清台 3D  ·  A16 iPad  ·  手势识别为零点  ·  每组一次，实际角度序列不同',17,'#b2c7df')
colors=['#4a91eb','#38c3ac','#f4bc5e']
for i,title in enumerate(['到球桌 GPU 完成','到合成完成','等待屏幕显示']):
    x=[38,290,496][i]
    rect(x,111,14,14,colors[i])
    label(x+24,124,title,16)
def px(t):return 130+t*7.25
for ms in [0,20,40,60,80,100]:
    rect(px(ms),172,1,151,'#334b63')
    label(px(ms),162,str(ms),14,'#b2c7df','middle')
label(936,162,'毫秒',14,'#b2c7df','end')
for i,(name,title) in enumerate([('baseline','原版'),('cached','高光缓存')]):
    y=201+91*i
    z=data[name]['first4'][1]
    label(35,y+6,title,18)
    values=[0,z['gpuEnd'],z['compEnd'],z['shown']]
    for j,c in enumerate(colors):rect(px(values[j]),y-13,px(values[j+1])-px(values[j]),26,c)
    rect(px(z['target'])-1,y-21,2,42,'#fff')
    label(px(z['shown'])+12,y+6,f"{z['shown']:.2f}",18)
    label(px(z['target']),y+42,'目标刷新 '+format(z['target'],'.2f'),15,'#b2c7df','middle')
rect(36,355,926,1,'#3c526c')
label(36,388,'原版合成后余量 1.46 ms，晚一拍。缓存后余量 9.09 ms，赶上目标刷新。',19)
label(36,425,'按系统交换确认。两组前两帧应用回执均为零，应用首次确认分别为 118.35 和 102.25 ms。',16,'#b2c7df')
label(36,455,'松手前能严格对应的新方向均为 30 个。缓存组在松手后出现了一次 33.33 ms 间隔。',16,'#b2c7df')
rect(36,482,926,1,'#3c526c')
label(36,517,'同进程固定输入  ·  首笔实际显示',19)
a=read('controlled.json')
for i,(k,title) in enumerate([('baseline','原版'),('cached','高光缓存')]):
    value=a[k]['first'][0]['shown']
    x=36+450*i
    label(x,554,title+'  '+format(value,'.2f')+' ms',18)
    rect(x,568,value*4,9,colors[i])
(h/'timing.svg').write_text('\n'.join(parts+['</svg>'])+'\n')
