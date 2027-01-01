from build import *
C=dict(
 buiu=dict(D=168,nose=(430,455),neck=40,rep=[[(330,560),(530,560),(500,612),(430,625),(360,610)]],eyes=[(345,410,52,50),(517,410,52,50)],mouth=(430,505,60,16)),
 juju=dict(D=172,nose=(428,422),neck=34,hair=1,rep=[[(355,500),(500,500),(470,585),(428,600),(385,585)]],eyes=[(365,370,62,48),(510,370,62,48)],mouth=(428,460,48,16),
   tor=[(330,570),(375,528),(482,528),(530,570),(540,660),(540,760),(325,760),(322,660)],hend=690),
 nynxy=dict(D=172,nose=(432,355),neck=33,hair=1,rep=[[(375,440),(490,440),(488,520),(445,545),(445,665),(418,665),(418,545),(375,520)]],eyes=[(363,308,60,44),(500,308,60,44)],mouth=(432,397,48,16),
   tor=[(345,505),(375,470),(488,470),(520,505),(520,660),(342,660)],hend=640),
 remix=dict(D=162,nose=(432,398),neck=45,rep=[[(345,495),(522,495),(505,560),(470,600),(400,600),(360,560)]],eyes=[(352,358,52,40),(512,358,52,40)],mouth=(432,446,62,18)),
 windust=dict(D=174,nose=(430,447),neck=40,rep=[[(330,570),(530,570),(500,640),(470,700),(465,840),(400,840),(400,700),(350,640)],[(470,645),(524,645),(524,690),(470,690)],[(325,755),(400,755),(400,790),(325,790)],[(480,755),(545,755),(545,790),(480,790)]],eyes=[(350,390,44,46),(520,390,44,46)],mouth=(430,497,58,12)),
 fainho=dict(D=160,nose=(433,498),neck=38,rep=[[(335,560),(530,560),(535,822),(333,822)]],eyes=[(357,457,48,42),(508,457,48,42)],mouth=(433,538,50,14)),
 essency=dict(D=164,nose=(432,398),neck=42,rep=[[(345,495),(522,495),(505,560),(470,600),(400,600),(360,560)]],eyes=[(352,358,44,40),(512,358,44,40)],mouth=(432,446,62,18)),
)
SWATCH=[(30,26,26),(58,52,50),(150,60,225),(150,146,144),(20,18,18),(60,190,255)]
X0,X1,Y0,Y1=112,752,40,1124;UP=1.5
def skin(im):
    l=cv2.cvtColor(cv2.GaussianBlur(im,(3,3),0),cv2.COLOR_BGR2LAB).astype(int)
    return (l[...,0]>118)&(l[...,1]>131)&(l[...,2]>133)&(l[...,1]<165)
def nearest(im,ok,blur=0):
    d,i=nd.distance_transform_edt(~ok,return_indices=True);o=im[i[0],i[1]]
    if blur:
        b=cv2.GaussianBlur(o,(0,0),blur);a=np.clip(d/6,0,1)[...,None];o=(o*(1-a)+b*a).astype(np.uint8)
    return o
def rowfill(im,hole,ok):
    """preenche 'hole' linha a linha com as cores dos dois lados"""
    o=im.astype(np.float32).copy()
    for y in np.nonzero(hole.any(1))[0]:
        h=hole[y];lb,k=nd.label(h)
        for j in range(1,k+1):
            q=np.nonzero(lb==j)[0];a,b=q[0]-1,q[-1]+1;L=[im[y,t] for t in range(a-7,a) if ok[y,t]];R=[im[y,t] for t in range(b+1,b+8) if ok[y,t]]
            if not L and not R:continue
            l=np.mean(L or R,0);r=np.mean(R or L,0);t=((q-a)/(b-a))[:,None];o[y,q]=l*(1-t)+r*t
    b=cv2.GaussianBlur(o,(0,0),2.2);rng=np.random.default_rng(1);gr=cv2.GaussianBlur(rng.normal(0,5,im.shape[:2]).astype(np.float32),(0,0),.8)[...,None]
    return np.where(hole[...,None],np.clip(b+gr,0,255),o).astype(np.uint8)
