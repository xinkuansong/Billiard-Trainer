"""Explain the new Z discrepancy from the existing W41 formula. No W43 calibration."""
from pathlib import Path
import json,sys,subprocess,hashlib
here=Path(__file__).resolve().parent
src=here.parent/'w41'
ev,work=map(Path,sys.argv[1:3])
assert ev.parent.name=='51a8528556194d7cb74ca7463326fddf'
motion=ev/'T1/motion.json'
assert hashlib.sha256(motion.read_bytes()).hexdigest()==json.loads((here/'stage/order.json').read_bytes())['sha']
prior=json.loads((src/'native/holdout.json').read_bytes())
assert prior['setbackBits']==1069432932
s=(src/'holdout.swift').read_text()
s=s[s.index('import Foundation'):s.index('let train=')]+s[s.index('func eye('):s.index('let counts=')]+f"let h=Float(bitPattern:{prior['setbackBits']})\n"+s[s.index('let ends='):]
s=s.replace('"training":train.count,"candidates":Array(range),"matched":counts,','"trainedOn":"W41 only",')
script=work/'frozenAxis.swift'
script.write_text(s)
binary=work/'frozenAxis'
subprocess.run(['xcrun','swiftc','-O',str(script),'-o',str(binary)],check=True)
with (here/'axis.json').open('wb') as out:
    subprocess.run([str(binary),str(motion)],stdout=out,check=True)
