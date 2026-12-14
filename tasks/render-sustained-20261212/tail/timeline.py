"""Produce an offline view of exact callback times. All traces are from the managed runs."""
from pathlib import Path
from html import escape
import json

here=Path(__file__).resolve().parent
def load(name):
    return json.loads((here/name).read_text())
def fmt(x):
    return f'{x:.2f}'
def point(t,kind,label):
    assert 0<=t<=850
    caption=escape(f'{fmt(t)} ms · {label}',quote=True)
    return f'<button class="evt {kind}" style="left:{t/8.5:.6f}%" title="{caption}" aria-label="{caption}"></button>'
doc=['''<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>松手后 850 毫秒 · 每日清台 3D</title>
<style>
body{color:#14332e;background:#f3f6f4;font:15px/1.6 system-ui,sans-serif;margin:0}
main{max-width:1120px;margin:28px auto;padding:0 20px 18px}h1{font-size:29px;margin:4px 0 6px;letter-spacing:-.4px}
p{margin:4px 0;color:#44645a}small{font-weight:640;letter-spacing:1.3px;color:#237057}
section{background:white;border:1px solid #d9e6e0;border-radius:16px;margin-top:20px;padding:20px}
h2{margin:0;font-size:20px} .bar{display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap}
.grid{min-width:845px;margin:0 14px 0 0}.scroll{overflow:auto;padding:0 0 8px}.scale,.line{display:grid;grid-template-columns:116px 1fr;align-items:center}
.line{border-top:1px solid #e3ebe8;min-height:91px}.line strong{font-size:15px}.line span{font-size:13px;color:#50736c}
.track{height:90px;position:relative;background:repeating-linear-gradient(90deg,#e7efec 0 1px,transparent 1px 11.76470588%)}
.budget{position:absolute;height:26px;top:32px;left:0;background:#e0f4e9;border-right:2px solid #0c7053}
.evt{position:absolute;transform:translateX(-50%);padding:0;cursor:pointer;border:none}
.draw{top:36px;height:18px;width:6px;background:#175f53;border-radius:2px}.pending{background:#97aba5}
.update{top:68px;background:#bc721d;width:8px;height:8px;border-radius:99px}
.receipt{top:13px;width:10px;height:10px;transform:translateX(-50%) rotate(45deg);background:#6258ae}
.idle{top:25px;bottom:20px;width:2px;background:#155f4c}
.evt:focus,.evt:hover{outline:3px solid #0b211d;z-index:3}
.scale{margin-top:12px;font-size:12px;color:#57766e}.numbers{height:24px;position:relative}.numbers b{position:absolute;transform:translateX(-50%);font-weight:500}
.legend{display:flex;flex-wrap:wrap;gap:14px;margin:14px 0 0;font-size:13px}
output{display:block;background:#edf3f0;min-height:25px;padding:8px 12px;border-radius:9px;font-variant-numeric:tabular-nums}
footer{padding:14px 0;font-size:13px;color:#506760}
</style>
<main><small>球迹　 /　每日清台 3D　 /　2026.12.12</small>
<h1>松手后 850 毫秒</h1>
<p>横轴以拖瞄结束事件为零点。浅绿底止于首次退出连续调度。候选版在此后仍有绘制，持续到约 317 ms。</p>
<p>每个版本每个机位各一次模拟器手势。最终相机矩阵未严格配对，只对照过程。第三人称候选的最终轨迹晚一个绘制周期。</p>
<div class="legend"><span style="color:#175f53">┃ 有最终轨迹节点的绘制</span><span style="color:#758482">┃ 其余绘制</span><span style="color:#6258ae">◆ 最终解应用结束</span><span style="color:#a86412">● 视图更新结束</span></div>''']
baseline,trial=load('frames.json'),load('trial.json')
assert baseline['snapshot']==trial['snapshot']
for k,name in [('1','第一人称'),('3','第三人称')]:
    a,b=baseline['gestures'][k],trial['gestures'][k]
    doc.append(f'<section><div class="bar"><h2>{name}</h2><b>绘制回调　{a["frameCount"]} → {b["frameCount"]} 次</b></div>')
    doc.append('<div class="scroll"><div class="grid"><div class="scale">松手后 / ms<div class="numbers">')
    doc.extend(f'<b style="left:{i/8.5}%">{i}</b>' for i in range(0,801,100))
    doc.append('</div></div>')
    for r,label in [(a,'原版'),(b,'候选版')]:
        idle=r['idle'][0]
        doc.append(f'<div class="line"><div><strong>{label}</strong><br><span>{fmt(idle)} ms 退出<br>之后 {r["postIdle"]["draws"]} 次绘制</span></div><div class="track">')
        doc.append(f'<div class="budget" style="width:{idle/8.5}%"></div>')
        doc.append(point(idle,'idle',label+'首次退出连续调度'))
        doc.append(point(r['proof']['applied'],'receipt',label+'最终解应用结束'))
        doc.extend(point(v,'update',label+'视图更新结束') for v in r['updates']['updateUIViewEnd'])
        for i,f in enumerate(r['trace'],1):
            node='有最终轨迹节点' if f['hasNode'] else '尚未确认最终节点'
            doc.append(point(f['will'],'draw'+('' if f['hasNode'] else ' pending'),f'{label}绘制 {i} 开始，{fmt(f["did"])} ms 回调结束，{node}'))
        doc.append('</div></div>')
    doc.append('</div></div><output>可点选标记或用 Tab 键查看每次绘制和更新的时间。</output></section>')
doc.append('''<footer>冻结版本含已撤回的 W31 相机试接。时间来自应用回调，竖线宽度只为便于选择。回调次数不能换算为上屏帧率、GPU 耗时或耗电。<br>
<a href="frames.json">原版记录</a> · <a href="trial.json">候选记录</a> · <a href="comparison.json">逐项核验</a></footer></main>
<script>
for(const button of document.querySelectorAll('button')) {
 const reveal=()=>{button.closest('section').querySelector('output').textContent=button.title}
 for (const event of ['click','focus','pointerenter']) button.addEventListener(event,reveal)
}
</script></html>''')
(here/'timeline.html').write_text('\n'.join(doc))