def hairfill(im,hd,face,n,yb,xr=None,mirror=False):
    o=im.copy().astype(np.float32);fy=np.where(face.any(0),face.argmax(0),0);tp=np.where(hd.any(0),hd.argmax(0),0)
    cols=np.nonzero(face.any(0))[0];lo,hi=cols[0],cols[-1];fs=nd.gaussian_filter1d(fy[lo:hi+1].astype(float),5)
    fs=nd.minimum_filter1d(fs,9)
    if mirror:fs[:]=np.percentile(fs,12)
    for x in range(lo,hi+1):
        y0=tp[x]+4;y1=max(fs[x-lo]-9,y0+14);ye=yb(x);q=np.arange(int(y0),int(ye))
        if mirror:
            L=(y1-y0);t=(q-y0)%(2*L);s=y0+np.where(t<L,t,2*L-t)
        else:s=y0+(y1-y0)*((q-y0)/(ye-y0))**1.15
        s0=np.floor(s).astype(int);f=(s-s0)[:,None];c=im[s0,x]*(1-f)+im[s0+1,x]*f
        o[q,x]=c
    return np.clip(o,0,255).astype(np.uint8)
def make(n):
    im,M,F=masks(n);c=C[n];p=P[n];cx,cy,a=p['chin'];chin=cy-a*(xx-cx)**2
    long='hair' in c;lab=cv2.cvtColor(im,cv2.COLOR_BGR2LAB).astype(int);hsv=cv2.cvtColor(im,cv2.COLOR_BGR2HSV).astype(int)
    above=yy<chin;sk=skin(im)
    hl=c.get('hend',0)-12-48*((xx-cx)/190.)**2+5*np.sin(xx/9.)
    vols=[]
    if long:
        hr=(hsv[...,1]>128)&((hsv[...,0]<16)|(hsv[...,0]>174))&(hsv[...,2]>45) if n=='nynxy' else (lab[...,0]<92)&(lab[...,2]>122)
        ov=((xx-c['nose'][0])/(152. if n=='juju' else 133.))**2+((yy-(c['nose'][1]-62))/(158. if n=='juju' else 152.))**2<1
        hr&=M&(yy<c['hend'])&~(ov&(yy>c['eyes'][0][1]-85));hr=nd.binary_closing(nd.binary_opening(hr,iterations=1),iterations=3)
        l,k=nd.label(hr);sz=nd.sum(hr,l,range(1,k+1));hr=np.isin(l,1+np.nonzero(sz>4000)[0])
        E=((xx-cx)/192.)**2+((yy-(cy-178))/190.)**2<1
        hd=M&E&(above|hr);isH=(M&above&(yy<cy))&((np.abs(xx-cx)<200)|hr)|hr
        isH&=~(sk&(yy>chin))
        # costas do cabelo: preenche entre as mechas
        hb=np.zeros_like(M);ys=np.nonzero(hr.any(1))[0]
        for y in range(200,ys[-1]+1):
            q=np.nonzero(hr[y])[0]
            if len(q)>1:hb[y,q[0]:q[-1]+1]=1
        hb=nd.binary_opening(nd.binary_closing(hb,iterations=6),iterations=4)&(yy<hl)
        st=nd.binary_opening(hr&(yy>250)&(np.abs(xx-cx)>70),iterations=2)
    elif n=='fainho':
        hp=poly([(262,350),(257,318),(275,270),(300,215),(350,195),(400,184),(440,190),(487,182),(560,215),(592,275),(613,330),(606,375),(592,440),(585,520),(540,572),(433,600),(330,572),(285,520),(276,440),(262,375)])
        hd=M&above&hp;isH=M&above
    else:hd=M&above;isH=hd
    hd=nd.binary_fill_holes(hd)
    fc=sk&hd;fc&=np.abs(xx-cx)<(300 if long else 166);l,k=nd.label(nd.binary_opening(fc,iterations=2));z_=nd.sum(fc,l,range(1,k+1));fc=np.isin(l,1+np.nonzero(z_>(1e9 if 0 else (.5*z_.max() if long else 400)))[0]);fc=nd.binary_fill_holes(nd.binary_closing(fc,iterations=22)&hd)
    if long:fc|=ov&hd&(yy>c['eyes'][0][1]-60)
    nx,ny=c['nose'];soft=cv2.GaussianBlur((hd&~fc).astype(np.float32),(0,0),7)
    L=lab[...,0].astype(np.float32);hp_=np.clip(cv2.GaussianBlur(L,(0,0),2.5)-cv2.GaussianBlur(L,(0,0),14),-22,22)*(hd&~fc)
    df=15*soft+hp_*.35+21*g(nx,ny,24,19)+9*g(nx,ny+48,60,26)-3*(g(*c['eyes'][0][:2],46,40)+g(*c['eyes'][1][:2],46,40))
    if n in('windust','essency'):
        dk=(L<75)&hd&(np.abs(yy-c['eyes'][0][1])<72)&(yy>c['eyes'][0][1]-62);df+=10*cv2.GaussianBlur(dk.astype(np.float32),(0,0),3)
    db=12*soft
    if long:sk_=hd
    else:
        kk=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(151,151));sk_=cv2.morphologyEx(hd.astype(np.uint8),cv2.MORPH_OPEN,kk)>0
        sk_|=hd&(yy<c['eyes'][0][1]-90)
    v=headvol(sk_,c['D'],8.,df=df,db=db)
    if not long and n!='fainho':
        er=hd&(yy>c['eyes'][0][1]-90)&(np.abs(xx-cx)>110);v=sunion(v,bodyvol(er,24,zc=-6.),10)
    if long:
        v=sunion(v,bodyvol(hb,88,zc=-52-.06*(yy-400.)*(yy>400)),44);v=np.maximum(v,bodyvol(st,44,zc=18.))
    if n=='fainho':
        for s in(-1,1):
            X=(xx[ST//2::ST,ST//2::ST]-(433+s*181))/50.;Y=(yy[ST//2::ST,ST//2::ST]-452)/95.;Z=(ZS-0)/86.
            v=np.maximum(v,nrm((1-np.abs(X)[...,None]**3-(Y[...,None]**2+Z[None,None]**2)**1.5).astype(np.float32)))
        X=xx[ST//2::ST,ST//2::ST]-433.;Y=yy[ST//2::ST,ST//2::ST]-352.;r=np.sqrt((X/208)**2+(Y/194)**2);rd=(r-1)*200
        t=1-(rd/9)[...,None]**2-(ZS[None,None]/17)**2;t=np.where((Y<12)[...,None],t,-9);v=np.maximum(v,nrm(t.astype(np.float32)))
    car=hd.copy()
    if long:car|=hb|st
    if n!='fainho':v=carve(v,car)
    # corpo
    bd=M&~isH&(~above|(yy>cy))
    if F is not None or n=='essency':bd&=(yy<p['ftop']+22)
    if 'tor' in c:bd|=poly(c['tor'])
    bd|=poly([(cx-c['neck'],cy-50),(cx+c['neck'],cy-50),(cx+c['neck']+8,cy+40),(cx-c['neck']-8,cy+40)])
    bd=nd.binary_closing(bd,iterations=3);l,k=nd.label(bd);bd=l==1+np.argmax(nd.sum(bd,l,range(1,k+1)))
    w=bodyvol(bd,112,zc=-4.,df=10*g(432,740,95,70) if n not in('nynxy','juju') else 9*(g(385,600 if n=='juju' else 575,34,30)+g(478,600 if n=='juju' else 575,34,30)))
    if n=='fainho':w=sunion(w,ell(433,628,-62,92,40,42),16)
    FF=F if F is not None else np.load('/tmp/f5/f_essency.npy')
    t=np.clip((yy-p['ftop'])/62.,0,1);u=sm(poisson(FF,2.));sc=sm(1.05+.75*t)[...,None];zc=sm(2+34*t)[...,None]
    zz=(ZS[None,None]-zc)/sc;f=u[...,None]-zz**2;w=np.maximum(w,nrm(f.astype(np.float32)))
    w=carve(w,bd|FF,3.)
    out={}
    for nm,vol in(('head',v),('body',w)):
        vol=np.pad(vol,1,constant_values=-9.);vol=nd.gaussian_filter(vol,.35)
        V,f,N,_=marching_cubes(vol,0.,gradient_direction='ascent');V=(V-1)
        vb=nd.gaussian_filter(np.clip(vol,-14,14),2.2);sN=np.stack([nd.map_coordinates(x_,(V+1).T,order=1) for x_ in np.gradient(vb)],1);sN=-sN[:,[1,0,2]];sN/=np.linalg.norm(sN,axis=1,keepdims=True)+1e-9
        # relevo suave: metade do detalhe fino some e a luz nao cria degraus
        q=np.stack([V[:,1]*ST+(ST-1)/2,V[:,0]*ST+(ST-1)/2,V[:,2]*ST+ZS[0]],1)
        # tira pedacos soltos
        from scipy.sparse.csgraph import connected_components
        g_=coo_matrix((np.ones(len(f)*2),(np.r_[f[:,0],f[:,1]],np.r_[f[:,1],f[:,2]])),shape=(len(q),)*2);k,l=connected_components(g_,False)
        ct=np.bincount(l);keep=ct[l[f[:,0]]]>400;f=f[keep]
        vs=nd.gaussian_filter(np.clip(vol,-14,14),1.0);N=np.stack([nd.map_coordinates(x_,(V+1).T,order=1) for x_ in np.gradient(vs)],1)
        out[nm]=(q,f,np.stack([N[:,1],N[:,0],N[:,2]],1),sN)
    # ---- pintura
    core=nd.binary_erosion(M,iterations=5);core|=nd.binary_erosion(M,iterations=2)&~nd.binary_dilation(core,iterations=7);front=nearest(im,core)
    isHc=nd.binary_erosion(isH,iterations=4)&core
    hsrc=nearest(im,isHc)
    # tira acessorios do fone antes de preencher cabelo
    if n=='fainho':hsrc=np.where(nd.binary_dilation(hp,iterations=2)[...,None],nearest(im,nd.binary_erosion(hd&~poly([(250,300),(306,360),(306,560),(200,560)])&~poly([(612,300),(560,360),(560,560),(680,560)]),iterations=4)),front)
    fcd=nd.binary_dilation(fc,iterations=7)&nd.binary_dilation(hd,iterations=4)
    if long:
        gap=fcd|(hb&~nd.binary_erosion(hr,iterations=1)&(yy>200));yb=lambda x:c['hend']+10
        col=gap.any(0);ft=np.zeros_like(gap)
        for x in np.nonzero(fcd.any(0))[0]:ft[fcd[:,x].argmax():,x]=1
        bh=hairfill(hsrc,hd,ft,n,yb);al=cv2.GaussianBlur((gap|(hb&ft)).astype(np.float32),(0,0),5)[...,None];hback=(bh*al+hsrc*(1-al)).astype(np.uint8)
    else:
        ear=c['eyes'][0][1]+75;nape=lambda x:ear+42-((x-cx)/150.)**2*40
        ins=fcd&(np.abs(xx-cx)<(172 if n!='fainho' else 176));ins=(np.maximum.accumulate(ins,0))&nd.binary_dilation(hd,iterations=4)
        if n in('fainho','essency'):hsrc=np.where((hd&(yy<c['eyes'][0][1]-60))[...,None],nearest(hsrc,~nd.binary_dilation(skin(hsrc),iterations=4)),hsrc)
        bh=hairfill(hsrc,hd,ins,n,nape,mirror=n in('fainho','essency'))
        al=cv2.GaussianBlur(nd.binary_dilation(ins,iterations=3).astype(np.float32),(0,0),6)[...,None]
        md=np.median(im[nd.binary_erosion(hd&~fc&(yy<c['eyes'][0][1]-150),iterations=6)],0).mean();bh=bh*np.minimum(1,1.45*md/np.maximum(bh.mean(-1,keepdims=True),1))
        skc=np.median(im[fc&sk&(yy>ny-60)],0);by=(yy-(ear+34-((xx-cx)/150.)**2*40))/9.;by=1/(1+np.exp(-np.clip(by,-9,9)))
        sh=skc*(1-.16*np.clip((yy-ear-40)/80,0,1))[...,None];bb=bh*(1-by[...,None])+sh*by[...,None];hback=(bb*al+hsrc*(1-al)).astype(np.uint8)
    rg=np.random.default_rng(7);sx=sum(nd.gaussian_filter1d(rg.normal(0,1,W),w_)*np.sqrt(w_)*a_ for w_,a_ in((1.2,1.),(3,1.5),(9,2.3)))
    wv=(7*np.sin(yy/23.+xx/60.) if n=='nynxy' else 3*np.sin(yy/70.));fan=(xx-cx)*(1-.16*np.clip((yy-150)/500.,0,1))+cx+wv
    st_=sx[np.clip(fan,0,W-1).astype(int)];k_=dict(nynxy=.085,juju=.10,fainho=0).get(n,.05)
    reg=cv2.GaussianBlur(((gap|(hb&ft)) if long else ins&(by<.5)).astype(np.float32),(0,0),6)
    if long:
        mn=np.median(im[hr],0);env=(1.12-.35*np.clip((yy-120)/560.,0,1)+.18*np.exp(-((yy-210)/55.)**2))[...,None];hback=hback*(1-.7*reg[...,None])+mn*env*.7*reg[...,None]
    hback=np.clip(hback*(1+(st_*k_*reg)[...,None]),0,255).astype(np.uint8)
    bok=nd.binary_erosion(M&~isH&(yy>chin+3),iterations=3);bsrc=nearest(im,bok)
    hole=np.zeros_like(M)
    if n=='buiu':
        q_=poly([(432,590),(545,590),(545,760),(432,760)]);bsrc[q_]=bsrc[:,np.clip(864-np.arange(W),0,W-1)][q_]
    for q in c['rep']:hole|=poly(q)
    if long:
        nh=isH&(yy>cy)&(np.abs(xx-cx)<c_hw(n));hole|=nd.binary_dilation(nh,iterations=5)
    bback=rowfill(bsrc,hole,bok&~hole);
    nk=(yy<cy+18)&(np.abs(xx-cx)<c['neck']+22);skc=np.median(im[fc&sk&(yy>ny-60)],0)
    a_=cv2.GaussianBlur(((yy<cy+ (14 if n not in('windust','buiu','fainho') else -2))&(np.abs(xx-cx)<c['neck']+30)).astype(np.float32),(0,0),2.5)[...,None];bback=(bback*(1-a_)+skc*.86*a_).astype(np.uint8)
    # calcado atras: sem cadarco
    for s in(0,1):
        q=poly([(325,1005),(375,1005),(372,1062),(318,1062)] if s==0 else mir([(325,1005),(375,1005),(372,1062),(318,1062)]))&FF
        med=np.median(im[q],0) if q.any() else 0;al=cv2.GaussianBlur(q.astype(np.float32),(0,0),4)[...,None];bback=(bback*(1-al)+med*al).astype(np.uint8)
    # expressoes: olho fechado e boca aberta
    eye=front.copy();skm=np.zeros((H,W),np.uint8)
    for(ex,ey,rx,ry) in c['eyes']:cv2.ellipse(skm,(ex,ey),(rx,ry),0,0,360,255,-1)
    if n in('windust','essency'):
        gl=(L<80)&(hsv[...,2]<90);gm=nd.binary_dilation(gl&((skm==0)|(nd.distance_transform_edt(skm>0)<9)),iterations=2);skm[gm]=0
    s8=cv2.inpaint(front,skm,7,cv2.INPAINT_TELEA);low=cv2.GaussianBlur(s8,(0,0),7);a8=cv2.GaussianBlur((skm>0).astype(np.float32),(0,0),2)[...,None];a8*=(skm>0)[...,None]
    eye=(front*(1-a8)+low*a8).astype(np.uint8)
    for(ex,ey,rx,ry) in c['eyes']:
        big=cv2.resize(eye[ey-60:ey+60,ex-70:ex+70],None,fx=4,fy=4,interpolation=cv2.INTER_CUBIC);r=int(min(rx,46)*.82)
        cv2.ellipse(big,(280,int(4*62)),(r*4,int(ry*.42*4)),0,12,168,(28,26,38),22 if not long else 28,cv2.LINE_AA);eye[ey-60:ey+60,ex-70:ex+70]=cv2.resize(big,(140,120),interpolation=cv2.INTER_AREA)
    mo=front.copy();mx,my,mr,mh=c['mouth'];mk=np.zeros((H,W),np.uint8);cv2.ellipse(mk,(mx,my+1),(int(mr*.86),mh),0,0,360,255,-1)
    if n not in('buiu','windust'):mo=cv2.inpaint(mo,mk,5,cv2.INPAINT_TELEA)
    big=cv2.resize(mo[my-40:my+50,mx-70:mx+70],None,fx=4,fy=4,interpolation=cv2.INTER_CUBIC);ow,oh=int(mr*.52),17
    lay=big.copy();cv2.ellipse(lay,(280,4*42),(ow*4,oh*4),0,0,180,(38,22,70),-1,cv2.LINE_AA);cv2.ellipse(lay,(280,4*42),(ow*4,22),0,180,360,(38,22,70),-1,cv2.LINE_AA)
    mm=np.zeros(big.shape[:2],np.uint8);cv2.ellipse(mm,(280,4*42),(ow*4-10,oh*4-8),0,0,180,255,-1,cv2.LINE_AA);tg=np.zeros_like(mm);cv2.ellipse(tg,(280,4*59),(int(ow*2.5),34),0,0,360,255,-1,cv2.LINE_AA);tt=np.zeros_like(mm);cv2.rectangle(tt,(280-ow*3,4*39),(280+ow*3,4*46),255,-1)
    for m_,col in((tg,(105,95,215)),(tt,(238,240,245))):
        aa=(np.minimum(m_,np.maximum(mm,tt if m_ is tt else 0))/255.)[...,None];lay=(lay*(1-aa)+np.array(col)*aa).astype(np.uint8)
    mo[my-40:my+50,mx-70:mx+70]=cv2.resize(lay,(140,90),interpolation=cv2.INTER_AREA)
    up=lambda a_:cv2.resize(a_,None,fx=UP,fy=UP,interpolation=cv2.INTER_LANCZOS4)
    cr=lambda a_:up(a_[Y0:Y1,X0:X1]);tw,th=int((X1-X0)*UP),int((Y1-Y0)*UP)
    ex0,ex1=min(e[0]-e[2] for e in c['eyes'])-12,max(e[0]+e[2] for e in c['eyes'])+12;ey0,ey1=c['eyes'][0][1]-62,c['eyes'][0][1]+62
    AW,AH=tw*3+480,th;at=np.full((AH,AW,3),128,np.uint8);at[:,:tw]=cr(front);at[:,tw:2*tw]=cr(bback);at[:,2*tw:3*tw]=cr(hback)
    pe=up(eye[ey0:ey1,ex0:ex1]);at[10:10+pe.shape[0],3*tw+10:3*tw+10+pe.shape[1]]=pe
    pm=up(mo[my-40:my+50,mx-70:mx+70]);at[300:300+pm.shape[0],3*tw+10:3*tw+10+pm.shape[1]]=pm
    SW,SH,SY=460,th-430,420
    if long:
        gy,gx=np.mgrid[0:SH,0:SW];yy2=Y0+gy/SH*(700.-Y0);wv2=(9*np.sin(yy2/21.+gx/50.) if n=='nynxy' else 3*np.sin(yy2/60.))
        t2=sx[np.clip(gx*.9+wv2+60,0,W-1).astype(int)];mn=np.median(im[hr],0);en=1.1-.38*np.clip((yy2-120)/560.,0,1)+.14*np.exp(-((yy2-200)/50.)**2)
        at[SY:SY+SH,3*tw+10:3*tw+10+SW]=np.clip(mn*(en*(1+t2*(.10 if n=='nynxy' else .12)))[...,None],0,255)
    else:
        for i,co in enumerate(SWATCH):at[SY+i*60:SY+i*60+60,3*tw+10:3*tw+110]=co
    R=lambda x,y,w_,h_:[x/AW,y/AH,w_/AW,h_/AH]
    meta=dict(sw=[(3*tw+60)/AW,(SY+30)/AH,60/AH],eye=R((ex0-X0)*UP,(ey0-Y0)*UP,pe.shape[1],pe.shape[0]),eye_d=[(3*tw+10-(ex0-X0)*UP)/AW,(10-(ey0-Y0)*UP)/AH],mouth=R((mx-70-X0)*UP,(my-40-Y0)*UP,pm.shape[1],pm.shape[0]),mouth_d=[(3*tw+10-(mx-70-X0)*UP)/AW,(300-(my-40-Y0)*UP)/AH])
    # ---- uv
    VV=[];NN=[];UU=[];II=[];GG=[];off=0;base=1100.
    for nm in('head','body'):
        q,f,N,sN=out[nm];fn=np.cross(q[f[:,1]]-q[f[:,0]],q[f[:,2]]-q[f[:,0]]);vn=N/np.maximum(np.linalg.norm(N,axis=1),1e-6)[:,None]
        if (fn*vn[f[:,0]]).sum()<0:vn=-vn
        ctr=q[f].mean(1);zc=8. if nm=='head' else 0.
        # exterior: garante normal para fora
        if ((q-q.mean(0))*vn).sum()<0:vn=-vn
        fz=sN[f].mean(1)[:,2];px=np.clip(ctr[:,0].round().astype(int),0,W-1);py=np.clip(ctr[:,1].round().astype(int),0,H-1)
        own=nd.binary_dilation(isH if nm=='head' else M&~isH,iterations=2)[py,px]
        fz0=fz;fz=np.where(np.abs(fz)<.14,np.where(ctr[:,2]>zc,.5,-.5),fz)
        tile=np.where((fz>=0)&own,0,2 if nm=='head' else 1)
        if long and nm=='head':
            hh=~nd.binary_dilation(ov&~nd.binary_erosion(hr,iterations=3),iterations=5)[py,px]|(tile==2);tile=np.where((np.abs(fz0)<.5)&hh&~((xx-nx)**2+(yy-ny)**2<100**2)[py,px],3,tile)
        key=f*4+tile[:,None];uq,inv=np.unique(key,return_inverse=True);inv=inv.reshape(f.shape);vi=uq//4;ti=uq%4
        pos=q[vi].copy();lr=nd.maximum_filter(nd.distance_transform_edt(car if nm=='head' and n!='fainho' else M),41)[np.clip(pos[:,1].astype(int),0,H-1),np.clip(pos[:,0].astype(int),0,W-1)]
        ins_=(1-np.abs(vn[vi][:,2]))**2*np.minimum(.42*lr,7 if long and nm=='head' else 24);pu=pos[:,:2]-vn[vi][:,:2]*ins_[:,None]
        uvx=((pu[:,0]+.5-X0)*UP+ti*tw)/AW;uvy=(pu[:,1]+.5-Y0)*UP/AH
        sd=ti==3;uvx[sd]=(3*tw+14+np.clip((pos[sd,2]+215)/430,0,1)*(SW-8))/AW;uvy[sd]=(SY+4+np.clip((pos[sd,1]-Y0)/(700.-Y0),0,1)*(SH-8))/AH
        nn=vn[vi].copy()
        if nm=='body':  # sola reta
            t=np.clip((pos[:,1]-p['ftop']-8)/50,0,1);pos[:,1]+=.17*(95-pos[:,2])*t*(pos[:,1]>p['ftop'])
        VV.append(pos);NN.append(nn);UU.append(np.stack([uvx,uvy],1));II.append(inv+off);GG.append(np.full(len(pos),nm=='head'));off+=len(pos)
    V=np.concatenate(VV);N=np.concatenate(NN);U=np.concatenate(UU);I=np.concatenate(II);G=np.concatenate(GG)
    return dict(V=V,N=N,U=U,I=I,G=G,at=at,meta=meta,M=M,isH=isH)
def c_hw(n):return P[n]['hw']+12

J=dict(buiu=dict(S=(332,612),W=(215,785),T=(182,845),leg=855),juju=dict(S=(345,588),W=(222,745),T=(155,785),leg=800),nynxy=dict(S=(348,515),W=(215,690),T=(158,740),leg=765),
 remix=dict(S=(322,560),W=(205,735),T=(150,800),leg=825),windust=dict(S=(322,622),W=(195,780),T=(140,835),leg=850),fainho=dict(S=(328,652),W=(215,780),T=(185,845),leg=850),essency=dict(S=(322,560),W=(205,735),T=(150,800),leg=825))
def joints(n):
    j=J[n];p=P[n];cx,cy,_=p['chin'];lg=j['leg'];nk=cy+18;o={}
    o['Hips']=(432,lg-18,0);hy=lg-18
    for k,t in(('Spine',.18),('Spine1',.45),('Spine2',.72)):o[k]=(432,hy+(nk-hy)*t,0)
    o['Neck']=(432,nk,-4);o['Head']=(432,cy-28,-4)
    for sd,sg in(('Right',-1),('Left',1)):
        m=lambda q:(432+sg*(432-q[0]),q[1],0.)
        S=m(j['S']);Wr=m(j['W']);o[sd+'Shoulder']=(432+sg*30,S[1]-8,0);o[sd+'Arm']=S;o[sd+'ForeArm']=tuple(np.add(S,Wr)/2);o[sd+'Hand']=Wr;o[sd+'Tip']=m(j['T'])
        an=p['ftop']+18;o[sd+'UpLeg']=(432+sg*56,lg,0);o[sd+'Leg']=(432+sg*74,(lg+an)/2,0);o[sd+'Foot']=(432+sg*80,an,0);o[sd+'Toe']=(432+sg*92,an+50,60)
    return {k:np.array(v,float) for k,v in o.items()}
BN=['Hips','Spine','Spine1','Spine2','Neck','Head','LeftShoulder','LeftArm','LeftForeArm','LeftHand','RightShoulder','RightArm','RightForeArm','RightHand','LeftUpLeg','LeftLeg','LeftFoot','RightUpLeg','RightLeg','RightFoot']
def weights(n,V,I,G,isH):
    o=joints(n);p=P[n];cy=p['chin'][1];hw=p['hw'];Wg=np.zeros((len(V),20))
    def sd(a,b,r):
        a=o[a];b=o[b];ab=b-a;t=np.clip(((V-a)@ab)/(ab@ab),0,1);return np.linalg.norm(V-(a+t[:,None]*ab),axis=1)/r
    inf=1e6;dx=V[:,0]-432
    for a,b,k,r in(('Hips','Spine','Hips',92),('Spine','Spine1','Spine',88),('Spine1','Spine2','Spine1',88),('Spine2','Neck','Spine2',88),('Neck','Head','Neck',40)):Wg[:,BN.index(k)]=sd(a,b,r)**-7.
    for s_,sg in(('Left',1),('Right',-1)):
        x=dx*sg
        for a,b,k,r in(('Arm','ForeArm','Arm',36),('ForeArm','Hand','ForeArm',30),('Hand','Tip','Hand',26)):
            Wg[:,BN.index(s_+k)]=np.where((x>hw-48)&(V[:,1]<o[s_+'Tip'][1]+30),sd(s_+a,s_+b,r)**-7.,0)*np.clip((x-(hw-48))/40,0,1)
        for a,b,k,r in(('UpLeg','Leg','UpLeg',56),('Leg','Foot','Leg',50),('Foot','Toe','Foot',46)):
            Wg[:,BN.index(s_+k)]=np.where(x>-4,sd(s_+a,s_+b,r)**-7.,0)*np.clip((V[:,1]-(o[s_+'UpLeg'][1]-25))/45,0,1)
        # mao/braco nunca puxam a perna
    lowarm=np.zeros(len(V),bool)
    legs=(V[:,1]>o['Hips'][1]+10)&(np.abs(dx)<hw+18)
    for k in('Arm','ForeArm','Hand'):
        for s_ in('Left','Right'):Wg[legs,BN.index(s_+k)]=0
    arm=(np.abs(dx)>hw+14)&(V[:,1]<o['LeftTip'][1]+25)
    for k in BN:
        if not('Arm' in k or 'Hand' in k):Wg[arm&(np.abs(dx)>hw+34),BN.index(k)]=0
        if 'Leg' in k or 'Foot' in k:Wg[arm,BN.index(k)]=0
    Wg/=np.maximum(Wg.sum(1,keepdims=True),1e-9)
    ct=(V[:,1]>p['ftop']+34);
    for s_,sg in(('Left',1),('Right',-1)):
        q=ct&(dx*sg>0);Wg[q]=0;Wg[q,BN.index(s_+'Foot')]=1
    # suaviza na malha (vertices duplicados de costura juntos)
    _,inv=np.unique(np.round(V*4).astype(int),axis=0,return_inverse=True);inv=inv.ravel();m=inv.max()+1;E=np.concatenate([I[:,[0,1]],I[:,[1,2]],I[:,[2,0]]]);E=inv[E]
    A=coo_matrix((np.ones(len(E)*2),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),shape=(m,m)).tocsr();A.data[:]=1;dg=np.maximum(np.asarray(A.sum(1)).ravel(),1)
    w=np.zeros((m,20));cn=np.bincount(inv,minlength=m)
    for k in range(20):w[:,k]=np.bincount(inv,Wg[:,k],m)/cn
    for _ in range(9):w=.5*w+.5*(A@w)/dg[:,None]
    Wg=w[inv]
    Wg[G]=0;b=.5*np.clip((V[G,1]-cy-25)/150,0,1) if 'hair' in C[n] else np.zeros(G.sum());Wg[np.nonzero(G)[0],5]=1-b;Wg[np.nonzero(G)[0],3]=b
    i4=np.argsort(-Wg,1)[:,:4];w4=np.take_along_axis(Wg,i4,1);w4/=w4.sum(1,keepdims=True);return i4,w4
if __name__=='__main__':
    import json,time
    for n in sys.argv[1:]:
        t=time.time();r=make(n);V=r['V'];np.savez('o_'+n,**{k:r[k] for k in('V','N','U','I','G')});json.dump(r['meta'],open(f'o_{n}.json','w'));cv2.imwrite(f'o_{n}.png',r['at'])
        yb=V[:,1].max();w=np.stack([(V[:,0]-432),yb-V[:,1],V[:,2]],1)/(yb-V[:,1].min())*1.5;nn=r['N']*[1,-1,1]
        f=r['I'];fn=np.cross(w[f[:,1]]-w[f[:,0]],w[f[:,2]]-w[f[:,0]]);
        if (fn*nn[f].mean(1)).sum()>0:f=f[:,::-1]   # godot: horario = frente
        i4,w4=weights(n,V,r['I'],r['G'],r['isH']);S_=1.5/(yb-V[:,1].min());o=joints(n);json.dump({k:[(v[0]-432)*S_,(yb-v[1])*S_,v[2]*S_] for k,v in o.items()},open(f'out/{n}.json','w'))
        np.savez('w_'+n,i4=i4,w4=w4,f=f,w=w,nn=nn,S=S_)
        i4.astype(np.int32).tofile(f'out/{n}.b');w4.astype(np.float32).tofile(f'out/{n}.w')
        for k,a,ty in(('v',w,np.float32),('n',nn,np.float32),('u',r['U'],np.float32),('i',f,np.int32)):a.astype(ty).copy().tofile(f'out/{n}.{k}')
        print(n,len(w),len(f),round(time.time()-t,1))
