"""Assemble original exported PNGs and text-only notes into an offline comparison."""
from pathlib import Path
import hashlib,subprocess,json,base64,html
n=Path(__file__).resolve().parent
o=n.parents[2]/'output/i18n-20261213/real'
e=Path((o/'paths').read_text().splitlines()[1])
pages=json.loads((n/'pages.json').read_text())
languages=dict(zh='简体中文',tw='繁體中文',en='English')
manifest=['page\tlanguage\twidth\theight\tsha256\ttrial\ttest\tattachment']
for lang in languages:
    d=o/lang
    # Fixed-size training text can leave both frames identical down to the timer.
    keys=list(pages)
    groups=[keys]
    if (d/'training.png').read_bytes()==(d/'large.png').read_bytes():
        groups=[[k for k in keys if k!='large'],['large']]
    result=''.join(subprocess.check_output(['xcrun','swift',n.parent/'native/inspect.swift',*[d/(k+'.png') for k in group]],text=True) for group in groups)
    (d/'checks.txt').write_text(result)
    for line in result.splitlines():
        fn,w,h,_,_,digest=line.split()
        key=Path(fn).stem
        tag,test,att=(d/(key+'.source')).read_text().split()
        assert hashlib.sha256((e/tag/'shots'/att).read_bytes()).hexdigest()==digest
        if key=='table':
            # XCUIScreen stores a portrait pixel buffer with EXIF orientation 8.
            dims=subprocess.check_output(['xcrun','swift','-e','import AppKit;let s=NSImage(contentsOfFile:CommandLine.arguments[1])!.size;print(Int(s.width),Int(s.height))',d/fn],text=True)
            w,h=dims.strip().split()
        assert (w,h)==(('1334','750') if key=='table' else ('750','1334'))
        manifest.append('\t'.join([key,lang,w,h,digest,tag,test,att]))
(o/'manifest.tsv').write_text('\n'.join(manifest)+'\n')
print('Verified',len(manifest)-1,'frames')
for key in pages:
    if key=='table':continue
    if not (o/(key+'.png')).exists() or any((o/(key+'.png')).stat().st_mtime<(o/lang/(key+'.png')).stat().st_mtime for lang in languages):
        subprocess.run(['xcrun','swift',n.parent/'native/compare.swift',o,key,*[lang+'/'+key for lang in languages]],check=True)
for key,frames in {'zh-pro-size':['zh/pro','zh/prolarge'], **{k+'-zh-en':['zh/'+k,'en/'+k] for k in ('lesson','training','table')}}.items():
    if not (o/(key+'.png')).exists():
        subprocess.run(['xcrun','swift',n.parent/'native/compare.swift',o,key,*frames],check=True)
payload=[]
for key,(title,note) in pages.items():
    frames=[]
    for lang in languages:
        raw=(o/lang/(key+'.png')).read_bytes()
        frames.append('data:image/png;base64,'+base64.b64encode(raw).decode())
    payload.append(dict(id=key,title=title,note=note,frames=frames))
(o/'index.html').write_text((n/'gallery.html').read_text().replace('/*DATA*/',json.dumps(payload,ensure_ascii=False)))
