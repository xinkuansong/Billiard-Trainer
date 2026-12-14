from base12 import *
def check(s):
    assert 'let cut=q+' in s
    return once(s,'route(camera[1],balls,false)','route(camera[1],balls,true)')
play('sight',dict(W=parent,L=parent,R=R,A=parent,P=parent),1205,patch=check,compare=True)
