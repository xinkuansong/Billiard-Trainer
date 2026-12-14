from pathlib import Path
import difflib
base=Path(__file__).resolve().parent
def load(name):return (base/(name+'.swift.in')).read_text()
def sub(s,key,v,n=1):
    assert s.count(key)==n,(key,s.count(key))
    return s.replace(key,v)
def change(s,instrument=False):
    # The graph's observations and scene-specific pocket events keep their W48 interface.
    a=s.index('    private var pending = false',s.index('final class IdleSignal48:'))
    b=s.index('    private let deliver:',a)
    s=s[:a]+s[b:]
    a=s.index('    func send(rebind:',s.index('final class IdleSignal48:'))
    b=s.index('\n}',a)
    s=s[:a]+load('Gate').rstrip()+s[b:]
    s=sub(s,'class Host38:UIView, Projection38 {',load('Bindings')+'\nclass Host38:UIView, Projection38 {')
    a=s.index('    private var idleTokens48:')
    b=s.index('    override class var layerClass:',a)
    old=s[s.index('        idleSignal48 = nil',a):b]
    owner=load('Owner')
    if instrument:
        helper=load('Measure')+'    private var idleTokens48: [NSKeyValueObservation] = []\n    private func originalBind49() {\n'+old
        owner=helper+sub(owner,'    private func bindIdle48() {','    private func candidateBind49() {')
    s=s[:a]+'    private(set) var idleDraws48 = 0\n'+owner+'\n'+s[b:]
    s=sub(s,'if changed { bindIdle48() }','if changed { resetIdle49() }',2)
    s=sub(s,'        bindIdle48()\n        resize38()','        resetIdle49()\n        resize38()')
    s=sub(s,'        sinceWake+=1','        if isPlaying { idleSignal48?.willSubmitActiveFrame() }\n        sinceWake+=1')
    if instrument:
        k='        core.issue(metal,serial,CACurrentMediaTime(),target,false,sinceWake)'
        s=sub(s,k,'''        let stamp49=CACurrentMediaTime()
        core.issue(metal,serial,stamp49,target,false,sinceWake)
        if sinceWake<=2 {frames49.append([Double(serial),Double(sinceWake),target,stamp49])}''')
        k='final class Draw38:@unchecked Sendable {'
        s=sub(s,k,load('Presentation').replace('private final class','final class')+'\n'+k+'\n    let receipts49=Receipts49()')
        s=sub(s,'        cmd.present(d)','''        if index<=2 { d.addPresentedHandler { [receipts49] drawable in receipts49.record(id,drawable.presentedTime) } }
        cmd.present(d)''')
        a=s.index('            // After returning to idle, mutate')
        b=s.index('        } catch {save(',a)
        s=s[:a]+load('Driver')+s[b:]
    return s
def diff(v,t,name):
    return ''.join(difflib.unified_diff(v.splitlines(True),t.splitlines(True),'a/'+name,'b/'+name))
