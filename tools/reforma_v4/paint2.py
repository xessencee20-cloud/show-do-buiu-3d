import sys;sys.path.insert(0,'/tmp/r2')
from lib2 import *
import sys
def ss(a,b,x):
    t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
SRC=None
class P:
    def __init__(s,n,zn=-.01):
        m=SRC;s.m=m;s.v=m['v'];s.x,s.y,s.z=s.v.T;s.ax=abs(s.x);s.nz=m['n'][:,2];s.c=m['c']
        s.p=np.zeros((len(s.v),4),'f4')
        if m['b'] is not None:
            s.arm=m['arm'];s.leg=m['leg']
        k=(s.ax<.1)&(s.y>1.05)&(s.y<1.1);s.zn=zn
        s.r=np.hypot(s.x,s.z-s.zn)
        s.s=(s.ax-.2)*.435-(s.y-1.40)*.9
    def put(s,mask,col,a=1.):
        k=np.clip(np.asarray(mask,'f4')*a,0,1)[:,None];col=np.broadcast_to(np.asarray(col,'f4'),(len(s.v),3))
        A=s.p[:,3:];na=k+A*(1-k);s.p[:,:3]=np.where(na>1e-4,(col*k+s.p[:,:3]*A*(1-k))/np.maximum(na,1e-4),s.p[:,:3]);s.p[:,3:]=na
    def erase(s,mask):s.p[:,3]*=1-np.clip(np.asarray(mask,'f4'),0,1)
    def front(s,lo=.15,hi=.45):return ss(lo,hi,s.nz)
    def save(s,n):
        W=512;H=-(-len(s.v)//W);o=np.zeros((W*H,4),'u1');o[:len(s.v),:3]=s.p[:,:3].clip(0,255);o[:len(s.v),3]=s.p[:,3]*255
        Image.fromarray(o.reshape(H,W,4)).save(D+n+'_paint.png')
E_=.0022
def below(p,y,e=E_):return ss(y+e,y-e,p.y)
def above(p,y,e=E_):return ss(y-e,y+e,p.y)
def band(p,a,b,e=E_):return above(p,a,e)*below(p,b,e)
def lum(c):return c.mean(1)
def strands(p,col,amp=.1):
    th=np.arctan2(p.x,p.z-p.zn);q=1+amp*(.6*np.sin(th*34+3*np.sin(p.y*9))+.4*np.sin(th*61+1.3+4*np.sin(p.y*7)))
    return np.asarray(col)[None]*q[:,None]

def arms(p,skin,sleeve=None,end=.18,cuff=None,cw=.035):
    A=ss(.42,.5,p.arm)*(p.y<1.02)
    A=np.maximum(A,(p.ax>.245)*(p.y<.98)*(p.y>.42)*(p.leg<.3))
    col=np.broadcast_to(np.array(skin,'f4'),(len(p.v),3)).copy()
    if sleeve is not None:
        col[p.s<end]=sleeve
        if cuff is not None:col[(p.s<end)&(p.s>end-cw)]=cuff
    p.put(A,col)
def ears(p,skin,x0,yc=1.235,h=.075):t=abs(p.y-yc)/h;p.put(ss(0,.004,p.ax-x0-.03*t**4)*(t<1.05),skin)
def neck(p,sk,rn,y0=.915,chin=1.035,ztop=.07):
    face=ss(ztop-.03,ztop,p.z)*ss(chin-.014,chin+.006,p.y)
    p.put(ss(rn+.002,rn-.002,p.r)*above(p,y0)*(1-face)*below(p,1.075,.03),sk)
def clean_edges(p,hair,y=1.3):
    c=p.c;g=ss(38,26,c.max(1)-c.min(1))*ss(95,112,lum(c))*above(p,y,.01);p.put(g,hair)
def backhair(p,hair,y0,zmax,fade=.03,amp=.09):
    p.put(above(p,y0,.02)*ss(zmax+fade,zmax,p.z),strands(p,hair,amp))
def face(p):return ss(.035,.06,p.z)*above(p,1.022,.006)
def legs(p,jean,cuff,top,a,b):
    k=below(p,top)*(1-ss(.42,.5,p.arm));p.put(k*(1-p.front(.35,.7)*above(p,b+.03,.01)*ss(.2,.17,p.ax)),jean);p.put(band(p,a,b)*k,cuff)
def laces(p,col,y0=.095,y1=.155,nb=3):
    """cadarcos: tirinhas no peito do pe"""
    t=(p.y-y0)/(y1-y0)*nb;k=(t>0)*(t<nb)*((t%1)<.45)*(p.nz>.3)*(abs(p.ax-.17)<.045)*(p.z>-.02);p.put(k,col)
def frame(p,y0,y1,z0,col,x0=.045):p.put(ss(z0-.003,z0+.003,p.z)*band(p,y0,y1)*(p.ax>x0),col)


CACHE={}
def sat(c):return c.max(1)-c.min(1)
def prof(p,key,m,ok,t=None,lo=0.,hi=1.8,st=.01):
    """cor mediana ao longo da peca, medida so onde a foto e confiavel"""
    t=p.y if t is None else t
    if key not in CACHE:
        k=m&ok&(p.nz>.55);b=((t-lo)/st).astype(int);n=int((hi-lo)/st)+2;out=np.full((n,3),np.nan)
        for q in np.unique(b[k]):
            s_=k&(b==q)
            if 0<=q<n and s_.sum()>20:out[q]=np.median(p.c[s_],0)
        g=~np.isnan(out[:,0]);x=np.arange(n)
        CACHE[key]=np.stack([np.interp(x,x[g],out[g,i]) for i in range(3)],1)
    T=CACHE[key];x=np.clip((t-lo)/st-.5,0,len(T)-1.01);a=x.astype(int);f=(x-a)[:,None];return T[a]*(1-f)+T[a+1]*f
def cloth(p,key,m,ok,back=True,t=None,lo=.22,hi=.5,tint=.97):
    """frente: foto; costas: foto espelhada (se back) ; lados: cor da peca"""
    col=prof(p,key,m,ok,t)
    keep=ss(lo,hi,p.nz)+(ss(.35,.6,-p.nz) if back else 0)
    keep=keep*blurok(p,ok);p.put(m*(1-keep),col*tint)
def blurok(p,ok):return ok.astype('f4')
def skinok(p):return (p.c[:,0]-p.c[:,2]>24)&(lum(p.c)>75)
def dark(p,l=95):return lum(p.c)<l
def jeanok(p):return (p.c[:,2]-p.c[:,0]>12)&(lum(p.c)<175)
def armskin(p,sk,key,s0):
    m=(p.arm>.45)&(p.s>s0)&(p.y<1.33);cloth(p,key,m,skinok(p),True,np.clip(p.s,0,.8),tint=1.)
def neck2(p,sk,rn,garm,y0=1.43,y1=1.485,chin=1.462):
    """liga pescoco e ombros sem a faixa reta da montagem antiga"""
    f=ss(.035,.06,p.z)*ss(chin-.01,chin+.006,p.y)
    z=band(p,y0,y1,.003)*(1-f);p.put(z*(p.r>=rn),garm);p.put(z*(p.r<rn),sk);return f
def head(p,hair,sk,nape,zmax=-.0,amp=.1,ear=None,yc=1.595,eh=.042):
    backhair(p,hair,nape,zmax,.035,amp)
    p.put(band(p,nape-.06,nape,.006)*(p.z<.0)*(p.r<.11)*(p.y>1.475),sk)
    c=p.c;g=ss(40,26,sat(c))*ss(95,125,lum(c))*above(p,1.655,.01);p.put(g,hair)
    w=ss(62,40,sat(c))*ss(150,175,lum(c))*band(p,1.47,1.66,.01)*ss(.066,.074,p.ax);p.put(w,sk)
    if ear:ears(p,sk,ear,yc,eh)
def shoes(p,top,key,ok,sole,ys,side):
    m=p.y<top;keep=(ss(.25,.55,p.nz)+ss(.5,.8,-p.nz)*0)*ok*above(p,ys);p.put(m*(1-keep),side);p.put(below(p,ys),sole)

def buiu():
    p=P('buiu');sk=(196,140,106);red=(186,34,38);blk=(40,39,41);hair=(38,31,28);c=p.c
    ok=(lum(c)<78)|(c[:,0]-c[:,1]>62)|((p.ax<.16)&(p.x>.02)&(p.y>1.22)&(p.y<1.38))
    b=(p.y>.855)&(p.y<1.49)&(p.arm<.5)
    col=np.zeros((len(p.v),3),'f4');col[:]=blk
    for a,d in((.93,1.03),(1.13,1.238),(1.333,1.388)):col[(p.y>a)&(p.y<d)]=red
    neckzone=(p.y>1.43)&(p.r<.088);keep=ss(.2,.45,p.nz)*ok*(p.y<1.432);p.put((b&~neckzone)*(1-keep)*(1-ss(.035,.06,p.z)*(p.y>1.462)),col)
    A=(p.arm>=.5)&(p.y<1.5);e=.238;ks=ss(.3,.55,p.nz)*ok*(p.y<1.43)
    p.put(A*(p.s<e)*(1-ks),red);p.put(A*(p.s<e)*(p.s>e-.033),blk);armskin(p,sk,'ba',e)
    neck2(p,sk,.088,blk)
    cloth(p,'bs',(p.y>.595)&(p.y<=.855)&(p.arm<.4),dark(p,80))
    cloth(p,'bl',(p.y>.225)&(p.y<=.595)&(p.arm<.4),skinok(p),tint=1.)
    p.put(band(p,.175,.232)*(p.arm<.4),(222,221,219))
    sh=(p.y<.18);keep=ss(.3,.6,p.nz)*above(p,.055)*(p.z>-.02);p.put(sh*(1-keep),blk);p.put(band(p,.022,.05),(226,226,226));p.put(below(p,.022),red);p.put(band(p,.11,.15)*(p.z<-.05),red)
    for k in range(3):p.put(sh*(abs(p.y-.085-(p.z-.02-k*.032)*-.9)<.009)*(p.y>.055)*(p.y<.12)*(abs(p.nz)<.55)*(p.z>-.03),(232,232,232))
    head(p,hair,sk,1.50,ear=.0975);return p
def windust():
    p=P('windust');sk=(200,150,120);vest=(50,49,51);bur=(92,36,50);hair=(36,29,26);tr=(43,42,44)
    b=(p.y>.9)&(p.y<1.435)&(p.arm<.5);keep=ss(.2,.45,p.nz)*(lum(p.c)<150);p.put(b*(1-keep),vest)
    A=(p.arm>=.5)&(p.y<1.5)&(p.s<.53);ok=(p.c[:,0]-p.c[:,1]>20)&(lum(p.c)<110)
    cloth(p,'wa',A&(p.y<1.43),ok,True,np.clip(p.s,0,.8));p.put(A*(p.y>=1.43),bur);armskin(p,sk,'wh',.53)
    f=neck2(p,sk,.072,vest);p.put(band(p,1.425,1.475,.003)*(p.r>.07)*(p.r<.118)*(p.z>-.03)*(1-f),bur);p.put(band(p,1.43,1.515,.003)*(p.r>.06)*(p.r<.13)*(p.z<=-.03),bur)
    cloth(p,'wt',(p.y>.15)&(p.y<=.9)&(p.arm<.4),dark(p,80))
    k=p.y<=.15;p.put(k*(1-ss(.25,.5,p.nz)*(lum(p.c)<95)),(37,36,37));p.put(below(p,.022),(24,23,23))
    head(p,hair,sk,1.515,ear=.0935,yc=1.60);return p
def juju():
    p=P('juju');sk=(222,176,150);blue=(38,60,140);hair=(43,33,31);jean=(66,92,128);H=strands(p,hair,.16);c=p.c
    okb=(c[:,2]-c[:,0]>45);b=(p.y>.935)&(p.y<1.43)&(p.arm<.5)
    fr=ss(.1,.35,p.nz)*(p.y<1.43)*(okb|skinok(p)|((lum(c)<85)&(p.y>1.1)));p.put(b*(1-fr),blue)
    A=(p.arm>=.5);p.put(A*(p.s<.138)*(1-ss(.3,.55,p.nz)*okb),blue);armskin(p,sk,'ja',.138)
    f=neck2(p,sk,.07,sk);p.put(band(p,1.395,1.44,.004)*(p.r<.1)*(p.ax<.06)*(lum(c)<120)*(p.z>-.02),sk);p.put(band(p,1.415,1.50,.004)*(p.ax>.048+.006*np.sin(p.y*90))*(1-f)*(p.arm<.5),H)
    w=1.085+.03*np.sin(p.x*44)+.015*np.sin(p.x*97)
    hm=((p.z<-.095)&(p.y>w)&(p.ax<.2)&(p.arm<.7))|((p.y>1.395)&(p.y<1.6)&(p.r>.07)&(p.ax>.045)&(p.z<.045)&(p.arm<.5))|((p.ax>.125)&(p.y>1.11)&(p.y<1.3)&(p.arm<.35)&(lum(c)>135))|((p.ax>.1)&(p.y>1.1)&(p.y<1.43)&(p.nz<.25)&(p.arm<.25)&(p.z>-.02)&(p.x>0))
    p.put(hm,H);p.put((lum(c)>150)*(p.ax>.1)*(p.y>1.08)*(p.y<1.3)*(p.arm<.4),H)
    backhair(p,hair,1.43,.0,.04,.16);p.put((p.y>1.41)*(p.y<1.56)*(p.ax>.088)*(p.arm<.4),H)
    cloth(p,'jj',(p.y>.14)&(p.y<=.935)&(p.arm<.4),jeanok(p))
    k=p.y<=.14;p.put(k*(1-ss(.3,.6,p.nz)*(lum(c)>120)),(226,226,226));p.put(below(p,.02),(205,205,207));return p
def nynxy():
    p=P('nynxy');sk=(228,184,164);top=(36,35,36);hair=(158,70,36);H=strands(p,hair,.24);c=p.c
    orange=(c[:,0]-c[:,2]>60);b=(p.y>1.06)&(p.y<1.43)&(p.arm<.5)
    fr=ss(.05,.3,p.nz)*(p.y<1.43)*(lum(c)<215);p.put(b*(1-fr),top);p.put(b*(1-fr)*(p.y>1.36),sk)
    armskin(p,sk,'na',-.2);p.put((p.arm>.45)*(1-skinok(p)),sk);p.put((p.arm>.45)*(p.y>1.33)*(p.nz<.5),sk);f=neck2(p,sk,.07,sk);p.put(band(p,1.405,1.50,.004)*(p.ax>.05+.006*np.sin(p.y*90))*(1-f)*(p.arm<.5),H)
    w=1.115+.025*np.sin(p.x*60)
    hm=((p.z<-.085)&(p.y>w)&(p.ax<.215)&(p.arm<.7))|((p.y>1.395)&(p.y<1.62)&(p.r>.068)&(p.z<.05)&(p.ax>.045)&(p.arm<.5))|((p.ax>.105+.008*np.sin(p.y*70))&(p.y>w+.03)&(p.y<1.43)&(p.nz<.3)&(p.arm<.3))|((p.ax>.1)&(p.y>w+.03)&(p.y<1.45)&(p.arm<.35)&~orange&(lum(c)>70))
    p.put(hm,H);backhair(p,hair,1.43,.01,.05,.24);p.put((p.y>1.41)*(p.y<1.62)*(p.ax>.1)*(p.arm<.4),H)
    rb=c[:,0]-c[:,2];p.put(ss(70,45,rb)*above(p,1.60,.02)*ss(.075,.09,p.ax+.5*np.clip(p.y-1.68,0,1)),hair)
    cloth(p,'nj',(p.y>.215)&(p.y<=1.06)&(p.arm<.4),jeanok(p))
    k=p.y<=.215;p.put(k*(1-ss(.25,.5,p.nz)*(lum(c)<90)),(44,42,42));p.put(below(p,.022),(28,27,27));return p
def remix():
    p=P('remix');sk=(190,136,106);wh=(214,214,216);hair=(36,29,26);tr=(50,50,53);c=p.c
    okw=(lum(c)>150)&(sat(c)<32);b=(p.y>.858)&(p.y<1.432)&(p.arm<.5);ch=(p.y>1.33)&(p.y<1.432)&(p.ax<.11)&(p.z>.0)
    keep=np.maximum(ss(.25,.5,p.nz)*okw*(p.y<1.43),ch);p.put(b*(1-keep),wh)
    A=p.arm>=.5;armskin(p,sk,'ra',.2);e=.228+.006*np.sin(p.z*40);p.put(A*(p.s<e),wh);p.put(A*(p.s>=e)*(1-skinok(p)),sk);p.put((p.ax>.17)*(p.y>1.1)*(p.y<1.3)*(p.arm<.5)*(p.arm>.02),wh);p.put((p.y>1.08)*(p.y<1.2)*(p.ax<.27)*(p.arm<.97)*skinok(p),wh)
    neck2(p,sk,.092,wh)
    cloth(p,'rt',(p.y>.185)&(p.y<=.858)&(p.arm<.4),dark(p,82))
    k=p.y<=.185;p.put(k*(1-ss(.3,.6,p.nz)*above(p,.03)),(206,206,208));p.put(k*band(p,.05,.085)*(p.nz<.4),(120,122,127));p.put(below(p,.03),(232,232,232))
    jaw=(p.y>1.44)*(p.y<1.56)*(sat(c)<36)*(lum(c)>115)*(p.ax>.04)*(p.z>-.03);p.put(jaw,sk)
    head(p,hair,sk,1.50,ear=.1135,yc=1.585);return p
def fainho():
    p=P('fainho');sk=(208,158,134);ho=(60,60,62);hair=(46,36,32);bl=(30,30,32);c=p.c
    b=(p.y>.83)&(p.y<1.475)&(p.arm<.5);f=ss(.035,.06,p.z)*(p.y>1.44)
    keep=ss(.2,.45,p.nz)*(lum(c)<125)*(p.y<1.43);p.put(b*(1-keep)*(1-f)*(p.r>.062),ho);p.put((p.y>1.385)*(p.y<1.48)*(p.r<=.066)*(1-f),sk)
    A=(p.arm>=.5)&(p.s<.53);cloth(p,'fa',A,(lum(c)<100)&(sat(c)<22),True,np.clip(p.s,0,.8));armskin(p,sk,'fh',.53)
    cloth(p,'ft',(p.y>.2)&(p.y<=.83)&(p.arm<.4),dark(p,80))
    k=p.y<=.2;p.put(k*(1-ss(.3,.6,p.nz)*above(p,.03)*(lum(c)<190)),(58,57,57));p.put(below(p,.032),(206,203,196))
    backhair(p,hair,1.5,-.02,.03,.16);p.put((p.y>1.655)*(p.z<.07),strands(p,hair,.16));g=ss(40,26,sat(c))*ss(80,110,lum(c))*above(p,1.6,.01);p.put(g,hair)
    p.put((p.ax<.085)*(p.y>1.42)*(p.y<1.53)*(p.z<.09)*(p.z>-.03)*(lum(c)<85)*(p.ax>.03),sk)
    p.put((p.ax>.096)*(p.y>1.475)*(p.y<1.67)*(p.z>-.1)*(p.z<.075),bl);R=np.hypot(p.x,p.y-1.6);p.put((R>.137)*(p.y>1.6)*(abs(p.z)<.05),bl);return p
def essency_chibi():
    p=P('essency',-.1);tee=(54,54,57);sk=(220,168,138);hair=(80,58,48);jean=(50,68,94);ch=(38,39,42);wh=(222,222,225);sho=(44,44,47);met=(96,99,106)
    p.put(below(p,.905),ch)
    wheel=(p.ax>.255)*(p.y<.36);p.put(wheel,(30,30,32));R=np.hypot(p.z+.14,p.y-.17);p.put(wheel*(R<.105),met);p.put(wheel*(R<.045),ch)
    R2=np.hypot(p.z-.22,p.y-.085);p.put(wheel*(R2<.045),met)
    # camiseta
    post=((p.z<-.30)&(p.ax>.16))|((p.ax>.2)&(p.z<-.25));nk=np.hypot(p.x,p.z+.1);cr=.935-.04*np.sqrt(np.clip(1-(p.x/.1)**2,0,1))*(p.z>-.1)
    p.put((((p.y>.545)&(p.z<.06))|((p.y>.475)&(p.z<-.1)&(p.ax<.19)))*(p.y<.97)*(p.ax<.37)*(1-post)*(1-(p.y<.74)*(p.ax>.2))*(1-(p.z>-.0)*(p.y>.915)),tee)
    # calca
    leg=((p.y>.49)&(p.y<.605)&(p.z>.0)&(p.ax<.25))|((p.y>.40)&(p.y<.6)&(p.z>.09)&(p.ax<.28)&(p.ax>.06))|((p.y>.36)&(p.y<=.5)&(p.z>.02)&(p.ax>.05)&(p.ax<.238))|((p.y>.155)&(p.y<=.36)&(p.z>.06)&(p.ax>.062)&(p.ax<.228))|((p.y>.55)&(p.y<.6)&(p.z>-.06)&(p.ax<.24))
    leg=leg*1.;p.put(leg,jean);p.put(leg*(p.y<.2),(74,94,120))
    s_=(p.y>.062)*(p.y<=.17)*(p.ax<.225)*(p.ax>.06)*(p.z>.12);p.put(s_,sho);p.put(s_*(p.y<.088),wh);p.put(s_*(p.y>.105)*(p.nz>.35)*(((p.y-.105)/.05*3%1)<.45)*(abs(p.ax-.145)<.035),wh)
    # bracos
    am=((p.ax>.245)|(p.z>-.05)*(p.ax>.2))*(p.y<.765)*(p.y>.575)*(p.z>-.2)*(1-(p.z<-.255))*(p.y>.6-.1*(p.z>.05));p.put(am*(p.y<.745),sk)
    p.put((p.x<-.25)*(p.y<.655)*(p.y>.5)*(p.z>.1),ch)
    # pescoco, alcas da cadeira e cabeca
    p.put((p.y>cr)*(p.y<.985)*(nk<.098+.1*(p.z>-.02))*(p.ax<.1)*(1-(p.z>-.01)*(p.y>.972)),sk)
    p.put((p.y>.932)*(p.y<.985)*(nk<.112)*(p.z>-.1)*(1-(p.z>-.01)*(p.y>.972)),sk);p.put((p.z<-.28)*(p.ax>.15)*(p.y<1.0),ch)
    backhair(p,hair,1.06,-.1,.04,.15);p.put((p.z>np.interp(p.ax,[.03,.05,.08,.10,.12,.14,.17],[.1,.083,.074,.054,.05,.036,.042]))*band(p,1.055,1.2)*(p.ax>.03),(40,37,38));return p

def essency():
    """mesma pintura por regiao, convertendo as medidas da malha adulta"""
    from scipy.interpolate import PchipInterpolator as I
    global SRC
    S0=SRC;v=S0['v'].copy();y=np.clip(v[:,1]/1.35,0,1);k=np.array([0,.25,.48,.62,.74,.78,.89,1.])
    f=lambda a:I(k,a)(y);b=np.clip((y-.70)/.12,0,1);b=b*b*(3-2*b);pv=EP[0]*(1-b)+EP[1]*b
    o=np.stack([v[:,0]*f([1.05,1.06,1.08,1.12,1.18,1.28,1.58,1.54]),f([0,.24,.45,.56,.67,.71,.86,1.])*1.35,pv+(v[:,2]-pv)*f([1.02,1.03,1.04,1.08,1.14,1.22,1.48,1.44])],1)
    o[:,0]+=EP[2];o[:,2]+=EP[3]
    SRC=dict(S0,v=o.astype('f4'));p=essency_chibi();SRC=S0
    d=np.linalg.norm(p.p[:,:3]-p.c,axis=1);n=S0['n'][:,2];p.p[:,3]*=1-ss(.35,.65,n)*ss(75,50,d)*0;return p
EP=(0,0,0,0)
