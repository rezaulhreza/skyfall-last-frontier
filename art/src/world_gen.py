"""Generates the island: heightfield, breakable shards, splat weights, buildings, scatter. Writes data/world.bin + data/world.json."""
import numpy as np, json, os, math
from PIL import Image
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..'); rng=np.random.default_rng(2077); S=2.0
def vnoise(x,z,seed):
    xi=np.floor(x).astype(np.int64); zi=np.floor(z).astype(np.int64); u=x-xi; v=z-zi; u=u*u*(3-2*u); v=v*v*(3-2*v)
    def h(a,b): n=(a*374761393+b*668265263+seed*1274126177)&0x7fffffff; n=((n^(n>>13))*1274126177)&0x7fffffff; return ((n^(n>>16))&0xffff)/65535.
    return (h(xi,zi)*(1-u)+h(xi+1,zi)*u)*(1-v)+(h(xi,zi+1)*(1-u)+h(xi+1,zi+1)*u)*v
def fbm(x,z,f,o=4,seed=0): return sum((vnoise(x*f*2**i+17.3*i,z*f*2**i-9.1*i,seed+i)-.5)*.5**i for i in range(o))
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
# ---- regions: name, centre, flat radius, blend radius, level (3 m storeys)
REG=[('Sunspire City',0,62,58,30,2),('The Core',2,-28,21,18,3),('Observatory',98,-86,24,56,8),('Cloud Gardens',-98,-92,30,40,3),('Copper Canyon',122,44,34,26,2),('Driftwood Bay',-116,66,20,30,1),('Rustwater Farms',10,-148,30,26,2)]
ROADS=[[(0,20),(2,-10)],[(2,-48),(6,-90),(10,-125)],[(24,-32),(64,-56),(82,-74)],[(-20,-34),(-58,-62),(-88,-84)],[(56,58),(84,52),(108,46)],[(-56,64),(-82,66),(-100,66)],[(112,16),(124,-24),(110,-66)],[(-112,42),(-122,0),(-106,-62)],[(0,118),(-6,150)],[(30,-150),(70,-130),(94,-104)],[(-20,-146),(-60,-124),(-84,-104)]]
def seg(x,z,pts):
    d=np.full(x.shape,1e9)
    for a,b in zip(pts[:-1],pts[1:]):
        a=np.array(a,float);b=np.array(b,float); e=b-a; t=np.clip(((x-a[0])*e[0]+(z-a[1])*e[1])/(e@e),0,1); d=np.minimum(d,np.hypot(x-a[0]-e[0]*t,z-a[1]-e[1]*t))
    return d
LAKE=(-132,84,27.); POND=(-116,-112,13.); WL_LAKE=1.7; WL_POND=8.0
def main_mask(x,z):
    a=np.arctan2(z,x); r=np.hypot(x,z); return 1-r/(178+16*np.sin(a*3+.6)+9*np.sin(a*5+2)+26*fbm(x,z,.018,3,40)) 
def height(x,z):
    h=5.2+13*fbm(x,z,.011,4,3)+3.2*fbm(x,z,.045,3,9)
    red=ss(74,46,np.hypot(x-122,z-44)); h=h+red*(np.round(6*np.clip(fbm(x,z,.03,3,21)+.25,0,1))*1.6)
    for n,cx,cz,r0,r1,l in REG:
        d=np.maximum(np.abs(x-cx)/1.0,np.abs(z-cz)*1.18) if n=='Sunspire City' else np.hypot(x-cx,z-cz); w=1-ss(r0,r0+r1,d); h=h*(1-w)+3*l*w
    rd=np.min([seg(x,z,p) for p in ROADS],0); 
    for (cx,cz,r),wl,dep in((LAKE,WL_LAKE,5.0),(POND,WL_POND,2.6)):
        d=np.hypot((x-cx),(z-cz)*1.15)+5*fbm(x,z,.05,2,5); w=1-ss(r*.55,r*1.25,d); h=h*(1-w)+(wl-dep)*w; b=ss(r*1.7,r*1.2,d)*(1-w); h=h*(1-b)+np.maximum(h,wl+.25)*b
    return h,rd,red
