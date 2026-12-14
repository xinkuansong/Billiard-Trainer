from harness import *
import rational
def function(w,d):
    data=json.loads((home/'rational.json').read_text())[str(d)]
    src=rational.code(data['coeff'])
    assert w.count('v62PanelDiffuse(p,n)')==2
    return once(w.replace('v62PanelDiffuse(p,n)','compressed(p,n)'),'fragment float4 cloth',src+'\nfragment float4 cloth')
if __name__=='__main__':
    test=dict(W=w,X=function(w,2),Y=function(w,3),O=w,V=w)
    names=list(test)
    s=program(test)
    s=once(s,'func draw(_ cb:MTLCommandBuffer','var initialized=Set<String>()\n        func draw(_ cb:MTLCommandBuffer')
    s=once(s,'if let grid=map {','''let frozenView=current=="V" || current=="O"
    let ready=frozenView && initialized.contains(current)
    if let grid=map,!(current=="O" && ready) {
        if frozenView && !ready {initialized.insert(current)}''')
    s=once(s,'let full=MTLSize(width:65,height:33,depth:2)','let full=MTLSize(width:65,height:33,depth:ready ? 1:2)')
    s=once(s,'let inputHash=sha(balls)','''try need(hashes["O"]==hashes["W"] && hashes["V"]==hashes["W"],"stale field")
        let inputHash=sha(balls)''')
    poses=['base','turn','low','high','rack','fp']
    s=once(s,'["high","rack","fp"]',json.dumps(poses))
    inputs={}
    for k in ['early','late']:inputs.update(json.loads((base/(k+'.json')).read_bytes())['inputs'])
    src=driverSource[driverSource.index("(ev/'main.swift').write_text"):].replace("['base','turn','low','high','rack']",repr(poses))
    src=once(src,"json.loads(frozen(pose+'-time.json'))['images']['W']",repr({k:inputs[k]['images']['B'] for k in poses})+'[pose]')
    rng=random.Random(381214);orders=[]
    for i in range(6):
        rest=names[1:];rng.shuffle(rest)
        seq=['W','W']+rest[:2]+['W']+rest[2:]+['W']
        orders.extend([seq,seq[::-1]])
    (ev/'orders.json').write_text(json.dumps(orders))
    shutil.copyfile(home/'rational.json',ev/'rational.json')
    exec(src.replace('range(120)','range(180)').replace("else:raise RuntimeError('No quiet window')","else:(ev/'busy.txt').write_text('exploratory')"))
