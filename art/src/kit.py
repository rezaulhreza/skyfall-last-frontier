"""SDF modelling kit for headless Blender.
Shapes are authored in Godot space (x right, y up, -z forward). Every part is meshed on its own, decimated,
then gets exact normals from the field plus baked occlusion / edge wear in vertex colour for a hand-painted look.
Vertex data: COLOR.rgb = gamma albedo, COLOR.a = emission, UV = (roughness, metallic), UV2 = (tint slot/8, texture layer/8)."""
import bpy, math, os, sys, time
import numpy as np, openvdb
from math import pi, tau, sin, cos
V=lambda *a: np.array(a,np.float64)
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets','models')
TEX=dict(none=0,wood=1,roof=2,rock=3,paving=4,plaster=5)
ln=lambda q: np.sqrt((q*q).sum(-1))
smooth=lambda a,b,x: (lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
# ---------- primitives
def sphere(r,c=(0,0,0)): c=V(*c); return lambda p: ln(p-c)-r
def ell(r,c=(0,0,0)):
    c=V(*c); r=V(*r)
    def f(p):
        q=(p-c); k0=ln(q/r); k1=ln(q/(r*r)); return np.where(k1<1e-9,-r.min(),k0*(k0-1)/np.maximum(k1,1e-9))
    return f
def box(h,c=(0,0,0),r=.02):
    h=V(*h)-r; c=V(*c)
    def f(p):
        q=np.abs(p-c)-h; return ln(np.maximum(q,0))+np.minimum(q.max(-1),0)-r
    return f
def cone(a,b,ra,rb):
    """round cone between two points"""
    a=V(*a); b=V(*b); ba=b-a; l2=(ba*ba).sum(); rr=ra-rb; a2=max(l2-rr*rr,1e-9); il2=1/l2
    def f(p):
        pa=p-a; y=pa@ba; z=y-l2; xx=pa*l2-y[...,None]*ba; x2=(xx*xx).sum(-1); y2=y*y*l2; z2=z*z*l2
        k=np.sign(rr)*rr*rr*x2
        d1=np.sqrt(x2+z2)*il2-rb; d2=np.sqrt(x2+y2)*il2-ra; d3=(np.sqrt(x2*a2*il2)+y*rr)*il2-ra
        return np.where(np.sign(z)*a2*z2>k,d1,np.where(np.sign(y)*a2*y2<k,d2,d3))
    return f
cap=lambda a,b,r: cone(a,b,r,r*.9999)
AX={'x':(1,2,0),'y':(0,2,1),'z':(0,1,2)}
def cyl(r,h,c=(0,0,0),ax='y',rd=.01,r2=None):
    """cylinder, half height h, optional top radius r2"""
    c=V(*c); i,j,k=AX[ax]
    def f(p):
        q=p-c; y=q[...,k]; R=r if r2 is None else r+(r2-r)*np.clip((y+h)/(2*h),0,1)
        dx=np.hypot(q[...,i],q[...,j])-R+rd; dy=np.abs(y)-h+rd
        return np.minimum(np.maximum(dx,dy),0)+np.hypot(np.maximum(dx,0),np.maximum(dy,0))-rd
    return f
def tor(R,r,c=(0,0,0),ax='y',flat=1.):
    c=V(*c); i,j,k=AX[ax]
    return lambda p: (lambda q: np.hypot(np.hypot(q[...,i],q[...,j])-R,q[...,k]/flat)*min(1,flat)-r)(p-c)
def poly2(pts):
    pts=np.array(pts,float)
    def f(x,y):
        d=np.full(x.shape,1e9); s=np.ones(x.shape); n=len(pts)
        for i in range(n):
            a=pts[i]; b=pts[i-1]; e=b-a; wx=x-a[0]; wy=y-a[1]; t=np.clip((wx*e[0]+wy*e[1])/(e@e),0,1)
            d=np.minimum(d,(wx-e[0]*t)**2+(wy-e[1]*t)**2)
            c1=y>=a[1]; c2=y<b[1]; c3=e[0]*wy>e[1]*wx
            s=np.where((c1&c2&c3)|(~c1&~c2&~c3),-s,s)
        return s*np.sqrt(d)
    return f
def ext(pts,h,ax='z',c=0,r=.01):
    """extrude polygon. ax z:(x,y) x:(z,y) y:(x,z)"""
    g=poly2(pts); i,j,k={'z':(0,1,2),'x':(2,1,0),'y':(0,2,1)}[ax]
    def f(p):
        d=g(p[...,i],p[...,j])+r; w=np.abs(p[...,k]-c)-h+r
        return np.minimum(np.maximum(d,w),0)+np.hypot(np.maximum(d,0),np.maximum(w,0))-r
    return f
def rev(pts,c=(0,0,0),ax='y',r=.0):
    g=poly2(pts); c=V(*c); i,j,k=AX[ax]
    return lambda p:(lambda q: g(np.hypot(q[...,i],q[...,j]),q[...,k])-r)(p-c)
# ---------- operators
def U(*f,k=0):
    def g(p):
        d=f[0](p)
        for q in f[1:]:
            e=q(p)
            if k: h=np.maximum(k-np.abs(d-e),0)/k; d=np.minimum(d,e)-h*h*k*.25
            else: d=np.minimum(d,e)
        return d
    return g
def D(a,*b,k=0):
    def g(p):
        d=a(p)
        for q in b:
            e=-q(p)
            if k: h=np.maximum(k-np.abs(d-e),0)/k; d=np.maximum(d,e)+h*h*k*.25
            else: d=np.maximum(d,e)
        return d
    return g
def I(a,*b,k=0):
    n=[(lambda q:(lambda p:-q(p)))(q) for q in b]; return D(a,*n,k=k)
def off(f,r): return lambda p:f(p)-r
def shell(f,t): return lambda p: np.abs(f(p))-t
def euler(rx=0,ry=0,rz=0):
    a,b,c=map(math.radians,(rx,ry,rz))
    X=np.array([[1,0,0],[0,cos(a),-sin(a)],[0,sin(a),cos(a)]]);Y=np.array([[cos(b),0,sin(b)],[0,1,0],[-sin(b),0,cos(b)]]);Z=np.array([[cos(c),-sin(c),0],[sin(c),cos(c),0],[0,0,1]])
    return Y@X@Z
def T(f,t=(0,0,0),r=(0,0,0),s=1.):
    M=euler(*r); t=V(*t); return lambda p: f(((p-t)@M)/s)*s
def mir(f): return lambda p: f(np.stack([np.abs(p[...,0]),p[...,1],p[...,2]],-1))
def polar(f,n,ax='y',ph=0.):
    i,j,k=AX[ax]
    def g(p):
        a=np.arctan2(p[...,j],p[...,i])-ph; s=tau/n; a=(a+s/2)%s-s/2+ph; r=np.hypot(p[...,i],p[...,j]); q=p.copy(); q[...,i]=r*np.cos(a); q[...,j]=r*np.sin(a); return f(q)
    return g
def rep(f,ax,s,lo,hi):
    k='xyz'.index(ax)
    def g(p):
        q=p.copy(); q[...,k]-=s*np.clip(np.round(q[...,k]/s),lo,hi); return f(q)
    return g
def wob(f,amp,fr,seed=0):
    r=np.random.default_rng(seed); K=[(r.normal(size=3)*fr*2**o,r.uniform(0,tau),amp*.5**o) for o in range(3) for _ in range(3)]
    return lambda p: f(p)+sum(a*np.sin(p@k+ph) for k,ph,a in K)/2
def curve(pts,rs,k=.0,n=10):
    """tapered tube along catmull-rom"""
    P=[V(*q) for q in pts]; P=[2*P[0]-P[1]]+P+[2*P[-1]-P[-2]]; R=[rs[0]]+list(rs)+[rs[-1]]; o=[];q=[]
    for i in range(1,len(P)-2):
        for t in np.linspace(0,1,n,endpoint=False):
            a,b,c,d=P[i-1:i+3]; o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3)); q.append(R[i]+(R[i+1]-R[i])*t)
    o.append(P[-2]);q.append(R[-2])
    return U(*[cone(o[i],o[i+1],q[i],q[i+1]+1e-6) for i in range(len(o)-1)],k=k)
