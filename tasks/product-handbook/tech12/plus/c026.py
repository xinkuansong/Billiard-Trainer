"""Read the three c026 board sequences and force a full ImageIO pixel read for the 20 newly selected images."""
import ctypes as c, pathlib, json, hashlib
Path=pathlib.Path
lib=[c.CDLL('/System/Library/Frameworks/'+n+'.framework/'+n) for n in ['CoreFoundation','ImageIO','CoreGraphics']]
ptr=c.c_void_p
def fun(i,name,args,ret=ptr):
 f=getattr(lib[i],name); f.argtypes=args; f.restype=ret;return f
url=fun(0,'CFURLCreateFromFileSystemRepresentation',[ptr,c.c_char_p,c.c_long,c.c_bool])
release=fun(0,'CFRelease',[ptr],None)
length=fun(0,'CFDataGetLength',[ptr],c.c_long)
source=fun(1,'CGImageSourceCreateWithURL',[ptr,ptr])
image=fun(1,'CGImageSourceCreateImageAtIndex',[ptr,c.c_size_t,ptr])
width,height,row=[fun(2,'CGImageGet'+n,[ptr],c.c_size_t) for n in ('Width','Height','BytesPerRow')]
provider=fun(2,'CGImageGetDataProvider',[ptr])
copy=fun(2,'CGDataProviderCopyData',[ptr])
dictionary=fun(0,'CFDictionaryCreate',[ptr,ptr,ptr,c.c_long,ptr,ptr])
k=ptr.in_dll(lib[1],'kCGImageSourceShouldCacheImmediately')
v=ptr.in_dll(lib[0],'kCFBooleanTrue')
opt=dictionary(None,c.byref(k),c.byref(v),1,None,None)
assert opt
def dimensions(path):
 data=bytes(path.resolve())
 u=url(None,data,len(data),False);assert u
 s=source(u,None);assert s
 im=image(s,0,opt);assert im
 buf=copy(provider(im));assert buf
 w,h,n=width(im),height(im),length(buf)
 assert w>0 and h>0 and n>=row(im)*h
 for ref in [buf,im,s,u]:release(ref)
 return w,h,n
base=Path('CuePhys/Resources')
folder=Path('output/product-handbook/tech12/plus')
files=json.loads((folder/'manifest-plus.json').read_bytes())['files']
def verify(p):
 d=hashlib.sha256(p.read_bytes()).hexdigest()
 assert files[str(p)]['sha256']==d
 return d
t=base/'Drills/separation/drill_c026.json'
print(t,verify(t))
doc=json.loads(t.read_bytes())
assert doc['id']=='drill_c026' and not doc['isPremium']
fs=doc['tutorial']['formations'];sets=doc['sets']['perFormation']
assert len(fs)==len(sets)==3
count=0
for f,q,n in zip(fs,sets,[5,7,5]):
 tok=q['token']
 board,=(base/'DrillBoards').glob('drill_c026__'+tok+'-*.json')
 print(board,verify(board),f['id'],tok)
 rec=json.loads(board.read_bytes())
 assert len(rec['steps'])==n==q['defaultRounds']
 assert all('cueBall' in z['before']['onTable'] for z in rec['steps'])
 refs=[s['image'] for s in f['sections'] if s.get('image')]
 assert refs==['drill_c026_'+tok+'_'+name for name in ['initial']+['s%02d'%i for i in range(1,n+1)]]
 for ref in refs:
  p=base/'TutorialFigures'/(ref+'.heic')
  print(p,verify(p),*dimensions(p),flush=True)
  count+=1
assert count==20
print('c026 3 formations, 17 shots, 20 images')
