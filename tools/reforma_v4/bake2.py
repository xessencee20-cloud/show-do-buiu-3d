import sys;sys.path.insert(0,"/tmp/r2")
import paint2 as paint
from lib2 import *
import lib
from scipy.ndimage import distance_transform_edt,map_coordinates
from scipy.spatial import cKDTree
U='/tmp/r2/u/';S=2048
ARM=[7,8,9,11,12,13]
def rd(n,k,t,c):return np.fromfile(U+f'{n}.{k}',t).reshape(-1,c)
def fixw(n,v,b,w,tr):
    """pesos do esqueleto: separa braco de tronco pela axila e suaviza na malha"""
    from scipy.sparse import coo_matrix,diags
    _,inv=np.unique(np.round(v*4000).astype('i8'),axis=0,return_inverse=True);inv=inv.ravel();m=inv.max()+1
    W=np.zeros((len(v),20));r=np.arange(len(v))
    for k in range(4):np.add.at(W,(r,b[:,k]),w[:,k])
    ax=abs(v[:,0]);y=v[:,1];s_=(ax-.2)*.435-(y-1.40)*.9
    yA,xA={'buiu':(1.14,.2),'windust':(1.19,.2),'juju':(1.16,.185),'nynxy':(1.16,.205),'remix':(1.14,.212),'fainho':(1.16,.205)}[n]
    low=y<yA;arm=(ax>xA+np.clip(yA-y,0,1)*.45)&low&(y>.68)
    tor=low&~arm&(y>.8);a=W[:,ARM].sum(1)
    yb=[(0.56*1.0,0)];sp=np.array([.90,1.02,1.14,1.28]);T=np.zeros((len(v),20));t=np.clip(np.interp(y,sp,[0,1,2,3]),0,3);k0=np.minimum(t.astype(int),2);T[r,k0]=1-(t-k0);T[r,k0+1]+=t-k0
    fx=tor&(a>.001);W[fx]=T[fx]
    lo2=(y<=.8)&~arm&(a>1e-4);t2=W[lo2];t2[:,ARM]=0;z2=t2.sum(1)<.05;t2[z2,0]+=1;W[lo2]=t2/t2.sum(1,keepdims=True)
    up=(~low)&(y<1.47);fr=np.clip((ax-.125)/.10,0,1);fr=fr*fr*(3-2*fr)
    if n in('juju','nynxy'):
        hair=(ax<.2)&(y>1.05)&((v[:,2]<-.09)|(v[:,2]>.07));fr=np.where(hair,0,fr)
    for L,R in((1,[6,7,8,9]),(-1,[10,11,12,13])):
        sd=np.sign(v[:,0])==L;gd=sd&arm&(a>.99);q=np.clip((s_/.01).astype(int),0,90);tb=np.zeros((91,20));ok=np.zeros(91,bool)
        for z in np.unique(q[gd]):
            if z>=12:tb[z]=W[gd&(q==z)].mean(0);ok[z]=True
        z0=np.where(ok)[0][0];tb[:z0]=0;tb[:z0,R[1]]=1
        for z in range(z0,91):
            if not ok[z]:tb[z]=tb[z-1]
        k=sd&arm;W[k]=tb[q[k]]
        k=sd&up;sh=np.zeros((k.sum(),20));f=fr[k];sh[:]=T[k]*(1-f)[:,None];sh[:,R[1]]+=f*.8;sh[:,R[0]]+=f*.2
        nk=np.clip((y[k]-1.40)/.06,0,1)*(1-np.clip((ax[k]-.07)/.06,0,1));sh*=1-nk[:,None];sh[:,4]+=nk;W[k]=sh
    G=np.zeros((m,20));np.add.at(G,inv,W);G/=np.bincount(inv)[:,None]
    e=inv[tr];e=np.concatenate([e[:,[0,1]],e[:,[1,2]],e[:,[2,0]]]);A=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(m,m)).tocsr();A.data[:]=1
    A=diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
    for _ in range(50 if len(v)>60000 else 14):G=.5*G+.5*(A@G)
    W=G[inv];b2=np.argsort(-W,1)[:,:4].astype('i4');w2=np.take_along_axis(W,b2,1).astype('f4');w2/=w2.sum(1,keepdims=True)
    return b2,w2
