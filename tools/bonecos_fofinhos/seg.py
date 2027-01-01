import cv2,numpy as np
S='/tmp/fofo/bonequinhos_3d_fofinhos_apose/%s_3D_Fofinho_A-pose.jpg'
F=dict(buiu='Buiu',fainho='Fainho',juju='Juju',nynxy='Nynxy',remix='Remix',windust='Windsut')
def seg(n):
    im=cv2.imread(S%F[n]);h,w=im.shape[:2]
    lab=cv2.cvtColor(im,cv2.COLOR_BGR2LAB).astype(np.float32)
    yy,xx=np.mgrid[0:h,0:w].astype(np.float32);X=(xx/w-.5);Y=(yy/h-.5)
    A=np.stack([X**i*Y**j for i in range(5) for j in range(6) if i+j<6],-1)
    bg=(xx<70)|(xx>w-70)|(yy<45)|(yy>1125);m=bg
    for it in range(4):
        d=np.zeros((h,w),np.float32);fit=np.zeros_like(lab)
        for c in range(3):
            co,_,_,_=np.linalg.lstsq(A[m][::7],lab[...,c][m][::7],rcond=None);fit[...,c]=A@co
        d=np.sqrt((((lab-fit)*np.array([.6,1.6,1.6]))**2).sum(-1));m=(d<5)
    gc=np.full((h,w),cv2.GC_PR_BGD,np.uint8)
    gc[d>9]=cv2.GC_PR_FGD;gc[d>28]=cv2.GC_FGD;gc[d<2.2]=cv2.GC_BGD;gc[bg]=cv2.GC_BGD
    # sombra no chao: sem cor e mais escura, abaixo dos pes
    b=np.zeros((1,65));f=np.zeros((1,65))
    cv2.grabCut(im,gc,None,b,f,5,cv2.GC_INIT_WITH_MASK)
    M=((gc==1)|(gc==3)).astype(np.uint8)
    k=cv2.connectedComponentsWithStats(M);M=(k[1]==1+np.argmax(k[2][1:,4])).astype(np.uint8)
    inv=1-M;k=cv2.connectedComponentsWithStats(inv)
    for i in range(1,k[0]):
        if k[2][i,4]<250:M[k[1]==i]=1
    M=cv2.morphologyEx(M,cv2.MORPH_OPEN,np.ones((3,3),np.uint8))
    return im,M
if __name__=='__main__':
    T=[]
    for n in F:
        im,M=seg(n);np.save(f'm_{n}.npy',M);v=im.copy();v[M==0]=(255,0,255);T.append(cv2.resize(v,None,fx=.55,fy=.55))
    cv2.imwrite('seg.png',np.vstack([np.hstack(T[:3]),np.hstack(T[3:])]))
