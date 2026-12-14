"""Prepare the next isolated native comparison without applying any change to the checkout."""
from pathlib import Path
import difflib,hashlib,json,subprocess,tempfile,sys
here=Path(__file__).resolve().parent
out=Path(sys.argv[1]).resolve()
e=Path((out/'run.txt').read_text().strip())/'evidence'
ball='CuePhys/Core/Components/PoolBallFace.swift'
view='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
old=json.loads((e/'before.json').read_bytes())
assert all(sha(Path(k))==old[k]['sha256']for k in (ball,view))
def edit(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
face=Path(ball).read_text()
page=Path(view).read_text()
source=(here/'Highlight.swift.in').read_text()
assert sha(here/'Highlight.swift.in')==sha(e/'Highlight.swift.in')
part=source[source.index('private struct IsolatedGlint58'):source.index('private struct SwitchGlint58')]
part=part[:part.index('        let probe = HighlightTrial58.shared')]+part[part.index('        return host'):]
part=edit(part,'        let start = CACurrentMediaTime()\n','')
part=edit(part,'    let cached: Bool\n','')
part=edit(part,'        host.view.layer.shouldRasterize = cached\n        HighlightTrial58.shared.updates += 1','        host.view.layer.shouldRasterize = true')
part=part.replace('IsolatedGlint58','PoolBallHighlight').replace('GlintHost58','CachedBallHighlight').replace('context:Context','context: Context').replace('host:UIHostingController','host: UIHostingController').rstrip()
face=edit(face,'    let diameter: CGFloat','    let diameter: CGFloat\n    var cachesHighlight: Bool = false')
i=face.index('            Ellipse()')
j=face.index('\n\n            Circle().strokeBorder',i)
original=face[i:j]
face=face[:i]+'''            if cachesHighlight {
                CachedBallHighlight(diameter: diameter)
                    .frame(width: diameter, height: diameter)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            } else {
'''+''.join('    '+x+'\n'for x in original.splitlines())+'            }'+face[j:]+'\n\n'+part+'\n'
page=edit(page,'            ball: { key, diameter, height in dailyPaletteBall(key, diameter: diameter, slotHeight: height) },','''            ball: { key, diameter, height in
                dailyPaletteBall(key, diameter: diameter, slotHeight: height,
                    cachesHighlight: isDailyClearance && is3D && plan.fits && !plan.twoRows && formation == nil)
            },''')
page=edit(page,'    func dailyPaletteBall(_ key: String, diameter: CGFloat, slotWidth: CGFloat? = nil, slotHeight: CGFloat = 44) -> some View {','''    func dailyPaletteBall(_ key: String, diameter: CGFloat, slotWidth: CGFloat? = nil,
                          slotHeight: CGFloat = 44, cachesHighlight: Bool = false) -> some View {''')
page=edit(page,'            PoolBallFace(key: key, diameter: diameter)','            PoolBallFace(key: key, diameter: diameter, cachesHighlight: cachesHighlight)')
patch=''.join(''.join(difflib.unified_diff(Path(k).read_text().splitlines(True),s.splitlines(True),'a/'+k,'b/'+k))for k,s in ((ball,face),(view,page)))
assert all(mark not in patch for mark in ('Trial58','route57','Follow51','-w55','-daily.direct','ProcessInfo.'))
f=here/'native-candidate.patch'
f.write_text(patch)
subprocess.run(['git','apply','--check',str(f)],check=True)
with tempfile.TemporaryDirectory(dir=out) as path:
    tmp=Path(path)
    for name in (ball,view):
        (tmp/name).parent.mkdir(parents=True,exist_ok=True)
        (tmp/name).write_bytes(Path(name).read_bytes())
    subprocess.run(['patch','-s','-p1','-f','-i',str(f)],cwd=tmp,check=True)
    assert (tmp/ball).read_text()==face and (tmp/view).read_text()==page
    subprocess.run(['xcrun','swiftc','-frontend','-parse',str(tmp/ball),str(tmp/view)],check=True)
    print('two-file patch and syntax OK',flush=True)
    subprocess.run(['patch','-s','-p1','-R','-f','-i',str(f)],cwd=tmp,check=True)
    assert all(sha(tmp/k)==old[k]['sha256']==sha(Path(k))for k in (ball,view))
    print('round trip OK',flush=True)
