from pathlib import Path
s=Path(__file__).with_name('probe.py').read_text()
s=s.replace("245f9574011f4135bcb7f4ea96fc4b7d","6fc2c3045fef49b0b7836a89e08e16dc")
s=s.replace('names=list("TUVK")','''names=list("CDEF")
(ev/'cubic.metal').write_text(frozen('cubic.metal'))
shutil.copyfile(here/'probe3.py',ev/'probe3.py')''')
s=s.replace('["W", "P2", "T", "U", "V", "J", "K", "L"]','["W", "P2", "U", "V", "C", "E", "D", "F"]')
exec(s)
