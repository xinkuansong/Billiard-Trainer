from h11 import *
from changes import fused_contact,penumbra
R=shared_mask(J)
trial('mixed',dict(W=parent,L=parent,J=J,R=R,A=parent,F=fused_contact(J),S=penumbra(R),H=homogeneous(R)),
      firstLow=False,selector='reduced.swift',seed=1102)
