"""Makes athletes/strides.gd: one averaged stride of real runners for each way of running, as angles for AthleteRig.

python3 athletes/make/strides.py <folder to keep the downloads in>     (needs numpy)

The recordings are from the Carnegie Mellon University motion capture library (mocap.cs.cmu.edu), "free for use in research and
commercial projects worldwide", in Bruce Hahne's BVH conversion, fetched from a public copy. They are not kept here; only the
averages made from them are.
"""
import os, sys, urllib.request
import numpy as np
U=2.54/0.45/100
def load(path):
    names=[];par=[];off=[];ch=[];stack=[];end=False
    f=open(path);
    for l in f:
        t=l.split()
        if not t: continue
        if t[0] in('ROOT','JOINT'): names.append(t[1]);par.append(stack[-1] if stack else -1);off.append(None);ch.append([]);cur=len(names)-1
        elif t[0]=='End': names.append(names[stack[-1]]+'_end');par.append(stack[-1]);off.append(None);ch.append([]);cur=len(names)-1
        elif t[0]=='{': stack.append(cur)
        elif t[0]=='}': stack.pop()
        elif t[0]=='OFFSET': off[cur]=[float(x) for x in t[1:4]]
        elif t[0]=='CHANNELS': ch[cur]=t[2:]
        elif t[0]=='MOTION': break
    n=int(f.readline().split()[1]);f.readline()
    d=np.array([[float(x) for x in f.readline().split()] for _ in range(n)])
    return names,par,np.array(off)*U,ch,d
def ax(a,ang):
    c,s=np.cos(ang),np.sin(ang);o=np.zeros_like(c);i=np.ones_like(c)
    M={'X':[i,o,o,o,c,-s,o,s,c],'Y':[c,o,s,o,i,o,-s,o,c],'Z':[c,-s,o,s,c,o,o,o,i]}[a]
    return np.stack(M,-1).reshape(-1,3,3)
def fk(path,skip=1):
    names,par,off,ch,d=load(path);d=d[skip:];n=len(d);P={};R={};k=0
    for j,nm in enumerate(names):
        r=np.tile(np.eye(3),(n,1,1));p=np.tile(off[j],(n,1))
        for c in ch[j]:
            v=d[:,k];k+=1
            if c.endswith('position'): p=p.copy();p[:,'XYZ'.index(c[0])]+=v*U
            else: r=r@ax(c[0],np.radians(v))
        if par[j]>=0:
            q=names[par[j]];p=P[q]+np.einsum('nij,nj->ni',R[q],p);r=R[q]@r
        P[nm]=p;R[nm]=r
    return P,R

SOURCE = 'https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/master/data/'
OUT_FILE = os.path.join(os.path.dirname(__file__), '..', 'strides.gd')


def fetch(clip):
    path = os.path.join(sys.argv[1], clip + '.bvh')
    if not os.path.exists(path):
        urllib.request.urlretrieve(f'{SOURCE}{int(clip.split("_")[0]):03d}/{clip}.bvh', path)
    return path

N=64
M=np.diag([-1.,1,-1])
SIDES=[('Left',-1),('Right',1)]
def roty(a): c,s=np.cos(a),np.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def yxz(R):  # godot from_euler YXZ
    x=np.arcsin(np.clip(-R[:,1,2],-1,1));y=np.arctan2(R[:,0,2],R[:,2,2]);z=np.arctan2(R[:,1,0],R[:,1,1])
    return np.degrees(np.stack([x,y,z],1))
def contacts(P,s):
    toe=P[s+'ToeBase'];v=np.linalg.norm(np.gradient(toe,axis=0)*120,axis=1)
    c=v<2.2;r=[];on=None
    for i in range(len(c)):
        if c[i] and on is None:on=i
        if not c[i] and on is not None:
            r.append([on,i-1]);on=None
    if on is not None:r.append([on,len(c)-1])
    m=[]
    for a in r:
        if m and a[0]-m[-1][1]<8: m[-1][1]=a[1]
        elif a[1]-a[0]>=4 or a[0]==0 or a[1]==len(c)-1: m.append(a)
    return m
def curves(k):
    P,R=fk(fetch(k));h=P['Hips'];n=len(h)
    # heading, smoothed
    d=h[-1]-h[0];a=np.arctan2(d[0],d[2])   # travel along +z when 0
    H=roty(-a);Q=M@H
    p={j:v@Q.T for j,v in P.items()}        # now runs along -z
    r={j:Q@v@M for j,v in R.items()}
    return p,r,n,-(p['Hips'][:,2])
