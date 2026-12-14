"""Read only the latest committed sample for a live manual session and collect once after stop."""
from gate import *
import time
p=out/'device/new-table'
orig=read(p/'confirmed.json')['head']
watch=out/'device/monitor'
watch.mkdir(exist_ok=True)
def capture():
    path=watch/str(time.time_ns())
    path.mkdir()
    pull(path,'Hands69/latest.json',path/'head.json')
    head=read(path/'head.json')
    assert head['session']==orig['session'] and head['pid']==orig['pid'] and head['mode']=='manual'
    pull(path,'Hands69/'+head['session']+'/%.6d.json'%head['seq'],path/'live.json')
    b=read(path/'live.json')
    assert b['seq']==head['seq'] and b['mode']==head['mode'] and b['pid']==head['pid']
    last=b['samples'][-1]
    print(b['seq'],last['shots'],last['playing'],last['active'],last['level'],last['thermal'],len(b['events']),[x['kind']for x in b['events']if x['kind']not in ('get','shown','aim')],flush=True)
    return last
if __name__=='__main__':
    for i in range(int(sys.argv[2])):
        if i:time.sleep(12)
        s=capture()
        if s['shots']>0 and not s['playing'] or not s['active'] or s['thermal']>=2:break
