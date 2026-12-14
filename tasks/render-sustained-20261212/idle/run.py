"""Run only via the local-test and simulator fleet leases."""
import os, json, subprocess, shutil, sys, time
from pathlib import Path

if not __debug__:
    raise RuntimeError("Requires assertions")
here = Path(__file__).resolve().parent
work = Path(os.environ["QIUJI_TEST_WORK"])
ev = Path(os.environ["QIUJI_TEST_EVIDENCE"])
uid = os.environ["QIUJI_SIMULATOR_UDID"]
first = "com.youbilliards.isolatedidletouch"
assert sys.argv[1:] in ([],["--mutation"])
mutation = bool(sys.argv[1:])
bundle = "com.youbilliards.isolatedidlewrite" if mutation else first
targets = (bundle+".uitests.xctrunner", bundle)
job = "testSeparateNodeWrites" if mutation else "testSeparateTouchAndSceneChanges"

def sim(action, *args, check=True):
    return subprocess.run(["xcrun","simctl",action,uid,*args],check=check,capture_output=True)

def installed():
    return json.loads(subprocess.check_output(["plutil","-convert","json","-o","-","--","-"],
                                              input=sim("listapps").stdout))

def save(name, data):
    (ev/name).write_text(json.dumps(data,indent=2)+"\n")

for name in ("Probe.swift","Test.swift","project.yml"):
    shutil.copyfile(here/name,ev/name)
    if mutation and name=="project.yml":
        (ev/name).write_text((here/name).read_text().replace(first,bundle))
    if mutation and name=="Probe.swift":
        source=(here/name).read_text()
        (ev/name).write_text(source[:source.index("final class Root:")]+(here/"Mutation.swift").read_text()+source[source.index("@main"):])
    if mutation and name=="Test.swift":
        shutil.copyfile(here/"MutationTest.swift",ev/name)
    shutil.copyfile(ev/name,work/name)
shutil.copyfile(__file__,ev/"run.py")
subprocess.run(["xcodegen","generate"],cwd=work,check=True)
cmd = ["xcodebuild","-project","IdleProbe.xcodeproj","-scheme","IdleProbe","-configuration","Debug",
       "-destination","platform=iOS Simulator,id="+uid,"-derivedDataPath",str(work/"DerivedData"),
       "-enableCodeCoverage","NO","-parallel-testing-enabled","NO","-jobs","4","CODE_SIGNING_ALLOWED=NO",
       "ARCHS=arm64","-only-testing:IdleUITests/IdleTests/"+job,"-resultBundlePath",str(ev/"test.xcresult"),"test"]
save("cmd.json",cmd)
print(ev,flush=True)
sim("bootstatus","-b")
try:
    before=installed()
    if mutation:
        prior={}
        for n in (first,first+".uitests.xctrunner"):
            container=sim("get_app_container",n,"app",check=False)
            prior[n]=dict(listed=n in before,app=container.returncode==0,
                          name=before.get(n,{}).get("CFBundleExecutable"))
        save("prior.json",prior)
    assert not set(targets).intersection(before)
except BaseException:
    sim("shutdown",check=False)
    raise
try:
    with (ev/"build.log").open("w") as out:
        run = subprocess.run(cmd,cwd=work,stdout=out,stderr=subprocess.STDOUT)
    print("xcodebuild",run.returncode,flush=True)
    container = sim("get_app_container",bundle,"data",check=False)
    if container.returncode == 0:
        log = Path(container.stdout.decode().strip())/"Documents/events.json"
        if log.exists():
            shutil.copyfile(log,ev/log.name)
    if (ev/"test.xcresult").is_dir():
        shutil.copytree(ev/"test.xcresult",work/"check.xcresult")
        for section in ("summary","tests"):
            (ev/(section+".json")).write_bytes(subprocess.check_output(
                ["xcrun","xcresulttool","get","test-results",section,"--path",str(work/"check.xcresult")]))
    assert run.returncode==0
    s=json.loads((ev/"summary.json").read_text())
    assert s["totalTestCount"]==s["passedTests"]==1 and not s["skippedTests"] and not s["failedTests"]
    assert job in (ev/"tests.json").read_text()
    rows=json.loads((ev/"events.json").read_text())
    count=10 if mutation else 8
    assert [r["value"] for r in rows if r["key"]=="end"]==list(range(count))
    print("Completed conditions",count,"events",len(rows),flush=True)
finally:
    try:
        present=installed()
        removed={n:sim("uninstall",n,check=False).returncode for n in targets if n in present}
        save("cleanup.json",removed)
        time.sleep(4)
        assert not set(targets).intersection(installed())
    finally:
        sim("shutdown",check=False)
