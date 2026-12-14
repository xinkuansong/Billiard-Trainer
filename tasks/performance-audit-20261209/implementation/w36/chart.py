from pathlib import Path
import json
d=Path(__file__).resolve().parent
src=json.loads((d/'summary.json').read_text())['results']
groups={}
for k in ['B2','C1','C2','C3']:
    if k not in src:continue
    groups[k]=[]
    for m in src[k]['modes']:
        groups[k].append(dict(data=[[round(x[t],2) if x[t]!=None else None for t in ('wait','nudge','screen')] for x in m['inputs']],
            times=[round(t,3) for t in m['onsMs'] if t<1200], steady=m['active']['same200to1200'],
            slow=m['active']['gaps25'],match=m['samplesCaptured'],release=m['releaseWait'],
            queue=m['stats']['mainQueue']['p50'],tail=m['stats']['mainQueue']['p95']))
html="""<!doctype html><html lang="zh-Hans"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>每日清台 · 72 笔调瞄</title>
<style>
*{box-sizing:border-box}body{margin:auto;max-width:1100px;padding:3vh 4vw 48px;background:#f6f5ef;color:#142e33;font:16px/1.5 system-ui,sans-serif}small,p{color:#526467}h1,h2{line-height:1.2}h1{font-size:clamp(24px,4vw,40px);margin:10px 0}h2{font-size:18px;margin:0 0 8px}button{font:inherit;font-weight:600;padding:7px 17px;border:1px solid #14564e;background:white;color:#14564e;border-radius:6px}button[aria-pressed=true]{background:#14564e;color:white}nav{display:flex;flex-wrap:wrap;gap:8px;align-items:center}label{flex:auto;min-width:220px;margin-left:8px}input{width:65%;vertical-align:middle;accent-color:#1a665c}section{background:white;border:1px solid #e5e4df;padding:12px 17px;margin-top:12px;border-radius:12px;font-variant-numeric:tabular-nums}svg{display:block;width:100%;height:auto}p{font-size:14px;margin:8px 0}b{color:#15383a}output{font-size:14px}strong{color:#086e67}em{font-style:normal;color:#a23b19}footer{margin:14px 0;font-size:14px}</style>
<header><small>球迹　/　每日清台 3D　/　A16 iPad　/　W36</small><h1>输入要等多久，画面是否连贯？</h1>
<p>每组 72 笔程序调瞄。上图按输入序号画出 <strong>主线程排队时间</strong>，同一纵轴为 0–MAX ms，虚线为 16.67 ms。下图每条短线标记实际呈现，<em>橙色区间</em>表示相邻两帧超过 25 ms。</p></header>
<nav><button id="f">第一人称</button><button id="t">第三人称</button><label>第 <b id="idx"></b> 笔 <input aria-label="调瞄序号" type="range" id="sel" min="1" max="72" value="36"></label></nav>
<main></main><footer>呈现条带从第一笔投递起算，共 1.2 秒。末一秒计数区间为第 200 至 1200 毫秒。上屏配对仅限本笔返回至下笔开始前，相机三维位置一致且呈现回执有效的帧。无法配对的输入照常纳入排队统计。数据来自独立 Debug 包，未测真实触摸和功耗。</footer>
<script>
const v=DATA, max=MAX, sel=document.querySelector('#sel'), f=document.querySelector('#f'), t=document.querySelector('#t');
const names={B2:'原视图',C1:'直绘 · 主动取纹理',C2:'直绘 · 系统交付纹理',C3:'直绘 · 复用显示视图'};
let n=1;
function render(){
 const i=+sel.value-1;
 document.querySelector('#idx').textContent=i+1;
 f.setAttribute('aria-pressed',String(n===0));t.setAttribute('aria-pressed',String(n===1));
 document.querySelector('main').innerHTML=Object.keys(v).map(key=>{
 const g=v[key][n];const [w,u,a]=g.data[i];const y=x=>84-80*x/max;
 const bars=g.data.map((q,j)=>`<rect x="${j*12+2}" width="9" height="${Math.max(0.7,84-y(q[0]))}" y="${Math.min(83.3,y(q[0]))}" fill="${i===j?'#c64c18':'#158178'}"/>`).join('');
 const ticks=g.times.map((x,j,b)=> (j>0&&x-b[j-1]>25?`<rect x="${b[j-1]*.72}" y="96" width="${(x-b[j-1])*.72}" height="18" fill="#fac09c"/>`:'')+`<path d="M${x*.72} 96v18" stroke="#31476d" stroke-width="2"/>`).join('');
 return `<section><h2>${key}　${names[key]}</h2><p>排队中位 <b>${g.queue.toFixed(2)} ms</b>　P95 <b>${g.tail.toFixed(2)} ms</b>　末一秒呈现 <b>${g.steady} 帧</b>　位置配对 ${g.match}/72</p>
 <svg viewBox="0 0 864 120" role="img" aria-label="${names[key]}的 72 笔等待与画面呈现"><rect fill="#f3f6f4" width="864" height="84"/><rect x="${i*12}" width="12" height="84" fill="#f9ccae"/>${bars}<path d="M0 ${y(16.67)}H864" stroke="#263f51" stroke-dasharray="4 3"/><rect x="144" y="96" width="720" height="18" fill="#e9eefa"/>${ticks}</svg>
 <output>第 ${i+1} 笔　排队 ${w.toFixed(2)} ms　调瞄 ${u.toFixed(2)} ms　投递至配对呈现 ${a==null?'未匹配':a.toFixed(2)+' ms'}</output></section>`;
 }).join('');
}
sel.oninput=render;f.onclick=()=>{n=0;render()};t.onclick=()=>{n=1;render()};render();
</script></html>"""
scale=20+int(max(item[0] for modes in groups.values() for m in modes for item in m['data'])/20)*20
(d/'input.html').write_text(html.replace('MAX',str(scale)).replace('DATA',json.dumps(groups,separators=(',',':'))))
