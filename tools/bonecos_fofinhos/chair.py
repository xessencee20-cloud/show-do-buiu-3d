"""senta o Essency e monta a cadeira motorizada"""
import json,numpy as np
d=np.load('w_essency.npz');o={k:np.array(v) for k,v in json.load(open('out/essency.json')).items()};meta=json.load(open('o_essency.json'))
V=d['w'].copy();N=d['nn'].copy();U=np.load('o_essency.npz')['U'];F=d['f'];i4,w4=d['i4'],d['w4']
from make import BN
par=dict(Spine='Hips',Spine1='Spine',Spine2='Spine1',Neck='Spine2',Head='Neck')
for s in('Left','Right'):par.update({s+'Shoulder':'Spine2',s+'Arm':s+'Shoulder',s+'ForeArm':s+'Arm',s+'Hand':s+'ForeArm',s+'UpLeg':'Hips',s+'Leg':s+'UpLeg',s+'Foot':s+'Leg'})
def R(ax,a):
    a=np.radians(a);c,s=np.cos(a),np.sin(a);return np.array({'x':[[1,0,0],[0,c,-s],[0,s,c]],'y':[[c,0,s],[0,1,0],[-s,0,c]],'z':[[c,-s,0],[s,c,0],[0,0,1]]}[ax])
Q={'Hips':R('x',-4),'Head':R('x',3)}
for s,g in(('Left',1),('Right',-1)):
    Q[s+'UpLeg']=R('y',g*5)@R('x',-82);Q[s+'Leg']=R('x',80);Q[s+'Foot']=R('x',4)
    Q[s+'Arm']=R('z',-g*8)@R('x',-10);Q[s+'ForeArm']=R('y',-g*4)@R('x',-58)@R('z',-g*14);Q[s+'Hand']=R('x',-10)
G={}
def gl(b):
    if b in G:return G[b]
    q=Q.get(b,np.eye(3));j=o[b]
    if b in par:A,t=gl(par[b]);r=(A@q,A@j+t-A@q@j)
    else:r=(q,j-q@j)
    G[b]=r;return r
A=np.stack([gl(b)[0] for b in BN]);T=np.stack([gl(b)[1] for b in BN])
v=np.zeros_like(V);n=np.zeros_like(N)
for k in range(4):
    v+=w4[:,k,None]*(np.einsum('nij,nj->ni',A[i4[:,k]],V)+T[i4[:,k]]);n+=w4[:,k,None]*np.einsum('nij,nj->ni',A[i4[:,k]],N)
n/=np.linalg.norm(n,axis=1,keepdims=True)
hip=(G['LeftUpLeg'][0]@o['LeftUpLeg']+G['LeftUpLeg'][1]);foot=v[:,1].min();lift=.085-foot;v[:,1]+=lift
hy=hip[1]+lift;print('quadril',hy,'topo',v[:,1].max(),'pe z',v[v[:,1]<.15][:,2].max());hd=G['RightHand'][0]@o['RightHand']+G['RightHand'][1];hd[1]+=lift;print('mao',hd)
P=[v];NN=[n];UU=[U];FF=[F];off=[len(v)]
sw=meta['sw']
def add(p,nn,f,c):
    FF.append(f+off[0]);P.append(p);NN.append(nn);UU.append(np.tile([sw[0],sw[1]+sw[2]*c],(len(p),1)));off[0]+=len(p)
def grid(nu,nv):
    f=[]
    for i in range(nv):
        for j in range(nu):a=i*(nu+1)+j;f+=[[a,a+1,a+nu+1],[a+1,a+nu+2,a+nu+1]]
    return np.array(f)
def box(c,h,r,col,rx=0.,ry=0.):
    nu,nv=28,16;t,p=np.meshgrid(np.linspace(0,2*np.pi,nu+1),np.linspace(0,np.pi,nv+1));t=t+1e-3;s=np.stack([np.sin(p)*np.cos(t),np.cos(p),np.sin(p)*np.sin(t)],-1).reshape(-1,3)
    h=np.array(h);r=min(r,*h);q=s*r+np.sign(np.round(s,5))*(h-r);M=R('y',ry)@R('x',rx);fix(q@M.T+np.array(c),s@M.T,grid(nu,nv),col)
def fix(p,s,f,col):
    fn=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]]);b=(fn*s[f].mean(1)).sum(1)>0;f=f.copy();f[b]=f[b][:,::-1];f=f[np.linalg.norm(fn,axis=1)>1e-10];add(p,s,f,col)
