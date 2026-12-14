"""One new UIKit gesture, compared with W51 summaries, never counting a zero receipt."""
from trace52 import *
import math
sys.path.insert(0,str(prior))
d=Path(sys.argv[1]);raw=read(d/'direct.json')
source=(prior/'gesture_read.py').read_text()
exec(source[:source.index("for mode in ('native','direct'):")])
body=source[source.index("for mode in ('native','direct'):"):source.index("res['sameInput']")]
exec(body.replace("('native','direct')","('direct',)"))
out=res['direct']
out['matchCode']=sha(prior/'events.py')
out['originalReader']=sha(prior/'gesture_read.py')
out['references']={}
for key in ('native','direct'):
    old=read(prior/'gesture.json')[key]
    ref=Path(sys.argv[2])/'gesture'/(key+'.json')
    assert sha(ref)==old['raw']
    seq=[i for i in read(ref)['events']if i['type']=='aim']
    here=[i for i in raw['events']if i['type']=='aim']
    out['references'][key]=dict(sameEndpoints=(old['actualBegin'],old['actualEnd'])==(out['actualBegin'],out['actualEnd']),sameInputs=[z['aim']for z in seq]==[z['aim']for z in here],sameLast=seq[-1]['aim']==here[-1]['aim'],angleDelta=out['deltaTotal']-old['deltaTotal'])
(base/'pan.json').write_text(json.dumps(out,indent=1))
print(json.dumps(out))
