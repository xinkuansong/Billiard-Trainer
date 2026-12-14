"""Check only the newly added token, including both orders of GPU vs input."""
from pathlib import Path
import subprocess,json,hashlib,sys
folder=Path(sys.argv[1]);folder.mkdir(exist_ok=True)
app=Path(sys.argv[2]).read_text()
code=app[app.index('private final class TableDrawToken:'):app.index('// SceneKit may post changes')]
program='import Foundation\n'+code+'''
final class Count: @unchecked Sendable {
    let lock = NSLock()
    private var value = 0
    func increment() { lock.withLock { value += 1 } }
    var count: Int { lock.withLock { value } }
}
@main struct Harness {
    static func main() {
        for variant in 0..<6 {
            let counter = Count()
            let token = TableDrawToken { fatalError() }
            let first = token.revision
            precondition(!token.parkIfNeeded { fatalError() })
            token.markWake(first)
            if variant==0 { token.gpuFinished(first) }
            if variant==1 { token.startUpdate(); token.finishUpdate() }
            if variant<2 {
                precondition(!token.parkIfNeeded { fatalError() })
                continue
            }
            token.startUpdate()
            precondition(token.parkIfNeeded { counter.increment() })
            if variant==2 { token.gpuFinished(first); precondition(counter.count==0) }
            if variant==3 { token.retire(); precondition(counter.count==1 && !token.current) }
            if variant==4 {
                token.startUpdate()
                token.finishUpdate()
                precondition(counter.count==0)
            }
            token.finishUpdate()
            precondition(counter.count==1)
            if variant==5 {
                token.markWake(token.revision)
                token.gpuFinished(first)
                precondition(token.parkIfNeeded { counter.increment() })
                token.gpuFinished(token.revision)
                precondition(counter.count==2)
            }
            token.retire()
            precondition(counter.count==(variant==5 ? 2:1))
        }
        print("6/6 token orders passed")
    }
}
'''
src=folder/'gate.swift'
src.write_text(program)
binary=folder/'gate'
subprocess.run(['swiftc','-swift-version','6','-O','-parse-as-library',str(src),'-o',str(binary)],check=True)
result=subprocess.check_output([binary],text=True).strip()
print(result)
Path(__file__).with_suffix('.json').write_text(json.dumps({'program':hashlib.sha256(program.encode()).hexdigest(),'result':result},indent=1))
