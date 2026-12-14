"""Use the same archived marker code on the two additional adversarial segments only."""
from pathlib import Path
s=Path(__file__).with_name('observe12.py').read_text()
assert s.count("('entry','rolling','window')")==1
exec(s.replace("('entry','rolling','window')","('sight',)"))
