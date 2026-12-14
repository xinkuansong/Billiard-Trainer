import subprocess,sys,pathlib
from patch import change,load
home=pathlib.Path(sys.argv[1])
previous=home.parent/'performance-daily-wave48-20261213/final-inputs/CuePhys/Core/Scene/AngleSceneView.swift'
t=change(previous.read_text())
part=t[t.index('final class IdleSignal48:'):t.index('class Host38:UIView')]
out=home/'gate.swift'
out.write_text('import Foundation\nimport SceneKit\n'+part+load('GateChecks'))
subprocess.run(['xcrun','swiftc','-O','-parse-as-library',out,'-o',home/'gate'],check=True)
subprocess.run([home/'gate'],check=True)
