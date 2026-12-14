"""Hold both cameras fixed and exchange the two ball trajectories."""
from pathlib import Path
from special import isolate
body=Path(__file__).with_name('motion.py').read_text()
body=body.replace("X=separate(parent),Q=v['Q'],L=parent","C=isolate(parent,fastColumns(v['M'])),L=parent")
body=body.replace('MPXQL','MPCL').replace("src=src.replace('count==12'",'''src=src.replace('frame<12 ? "rail":"moving"', 'frame<12 ? "moving":"rail"')
src=src.replace('count==12' ''')
exec(body)
