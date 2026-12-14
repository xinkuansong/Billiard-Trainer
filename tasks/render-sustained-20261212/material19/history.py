"""Read only the previous corrected mobile run, no new rendering."""
from probe import prior,folder,sealed
import json,numpy as np
def stats(pose):
    data=json.loads(sealed('Lamps/'+pose+'.json',prior))
    rows=data['samples']
    assert len(rows)==20 and all(r['thermal']==0 for r in rows)
    arms=[];check=[]
    for j,order in enumerate(('AAGDA','ADGAA','AADGA','AGDAA')):
        g=rows[j*5:j*5+5]
        assert ''.join(x['arm']for x in g)==order
        v=np.asarray([x['ms']for x in g])
        assert v.shape==(5,60)
        arms.append([(v[0]+v[4])/2,v[order.index('D')]])
        i=order.index('AA')
        check.append([abs(1-v[i+1,:n].mean()/v[i,:n].mean())for n in [20,60]])
    arm=np.asarray(arms)
    out=dict(control=check,below15={})
    for tag in 'AGD':
        out['below15'][tag]=sum(sum(int(t<15)for t in row['ms'])for row in rows if row['arm']==tag)
    for x,y in [(0,60),(0,20),(20,60),(30,60)]:
        a,d=arm[:,:,x:y].sum(2).T
        out[f'{x+1}-{y}']=dict(median=np.median(1-d/a),sumSavedMs=(a-d).sum(),pairs=(1-d/a).tolist())
    print(pose,out['below15'],[(k,round(v['median']*100,3),round(v['sumSavedMs'],3))for k,v in out.items()if '-'in k])
    return out
if __name__=='__main__':
    (folder/'history.json').write_text(json.dumps(dict(job=prior,third=stats('third'),first=stats('first')),indent=1)+'\n')
