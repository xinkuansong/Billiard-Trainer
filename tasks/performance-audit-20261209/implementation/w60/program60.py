"""LLDB only. Read public MTLDevice call arguments in this session's isolated app. Keep no shader text."""
from pathlib import Path
import hashlib,sys,json,re,traceback,lldb
out=None
def listen(where,pid,uuid):
    global out
    p=lldb.debugger.GetSelectedTarget().GetProcess()
    assert p.GetProcessID()==pid and p.GetTarget().GetModuleAtIndex(0).GetUUIDString()==uuid
    import time
    for i in range(125):
        state=p.GetState()
        if not i or state!=last: print('W60 process',lldb.SBDebugger.StateAsCString(state))
        if state in (lldb.eStateStopped,lldb.eStateExited,lldb.eStateDetached):break
        last=state
        time.sleep(.12)
    assert p.GetState()==lldb.eStateStopped
    sys.path.insert(0,str(Path('scripts/research/topdown_latency_20261115').resolve()))
    out=Path(where)
    assert not out.exists()
    print('W60 attached',pid,uuid)
def onLibrary(frame,bp_loc,internal_dict):
    if out is None:return True
    try:
        from shader_lldb import string,trace
        stack=trace(frame)
        if not any('SCN' in x for x in stack):return False
        opt=frame.FindRegister('x3').GetValueAsUnsigned()
        src=frame.FindRegister('x2').GetValueAsUnsigned()
        text=string(frame,'(id)0x%x'%src)
        macros=string(frame,'[[(id)0x%x preprocessorMacros] description]'%opt) if opt else None
        record=dict(length=len(text),digest=hashlib.sha256(text.encode()).hexdigest(),macros=macros,
                    markers=[x for x in ['v2SplitSum','v2AnalyticShadow','u_ball','u_cloth','u_shadowTexture','u_areaLight','u_contact','CuePhys','u_felt','u_rail'] if x in text],
                    stack=stack[:12])
        with out.open('a')as f:f.write(json.dumps(record)+'\n')
        print('W60 request',len(text),record['digest'])
    except Exception:
        with out.open('a')as f:f.write(json.dumps(dict(error=traceback.format_exc()))+'\n')
    return True
