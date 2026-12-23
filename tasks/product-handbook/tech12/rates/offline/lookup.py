"""Index explicit XCTest case lines from local test logs without starting tests."""
import subprocess, pathlib, re, collections
root=pathlib.Path(__file__).resolve().parents[5]
cases=collections.defaultdict(set)
pattern=r"^Test Case '-?\[([^ ]+) (test\w+)\]' (passed|failed|skipped)"
p=subprocess.Popen(['rg','-uuu','-g','tests.log','-g','test.log','-g','!*.xcresult/**','-n','--no-heading',pattern,'output'],cwd=root,stdout=subprocess.PIPE,text=True)
for s in p.stdout:
    filename,lineno,case=s.split(':',2)
    cls,name,state=re.search(pattern,case).groups()
    cases[(cls.split('.')[-1],name,state)].add((filename,int(lineno)))
assert p.wait()==0
print("class\tmethod\tstatus\tlogs\tlast_path_lexical\tline")
for (cls,name,state),events in sorted(cases.items()):
    if cls in ['V36W3RestoreSyncTests','V36W2DeleteSyncTests','HistoryViewModelTests','SyncQueueManagerTests','StartupProgressUITests','OnboardingProUITests','P8_ProfileSettingsUITests','P6_HistoryStatsUITests','P2_DataLayerUITests','TrainingUtilitiesUITests','V53AccountDataCoordinatorTests','TrainingHelpLanguageUITests','AuthStateTests'] or re.search('ColdLaunch|HistoryEmpty|Migration|UnreadableDay|Offline|EmptyHome',name):
        print(cls,name,state,len(set(x[0] for x in events)),*max(events),sep='\t')