# ---------- parts
class Part:
    def __init__(s,f,col=(.8,.8,.8),lo=None,hi=None,vox=.02,tris=None,rough=.75,metal=0.,emit=0.,tint=0,tex='none',ao=1.,edge=1.,w=None,aor=None,grad=.12,maxe=None):
        s.maxe=maxe
        s.f=f;s.col=col;s.lo=lo;s.hi=hi;s.vox=vox;s.tris=tris;s.rough=rough;s.metal=metal;s.emit=emit;s.tint=tint;s.tex=tex;s.ao=ao;s.edge=edge;s.w=w;s.aor=aor;s.grad=grad
def ev(f,p,ch=400000): return np.concatenate([f(p[i:i+ch]) for i in range(0,len(p),ch)]) if len(p) else np.zeros(0)
def find(f,R):
    """bounds by coarse sampling"""
    lo,hi=-V(R,R,R),V(R,R,R)
    for n in (48,40):
        ax=[np.linspace(lo[i],hi[i],n) for i in range(3)]; G=np.stack(np.meshgrid(*ax,indexing='ij'),-1).reshape(-1,3); d=ev(f,G); c=ln((hi-lo)/(n-1))*.62
        m=G[d<c]; 
        if len(m)==0: raise RuntimeError('empty part')
        lo,hi=np.maximum(m.min(0)-c*.4,lo),np.minimum(m.max(0)+c*.4,hi)
    return lo,hi
