"""Cross-check stored XCTest logs, frozen input hashes and exported guest views, read-only."""
import pathlib, hashlib, json, re
root=pathlib.Path(__file__).resolve().parents[5]
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def read(p):
    return json.loads(p.read_text())
def emit(*args):
    print(*args,sep='\t')
emit('source','line','method_or_label','frozen_file','current_match','sha256','device_or_state')
for folder,pattern in {
    'i18n-20261213/wave14/remote-zcm':'corruptGuestPayload|legacyMissingAndNull',
    'i18n-20261213/wave14/remote-zcl':'HistoryUnreadableDay',
    'i18n-20261213/wave14/remote-zdij':'GuestSyncRestriction|RestoreOffline',
    'i18n-20261213/wave14/remote-zdcg':'LocalizedProductFailureAndFooter|LocalizedProductFailureAndInline',
    'pro-apple-1220/b2':'GuestSyncGuidance|PersistentFailureBacksOff|BackgroundStopsRetry|TransientStartupFailure',
    'wechat-login-20261203/phone-r3':'failedRestoreIsVisible|loginWithGuestData|declineMigration_only|confirmMigration_transfers|rejectedUploadRemains',
    'startup-gpu-20261203/r2':'ColdLaunchImmediateBackground'
}.items():
    p=root/'output'/folder/'evidence'
    log=p/'tests.log'
    manifest=read(p/'snapshot-manifest.json')['files']
    device=read(p/'test-summary.json')['devicesAndConfigurations'][0]['device']
    system=' '.join(device[k] for k in ('platform','modelName','osVersion'))
    seen=set()
    for i,line in enumerate(log.read_text().splitlines(),1):
        m=re.match(r"Test Case '-?\[(\w+)\.(\w+) (test\w+)\]' passed",line)
        if not m or not re.search(pattern,m[3]) or m[3] in seen: continue
        seen.add(m[3])
        path=m[1]+'/'+('TrainingUtilitiesUITests' if m[2]=='TrainingHelpLanguageUITests' else m[2])+'.swift'
        digest=manifest[path]['sha256']
        emit(log.relative_to(root),i,m[3],path,sha(root/path)==digest,digest,system)
    assert len(seen)==len(pattern.split('|')), (folder,seen)
    for path in ('CuePhys/Data/Services/AuthState.swift','CuePhys/Data/Services/AccountDataCoordinator.swift','CuePhys/Data/Services/SyncRestoreService.swift'):
        digest=manifest[path]['sha256']
        emit((p/'snapshot-manifest.json').relative_to(root),1,'dependency',path,sha(root/path)==digest,digest,system)
p=root/'output/product-handbook/tech12/guest/review-guest'
frames={r['name']:r for r in read(p/'frames.json')}
for state,labels in {'training':['今日训练待安排','本周训练 0 / 3 天，连续训练 0 天'],'library':['筛选球种与动作类型'],'practice':['筛选主题','准度','准度、从判断角度到瞄准进球'],'history':['本月暂无记录','还没有训练记录'],'guest':['游客模式 · 点击登录','游客记录保存在本机。登录后可自行选择是否开启云同步。'],'relaunch':['今日训练待安排','本周训练 0 / 3 天，连续训练 0 天']}.items():
    name='guest-roots-'+state
    for n in (name,name+'-tree'):
        f=p/'all'/frames[n]['fn']
        assert sha(f)==frames[n]['sha']
        if n==name:
            emit(f.relative_to(root),'-','paired PNG','-','-',sha(f),state)
            continue
        for label in labels:
            lines=[i for i,l in enumerate(f.read_text().splitlines(),1) if "label: '"+label in l]
            assert lines,(label,f)
            emit(f.relative_to(root),lines[0],label,'-','-',sha(f),state)
import csv, collections
archive=root/'output/local-test-runs/c199c2558e2f42ad93347a60dad7e419/evidence'
inputs=archive/'inputs.sha256'
for n,line in enumerate(inputs.read_text().splitlines(),1):
    digest,path=line.split(None,1)
    emit(inputs.relative_to(root),n,'offline-reader',path,sha(root/path)==digest,digest,'532D')
ledger=root/'output/i18n-20261213/wave64/532D/ledger.tsv'
data=collections.defaultdict(dict)
with ledger.open() as stream:
    for r in csv.DictReader(stream,delimiter='\t'):
        k=(r['scenario'],r['phase'])
        item=(r['id'],r['lang'])
        assert item not in data[k]
        data[k][item]=(r['status'],int(r['fields']),r['packet_sha256'])
assert len(data)==14
for n,line in enumerate((archive/'reader.log').read_text().splitlines(),1):
    scenario=line.split()[0]
    first=data[scenario,'first']
    assert first==data[scenario,'revisit'] and len(first)==172
    counts=collections.Counter(v[0] for v in first.values())
    for status,num in counts.items():
        assert f'first/{status}={num}' in line
    emit((archive/'reader.log').relative_to(root),n,scenario,'first=revisit',True,sha(ledger),dict(counts))
assert data['healthy','first']==data['restored','first']
for (key,lang),(status,fields,digest) in sorted(data['healthy','first'].items()):
    kind='Drill' if key.startswith('drill_') else 'Plan'
    path=f'CuePhys/Resources/LanguagePilot/Cue{kind}-{key}-{lang}.json'
    if key=='plan_beginner': path=f'CuePhys/Resources/LanguagePilot/CuePlan-{lang}.json'
    emit(ledger.relative_to(root),'-',key,path,sha(root/path)==digest,digest,lang)
for locale,copy,wrong in [('zh-Hans','暂无可显示的记录','本月暂无记录'),('zh-Hant','暫無可顯示的紀錄','本月尚無紀錄'),('en','No records available to display','No records this month')]:
    f=root/f'output/i18n-20261213/wave14/review-zcl/lesson-languageUnreadable-{locale}-tree.txt'
    tree=f.read_text()
    assert copy in tree and wrong not in tree
    emit(f.relative_to(root),1+tree[:tree.index(copy)].count('\n'),copy,'-','-',sha(f),locale)
