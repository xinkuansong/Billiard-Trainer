from h11 import *
from changes import penumbra
R=shared_mask(J)
trial('turn',dict(W=parent,L=parent,R=R,A=parent,S=penumbra(R)),selector='reduced.swift',seed=1103)
