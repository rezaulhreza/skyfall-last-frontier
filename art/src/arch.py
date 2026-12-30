import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
reset()
# Building kit. Grid cell 4 x 4 m, storey 3 m. Walls: centred on x, z=0, y 0..3. Floors: centred, top at y=0.
P=lambda f,c,**k: Part(f,c,**{'vox':.045,**k})
Wt=dict(tint=1,tex='plaster',rough=.9,edge=1.3,maxe=.55)
W=box((2.0,1.5,.14),(0,1.5,0),.035)
base=lambda: P(box((2.015,.16,.185),(0,.16,0),.03),SAND,tex='rock',rough=.95,tris=120)
def arch(w,h,b=0,t=1.): # arched opening
    return U(box((w,(h-w-b)/2,t),(0,b+(h-w-b)/2,0),.01),cyl(w,t,(0,h-w,0),'z',.005))
def ring(w,h,b=0,s=.10,d=.19): return D(arch(w+s,h+s,b-(.05 if b else 1),d),arch(w,h,b-(.0 if b else 1),1))
build('wall_plain',[P(U(W,box((2.0,.05,.17),(0,2.86,0),.02)),CREAM,tris=260,**Wt),base()],R=3.2)
build('wall_window',[P(D(W,arch(.55,2.35,.95)),CREAM,tris=420,**Wt),base(),P(ring(.55,2.35,.95),WHITE,tex='plaster',tris=420),
 P(box((.78,.055,.27),(0,.90,0),.02),TERRA,tris=80),P(T(U(D(box((.27,.62,.03),(0,0,0),.012),*[box((.20,.022,.05),(0,-.50+.125*i,.03),.004) for i in range(9)])),(.86,1.60,-.20),(0,0,0)),WHITE,tint=2,vox=.025,tris=520),
 P(T(U(D(box((.27,.62,.03),(0,0,0),.012),*[box((.20,.022,.05),(0,-.50+.125*i,.03),.004) for i in range(9)])),(-.86,1.60,-.20),(0,0,0)),WHITE,tint=2,vox=.025,tris=520),
 P(U(box((.02,.68,.02),(0,1.62,0),.006),box((.55,.02,.02),(0,1.72,0),.006)),WOOD,vox=.03,tris=80)],R=3.2)
build('wall_door',[P(D(W,arch(.88,2.42)),CREAM,tris=380,**Wt),P(D(box((2.015,.16,.185),(0,.16,0),.03),box((.95,1,1),(0,0,0))),SAND,tex='rock',tris=160),P(ring(.88,2.42),WHITE,tex='plaster',tris=420),P(box((.11,.14,.05),(0,2.52,-.19),.02),COPPER,metal=.7,rough=.4,vox=.03,tris=80)],R=3.2)
build('wall_arch',[P(D(W,arch(1.55,2.68)),CREAM,tris=420,**Wt),P(ring(1.55,2.68,0,.12),WHITE,tex='plaster',tris=460)],R=3.2)
build('floor',[P(box((2.0,.12,2.0),(0,-.12,0),.02),SAND,tex='paving',rough=.85,tris=150,maxe=1.),P(U(*[box((.09,.07,1.98),(x,-.28,0),.02) for x in(-1.35,-.45,.45,1.35)]),WOOD,tex='wood',vox=.05,tris=200)],R=3.2)
build('stairs',[P(I(U(*[box((.98,.12+.125*i,.16),(0,.115+.125*i,1.84-.333*i),.02) for i in range(12)]),lambda p:-(p[...,1]-(-(p[...,2]-2.0)*.75)+.75)/1.25),SAND,tex='rock',tris=520),P(U(*[box((.72,.012,.13),(0,.242+.25*i,1.84-.333*i),.004) for i in range(12)]),CORAL,tint=2,vox=.035,tris=420)],R=3.4)
build('parapet',[P(D(box((2.0,.42,.12),(0,.42,0),.03),*[arch(.20,.60,.16) if i==9 else T(arch(.20,.62,.18),(-1.5+i*.6,0,0)) for i in range(6)]),CREAM,tris=620,**Wt),P(box((2.03,.055,.18),(0,.87,0),.025),WHITE,tris=80)],R=3.2)
# pitched tile roof cap for a 4x4 tower and an 8x8 house
def tiles(half,h,name,tr):
    pyr=lambda p:(np.maximum(np.abs(p[...,0]),np.abs(p[...,2]))*h/(half+.35)+p[...,1]-h)/math.hypot(1,h/(half+.35))
    def tile(p):
        a=np.where(np.abs(p[...,0])>np.abs(p[...,2]),p[...,2],p[...,0]); y=p[...,1]
        return pyr(p)-.045*np.abs(np.sin(a*pi/.36))-.05*(((h-y)/.42)%1)
    build(name,[P(lambda p:np.maximum(tile(p),-p[...,1]-.08)*.75,WHITE,tint=2,tex='roof',vox=.05*half/2*.9,tris=tr,rough=.8,edge=.8),P(box((half+.22,.09,half+.22),(0,-.08,0),.03),WOOD,tex='wood',tris=80),
      P(U(cyl(.10,.16,(0,h+.02,0),'y',.03),sphere(.15,(0,h+.28,0)),cap((0,h,0),(0,h+1.0,0),.022)),COPPER,metal=.8,rough=.35,vox=.03,tris=260),P(sphere(.07,(0,h+1.02,0)),GLOW,emit=1,ao=0,vox=.02,tris=80)],R=half+2)
