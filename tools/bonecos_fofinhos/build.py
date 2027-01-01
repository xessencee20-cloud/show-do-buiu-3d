import cv2,numpy as np,sys,os
from scipy import ndimage as nd
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import cg,splu
from skimage.measure import marching_cubes
import seg
H,W=1152,864
def poly(p):
    m=np.zeros((H,W),np.uint8);cv2.fillPoly(m,[np.array(p,np.int32)],1);return m.astype(bool)
def mir(p,cx=432):return [(2*cx-x,y) for x,y in p]
P=dict(
 essency=dict(chin=(432,510,.0032),hw=116,ftop=1000),
 buiu=dict(chin=(430,580,.0031),hw=113,foot=[(318,992),(330,989),(355,992),(370,1004),(390,998),(398,1012),(399,1045),(401,1068),(397,1074),(366,1082),(362,1092),(345,1097),(310,1097),(285,1092),(273,1084),(276,1070),(285,1052),(300,1035),(310,1010)],ftop=990,socks=[(320,960),(396,960),(396,1010),(320,1010)]),
 juju=dict(chin=(428,510,.0037),hw=105,foot=[(338,1018),(398,1022),(403,1040),(403,1072),(390,1082),(384,1094),(360,1099),(330,1097),(312,1092),(309,1076),(318,1060),(330,1040)],ftop=1018),
 nynxy=dict(chin=(432,445,.0033),hw=88,foot=[(327,990),(394,990),(392,1030),(392,1092),(376,1095),(374,1110),(350,1116),(318,1114),(302,1106),(302,1090),(312,1070),(326,1045)],ftop=990),
 remix=dict(chin=(432,510,.0032),hw=116,foot=[(312,1000),(325,994),(355,1000),(366,1008),(385,1008),(387,1030),(397,1075),(396,1086),(362,1096),(360,1108),(340,1115),(290,1113),(262,1106),(258,1095),(262,1078),(280,1055),(298,1030),(304,1010)],ftop=1000),
 windust=dict(chin=(427,580,.0026),hw=120,foot=[(322,1020),(394,1026),(397,1045),(396,1070),(376,1077),(370,1090),(345,1099),(315,1101),(292,1095),(287,1080),(300,1058),(315,1038)],ftop=1024),
 fainho=dict(chin=(433,588,.0036),hw=112,foot=[(320,993),(352,993),(365,1008),(392,1006),(396,1020),(396,1082),(372,1094),(360,1105),(340,1117),(305,1118),(276,1110),(273,1095),(280,1075),(300,1050),(311,1020)],ftop=996),
)
yy,xx=np.mgrid[0:H,0:W]
def masks(n):
    im,M=seg.seg(n) if n in seg.F else (cv2.imread('/tmp/f5/essency.png'),np.load('m_essency.npy'))
    M=M.astype(bool);c=P[n]
    if n in seg.F:
        top=c['ftop']
        M[(yy>top+12)]=False
        if n=='juju':M[yy>1016]=False
        F=poly(c['foot'])|poly(mir(c['foot']))
        M|=F
        if 'socks' in c:M|=poly(c['socks'])|poly(mir(c['socks']))
        if n=='remix':
            M[(yy>990)&~F]=False
            M|=poly([(300,520),(360,505),(505,500),(560,522),(585,545),(634,610),(566,662),(551,645),(553,690),(563,740),(562,778),(520,794),(432,797),(340,792),(301,782),(303,740),(310,690),(315,640),(302,530)])
            M0=seg_arm(im);M|=M0
    else:F=None
    return im,M,F
def seg_arm(im):
    h=cv2.cvtColor(im,cv2.COLOR_BGR2HSV);s=(h[...,1]>70)&poly([(560,600),(640,590),(760,760),(760,830),(660,830),(570,660)])
    s=nd.binary_fill_holes(nd.binary_closing(s,iterations=5));l,k=nd.label(s);return l==1+np.argmax(nd.sum(s,l,range(1,k+1))) if k else s
