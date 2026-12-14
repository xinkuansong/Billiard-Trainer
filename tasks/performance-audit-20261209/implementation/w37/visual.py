"""Generate a standalone viewer for W37's measured overlaps only."""
from pathlib import Path
import json
d=Path(__file__).resolve().parent
data=json.loads((d/'overlap.json').read_text())
display={k:[{n:[[r['input'], round(r['left'],4), round(r['duration'],4),round(r['cpu'],4),r['returnedAfter']] for r in s[n]['events']] for n in s} for s in rec['modes']] for k,rec in data.items()}
html="""<!doctype html><html lang="zh-Hans"><head><meta charset="UTF-8"><title>每日清台 · 主线程和显示等待</title>
<meta name="viewport" content="width=device-width,initial-scale=1"><style>
body{margin:0 auto;max-width:1040px;padding:4vh 4vw;background:#f5f6f1;font:16px/1.6 system-ui,sans-serif;color:#133838}h1{margin:10px 0;font-size:clamp(24px,4vw,38px)}p{margin:10px 0}small,footer{color:#445f60}button,select{font:inherit;background:#fff;border:1px solid #20665b;padding:6px 12px;border-radius:6px;color:inherit}nav{display:flex;gap:7px;flex-wrap:wrap;margin:18px 0}button[aria-pressed=true]{color:white;background:#14584c}section{padding:14px 18px;margin:12px 0;border:1px solid #dce2df;border-radius:10px;background:white}header{display:flex;justify-content:space-between;align-items:baseline;gap:4px;flex-wrap:wrap}h2{font-size:18px;margin:0}strong{color:#ad401a}b{color:#007968}svg{width:100%;display:block;max-height:96px}output{display:block;min-height:28px;font-size:14px;font-variant-numeric:tabular-nums}footer,small{font-size:14px}input{vertical-align:middle;accent-color:#007968;width:min(400px,54vw)}.tag{font-size:13px;letter-spacing:1px}svg rect{cursor:pointer}</style></head>
<body><div class="tag">球迹　/　W37　/　A16 iPad</div>
<h1>渲染等纹理时，调瞄能继续吗？</h1>
<p>每个刻度是一笔输入。只看所选调用开始时，渲染线程恰好在等显示纹理的情况。<strong>橙色</strong>代表直到取到纹理后调用才返回，<b>绿色</b>代表调用先返回。灰色不在这个样本内。</p>
<nav><button id="one">第一人称</button><button id="three">第三人称</button><select id="method" aria-label="主线程步骤"><option value="cameraCommit">相机事务提交</option><option value="sight">视线检测</option><option value="matrix">矩阵比较与写入</option><option value="requestLiveTrajectoryPreview">实时预览请求</option></select></nav>
<label>选择第 <span id="idx"></span> 笔　<input id="pick" type="range" min="1" max="72" value="1" aria-label="输入序号"></label>
<main></main><footer>三组使用相同的程序调瞄序列。分母按各自实测时间取交集，每个视角均完整处理 72 笔。时钟重叠可定位同步现象，无法单独证明内部锁归属。C1 的连续显示有退步，D1 的排队和首次响应也未过关。第三人称没有视线检测。</footer>
<script>
const trace=DATA;const names={B2:'原视图',D1:'在场景更新回调内先取纹理',C1:'进入场景前独立取纹理'};
const q=s=>document.querySelector(s),method=q('#method'),pick=q('#pick');
let n=1;
function setMode(which){
 n=which; q('#one').setAttribute('aria-pressed',String(!n));q('#three').setAttribute('aria-pressed',String(!!n));method.options[1].disabled=!!n;method.value=n?'cameraCommit':'sight'; choose();
}
function choose(){const hit=trace.D1[n][method.value][0];pick.value=hit?hit[0]:1;draw()}
function draw(){
 const i=Number(pick.value),key=method.value;q('#idx').textContent=i;
 q('main').innerHTML=['B2','D1','C1'].map(k=>{
 const rows=trace[k][n][key]; const by=new Map(rows.map(z=>[z[0],z])),count=rows.filter(z=>z[4]).length;
 const bars=Array.from({length:72},(_,m)=>{const r=by.get(m+1);return `<rect x="${12*m+1}" y="6" width="9" height="45" rx="1" data-id="${m+1}" fill="${r?r[4]?'#c04a22':'#008575':'#e6ece9'}"/>`}).join('');
 const a=by.get(i);
 return `<section><header><h2>${k}　${names[k]}</h2><small>取到纹理才返回　<strong>${count} / ${rows.length}</strong></small></header><svg viewBox="0 0 864 59" role="img" aria-label="${names[k]}，${rows.length} 次重叠中有 ${count} 次在取到纹理之后返回">${bars}<rect x="${12*(i-1)}" y="2" height="53" width="11" stroke="#162c36" stroke-width="2" fill="none" pointer-events="none"/></svg><output>${a?`还需等纹理 ${a[1].toFixed(2)} ms　调用耗时 ${a[2].toFixed(3)} ms　线程 CPU ${a[3].toFixed(3)} ms`:rows.length?'本笔调用开始时没有重叠':'这组没有重叠样本'}</output></section>`;
 }).join('')
}
q('main').onclick=e=>{if(e.target.dataset.id){pick.value=e.target.dataset.id;draw()}};q('#one').onclick=()=>setMode(0);q('#three').onclick=()=>setMode(1);pick.oninput=draw;method.onchange=choose;setMode(1);
</script></body></html>"""
(d/'overlap.html').write_text(html.replace('DATA',json.dumps(display,separators=(',',':'))))
