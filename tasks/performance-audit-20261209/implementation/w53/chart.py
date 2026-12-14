"""Rebuild the offline chart and the within-gesture descriptive comparison from joined data."""
from pathlib import Path
import json,statistics as st
K=Path(__file__).resolve().parent
read=lambda f:json.loads((K/f).read_bytes())
q=read('phase.json')
p=read('pan.json')['W53']
rows=[r for r in p['rows'] if r['active']]
ix=q['W53']['firstExtra']['k']
eligible=sorted((r for r in rows if r['k']>=ix and r['input']),key=lambda r:r['gpuSpan'])
count=len(eligible)//4
out=dict(first=ix,eligible=len(eligible))
for key,a in [('fast',eligible[:count]),('slow',eligible[-count:])]:
    out[key]=dict(frames=[r['k']for r in a],**{k:round(st.median(r[k]for r in a),4)for k in ('gpuSpan','toGPUend','postGPU','age','inputToPresent')})
(K/'within.json').write_text(json.dumps(out,indent=1)+'\n')
data=[{k:round(r[k],4) if r.get(k) is not None else None for k in ('k','input','toGPUend','postGPU','age','gap','gpuSpan','sample','display','inputToSample')}for r in rows]
html="""<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>每日清台 · 多出的一次刷新</title>
<style>
*{box-sizing:border-box}body{background:#f3f5f6;color:#132c37;margin:0;font:16px/1.6 -apple-system,BlinkMacSystemFont,sans-serif;font-variant-numeric:tabular-nums}
main{max-width:980px;margin:auto;padding:38px 22px}h1,h2,p{margin:0 0 10px}h1{font-size:clamp(26px,4vw,37px);line-height:1.3}h2{font-size:20px}small,.note{color:#526573;font-size:14px}.eyebrow{font-size:14px;color:#096757;font-weight:650;letter-spacing:1px}section{background:white;margin:20px 0;padding:22px;border:1px solid #dfe5e6;border-radius:16px}
button{background:#edf2f4;color:#1f4150;border:1px solid #d2dde2;border-radius:8px;padding:7px 12px;font-size:15px;cursor:pointer}button[aria-pressed=true]{background:#123945;color:white;border-color:#123945}
.row{display:flex;align-items:center;gap:12px;flex-wrap:wrap}.key{font-size:14px}.key:before{content:"";display:inline-block;width:12px;height:12px;background:var(--c);border-radius:3px;margin-right:6px}
svg{display:block;width:100%;height:auto}input{accent-color:#0a766d;min-width:80px;flex:1}.pill{padding:10px 13px;background:#f3f6f7;border-radius:10px;font-size:15px;margin:12px 0 0}.frame{display:grid;grid-template-columns:80px 1fr 90px;align-items:center;margin:11px 0;font-size:15px;text-align:right;gap:9px}.bar{height:26px;background:#eff4f5;display:flex;border-radius:4px;overflow:hidden}.bar i:first-child{background:#08796c}.bar i:last-child{background:#db8435}
@media(max-width:560px){section{padding:14px}main{padding:24px 10px}.frame{grid-template-columns:55px 1fr 73px;font-size:13px;gap:4px}.row{gap:7px}}
</style><main><p class="eyebrow">每日清台 3D　/　A16 iPad　/　第一人称</p>
<h1>显示恢复了每秒 60 帧，画面却仍晚一拍</h1>
<p>同一次系统拖动里，第 6 帧和上一帧相隔 33.33 ms。之后每隔约 16.67 ms 又有画面，显示的瞄准方向仍比之前多等一次刷新。</p>
<section><h2>把这一帧拆开看</h2><div class="row"><span class="key" style="--c:#08796c">取景到球桌 GPU 结束</span><span class="key" style="--c:#db8435">GPU 结束到呈现</span></div>
<div id="bars"></div><div class="row"><button id="back" aria-label="上一帧">−</button><input type="range" id="sel" min="3" max="78" value="6" aria-label="查看帧号"><button id="next" aria-label="下一帧">+</button><button id="jump">回到第 6 帧</button></div><div class="pill" id="readout" aria-live="polite"></div></section>
<section><h2>同一段拖动，延迟从哪一帧开始增加</h2><div class="row" id="switch"></div>
<p class="note" style="margin:14px 0 0">横轴为拖动中有正值回执的绘制帧号，纵轴为取得可绘制缓冲区到呈现的时间，单位 ms。</p>
<svg id="plot" viewBox="0 0 780 250" role="img" aria-label="逐帧显示延迟"></svg>
<p id="story"></p><small>两种渲染方式的取景顺序不同，因此这里统一从取到缓冲区开始计时。各段的输入时间和设备状态不完全一致。</small></section>
<p class="note">上图为 W53 的 76 个正值呈现帧。首两帧没有正值回执，不补值。GPU 结束仅指球桌命令缓冲区，呈现取应用记录的 presentedTime。没有测量屏幕实际发光时刻或独立的系统合成耗时。两张图的计时起点略有区别。</p>
<a href="../DAILY-3D-WAVE53-20261213.md">查看分析报告</a></main>
<script>
const frames=__FRAMES__,series=__SERIES__,el=s=>document.getElementById(s),fmt=n=>n.toFixed(2),sel=el('sel')
sel.max=frames.at(-1).k
function show(v){
 sel.value=v
 let i=+sel.value-frames[0].k,r=frames[i]
 let selected=i?[frames[i-1],r]:[r]
 el('bars').innerHTML=selected.map(a=>`<div class="frame"><span>第 ${a.k} 帧</span><div class="bar"><i style="width:${a.toGPUend/0.55}%"></i><i style="width:${a.postGPU/0.55}%"></i></div><strong>${fmt(a.age)} ms</strong></div>`).join('')
 el('readout').innerText=selected.map(a=>`第 ${a.k} 帧　取景到 GPU 结束 ${fmt(a.toGPUend)} ms，随后等了 ${fmt(a.postGPU)} ms。`).join('\\n')+'\\n'+(r.input?`第 ${r.input} 笔方向首次匹配，调瞄回调结束至显示 ${fmt(r.age+r.inputToSample)} ms。`:'该帧未记录为新方向的首次匹配。')
}
sel.oninput=()=>show(sel.value);el('back').onclick=()=>show(+sel.value-1);el('next').onclick=()=>show(+sel.value+1);el('jump').onclick=()=>show(6)
function plot(k){
 const d=series[k],x=a=>52+684*(a-d.x[0])/(d.x.at(-1)-d.x[0]),y=a=>207-(a-20)*3.55
 for (let b of el('switch').children)b.setAttribute('aria-pressed',b.id===k)
 let curve=d.x.map((n,i)=>x(n)+','+y(d.y[i])).join(' ')
 let grid=[25,40,55,70].map(t=>`<path d="M52 ${y(t)} H736" stroke="#dfe6e9"/><text x="8" y="${y(t)+5}">${t}</text>`).join('')
 el('plot').innerHTML=`<g fill="#455c69" font-size="16">${grid}<path d="M${x(d.k)} 23 V207" stroke="#c06b25" stroke-dasharray="4 4"/><text x="${x(d.k)+7}" y="20" fill="#a75418">第 ${d.k} 帧</text><polyline points="${curve}" fill="none" stroke="#08796c" stroke-width="3" stroke-linejoin="round"/>${[d.x[0],20,40,60,d.x.at(-1)].map(n=>`<text x="${x(n)}" text-anchor="middle" y="233">${n}</text>`).join('')}</g>`
 el('story').innerText=`第 ${d.k} 帧开始，取到缓冲区至显示的中位时间从 ${fmt(d.pre)} ms 变为 ${fmt(d.post)} ms。此后一直持续到松手。`
}
for (let [k,d] of Object.entries(series)){let b=document.createElement('button');b.id=k;b.innerText=d.title;b.onclick=()=>plot(k);el('switch').appendChild(b)}
show(6);plot('W53')
</script></html>"""
series={k:dict(title=title,k=q[k]['switch']['k'],pre=q[k]['before']['median'],post=q[k]['after']['median'],x=[a['k']for a in q[k]['rows']],y=[a['age']for a in q[k]['rows']])for k,title in [('W53','本次 W53'),('W52C','W52C'),('W51','W51 直绘'),('native','W51 原生')]}
(K/'index.html').write_text(html.replace('__FRAMES__',json.dumps(data,separators=(',',':'))).replace('__SERIES__',json.dumps(series,separators=(',',':'),ensure_ascii=False)))
