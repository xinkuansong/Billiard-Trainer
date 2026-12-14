"""Produce an isolated W74 source overlay. No build, installation or device API."""
from instrument import *
def prepare(src):
    files,m=materialize(src)
    instrument(src)
    m['target']={k:digest(src/k)for k in files}
    m['diagnostic']='com.youbilliards.w74direct'
    m['inputs'].update({str(x.relative_to(root)):digest(x) for x in
        [h/'compose.py',h/'instrument.py',h/'Intervals.swift.in',h/'preview.py',i/'DAILY-3D-WAVE74-20261214.md']})
    t=(src/s).read_text()
    assert m['target'][light]==read(b/'delta.json')[light]['sha256']
    assert t.count('let input:[UInt32]='+str(m['fixture']))==1 and len(m['fixture'])==79
    assert 'let offset=Double(i-1)/60' in t and t.count('cmd.present(d)')==t.count('cmd.commit()')==1
    assert all(x not in t for x in ('-w71Arm=B','-w74Arm=A','-r21quality','com.youbilliards.w71native','Sheet62','Handoff51','-verify64'))
    assert t.index('request.layer.nextDrawable()')<t.index('if token.parkIfNeeded(')<t.index('draw(d, token: token')<t.index('renderer.render(atTime:start,viewport:')
    u=(src/vm).read_text()
    assert u.index('direct?.beginLiveCameraUpdate()')<u.index('nudgeFreeAim(byDegrees: delta, tableAimCamera: rig)')<u.index('finish?()\n        direct?.requestFirstAimFrame(scene)')
    assert all(u.count('self,"'+k+'",')==1 for k in ['request','queue','return','preview','route','routeEnd','apply','applyEnd'])
    assert len(m['board'])==16 and m['args'][-3:]==['-native66','-w74Arm=B','-daily.directRenderingTrial']
    patch=''.join(''.join(difflib.unified_diff((root/k).read_text().splitlines(True),(src/k).read_text().splitlines(True),'a/'+k,'b/'+k))for k in files)
    m['overlaySHA']=sha(patch)
    return patch,m
if __name__=='__main__':
    assert sys.argv[1:]==['--offline']
    with tempfile.TemporaryDirectory()as t:
        src=Path(t)
        patch,m=prepare(src)
        for k in m['target']:
            subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',src/k],check=True)
        out=h/'candidate.patch'
        out.write_text(patch)
        for k,hunks in parse(out).items():assert sha(apply(k,hunks))==m['target'][k]
        (h/'frozen.json').write_text(json.dumps(m,indent=1,ensure_ascii=False,sort_keys=True)+'\n')
        print('Parsed source only',m['overlaySHA'],len(m['target']),m['B'])