def feats(k,s,side,p,r):
    hp=p['Hips'];hips=r['Hips'];ch=r['Spine1'];o={}
    e=yxz(hips);o['pitch'],o['yaw'],o['roll']=e.T
    e=yxz(np.einsum('nji,njk->nik',hips,ch));o['back'],o['twist'],o['side']=e.T
    e=yxz(np.einsum('nji,njk->nik',ch,r['Head']));o['head'],o['look'],o['tilt']=e.T
    L=np.linalg.norm(p[s+'Leg']-p[s+'UpLeg'],axis=1)+np.linalg.norm(p[s+'Foot']-p[s+'Leg'],axis=1)
    th=p[s+'Leg']-p[s+'UpLeg'];sh=p[s+'Foot']-p[s+'Leg'];ft=p[s+'ToeBase']-p[s+'Foot']
    f=lambda v:np.degrees(np.arctan2(-v[:,2],-v[:,1]))
    o['thigh']=f(th);o['knee']=f(th)-f(sh)
    o['foot']=np.degrees(np.arctan2(ft[:,1],-ft[:,2]))
    o['y']=hp[:,1]/L
    u=np.einsum('nji,nj->ni',ch,p[s+'ForeArm']-p[s+'Arm']);u/=np.linalg.norm(u,axis=1)[:,None]
    w=np.einsum('nji,nj->ni',ch,p[s+'Hand']-p[s+'ForeArm']);w/=np.linalg.norm(w,axis=1)[:,None]
    A=np.arctan2(-u[:,2],-u[:,1]);T=np.arcsin(np.clip(u[:,0],-1,1))
    o['arm']=np.degrees(A);o['wide']=side*np.degrees(T);o['elbow']=np.degrees(np.arccos(np.clip((u*w).sum(1),-1,1)))
    rr=[]
    for i in range(len(A)):
        ca,sa,ct,st=np.cos(A[i]),np.sin(A[i]),np.cos(T[i]),np.sin(T[i])
        B=np.array([[1,0,0],[0,ca,-sa],[0,sa,ca]])@np.array([[ct,-st,0],[st,ct,0],[0,0,1]])
        q=B.T@w[i];rr.append(np.arctan2(-q[0],-q[2]))
    o['aroll']=-side*np.degrees(np.unwrap(rr))
    if side>0:      # as if it were the left leg: mirror the trunk
        for c in('yaw','roll','twist','side','look','tilt'): o[c]=-o[c]
    o['across']=side*(p[s+'Foot'][:,0]-hp[:,0])
    return o,L
def strides(k):
    p,r,n,go=curves(k);out=[]
    for s,side in SIDES:
        o,L=feats(k,s,side,p,r);c=contacts(p,s)
        for a,b in zip(c,c[1:]):
            if a[0]==0: # started already down: use its end
                a0=a[1];b0=b[1];off=True
                if b[1]==n-1: continue
            else: a0,b0,off=a[0],b[0],False
            T=b0-a0;
            if T<30 or T>160: continue
            t=np.linspace(a0,b0,N,endpoint=False)
            cur={x:np.interp(t,np.arange(n),v) for x,v in o.items()}
            # join ends: spread the drift over the stride
            for x,v in o.items(): cur[x]-=(v[b0]-v[a0])*(np.arange(N)/N-0.5)
            down=((b[1]-b[0]) if off else (a[1]-a[0]))/T
            if off: # rotate so that landing is 0
                cur={x:np.roll(v,-int(round((1-down)*N))) for x,v in cur.items()}
            sp=(go[b0]-go[a0])/T*120
            out.append((sp,T/120,down,L.mean(),cur))
    return out
def gait(ks,lo=0,hi=99):
    S=[x for k in ks for x in strides(k) if lo<x[0]<hi]
    print(len(S),'strides speed %.2f time %.3f down %.2f leg %.2f'%tuple(np.mean([[x[i] for i in range(4)] for x in S],0)), 'spread',np.std([x[0] for x in S]).round(2))
    C={c:np.mean([x[4][c] for x in S],0) for c in S[0][4]}
    # keep the first harmonics only
    H={}
    for c,v in C.items():
        F=np.fft.rfft(v);F[9 if c in('foot','knee','thigh') else 6:]=0;H[c]=np.fft.irfft(F,N)
    return np.mean([[x[i] for i in range(4)] for x in S],0),H
G = {'walk': gait([f'35_{i:02d}' for i in range(1, 17)]), 'jog': gait([f'35_{i}' for i in range(17, 27)]),
     'run': gait([f'09_{i:02d}' for i in range(1, 12)]), 'hard': gait(['127_08'])}
OUT=80
p=np.arange(OUT)/OUT
def at(v,q): return np.interp(np.mod(q,1)*N,np.arange(N+1),np.append(v,v[0]))
def harm(v,k):
    F=np.fft.rfft(v);F[k:]=0;return np.fft.irfft(F,len(v))
