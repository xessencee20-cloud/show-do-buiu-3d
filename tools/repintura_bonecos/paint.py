from lib import *
import sys
def ss(a,b,x):
    t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
SRC=None
class P:
    def __init__(s,n,zn=-.04):
        m=SRC;s.m=m;s.v=m['v'];s.x,s.y,s.z=s.v.T;s.ax=abs(s.x);s.nz=m['n'][:,2];s.c=m['c']
        s.p=np.zeros((len(s.v),4),'f4')
        if m['b'] is not None:
            s.arm=m['arm'];s.leg=m['leg']
        k=(s.ax<.1)&(s.y>1.05)&(s.y<1.1);s.zn=zn
        s.r=np.hypot(s.x,s.z-s.zn)
        s.s=(s.ax-.2)*.68-(s.y-.9)*.73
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

def buiu():
    p=P('buiu');red=(196,32,40);blk=(40,37,39);sk=(218,164,130);wh=(228,226,224);hair=(54,44,40)
    ed=[(.0,.525,red),(.525,.59,blk),(.59,.655,red),(.655,.715,blk),(.715,.78,red),(.78,.84,blk),(.84,.90,red),(.90,.955,blk),(.955,1.2,red)]
    col=np.zeros((len(p.v),3),'f4')
    for a,b,c in ed:col[(p.y>=a)&(p.y<b)]=c
    col[(p.y>.94)&(p.r<.132)&((p.z>-.04)|(p.y>1.022))]=blk
    body=above(p,.492)*below(p,1.065)*(p.arm<.5)*ss(.101,.104,p.r)*(1-face(p))
    F=ss(.045,.04,abs(p.x-.085))*ss(.045,.04,abs(p.y-.815))*(p.z>0)   # escudo so no peito
    crest=F*ss(70,120,p.c.min(1))*(abs(p.y-.812)<.031)
    p.put(body,col);p.put(body*crest,(236,234,230))
    neck(p,sk,.1025);arms(p,sk,red,.178,blk)
    sh=band(p,.375,.492)*(p.arm<.5);p.put(sh,blk);p.put(sh*(abs(p.z+.03)<.016)*(p.ax>.12),red)
    L=below(p,.378);p.put(L,sk);p.put(below(p,.285),wh);p.put(band(p,.245,.262),red)
    p.put(below(p,.175),blk);p.put(below(p,.155),red);p.put(below(p,.05),blk);laces(p,blk)
    clean_edges(p,hair,1.33);backhair(p,hair,1.13,-.03);ears(p,sk,.187);return p
def windust():
    p=P('windust');vest=(56,55,58);bur=(112,42,58);sk=(218,166,134);tr=(48,47,50);hair=(54,44,40);boot=(40,39,41)
    b=band(p,.53,1.05)*(p.arm<.5)*(p.r>.1)*(1-face(p));F=(p.ax<.03)*band(p,.55,.775)*(p.z>0)
    p.put(b*(1-F),vest);vv=(p.z>-.02)*(p.y<.96)*(p.ax<(p.y-.775)*.62)*(p.arm<.5);p.put(vv,bur)
    p.put(vv*(p.ax<(p.y-.875)*.62),sk)
    for yb in(.80,.84):p.put((np.hypot(p.x,p.y-yb)<.006)*(p.z>0),(70,24,36))
    fc=(p.z>-.03)*(p.r<.155)*band(p,.93,1.1)*(p.r>.097);bc=(p.z<=-.03)*above(p,1.045)*below(p,1.135)*(p.r>.1)*(p.r<.215)
    p.put(np.maximum(fc,bc)*(1-face(p)),bur)
    neck(p,sk,.0975,.95,1.04);arms(p,sk,bur,.33)
    p.put(below(p,.53)*(p.arm<.5),tr);p.put(below(p,.165),boot);p.put(below(p,.04),(26,26,27));laces(p,(70,69,72))
    backhair(p,hair,1.15,-.03);ears(p,sk,.176);return p
def juju():
    p=P('juju',-.03);blue=(40,72,168);sk=(228,180,154);hair=(56,46,43);jean=(66,102,144);cuff=(130,162,196);wh=(230,230,231);H=strands(p,hair,.13)
    b=band(p,.518,1.02)*(p.arm<.5)*(1-face(p));v=above(p,.865+.95*0,.002)*(p.ax<(p.y-.862)*.62)*(p.z>-.03)
    F=band(p,.80,.96,.01)*ss(.085,.075,p.ax)*p.front(.1,.3)
    p.put(b,blue);p.put(b*v,sk);p.put(b*F*(p.y<.94),p.c,.0)
    arms(p,sk,blue,.135);neck(p,sk,.088,.95,1.03)
    wav=.655+.02*np.sin(p.x*38)
    p.put((p.z<-.118)*(p.y>wav)*(p.ax<.235)*(p.arm<.62),H)
    p.put(above(p,.965,.004)*below(p,1.09,.05)*(p.r>.088)*(p.ax>.06)*(1-face(p)*(p.ax<.13))*(p.arm<.5)*((p.z<.03)|(p.ax>.1)),H)
    l=.06+np.clip(1.0-p.y,0,1)*.1;p.put((p.x>l)*(p.x<.205+.012*np.sin(p.y*40))*(p.y>.655)*(p.y<1.03)*(p.z>-.03)*(p.arm<.4),H)
    p.put((p.y<1.08)*(p.y>.955)*(p.ax>.1)*(p.arm<.5),H)
    backhair(p,hair,1.0,.0,.05,.13)
    legs(p,jean,cuff,.518,.165,.222);p.put(below(p,.165),wh);p.put(below(p,.03),(196,196,199));laces(p,(200,201,206));return p
