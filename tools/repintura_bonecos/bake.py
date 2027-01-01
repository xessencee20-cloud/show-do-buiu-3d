import sys,paint
from lib import *
from scipy.ndimage import distance_transform_edt,map_coordinates
from scipy.spatial import cKDTree
U='/tmp/t/u/';S=2048
ARM=[7,8,9,11,12,13]
def rd(n,k,t,c):return np.fromfile(U+f'{n}.{k}'+('0' if (n,k)==('windust','v') else ''),t).reshape(-1,c)
def fixw(n,v,b,w,tr):
    from scipy.sparse import coo_matrix,diags
    _,inv=np.unique(np.round(v*4000).astype('i8'),axis=0,return_inverse=True);inv=inv.ravel();m=inv.max()+1
    W=np.zeros((len(v),20));r=np.arange(len(v))
    for k in range(4):np.add.at(W,(r,b[:,k]),w[:,k])
    ax=abs(v[:,0]);y=v[:,1];s_=(ax-.2)*.68-(y-.9)*.73
    arm=(ax>(.2 if n!='nynxy' else .21)+.5*np.clip(.7-y,0,1)*(1 if n!='nynxy' else 1.25))&(y<.94)&(s_>.08)&(y>.40)
    hair=np.zeros(len(v),bool)
    if n in('juju','nynxy'):hair=(y>.64)&(((v[:,2]<-.1)&(ax<.25))|(ax<.235))&(ax>.06)&~(arm&(s_>.13)&(v[:,2]>-.1)&(v[:,2]<.01)&(ax>.2))
    a=W[:,ARM].sum(1)
    for L,R in((1,[6,7,8,9]),(-1,[10,11,12,13])):
        sd=np.sign(v[:,0])==L;good=np.where(sd&(a>.995)&(s_>.08))[0];o=good[np.argsort(s_[good])]
        bad=np.where(sd&arm&(a<.97)&~hair)[0]
        j=np.clip(np.searchsorted(s_[o],s_[bad]),0,len(o)-1);W[bad]=W[o[j]]
    h=hair&(a>0);ex=W[np.ix_(h,ARM)].sum(1);t=W[h];t[:,ARM]=0;t[:,3]+=ex;W[h]=t
    G=np.zeros((m,20));np.add.at(G,inv,W);G/=np.bincount(inv)[:,None]
    e=inv[tr];e=np.concatenate([e[:,[0,1]],e[:,[1,2]],e[:,[2,0]]]);A=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(m,m)).tocsr();A.data[:]=1
    A=diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
    for _ in range(14 if len(v)>60000 else 6):G=.5*G+.5*(A@G)
    W=G[inv];b2=np.argsort(-W,1)[:,:4].astype('i4');w2=np.take_along_axis(W,b2,1).astype('f4');w2/=w2.sum(1,keepdims=True)
    return b2,w2
def bake(n):
    from scipy.spatial import cKDTree
    v=rd(n,'v','f4',3);nn=rd(n,'n','f4',3);uv=rd(n,'uv','f4',2);u2=rd(n,'uv2','f4',2);tr=rd(n,'i','i4',3)
    m0=load(n);kt=cKDTree(v[tr].mean(1));dd,_=kt.query(m0['v'][m0['i']].mean(1));ex=m0['i'][dd>1e-6].ravel();B0=len(v)   # faces descartadas pelo unwrap
    v=np.r_[v,m0['v'][ex]];nn=np.r_[nn,m0['n'][ex]];uv=np.r_[uv,m0['uv'][ex]];u2=np.r_[u2,np.zeros((len(ex),2),'f4')]
    tr=np.r_[tr,np.arange(B0,B0+len(ex)).reshape(-1,3).astype('i4')];print('  faces devolvidas',len(ex)//3)
    if n=='windust':
        ax=abs(v[:,0]);zt=np.interp(ax,[.04,.06,.08,.10,.12,.14,.16],[.18,.170,.163,.150,.132,.095,.055])
        g=(ax>.045)&(v[:,1]>1.13)&(v[:,1]<1.34)&(v[:,2]>zt);v[g,2]=zt[g]-.03;print('  oculos',g.sum());v.tofile(U+n+'.v')
    if n=='nynxy':
        e=v[tr];L=np.stack([np.linalg.norm(e[:,k]-e[:,(k+1)%3],axis=1) for k in range(3)],1).max(1);ar=np.linalg.norm(np.cross(e[:,1]-e[:,0],e[:,2]-e[:,0]),axis=1)
        fio=(L>.028)&(ar/L<.35*.0125)&(e[:,:,1].mean(1)>.62)&(abs(e[:,:,0]).max(1)>.2);tr=tr[~fio];print('  fios soltos',fio.sum())
    at=[v,nn,uv];br=None
    if n!='essency':
        b=np.r_[rd(n,'b','i4',4),m0['b'][ex]];w=np.r_[rd(n,'w','f4',4),m0['w'][ex]];b,w=fixw(n,v,b,w,tr);aa=(w*np.isin(b,ARM)).sum(1)[tr];br=(np.ptp(aa,1)>(.45 if n!='nynxy' else .2))&(v[tr][:,:,1].min(1)<.8);print('  pontes soltas',br.sum());tr=tr[~br]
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
    ok=~np.isnan(G[:,0]);g=G[ok];old=np.asarray(Image.open(D+n+'.png')).astype('f4')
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
