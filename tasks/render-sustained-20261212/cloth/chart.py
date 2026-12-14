import json
from pathlib import Path
here=Path(__file__).resolve().parent
x=json.loads((here/'prefix.json').read_bytes())
series=[[p+(' · 第三人称' if k=='third' else ' · 第一人称'),[round(v*100,3) for v in x[p][k]['median']],x[p][k]['wins']] for k in ('third','first')for p in ('W30','B3')]
html="""<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>台呢光照 · 固定镜头下的累计收益</title>
<style>
*{box-sizing:border-box}body{background:#10181b;color:#e8f2ef;font:16px/1.6 system-ui;margin:0 auto;max-width:960px;padding:4vw}
small,p{color:#acbbb9}h1{line-height:1.25;font-size:clamp(22px,4vw,34px);margin:10px 0}
section{border:1px solid #35454b;background:#172328;border-radius:18px;padding:16px}svg{display:block;width:100%}input{accent-color:#73e6b4;width:100%;cursor:pointer}
#cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(148px,1fr));gap:12px}
b{font-size:24px;display:block;font-variant-numeric:tabular-nums}.tag{font-size:13px}strong{color:#73e6b4}
button{font:inherit;background:#293c41;color:white;cursor:pointer;border:0;border-radius:6px;padding:2px 11px}
</style>
<small>球迹 &nbsp; / &nbsp; 第十七批 &nbsp; / &nbsp; M5 Pro 离屏研究球桌</small>
<h1>固定镜头要持续多久，台呢光照才回本？</h1>
<p>从第一帧建表开始，累计到选中的帧。正值表示节省 GPU 时间，负值表示额外开销。</p>
<section><label for="slider">固定镜头持续 <strong id="num"></strong></label>
<svg viewBox="0 0 800 300" id="plot" role="img" aria-label="两种台呢材质在两个机位下的累计 GPU 时间降幅曲线"></svg>
<input aria-label="累计帧数" id="slider" type="range" min="1" max="60" value="60">
<div id="buttons"></div><br><div id="cards" aria-live="polite"></div></section>
<p>每条线显示 8 组相邻对照的累计 GPU 降幅中位数。两条材质路径都在同一台 Mac 上运行，使用归档相机矩阵与重组球路。已计第一帧重建，未计进程冷启动、界面和显示。</p>
<small>第一帧额外耗时较高。图中有正负变化，图表以累计值表示，不能推断每一帧都更快。持续拖瞄不适用。</small>
<script>
const data=DATASET,colors=['#6de0b1','#ffc470','#7bc8ff','#dfa1ef'],el=id=>document.getElementById(id),slide=el('slider')
function update(){
 const n=+slide.value, X=i=>64+i*12,Y=v=>74-v*2.4
 el('num').textContent=n+' 帧'
 let s=''
 for(const v of [-80,-60,-40,-20,0,10,20,30])s+='<path stroke="'+(v===0?'#a8c0c1':'#344449')+'" d="M64 '+Y(v)+'H772"/><text x="54" y="'+(Y(v)+5)+'" fill="#bdcecd" font-size="15" text-anchor="end">'+v+'%</text>'
 for(const v of [1,10,20,30,40,50,60])s+='<text fill="#bdcecd" x="'+X(v-1)+'" y="292" text-anchor="middle">'+v+'</text>'
 s+='<path stroke="#dae9ec" stroke-dasharray="4 4" d="M'+X(n-1)+' 0V270"/>'
 el('cards').innerHTML=data.map(([name,g,w],j)=>{
 let v=g[n-1],c=colors[j]
 s+='<polyline fill="none" stroke="'+c+'" stroke-width="2.5" points="'+g.map((z,i)=>X(i)+','+Y(z)).join(' ')+'"/><circle r="5" fill="'+c+'" cx="'+X(n-1)+'" cy="'+Y(v)+'"/>'
 return '<div class="tag" style="color:'+c+'">'+name+'<b>'+(v>0?'+':'')+v.toFixed(2)+'%</b><small>'+w[n-1]+' / 8 组更快</small></div>'
 }).join('')
 el('plot').innerHTML=s
}
el('buttons').innerHTML=[1,5,10,20,30,60].map(n=>'<button onclick="slide.value='+n+';update()">'+n+'</button>').join(' ')
slide.oninput=update;update()
</script></html>"""
(here/'index.html').write_text(html.replace('DATASET',json.dumps(series,ensure_ascii=False)))
