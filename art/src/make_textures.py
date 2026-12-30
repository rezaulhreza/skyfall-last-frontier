"""CC0 photo textures (ambientCG) -> painterly tileable textures, plus fully original leaf and noise textures."""
import os, glob, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
R=os.path.join(os.path.dirname(__file__),'..'); RAW=os.path.join(R,'tex_raw'); OUT=os.path.join(R,'..','assets','tex')

def box(a,r):
    k=2*r+1
    for ax in (0,1):
        p=np.concatenate([a.take(range(-r-1,0),ax),a,a.take(range(0,r),ax)],ax)
        c=np.cumsum(p,ax,dtype=np.float64)
        n=a.shape[ax]
        a=(c.take(range(k,k+n),ax)-c.take(range(0,n),ax))/k
    return a
def kuwahara(img,r):
    """Classic 4-sector Kuwahara: keeps edges, flattens noise into brush-like dabs."""
    lum=img.mean(2,keepdims=True); h=r//2 or 1
    m=box(img,h); v=box(lum*lum,h)-box(lum,h)**2
    best=None;bv=None
    for sx in(-h,h):
        for sy in(-h,h):
            mm=np.roll(m,(sy,sx),(0,1)); vv=np.roll(v,(sy,sx),(0,1))
            if best is None: best,bv=mm,vv
            else:
                w=vv<bv; best=np.where(w,mm,best); bv=np.where(w,vv,bv)
    return best
def load(n,kind,size=512):
    f=[p for p in glob.glob(f'{RAW}/{n}/*{kind}.jpg')][0]
    return np.asarray(Image.open(f).convert('RGB').resize((size,size),Image.LANCZOS),np.float64)/255
def save(a,n): Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8)).save(f'{OUT}/{n}.png')
SRC=dict(grass=('Grass004',7,1.25),rock=('Rock030',9,1.5),sand=('Ground054',7,1.2),paving=('PavingStones070',7,1.3),
         wood=('Planks012',7,1.3),roof=('RoofingTiles013A',5,1.2),plaster=('PaintedPlaster017',9,1.6),soil=('Ground037',9,1.2))
for k,(n,r,con) in SRC.items():
    a=load(n,'Color'); a=kuwahara(kuwahara(a,r),max(3,r-2))
    # store as detail around 0.5 so shaders control the hue
    low=box(a,60); d=a/np.maximum(low,.02); g=d.mean(2,keepdims=True)
    d=.35*d+.65*g
    save(.5*np.clip(1+(d-1)*con,0,2),k)
    nm=load(n,'NormalGL'); nm=kuwahara(nm,5); save(nm,k+'_n')
# tileable noise: R perlin fbm, G worley fbm, B fine fbm, A unused
rng=np.random.default_rng(7)
def perlin(n,f):
    g=rng.normal(size=(f,f,2)); g/=np.linalg.norm(g,axis=2,keepdims=True)
    t=np.arange(n)*f/n; i=t.astype(int); u=t-i; X,Y=np.meshgrid(u,u); I,J=np.meshgrid(i,i)
    s=lambda x:x*x*x*(x*(x*6-15)+10)
    def dot(a,b): G=g[(J+b)%f,(I+a)%f]; return G[...,0]*(X-a)+G[...,1]*(Y-b)
    top=dot(0,0)*(1-s(X))+dot(1,0)*s(X); bot=dot(0,1)*(1-s(X))+dot(1,1)*s(X)
    return top*(1-s(Y))+bot*s(Y)
def worley(n,f):
    p=rng.random((f,f,2)); t=np.arange(n)*f/n; X,Y=np.meshgrid(t,t); I=X.astype(int);J=Y.astype(int); d=np.full((n,n),9.)
    for a in(-1,0,1):
        for b in(-1,0,1):
            q=p[(J+b)%f,(I+a)%f]; d=np.minimum(d,np.hypot(I+a+q[...,0]-X,J+b+q[...,1]-Y))
    return 1-np.clip(d,0,1)
def norm(a): return (a-a.min())/(a.max()-a.min())
N=512
fb=lambda fn,f0,o: norm(sum(fn(N,f0*2**i)*.5**i for i in range(o)))
save(np.dstack([fb(perlin,4,5),fb(worley,6,4),fb(perlin,24,4)]),'noise')
# painted leaf clusters (alpha cut-out)
def leaves(name,cnt,shape,cols,seed,S=512):
    random.seed(seed); im=Image.new('RGBA',(S*2,S*2),(0,0,0,0)); 
    items=[]
    for i in range(cnt):
        r=(random.random()**.6)*S*.78; a=random.random()*math.tau
        items.append((r,a))
    items.sort(reverse=True)
    for k,(r,a) in enumerate(items):
        cx,cy=S+math.cos(a)*r,S+math.sin(a)*r; L=S*random.uniform(*shape[0]); W=L*random.uniform(*shape[1]); th=a+random.gauss(0,.6)
        t=k/len(items); v=.45+.55*t+random.uniform(-.08,.08); c=random.choice(cols)
        def pts(sc,off=0):
            P=[]
            for s in range(17):
                u=s/16; w=math.sin(math.pi*u**.8)*W*.5*sc; P.append((u*L-L*.5,w))
            P+= [(x,-y) for x,y in P[::-1]]
            return [(cx+x*math.cos(th)-y*math.sin(th)+off,cy+x*math.sin(th)+y*math.cos(th)+off) for x,y in P]
        d=ImageDraw.Draw(im)
        col=lambda m:tuple(int(max(0,min(255,q*255*v*m))) for q in c)+(255,)
        d.polygon(pts(1),fill=col(.78)); d.polygon(pts(.7,-3),fill=col(1.0)); 
        x0,y0=cx-math.cos(th)*L*.45,cy-math.sin(th)*L*.45; x1,y1=cx+math.cos(th)*L*.4,cy+math.sin(th)*L*.4
        d.line([(x0,y0),(x1,y1)],fill=col(1.22),width=5)
    im=im.resize((S,S),Image.LANCZOS)
    # bleed colour under alpha to stop dark mip fringes
    a=np.asarray(im,np.float64)/255; rgb=a[...,:3]*a[...,3:]; al=a[...,3:].copy(); acc=rgb.copy(); w=al.copy()
    for r in(3,9,27,81): acc+=box(rgb,r)*.02; w+=box(al,r)*.02
    out=np.dstack([np.where(al>.6,a[...,:3],acc/np.maximum(w,1e-5)),al[...,0]]); Image.fromarray((np.clip(out,0,1)*255).astype(np.uint8)).save(f'{OUT}/{name}.png')
W=[(1,1,1),(.93,1,.9),(1,.97,.88)]
leaves('leaf_round',150,((.2,.32),(.5,.7)),W,1)
leaves('leaf_needle',330,((.22,.4),(.1,.17)),W,2)
leaves('leaf_blossom',210,((.12,.2),(.75,1.0)),[(1,1,1),(1,.93,.95),(1,.98,.9)],3)
