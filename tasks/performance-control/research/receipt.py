"""Inspect a fetched result. Do not alter the returned evidence bundle."""
from pathlib import Path
import subprocess,sys,json,hashlib,shutil
from whole_score import analyze
from whole import det,test
from whole_retry import ui
if not __debug__:raise RuntimeError("assertions required")
parent=Path('output/performance-control-rail-20261214')
def read(p):return json.loads(p.read_bytes())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
runs={'rail':('mini2-archive','2fe2253704af41af9f142edffde0e3e7',1018),
      'arc':('arc','bb27733755b248c8a449a2cffbe8e3cd',1019),
      'pair':('pair','0670743271f4420797accc9c42842c19',1021)}
def collect(arm):
    sub,src,seq=runs[arm]
    merged=arm=='integrated'
    loc=Path('output/local-test-runs')/src/'evidence'
    fetched=parent/sub
    ev=fetched/'evidence'
    job=read(fetched/'job.json')
    assert job['sequence']==seq and job['state']=='succeeded'
    snap=read(loc/'manifest.json')
    assert snap==read(ev/'snapshot-manifest.json')
    assert read(fetched/'fetch-verification.json')['verified']
    assert job['spec']['snapshot_id']==snap['snapshot_id']
    orig=read(loc/'before.json');actual=snap['files']
    edits={det,test,ui}
    if merged:
        from integrated import engine,selectors
        from integrate import test as unit
        edits={engine,test,ui}
        for key in [det,engine,test,ui,str(unit)]:
            assert sha(loc/('live-'+Path(key).name))==orig[key]['sha256']
        assert all(orig[k]==actual[k] for k in (det,str(unit)))
    assert orig.keys()==actual.keys() and {k for k,v in actual.items()if orig[k]!=v}==edits
    for key in edits:
        assert sha(loc/Path(key).name)==actual[key]['sha256']
    expected='Whole'+arm.capitalize()+'Tests'
    method='testWholeSolveForHeldAim'
    wanted=['CuePhysTests/'+expected+'/'+method]
    if merged:
        argv=read(loc/'argv.json')
        wanted=[argv[i+1]for i,k in enumerate(argv)if k=='--test']
        assert len(set(wanted))==len(wanted) and wanted[0]=='CuePhysTests/'+expected+'/'+method
        assert len(wanted)==(14 if 'outsideResidualBand' in (loc/'live-CollisionDetector.swift').read_text() else 10)
    assert job['spec']['tests']==wanted
    inputs={k:sha(ev/k) for k in read(ev/'evidence-sha256.json')}
    assert inputs==read(ev/'evidence-sha256.json')
    out=parent/(sub+'-review')
    out.mkdir(exist_ok=True)
    url=out/'tests.xcresult'
    # xcresulttool can modify sqlite metadata even on a read.
    if not url.exists():subprocess.run(['cp','-cR',str(ev/'tests.xcresult'),str(url)],check=True)
    def run(*args):
        return subprocess.check_output(['xcrun','xcresulttool',*args,'--path',str(url)])
    for flag in ['summary','tests']:
        dest=out/(flag+'.json')
        if not dest.exists():dest.write_bytes(run('get','test-results',flag))
    report=read(out/'summary.json')
    print({k:v for k,v in report.items() if k in ['passedTests','failedTests','skippedTests','totalTestCount','expectedFailures','result']},file=sys.stderr)
    assert report['passedTests']==report['totalTestCount']==len(wanted) and report['failedTests']==report['skippedTests']==0
    tree=read(out/'tests.json')
    def walk(items):
        for row in items:
            yield row
            yield from walk(row.get('children',[]))
    selected=[r for r in walk(tree['testNodes']) if r['nodeType']=='Test Case']
    assert len(selected)==len(wanted) and all(n['result']=='Passed' for n in selected)
    assert {'CuePhysTests/'+n['nodeIdentifier'].removesuffix('()')for n in selected}==set(wanted)
    att=out/'attachments'
    if not att.is_dir():run('export','attachments','--output-path',str(att))
    images=[v for q in read(att/'manifest.json') for v in q['attachments'] if v['suggestedHumanReadableName'].startswith('whole-'+arm)]
    assert len(images)==1
    raw=att/images[0]['exportedFileName']
    trial=read(raw)
    origin=read(Path('output/performance-daily-wave71-20261214/device/B1/state.json'))
    assert trial['aims']==[[str(q)for q in s['free']]for s in origin['results71']if s['g']<85]
    assert set(trial['order'])==set(origin['samples'][1]['board'])
    stats=analyze(raw,single_ball_control=arm=='pair')
    if merged:
        from compare_order import compare
        stats['ordered']=compare(trial)
        for row in trial['rows']:
            counts=row['byType']
            assert len(counts)==3 and sum(counts)==row['calls']
            assert min(counts[:2])>0 and (counts[2]==0 if row['group']=='middle-capture' else counts[2]>0)
        stats['methods']=wanted
    assert inputs=={k:sha(ev/k) for k in inputs}
    return dict(job=job['job_id'],snapshot=snap['snapshot_id'],selector=expected+'/'+method+'()',
        data=str(raw),**stats)
if __name__=='__main__':print(json.dumps(collect(sys.argv[1]),indent=1,allow_nan=False))
