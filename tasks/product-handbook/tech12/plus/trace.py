"""Index only verified paired screenshots, accessible labels and the four failed retries."""
import hashlib,json,re,html
from pathlib import Path
top=Path('output/product-handbook/tech12/plus/edge')
review=top/'review-edge'
def load(p):return json.loads(p.read_bytes())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
ev=top/'remote-edge/evidence'
checks=load(ev/'evidence-sha256.json')
frames=load(review/'frames.json')
index={r['name']:review/'all'/r['fn'] for r in frames if r['name'].endswith('-tree') or r['fn'].endswith('.png')}
out=Path(__file__).parent
e=[]
for name,signals in {
 'score-edited':['4/15','4/105','3%','2%'],
 'score-statistics-detail':['4/155 球','3%','4/105球','4%'],
 'angle-small-deviation':['Your answer 48° · Actual 48°','Error 0°','47.6°','0.4° high'],
 'angle-small-practice':['Training settings'],
 'score-failed':['保存失败'],'score-retry-detail':['2/15','2/105'],
 'multiguest-switch':['多球走位'],
}.items():
 a=index[name+'-tree']
 text=a.read_text()
 assert all(k in text for k in signals),name
 e.append(dict(name=name,png=str(index[name]),tree=str(a),labels=signals))
for k in ['010','012','026','042','081','058']:
 for role in (['pro'] if k=='058' else ['free','pro']):
  key='c'+k+'-'+role
  drill='drill_c'+k
  file,=Path('CuePhys/Resources/Drills').glob('*/'+drill+'.json')
  title=load(file)['nameZh']
  counts=[]
  for end in ['from-favorites','guide','steps','scheduled','pause','resume','summary','history','detail']:
   name=key+'-'+end
   ax=index[name+'-tree'].read_text()
   assert title in ax,(name,title)
   if end=='scheduled':assert 'trainingHome.scheduleItem.'+drill in ax
   if end=='history':
    assert ax.count("identifier: 'history.drill'")==1
   counts.append(name)
  print(key,drill,title,len(counts),'stages, one history row')
for name in load(top/'cases.json'):
 if load(top/'cases.json')[name]!='Failed':continue
 folder=top/'error-review'/name.split('/')[-1]
 clip,=folder.glob('*.mp4')
 assert sha(clip) in checks.values()
 e.append(dict(name=folder.name,clip=str(clip),sha=sha(clip),still=str(folder/'0.jpg')))
(out/'details.json').write_text(json.dumps(e,ensure_ascii=False,indent=2)+'\n')
with (top/'focus.html').open('w') as f:
 print('<meta charset="utf-8"><title>关键证据 · 1412</title><style>body{font:16px system-ui;background:#f1f4f3;max-width:1120px;margin:32px auto}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(290px,1fr));gap:12px}article{padding:14px;background:white;overflow-wrap:anywhere}img{width:100%;height:545px;object-fit:contain}a{color:#075d48}</style><h1>同次训练的显示差异与四个失败停点</h1><p>点图查看原件。失败录像下附相应末段取帧，保留 XCTest 原始方向。</p><main>',file=f)
 for x in e:
  uri=lambda k:str(Path(x[k]).relative_to(top))
  if 'clip' in x:
   text='<a href="'+uri('clip')+'">查看本次录像</a>'
   url=uri('still')
  else:
   text='<a href="'+uri('tree')+'">查看控件树</a> '+html.escape(' · '.join(x['labels']))
   url=uri('png')
  print('<article><b>'+x['name']+'</b><a href="'+url+'"><img src="'+url+'"></a><p>'+text+'</p></article>',file=f)
 print('</main>',file=f)