def mesh(pt,R):
    f=pt.f; vx=pt.vox; lo,hi=(V(*pt.lo),V(*pt.hi)) if pt.lo is not None else find(f,R)
    lo=lo-vx*3; B=8; nb=np.ceil((hi+vx*3-lo)/vx/B).astype(int); n=nb*B
    ci=np.stack(np.meshgrid(*[np.arange(k) for k in nb],indexing='ij'),-1).reshape(-1,3); cd=ev(f,lo+(ci*B+B/2-.5)*vx)
    A=np.repeat(np.repeat(np.repeat(np.where(cd>0,vx*4,-vx*4).reshape(nb),B,0),B,1),B,2).astype(np.float32)
    act=ci[np.abs(cd)<vx*B*1.25]; o=np.stack(np.meshgrid(*[np.arange(B)]*3,indexing='ij'),-1).reshape(-1,3)
    ix=(act[:,None]*B+o[None]).reshape(-1,3); A[ix[:,0],ix[:,1],ix[:,2]]=np.clip(ev(f,lo+ix*vx),-vx*4,vx*4)
    g=openvdb.FloatGrid(vx*4); g.copyFromArray(A); P,Tt,Q=g.convertToPolygons(0.0,0.0)
    P=lo+P.astype(float)*vx; F=np.concatenate([np.array(Q)[:,[0,1,2]],np.array(Q)[:,[0,2,3]]]) if len(Q) else np.array(Tt)
    # openvdb winding is inward for this axis order: fix from field gradient
    a,b,c=P[F[:200,0]],P[F[:200,1]],P[F[:200,2]]; nn=np.cross(b-a,c-a); m=(a+b+c)/3; e=nn/np.maximum(ln(nn),1e-12)[:,None]*vx*.5
    if np.median(f(m+e)-f(m-e))<0: F=F[:,::-1]
    return P,F
def decimate(P,F,tris):
    if tris is None or len(F)<=tris: return P,F
    me=bpy.data.meshes.new('t'); me.from_pydata(P.tolist(),[],F.tolist()); ob=bpy.data.objects.new('t',me); bpy.context.collection.objects.link(ob)
    md=ob.modifiers.new('d','DECIMATE'); md.ratio=tris/len(F); md.use_collapse_triangulate=True
    e=ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); n=len(e.vertices); P2=np.empty(n*3); e.vertices.foreach_get('co',P2)
    e.calc_loop_triangles(); F2=np.empty(len(e.loop_triangles)*3,int); e.loop_triangles.foreach_get('vertices',F2)
    bpy.data.objects.remove(ob); bpy.data.meshes.remove(me); return P2.reshape(-1,3),F2.reshape(-1,3)
def subdiv(P,F,m):
    """conforming subdivision of edges longer than m"""
    P=P.tolist(); F=[tuple(t) for t in F]
    for _ in range(7):
        mid={}; out=[]; ch=False
        def M(a,b):
            k=(min(a,b),max(a,b))
            if k not in mid:
                if math.dist(P[a],P[b])>m: P.append([(x+y)/2 for x,y in zip(P[a],P[b])]); mid[k]=len(P)-1
                else: mid[k]=-1
            return mid[k]
        for a,b,c in F:
            q=[M(a,b),M(b,c),M(c,a)]; n=sum(x>=0 for x in q)
            if n==0: out.append((a,b,c)); continue
            ch=True
            if n==3: out+=[(a,q[0],q[2]),(q[0],b,q[1]),(q[2],q[1],c),(q[0],q[1],q[2])]; continue
            while (n==1 and q[0]<0) or (n==2 and q[2]>=0): a,b,c=b,c,a; q=q[1:]+q[:1]
            if n==1: out+=[(a,q[0],c),(q[0],b,c)]
            else: out+=[(a,q[0],c),(q[0],b,q[1]),(q[0],q[1],c)]
        F=out
        if not ch: break
    return np.array(P),np.array(F)
def grad(f,p,h):
    k=V(1,-1,-1),V(-1,-1,1),V(-1,1,-1),V(1,1,1); g=sum(np.outer(f(p+q*h),q) for q in k); return g/np.maximum(ln(g),1e-9)[:,None]
