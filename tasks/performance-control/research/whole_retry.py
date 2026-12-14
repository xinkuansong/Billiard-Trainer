"""Compile-only partition of a long SwiftUI expression in an unused page of the simulator test host."""
import os
from pathlib import Path
import whole
import sys,shutil
if not __debug__:raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
ui='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
def partial():
    assert whole.q.digest(Path(ui))=='4d632aa3fda382a77bef6dba72f860e6991d634df4251aa636bcaae48ecdbfd0'
    src=Path(ui).read_text()
    start=src.index('    private var pageBody: some View {')
    end=src.index('    private func updateDaily3DPlaybackDiagnostics()',start)
    a=src[start:end]
    initial='    private var pageBody: some View {'
    b=a.replace(initial,'    private var railHostBase: some View {',1)
    inverse=[]
    for marker,name,prev in [('        .sheet(isPresented: $dailyController.showUpgrade','railHostSheets','railHostBase'),
                             ('        .onChange(of: vm.isBreakMode)','railHostGame','railHostSheets'),
                             ('        .onAppear {','railHostEntry','railHostGame'),
                             ('        .onReceive(ruleNotices.$message)','railHostEvents','railHostEntry'),
                             ('        .onChange(of: scenePhase)','pageBody','railHostEvents')]:
        assert b.count(marker)==1 and 'railHost' not in src
        split='    }\n\n    private var '+name+': some View {\n        '+prev+'\n'
        b=b.replace(marker,split+marker)
        inverse.append(split)
    c=b
    for v in reversed(inverse):c=c.replace(v,'')
    assert c.replace('railHostBase','pageBody')==a
    return src[:start]+b+src[end:]
def source():return {**whole.source(),ui:partial()}
def main():
    host=source()
    for text in host.values():
        whole.subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG','-'],input=text,text=True,check=True)
    if sys.argv[1:]==['check']:print('parse and reversible split OK');return
    assert len(sys.argv)==4 and sys.argv[1]=='submit'
    work,ev=[Path(os.environ['QIUJI_TEST_'+k]).resolve() for k in ('WORK','EVIDENCE')]
    assert work.parent==ev.parent and shutil.disk_usage(work).free>6.5*2**30
    for f in ('whole_retry.py','whole.py','whole.swift.in','rail.swift.in'):
        shutil.copyfile(here/f,ev/f)
    frozen=whole.bundle(host,work,ev,source)
    cmd=[sys.executable,'-B','scripts/mac_mini_queue.py','submit','--bundle',str(frozen),'--task','whole-rail','--job-id',sys.argv[2],
         '--test',whole.selector,'--ssh-option','ControlPath='+sys.argv[3],'--ssh-option','BatchMode=yes']
    whole.write(ev/'argv.json',cmd)
    with (ev/'submit.log').open('w') as out:
        whole.subprocess.run(cmd,stdout=out,stderr=whole.subprocess.STDOUT,check=True)
if __name__=='__main__':main()
