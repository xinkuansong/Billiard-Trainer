"""Analytic 16:9 viewfinder for shortlisted setups. No native renderer or invented paths."""
import json
from pathlib import Path
import sys


def view(coords):
    def circle(key,fill,stroke):
        x,y,r=coords[key]
        return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{stroke}" stroke-width="3"/>'
    def line(a,b,color):
        x,y,_=coords[a]
        u,v,_=coords[b]
        return f'<path d="M{x} {y} L{u} {v}" stroke="{color}" stroke-width="3" stroke-dasharray="14 10"/>'
    return ('<svg viewBox="0 0 1920 1080"><rect width="1920" height="1080" fill="#104436"/>'
            '<path d="M960 0 V1080 M0 540 H1920" stroke="#295949" stroke-width="2"/>'
            +line('T','P','#ffce75')+circle('P','#08271f','#e9bc72')+
            circle('T','#0b0d0c','#8daba0')+circle('C','#fffcf1','#fff')+'</svg>')


def render(views):
    chunks=['''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>V028 · 候选取景检查</title><style>
body{max-width:1150px;margin:16px auto;padding:0 12px;color:#173b31;background:#f4f4ef;font:15px/1.6 system-ui}
h1{font-size:24px;margin:12px 0 0}p{margin:5px 0}header{position:sticky;top:0;background:#f4f4ef;padding:10px 0;display:flex;justify-content:space-between;align-items:center}
main{display:grid;grid-template-columns:1fr 1fr;gap:12px}svg{display:block;width:100%}b{font-size:13px;font-variant-numeric:tabular-nums}
section{break-inside:avoid}label{padding:4px 12px;background:#dfe8df;border-radius:8px}
@media(max-width:700px){main{grid-template-columns:1fr}}@media print{header{position:static}section{break-inside:avoid}}
</style><h1>V028　候选取景检查</h1><p>左侧为沿杆第一人称，右侧为第三人称。两图均按 1920 × 1080、竖直视场角 26° 与 44° 计算。绿色背景上的圆仅标示投影位置和近似大小，金圈代表有效瞄点周边 7 厘米。实际遮挡、球杆和光照留待原生拍摄验证。</p>
<header><span>球心距 / 切角 / 到袋距离 / 杆速 / 横塞 / 高低</span><label><input type="checkbox" id="swap">查看修正杆向 B</label></header><main>''']
    for a,b in zip(views[::2],views[1::2],strict=True):
        assert a['id']==b['id'] and a['method']=='A' and b['method']=='B'
        ct,cut,tp,v,x,y=map(int,a['id'].split('_'))
        label=f'{ct} cm　{cut}°　{tp or "W1"}　{v/10:g} m/s　{x/100:+g} R　{y/100:+g} R'
        chunks.append(f'<section><b>{label}</b>')
        for d in [a,b]:
            hide=' hidden' if d['method']=='B' else ''
            chunks.append(f'<div class="{d["method"]}"{hide}><div style="display:grid;grid-template-columns:1fr 1fr;gap:2px">'+view(d['eye'])+view(d['main'])+'</div></div>')
        chunks.append('</section>')
    chunks.append('''</main><script>document.getElementById('swap').onchange=function(){
 document.querySelectorAll('section>div').forEach(v=>v.hidden=(v.className==='A')===this.checked)
}</script></html>''')
    return '\n'.join(chunks)


if __name__=='__main__':
    print(render(json.loads(Path(sys.argv[1]).read_text())))
