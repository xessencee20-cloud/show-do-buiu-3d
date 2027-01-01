import numpy as np
from PIL import Image,ImageDraw
D='/tmp/t/d/'
N=["buiu","windust","essency","juju","nynxy","remix","fainho"]
def load(n):
    v=np.fromfile(D+n+'.v','f4').reshape(-1,3);nn=np.fromfile(D+n+'.n','f4').reshape(-1,3);uv=np.fromfile(D+n+'.uv','f4').reshape(-1,2)
    i=np.fromfile(D+n+'.i','i4').reshape(-1,3)
    b=w=None
    if n!='essency':
        b=np.fromfile(D+n+'.b','i4').reshape(len(v),-1);w=np.fromfile(D+n+'.w','f4').reshape(len(v),-1)
    t=np.asarray(Image.open(D+n+'.png')).astype('f4')
    x=(uv[:,0]%1)*1024-.5;y=uv[:,1]*1024-.5
    c=t[np.clip(y.round().astype(int),0,1023),np.clip(x.round().astype(int),0,1023)]
    return dict(v=v,n=nn,uv=uv,i=i,b=b,w=w,t=t,c=c)
def splat(m,c,view,S=430,flat=False):
    """raster triangulos por amostragem"""
    v=m['v'];tr=m['i'];A=v[tr];C=c[tr]
    ax={'f':(0,2,1),'b':(0,2,-1),'l':(2,0,1),'r':(2,0,-1)}[view]
    sx={'f':1,'b':-1,'l':-1,'r':1}[view]
    W=int(1.16*S);H=int(1.6*S);z=np.full(W*H,-9.,'f4');im=np.full((W*H,3),90.,'f4')
    nn=m['n'][tr].mean(1);l=.62+.38*np.clip(nn@np.array([.3*sx if view in'fb' else .3,.6,.7*ax[2] if view in'fb' else 0]),0,1)
    for a,b_ in [(1/3,1/3),(.05,.05),(.9,.05),(.05,.9),(.5,.5),(.5,0),(0,.5),(.25,.25),(.5,.25),(.25,.5)]:
        g=1-a-b_
        P=A[:,0]*a+A[:,1]*b_+A[:,2]*g;K=(C[:,0]*a+C[:,1]*b_+C[:,2]*g)*l[:,None]
        px=(W/2+sx*P[:,ax[0]]*S).astype(int).clip(0,W-1);py=(H-8-P[:,1]*S).astype(int).clip(0,H-1);d=P[:,ax[1]]*ax[2]
        k=py*W+px;o=np.argsort(d);k=k[o];dd=d[o];kk=K[o]
        last=np.zeros(W*H,'i8')-1;last[k]=np.arange(len(k));q=last>=0;e=last[q];q=np.where(q)[0];s=dd[e]>z[q]
        z[q[s]]=dd[e[s]];im[q[s]]=kk[e[s]]
    I=Image.fromarray(im.reshape(H,W,3).clip(0,255).astype('u1'));d=ImageDraw.Draw(I)
    if not flat:
        for t in np.arange(0,1.6,.1):
            yy=H-8-t*S;d.line([(0,yy),(12,yy)],fill=(255,255,0));d.text((14,yy-6),f'{t:.1f}',fill=(255,255,0))
        for t in np.arange(-.5,.6,.1):
            xx=W/2+sx*t*S;d.line([(xx,H-8),(xx,H)],fill=(0,255,255))
    return I
def sheet(items,path,cols):
    w,h=items[0].size;r=-(-len(items)//cols);W=Image.new('RGB',(w*cols,h*r))
    for k,i in enumerate(items):W.paste(i,(k%cols*w,k//cols*h))
    W.save(path)