out={'chunks':[],'arrays':{}}; blob=bytearray()
def put(a):
    a=np.ascontiguousarray(a); o=len(blob); blob.extend(a.tobytes()); return [o,a.nbytes]
shards=[]
def island(x0,z0,N,maskf,heightf,seeds,depth,kind):
    global shards
    gx,gz=np.meshgrid(x0+np.arange(N)*S,z0+np.arange(N)*S); m=maskf(gx,gz); h,rd,red=heightf(gx,gz)
    qx=gx[:-1,:-1]+S/2; qz=gz[:-1,:-1]+S/2; solid=(m[:-1,:-1]>0)&(m[1:,:-1]>0)&(m[:-1,1:]>0)&(m[1:,1:]>0)
    jx=qx+7*fbm(qx,qz,.05,3,60)*2; jz=qz+7*fbm(qx,qz,.05,3,70)*2
    dd=np.stack([np.hypot(jx-a,jz-b) for a,b in seeds]); sid=np.where(solid,dd.argmin(0),-1)
    # remove stray cells: keep majority of 4-neighbours twice
    for _ in range(2):
        P=np.pad(sid,1,constant_values=-1); nb=np.stack([P[:-2,1:-1],P[2:,1:-1],P[1:-1,:-2],P[1:-1,2:]]); same=(nb==sid).sum(0); sid=np.where((sid>=0)&(same<=1)&(nb.max(0)>=0),np.sort(nb,0)[2],sid); sid=np.where(solid,sid,-1)
    # pull the outer rim onto a smooth contour
    P=np.pad(sid,1,constant_values=-1); vs=np.stack([P[:-1,:-1],P[1:,:-1],P[:-1,1:],P[1:,1:]]); rim=(vs>=0).any(0)&(vs<0).any(0)
    gzm,gxm=np.gradient(m,S); g2=gxm**2+gzm**2+1e-9; sh=np.clip((m-.004)/g2,-40,40); X=gx-np.where(rim,np.clip(gxm*sh,-S*1.3,S*1.3),0); Z=gz-np.where(rim,np.clip(gzm*sh,-S*1.3,S*1.3),0)
    h,rd,red=heightf(X,Z); edge=ss(0,.10,m); h=h-(1-edge)*.9+0*h
    bot=-9-depth*np.clip(m,0,1)**.55*(.75+.9*fbm(X,Z,.03,4,80)+.25*np.abs(fbm(X,Z,.08,3,90))*3)-6*np.abs(fbm(X,Z,.13,2,95))
    if kind=='islet': bot=h-2.2-depth*np.clip(m,0,1)**.8*(.95+.9*fbm(X,Z,.10,3,80))-3*np.abs(fbm(X,Z,.2,2,95)) # tapers to a hanging point
    # normals + slope
    dz,dx=np.gradient(h,S); nrm=np.stack([-dx,np.ones_like(h),-dz],-1); nrm/=np.linalg.norm(nrm,axis=-1,keepdims=True); slope=1-nrm[...,1]
    cav=np.clip(.5+(sum(np.roll(h,s,a) for s in(-2,2) for a in(0,1))/4-h)*-.35,0,1)
    n1=fbm(X,Z,.09,3,33)
    rock=np.clip(ss(.13,.26,slope+n1*.10)+ss(.05,.0,m+n1*.05)*.8,0,1); soil=np.clip(ss(4.6,.4,rd+n1*3.0),0,1)*(1-rock)
    sand=np.zeros_like(h); pave=np.zeros_like(h)
    if kind=='main':
        for (cx,cz,r),wl in((LAKE,WL_LAKE),(POND,WL_POND)): sand=np.maximum(sand,ss(1.6,.5,h-wl+n1)*ss(r*2.0,r*1.4,np.hypot(X-cx,Z-cz)))
        d=np.maximum(np.abs(X),np.abs(Z-62)*1.18); pave=np.maximum(pave,ss(60,54,d+n1*4)); pave=np.maximum(pave,ss(18,12.5,np.hypot(X-2,Z+28)+n1*3)); pave=np.maximum(pave,ss(21,15.5,np.hypot(X-98,Z+86)+n1*3)); sand=np.maximum(sand,red*.85*(1-rock))
    W=np.stack([soil,rock,sand,pave],-1); W[...,0]*=(1-pave); W[...,2]*=(1-pave)*(1-soil); W[...,1]*=(1-pave)
    wet=np.zeros_like(h) if kind!='main' else np.clip(ss(1.2,-.2,np.minimum(np.where(np.hypot(X-LAKE[0],Z-LAKE[1])<48,h-WL_LAKE,9),np.where(np.hypot(X-POND[0],Z-POND[1])<26,h-WL_POND,9))),0,1)
    C8=(np.clip(W,0,1)*255).astype(np.uint8); edgev=((vs.max(0)!=vs.min(0))*1.).astype(np.float32); U2=np.stack([red,edgev],-1).astype(np.float32)
    base=len(shards)
    for k in range(len(seeds)):
        q=sid==k
        if q.sum()<6: shards.append(None); continue
        jj,ii=np.nonzero(q); a=jj*N+ii; b=a+1; c=a+N; d=c+1; cc=np.array([qx[q].mean(),0,qz[q].mean()]); cy=float(h.ravel()[a].mean()); org=np.array([cc[0],cy,cc[2]])
        used,inv=np.unique(np.stack([a,b,c,d]),return_inverse=True); inv=inv.reshape(4,-1); ta,tb,tc,td=inv
        # split quads along the flatter diagonal
        H=h.ravel(); fl=np.abs(H[a]-H[d])<np.abs(H[b]-H[c]); T=np.where(fl[:,None],np.stack([ta,tb,td,ta,td,tc],1),np.stack([ta,tb,tc,tb,td,tc],1)).reshape(-1)
        top=np.stack([X.ravel()[used],H[used],Z.ravel()[used]],-1)
        rec=dict(id=len(shards),kind=kind,origin=org.tolist(),area=float(q.sum()*S*S)); 
        rec['top']=dict(v=put((top-org).astype(np.float32)),n=put(nrm.reshape(-1,3)[used].astype(np.float32)),c=put(C8.reshape(-1,4)[used]),u=put(U2.reshape(-1,2)[used]),i=put(T.astype(np.int32)))
        # borders: walk each quad edge whose neighbour differs
        E=[];In=[]
        PS=np.pad(sid,1,constant_values=-1)
        for (dj,di,p,qn) in((-1,0,0,1),(1,0,3,2),(0,-1,2,0),(0,1,1,3)):
            o=PS[jj+1+dj,ii+1+di]; mk=o!=k; v4=np.stack([a,b,c,d]); E.append(np.stack([v4[p][mk],v4[qn][mk]],-1)); In.append(o[mk]>=0)
        E=np.concatenate(E); In=np.concatenate(In); B=bot.ravel(); rings=7
        def wall(E,inner):
            uv,iv=np.unique(E,return_inverse=True); iv=iv.reshape(-1,2); n=len(uv); t=np.linspace(0,1,rings)[:,None]; px=X.ravel()[uv]; pz=Z.ravel()[uv]; y=H[uv][None]*(1-t)+B[uv][None]*t
            gx_=-gxm.ravel()[uv]; gz_=-gzm.ravel()[uv]; gl=np.hypot(gx_,gz_)+1e-9; o=(np.sin(t*9+px*.21+pz*.17)*.5+3.2*fbm(px[None]+y*.9,pz[None]-y*.7,.12,3,99))*np.sin(np.clip(t,0,1)*math.pi)**.6*(1.5 if not inner else 0)-t*(2.2 if not inner else 0)
            V=np.stack([px[None]+gx_/gl*o,y,pz[None]+gz_/gl*o],-1).reshape(-1,3); I=[]
            for r in range(rings-1): p,q_=iv[:,0]+r*n,iv[:,1]+r*n; I.append(np.stack([p,p+n,q_,q_,p+n,q_+n],1))
            return V,np.concatenate(I).reshape(-1),uv
        vv=[];ii_=[];o=0
        if (~In).any():
            V,I,uv=wall(E[~In],False); vv.append(V); ii_.append(I+o); o+=len(V)
        Vb=np.stack([X.ravel()[used],B[used],Z.ravel()[used]],-1); Tb=T.reshape(-1,3)[:,::-1].reshape(-1)
        vv.append(Vb); ii_.append(Tb+o)
        def nor(V,I): t=I.reshape(-1,3); f=np.cross(V[t[:,2]]-V[t[:,0]],V[t[:,1]]-V[t[:,0]]); n=np.zeros_like(V); [np.add.at(n,t[:,k_],f) for k_ in range(3)]; return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
        V=np.concatenate(vv); I=np.concatenate(ii_); rec['side']=dict(v=put((V-org).astype(np.float32)),n=put(nor(V,I).astype(np.float32)),i=put(I.astype(np.int32)))
        if In.any(): V,I,_=wall(E[In],True); rec['inner']=dict(v=put((V-org).astype(np.float32)),n=put(nor(V,I).astype(np.float32)),i=put(I.astype(np.int32)))
        nb=set(); 
        for (dj,di) in((-1,0),(1,0),(0,-1),(0,1)): o_=PS[jj+1+dj,ii+1+di]; nb|=set((o_[(o_>=0)&(o_!=k)]+base).tolist())
        rec['near']=sorted(int(x) for x in nb); shards.append(rec)
    return dict(X=X,Z=Z,h=h,sid=np.where(sid>=0,sid+base,-1),W=W,nrm=nrm,red=red,rd=rd,m=m,x0=x0,z0=z0,N=N,wet=wet)