def build(name,parts,R=4.,split=False,floor=None,quiet=False):
    """Mesh all parts into one Blender object. Returns the object."""
    t0=time.time(); allf=[p.f for p in parts if p.ao>0]; Ps=[];Fs=[];Ns=[];Cs=[];Us=[];U2=[];Ws=[];n0=0
    tot=lambda q: np.min([f(q) for f in allf],0) if allf else np.full(len(q),9.)
    for pt in parts:
        P,F=mesh(pt,R); area=.5*ln(np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]])).sum()
        P,F=decimate(P,F,pt.tris or int(min(len(F),max(60,.12*len(F)+40))))
        if pt.maxe: P,F=subdiv(P,F,pt.maxe)
        N=grad(pt.f,P,pt.vox*.35)
        c=pt.col(P,N) if callable(pt.col) else np.tile(V(*pt.col),(len(P),1))
        r=pt.aor or max(.03,pt.vox*9)
        ao=np.ones(len(P))
        if pt.ao>0:
            o=0
            for h,w in ((.25,.5),(.6,.3),(1.2,.2)):
                q=P+N*r*h; d=tot(q); 
                if floor is not None: d=np.minimum(d,q[:,1]-floor)
                o+=w*np.clip(d/(r*h),0,1)
            ao=1-pt.ao*.62*(1-o)
        h=pt.vox*1.6; lap=sum(pt.f(P+e*h)+pt.f(P-e*h) for e in np.eye(3))-6*pt.f(P)
        ed=np.clip(lap/h,-1,1.6)*pt.edge
        c=c*(1+pt.grad*N[:,1:2]); sh=ao[:,None]; c=c*(sh+(1-sh)*V(.16,.05,.28)*.55)
        c=c+np.maximum(ed,0)[:,None]*(c*.28+.035); c=c*(1+np.minimum(ed,0)[:,None]*.3)
        Ps.append(P);Fs.append(F+n0);Ns.append(N);n0+=len(P)
        Cs.append(np.concatenate([np.clip(c,0,1),np.full((len(P),1),pt.emit)],1))
        Us.append(np.tile([pt.rough,pt.metal],(len(P),1))); U2.append(np.tile([pt.tint/8,TEX[pt.tex]/8],(len(P),1)))
        if pt.w is not None: Ws.append((len(P),pt.w(P) if callable(pt.w) else {pt.w:np.ones(len(P))}))
    P=np.concatenate(Ps);F=np.concatenate(Fs);N=np.concatenate(Ns);C=np.concatenate(Cs);A=np.concatenate(Us);B=np.concatenate(U2)
    ob=raw(name,P,F,N,C,A,B)
    o=0
    for n,w in Ws:
        for b,v in w.items():
            vg=ob.vertex_groups.get(b) or ob.vertex_groups.new(name=b)
            for i in np.nonzero(v>.004)[0]: vg.add([int(o+i)],float(v[i]),'REPLACE')
        o+=n
    if not quiet: print(f'  {name}: {len(F)} tris, {len(parts)} parts, {time.time()-t0:.1f}s',flush=True)
    return ob
def raw(name,P,F,N,C,A,B,mat='painted'):
    S=lambda q:np.stack([q[:,0],-q[:,2],q[:,1]],1)
    me=bpy.data.meshes.new(name); me.from_pydata(S(P).tolist(),[],F.tolist()); me.shade_smooth()
    ca=me.color_attributes.new('Col','FLOAT_COLOR','POINT'); ca.data.foreach_set('color',C.astype(np.float32).ravel())
    li=np.empty(len(me.loops),int); me.loops.foreach_get('vertex_index',li)
    for nm,D2 in (('UVMap',A),('UV2',B)):
        u=me.uv_layers.new(name=nm); q=D2[li].copy(); q[:,1]=1-q[:,1]; u.data.foreach_set('uv',q.astype(np.float32).ravel())
    me.normals_split_custom_set_from_vertices(S(N).tolist())
    m=bpy.data.materials.get(mat) or bpy.data.materials.new(mat); me.materials.append(m)
    ob=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(ob); return ob
def reset(): bpy.ops.wm.read_factory_settings(use_empty=True)
def export(fn,**k):
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,fn+'.glb'),export_format='GLB',export_vertex_color='ACTIVE',export_normals=True,export_materials='EXPORT',export_yup=True,export_all_vertex_colors=True,**k)
    print('EXPORTED',fn,os.path.getsize(os.path.join(OUT,fn+'.glb'))//1024,'KB',flush=True)
# palette
CREAM=(.93,.87,.76);WHITE=(.95,.93,.88);CORAL=(.91,.42,.33);OCHRE=(.94,.68,.30);TEAL=(.13,.50,.53);TURQ=(.16,.66,.68);TERRA=(.80,.37,.23)
COPPER=(.80,.47,.30);NAVY=(.13,.17,.31);STEEL=(.55,.58,.62);DARK=(.12,.13,.17);WOOD=(.55,.36,.22);GLOW=(.36,.95,.89);SAND=(.86,.74,.55);GOLD=(.95,.72,.28);VIOLET=(.55,.38,.85)
