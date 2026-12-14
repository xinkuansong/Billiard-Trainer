from gate import *
from reduce import reduce
import re
def fetch(path,mode,pid=None):
    pull(path,'Hands69/latest.json',path/'latest.json')
    head=read(path/'latest.json')
    assert mode in ['verify','manual'] and head['mode']==mode and (pid is None or head['pid']==pid)
    assert re.fullmatch(mode+'-'+str(head['pid'])+'-[A-Fa-f0-9-]{36}',head['session'])
    pull(path,'Hands69/'+head['session'],path/'chunks')
    return reduce(path)
if __name__=='__main__':
    path=out/'device'/sys.argv[2]
    assert path.parent==out/'device' and not path.exists()
    path.mkdir()
    fetch(path,'manual')