# main seeds: region centres first, then blue-noise fill
seeds=[(0,62),(2,-28),(98,-86),(-98,-92),(122,44),(-104,60),(10,-148),(-36,40),(36,40),(-36,88),(36,88)]
t=0
while t<6000:
    p=rng.uniform(-190,190,2); t+=1
    if main_mask(*p[:,None])[0]>.03 and min(math.hypot(p[0]-a,p[1]-b) for a,b in seeds)>42: seeds.append(tuple(p))
M=island(-204,-204,205,main_mask,height,seeds,58,'main'); nmain=len(shards)
ISL=[(-214,-20,19,14,'a'),(208,-34,17,22,'b'),(62,206,18,9,'c'),(-70,-216,16,18,'d'),(196,150,20,12,'e'),(6,-24,11,46,'sky')]
G=[M]
for cx,cz,r,y,n in ISL:
    G.append(island(cx-r-8-(cx-r-8)%2,cz-r-8-(cz-r-8)%2,int((2*r+20)//2),lambda x,z,cx=cx,cz=cz,r=r:1-np.hypot(x-cx,z-cz)/(r*(1+.5*fbm(x,z,.07,2,int(r)))),lambda x,z,y=y:(y+3*fbm(x,z,.05,3,6),np.full(x.shape,99.),np.zeros(x.shape)),[(cx,cz)],r*1.1,'islet'))
def at(x,z):
    for g in G if False else [M]+G[1:]:
        fx=(x-g['x0'])/S; fz=(z-g['z0'])/S; i=int(fx);j=int(fz)
        if 0<=i<g['N']-1 and 0<=j<g['N']-1 and g['sid'][j,i]>=0:
            u=fx-i;v=fz-j; h=g['h']; return (h[j,i]*(1-u)+h[j,i+1]*u)*(1-v)+(h[j+1,i]*(1-u)+h[j+1,i+1]*u)*v,int(g['sid'][j,i]),g,j,i
    return None
# ---- buildings on the global 4 m grid (cell i spans 4i+.5 .. 4i+4.5)
bld=[]; occ=set()
PAL=[[.97,.90,.78],[.96,.72,.60],[.95,.80,.52],[.70,.86,.84],[.93,.60,.50],[.86,.82,.93],[.98,.95,.90],[.62,.78,.86]]; ROOF=[[.86,.38,.22],[.10,.52,.56],[.84,.46,.24],[.16,.42,.62],[.90,.34,.30]]
def b(i,j,w,d,f,lvl,roof,c=None,r=None,kind='house'):
    for a in range(i-1,i+w+1):
        for e in range(j-1,j+d+1): occ.add((a,e))
    bld.append(dict(i=i,j=j,w=w,d=d,floors=f,level=lvl,roof=roof,color=c or PAL[rng.integers(len(PAL))],trim=r or ROOF[rng.integers(len(ROOF))],seed=int(rng.integers(1e6)),kind=kind))
lots=[(gx,gz) for gz in range(4) for gx in range(5) if not(gx==2 and gz in(1,2))]
for gx,gz in lots:
    w=int(rng.choice([2,3,3,4])); d=int(rng.choice([2,2,3])); f=int(rng.choice([1,2,2,3])); i=-14+gx*6+int(rng.integers(0,6-w)) ; j=4+gz*6+int(rng.integers(0,5-d)); roof='flat'
    if w==2 and d==2: roof=rng.choice(['tile8','dome8','flat'])
    elif rng.random()<.35: roof='tower'
    b(i,j,w,d,f,2,str(roof))
for _ in range(900):
    if len(bld)>=34: break
    w,d=[(2,2),(2,3),(3,2),(2,2)][rng.integers(4)]; i=int(rng.integers(-14,15-w)); j=int(rng.integers(4,27-d))
    if any((a,e) in occ for a in range(i-1,i+w+1) for e in range(j-1,j+d+1)) or (abs(i+w/2)<6 and 11<j+d/2<20): continue
    b(i,j,w,d,int(rng.choice([1,2,2,3])),2,str(rng.choice(['tile8','dome8','tower','flat'])) if (w,d)==(2,2) else str(rng.choice(['flat','tower'])))
for i,j,w,d,f,rf in((26,6,3,2,1,'flat'),(34,8,2,2,2,'tile8'),(27,14,2,3,1,'flat'),(34,14,2,2,1,'tile8')): b(i,j,w,d,f,2,rf,[.90,.70,.52],[.80,.40,.24],'mine')
for i,j,w,d,f,rf in((-26,10,2,2,1,'tile8'),(-24,17,3,2,1,'flat'),(-27,23,2,2,2,'tile8') ): b(i,j,w,d,f,1,rf,[.80,.62,.44],[.12,.48,.52],'wood')
for i,j,w,d,f,rf in((-2,-41,4,2,1,'flat'),(6,-39,2,2,2,'tile8'),(-7,-36,2,2,1,'tile8')): b(i,j,w,d,f,2,rf,[.92,.50,.38],[.52,.30,.22],'barn')
for i,j,w,d,f,rf in((-28,-22,2,2,1,'dome8'),(-20,-26,2,2,1,'dome8')): b(i,j,w,d,f,3,rf,[.96,.94,.90],[.20,.62,.60],'temple')
for x in bld: # sink level to the real pad when the ground differs
    c=at(4*x['i']+.5+2*x['w'],4*x['j']+.5+2*x['d']); x['ground']=c[0] if c else None; x['shard']=c[1] if c else -1
bld=[x for x in bld if x['ground'] is not None and abs(x['ground']-3*x['level'])<.5]
def clear(x,z,pad=1.5):
    for q in bld:
        if 4*q['i']+.5-pad<x<4*(q['i']+q['w'])+.5+pad and 4*q['j']+.5-pad<z<4*(q['j']+q['d'])+.5+pad: return False
    return not any(math.hypot(x-lx,z-lz)<r+pad for lx,lz,r in keep)
keep=[(2,-28,11),(98,-86,11),(0,62,5),(-90,92,4)]; items=[]
def put_item(t,x,z,rot=None,s=1.,dy=0.,**k):
    a=at(x,z)
    if a is None: return False
    items.append(dict(t=t,p=[round(x,2),round(float(a[0]+dy),3),round(z,2)],r=round(float(rng.uniform(0,6.283) if rot is None else rot),3),s=round(float(s),3),sh=a[1],**k)); return True
# landmarks
put_item('core',2,-28,0); put_item('observatory',98,-86,0); put_item('fountain',0.5,62.5,0); put_item('lighthouse',-90,92,0); put_item('crane',140,30,.6); put_item('tank',100,66); put_item('turbine',-22,-160,.4); put_item('turbine',40,-160,.2); put_item('turbine',58,-140,.5); put_item('gate',0,14,0); put_item('gate',-60,64,math.pi/2)
put_item('rock_arch',112,20,.4,1.3); 
for cx,cz,r,y,n in ISL: put_item('crystal',cx,cz,s=1.6); put_item('pine_b',cx+r*.4,cz-r*.3); put_item('chest',cx-2.5,cz+2,rare=1); put_item('rock_b',cx-r*.5,cz-r*.2,s=.8)
def scatter(t,n,cond,s=(.85,1.25),gap=3.,dy=-.05,tries=60):
    k=0
    for _ in range(n*tries):
        if k>=n: break
        x,z=rng.uniform(-196,196,2); a=at(x,z)
        if a is None or not clear(x,z,gap*.6): continue
        g,j,i=a[2:]; f=dict(x=x,z=z,h=a[0],W=g['W'][j,i],up=g['nrm'][j,i,1],red=g['red'][j,i],rd=g['rd'][j,i],wet=g['wet'][j,i],m=g['m'][j,i])
        if not cond(f) or any(math.hypot(x-q['p'][0],z-q['p'][2])<gap for q in items[-240:]): continue
        put_item(t,x,z,s=rng.uniform(*s),dy=dy); k+=1
D=lambda f,cx,cz:math.hypot(f['x']-cx,f['z']-cz); gr=lambda f:f['W'].sum()<.35 and f['wet']<.05 and f['up']>.86
scatter('blossom',34,lambda f:gr(f) and D(f,-98,-92)<56,(.9,1.5),5); scatter('gold_tree',26,lambda f:gr(f) and (D(f,10,-148)<60 or D(f,60,-70)<34),(.9,1.4),6); scatter('cypress',40,lambda f:gr(f) and (D(f,0,62)<92 or D(f,98,-86)<60),(.85,1.4),4)
scatter('pine_a',36,lambda f:gr(f) and f['red']<.1 and f['m']>.05,(.9,1.5),6); scatter('pine_b',26,lambda f:gr(f) and f['red']<.1,(.9,1.5),6); scatter('olive',44,lambda f:gr(f) and f['red']<.2,(.8,1.4),5)
scatter('spire_a',7,lambda f:f['red']>.6 and f['up']>.8 and D(f,122,44)>24,(.8,1.3),14); scatter('spire_b',8,lambda f:f['red']>.4 and f['up']>.75 and D(f,122,44)>22,(.7,1.3),12); scatter('rock_red',26,lambda f:f['red']>.3,(.5,1.3),6,-.3)
scatter('rock_b',30,lambda f:f['red']<.1 and f['W'][3]<.1 and f['rd']>5,(.6,1.4),7,-.3); scatter('rock_a',50,lambda f:f['red']<.2 and f['W'][3]<.1 and f['rd']>4,(.6,1.5),4,-.2); scatter('crystal',30,lambda f:f['W'][3]<.2 and f['rd']>6 and f['wet']<.1 and f['m']>.04,(.8,1.4),16)
scatter('bush',150,lambda f:gr(f),(.8,1.6),2); scatter('bush_flower',90,lambda f:gr(f) and f['red']<.1,(.8,1.5),2)
# street dressing
for q in bld:
    x0,z0=4*q['i']+.5,4*q['j']+.5; x1,z1=x0+4*q['w'],z0+4*q['d']
    for _ in range(3 if q['kind']=='house' else 4):
        side=rng.integers(4); u=rng.uniform(.15,.85); o=rng.uniform(1.1,1.7); x,z,r=((x0+u*(x1-x0),z0-o,0),(x0+u*(x1-x0),z1+o,math.pi),(x0-o,z0+u*(z1-z0),math.pi/2),(x1+o,z0+u*(z1-z0),-math.pi/2))[side]
        put_item(str(rng.choice(['planter','bench','crate','barrel','planter'] if q['kind']=='house' else ['crate','barrel','crate'])),x,z,r+math.pi)
for x,z,r in((-9,54,.3),(9,55,2),(-8,71,1),(10,70,4)): put_item('cafe',x,z,r)
for x,z,r in((-16,62,math.pi/2),(16.5,60,-math.pi/2),(-15,50,.8),(1,46,math.pi)): put_item('stall',x,z,r)
for x in(-34.5,-11,12.5,37): 
    for z in(26,50,74,98): put_item('lamp',x,z,rng.choice([0,math.pi/2,math.pi]))
for x,z in((22,24),(-44,52),(46,76),(112,56),(130,24),(8,-120),(-70,60),(70,-60),(-60,-64)): put_item('buggy',x,z)
for x,z in((30,14),(-48,20),(64,96),(100,10),(140,64),(-70,-30),(40,-84),(-20,-96),(-140,-60),(-104,20),(66,-20),(-40,-150),(150,-60),(-10,130),(72,-66),(18,-2)): put_item('jump_pad',x,z)
for i in range(7): put_item('crate',2+15*math.cos(i*.9+.3),-28+15*math.sin(i*.9+.3))
for x,z in((-124,58),(-120,62),(-112,88)): put_item('boat',x,z,dy=.1)
# chests: indoors + field
for q in bld:
    if rng.random()<.8: k=int(rng.integers(q['floors'])); items.append(dict(t='chest',p=[4*q['i']+.5+4*q['w']-1.2,q['ground']+3*k,4*q['j']+.5+1.3+rng.uniform(0,1.5)],r=-math.pi/2,s=1.,sh=q['shard'],inb=1))
for x,z in((98,-86),(-98,-92),(140,40),(-132,60),(66,30),(-60,14),(60,-110),(-40,-70),(-150,-20),(150,-20),(20,140),(-40,124),(94,96),(-86,120)): put_item('chest',x+1.5,z+3.5)
# floor loot points
loot=[]
for q in bld:
    for k in range(q['floors']):
        for a in range(q['w']):
            for e in range(q['d']):
                if rng.random()<.55: loot.append([4*(q['i']+a)+2.5+rng.uniform(-.8,.8),q['ground']+3*k+.1,4*(q['j']+e)+2.5+rng.uniform(-.8,.8),q['shard']])
for _ in range(900):
    x,z=rng.uniform(-180,180,2); a=at(x,z)
    if a and clear(x,z) and a[2]['nrm'][a[3],a[4],1]>.9 and a[2]['wet'][a[3],a[4]]<.05 and len(loot)<230 and all(math.hypot(x-l[0],z-l[2])>13 for l in loot): loot.append([x,a[0]+.1,z,a[1]])
# grass tufts: x,y,z, packed scale/tint
gs=[]
for g in G:
    n=int(230000*(g['N']/205)**2); fx=rng.uniform(0,g['N']-2,n); fz=rng.uniform(0,g['N']-2,n); i=fx.astype(int); j=fz.astype(int); u=fx-i;v=fz-j; bl=lambda A:(A[j,i]*(1-u)+A[j,i+1]*u)*(1-v)+(A[j+1,i]*(1-u)+A[j+1,i+1]*u)*v
    w=g['W']; ws=bl(w[...,0])*.9+bl(w[...,1])*1.3+bl(w[...,2])+bl(w[...,3])*2; x=g['x0']+fx*S; z=g['z0']+fz*S; ok=(g['sid'][j,i]>=0)&(ws+rng.uniform(-.15,.45,n)<.42)&(bl(g['wet'])<.2)
    for q in bld: ok&=~((x>4*q['i']+.1)&(x<4*(q['i']+q['w'])+.9)&(z>4*q['j']+.1)&(z<4*(q['j']+q['d'])+.9))
    d=.5+fbm(x,z,.06,3,44); ok&=rng.uniform(0,1,n)<np.clip(d*1.25,.25,1)
    gs.append(np.stack([x,bl(g['h'])-.03,z,rng.uniform(.65,1.3,n)*(.8+.5*d),bl(g['red']),g['sid'][j,i].astype(float)],-1)[ok])
gs=np.concatenate(gs).astype(np.float32); gs=gs[np.argsort(gs[:,5],kind='stable')]
W8=(np.clip(M['W'],0,1)*255).astype(np.uint8)
hd=dict(spacing=S,shards=[s for s in shards if s],regions=[dict(name=r[0],x=r[1],z=r[2],r=r[3]) for r in REG],buildings=bld,items=items,loot=loot,grass=put(gs),height=put(M['h'].astype(np.float32)),sid=put(M['sid'].astype(np.int16)),x0=M['x0'],z0=M['z0'],n=M['N'],lake=[*LAKE,WL_LAKE],pond=[*POND,WL_POND],islets=[list(q[:4]) for q in ISL])
os.makedirs(R+'/data',exist_ok=True); open(R+'/data/world.bin','wb').write(bytes(blob)); json.dump(hd,open(R+'/data/world.json','w'))
print('shards',len(hd['shards']),'main',nmain,'buildings',len(bld),'items',len(items),'loot',len(loot),'grass',len(gs),'bin MB',round(len(blob)/1e6,1),'h',M['h'][:-1,:-1][M['sid']>=0].min().round(1),M['h'].max().round(1))
# map image (also used in game)
sid=M['sid']; H=M['h'][:-1,:-1]; w=M['W'][:-1,:-1]; col=np.zeros((204,204,3)); base=np.array([.36,.56,.30]); 
for k,c in enumerate(([.80,.66,.46],[.56,.53,.56],[.93,.76,.55],[.90,.82,.70])): col+=w[...,k:k+1]*np.array(c)
col+=np.clip(1-w.sum(-1,keepdims=True),0,1)*base; col=col*(1-M['red'][:-1,:-1,None]*.5)+np.array([.86,.50,.32])*M['red'][:-1,:-1,None]*.5; dz,dx=np.gradient(H); col*=np.clip(1-(dx+dz)*.35,.6,1.35)[...,None]
col=np.where(M['wet'][:-1,:-1,None]>.6,np.array([.20,.62,.70]),col); im=np.dstack([np.clip(col,0,1),(sid>=0)*1.]); im=(im*255).astype(np.uint8)
im=Image.fromarray(im).resize((1024,1024),Image.BICUBIC)
from PIL import ImageDraw
dr=ImageDraw.Draw(im); f=1024/408
for q in bld: x0,z0=(4*q['i']+.5+204)*f,(4*q['j']+.5+204)*f; dr.rectangle((x0,z0,x0+4*q['w']*f,z0+4*q['d']*f),fill=tuple(int(c*235) for c in q['trim'])+(255,),outline=(60,40,50,255))
im.save(R+'/assets/tex/map.png')
