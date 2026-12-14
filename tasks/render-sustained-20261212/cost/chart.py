"""Build an offline, script-free report from the verified tables and MSAA counts."""
from pathlib import Path
import numpy as np
import json,itertools
here=Path(__file__).resolve().parent
def read(name):return json.loads((here/(name+'.json')).read_bytes())
cost,region,data=map(read,['cost','region','evidence'])
ev=Path('output/local-test-runs')/data['runs']['main']['id']/'evidence'
def map_svg(key):
    z=np.load(ev/(key+'-zones.npz'))['counts'].astype(int)
    a,n,t=z.reshape(205,8,295,8,3).sum((1,3)).transpose(2,0,1)
    assert [int(x.sum()) for x in [a,n,t]]==data['coverage'][key]['samples']
    group=np.array([256-a,a-n,n-t,t]).argmax(0)
    paths=['']*4
    for y,row in enumerate(group):
        x=0
        for i,seq in itertools.groupby(row):
            w=len(list(seq))
            if i:paths[i]+=f'M{x} {y}h{w}v1h-{w}z'
            x+=w
    return '<svg role="img" aria-label="台呢采样区域分布" viewBox="0 0 295 205" shape-rendering="crispEdges">'+''.join(f'<path fill="{color}" d="{path}"/>' for color,path in zip(['#398698','#f6be5a','#ef725c'],paths[1:]))+'</svg>'
def make():
    page="""<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>台呢 GPU 分解 · CuePhys</title>
<style>
*{box-sizing:border-box}body{margin:0 auto;max-width:999px;padding:32px 20px 60px;background:#f4f6f6;color:#142c33;font:16px/1.6 -apple-system,system-ui,sans-serif;font-variant-numeric:tabular-nums}
h1{margin:8px 0 0;font-size:clamp(24px,4vw,34px)}small,p{color:#46616b;font-size:14px}h2{font-size:19px;margin:0 0 12px}
section{background:white;border:1px solid #dbe4e6;border-radius:16px;padding:20px;margin:16px 0}
.row{display:grid;grid-template-columns:5em 1fr 4em;align-items:center;gap:8px;padding:6px 0;font-size:14px}.row b{text-align:right}
.strip{display:flex;background:#edf0f2;height:25px;border-radius:5px;overflow:hidden}.strip i{display:block}
label{display:inline-block;cursor:pointer;padding:6px 13px;border:1px solid #b0c3c7;border-radius:24px;margin:4px 3px 4px 0;font-size:14px}
input{position:absolute;opacity:0}input:checked+label{background:#123c47;color:white}input:focus-visible+label{outline:3px solid #cc652a}
.grid{display:none;grid-template-columns:1fr 1fr;gap:20px;margin-top:20px}svg{display:block;width:100%;background:#112e37;border-radius:10px}
.dot{display:inline-block;width:10px;height:10px;border-radius:2px;margin-right:5px}.legend{display:flex;flex-wrap:wrap;gap:8px 16px;font-size:13px}
table{width:100%;border-collapse:collapse;margin:9px 0;font-size:14px}td,th{padding:6px 1px;text-align:right;border-bottom:1px solid #e7eeee}td:first-child,th:first-child{text-align:left}
@media(max-width:690px){body{padding:16px 12px}section{padding:15px}.grid{grid-template-columns:1fr;gap:10px}.row{font-size:13px;gap:4px}}
""" + ''.join(f'#k{i}:checked~.g{i}'+'{display:grid}' for i in range(5))+"""</style>
<small>CuePhys　/　专用 Metal　/　2026.12.13</small><h1>台呢的 GPU 时间花在哪里？</h1>
<p>Apple M5 Pro 离屏，2360 × 1640，4× MSAA。只绘制台呢，球参与光照。耗时单位为毫秒。两组独立实验分别计量同一绘制，不能相加。</p>
<section><h2>按工作内容分摊</h2>"""
    colors=['#9cabba','#7a8ba4','#51647c','#9662a7','#438a9c','#137461','#e98742']
    titles=['原位五球','转镜五球','低位五球','高位五球','散台十六球']
    items=['清屏与解析','网格增量','基础材质','材质细节','漫反射','高光','直接球影']
    def dot(c,n):return f'<span><i class="dot" style="background:{c}"></i>{n}</span>'
    page+='<div class="legend">'+''.join(map(dot,colors,items))+'</div>'
    for key,title in zip(cost,titles):
        u=cost[key]
        bars=''.join(f'<i title="{n} {v:.3f} ms" style="width:{50*v:.4f}%;background:{c}"></i>' for c,n,v in zip(colors,items,u['share'].values()))
        page+=f'<div class="row"><span>{title}</span><div class="strip">{bars}</div><b>{u["base"]:.3f}</b></div>'
    page+='<p>横轴 0–2 ms。悬停查看各段。后四项按全部 24 种加入顺序的平均增量分摊。切换下方机位查看数字。</p></section><section><h2>按区域看灯光循环</h2>'
    for i,t in enumerate(titles):
        page+=f'<input type="radio" name="pose" id="k{i}" {"checked" if i==0 else ""}><label for="k{i}">{t}</label>'
    for i,k in enumerate(cost):
        u=cost[k];r=region[k];m=data['coverage'][k]
        page+=f'<div class="grid g{i}"><div>'+map_svg(k)+'<p>位置来自 4× MSAA 分类。每 8×8 像素以覆盖最多的类别着色。下表按原始样点统计。“近”指接近球影区域。</p>'
        page+='<table><tr><th>灯光循环</th><th>覆盖</th><th>分摊 ms</th></tr>'
        for c,n,f,v in zip(['#398698','#f6be5a','#ef725c'],['远区 · 8 方向','近区免逐球 · 64','近区逐球 · 64'],[1-m['near'],m['near']-m['tested'],m['tested']],list(r['share'].values())[1:4]):
            page+=f'<tr><td>{dot(c,n)}</td><td>{100*f:.2f}%</td><td>{v:.3f}</td></tr>'
        page+=f'</table><small>第二组完整核 {r["base"]:.3f} ms。表内仅列灯光循环，省略分类、材质与其他开销。</small></div>'
        page+='<div><table><tr><th>第一组工作内容</th><th>分摊 ms</th><th>占比</th></tr>'
        for c,n,v in zip(colors,items,u['share'].values()):
            page+=f'<tr><td>{dot(c,n)}</td><td>{v:.3f}</td><td>{v/u["base"]:.1%}</td></tr>'
        page+=f'</table><p>分别关闭高光和直接球影，耗时少了 {u["arms"]["f11"]["ms"]:.3f} 和 {u["arms"]["f7"]["ms"]:.3f} ms。一起关闭时少了 {u["jointSpecShadow"]:.3f} ms。共享工作会改变删项差值。</p></div></div>'
    return page+'</section><small>两组各 8 轮，正反配对。分摊值包含编译器和并行执行的交互。诊断删项会改变画面，数值不能直接推算整场帧率、设备功耗或优化收益。</small></html>'
if __name__=='__main__':(here/'index.html').write_text(make())
