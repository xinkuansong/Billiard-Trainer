from pathlib import Path
import importlib.util, subprocess, json
r=Path('/Users/song/projects/13.billiard_trainer'); t=r/'tasks/persistent-pockets-20261204'; d=r/'tmp/persistent-pockets-source'
spec=importlib.util.spec_from_file_location('task_queue',r/'scripts/mac_mini_queue.py'); q=importlib.util.module_from_spec(spec); spec.loader.exec_module(q)
d.mkdir(exist_ok=False)
before=q.working_files(r,q.ROOTS)
for rel in before:
 p=d/rel;p.parent.mkdir(parents=True,exist_ok=True);q.copy_file(r/rel,p)
assert before==q.working_files(r,q.ROOTS)==q.working_files(d,q.ROOTS),'Input drift; stop before snapshot'
(t/'source-before.json').write_text(json.dumps({'baseCommit':subprocess.check_output(['git','rev-parse','HEAD'],cwd=r,text=True).strip(),'files':before},indent=2))
subprocess.run(['git','init','-q',str(d)],check=True)
subprocess.run(['git','-C',str(d),'-c','user.name=Codex','-c','user.email=codex@local','commit','--allow-empty','-qm','Isolated pocket timing validation'],check=True)
p=d/'CuePhysUITests/PocketLeatherFlowUITests.swift';s=p.read_text()
method='''
    func testThreeAccuracyPocketTiming() throws {
        for (route, prefix, title) in [("mergeAngle", "angleTraining", "角度"),
                                        ("mergeAim", "aimPointTraining", "瞄准点"),
                                        ("mergeAccuracy", "accuracy", "准度")] {
            let app = launch(["-pocketSelection.probe", "-freeLayout.ephemeral", "-pro.route=" + route])
            defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
            app.maximizeTrainingTestWindow()
            let start = app.buttons[prefix + ".start"]
            retryReady(start); start.tap()
            for dimension in ["2D", "3D"] {
                app.selectTrainingView(dimension + title)
                let scene = app.descendants(matching: .any).matching(NSPredicate(format: "identifier IN %@",
                    ["table.scene", "aimPointTraining.scene", "angleTraining.scene"])).firstMatch
                XCTAssertTrue(scene.waitForExistence(timeout: 30))
                // Observe after the old three-second selection interval has elapsed.
                Thread.sleep(forTimeInterval: 4)
                let data = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(try XCTUnwrap(scene.value as? String).utf8)) as? [String: Any])
                let pockets = try XCTUnwrap(data["pockets"] as? [[String: Any]])
                XCTAssertEqual(pockets.count, 6)
                XCTAssertEqual(pockets.filter { ($0["style"] as? Int) == 1 }.count, 1)
                XCTAssertTrue(pockets.allSatisfy { ($0["pending"] as? Bool) == false })
                let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                a.name = prefix + "-" + dimension + "-after-four-seconds"; a.lifetime = .keepAlways; add(a)
            }
        }
    }
'''
s=s.replace('final class PocketLeatherFlowUITests: XCTestCase {','final class PocketLeatherFlowUITests: XCTestCase {'+method,1);p.write_text(s)
subprocess.run(['python3',str(r/'scripts/mac_mini_queue.py'),'snapshot','--repo',str(d),'--include-dirty','--quiescent','--out',str(r/'tmp/persistent-pockets-before-bundle')],check=True)