tiles(2,1.7,'roof_tile4',2600); tiles(4,2.7,'roof_tile8',4200)
def dome(r,name,tr):
    def c(p,n): a=np.arctan2(p[:,2],p[:,0]); s=(np.abs(((a/tau*12)%1)-.5)<.09)[:,None]; return np.where(s,V(1.,.82,.45),V(1,1,1))
    build(name,[P(I(U(ell((r,r*.95,r),(0,.35,0)),),box((9,9,9),(0,9.3,0))),c,tint=2,vox=.035*r,tris=tr,rough=.35,metal=.15),P(rev([(0,-.02),(r+.12,-.02),(r+.12,.22),(r+.02,.38),(0,.38)],r=.02),CREAM,tint=1,tex='plaster',tris=700,vox=.05),
      P(U(cyl(r*.16,.14,(0,r*.95+.38,0),'y',.04),ell((r*.13,r*.17,r*.13),(0,r*.95+.62,0)),cap((0,r,0),(0,r+1.5,0),.03)),COPPER,metal=.85,rough=.3,vox=.035,tris=420),
      P(T(tor(r*.34,.045,(0,0,0)),(0,r+1.05,0),(16,0,8)),GLOW,emit=1,ao=0,vox=.03,tris=700)],R=r+3)
dome(1.75,'dome4',1500); dome(3.7,'dome8',2600)
build('awning',[P(I(T(box((1.5,.03,.75),(0,0,0),.02),(0,2.62,-.72),(-24,0,0)),lambda p:-p[...,1]),lambda p,n:np.where((np.floor(p[:,0]/.375)%2==0)[:,None],V(1,1,1),V(.96,.90,.80)*.38),tint=2,vox=.035,tris=700,rough=.95,maxe=.19),P(U(cap((-1.45,2.25,-1.4),(-1.45,2.75,-.1),.022),cap((1.45,2.25,-1.4),(1.45,2.75,-.1),.022)),DARK,vox=.03,tris=100)],R=3.2)
build('balcony',[P(box((1.3,.08,.55),(0,-.02,-.62),.03),WHITE,tex='plaster',tris=100),P(U(rep(cap((0,.05,-1.10),(0,.80,-1.10),.022),'x',.26,-4,4),box((1.26,.03,.03),(0,.82,-1.10),.01),mir(box((.03,.03,.5),(1.24,.82,-.62),.01)),mir(rep(cap((1.24,.05,-.62),(1.24,.80,-.62),.022),'z',9,0,0))),COPPER,metal=.6,rough=.45,vox=.03,tris=900),
 P(mir(ext([(-.1,-.1),(-.9,-.1),(-.1,-.7)],.06,'x',c=.9,r=.02)),WHITE,tex='plaster',tris=160)],R=2)