def bake(n):
    from scipy.spatial import cKDTree
    v=rd(n,'v','f4',3);nn=rd(n,'n','f4',3);uv=rd(n,'uv','f4',2);u2=rd(n,'uv2','f4',2);tr=rd(n,'i','i4',3)
    m0=lib.load(n);kt=cKDTree(v[tr].mean(1));dd,_=kt.query(m0['v'][m0['i']].mean(1));ex=m0['i'][dd>1e-6].ravel();B0=len(v)   # faces descartadas pelo unwrap
    v=np.r_[v,m0['v'][ex]];nn=np.r_[nn,m0['n'][ex]];uv=np.r_[uv,m0['uv'][ex]];u2=np.r_[u2,np.zeros((len(ex),2),'f4')]
    tr=np.r_[tr,np.arange(B0,B0+len(ex)).reshape(-1,3).astype('i4')];print('  faces devolvidas',len(ex)//3)
    if n=='windust':
        ax=abs(v[:,0]);q=(ax/.01).astype(int);z=v[:,2];g=np.zeros(len(v),bool)
        for k in range(3,9):
            f=(q==k)&(v[:,1]>1.56)&(v[:,1]<1.66)&(z>.03)
            if f.sum()>20:
                t=np.percentile(z[f],45)+.006;h=f&(z>t)&(k>=3);v[h,2]=t-.02
    if n=='nynxy':
        e=v[tr];L=np.stack([np.linalg.norm(e[:,k]-e[:,(k+1)%3],axis=1) for k in range(3)],1).max(1);ar=np.linalg.norm(np.cross(e[:,1]-e[:,0],e[:,2]-e[:,0]),axis=1)
        fio=(L>.028)&(ar/L<.35*.0125)&(e[:,:,1].mean(1)>.9)&(abs(e[:,:,0]).max(1)>.19);tr=tr[~fio];print('  fios soltos',fio.sum())
    at=[v,nn,uv];br=None
    if n!='essency':
        b=np.r_[rd(n,'b','i4',4),m0['b'][ex]];w=np.r_[rd(n,'w','f4',4),m0['w'][ex]];b,w=fixw(n,v,b,w,tr);aa=(w*np.isin(b,ARM)).sum(1)[tr];br=(np.ptp(aa,1)>(.45 if n!='nynxy' else .2))&(v[tr][:,:,1].min(1)<1.05);print('  pontes soltas',br.sum());tr=tr[~br]
        at+=[(w*np.isin(b,ARM)).sum(1)[:,None],(w*np.isin(b,[14,15,16,17,18,19])).sum(1)[:,None]]
    A=np.concatenate(at,1);P=u2*S-.5
    # triangulos -> texels (vetorizado por tamanho de caixa)
    T=P[tr];lo=np.floor(T.min(1)).astype(int);hi=np.ceil(T.max(1)).astype(int);sz=(hi-lo+1).max(1)
    G=np.full((S*S,A.shape[1]),np.nan,'f4')
    for tol in (None,-.001):
     for q in np.unique(np.ceil(np.log2(sz))).astype(int):
        ix=np.where((np.ceil(np.log2(sz))==q)&(tr[:,0]<B0))[0];L=2**q;gy,gx=np.mgrid[:L,:L]
        for c in np.array_split(ix,max(1,len(ix)*L*L//4000000)):
            X=lo[c,0][:,None]+gx.ravel();Y=lo[c,1][:,None]+gy.ravel();a,b_,d=T[c,0],T[c,1],T[c,2]
            den=((b_[:,1]-d[:,1])*(a[:,0]-d[:,0])+(d[:,0]-b_[:,0])*(a[:,1]-d[:,1]));den=np.where(abs(den)<1e-9,1e-9,den)[:,None]
            l0=((b_[:,1]-d[:,1])[:,None]*(X-d[:,:1])+(d[:,0]-b_[:,0])[:,None]*(Y-d[:,1:]))/den
            l1=((d[:,1]-a[:,1])[:,None]*(X-d[:,:1])+(a[:,0]-d[:,0])[:,None]*(Y-d[:,1:]))/den;l2=1-l0-l1
            h=np.sqrt(np.maximum(abs(den),1e-6));e0=np.minimum(1.6*np.linalg.norm(b_-d,axis=1)[:,None]/abs(den),40) if tol is None else -tol
            e1=np.minimum(1.6*np.linalg.norm(a-d,axis=1)[:,None]/abs(den),40) if tol is None else -tol;e2=np.minimum(1.6*np.linalg.norm(a-b_,axis=1)[:,None]/abs(den),40) if tol is None else -tol
            k=(l0>-e0)&(l1>-e1)&(l2>-e2)&(X>=0)&(X<S)&(Y>=0)&(Y<S);r,_=np.where(k)
            l0=np.clip(l0,0,1);l1=np.clip(l1,0,1);l2=np.clip(l2,0,1);su=l0+l1+l2;l0=l0/su;l1=l1/su;l2=l2/su
            V=A[tr[c]][r];val=V[:,0]*l0[k][:,None]+V[:,1]*l1[k][:,None]+V[:,2]*l2[k][:,None]
            G[Y[k]*S+X[k]]=val
    ok=~np.isnan(G[:,0]);g=G[ok];old=np.asarray(Image.open(lib.D+n+'.png')).astype('f4')
    paint.CACHE.clear()
    if n=='essency':
        vv=v;hs=vv[:,1]/1.35>=.76;paint.EP=(float(np.median(vv[~hs,2])),float(np.median(vv[hs,2])),0,0)
    def colors(g):
        x=(g[:,6]%1)*1024-.5;y=g[:,7]*1024-.5
        c=np.stack([map_coordinates(old[...,i],[y,x],order=1,mode='nearest') for i in range(3)],1)
        N_=g[:,3:6]/np.maximum(np.linalg.norm(g[:,3:6],axis=1,keepdims=True),1e-6)
        paint.SRC=dict(v=g[:,:3],n=N_,c=c,b=None if n=='essency' else 1,arm=g[:,8] if n!='essency' else None,leg=g[:,9] if n!='essency' else None)
        p=getattr(paint,n)();al=p.p[:,3:];return c*(1-al)+p.p[:,:3]*al
    out=colors(g)
    im=np.zeros((S*S,3),'f4');im[ok]=out;im=im.reshape(S,S,3);o=ok.reshape(S,S)
    i=distance_transform_edt(~o,return_distances=False,return_indices=True);im=im[i[0],i[1]]
    # triangulos minusculos que cairam na cor vizinha: aponta para um texel da cor certa
    ctr=A[tr].mean(1);want=colors(ctr);uc=P[tr].mean(1).round().astype(int).clip(0,S-1);vx=P[tr].round().astype(int).clip(0,S-1)
    got=np.stack([im[uc[:,1],uc[:,0]]]+[im[vx[:,k,1],vx[:,k,0]] for k in range(3)],1)
    small=(hi-lo).max(1)[:len(T)]<=6
    bad=(small&(abs(got-want[:,None]).max(2).max(1)>28))|(tr[:,0]>=B0);gd=np.where(~bad)[0]
    K=cKDTree(np.c_[ctr[gd,:3]*400,want[gd]]);_,jj=K.query(np.c_[ctr[bad,:3]*400,want[bad]]);src=gd[jj];print('  emendas corrigidas',bad.sum())
    nb=bad.sum();base=len(v);bt=tr[bad].ravel();v=np.r_[v,v[bt]];nn=np.r_[nn,nn[bt]];u2=np.r_[u2,np.repeat(((uc[src]+.5)/S).astype('f4'),3,0)]
    tr=tr.copy();tr[bad]=np.arange(base,base+nb*3).reshape(-1,3)
    if n!='essency':
        b=np.r_[b,b[bt]];w=np.r_[w,w[bt]];b.astype('i4').tofile(U+n+'.fb');w.astype('f4').tofile(U+n+'.fw')
    for k,a_ in(('fv',v),('fn',nn),('fu',u2)):a_.astype('f4').tofile(U+n+'.'+k)
    tr.astype('i4').tofile(U+n+'.fi')
    Image.fromarray(im.clip(0,255).round().astype('u1')).save(U+n+'.png');print(n,'cobertura',o.mean().round(2))
for n in sys.argv[1:] or N:bake(n)
