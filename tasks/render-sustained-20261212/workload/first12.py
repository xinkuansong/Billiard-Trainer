from base12 import *
from candidates import anti,omit
play('entry',dict(W=parent,L=parent,R=R,A=parent,B=anti(parent),
    O=omit(parent,'!shadowPossible'),I=omit(parent,'shadowPossible'),Y=omit(parent,'field')),1201)
