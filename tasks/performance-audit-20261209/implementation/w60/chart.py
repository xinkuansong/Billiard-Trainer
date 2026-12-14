"""Display the actual first input's command, including every stage before its first matched swap."""
from pathlib import Path
import json
h=Path(__file__).resolve().parent
rows=json.loads((h/'native.json').read_text())
history=json.loads((h/'transition.json').read_text())
s=['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1050 474" width="1050" height="474" role="img" aria-labelledby="title desc">',
   '<title id="title">每日清台第一笔方向的真机显示时间</title>',
   '<desc id="desc">W59 原始与高光组第一帧为旧方向。W60 两次第一帧方向正确，提交之前却有约八十毫秒建库时间。</desc>',
   '<rect width="1050" height="474" fill="#f7fafc" rx="12"/>',
   '<g font-family="PingFang SC, Microsoft YaHei, sans-serif" fill="#142f44">']
def text(x,y,q,size=15,bold=400,fill='#142f44',anchor='start'):
    s.append(f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-size="{size}" font-weight="{bold}" fill="{fill}">{q}</text>')
def box(x,y,w,ht,c):
    s.append(f'<rect x="{x}" y="{y}" width="{w}" height="{ht}" fill="{c}"/>')
def X(t):return 220+t*4.4
text(28,40,'第一笔瞄准方向，何时真正显示？',25,650)
text(28,68,'A16 iPad · 每日清台 3D 第一人称 · 从手势识别回调开始计时 · 每个条件一次',15,400,'#4b6275')
colors=['#cadee8','#45749c','#098278','#8262a6','#cb491e']
for x,c,label in zip([28,225,430,592,757],colors,['等到绘制新方向','绘制与提交等待¹','GPU 绘制','合成与呈现','其中创建着色器库']):
    box(x,90,15,15,c);text(x+23,103,label,14)
for t in range(0,161,20):
    box(X(t),144,1,218,'#d8e2eb')
    text(X(t),135,str(t),13,400,'#4b6275','middle')
text(961,135,'毫秒',13,400,'#4b6275')
for i,(key,label,hist) in enumerate([('59-baseline','W59  原始', '59 native'),('59-cached','W59  仅高光缓存','59 cached'),('60-baseline','W60  仅调唤醒','60 wake'),('60-cached','W60  唤醒＋高光','60 combined')]):
    y=157+55*i
    r=rows[key]
    f=r['firstShown']
    assert f['accepted']==1
    text(28,y+9,label,16,600)
    text(28,y+28,('首绘旧方向，第二帧更新' if r['first']['old'] else '首绘已读到新方向'),13,400,'#4b6275')
    stops=[0,f['will'],f['gpuStart'],f['gpuEnd'],f['shown']]
    for a,b,c in zip(stops,stops[1:],colors[:4]):
        box(X(a),y,X(b)-X(a),26,c)
    lib=history[hist]['largeEvents'][0]
    if lib['start']>=0:
        a=lib['start'];b=a+lib['duration']
        assert f['will']<=a<b<=f['did']
        box(X(a),y,X(b)-X(a),26,colors[4])
        text(X((a+b)/2),y+18,f"建库 {lib['duration']:.2f} ms",14,600,'white','middle')
    text(X(f['shown'])+10,y+19,f"{f['shown']:.2f} ms",16,650)
box(28,379,988,1,'#ccd8e1')
text(28,405,'¹ 蓝色与橙色合计从读取第 1 笔的绘制入口至 GPU 开始，包含提交和排队。W59 的首个旧方向帧不单独绘制。',14)
text(28,430,'四段手势后续输入不同，不能按柱长推算稳定收益。W59 在切换镜头时另有 58–60 ms 建库，未计入此图。',14)
text(28,454,'显示按同一表面、绘制命令、合成依赖和内屏交换判定。四段首笔均缺少同帧非零应用回执。',14)
s.append('</g></svg>')
(h/'timing.svg').write_text('\n'.join(s)+'\n')
