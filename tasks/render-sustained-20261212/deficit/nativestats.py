"""Use the same frame-level analysis as the preceding batch, against the previous G."""
from native16 import *
import itertools
exec((old/'report.py').read_text().split('def read(p):')[1].split('if __name__')[0].join(['def read(p):','']))
if __name__=='__main__':
    for route in ('W30','B3'):
        analyze('7bb3c34a99c247f7b2068f71cdbb4fa5',route)
        rec=read(here/(route+'.json'))
        last=json.loads(sealed(route+'.json',table))
        print('matching W',sum(h==last['hashes']['G'+str(i)]for i,h in enumerate(rec['reference'])))
