"""Threshold stress inputs selected by projected work before any timing."""
from inputs12 import *
if __name__=='__main__':
    a=segment('t10_b0',.24,list(range(8)))
    # Pick a near-camera group of four by distance at start of segment.
    row,b=segment('t0_b0',.30)
    order=np.argsort(np.linalg.norm(b[0,:,:2]-[-1.72,-.31],axis=1))
    c=segment('t0_b0',.30,sorted(order[:4].tolist()))
    write('window',a,c)
