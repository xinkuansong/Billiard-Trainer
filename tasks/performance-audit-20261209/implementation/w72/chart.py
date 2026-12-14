"""Build a self-contained inspection chart using the W72 phase records."""
from phase import *
runs=read(here/'phase.json')['runs']
def small(u,fields):return {k:u[k]for k in fields.split()}
tracks={k:dict(f=[small(r,'i will getStart getEnd display get steady p m new')for r in v['frames']],
    m=[small(r,'i start end length request arrival sent')for r in v['moves']],
    p=[small(r,'g action start end')for r in v['previews']])for k,v in runs.items()}
assert sum(x['steady']and not x['new']for v in tracks.values()for x in v['f'])==98
doc="""<!doctype html><html lang="zh"><meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>W72 · 一帧里看到了哪一笔</title>
<style>
*{box-sizing:border-box} body{margin:0;background:#f4f6f8;color:#142D3D;font:16px/1.55 system-ui,-apple-system,sans-serif;font-variant-numeric:tabular-nums}main{max-width:1120px;margin:auto;padding:4vh 3vw}h1{font-size:clamp(24px,3vw,36px);margin:4px 0}p{margin:9px 0 16px}small,footer{color:#4e6274;font-size:14px}section{background:#fff;padding:20px;border-radius:18px;box-shadow:0 3px 14px #0e3c5710}button,select{font:inherit;background:white;padding:6px 12px;color:#154458;border:1px solid #c4d0d9;border-radius:8px}button{cursor:pointer}aside{display:flex;flex-wrap:wrap;gap:8px;align-items:center;margin-bottom:16px}#info{color:#06534f;background:#edf8f6;padding:13px;border-radius:10px}#scroller{overflow:auto}svg,table{min-width:720px;width:100%}table{font-size:14px;text-align:right;border-collapse:collapse}th,td{border-bottom:1px solid #e2e8eb;padding:8px 6px}th{color:#435667;font-weight:500}tr.hi{background:#fff2d6}footer{margin-top:15px}
</style><main><small>W72　/　A16 iPad　/　每日清台 3D　/　第一人称</small>
<h1>一帧里看到了哪一笔</h1><p>持续段共 237 次正显示回执，其中 98 次与上一帧取景相同。选择一帧，沿时间轴查看收到输入、等待纹理与画面呈现的顺序。</p>
<section><aside><select id="arm" aria-label="版本"><option>A1</option><option selected>B1</option><option>B2</option><option>A2</option></select><button id="back">上一处</button><select id="row" aria-label="选择重复取景"></select><button id="next">下一处</button><small id="count"></small></aside>
<div id="info"></div><div id="scroller"><svg viewBox="0 0 1000 307" role="img" aria-label="主线程与显示时间轴" id="plot"></svg><table>
<thead><tr><th>帧序号</th><th>取景 ms</th><th>取纹理耗时 ms</th><th>模型笔号</th><th>呈现笔号</th><th>正值显示 ms</th><th>距取景 ms</th></tr></thead><tbody id="list"></tbody></table></div></section>
<footer>A 采用原台呢，B 采用 R21。同一编号表示相同输入。时间相对首笔进入主线程，帧序号从 0 开始。橙色连接同一帧的取景与回执。最上两行数字为笔号与求解代次，轨迹画面对应代次未知。时间重合不能直接视作线程阻塞时长。仅显示测得的正回执，首两帧零回执另保留在原件。</footer></main>
<script>
const data=DATASET;
const $=s=>document.getElementById(s),fmt=n=>n.toFixed(2);
let rows=[];
function selectArm(){rows=data[$('arm').value].f.filter(x=>x.steady&&!x.new);
$('row').innerHTML=rows.map((r,i)=>'<option value="'+i+'">帧 '+r.i+' · 重复第 '+r.p+' 笔</option>').join('');
$('row').value=String(Math.max(0,rows.findIndex(r=>r.i===21)));draw()}
function draw(){
 const pos=+$('row').value,r=rows[pos],d=data[$('arm').value],j=d.f.indexOf(r),before=d.f[j-1],u=d.m[r.p];
 $('count').textContent=(pos+1)+' / '+rows.length;
 const txt=u.start<=r.will?'主线程已开始处理第 '+u.i+' 笔，距返回还有 '+fmt(u.end-r.will)+' ms。':'第 '+u.i+' 笔已发出，还需 '+fmt(u.start-r.will)+' ms 才进入业务回调。';
 $('info').textContent='上一帧取纹理用了 '+fmt(before.get)+' ms。'+txt+'本帧取景时，模型对应第 '+r.m+' 笔，呈现对应第 '+r.p+' 笔。';
 const lo=Math.floor((before.will-10)/10)*10,hi=Math.ceil((r.display+25)/10)*10;
 const x=t=>110+865*(t-lo)/(hi-lo),label=(x,y,s,c='#435667',size=13)=>'<text x="'+x+'" y="'+y+'" text-anchor="middle" fill="'+c+'" font-size="'+size+'">'+s+'</text>';
 let html='';
 for(let t=lo;t<=hi;t+=10){html+='<path d="M'+x(t)+' 29v244" stroke="#e8edf1"/>'+label(x(t),21,t)}
 const band=(l,h,y,c,n,emph)=>{if(h<=lo||l>=hi)return;const L=x(Math.max(lo,l)),W=x(Math.min(hi,h))-L;html+='<rect x="'+L+'" y="'+y+'" width="'+Math.max(W,1.3)+'" height="20" rx="3" fill="'+c+'" '+(emph?'stroke="#101d29" stroke-width="1.5"':'')+'/>';if(W>=20)html+=label(L+W/2,y+15,n,'white',12)};
 for(const z of d.m)band(z.start,z.end,49,'#037c74',z.i,z===u);
 for(const z of d.p)band(z.start,z.end,90,'#7351a1',z.g,false);
 for(const z of d.f){band(z.getStart,z.getEnd,173,'#ad5107',fmt(z.get),z===before);
 for(const [t,y]of [[z.will,142],[z.display,244]]){if(t<lo||t>hi)continue;const on=z===r;
 html+='<circle cx="'+x(t)+'" cy="'+y+'" r="'+(on?7:4)+'" fill="'+(on?'#cd6200':'#29679f')+'"/>'+label(x(t),y-12,z.p,on?'#ac5000':'#29679f')}}
 html+='<path d="M'+x(r.will)+' 148 V211 H'+x(r.display)+' V237" stroke="#cd6200" fill="none" stroke-width="2" stroke-dasharray="4 3"/>';
 ['调瞄回调','预览写回','取景笔号','取纹理 ms','显示笔号'].forEach((s,i)=>{html+=label(53,[64,105,146,188,248][i],s)});
 $('plot').innerHTML=html+label(52,21,'时间 ms');
 $('list').innerHTML=d.f.slice(j-1,j+3).map(z=>'<tr class="'+(z===r?'hi':'')+'">'+[z.i,fmt(z.will),fmt(z.get),z.m,z.p,fmt(z.display),fmt(z.display-z.will)].map(s=>'<td>'+s+'</td>').join('')+'</tr>').join('')
}
$('arm').onchange=selectArm;$('row').onchange=draw;
function change(i){$('row').value=String((+$('row').value+i+rows.length)%rows.length);draw()}
$('back').onclick=()=>change(-1);$('next').onclick=()=>change(1);selectArm();
</script></html>"""
(here/'timeline.html').write_text(doc.replace('DATASET',json.dumps(tracks,separators=(',',':'))))
