from pathlib import Path
import json
here=Path(__file__).resolve().parent
def generate():
    raw=json.loads((here/'results.json').read_bytes())
    data={}
    for k in ['third','first']:
        r=raw[k]
        data[k]={key:r[key]for key in ['timings','coverage','limits','batch']}
    names={'P':'台呢平面范围 · 光照','S':'台呢边缘及其他 · 光照','I':'全部台呢 · 光照','L':'平面 · 已排除遮挡','V':'平面 · 需查球影','T':'全部台呢 · 简化材质','B':'球面','W':'木边与桌腿','U':'球杆','O':'球及其余桌体','F':'台呢、球及其余桌体','X':'木饰面 · 精确裁剪候选','N':'原版材质副本'}
    candidate={'C':'球杆合并','W':'木饰面合并','J':'两类一起合并','Y':'合并并加四角判断','N':'同版副本'}
    finish=json.loads((here/'finish.json').read_bytes())
    for k in ['third','first']:
        if k not in finish:
            data[k]['proposals']=None
            continue
        r=finish[k]
        data[k]['proposals']={key:r[key]for key in ['timings','coverage','limit']}
    page="""<!DOCTYPE html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>A16 球桌 · 材质开销</title>
<style>
*{box-sizing:border-box}body{background:#f8f8f2;color:#153835;margin:auto;max-width:1080px;padding:3.4vw 4%;font:16px/1.55 -apple-system,BlinkMacSystemFont,sans-serif;font-variant-numeric:tabular-nums}h1{font-size:clamp(26px,4vw,42px);letter-spacing:-.035em;margin:8px 0}h2{font-size:19px;margin:12px 0}p,small{color:#526563}p{margin:6px 0 16px}nav{margin:18px 0}button,select{font:inherit;color:inherit;background:transparent;padding:6px 14px;border:1px solid #829592;border-radius:18px;cursor:pointer}button[aria-pressed=true]{background:#0a5046;color:white}main{display:grid;grid-template-columns:1fr 1fr;gap:36px}section{min-width:0}strong{font-size:30px}#rows button{border:none;display:grid;grid-template-columns:2fr 1.65fr .83fr;align-items:center;width:100%;padding:8px 4px;border-bottom:1px solid #cbd7d0;border-radius:0;text-align:left;font-size:14px}#rows button[aria-pressed=true]{background:#daeae1;color:#143c37}#rows button:hover{background:#e2ece6}i{display:block;background:#16836f;height:10px}b{text-align:right}canvas{width:100%;display:block;background:#123f3d;border-radius:5px}small{font-size:13px}footer{border-top:1px solid #b4c6bf;margin-top:26px;padding-top:14px}table{width:100%;border-collapse:collapse;text-align:right;font-size:14px}td,th{border-bottom:1px solid #cbd7d0;padding:5px 2px}td:first-child,th:first-child{text-align:left}a{color:inherit}@media(max-width:760px){main{display:block}section+section{margin-top:22px}#rows button{grid-template-columns:1.8fr 1fr .7fr}body{font-size:15px}}
.card{background:#fff;border:1px solid #d5e0da;padding:12px 22px;border-radius:12px}.card p{font-size:14px;margin:13px 0 6px}.card th{font-size:13px}.card table{font-size:15px}
</style>
<small>CuePhys　/　A16 iPad　·　2360 × 1640　·　HDR　·　4× MSAA</small>
<h1>两盏相接的灯，能省多少计算？</h1>
<p>候选只合并相接灯板的漫反射积分，保留原高光与材质。点击机位切换两组数据。绿色表示 GPU 耗时下降，棕色表示耗时上升。</p>
<nav><button id="first">第一人称</button> <button id="third">第三人称</button></nav>
<section class="card"><h2>保留画面的候选</h2><div style="overflow-x:auto"><table style="min-width:540px"><thead><tr><th>改动</th><th>整场降幅</th><th>更快组数</th><th>P95 变化，ms</th><th>像素数 / 最大差</th></tr></thead><tbody id="proposals"></tbody></table></div><p id="quality"></p></section>
<h2 style="margin-top:30px">诊断实验 · 每帧的时间花在哪里？</h2>
<p>点击材质分组，查看简化它之后，整场离屏 GPU 耗时和画面发生的变化。每组单独与原版对照，百分比不能相加。除木饰面裁剪候选和原版副本外，测试刻意改变着色，只用于定位开销。</p>
<main><section><h2>整场耗时降幅</h2><div id="rows"></div><p id="limit"></p><small>绿色表示更快，棕色表示更慢，条长以 100% 为满幅。未观察到可见变化的诊断组不作归因。</small></section>
<section aria-live="polite"><h2 id="name"></h2><strong id="gain"></strong><p id="detail"></p><canvas width="590" height="410" aria-label="每格代表四十乘四十个像素的变化比例"></canvas><p id="mask"></p>
<table><thead><tr><th>耗时 ms</th><th>原版</th><th>对照</th></tr></thead><tbody id="table"></tbody></table><p id="orders"></p><p id="stability"></p></section></main>
<footer><small>2026-12-14　固定机位、固定球位、同一完整场景，逐帧同步等待 GPU 完成。每项 8 组，每组两版各 8 帧。帧分位数与各组累计降幅的中位数口径不同。本页未测屏幕呈现或功耗。<a href="README.md">研究记录</a></small></footer>
<script>
const data=RAW19,names=NAMES19;
let pose="third",key="I";
const $=id=>document.getElementById(id),pct=v=>(100*v).toFixed(2)+"%";
for(const code of Object.keys(names)){
 const b=document.createElement("button");b.id="btn"+code;
 b.onclick=()=>{key=code;render()};$("rows").append(b);
}
function render(){
 const el=data[pose],targets=el.timings,q=el.proposals,labels=CANDIDATE19;
 if(!q){
    $("proposals").innerHTML="<tr><td colspan='5'>该机位候选尚未计时</td></tr>";
    $("quality").textContent="下方只列有有效画面的独立成本诊断。";
 }else{
 $("proposals").innerHTML=Object.keys(labels).map(id=>{
   const u=q.timings[id],im=q.coverage[id],delta=u.pcts[1][1]-u.pcts[0][1],color=u.gain>0?"#126357":"#944827";
   return "<tr><td>"+labels[id]+"</td><td style='color:"+color+"'><b>"+pct(u.gain)+"</b></td><td>"+u.win+"/8</td><td>"+(delta>0?"+":"")+delta.toFixed(3)+"</td><td>"+im.count.toLocaleString()+" / "+im.peak+"</td></tr>"
 }).join("");
 $("quality").textContent="速度筛查线 "+pct(q.limit)+"，同时要求两种顺序均快且 P95 不增加。P95 变化为候选减去原版，负值表示改善。成片按 8 位颜色比较，像素数为有差异的像素总数。";
 }
 for(const id of ["third","first"])$(id).setAttribute("aria-pressed",id===pose);
 for(const id of Object.keys(names)){
   const btn=$("btn"+id),g=targets[id].gain;
   btn.innerHTML="<span>"+names[id]+"</span><span><i style='width:"+Math.min(100,Math.abs(100*g))+"%;background:"+(g<0?"#b76636":"#16836f")+"'></i></span><b>"+pct(g)+"</b>";
   btn.setAttribute("aria-pressed",id===key)
 }
 $("limit").textContent="本机位速度筛查线 "+pct(el.limits[el.batch[key]])+(el.batch[key]==="cloth"?" · 台呢组":" · 补测组");
 const u=targets[key],img=el.coverage[key==="X"?"Z":key];
 $("name").textContent=names[key];$("gain").textContent=pct(u.gain);
 $("detail").textContent="每帧配对节省 "+u.savedMs.toFixed(3)+" ms　·　"+u.win+"/8 组更快";
 $("stability").textContent="前四轮 / 后四轮降幅 "+pct(u.early)+" / "+pct(u.late)+"。每次切换的首帧 / 后三帧 "+pct(u.first)+" / "+pct(u.other)+"。";
 const c=document.querySelector("canvas").getContext("2d");c.fillStyle="#123f3d";c.fillRect(0,0,590,410);
 if(img.cells)img.cells.forEach((row,y)=>row.forEach((v,x)=>{c.fillStyle="rgb("+(18+v*2.1)+","+(63+v*1.7)+","+(61+v*1.05)+")";c.fillRect(10*x,10*y,9.5,9.5)}));
 $("mask").textContent=(key==="X"?"着色分支独立标记变化 ":"画面变化 ")+img.count.toLocaleString()+" 像素，占 "+pct(img.share)+"。亮色为变化区域。"+(key==="X"?"候选本身改变 "+el.coverage.X.count.toLocaleString()+" 像素。":"");
 $("table").innerHTML=["P50","P95","P99"].map((p,i)=>"<tr><td>"+p+"</td>"+u.pcts.map(a=>"<td>"+a[i].toFixed(3)+"</td>").join("")+"</tr>").join("");
 $("orders").textContent="两种顺序分别为 "+u.order.map(pct).join(" / ")+"。"+(key==="N"?"同版对照用于估计切换噪声。":!u.effect?"未证实可见覆盖。":u.speed?"达到本轮速度筛查线。":"未达到本轮速度筛查线。");
}
for(const id of ["third","first"])$(id).onclick=()=>{pose=id;render()};render()
</script></html>"""
    (here/'index.html').write_text(page.replace('RAW19',json.dumps(data,separators=(',',':'),allow_nan=False)).replace('NAMES19',json.dumps(names,ensure_ascii=False)).replace('CANDIDATE19',json.dumps(candidate,ensure_ascii=False)))
if __name__=='__main__':generate()