def poisson(m,c=2.,s=2):
    """resolve lap u=-c com u=0 fora; devolve u na resolucao cheia, negativo por fora"""
    ms=cv2.resize(m.astype(np.uint8),(W//s,H//s),interpolation=cv2.INTER_AREA)>0 if s>1 else m
    ms=cv2.resize(m.astype(np.float32),(W//s,H//s),interpolation=cv2.INTER_AREA)>.5
    idx=-np.ones(ms.shape,int);N=ms.sum();idx[ms]=np.arange(N);r,q=np.nonzero(ms);R=[np.arange(N)];C=[np.arange(N)];V=[np.full(N,4.)]
    for dy,dx in((0,1),(0,-1),(1,0),(-1,0)):
        j=idx[np.clip(r+dy,0,ms.shape[0]-1),np.clip(q+dx,0,ms.shape[1]-1)];o=j>=0;R.append(np.nonzero(o)[0]);C.append(j[o]);V.append(np.full(o.sum(),-1.))
    A=coo_matrix((np.concatenate(V),(np.concatenate(R),np.concatenate(C)))).tocsc()
    u=np.zeros(ms.shape);u[ms]=splu(A).solve(np.full(N,c*s*s))
    u=cv2.resize(u,(W,H),interpolation=cv2.INTER_LINEAR);u[~m]=0
    d,i=nd.distance_transform_edt(~m,return_indices=True);din=nd.distance_transform_edt(m)
    sl=nd.maximum_filter(np.where((din>2)&(din<5),u/np.maximum(din,1),0),9)
    u=np.where(m,u,-d*np.maximum(sl[i[0],i[1]],6));return u
def g(x0,y0,sx,sy):return np.exp(-((xx-x0)/sx)**2-((yy-y0)/sy)**2)
ST=6
def sm(a):return cv2.resize(a.astype(np.float32),(W//ST,H//ST),interpolation=cv2.INTER_AREA)
ZS=np.arange(-264,265,ST).astype(np.float32)
def nrm(f):
    gx=np.gradient(f);m=np.sqrt(sum(a*a for a in gx))/ST;return f/(m+1e-7+.02*np.median(m))
def red(f):
    o=f>0;d=(nd.distance_transform_edt(o)-nd.distance_transform_edt(~o))*ST;d=d-np.sign(d)*ST*.5
    d=nd.gaussian_filter(d,1.);return np.where(np.abs(d)<ST*1.2,np.clip(f,-ST*1.2,ST*1.2),d).astype(np.float32)
def sunion(a,b,k):
    a=red(a);b=red(b)
    h=np.clip(.5+.5*(a-b)/k,0,1);o=a*h+b*(1-h)+k*h*(1-h);return nd.gaussian_filter(o,1.1)*(1-(np.abs(a-b)>k))+o*(np.abs(a-b)>k)
def headvol(m,D,zc,ex=.42,df=None,db=None):
    u=poisson(m,3.);um=u.max();v=np.where(u>0,(np.maximum(u,0)/um)**(ex*2),u/um*2);v=sm(v)
    # implicito: v - (z/D)^2, com relevo deslocando frente/tras
    Z=ZS[None,None,:]-zc
    d=np.zeros(v.shape,np.float32) if df is None else sm(df);b=np.zeros(v.shape,np.float32) if db is None else sm(db)
    Dz=np.where(Z>0,D+d[...,None],D+b[...,None])
    f=v[...,None]-(Z/Dz)**2;return nrm(f)
def bodyvol(m,R,zc=0.,p=3.,df=None,c=2.):
    u=sm(poisson(m,c));Rm=R if np.isscalar(R) else sm(R)[...,None]
    Z=ZS[None,None,:]-(zc if np.isscalar(zc) else sm(zc)[...,None])
    if df is not None:Z=Z-np.where(Z>0,sm(df)[...,None]*np.clip(Z/40,0,1),0)
    a=np.minimum(np.abs(Z)/Rm,.9995);r=np.abs(Z)/(1-a**p)**(1/p)
    r=np.where(np.abs(Z)/Rm>.9995,1e3+np.abs(Z)*20,r)
    f=np.sign(u)[...,None]*np.sqrt(np.abs(u))[...,None]*1.
    f=u[...,None]-r*r;return nrm(f)
def ell(cx,cy,cz,a,b,c_):
    X=(xx[ST//2::ST,ST//2::ST]-cx)/a;Y=(yy[ST//2::ST,ST//2::ST]-cy)/b;Z=(ZS-cz)/c_
    return nrm((1-X[...,None]**2-Y[...,None]**2-Z[None,None,:]**2).astype(np.float32))

def carve(v,m,e=2.):
    m=m.astype(bool);d=sm(nd.distance_transform_edt(m)-nd.distance_transform_edt(~m))+e
    return np.minimum(v,d[...,None].astype(np.float32))
