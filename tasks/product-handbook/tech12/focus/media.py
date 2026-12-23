"""List concurrent media inputs not indexed by handbook entry, only claim file-level checks."""
import json,hashlib,pathlib,collections
b=pathlib.Path(__file__).parent
batch=json.loads((b/'review/second.json').read_bytes())
sources=batch['changes']['unmapped']
assert len(sources)==len(set(sources))==73
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
catalog='CuePhys/Core/DesignSystem/AtmosphereCatalog.swift'
read=pathlib.Path(catalog).read_text()
names=collections.Counter()
with (b/'media.tsv').open('w') as f:
 print('分类','文件','内容摘要','取用入口','范围',sep='\t',file=f)
 for path in sources:
  p=pathlib.Path(path)
  assert p.is_file()
  if p.suffix=='.png':
   assert p.stem+'.imageset'==p.parent.name and any(x.get('filename')==p.name for x in json.loads((p.parent/'Contents.json').read_bytes())['images'])
   if p.stem=='trainingWeekly':
    source='CuePhys/Core/Components/BTTrainingAtmosphere.swift#L15';role='周训练'
   else:
    role=next(v for k,v in [('coverPlan','计划'),('coverPractice','练习'),('coverTemplate','模板')] if p.stem.startswith(k))
    assert p.stem.removesuffix('Hero') in read,p
    source=catalog+('#L161' if p.stem.endswith('Hero') else '')
  elif p.name in ('quiet.jpg','start.jpg'):
   role='启动静态画面'
   source='CuePhys/Features/Profile/Views/BrandPresentation.swift#L188'
  else:
   assert p.stem in ['01','04','05','06','06-en','06-zh-Hant'] and p.suffix in ('.jpg','.mp4')
   role='引导片与海报'
   source='CuePhys/Features/Profile/Views/OnboardingView.swift#L73-L80'
  print(role,path,sha(p),source,'仅核文件及命名，画面和实际加载另验',sep='\t',file=f)
  names[role]+=1
print(dict(names))
