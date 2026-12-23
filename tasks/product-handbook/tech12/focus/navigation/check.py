"""Read existing archives only. Print the comparison table to standard output."""
import hashlib, json, pathlib, re
P = pathlib.Path
def digest(path):
    return hashlib.sha256(P(path).read_bytes()).hexdigest()
hosts = [x['path'] for x in json.loads(P('tasks/product-handbook/tech12/qa/current.json').read_text())['hosts']]
assert [P(h).stem for h in hosts] == [line.split('\t')[0] for line in P('tasks/product-handbook/tech12/qa/hosts.tsv').read_text().splitlines()[1:]]
a='product-handbook/tech12/'
b='product-handbook/resolution/w572'
c='i18n-20261213/wave'
batches = [(a+'history','v03'),(a+'after','after'),(a+'guest','guest'),(a+'plus','plus'),(a+'plus/edge','edge'),(b,'zdiv'),(b+'/zdiw','zdiw'),(c+'12','b'),(c+'13','b'),(c+'13','f')]+[(c+'14',x) for x in ['zdbx','zdit','zddg','zdal']]
print('manifest\tmatching_hosts\tdifferent_or_missing\tpng_checked\ttxt_checked\tlog_lines')
for loc,key in batches:
    p=P('output')/loc
    mf=p/('manifest-'+key+'.json')
    files=json.loads(mf.read_text())['files']
    delta=[P(h).stem for h in hosts if files.get(h,{}).get('sha256')!=digest(h)]
    review=p/('review-'+key)
    counts={'.png':0,'.txt':0}
    for x in json.loads((review/'frames.json').read_text()):
        if 'fn' in x:
            image=review/'all'/x['fn']
            checksum=x['sha']
        else:
            image=review/x['file']
            checksum=x['sha256']
        if image.suffix not in counts: continue
        assert digest(image)==checksum,image
        counts[image.suffix]+=1
    log=p/('remote-'+key)/'evidence/tests.log'
    tests={}
    for n,line in enumerate(log.read_text(errors='replace').splitlines(),1):
        m=re.search(r"Test Case .* (test(?:Membership|AngleStatistics|ProfileRejects|Help|RestoreWithAccount|AnglePrediction|ChinesePersonal|GuestRoots|JournalSearch|Book(?:Rest|Catalog|ProPlan|Score|Ordinary|Small|Gallery)|LibraryDetail|TrainingGoal|ActiveTraining)\w*)\]' (passed|failed)",line)
        if m: tests.setdefault(m[1],str(n)+' '+m[1]+' '+m[2])
    print(mf,13-len(delta),','.join(delta) or '-',*counts.values(),' / '.join(tests.values()),sep='\t')
