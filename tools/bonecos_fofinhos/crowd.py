import numpy as np
from PIL import Image
U='/tmp/f5/cu/'
for n in['buiu','windust','juju','nynxy','remix','fainho']:
    v=np.fromfile(U+n+'.fv','f4').reshape(-1,3);b=np.fromfile(U+n+'.fb','i4').reshape(-1,4);w=np.fromfile(U+n+'.fw','f4').reshape(-1,4);u=np.fromfile(U+n+'.fu','f4').reshape(-1,2);f=np.fromfile(U+n+'.fi','i4').reshape(-1,3)
    t=np.asarray(Image.open(U+n+'.png')).astype('f4');c=t[(u[:,1]*t.shape[0]).astype(int).clip(0,t.shape[0]-1),(u[:,0]*t.shape[1]).astype(int).clip(0,t.shape[1]-1)]
    W=np.zeros((len(v),20),'f4');[np.add.at(W,(np.arange(len(v)),b[:,k]),w[:,k]) for k in range(4)]
    arm=W[:,[7,8,9]].sum(1)-W[:,[11,12,13]].sum(1)
    cell=np.where(v[:,1]>.78,.030,.034)
    k=np.c_[np.floor(v/cell[:,None]).astype(int),np.round(arm).astype(int),(v[:,1]>.78).astype(int)]
    _,inv=np.unique(k,axis=0,return_inverse=True);inv=inv.ravel();m=inv.max()+1;cnt=np.bincount(inv)[:,None]
    av=lambda a:np.stack([np.bincount(inv,a[:,i],m) for i in range(a.shape[1])],1)/cnt
    V=av(v);C=av(c);WW=av(W);F=inv[f];F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])];_,ui=np.unique(np.sort(F,1),axis=0,return_index=True);F=F[ui];F=F[V[F][:,:,1].max(1)>.30]
    us,F=np.unique(F,return_inverse=True);F=F.reshape(-1,3);V=V[us];C=C[us];WW=WW[us]
    N=np.zeros_like(V);fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);[np.add.at(N,F[:,i],fn) for i in range(3)]
    # godot: normal para fora com a ordem do arquivo original
    ref=np.fromfile(U+n+'.fn','f4').reshape(-1,3);R=av(ref)[us];s=np.sign((N*R).sum(1,keepdims=True));N=N*np.where(s==0,1,s);N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9
    bb=np.argsort(-WW,1)[:,:4].astype('i4');ww=np.take_along_axis(WW,bb,1);ww/=ww.sum(1,keepdims=True)
    for e,a in(('v',V),('n',N),('w',ww),('c',C/255)):a.astype('f4').tofile(f'/tmp/f5/crowd/{n}.{e}')
    bb.tofile(f'/tmp/f5/crowd/{n}.b');F.astype('i4').tofile(f'/tmp/f5/crowd/{n}.i');print(n,len(V),len(F))
