"""Produce a local evidence reader. No external assets, account or device data in the captions."""
from pathlib import Path
import csv,html,hashlib,json,re
out=Path('output/product-handbook/tech12/focus')
root=Path(__file__).parent
def read(p): return json.loads(p.read_bytes())
def pairs(d,k,prefix):
 frames=read(d/('review-'+k)/'frames.json')
 p=d/('review-'+k)/'all'
 by={f['name'].removeprefix(prefix):f for f in frames if f['name'].startswith(prefix)}
 def locate(f):
  path=p/f['fn']
  assert hashlib.sha256(path.read_bytes()).hexdigest()==f['sha']
  return path
 return {key:(locate(row),locate(by[key+'-tree'])) for key,row in by.items() if row['fn'].endswith('.png')}
def rel(p):
 import os
 return os.path.relpath(p,out)
def grid(cases,items,wide=False):
 print('<div class="grid'+(' wide' if wide else '')+'">',file=stream)
 for key,caption in items:
  img,tree=cases[key]
  print(f'<figure><a href="{rel(img)}"><img loading="lazy" alt="{caption}" src="{rel(img)}"></a><figcaption>{caption}　<a href="{rel(tree)}">控件树</a></figcaption></figure>', file=stream)
 print('</div>',file=stream)
def heading(id,title,body):
 print(f'<section id="{id}"><h2>{title}</h2><p>{body}</p></section>',file=stream)
