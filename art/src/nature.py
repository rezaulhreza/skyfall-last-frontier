import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
reset(); rng=np.random.default_rng(11)
BARK=(.42,.31,.24)
def cards(crowns,n,size,lo,hi,squash=.55):
    """leaf cards over ellipsoid crowns [(centre,radii)], spherical normals, painted light-to-dark gradient"""
    P=[];F=[];N=[];C=[];U=[]; vol=np.array([np.prod(r)**(1/1.5) for c,r in crowns]); vol/=vol.sum(); top=max(c[1]+r[1] for c,r in crowns); bot=min(c[1]-r[1] for c,r in crowns); mid=np.mean([c for c,r in crowns],0)
    for (c,r),k in zip(crowns,vol):
        c=V(*c);r=V(*r)
        for i in range(max(3,int(n*k))):
            d=rng.normal(size=3); d/=np.linalg.norm(d); rad=rng.uniform(.62,1.0)
            if d[1]<-.55: d[1]*=-.4
            p=c+d*r*rad; f=d*.8+rng.normal(size=3)*.45; f/=np.linalg.norm(f); a=np.cross(f,rng.normal(size=3)); a/=np.linalg.norm(a); b=np.cross(f,a); s=size*rng.uniform(.75,1.25)
            nn=(p-c)/r*.65+(p-mid)/np.linalg.norm(p-mid)*.35; o=len(P)
            t=np.clip((p[1]-bot)/(top-bot),0,1); g=np.clip(.25+.75*(rad-.62)/.38,0,1)*(.45+.55*t)
            col=V(*lo)*(1-g)+V(*hi)*g
            for u,v in((-1,-1),(1,-1),(1,1),(-1,1)):
                q=p+(a*u+b*v)*s*.5+f*(-.12*s*(abs(u)+abs(v))/2); P.append(q); m=nn+(q-p)*.35/s; N.append(m/np.linalg.norm(m)); C.append([*col,0]); U.append([(u+1)/2,(v+1)/2])
            F+=[(o,o+1,o+2),(o,o+2,o+3)]
    return [np.array(x,float) if i!=1 else np.array(x) for i,x in enumerate((P,F,N,C,U))]
def tree(name,trunk,leaf,mat,R=9):
    ob=build(name,trunk,R=R); P,F,N,C,U=leaf; lf=raw('l',P,F,N,C,U,np.zeros((len(P),2)),mat)
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); lf.select_set(True); bpy.context.view_layer.objects.active=ob; bpy.ops.object.join(); print('   +leaves',len(F))
B=lambda f,**k: Part(f,BARK,tex='wood',rough=.95,**{'vox':.05,**k})
roots=lambda r,n=5:[cone((0,.35,0),(cos(tau*i/n+.3)*r*2.6,-.25,sin(tau*i/n+.3)*r*2.6),r*.8,r*.25) for i in range(n)]
tree('cypress',[B(U(cone((0,-.3,0),(0,1.6,0),.20,.14),*roots(.16,4),k=.12),tris=220)],cards([((0,2.0,0),(.75,1.0,.75)),((0,3.7,0),(.88,1.7,.88)),((0,5.6,0),(.62,1.5,.62)),((0,7.2,0),(.30,1.0,.30))],230,1.0,(.07,.20,.14),(.33,.52,.25)),'leaf_needle')
def pine(name,h,lean,seed):
    top=V(lean,h,0); br=[]; cr=[]
    for i in range(6):
        a=tau*i/6+seed; e=top+V(cos(a)*1.75,.55+.25*sin(3*a),sin(a)*1.75); br.append(cone(tuple(top+V(0,-.7,0)),tuple(e),.13,.05)); cr.append((tuple(e+V(0,.35,0)),(1.25,.62,1.25)))
    cr.append((tuple(top+V(0,1.05,0)),(1.7,.75,1.7)))
    tree(name,[B(U(curve([(0,-.4,0),(lean*.15,h*.35,.1),(lean*.6,h*.7,0),tuple(top)],[.30,.23,.19,.15]),*roots(.24),*br,k=.18),tris=900)],cards(cr,300,1.25,(.10,.27,.17),(.50,.66,.28)),'leaf_needle')
pine('pine_a',5.6,.9,0); pine('pine_b',4.2,-.6,1.1)
def round_tree(name,h,cr,lo,hi,mat,n,s):
    tree(name,[B(U(curve([(0,-.4,0),(.12,h*.4,.05),(-.05,h*.75,0),(0,h,0)],[.28,.20,.17,.10]),*roots(.22),*[cone((0,h*.6,0),tuple(V(*c)*V(.75,1,.75)-V(0,r[1]*.4,0)),.12,.05) for c,r in cr],k=.16),tris=800)],cards(cr,n,s,lo,hi),mat)
