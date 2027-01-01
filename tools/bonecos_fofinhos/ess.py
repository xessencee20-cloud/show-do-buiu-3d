from make import *
im,M,F=masks('remix');im=im.astype(np.float32)
def ab(a,b,m):return a*(1-m[...,None])+b*m[...,None]
def soft(m,s=1.3):return cv2.GaussianBlur(m.astype(np.float32),(0,0),s)
# camiseta preta, sem corrente
shirt=poly([(262,600),(300,520),(360,503),(505,500),(560,520),(590,550),(636,612),(566,664),(551,645),(553,690),(563,740),(563,780),(520,795),(432,798),(340,793),(299,782),(303,740),(310,690),(315,650),(298,664),(225,615)])&M
sk0=skin(im.astype(np.uint8));shirt=nd.binary_dilation(shirt,iterations=5)&M&~(sk0&(yy>590));chain=poly([(345,490),(522,490),(512,560),(475,600),(400,604),(358,565)])
neck=poly([(372,495),(492,495),(478,528),(455,538),(410,538),(388,528)])&sk0
fill=rowfill(im.astype(np.uint8),chain,M&~chain).astype(np.float32);g1=cv2.GaussianBlur(fill.mean(-1),(0,0),1)
tee=np.clip((g1-105)/135,0,1)[...,None]*np.array([46,42,42.])+np.array([16,15,16.])
im=ab(im,tee,soft(shirt&~(sk0&(yy>585)&((xx<305)|(xx>556)))&~neck))
col=np.zeros((H,W),np.float32);cv2.ellipse(col,(432,497),(64,46),0,10,170,1,5,cv2.LINE_AA);im=ab(im,np.full_like(im,26),soft(col,1))
# calca jeans e tenis escuro
pants=M&(yy>776)&(yy<1008)&~F&~shirt&(np.abs(xx-432)<150);lg=im.mean(-1)
im=ab(im,np.clip(lg*1.5,0,200)[...,None]*np.array([1.05,.78,.60])+np.array([44,30,20]),soft(pants&(lg<110)))
im=ab(im,im*.36+6,soft(F&(yy<1078)&~sk0));
nz_=poly([(362,490),(502,490),(486,524),(460,537),(404,537),(378,524)]);im=ab(im,np.broadcast_to(np.array([96,122,178.]),im.shape)*(1-.12*np.clip((540-yy)/50.,0,1))[...,None],soft(nz_,1.5))
im=ab(im,np.full_like(im,24),soft(col,1))
# pele mais clara
l=cv2.cvtColor(np.clip(im,0,255).astype(np.uint8),cv2.COLOR_BGR2LAB).astype(np.float32);sk1=soft(nd.binary_opening(skin(np.clip(im,0,255).astype(np.uint8))&M,iterations=1),3)
l2=l.copy();l2[...,0]=np.minimum(l2[...,0]*.86+42,246);l2[...,1]=(l2[...,1]-128)*.72+129;l2[...,2]=(l2[...,2]-128)*.60+129
im=cv2.cvtColor(np.clip(ab(l,l2,sk1),0,255).astype(np.uint8),cv2.COLOR_LAB2BGR).astype(np.float32)
# cabelo: lateral cheia + topo bagunçado (espelhado)
fi,fM,_=masks('fainho');hpz=poly([(262,372),(257,318),(275,270),(300,215),(350,195),(385,181),(440,186),(487,180),(560,215),(592,275),(613,330),(612,372)])
fl=cv2.cvtColor(fi,cv2.COLOR_BGR2LAB).astype(int);ha=hpz&fM&~skin(fi)&(fl[...,0]<112);ha&=~((yy>352)&(xx>300)&(xx<570)&(fl[...,0]>95));l_,k=nd.label(ha);ha=l_==1+np.argmax(nd.sum(ha,l_,range(1,k+1)));ha=nd.binary_closing(ha,iterations=2)
def warp(a,dx,dy,sx,sy,sh=0.):   # espelha e posiciona
    A=np.array([[-sx,sh,0],[0,sy,0]],np.float32);c0=np.array([435,280.]);A[:,2]=np.array([432+dx,280+dy])-A[:,:2]@c0;return cv2.warpAffine(a,A,(W,H),flags=cv2.INTER_CUBIC)
side=(M&(yy<322)&(yy>150)&(np.abs(xx-430)>120)&~skin(im.astype(np.uint8)))|poly([(262,180),(300,150),(312,250),(290,300),(286,322),(262,318)])|poly([(600,180),(562,150),(552,250),(572,300),(576,322),(600,318)])
im=ab(im,np.full_like(im,1)*np.array([27,29,34.])+cv2.GaussianBlur(np.random.default_rng(2).normal(0,26,(H,W)).astype(np.float32),(0,0),2.5)[...,None],soft(side,2));Mh=side.copy()
for dx,dy,sx,sy,sh in((0,-62,1.05,1.12,.0),(4,-98,1.09,1.05,.10)):
    hi=warp(fi.astype(np.float32),dx,dy,sx,sy,sh);hm=warp(nd.binary_erosion(ha).astype(np.float32),dx,dy,sx,sy,sh)
    hi=hi*np.array([.80,.72,.66])*(.72 if dy==-62 else 1.);im=ab(im,hi,np.clip(cv2.GaussianBlur(hm,(0,0),.8),0,1));Mh|=hm>.5
gp=nd.binary_dilation(skin(np.clip(im,0,255).astype(np.uint8))&(yy<313-.0006*(xx-432.)**2)&(np.abs(xx-432)<165),iterations=2);im=ab(im,np.full_like(im,1)*np.array([20,23,28.]),soft(gp,1.5))
M2=(M&~((yy<330)&(np.abs(xx-430)<190)&(np.abs(xx-430)>165)&~sk0))|Mh
# olhos um pouco mais claros, oculos pretos
big=cv2.resize(np.clip(im,0,255).astype(np.uint8),None,fx=4,fy=4,interpolation=cv2.INTER_CUBIC)
def rr(img,cx,cy,w,h,rad,colr,t):
    p=[]
    for a0,sx_,sy_ in((0,1,1),(90,-1,1),(180,-1,-1),(270,1,-1)):
        for a in np.linspace(a0,a0+90,12):p.append((cx+sx_*(w-rad)+rad*np.cos(np.radians(a)),cy+sy_*(h-rad)+rad*np.sin(np.radians(a))))
    cv2.polylines(img,[(np.array(p)*4*16).astype(np.int32)],True,colr,t,cv2.LINE_AA,4)
cl=big.copy()
for s in(-1,1):rr(cl,432+s*80,362,69,47,20,(20,18,18),40)
cv2.ellipse(cl,(432*4,356*4),(15*4,8*4),0,180,360,(20,18,18),32,cv2.LINE_AA)
for s in(-1,1):
    cv2.line(cl,((432+s*148)*4,346*4),((432+s*172)*4,352*4),(20,18,18),32,cv2.LINE_AA);rr(cl,432+s*80,359,67,46,20,(74,68,66),5)
im=cv2.resize(cl,(W,H),interpolation=cv2.INTER_AREA)
for x,y,q in((404,524,3),(449,530,2)):cv2.circle(im,(x,y),q,(70,92,130),-1,cv2.LINE_AA)
cv2.imwrite('essency.png',im);np.save('m_essency.npy',M2.astype(np.uint8));np.save('f_essency.npy',F)
v=im.copy();v[~M2]=(190,190,190);cv2.imwrite('ess_v.png',v[30:1130,120:750])
