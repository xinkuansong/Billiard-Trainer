"""Generate the label-only diff from the actual unchanged FreePlayView, separate from diagnostics."""
from pathlib import Path
import sys,hashlib,difflib
def once(s,a,b):
    assert s.count(a)==1,(a,s.count(a))
    return s.replace(a,b)
def label(src):
    start=src.index('    func dailyPaletteBall(')
    begin=src.index('            PoolBallFace(key: key, diameter: diameter)',start)
    end=src.index('        }\n        .buttonStyle(BTHUDPressStyle())',begin)
    body=src[begin:end]
    assert body.endswith('                .contentShape(Rectangle())\n')
    tint=src[src.index('    private func multiBallRoleTint('):src.index('    @ViewBuilder private var multiBallPlanningFeedback:')]
    assert src.count('multiBallRoleTint(')==2 and tint.count('func ')==1
    original=body.splitlines()[1].strip()
    assert original.startswith('.opacity(')
    expression=original[len('.opacity('):-1]
    view='''
private struct PaletteBallLabel: View, Equatable {
    let key: String
    let diameter: CGFloat
    let slotWidth: CGFloat?
    let slotHeight: CGFloat
    let selected: Bool
    let planningRole: Int?
    let quantity: Int
    let faceOpacity: Double

'''+tint+'''    var body: some View {
'''+''.join(l[4:] for l in body.replace(original,'.opacity(faceOpacity)').splitlines(True))+'''    }
}
'''
    call='''            PaletteBallLabel(key: key, diameter: diameter, slotWidth: slotWidth, slotHeight: slotHeight,
                             selected: selected, planningRole: planningRole, quantity: quantity,
                             faceOpacity: '''+expression+''')
                .equatable()
'''
    candidate=once(once(src,body,call),tint,'')+view
    assert candidate[candidate.index('    func dailyPaletteBall('):candidate.index(call)]==src[start:begin]
    assert candidate[candidate.index(call)+len(call):-len(view)]==src[end:]
    return candidate,view,body,tint,expression
def diff(src,new,path):
    return ''.join(difflib.unified_diff(src.splitlines(True),new.splitlines(True),fromfile='a/'+path,tofile='b/'+path))
if __name__=='__main__':
    p=Path(sys.argv[1])
    candidate,*_=label(p.read_text())
    Path(__file__).with_name('candidate.patch').write_text(diff(p.read_text(),candidate,str(p)))