def nynxy():
    p=P('nynxy',-.04);top=(46,44,46);sk=(230,184,160);hair=(176,80,48);jean=(62,100,144);cuff=(118,152,190);boot=(44,42,44);H=strands(p,hair,.17)
    b=band(p,.59,1.0)*(p.arm<.5)*(1-face(p));nl=.865-.55*np.clip(.075-p.ax,0,1)*1.1
    F=p.front(.2,.45)*ss(.1,.085,p.ax)*below(p,.95)
    p.put(b*(1-F)*(p.y<nl),top);p.put(b*(1-F)*(p.y>=nl),sk)
    neck(p,sk,.075,.955,1.035);arms(p,sk)
    ed=np.interp(p.y,[.68,.78,.86,.94,1.0,1.06],[.135,.115,.095,.08,.078,.09])+.006*np.sin(p.y*70+2*np.sign(p.x))
    hm=((p.z<-.1)&(p.y>.69)&(p.ax<.25)&(p.arm<.75))|((p.y>.685)&(p.y<1.07)&(p.ax>ed)&(p.ax<.3)&(p.arm<.55))|((p.y>.95)&(p.y<1.1)&(p.r>.075)&(p.z<.03))
    p.put(hm*(1-face(p)*(p.ax<.11)),H);p.put(above(p,1.05)*ss(.19,.215,p.ax),H)
    p.put(above(p,1.0)*ss(.118,.132,p.ax+.01*np.sin(p.y*45))*ss(.105,.085,p.z),H)
    rb=p.c[:,0]-p.c[:,2];p.put(ss(86,66,rb)*above(p,1.3,.02)*ss(.122,.132,p.ax+.25*np.clip(p.y-1.37,0,1))*(lum(p.c)>70),hair);p.put(ss(86,66,rb)*above(p,1.25,.01)*ss(.132,.14,p.ax),hair)
    backhair(p,hair,1.0,.02,.05,.17)
    legs(p,jean,cuff,.59,.17,.225);p.put(below(p,.17),boot);p.put(below(p,.035),(28,27,28));laces(p,(86,84,86));return p
def remix():
    p=P('remix',-.03);wh=(222,222,222);sk=(206,148,108);hair=(48,41,38);tr=(54,53,55);gr=(160,162,168)
    b=band(p,.495,1.065)*(p.arm<.5)*(p.r>.097)*(1-face(p))*((p.z<-.03)|(p.y<1.015))
    cx=np.hypot((p.x-.006)/.128,(p.y-.965)/.135);ch=ss(1.16,1.1,cx)*ss(.84,.9,cx)*(p.y<1.0)*(p.z>-.02)
    p.put(b,wh);p.put(b*ch,p.c,.999)
    p.put((p.r<.101)*(p.z>-.03)*(p.y>.925)*(p.y<1.03)*(1-face(p)),sk);neck(p,sk,.1,.925,1.035);p.put((p.z>-.03)*(p.y>1.01)*(p.y<1.075)*(1-face(p)),sk);arms(p,sk,wh,.178)
    p.put(below(p,.495)*(p.arm<.5),tr)
    p.put(below(p,.2),(214,214,217));p.put(band(p,.035,.09)*(p.z>.06),gr);p.put(band(p,.165,.2),gr);p.put(below(p,.03),(234,234,234));laces(p,gr,.1,.155)
    jaw=ss(45,32,p.c.max(1)-p.c.min(1))*(lum(p.c)>100)*(p.y>.98)*(p.y<1.17)*((p.r<.1)|(p.y>1.065))*((p.ax>.055)|(p.y<1.05));p.put(jaw,sk)
    backhair(p,hair,1.14,-.03);ears(p,sk,.192,1.215,.07);return p
