"""Write a self-contained interactive timeline from the two independent UI tests."""
from pathlib import Path
import json
from html import escape

here=Path(__file__).resolve().parent
data=json.loads((here/'results.json').read_text())
labels={
 'touch':['程序控制，无触摸','直接拖动','透明同级视图接收拖动','停播放，保留 60 偏好','全程空闲，直接拖动','拖动后改位置','先后改位置，再请求重绘','无触摸，先后改位置再重绘'],
 'mutation':['仅请求重绘','位置赋原值','改位置，时长显式设为零','改位置，无显式事务','换成等价子节点','隐藏再恢复','透明度赋原值','改变透明度','空闲后仅请求重绘','空闲后仅改位置']}
groups=[('先看空闲后的两次独立操作','mutation',[8,9]),('触摸和播放设置','touch',range(8)),('把场景变化逐项拆开','mutation',range(8))]
doc=['''<!DOCTYPE html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>静止后为什么还在画</title>
<style>
body{background:#f2f6f4;color:#193e37;font:15px/1.6 system-ui;margin:0}
main{max-width:1120px;margin:24px auto;padding:0 16px}h1{margin:6px 0;font-size:28px}
section{background:white;border:1px solid #d6e3dc;border-radius:16px;margin:16px 0;padding:18px}
h2{font-size:18px;margin:0 0 10px}p{margin:4px 0}small{color:#35705e}
.scroll{overflow-x:auto}.grid{min-width:880px}.row{display:grid;grid-template-columns:220px 1fr 96px;align-items:center;
height:40px;border-top:1px solid #ebf0ec;font-size:14px}.row b{text-align:right}.row:first-child{border:0;color:#527067;font-size:12px}
.bar{position:relative;height:40px;background:repeating-linear-gradient(to right,#e6eeea 0 1px,transparent 1px 11.764706%)}
.bar span,.bar button{position:absolute;transform:translateX(-50%)}.bar span{top:10px}.bar button{border:0;cursor:pointer;padding:0;border-radius:2px}
.bar button:focus,.bar button:hover{z-index:5;outline:2px solid #111}
.draw{height:14px;top:15px;width:6px;background:#166e57}.early{background:#afbfba}
.edit{height:8px;top:4px;width:8px;background:#d97d26}.idle{background:#7164ad;height:26px;width:2px;top:9px}
output{display:block;padding:8px 12px;background:#eef5f2;border-radius:8px;margin-top:8px;font-size:14px}
footer{padding-bottom:24px;color:#516b65;font-size:13px}
</style><main><small>球迹　/　独立 SceneKit 场景　/　2026.12.12</small>
<h1>静止后为什么还在画</h1>
<p>约 317 ms 时，单独请求重绘后画了 1 次，单独改变节点位置后画了 8 次。两者在操作前都已多画 1 次。</p>
<p>横轴从手势结束或程序设定的等效时刻开始。每个条件只测一次，右侧统计紫线之后的全部绘制回调。</p>
<p><span style="color:#7164ad">┃ 空闲设置完成</span>　<span style="color:#be671b">■ 操作</span>　<span style="color:#166e57">┃ 之后的绘制</span>　<span style="color:#73867d">┃ 之前的绘制</span></p>''']
def btn(x,css,msg):
    assert 0<=x<=850
    name=escape(f'{x:.2f} ms · {msg}',quote=True)
    return f'<button class="{css}" style="left:{x/8.5:.6f}%" title="{name}" aria-label="{name}"></button>'
for title,group,subset in groups:
    doc.append(f'<section><h2>{title}</h2><div class="scroll"><div class="grid"><div class="row">操作<div class="bar">')
    doc.extend(f'<span style="left:{x/8.5}%">{x}</span>' for x in range(0,801,100))
    doc.append('</div><b>空闲后次数</b></div>')
    for index in subset:
        label=labels[group][index]
        r=data[group]['cases'][index]
        doc.append(f'<div class="row">{label}<div class="bar">')
        doc.append(btn(r['idle'],'idle',label+f' · 确认空闲设置，帧率偏好 {r["fps"]}'))
        for t in r['edits']:
            doc.append(btn(t,'edit',label+' · 操作结束'))
        for w,d,x in r['draws']:
            doc.append(btn(w,'draw' if w>r['idle'] else 'draw early',label+f' · 绘制开始，{d:.2f} ms 回调结束'))
        doc.append(f'</div><b>{r["postCount"]}</b></div>')
    doc.append('</div></div><output>点选标记或用 Tab 键查看实际时间。</output></section>')
doc.append('''<footer>iOS 26.3.1 模拟器 · 850 ms 窗口 · 未测真实呈现、温度或能耗。<a href="results.json">逐次记录</a></footer></main>
<script>for(const b of document.querySelectorAll("button")){
const show=()=>{b.closest("section").querySelector("output").textContent=b.title}
for(const e of ["click","focus","pointerenter"]) b.addEventListener(e,show)
}</script></html>''')
(here/'timeline.html').write_text('\n'.join(doc))
