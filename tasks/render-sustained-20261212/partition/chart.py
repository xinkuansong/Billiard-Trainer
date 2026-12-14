"""Standalone offline view of the mobile results."""
from pathlib import Path
import json
here=Path(__file__).resolve().parent
samples=json.loads((here/'aligned.json').read_text())
show={k:{t:samples[k][t] for t in ('aligned','without','AD','GD','timing','diff')}for k in ['third','first']}
page="""<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>台呢光照表 · A16</title>
<style>
*{box-sizing:border-box}body{margin:auto;padding:28px 5%;max-width:1060px;background:#fcfbf6;color:#193b39;font:16px/1.65 -apple-system,BlinkMacSystemFont,sans-serif}h1{font-size:clamp(26px,4.2vw,40px);margin:8px 0}h2{font-size:21px;margin:24px 0 2px}p,small{color:#49615f;margin:4px 0 14px}small{font-size:13px}nav{display:flex;flex-wrap:wrap;gap:10px}button{background:transparent;font:inherit;padding:6px 16px;color:inherit;border:1px solid #9faeaa;border-radius:18px}button[aria-pressed=true]{background:#124e49;color:#fff}section{display:grid;grid-template-columns:1fr 1fr;gap:18px}figure{margin:0}canvas{width:100%;display:block;border-radius:5px;background:#143d42}strong{font-size:23px;font-variant-numeric:tabular-nums}input{width:100%;accent-color:#146761}svg{display:block;width:100%}table{width:100%;font-variant-numeric:tabular-nums;border-collapse:collapse}th,td{text-align:right;border-bottom:1px solid #ccd7d1;padding:5px}th:first-child,td:first-child{text-align:left}footer{border-top:1px solid #bacbc6;margin-top:28px}a{color:inherit}@media(max-width:600px){section{gap:8px}body{font-size:14px}td,th{padding:4px}strong{font-size:19px}}
</style>
<small>CuePhys　/　2026.12.14　/　A16 iPad　·　2360 × 1640</small>
<h1>台呢光照表，多久能省回首帧开销？</h1>
<p>每日清台，固定相机与球位。实际场景离屏 GPU 计时，包含每段首帧建表。数据不包含触控、显示合成和长期能耗。</p>
<nav><button id="third">第三人称</button><button id="first">第一人称</button></nav>
<h2>命中区域</h2><p>用单独标记帧估算。每格代表 40 × 40 个屏幕像素，颜色越亮代表区域内读表比例越高。</p>
<section><figure>漏掉几何校正<br><strong id="count0"></strong><canvas width="590" height="410"></canvas></figure><figure>保留几何校正<br><strong id="count1"></strong><canvas width="590" height="410"></canvas></figure></section>
<h2>累计 GPU 耗时降幅</h2>
<nav><button id="AD">对正式算法</button><button id="GD">对八向直算</button></nav>
<svg viewBox="0 0 740 217" role="img" aria-label="累计降幅中位值与最差一组"></svg>
<input id="frame" aria-label="固定机位持续帧数" type="range" min="1" max="60" value="60"><div aria-live="polite" id="read"></div>
<p>绿线为四组中位值，棕线为该帧数下最差一组，正数表示更快。拖动可查 1–60 帧。各组曲线含自然波动。</p>
<h2>逐帧耗时 · 毫秒</h2><table><thead><tr><th>算法</th><th>首帧中位</th><th>中位</th><th>P95</th><th>P99</th></tr></thead><tbody></tbody></table>
<p id="diff"></p><footer><small>四组交错顺序。正式参照取每组首尾两臂的逐帧均值，耗时表列出各臂全部原始样本的分位数。<a href="README.md">读研究记录</a></small></footer>
<script>
const data=DATA18;
let view='third',ref='AD';
const el=id=>document.getElementById(id),pct=x=>(100*x).toFixed(2)+'%';
function draw(){
const d=data[view],r=d[ref],n=+el('frame').value;
for(const k of ['third','first','AD','GD'])el(k).setAttribute('aria-pressed',k===view||k===ref);
document.querySelectorAll('canvas').forEach((canvas,i)=>{
 const q=d[i?'aligned':'without'],ctx=canvas.getContext('2d');
 el('count'+i).textContent=pct(q.fraction)+' 屏幕像素';
 q.cells.forEach((row,y)=>row.forEach((v,x)=>{ctx.fillStyle='rgb('+(19+v*1.65)+','+(56+v*1.78)+','+(66+v*1.34)+')';ctx.fillRect(x*10,y*10,9.5,9.5)}))
});
const seq=[r.prefixWorst,r.prefixMedian],v=seq.flat(),low=Math.floor(Math.min(-.01,...v)*10)/10,high=Math.ceil(Math.max(.01,...v)*10)/10;
const X=i=>70+646*i/59,Y=v=>15+164*(high-v)/(high-low);
let s=[high,0,low].map(t=>`<text x="60" y="${Y(t)+5}" text-anchor="end">${Math.round(100*t)}%</text><path d="M70 ${Y(t)} H716" stroke="#a2b5ae"/>`).join('');
s+=seq.map((q,i)=>`<polyline points="${q.map((p,j)=>X(j)+','+Y(p)).join(' ')}" fill="none" stroke="${i?'#087364':'#ad7240'}" stroke-width="${i?3:2}"/>`).join('');
s+='<path stroke="#38524f" d="M'+X(n-1)+' 12 V181"/>';
document.querySelector('svg').innerHTML=s+[1,15,30,45,60].map(t=>`<text x="${X(t-1)}" y="202" text-anchor="middle">${t}</text>`).join('');
el('read').innerHTML='<strong>'+n+' 帧　'+pct(r.prefixMedian[n-1])+'</strong>　最差一组 '+pct(r.prefixWorst[n-1]);
document.querySelector('tbody').innerHTML=['A','G','D'].map((k,i)=>'<tr><td>'+['正式','直算','光照表'][i]+'</td>'+[d.timing[k].first,...d.timing[k].p50p95p99max.slice(0,3)].map(t=>'<td>'+t.toFixed(2)+'</td>').join('')+'</tr>').join('');
const a=d.diff.AD[0];el('diff').textContent='正式与光照表首张成片对比，共 '+a[1].toLocaleString()+' 个像素变化，最大通道差 '+a[0]+'/255，超过一级的有 '+a[2].toLocaleString()+' 个。';
}
for(const k of ['third','first'])el(k).onclick=()=>{view=k;draw()};
for(const k of ['AD','GD'])el(k).onclick=()=>{ref=k;draw()};
el('frame').oninput=draw;draw();
</script></html>"""
(here/'index.html').write_text(page.replace('DATA18',json.dumps(show,allow_nan=False,separators=(',',':'))))