def fainho():
    p=P('fainho');ho=(60,61,65);sk=(220,172,146);hair=(70,54,48);tr=(50,52,57);bl=(32,32,35);sho=(66,67,72)
    b=band(p,.5,1.085)*(p.arm<.5)*(p.r>.1)*(1-face(p))
    F=p.front(.3,.55)*band(p,.53,.74,.01)*ss(.12,.11,p.ax)
    p.put(b,ho);p.put((p.r<.097)*(p.y<1.045)*(p.ax<(p.y-.945)*1.1)*(p.y>.94),sk);p.put((p.r<.094)*(p.y>1.0)*(p.y<1.05),sk);arms(p,sk,ho,.315)
    p.put(below(p,.5)*(p.arm<.5),tr);p.put(below(p,.205),sho);p.put(below(p,.035),(222,222,224));laces(p,(112,113,119))
    p.put((p.ax<.115)*(p.y>.99)*(p.y<1.1)*(p.z<.14)*ss(135,110,lum(p.c))*((p.ax>.045)|(p.y<1.05))*((p.r<.1)|(p.y>1.035)),sk)
    clean_edges(p,hair,1.3);backhair(p,hair,1.13,-.045,.04,.14);p.put((p.y>1.335)*(p.z<.1),strands(p,hair,.14))
    p.put((p.ax>.128+.35*np.clip(1.1-p.y,0,1)*0)*(p.y>1.05)*(p.y<1.39)*(p.z>-.14)*(p.z<.11)+(p.ax>.185)*(p.y>1.05)*(p.y<1.42),bl)
    R=np.hypot(p.x,p.y-1.27);p.put((R>.225)*(p.y>1.27)*(abs(p.z+.01)<.06),bl);return p
def essency():
    p=P('essency',-.1);tee=(54,54,57);sk=(220,168,138);hair=(80,58,48);jean=(62,94,138);ch=(38,39,42);wh=(222,222,225);sho=(44,44,47);met=(96,99,106)
    p.put(below(p,.905),ch)
    wheel=(p.ax>.255)*(p.y<.36);p.put(wheel,(30,30,32));R=np.hypot(p.z+.14,p.y-.17);p.put(wheel*(R<.105),met);p.put(wheel*(R<.045),ch)
    R2=np.hypot(p.z-.22,p.y-.085);p.put(wheel*(R2<.045),met)
    # camiseta
    post=((p.z<-.30)&(p.ax>.16))|((p.ax>.2)&(p.z<-.25));nk=np.hypot(p.x,p.z+.1);cr=.935-.04*np.sqrt(np.clip(1-(p.x/.1)**2,0,1))*(p.z>-.1)
    p.put((((p.y>.545)&(p.z<.06))|((p.y>.475)&(p.z<-.1)&(p.ax<.19)))*(p.y<.97)*(p.ax<.37)*(1-post)*(1-(p.y<.74)*(p.ax>.2))*(1-(p.z>-.0)*(p.y>.915)),tee)
    # calca
    leg=((p.y>.49)&(p.y<.605)&(p.z>.0)&(p.ax<.25))|((p.y>.40)&(p.y<.6)&(p.z>.09)&(p.ax<.28)&(p.ax>.06))|((p.y>.36)&(p.y<=.5)&(p.z>.02)&(p.ax>.05)&(p.ax<.238))|((p.y>.155)&(p.y<=.36)&(p.z>.06)&(p.ax>.062)&(p.ax<.228))|((p.y>.55)&(p.y<.6)&(p.z>-.06)&(p.ax<.24))
    leg=leg*1.;p.put(leg,jean);p.put(leg*(p.y<.2),(118,150,186))
    s_=(p.y>.062)*(p.y<=.17)*(p.ax<.225)*(p.ax>.06)*(p.z>.12);p.put(s_,sho);p.put(s_*(p.y<.088),wh);p.put(s_*(p.y>.105)*(p.nz>.35)*(((p.y-.105)/.05*3%1)<.45)*(abs(p.ax-.145)<.035),wh)
    # bracos
    am=((p.ax>.245)|(p.z>-.05)*(p.ax>.2))*(p.y<.765)*(p.y>.575)*(p.z>-.2)*(1-(p.z<-.255))*(p.y>.6-.1*(p.z>.05));p.put(am*(p.y<.745),sk)
    p.put((p.x<-.25)*(p.y<.655)*(p.y>.5)*(p.z>.1),ch)
    # pescoco, alcas da cadeira e cabeca
    p.put((p.y>cr)*(p.y<.985)*(nk<.098+.1*(p.z>-.02))*(p.ax<.1)*(1-(p.z>-.01)*(p.y>.972)),sk)
    p.put((p.y>.932)*(p.y<.985)*(nk<.112)*(p.z>-.1)*(1-(p.z>-.01)*(p.y>.972)),sk);p.put((p.z<-.28)*(p.ax>.15)*(p.y<1.0),ch)
    backhair(p,hair,1.06,-.1,.04,.15);p.put((p.z>np.interp(p.ax,[.03,.05,.08,.10,.12,.14,.17],[.1,.083,.074,.054,.05,.036,.042]))*band(p,1.055,1.2)*(p.ax>.03),(40,37,38));return p
