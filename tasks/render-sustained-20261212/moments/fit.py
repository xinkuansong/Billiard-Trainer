from check import *
# Coefficients for S times view denominator, in (nx,nz,rough-.8).
def transformed(c):
    d=c.copy()
    g=4*.8**3;h=6*.8**2
    d[:,3]=g*(c[:,3]+c[:,0]/R)
    d[:,6]=g*g*(c[:,6]+c[:,3]/R)+h*(c[:,3]+c[:,0]/R)
    d[:,9:11]=g*(c[:,9:11]+c[:,[2,1]]/R)
    return d
def pred(x,c):
    p,n,v,r=np.split(x,[3,6,9],axis=1)
    c=transformed(c)
    A=r[:,0]**4; nv=dot(n,v)[:,0]
    f=c[:,0]*R/(nv+np.sqrt(A+(1-A)*nv**2))
    z=np.c_[n[:,0],n[:,2],r[:,0]-.8]
    b=dot(z,c[:,1:4])[:,0]/c[:,0]
    q=(dot(z*z,c[:,4:7])[:,0]+dot(z*z[:,[1,2,0]],c[:,8:])[:,0]+c[:,7]*(n[:,1]-1))/c[:,0]
    return np.array([f*(1+b+q),f/(1-.5*b+.375*b*b-.5*q)**2,f*(1+b+q+b*q-b**3/3)])
if __name__=='__main__':
    for ny,dr,vy in [(.995,.025,.25),(.99,.04,.05),(.997,.025,.06)]:
        z=randomSet(417134,16384,ny,dr,vy)
        for lamp in [L8,L]:
            c=np.vstack([coeff(k[:,:3],k[:,6:9],lamp) for k in np.array_split(z,16)])
            err=abs(np.vstack([evaluate(z,c)[1:],pred(z,c)])-truth(z,lamp))
            print(ny,len(lamp),[(round(e.max()*1e6),int((e>.0001).sum())) for e in err])
