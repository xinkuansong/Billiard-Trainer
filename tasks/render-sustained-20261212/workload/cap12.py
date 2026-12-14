"""Measure only missing capped arm and W,L,R controls. Record actual decisions."""
from base12 import *
def cap(s):
    return once(s,'route(camera[1],balls,false)','route(camera[1],balls,true)')
play('window',dict(W=parent,L=parent,R=R,P=parent),1204,patch=cap,compare=True)