focus=pairs(out,'focus','focus-')
assert len(focus)==34
edge=pairs(out.parent/'plus/edge','edge','score-')
rack=out/'rack'
with (out/'evidence.html').open('w') as stream:
 print('''<!doctype html><html lang="zh-Hans"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>产品全书 · 对照原图</title><style>
 *{box-sizing:border-box}body{max-width:1230px;margin:auto;padding:24px;color:#192b24;background:#f5f6f2;font:16px/1.68 system-ui}h1{font-size:34px;line-height:1.2;letter-spacing:-1px}h2{font-size:23px;line-height:1.32;margin:16px 0 8px}nav{display:flex;gap:10px 22px;flex-wrap:wrap}a,small{color:#016649;font-weight:600;text-underline-offset:4px}p{max-width:55em;margin-top:0}section{border-top:1px solid #b3c6b9;margin-top:35px;padding-top:9px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(220px,100%),1fr));gap:14px}.wide{grid-template-columns:repeat(auto-fit,minmax(min(410px,100%),1fr))}figure{margin:0;border:1px solid #d9e1dc;padding:10px;background:white;border-radius:10px}img{width:100%;display:block;max-height:460px;object-fit:contain}figcaption{font-size:14px;padding:10px 0 2px}table{border-collapse:collapse;width:100%;font-variant-numeric:tabular-nums}td,th{text-align:left;border-bottom:1px solid #d9e1dc;padding:6px}tr.new{background:#dff0e6}details{margin-top:12px}summary{cursor:pointer;color:#016649;font-weight:600}video{max-width:100%} @media(max-width:540px){body{padding:14px}table{font-size:13px}.grid:not(.wide){grid-template-columns:repeat(2,minmax(0,1fr))}}
 </style><small>CuePhys　/　产品全书　/　2026.12.22</small><h1>从一次操作查到原图</h1><p>受管 iPhone 16 模拟器，iOS 26.2。使用隔离数据与模拟权益。点击图片放大，点“控件树”查当时的名称、数值与位置。每批独立记录。</p>
 <nav><a href="#count">已练次数</a><a href="#stats">统计锁定</a><a href="#angle">角度返回</a><a href="#catalog">权益对照</a><a href="#rate">成绩取整</a><a href="#rack">多球换局</a></nav>
 <p><a href="index.html">1413 原图索引</a>　<a href="cases.json">5 过 1 败</a>　<a href="../plus/edge/focus.html">1412 原始失败记录</a></p>''',file=stream)
 heading('count','厚球分离角控制 · 已练几次','1413 在同一隔离内存库里增删记录。计数到 2 后打开详情，回来仍为 2。零次时不显示徽标。只调整了测试宿主。')
 grid(focus,[('count-'+k,v) for k,v in [('0-0','初始无徽标'),('1-1','新增一条'),('2-2','新增第二条'),('detail','进入详情'),('return-2','返回仍为两次'),('3-1','删除一条'),('4-0','再次删除后徽标消失')]])
 heading('stats','统计 · 关闭购买页后回到哪里','1413 普通身份，点解锁后关闭空商品购买页。统计仍锁定，返回历史后原来的直线练习仍只一条。')
 grid(focus,[('stats-'+k,v) for k,v in [('before','初始历史'),('locked','统计受限'),('offer','打开购买页'),('cancel','关闭后仍受限'),('back','回到历史')]])
 heading('angle','角度预测 · 一题，两种显示精度','1413 固定实际角 47.6°，输入 48°。结果卡取整，平均误差和作答行保留 0.4°。预测页余 19，练习设置显示每天 5 题。返回时题面等待作答，上一题仍在最近记录。')
 grid(focus,[('angle-'+k,v) for k,v in [('initial','预测剩余 20'),('deviation','预测剩余 19，结果卡 0°'),('practice','练习设置剩余 5'),('return','返回可作答，记录保留'),('empty-entry','再次输入时提交禁用'),('cancel','取消后仍为 1 题')]])
 heading('catalog','购买与已购 · 同一份动作清单','1413 每端取五屏，按重叠行还原次序。下表序号从 1 开始，原图页号从 0 开始。浅绿行是 1411 缺的七项。两端最后两屏分别相同，合计 30 项。')
 def links(role,pages):
  return '、'.join(f'<a href="{rel(focus[role+"-drills-page-"+p][0])}">{p}</a>' for p in pages.split(','))
 print('<table><tr><th>序号</th><th>动作</th><th>编号</th><th>购买页</th><th>已购页</th></tr>',file=stream)
 for i,code,title,a,b,added in list(csv.reader((root/'catalog.tsv').open(),delimiter='\t'))[1:]:
  css='new' if added else ''
  print(f'<tr class="{css}"><td>{i}</td><td>{title}</td><td>{code[6:]}</td><td>{links("offer",a)}</td><td>{links("member",b)}</td></tr>',file=stream)
 print('</table>',file=stream)
 for k,title in [('offer','购买页'),('member','已购页')]:
  print(f'<details><summary>展开{title}全部原图</summary>',file=stream)
  grid(focus,[(k+'-drills-'+key,title+' · '+v) for key,v in [('entry','进入前')]+[('page-'+str(i),'第 '+str(i)+' 屏') for i in range(5)]+[('return','关闭后')]])
  print('</details>',file=stream)
 heading('rate','改分记录 · 同样的分数差一个百分点','1412 首次保存重试后只保留一条。改分前两页定杆停点均是 2/105、1%。改为 4/105 后历史显示 3%，统计展开显示 4%。计入热身合计 4/155，分别显示 2% 和 3%。修改后没有再次打开总结。')
 grid(edge,[('summary','改前总结'),('retry-detail','重试后历史'),('edited','改后历史'),('statistics','周统计'),('statistics-detail','展开各动作')])
 heading('rack','多球 · 换局按钮藏在哪里','1413 第 1 局切到 3D 后菜单仍打开，换局按钮在滚动区下方。脚本等待菜单关闭，未点到按钮。下方保留此轮失败。')
 grid(focus,[('rack-initial','开局'),('rack-switch','切换后菜单仍在')],True)
 video,=(out/'review-focus/all').glob('*.mp4')
 assert hashlib.sha256(video.read_bytes()).hexdigest() in read(out/'remote-focus/evidence/evidence-sha256.json').values()
 print(f'<details><summary>查看 1413 失败录像</summary><video controls preload="none" src="{rel(video)}"></video></details>',file=stream)
 if (rack/'cases.json').exists():
  case,=read(rack/'cases.json').values()
  heading('again','1414 · 仅复验多球','<a href="rack/index.html">全部原图</a>　<a href="rack/cases.json">原始结果</a>　'+('该项通过。' if case=='Passed' else '该项仍有失败。'))
  views=pairs(rack,'rack','focus-rack-')
  labels=[('initial','开局'),('switch','同局切镜'),('visible','滚动后看到换一局'),('limit','额度用完'),('kept','继续当前局'),('next-launch','重启后余量'),('gate','再次开局'),('return','关闭后回到设置')]
  grid(views,[(k,v) for k,v in labels if k in views],True)
 print('</html>',file=stream)
