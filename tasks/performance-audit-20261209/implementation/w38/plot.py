"""Offline timing inspection. One page with two view angles, all submissions and both clocks."""
import json,sys
from pathlib import Path
h=Path(__file__).resolve().parent
data=[]
for arm in sys.argv[1:]:
 d=json.loads((h/(arm+'.json')).read_text())
 for m in d['result']['modes']:
  data.append(dict(arm=arm,frames=m['frames38']))
s="""<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>W38 · 绘制与上屏时序</title><style>
*{box-sizing:border-box}body{margin:0;background:#f6f5f1;color:#122e2d;font:16px/1.65 -apple-system,sans-serif}main{max-width:1010px;margin:auto;padding:3.8vw 20px}
header{display:flex;align-items:baseline;justify-content:space-between;border-bottom:2px solid;padding-bottom:15px;flex-wrap:wrap}
h1{font-size:clamp(23px,3vw,35px);line-height:1.4;margin:8px 0}small,.sub{color:#50625e;font-size:14px}button{background:none;color:inherit;padding:.6em 1em;font-size:15px;border:1px solid #537671;border-radius:6px;cursor:pointer}button[aria-pressed=true]{background:#154d45;color:white}
section{padding:12px 0}#stat{display:grid;grid-template-columns:repeat(auto-fit,minmax(135px,1fr));gap:10px;font-size:14px;color:#526461}strong{display:block;font-size:25px;color:#123e38;font-weight:550}
#timeline{border:1px solid #d3dbd6;background:white;border-radius:9px;padding:8px 0 0;overflow-x:auto}
svg{display:block;width:100%;min-width:660px}text{font-size:12px;fill:#28443f}#key{display:flex;flex-wrap:wrap;gap:16px;font-size:14px;margin:10px 0}
i{display:inline-block;width:11px;height:11px;margin-right:5px;border-radius:2px}input{width:100%;accent-color:#13554b}
table{border-collapse:collapse;width:100%;text-align:right;font-size:14px;white-space:nowrap}td,th{padding:8px;border-bottom:1px solid #d1d9d5}th{font-weight:500}td:first-child,th:first-child{text-align:left}.warning{color:#af3727}
td,strong,text{font-variant-numeric:tabular-nums}.wide{overflow:auto}</style>
<main><header><div><small>每日清台 3D　/　A16 iPad　/　W38</small><h1>从绘制请求到实际显示</h1></div><div><button onclick="pick(0)">E1 第一</button> <button onclick="pick(1)">E1 第三</button> <button onclick="pick(2)">E2 第一</button> <button onclick="pick(3)">E2 第三</button></div></header>
<p class="sub">E1 跟随页面时钟，E2 尝试提前请求首帧，并在 GPU 完成后交付。E1 展示活动段，E2 同时展示松手后的积压和缺失记录。E2 未通过完整配对校验。横轴以首笔调瞄投递为零点，单位为毫秒。上排为渲染队列，下排为 GPU 命令时间跨度。</p>
<section id="stat"></section>
<div id="key"></div><div id="timeline"></div>
<label for="pos" id="range"></label><input type="range" id="pos" min="0" value="0" step="1" oninput="draw()">
<div class="wide"><table><thead><tr><th>绘制序号</th><th>请求时间</th><th>排队耗时</th><th>取纹理耗时</th><th>编码耗时</th><th>GPU 跨度</th><th>交付时间</th><th>上屏时间</th></tr></thead><tbody id="body"></tbody></table></div>
<p class="sub">拖动滑块沿时间查看。问号表示记录结束时仍缺失回执。叉号表示收到了零时间回执，不能用回调时间替代。GPU 与 CPU 可以并行，时间跨度不能相加。上屏时间指画面回执，不保证某笔手势已经显示。这里的排队指渲染队列，与主线程调瞄排队分开。仅 E2 直接记录交付时间。</p></main>
<script>
const data=__DATA__,el=id=>document.getElementById(id),colors=['#a4b1af','#c68125','#1b8078','#7286c4','#014338','#bc4334'];let mode=0;
el('key').innerHTML=['渲染排队','等纹理','编码','GPU','有效上屏','零回执'].map((v,i)=>'<span><i style="background:'+colors[i]+'"></i>'+v+'</span>').join('');
const fmt=v=>v==null?'—':v.toFixed(2);
function pick(n){
 mode=n;const a=data[n].frames,z=a.filter(v=>v.on==null&&v.receipt!='missing').length,missing=a.filter(v=>v.receipt=='missing').length;
 document.querySelectorAll('button').forEach((b,i)=>b.setAttribute('aria-pressed',String(n===i)));
 el('stat').innerHTML=[['首次有效上屏',fmt(a.find(v=>v.on)?.on)+' ms'],['本图绘制',a.length+' 次'],['零回执 / 缺失',z+' / '+missing],['最长渲染排队',fmt(Math.max(...a.map(v=>v.queued)))+' ms']].map(([l,v])=>'<div>'+l+'<strong>'+v+'</strong></div>').join('');
 el('pos').max=Math.max(0,a.length-8);el('pos').value=0;draw()
}
function draw(){
 const n=Number(el('pos').value),a=data[mode].frames.slice(n,n+8);
 const left=Math.floor(a[0].issued/10)*10,right=Math.ceil(Math.max(...a.map(v=>Math.max(v.on||0,v.gpuEnd,v.commit)))/10)*10+5;
 const x=t=>70+(t-left)/(right-left)*805;
 let svg='<svg role="img" aria-label="本窗口逐帧时间线" viewBox="0 0 900 350">';
 for(let t=left;t<right;t+=Math.ceil((right-left)/100)*10){svg+='<path stroke="#e0e6e5" d="M'+x(t)+' 29v310"/><text x="'+x(t)+'" y="19" text-anchor="middle">'+t+'</text>'}
 a.forEach((v,i)=>{
 const y=41+i*38;
 svg+='<text x="12" y="'+(y+10)+'">#'+v.j+'</text>';
 function bar(s,t,j,h){svg+='<rect x="'+x(s)+'" width="'+Math.max(1,x(t)-x(s))+'" y="'+(y+h)+'" height="9" rx="2" fill="'+colors[j]+'"/>'}
 bar(v.issued,v.get,0,0);bar(v.get,v.ready,1,0);bar(v.start,v.encoded,2,0);bar(v.gpuStart,v.gpuEnd,3,12);
 if(v.on!=null)svg+='<path d="M'+x(v.on)+' '+(y-2)+'v25" stroke="'+colors[4]+'" stroke-width="3"/>';
 else svg+='<text style="fill:'+colors[5]+'" x="'+(x(v.gpuEnd)+1)+'" y="'+(y+9)+'">'+(v.receipt=='missing'?'?':'×')+'</text>'
 });el('timeline').innerHTML=svg+'</svg>';
 el('range').textContent='图中第 '+(n+1)+'–'+(n+a.length)+' 次绘制';
 el('body').innerHTML=a.map(v=>'<tr><td>#'+v.j+'</td>'+[v.issued,v.queued,v.fetch,v.encode,v.gpu,v.present].map(t=>'<td>'+fmt(t)+'</td>').join('')+(v.on==null?'<td class="warning">'+(v.receipt=='missing'?'缺失':'零回执')+'</td>':'<td>'+fmt(v.on)+'</td>')+'</tr>').join('')
}pick(0)
</script></html>"""
(h/'display.html').write_text(s.replace('__DATA__',json.dumps(data,separators=(',',':'))))
