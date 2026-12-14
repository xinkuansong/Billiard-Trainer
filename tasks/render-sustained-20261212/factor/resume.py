"""Resume unfinished poses only, with a longer pipeline warmup before captures."""
from lib9 import *
test=variants9()
s=once(program(test),'for k in variants {current=k;t.external=draw;_=try t.batch(12)}','''for _ in 0..<3 {
                for k in variants {current=k;t.external=draw;_=try t.batch(22)}
            }''')
time9(test,s,['low','high','rack','fp'],391213)
