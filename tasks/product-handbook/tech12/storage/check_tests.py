"""Type-check the complete migration test file, using the V7 CLI model environment."""
from pathlib import Path
import subprocess,sys,hashlib,tempfile
here=Path(__file__).absolute().parent
current=Path(sys.argv[1])
work=Path(tempfile.mkdtemp(prefix="dose-test-check-"))
print(work,flush=True)
src=(current/"main.swift").read_text().split("let phase = CommandLine.arguments[1]")[0]
src=src.replace('\n        if CommandLine.arguments[1] == "crash" { _exit(75) }','')
test=(here.parents[3]/"CuePhysTests/SwiftDataMigrationTests.swift").read_text()
assert "testInterruptedDoseMigrationResumesAfterRenameAndDoesNotDivideTwice" in test
assert "testPendingDoseMigrationRejectsUnexpectedAmountWithoutWritingOtherRows" in test
src+="\n"+test.replace("@testable import CuePhys","")
print(hashlib.sha256(src.encode()).hexdigest(),flush=True)
(work/"CLI.swift").write_text(src)
developer=Path(subprocess.check_output(["xcrun","--show-sdk-platform-path"],text=True).strip())/"Developer"
frameworks=developer/"Library/Frameworks"
libs=developer/"usr/lib"
common=["/usr/bin/swiftc","-module-cache-path",sys.argv[2] if len(sys.argv)>2 else str(work/"cache"),"-F",str(frameworks),"-I",str(libs),"-module-name","DoseTests"]
subprocess.run(common+["-typecheck","CLI.swift"],check=True,cwd=work)
print("PASS typecheck",flush=True)
import os,plistlib,re
bundle=work/"DoseTests.xctest"
binary=bundle/"Contents/MacOS/DoseTests"
binary.parent.mkdir(parents=True)
(bundle/"Contents/Info.plist").write_bytes(plistlib.dumps(dict(CFBundleExecutable="DoseTests",CFBundleIdentifier="fixture.DoseTests",CFBundlePackageType="BNDL",CFBundleVersion="1")))
subprocess.run(common+["-parse-as-library","-emit-library","-Xlinker","-bundle","-L",str(libs),"-Xlinker","-rpath","-Xlinker",str(frameworks),"-Xlinker","-rpath","-Xlinker",str(libs),"CLI.swift","-o",str(binary)],check=True,cwd=work)
methods=["testInterruptedDoseMigrationResumesAfterRenameAndDoesNotDivideTwice","testPendingDoseMigrationRejectsUnexpectedAmountWithoutWritingOtherRows"]
selectors=",".join("DoseTests.SwiftDataMigrationTests/"+m for m in methods)
env={k:os.environ[k] for k in ("HOME","PATH","TMPDIR","DEVELOPER_DIR") if k in os.environ}
env["TMPDIR"]=str(work)+"/"
result=subprocess.run(["xcrun","xctest","-XCTest",selectors,str(bundle)],env=env,cwd=work,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
out=result.stdout.split("Displaying process arguments and environment")[0]
(work/"summary.txt").write_text(out)
print(out[:2200],flush=True)
result.check_returncode()
assert re.search("Executed 2 tests, with 0 failures",out)
for m in methods:
    assert any(m in line and "passed" in line for line in out.splitlines())