def warp(dc,dg):      # phase in the capture for a phase in the game: contact to contact, swing to swing, without a corner
    x=np.array([0,dg,1]);y=np.array([0,dc,1]);s=[dc/dg,(1-dc)/(1-dg)]
    m=2*s[0]*s[1]/(s[0]+s[1]);q=np.where(p<dg,p/dg,(p-dg)/(1-dg))
    h=np.where(p<dg,dg,1-dg);a=np.where(p<dg,0,dc);b=np.where(p<dg,dc,1)
    return (2*q**3-3*q**2+1)*a+(q**3-2*q**2+q)*h*m+(-2*q**3+3*q**2)*b+(q**3-q**2)*h*m
CH=['f','y','foot','bounce','pitch','yaw','roll','back','twist','side','head','look','arm','wide','aroll','elbow']
def make(name,dg,thigh=1.,knee=1.,arm=1.,arm_c=0.,elbow=1.,src=None,flat=21.,land=0.,bounce=1.,lift=0.,fold=0.):
    m,c=G[name];dc=m[2];w=warp(dc,dg);sh=p+(dc-dg)/2;o={}
    c=dict(c);
    if src:
        c2=G[src][1];m2=G[src][0]
        for k in('arm','aroll','elbow'): c[k]=c2[k]
        q=warp(m2[2],dg);th=0.5*at(c['thigh'],w)*1.05+0.5*at(c2['thigh'],q)
    else: th=at(c['thigh'],w)
    th=th*thigh;kn=np.maximum(at(c['knee'],w)*knee,3)
    bump=lambda at_,wide: np.exp(-((p-at_)/wide)**2)      # sprinters lift the knee higher and fold the heel up under the hip
    th=th+lift*bump(.70,.13);kn=kn+lift*.9*bump(.70,.12)+fold*bump(.50,.13)
    a,b=.492,.508;t=np.radians(th);s=np.radians(th-kn)
    o['f']=harm(a*np.sin(t)+b*np.sin(s),10);o['y']=harm(-(a*np.cos(t)+b*np.cos(s)),10)
    ft=at(c['foot'],w)+flat
    ft=ft+land*np.maximum(0,np.cos(2*np.pi*p))**4
    o['foot']=harm(ft,12)
    y=at(c['y'],sh);y=y-y.mean();o['bounce']=bounce*(y+np.roll(y,OUT//2))/2
    for k in('pitch','back','head'):
        v=at(c[k],sh);v=v-v.mean();o[k]=(v+np.roll(v,OUT//2))/2
    for k in('yaw','roll','twist','side','look'):
        v=at(c[k],sh);o[k]=(v-np.roll(v,OUT//2))/2
    v=at(c['arm'],sh);o['arm']=(v-v.mean())*arm+v.mean()+arm_c
    v=at(c['elbow'],sh);o['elbow']=(v-v.mean())*elbow+v.mean()
    for k in('wide','aroll'): o[k]=at(c[k],sh)
    return np.stack([o[k] for k in CH],1)
T=[('WALK',make('walk',.66,flat=17,land=-8,bounce=1)),
   ('JOG',make('jog',.37,flat=24,arm=1.1,arm_c=4)),
   ('RUN',make('run',.30,flat=21,thigh=1.08,arm=1.15,arm_c=2)),
   ('SPRINT',make('run',.21,flat=20,thigh=1.3,knee=1.18,src='hard',arm=1.42,arm_c=11,land=-12,bounce=.62,lift=15,fold=8)),
   ('DRIVE',make('hard',.36,flat=20,land=-10,arm=1.1,arm_c=8,bounce=.6))]
SC=[1000,1000,10,1000]+[10]*12
with open(OUT_FILE,'w') as f:
    f.write('''class_name AthleteStrides
extends RefCounted
## One stride of real runners, measured by motion capture and averaged over many steps. Made by athletes/make/strides.py; do not edit.
## The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
## Walk: 88 strides of subject 35. Jog: 24 of subject 35. Run: 22 of subject 09. Drive: subject 127 leaning into a hard start.
## Sprint: nobody there sprints flat out, so it is the run of subject 09 with the arms of 127, stretched to what is measured on sprinters
## (thigh within 20 degrees of level, knee bent about 135, elbow well behind the back).
##
## ROWS moments of a stride, which begins as the left foot lands; the right side is half a stride later. In each row, whole numbers:
## the ankle ahead of the hip joint and above it (thousandths of the leg), the foot's pitch (tenths of a degree), rise of the hips
## (thousandths of the leg), then tenths of a degree: pitch, yaw, roll, back, twist, side, head, look, arm, wide, roll of the arm, elbow.

const ROWS := %d
const WIDE := %d
'''%(OUT,len(CH)))
    for n,t in T:
        t=np.round(t*SC).astype(int)
        f.write(f'const {n} := [\n'+',\n'.join('\t'+', '.join(map(str,r)) for r in t)+']\n')
