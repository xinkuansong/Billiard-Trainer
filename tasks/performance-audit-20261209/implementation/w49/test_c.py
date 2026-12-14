import subprocess,sys,pathlib
from burst import burst,load
home=pathlib.Path(sys.argv[1])
previous=home.parent/'performance-daily-wave48-20261213/final-inputs/CuePhys/Core/Scene/AngleSceneView.swift'
t=burst(previous.read_text())
part=t[t.index('final class IdleSignal48:'):t.index('class Host38:UIView')]
out=home/'short/raw.swift'
out.write_text('import Foundation\nimport SceneKit\n'+part+load('RawChecks'))
subprocess.run(['xcrun','swiftc','-O','-parse-as-library',out,'-o',out.with_suffix('')],check=True)
subprocess.run([out.with_suffix('')],check=True)
