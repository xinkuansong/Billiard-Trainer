"""Isolate the increment over a transposed exact sum within the same timed round."""
from stage import *
from io import BytesIO
def isolate(k):
    data=json.loads((here/(k+'-moving.json')).read_bytes())
    v=np.load(BytesIO(sealed(k+'-edits.npz',data['job'])))
    out={}
    for tag in 'QT':
        extremes=[]
        for i in range(24):
            e=v[tag+str(i)]
            a,b=[e[:,col].copy().view('<f2').reshape(-1,4).astype(float) for col in (1,2)]
            for j,c in zip(*np.where(abs(a-b)>.001)):
                y,x=divmod(int(e[j,0]),2360)
                extremes.append([i,x,y,int(c),a[j,c],b[j,c]])
        out[tag]=dict(extremes=extremes)
        for label in ('five','three'):
            tx,base=[np.array(data['arms'][x][label]['pairs'])for x in (tag,'E')]
            gains=1-(1-tx)/(1-base)
            out[tag][label]=dict(gain=np.median(gains),wins=int((gains>0).sum()),pairs=gains.tolist())
            print(k,tag,label,round(np.median(gains)*100,3),int((gains>0).sum()))
        if extremes:print(extremes)
    return out
if __name__=='__main__':
    (here/'increment.json').write_text(json.dumps({k:isolate(k)for k in ('W30','B3')},indent=1,allow_nan=False)+'\n')
