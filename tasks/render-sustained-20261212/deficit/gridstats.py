from grid import *
import itertools
job='731789017fd34364afa47e37beb684e3'
def stats():
    src=(old/'report.py').read_text()
    src=src[src.index('def read(p):'):src.index("if __name__")]
    src=once(src,"(here/(route+'.json'))","(here/('grid-'+route+'.json'))")
    exec(src,globals())
    for route in ('W30','B3'):
        analyze(job,route)
        result=json.loads(sealed(route+'.json',job))['hashes']
        prev=json.loads(sealed(route+'.json',table))['hashes']
        current=json.loads(sealed(route+'.json','7bb3c34a99c247f7b2068f71cdbb4fa5'))['hashes']
        for label,ref,k in [('old G',prev,'G'),('H control',current,'W'),('P',result,'P'),('F',result,'F')]:
            print(label,{tag:sum(result[tag+str(i)]==ref[k+str(i)] for i in range(24)) for tag in 'WPFM'})
if __name__=='__main__':stats()