round_tree('blossom',3.0,[((0,4.3,0),(1.7,1.25,1.7)),((1.35,3.5,.5),(1.15,.9,1.15)),((-1.25,3.6,-.5),(1.2,.95,1.2)),((.1,3.5,-1.3),(1.05,.8,1.05)),((-.2,3.4,1.3),(1.05,.8,1.05))],(.55,.16,.30),(1.,.66,.68),'leaf_blossom',330,1.0)
round_tree('olive',2.4,[((0,3.4,0),(1.5,1.1,1.5)),((1.2,2.9,.3),(1.0,.8,1.0)),((-1.1,3.0,-.4),(1.1,.85,1.1)),((.2,2.8,1.1),(.95,.7,.95))],(.16,.28,.17),(.62,.72,.42),'leaf_round',280,1.0)
round_tree('gold_tree',3.4,[((0,5.0,0),(1.6,1.5,1.6)),((1.1,4.0,.6),(1.1,1.0,1.1)),((-1.1,4.1,-.3),(1.2,1.0,1.2)),((0,3.9,-1.1),(1.0,.8,1.0))],(.50,.22,.08),(1.,.74,.26),'leaf_round',300,1.05)
def bush(name,cr,lo,hi,mat,n,s): P,F,N,C,U=cards(cr,n,s,lo,hi); raw(name,P,F,N,C,U,np.zeros((len(P),2)),mat)
bush('bush',[((0,.42,0),(.75,.5,.7)),((.5,.3,.25),(.5,.38,.5))],(.10,.24,.15),(.50,.68,.30),'leaf_round',46,.72)
bush('bush_flower',[((0,.42,0),(.8,.5,.7)),((-.5,.3,.2),(.5,.38,.5))],(.40,.08,.30),(1.,.42,.62),'leaf_blossom',52,.66)
bush('ivy',[((0,1.9,0),(1.1,.9,.22)),((.5,1.0,0),(.5,.8,.16)),((-.6,2.5,0),(.8,.4,.22))],(.45,.07,.28),(1.,.36,.55),'leaf_blossom',90,.55)
# rocks
def rock(seed,s,n=6,fl=.7):
    r=np.random.default_rng(seed); f=[T(box((r.uniform(.4,.75)*s,r.uniform(.35,.6)*s*fl,r.uniform(.4,.7)*s),(0,0,0),.10*s),tuple(r.uniform(-.38,.38,3)*V(1,.45,1)*s+V(0,.22*s,0)),tuple(r.uniform(-28,28,3)+V(0,r.uniform(0,90),0))) for _ in range(n)]
    return wob(U(*f,k=.16*s),.030*s,2.6/s,seed)
def strata(a,b,c):
    def f(p,n): t=(.5+.5*np.sin(p[:,1]*2.1+.5*np.sin(p[:,0]*.9)+.4*np.sin(p[:,2]*1.1)))[:,None]; m=smooth(.55,.85,n[:,1])[:,None]; return (V(*a)*(1-t)+V(*b)*t)*(1-m)+V(*c)*m
    return f
GR=strata((.58,.53,.55),(.66,.60,.58),(.55,.60,.42)); RED=strata((.68,.33,.22),(.86,.52,.32),(.90,.66,.44))
K=dict(tex='rock',rough=.95,edge=1.5,aor=.5)
build('rock_a',[Part(rock(1,1.0),GR,vox=.05,tris=900,**K)],R=2.5); build('rock_b',[Part(rock(5,1.7,7),GR,vox=.08,tris=1100,**K)],R=4); build('rock_c',[Part(rock(9,.55,5),GR,vox=.03,tris=420,**K)],R=1.5)
build('rock_red',[Part(rock(3,2.0,7,.9),RED,vox=.09,tris=1200,**K)],R=5)
def spire(seed,h,w):
    r=np.random.default_rng(seed); L=[]; y=-1
    while y<h: t=max(0,y/h); s=w*(1-.55*t)*r.uniform(.78,1.1); d=r.uniform(1.2,2.3); L.append(T(box((s,d*.62,s*r.uniform(.7,1.)),(0,0,0),.25),(r.uniform(-.2,.2)*w,y+d/2,r.uniform(-.2,.2)*w),(r.uniform(-5,5),r.uniform(0,90),r.uniform(-5,5)))); y+=d*.8
    return wob(U(*L,k=.35),.09,1.3,seed)
build('spire_a',[Part(spire(2,11,2.4),RED,vox=.16,tris=2600,tex='rock',rough=.95,edge=1.4,aor=1.2)],R=15); build('spire_b',[Part(spire(6,7,2.9),RED,vox=.14,tris=2200,tex='rock',rough=.95,edge=1.4,aor=1.2)],R=12)
build('rock_arch',[Part(wob(U(D(T(tor(4.6,1.35,(0,0,0),'z',1.2),(0,1.2,0)),box((9,3,9),(0,-4.0,0))),T(box((1.9,2.0,1.8),(0,0,0),.4),(-4.6,.6,0),(0,20,6)),T(box((1.7,2.2,1.9),(0,0,0),.4),(4.6,.6,0),(0,-30,-5)),k=.8),.22,.9,4),RED,vox=.18,tris=2600,tex='rock',rough=.95,edge=1.4,aor=1.2)],R=9)
# gravity crystals
r=np.random.default_rng(3); cs=[]
for i in range(9):
    a=tau*i/9+r.uniform(-.2,.2); l=r.uniform(.6,1.0) if i else 1.7; w=.10+.07*l; hx=[(w*cos(q),w*sin(q)) for q in np.arange(6)*tau/6]
    c=I(ext(hx,l,'y',r=.01),lambda p,l=l,w=w:(np.hypot(p[...,0],p[...,2])*1.1+p[...,1]-l)*.67); cs.append(T(c,(cos(a)*.35*(i>0),.15,sin(a)*.35*(i>0)),(sin(a)*28*(i>0),0,-cos(a)*28*(i>0)) if i else (4,0,6)))
def cc(p,n): t=np.clip(p[:,1]/1.7,0,1)[:,None]; return V(.42,.28,.85)*(1-t)+V(.45,1.,.95)*t
build('crystal',[Part(U(*cs),cc,vox=.028,tris=1500,emit=.55,rough=.15,edge=2.,ao=.6),Part(rock(12,.5,5,.5),GR,vox=.035,tris=300,**K)],R=2.4)
export('nature')