def lathe(c,prof,col,ax='x',nu=36):
    pr=np.array(prof);t=np.linspace(0,2*np.pi,nu+1);d_=np.gradient(pr,axis=0);nr=np.stack([d_[:,1],-d_[:,0]],1);nr/=np.linalg.norm(nr,axis=1,keepdims=True)+1e-9
    def rot(a):
        r,x=a[:,0,None],a[:,1,None];X=np.broadcast_to(x,(len(a),nu+1));Y=r*np.cos(t);Z=r*np.sin(t)
        return np.stack({'x':[X,Y,Z],'y':[Y,X,Z]}[ax],-1).reshape(-1,3)
    p=rot(pr);s=rot(nr)
    if (s*(p-p.mean(0))).sum()<0:s=-s
    fix(p+np.array(c),s,grid(nu,len(pr)-1),col)
def wheel(c,r,w):
    lathe(c,[(r*.62,-w*.8),(r*.86,-w),(r*.97,-w*.72),(r,0),(r*.97,w*.72),(r*.86,w),(r*.62,w*.8)],4)
    lathe(c,[(.001,-w*.62),(r*.25,-w*.72),(r*.60,-w*.55),(r*.66,-w*.8)],3);lathe(c,[(.001,w*.62),(r*.25,w*.72),(r*.60,w*.55),(r*.66,w*.8)],3);lathe(c,[(.001,-w*.86),(r*.17,-w*.80),(r*.2,-w*.6)],2);lathe(c,[(.001,w*.86),(r*.17,w*.80),(r*.2,w*.6)],2)
sy=hy-.085;AY=hd[1]-.062
box((0,sy-.035,.03),(.235,.045,.215),.035,0);box((0,sy-.085,.03),(.22,.018,.2),.015,1)
box((0,sy+.20,-.165),(.215,.27,.045),.04,0,rx=-6);box((0,sy+.20,-.212),(.19,.24,.016),.014,1,rx=-6);box((0,sy+.40,-.235),(.09,.022,.012),.01,2,rx=-6)
box((0,.155,-.05),(.16,.075,.19),.04,1);box((0,.20,.13),(.15,.022,.05),.02,2);box((0,.155,-.25),(.11,.05,.03),.025,0)
for s in(-1,1):
    wheel((s*.235,.135,-.10),.135,.042);wheel((s*.255,.07,.15),.07,.028);wheel((s*.17,.06,-.30),.06,.024)
    box((s*.20,.15,.17),(.014,.06,.014),.012,3);box((s*.235,.235,-.06),(.05,.012,.13),.012,2)
    box((s*.262,AY,.04),(.040,.022,.17),.02,0);box((s*.262,(AY+sy)/2-.03,-.06),(.014,(AY-sy)/2+.03,.018),.013,3)
    box((s*.13,.074,.215),(.075,.011,.095),.01,1);box((s*.045,.17,.20),(.012,.10,.012),.011,3,rx=-10)
box((-.262,AY+.03,.235),(.032,.02,.04),.016,1);lathe((-.262,AY+.045,.245),[(.001,.065),(.014,.060),(.018,.045),(.010,.03),(.006,0)],2,'y',18);box((-.262,AY+.052,.215),(.012,.004,.006),.003,5)
v=np.concatenate(P);n=np.concatenate(NN);u=np.concatenate(UU);f=np.concatenate(FF);v[:,1]-=v[:,1].min()
for k,a,t in(('v',v,np.float32),('n',n,np.float32),('u',u,np.float32),('i',f,np.int32)):a.astype(t).copy().tofile(f'out/essencyc.{k}')
import shutil;shutil.copy('o_essency.png','o_essencyc.png');json.dump(dict(h=float(v[:,1].max())),open('out/essencyc.json','w'));print('altura',v[:,1].max(),len(f))
# esqueleto: o corpo segue os ossos na pose sentada; a cadeira inteira é rígida no quadril
yo=lift-(np.concatenate(P)[:,1].min());nc=len(v)-len(V);Bi=np.concatenate([i4,np.zeros((nc,4),int)]);Bw=np.concatenate([w4,np.tile([1.,0,0,0],(nc,1))])
Bi.astype(np.int32).copy().tofile('out/essencyc.b');Bw.astype(np.float32).copy().tofile('out/essencyc.w')
json.dump(dict(h=float(v[:,1].max()),pais={b:par.get(b,'') for b in BN},juntas={b:[float(x) for x in gl(b)[0]@o[b]+gl(b)[1]+[0,yo,0]] for b in BN}),open('out/essencyc.json','w'))