build('chimney_vent',[P(U(cyl(.34,.6,(0,.6,0),'y',.04),cyl(.44,.07,(0,1.2,0),'y',.03)),CREAM,tint=1,tex='plaster',tris=300),P(U(cyl(.30,.24,(0,1.45,0),'y',.05,.16),*[tor(.36,.035,(0,.35+.28*i,0)) for i in range(2)]),COPPER,metal=.8,rough=.35,tris=600)],R=2)
# player-built pieces: alloy frame, energy lattice
def frame(w,h,t=.09): return D(box((w,h,t),(0,0,0),.03),box((w-.17,h-.17,1),(0,0,0),.06))
hexs=lambda p:p
build('b_wall',[P(T(U(frame(2.0,1.5),box((1.9,.07,.07),(0,0,0),.02)),(0,1.5,0)),STEEL,metal=.55,rough=.4,tris=520),P(T(D(box((1.88,1.38,.045),(0,0,0),.02),rep(rep(box((.40,.27,.03),(0,0,-.05),.05),'x',.94,-1.5,1.5),'y',.68,-1.5,1.5),k=.0),(0,1.5,0)),TEAL,tint=1,metal=.3,rough=.4,tris=700),
 P(U(*[box((.10,.10,.12),(x,y,0),.03) for x in(-1.9,1.9) for y in(.1,2.9)]),COPPER,metal=.8,rough=.35,tris=300),P(U(box((1.75,.022,.105),(0,1.5,0),.008)),GLOW,emit=1,ao=0,vox=.03,tris=60)],R=3.2)
build('b_floor',[P(T(U(frame(2.0,2.0,.10),box((.07,1.9,.08),(0,0,0),.02),box((1.9,.07,.08),(0,0,0),.02)),(0,-.10,0),(90,0,0)),STEEL,metal=.55,rough=.4,tris=560),P(D(box((1.9,.05,1.9),(0,-.055,0),.02),rep(rep(box((.42,.03,.42),(0,0,0),.05),'x',.95,-1.5,1.5),'z',.95,-1.5,1.5)),WOOD,tex='wood',tint=1,tris=800),
 P(U(*[box((.11,.12,.11),(x,-.10,z),.03) for x in(-1.88,1.88) for z in(-1.88,1.88)]),COPPER,metal=.8,rough=.35,tris=300),P(mir(box((.02,.02,1.7),(2.0,-.05,0),.008)),GLOW,emit=1,ao=0,vox=.03,tris=80)],R=3.2)
ra=-math.degrees(math.atan2(3,4)); rl=2.5
build('b_ramp',[P(T(U(frame(2.0,rl,.10),box((.07,rl-.1,.08),(0,0,0),.02)),(0,1.42,0),(90+36.87,0,0)),STEEL,metal=.55,rough=.4,tris=560),P(T(U(box((1.9,rl-.08,.045),(0,0,0),.02),rep(box((1.75,.03,.03),(0,0,-.055),.012),'y',.42,-5,5)),(0,1.445,0),(90+36.87,0,0)),WOOD,tex='wood',tint=1,tris=900),
 P(T(mir(box((.022,rl-.15,.022),(1.98,0,-.09),.008)),(0,1.42,0),(90+36.87,0,0)),GLOW,emit=1,ao=0,vox=.03,tris=80)],R=3.6)
build('b_lift',[P(rev([(0,0),(1.25,0),(1.1,.16),(.85,.20),(.80,.12),(0,.12)],r=.02),STEEL,metal=.6,rough=.35,tris=900),P(U(tor(.95,.05,(0,.20,0)),tor(.55,.04,(0,.15,0))),VIOLET,emit=1,ao=0,vox=.03,tris=900),P(polar(box((.16,.09,.12),(1.15,.14,0),.03),4),COPPER,metal=.8,rough=.35,tris=400)],R=2)
export('arch')
