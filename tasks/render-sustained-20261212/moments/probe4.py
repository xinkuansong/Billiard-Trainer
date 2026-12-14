from pathlib import Path
s=Path(__file__).with_name('probe.py').read_text()
s=s.replace("245f9574011f4135bcb7f4ea96fc4b7d","026564ab13a3470284f1bed37582da1a")
s=s.replace('names=list("TUVK")','''names=list("GIJK")
(ev/'cubic.metal').write_text(frozen('cubic.metal'))
(ev/'fourth.metal').write_text(frozen('fourth.metal'))
shutil.copyfile(here/'probe4.py',ev/'probe4.py')''')
s=s.replace('["W", "P2", "T", "U", "V", "J", "K", "L"]','["W", "P2", "C", "F", "G", "I", "J", "K"]')
exec(s)
