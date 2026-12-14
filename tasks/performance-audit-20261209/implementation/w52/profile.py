from check import *
def stats(a):
    regular=[r for r in a if r['kind']=='regular']
    long=[r for r in a if r['kind']=='long']
    def measure(rows):
        assert all(len(x['matched'])==1 and 'backboardd' in x['owner'] for x in rows)
        med=lambda k:round(statistics.median(x[k]for x in rows if x[k]!=None),3)
        return dict(n=len(rows),segments=collections.Counter(x['passes']for x in rows),
                    lateGoal=sum(x['target']>0 for x in rows),completeAfterGoal=sum(x['completeAll']>x['target'] for x in rows),
                    completeAfterVsync=sum(x['completeAll']>0 for x in rows),endAfterGoal=sum(x['overlayEnd']>x['target'] for x in rows),
                    overlapAbove4ms=sum(x['overlap']>4 for x in rows),
                    medians={k:med(k) for k in ['generation','tableEnd','target','queue','completeAll','fragSum','overlap','rootAge']if any(x[k]!=None for x in rows)})
    v={'roots':{str(x['n']):x.get('rootsThisWindow')for x in a}}
    for name,z in [('regular',regular),('long',long),('late',[x for x in long if x['target']>0]),('early',[x for x in long if x['target']<=0])]:
        if z:v[name]=measure(z)
    return v
if __name__=='__main__':
    trial=len(sys.argv)>3
    for mode in (['direct']if trial else ['direct','native']):
        key=sys.argv[3] if trial else mode
        q=Trace(sys.argv[1],sys.argv[2],mode,trial=trial)
        a=analyze(q)
        m=stats(a)
        print(key,json.dumps(m))
        (base/(key+'.json')).write_text(json.dumps({'summary':m,'rows':a,'hash':q.files},indent=1))
