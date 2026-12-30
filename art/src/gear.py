"""Modern kit fitted to the authored bodies (rest pose, facing -z). Suffix _m / _f = male / female fit."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
reset(); NY=(.62,.60,.52); BLK=(.13,.135,.15); MT=dict(metal=.7,rough=.4)
P=lambda f,c,**k: Part(f,c,**{'vox':.008,'rough':.85,**k})
def ellring(rx,rf,rb,t,y,h,r=.004): # elliptical band, separate front/back depth
    def f(p):
        z=p[...,2]; d=np.where(z<0,rf,rb); q=np.sqrt((p[...,0]/rx)**2+(z/d)**2); m=np.minimum(rx,np.minimum(rf,rb)); return np.maximum(np.abs((q-1)*m)-t,np.abs(p[...,1]-y)-h)-r
    return f
for sfx,W,FR,BK,Y,H in(('_m',.178,.150,.168,0.,0.),('_f',.140,.140,.150,-.03,-.052)):
    pf=lambda x,y,z,hx,hy,hz,r=.012,rx=0,ry=0:T(box((hx,hy,hz),(0,0,0),r),(x,y+Y,z),(rx,ry,0))
    k=W/.178
    # curved plates: a box bent round the torso
    def bent(f,s): return lambda p: f(np.stack([p[...,0],p[...,1],p[...,2]+s*1.9*p[...,0]**2],-1))
    fp=bent(pf(0,1.275,-FR-.012,.122*k,.150,.017,.015),-1); bp=bent(pf(0,1.285,BK+.006,.125*k,.158,.016,.015),1)
    straps=mir(U(curve([(.085*k,1.40+Y,-FR-.004),(.092*k,1.475+Y,-FR*.62),(.096*k,1.520+Y,.03),(.092*k,1.480+Y,BK*.75),(.085*k,1.41+Y,BK+.004)],[.018]*5,n=8)))
    build('vest'+sfx,[P(U(fp,bp),NY,tint=1,tris=1500),P(straps,NY,tint=1,tris=900),P(ellring(W+.010,FR+.008,BK+.008,.006,1.185+Y,.050),BLK,tris=900),
     P(U(*[bent(pf(x*k,1.185,-FR-.043,.032*k,.052,.014,.008),-1) for x in(-.074,0,.074)]),NY,tint=1,vox=.007,tris=1100),P(U(*[bent(pf(x*k,1.238,-FR-.044,.027*k,.012,.012,.004),-1) for x in(-.074,0,.074)]),BLK,vox=.006,tris=500,metal=.4,rough=.5),
     P(U(*[bent(pf(0,1.300+.034*i,-FR-.030,.112*k,.0045,.003,.001),-1) for i in range(4)]),BLK,vox=.005,tris=700),
     P(U(pf(.098*k,1.375,-FR+.004,.017,.036,.013,.006),T(cap((0,0,0),(0,.075,0),.0038),(.110*k,1.40+Y,-FR+.004))),BLK,vox=.005,tris=400,rough=.5)],R=2)
    build('pack'+sfx,[P(U(pf(0,1.265,BK+.070,.115*k,.135,.050,.034),pf(0,1.395,BK+.060,.095*k,.030,.040,.022),k=.03),NY,tint=1,tris=1500),P(U(pf(0,1.215,BK+.126,.080*k,.060,.014,.012)),NY,tint=1,tris=400),
     P(U(*[mir(pf(.060*k,1.27,BK+.121,.009,.130,.005,.003))]),BLK,vox=.006,tris=500),P(mir(U(cyl(.026,.105,(.142*k,1.255+Y,BK+.050),'y',.012),cyl(.020,.122,(.142*k,1.255+Y,BK+.050),'y',.005))),(.36,.38,.42),tris=900,**MT),P(mir(U(*[tor(.0268,.0032,(.142*k,1.20+Y+.055*i,BK+.050)) for i in range(3)])),GLOW,emit=.9,ao=0,vox=.005,tris=900),
     P(T(cap((-.10*k,0,0),(.10*k,0,0),.036),(0,1.105+Y,BK+.055)),(.42,.44,.34),tris=500,rough=.95),P(U(*[T(tor(.0375,.004),(x*k,1.105+Y,BK+.055),(0,0,90)) for x in(-.06,.06)]),BLK,vox=.005,tris=500)],R=2)
    build('belt'+sfx,[P(ellring((.158 if sfx=='_m' else .172),(.128),.150,.006,1.005+H*.5,.020),BLK,tris=900),P(U(*[pf(x,.982+H*.5-Y,z,a,.044,b,.010,0,r) for x,z,a,b,r in((-.150*(1 if sfx=='_m' else 1.1),.06,.018,.036,0),(-.120,-.108,.030,.016,-38),(.075,.150,.036,.016,0))]),NY,tint=1,tris=700),P(pf(0,1.005+H*.5-Y,-.137,.024,.017,.006,.004),BLK,vox=.005,tris=200,**MT)],R=2)
def helmet(name,c,s):
    hs=ell((.110*s,.122*s,.134*s),c+V(0,.012,.006)); cut=U(box((.3,.12,.2),c+V(0,-.100,-.115),.02),box((.3,.13,.07),c+V(0,-.135,-.008),.03),box((.3,.1,.3),c+V(0,-.155,.1),.02))
    build(name,[P(D(hs,off(hs,-.012),cut,k=.010),NY,tint=1,vox=.0065,tris=2400,rough=.7),P(I(off(hs,.0045),T(box((.012,.2,.3),(0,0,0),.003),c+V(0,.10,.0))),BLK,vox=.005,tris=500),
     P(mir(I(off(hs,.008),T(box((.03,.010,.066),(0,0,0),.004),c+V(.112*s,-.008,.012)))),BLK,vox=.005,tris=500,rough=.5),P(U(box((.017,.021,.010),c+V(0,.048,-.127*s),.004),box((.009,.013,.010),c+V(0,.050,-.136*s),.003)),BLK,vox=.004,tris=300,**MT),
     P(mir(U(cone(c+V(.104*s,-.045,.018),c+V(.114*s,-.045,.018),.036,.030),k=0)),BLK,vox=.006,tris=600,rough=.6),P(mir(curve([c+V(.100*s,-.055,-.012),c+V(.086*s,-.100,-.040),c+V(.030*s,-.130,-.072),c+V(-.002,-.134,-.076)],[.0055]*4)),BLK,vox=.0045,tris=600)],R=2.2)
helmet('helmet_m',V(0,1.725,.0),1.0); helmet('helmet_f',V(0,1.672,.005),1.0)
def headset(name,c,s):
    build(name,[P(mir(U(cyl(.036,.014,c+V(.103*s,-.012,.016),'x',.009),cyl(.028,.020,c+V(.106*s,-.012,.016),'x',.006))),NY,tint=1,vox=.0055,tris=900,rough=.5),P(mir(cyl(.034,.008,c+V(.090*s,-.012,.016),'x',.006)),BLK,vox=.005,tris=400),
     P(curve([c+V(-.108*s,.012,.016),c+V(-.100*s,.090,.016),c+V(-.050*s,.124,.016),c+V(0,.134,.016),c+V(.050*s,.124,.016),c+V(.100*s,.090,.016),c+V(.108*s,.012,.016)],[.0075]*7),BLK,vox=.005,tris=900),P(U(curve([c+V(-.112*s,-.030,-.005),c+V(-.100*s,-.070,-.065),c+V(-.052*s,-.082,-.112)],[.0032]*3),sphere(.0085,c+V(-.045*s,-.082,-.115))),BLK,vox=.004,tris=400)],R=2.2)
headset('headset_m',V(0,1.710,.0),1.0); headset('headset_f',V(0,1.655,.005),1.02)
def goggles(name,c): # pushed up on the forehead
    b=ell((.103,.120,.122),c+V(0,.0,.006)); up=lambda f:T(f,c+V(0,.052,-.012),(16,0,0))
    build(name,[P(I(off(b,.004),up(box((.3,.011,.3),(0,0,0),.003))),BLK,vox=.005,tris=1100),P(D(I(off(b,.016),up(box((.082,.030,.3),(0,.0,-.2),.014))),off(b,.002)),BLK,tint=1,vox=.005,tris=1100,rough=.6),P(I(off(b,.018),up(mir(box((.031,.020,.3),(.037,0,-.2),.012)))),(1.,.58,.22),emit=.25,ao=0,vox=.0045,tris=700,rough=.08,metal=.5)],R=2.2)
goggles('goggles_f',V(0,1.665,.002)); goggles('goggles_m',V(0,1.720,.0))
wing=[(0,-.05),(.05,.10),(.55,.26),(1.05,.24),(1.42,.08),(1.10,.02),(.95,-.10),(.72,-.10),(.58,-.20),(.36,-.19),(.22,-.27),(.05,-.20)]
def wcol(p,n): t=np.clip(p[:,0]/1.4,0,1)[:,None]; return V(.40,.98,.92)*(1-t)+V(.70,.55,1.0)*t
build('wing',[Part(ext(wing,.006,'y',r=.004),wcol,emit=.35,vox=.012,tris=1200,ao=0,rough=.3),
 Part(U(*[curve([V(0,0,0),V(.5*l,.02,-.5*z),V(l,0,-z)],[.020,.014,.006]) for l,z in((1.40,-.08),(1.0,.07),(.62,.17),(.27,.24))],curve([V(0,0,.10),V(.55,.02,.26),V(1.05,.01,.24),V(1.42,0,.08)],[.022,.018,.014,.006])),(.95,.93,.88),tint=1,vox=.010,tris=1800,rough=.4)],R=1.8)
export('gear')
