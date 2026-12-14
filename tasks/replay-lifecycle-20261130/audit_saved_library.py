import pathlib, os, subprocess, json
R=pathlib.Path(__file__).resolve().parents[2]
W,E=pathlib.Path(os.environ['QIUJI_TEST_WORK']),pathlib.Path(os.environ['QIUJI_TEST_EVIDENCE'])
source=(R/'tasks/replay-lifecycle-20261130/ReplayLibraryAuditTests.swift').read_text()
oracle='private enum ReplayScaleSQL {'+source.split('private enum ReplayScaleSQL {',1)[1]
main='''
let original=URL(fileURLWithPath:CommandLine.arguments[1]), candidate=URL(fileURLWithPath:CommandLine.arguments[2])
let result=try ReplayScaleSQL.compare(original:original,candidate:candidate)
let report:[String:Any]=["changed":result.changed,"bytesRemoved":result.bytes,"tables":result.tables,"storage":try ReplayScaleSQL.storage(candidate)]
print(String(data:try JSONSerialization.data(withJSONObject:report,options:[.sortedKeys]),encoding:.utf8)!)
'''
swift=W/'audit.swift';swift.write_text('import Foundation\nimport SQLite3\nimport CryptoKit\n'+oracle+main)
subprocess.run(['swiftc',str(swift),'-o',str(W/'audit')],check=True)
baseline=R/'output/local-test-runs/bb25b4199a604e39a7b7f3fff9251319/evidence/phone-initial/default.store'
candidate=pathlib.Path('/Users/song/Library/Developer/CoreSimulator/Devices/16365EE2-0C42-4EE1-B707-09AC55A0ABA7/data/Containers/Data/Application/51C88016-1181-4C2A-9203-A41EFA2E3106/tmp/lifecycle-three-year-221584D4-A9D4-4287-8200-1E32F38E89A5/working/default.store')
(E/'inputs.json').write_text(json.dumps({'original':str(baseline),'candidate':str(candidate),'scope':'read-only audit of completed r7 cleanup'},indent=2))
with (E/'audit.json').open('w') as out:result=subprocess.run([str(W/'audit'),str(baseline),str(candidate)],stdout=out,stderr=subprocess.STDOUT)
print('audit exit',result.returncode,flush=True)
raise SystemExit(result.returncode)
