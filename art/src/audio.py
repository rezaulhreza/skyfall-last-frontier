"""Synthesises every sound effect and the layered soundtrack. Usage: python audio.py <voice dir> (needs numpy, soundfile)."""
import numpy as np, soundfile as sf, os, sys
SR=44100; O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets','audio'); os.makedirs(O,exist_ok=True); rng=np.random.default_rng(7)
T=lambda d:np.arange(int(d*SR))/SR
def filt(x,lo=0,hi=0,o=2):
    X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/SR)+1e-6; g=np.ones_like(f)
    if lo: g/=np.sqrt(1+(lo/f)**(2*o))
    if hi: g/=np.sqrt(1+(f/hi)**(2*o))
    return np.fft.irfft(X*g,len(x))
nz=lambda d:rng.standard_normal(int(d*SR)); ex=lambda d,t,a=.001:np.exp(-T(d)/t)*np.clip(T(d)/a,0,1)
def sweep(d,f0,f1,t): f=f1+(f0-f1)*np.exp(-T(d)/t); return np.sin(2*np.pi*np.cumsum(f)/SR)
def add(*xs):
    n=max(int(o*SR)+len(x) for o,x in xs); y=np.zeros(n)
    for o,x in xs: i=int(o*SR); y[i:i+len(x)]+=x
    return y
def verb(x,t=.6,mix=.25,lo=200,hi=5000):
    ir=filt(nz(t*3),lo,hi)*np.exp(-T(t*3)/(t*.45)); ir/=np.sqrt((ir**2).sum()); n=len(x)+len(ir); y=np.fft.irfft(np.fft.rfft(x,n)*np.fft.rfft(ir,n),n); y[:len(x)]=y[:len(x)]*mix+x; y[len(x):]*=mix; return y
def save(n,x,g=.9,drive=0):
    if drive: x=np.tanh(x/np.abs(x).max()*drive)
    x=x/np.abs(x).max()*g; k=min(400,len(x)//4); x[-k:]*=np.linspace(1,0,k); e=np.nonzero(np.abs(x)>.0012)[0]; sf.write(f'{O}/{n}.wav',x[:e[-1]+1],SR,subtype='PCM_16')
tone=lambda f,d,t,h=(1,.4,.2):sum(a*np.sin(2*np.pi*f*(i+1)*T(d)) for i,a in enumerate(h))*ex(d,t,.003)
metal=lambda d,t,f=(1200,1893,2741,3907,5210),s=1:sum(np.sin(2*np.pi*q*s*T(d)+i)*np.exp(-T(d)/(t/(1+i*.4)))/(1+i*.5) for i,q in enumerate(f))
# weapons: crack + body + thump + mechanism + tail, each with its own balance
save('shot_carbine',verb(add((0,filt(nz(.12),1800,9000)*ex(.12,.012)*1.1),(0,filt(nz(.25),250,2600)*ex(.25,.045)),(0,sweep(.2,190,62,.03)*ex(.2,.06)*1.3),(.045,metal(.06,.012)*.07)),.45,.30),.8,2.4)
save('shot_shotgun',verb(add((0,filt(nz(.2),900,7000)*ex(.2,.025)*1.1),(0,filt(nz(.5),90,1500)*ex(.5,.10)*1.7),(0,sweep(.4,150,40,.05)*ex(.4,.13)*1.9),(.36,filt(nz(.05),1500,6000)*ex(.05,.010)*.35),(.48,filt(nz(.05),1200,5000)*ex(.05,.012)*.4)),.7,.35),.95,3)
save('shot_sniper',verb(add((0,filt(nz(.1),2500,14000)*ex(.1,.008)*1.7),(0,filt(nz(.5),160,2200)*ex(.5,.075)*1.2),(0,sweep(.5,240,45,.035)*ex(.5,.11)*1.7),(.10,filt(nz(1.2),300,2500)*ex(1.2,.35,.05)*.20)),1.3,.45,150,4000),.95,2.8)
save('shot_rocket',verb(add((0,sweep(.35,120,45,.06)*ex(.35,.10)*1.8),(0,filt(nz(.9),300,3500)*ex(.9,.26,.02)*.9),(.03,filt(nz(.8),80,700)*ex(.8,.22,.02))),.8,.3),.9,2.2)
x=filt(nz(2.2),180,2400)*(1+.3*np.sin(2*np.pi*31*T(2.2)))*np.clip(T(2.2)/.05,0,1)*np.exp(-T(2.2)/1.0); save('rocket_fly',x,.5)
save('explosion',verb(add((0,filt(nz(.15),600,9000)*ex(.15,.02)*1.0),(0,filt(nz(2.2),30,900)*ex(2.2,.42,.004)*2.4),(0,sweep(1.4,110,26,.12)*ex(1.4,.42)*2.6),*[(rng.uniform(.15,1.1),filt(nz(.08),700,5000)*ex(.08,.015)*rng.uniform(.05,.22)) for _ in range(16)]),1.5,.35,80,2500),.98,3.2)
save('meteor',filt(nz(2.6),90,1600)*(T(2.6)/2.4)**2*np.clip((2.6-T(2.6))/.15,0,1)+.5*sweep(2.6,520,90,1.1)*(T(2.6)/2.6)**2*np.clip((2.6-T(2.6))/.15,0,1),.8)
click=lambda f=2500,g=1:add((0,filt(nz(.03),f*.5,f*2)*ex(.03,.005)*g),(0,metal(.05,.010,s=f/2500)*.10*g))
save('reload',add((.0,click(1800)),(.22,filt(nz(.10),500,2500)*ex(.10,.03,.01)*.4),(.95,click(1300,1.3)),(1.0,sweep(.06,180,90,.02)*ex(.06,.02)*.5),(1.5,click(2600)),(1.62,click(1900,1.2))),.6); save('empty',click(3200),.4); save('switch',add((0,filt(nz(.12),400,3000)*ex(.12,.03,.02)*.5),(.09,click(1700,.8))),.45)
sw=lambda d,lo,hi,g=1:filt(nz(d),lo,hi)*np.sin(np.pi*np.clip(T(d)/d,0,1))**2*g
save('swing',sw(.28,400,2600),.45); save('chop',verb(add((0,filt(nz(.1),500,5000)*ex(.1,.014)),(0,sweep(.16,240,95,.03)*ex(.16,.045)*1.1),(0,metal(.12,.03,(900,1430,2210))*.12)),.2,.15),.8)
save('pickup',add((0,tone(660,.16,.05)),(.07,tone(990,.24,.08))),.45); save('chest',verb(add((0,filt(nz(.25),200,1800)*ex(.25,.06,.02)*.7),(.05,click(1200,.9)),*[(.18+i*.07,tone(f,.5,.18)*.35) for i,f in enumerate((587,740,880,1175))]),.7,.3),.7)
save('hit_body',add((0,filt(nz(.09),300,2200)*ex(.09,.02)),(0,sweep(.12,200,80,.02)*ex(.12,.03)*1.2)),.7); save('hit_shield',add((0,metal(.16,.035,(1500,2310,3120))*.25),(0,filt(nz(.08),1500,7000)*ex(.08,.015)*.8)),.6); save('shield_break',verb(add((0,filt(nz(.4),1800,10000)*ex(.4,.09)),*[(rng.uniform(0,.22),metal(.25,.05,s=rng.uniform(.8,1.7))*.16) for _ in range(9)],(0,sweep(.4,900,180,.12)*ex(.4,.12)*.5)),.5,.25),.8)
save('hitmark',add((0,tone(1500,.05,.012,(1,.2))),(0,filt(nz(.02),2500,9000)*ex(.02,.004)*.6)),.4); save('hit_head',add((0,tone(1900,.14,.035,(1,.5,.3))),(.03,tone(2540,.16,.05,(1,.3)))),.5)
save('elim',verb(add((0,sweep(.9,1400,220,.3)*ex(.9,.28,.01)*.5),*[(i*.035,tone(f,.6,.16)*.25) for i,f in enumerate((1318,1175,988,880,740,587,494))],(0,filt(nz(.9),1500,8000)*ex(.9,.25,.05)*.25)),.8,.35),.7); save('elim_ui',verb(add((0,tone(440,.3,.09)),(.09,tone(660,.3,.09)),(.18,tone(880,.5,.16))),.4,.2),.55)
save('use',add((0,filt(nz(.4),700,4000)*ex(.4,.12,.05)*.4),(.1,click(1500,.6)),(.5,click(1900,.6)),(.9,filt(nz(.4),500,2500)*ex(.4,.12,.05)*.35)),.4); save('heal',verb(add(*[(i*.08,tone(f,.6,.22,(1,.2))*.5) for i,f in enumerate((523,659,784,1047))]),.6,.3),.5)
g=sweep(1.5,70,340,.5)*ex(1.5,.5,.08)+.5*sweep(1.5,140,690,.5)*ex(1.5,.45,.1); save('gravity',verb(add((0,g),(0,sweep(.5,160,38,.07)*ex(.5,.15)*1.4),(0,filt(nz(1.2),300,3000)*ex(1.2,.35,.1)*.35)),1.0,.4),.85); save('repair',verb(add((0,sweep(.8,300,900,.4)*ex(.8,.3,.05)*.5),*[(i*.09,click(2200,.5)) for i in range(5)],(.3,tone(880,.7,.25)*.4)),.6,.3),.55)
save('jump',add((0,sw(.16,300,1800))),.3); save('land',add((0,filt(nz(.14),120,1400)*ex(.14,.03)),(0,sweep(.14,130,55,.03)*ex(.14,.04)*1.2)),.6); save('jump_pad',verb(add((0,sweep(.7,120,900,.25)*ex(.7,.22,.01)),(0,sweep(.3,130,45,.05)*ex(.3,.1)*1.2),(0,sw(.6,500,4000,.5))),.5,.25),.7)
save('wing',add((0,sw(.35,150,1800)),(.10,sw(.3,300,2500,.6)),(0,filt(nz(.08),200,900)*ex(.08,.02)*.8)),.7); save('slide',filt(nz(.75),350,3200)*ex(.75,.3,.04),.45); save('mantle',add((0,filt(nz(.12),250,1800)*ex(.12,.03)),(.16,filt(nz(.14),300,2200)*ex(.14,.04,.01)*.7)),.5)
save('swim',filt(nz(.5),250,1600)*np.sin(np.pi*T(.5)/.5)**2*(1+.5*np.sin(2*np.pi*9*T(.5))),.4); save('splash',add((0,filt(nz(.7),300,5000)*ex(.7,.16,.01)),(0,sweep(.3,240,80,.06)*ex(.3,.08)),*[(rng.uniform(.1,.5),sweep(.06,rng.uniform(500,900),1400,.03)*ex(.06,.02)*.2) for _ in range(9)]),.7); save('zip',filt(nz(1.4),900,5000)*(1+.5*np.sign(np.sin(2*np.pi*46*T(1.4))))*ex(1.4,.7,.08)+.3*sweep(1.4,400,760,.5)*ex(1.4,.5,.1),.5)
save('step_grass',filt(nz(.12),500,4500)*ex(.12,.028,.008),.5); save('step_stone',add((0,filt(nz(.07),500,3500)*ex(.07,.011)),(0,sweep(.08,170,80,.02)*ex(.08,.02)*.8),(.035,filt(nz(.06),1200,5000)*ex(.06,.012)*.3)),.5); save('step_wood',add((0,filt(nz(.08),200,1800)*ex(.08,.015)),(0,tone(150,.12,.03)*1.1)),.55)
save('build',verb(add((0,sweep(.14,300,120,.03)*ex(.14,.04)),(0,filt(nz(.08),600,4000)*ex(.08,.015)*.8),(.09,click(1500,.9)),(.10,sweep(.25,500,1000,.1)*ex(.25,.07)*.3)),.25,.2),.6); save('deny',add((0,tone(196,.12,.05,(1,.6,.5))),(.11,tone(165,.18,.07,(1,.6,.5)))),.4)
def brk(n,lo,hi,t,extra,k=14): save(n,verb(add((0,filt(nz(.6),lo,hi)*ex(.6,t)*1.3),(0,sweep(.3,170,50,.05)*ex(.3,.08)),*[(rng.uniform(.02,.5)**1.3,extra()*rng.uniform(.12,.5)) for _ in range(k)]),.4,.22),.85,1.6)
brk('break_stone',150,2600,.09,lambda:filt(nz(.07),400,3000)*ex(.07,.014)); brk('break_wood',250,3400,.05,lambda:add((0,filt(nz(.05),700,4500)*ex(.05,.007)),(0,tone(rng.uniform(180,420),.07,.018)*.7))); brk('break_metal',500,6000,.05,lambda:metal(.22,.05,s=rng.uniform(.4,.9))*.5,10); brk('break_crystal',1800,10000,.05,lambda:metal(.3,.07,s=rng.uniform(1.0,1.9))*.5,14)
save('crumble',verb(filt(nz(1.8),70,1300)*ex(1.8,.5,.05)*(.6+.8*np.abs(filt(nz(1.8),2,14))/.02*.02)+add(*[(rng.uniform(0,1.3),filt(nz(.09),300,2600)*ex(.09,.02)*rng.uniform(.3,1.2)) for _ in range(22)],(1.79,np.zeros(int(.01*SR)))) [:int(1.8*SR)],.6,.25),.85,1.5)
t=T(5.5); save('collapse',filt(nz(5.5),22,320)*np.clip(t/.3,0,1)*np.exp(-t/2.2)*3+add(*[(rng.uniform(0,3.6),filt(nz(.4),90,1500)*ex(.4,.09)*rng.uniform(.4,1.5)) for _ in range(34)],(5.49,np.zeros(int(.01*SR)))) [:len(t)]+sweep(5.5,62,24,1.0)*np.exp(-t/1.8)*1.6,.98,2.2)
save('deploy',add((0,sw(.9,200,3500)),(0,filt(nz(.2),100,900)*ex(.2,.05)*1.2)),.7); save('whiz',filt(nz(.22),1500,7000)*np.exp(-((T(.22)-.07)/.035)**2)+.5*sweep(.22,2600,1100,.08)*np.exp(-((T(.22)-.07)/.04)**2),.4); save('ricochet',sweep(.4,3400,1300,.16)*ex(.4,.1)*.6+filt(nz(.4),2000,8000)*ex(.4,.02),.4); save('clink',metal(.18,.04,(1900,3010,4420)),.5)
save('alarm',verb(add(*[(i*.42,(tone(466,.34,.4,(1,.5,.35,.2))+tone(698,.34,.4,(.6,.3)))*np.clip((.34-T(.34))/.04,0,1)) for i in range(3)]),.8,.35),.6); save('click',add((0,tone(880,.06,.015,(1,.3))),(0,filt(nz(.02),1500,6000)*ex(.02,.004)*.5)),.4); save('tick',tone(1320,.03,.008,(1,.2)),.3); save('ping',verb(add((0,tone(1175,.4,.12,(1,.2))),(.12,tone(1568,.5,.16,(1,.2)))),.4,.25),.5)
save('defeat',verb(add(*[(i*.22,tone(f,1.4,.5,(1,.5,.3,.15))) for i,f in enumerate((440,349,294,220))]),1.2,.4),.6)
# ---- soundtrack, written into circular buffers so every stem loops cleanly
midi=lambda n:440*2**((n-69)/12)
class Stem:
    def __init__(s,bpm,bars): s.b=60/bpm; s.n=int(round(bars*4*s.b*SR)); s.x=np.zeros((s.n,2))
    def put(s,beat,x,g=1,pan=0): i=(int(beat*s.b*SR)+np.arange(len(x)))%s.n; np.add.at(s.x,(i,0),x*g*(1-max(pan,0))); np.add.at(s.x,(i,1),x*g*(1+min(pan,0)))
    def verb(s,t,mix,lo=250,hi=6000):
        for c in(0,1): ir=np.zeros(s.n); k=min(s.n,int(t*3*SR)); ir[:k]=filt(rng.standard_normal(k),lo,hi)*np.exp(-np.arange(k)/SR/(t*.4)); ir/=np.sqrt((ir**2).sum()); s.x[:,c]+=np.fft.irfft(np.fft.rfft(s.x[:,c])*np.fft.rfft(ir),s.n)*mix
    def save(s,n,g): x=np.tanh(s.x/np.abs(s.x).max()*1.5); sf.write(f'{O}/mus_{n}.ogg',(x/np.abs(x).max()*g).astype(np.float32),SR,format='OGG',subtype='VORBIS')
def saw(f,d,det=.004,k=3): return sum(((T(d)*f*(1+det*(i-(k-1)/2))+rng.random())%1)*2-1 for i in range(k))/k
def pad(f,d,hi=1400): e=np.clip(T(d)/(d*.25),0,1)*np.clip((d-T(d))/(d*.3),0,1); return filt(saw(f,d,.006,5),0,hi)*e
def pluck(f,d=.7,b=3200): x=saw(f,d,.002,2); y=filt(x,0,b)*np.exp(-T(d)/.07)+filt(x,0,b*.35)*np.exp(-T(d)/.2); return y*np.clip(T(d)/.003,0,1)
kick=lambda:sweep(.4,170,46,.028)*ex(.4,.13)+filt(nz(.4),2000,8000)*ex(.4,.004)*.25; snare=lambda:filt(nz(.3),900,8000)*ex(.3,.07)*.8+sweep(.3,260,170,.03)*ex(.3,.05)*.7; hat=lambda t=.025:filt(nz(.15),7000,15000)*ex(.15,t); tom=lambda f:sweep(.5,f*1.7,f,.05)*ex(.5,.16)
CH=[(50,(62,65,69,72,76)),(46,(58,62,65,69,74)),(53,(60,65,69,72,79)),(48,(60,64,67,71,74)),(50,(62,65,69,74,77)),(43,(58,62,67,70,74)),(46,(58,65,69,74,77)),(45,(57,61,64,69,73))]
def score(bpm,name):
    a=Stem(bpm,16)
    for i in range(16):
        r,c=CH[(i//2)%8]
        if i%2==0:
            for k,n in enumerate(c[:4]): a.put(i*4,pad(midi(n),a.b*8.6),.16,(-.5,.5,-.2,.2)[k])
            a.put(i*4,pad(midi(r-12),a.b*8.4,500),.35)
        pat=(0,2,4,1,3,2,4,3) if name=='calm' else (0,1,2,3,4,3,2,1)
        for s in range(8): a.put(i*4+s*.5,pluck(midi(c[pat[s]]+(12 if name=='menu' and s%4==3 else 0))),.24 if s%2==0 else .15,.5*np.sin(s*1.7+i))
        if name=='calm': [a.put(i*4+s*.5+.25,hat(),.05,.3) for s in range(8)]
        else:
            for s in range(4): a.put(i*4+s,kick(),.38 if s%2==0 else .0)
            a.put(i*4+1,snare(),.10); a.put(i*4+3,snare(),.10); [a.put(i*4+s*.5+.5,hat(.04),.06,-.3) for s in range(0,8,2)]
    if name=='menu':
        for b,n,l in((0,81,3),(3,79,1),(4,77,3),(8,76,3),(11,74,1),(12,72,4),(16,74,3),(19,77,1),(20,81,4),(24,79,3),(27,76,1),(28,74,4)):
            for o in(0,32): d=l*a.b; x=filt(saw(midi(n),d,.003,3),0,2200)*np.clip(T(d)/.05,0,1)*np.clip((d-T(d))/.12,0,1); a.put(b+o,x,.13,.15)
    a.verb(1.6,.55); a.save(name,.8)
score(112,'calm'); score(98,'menu')
c=Stem(112,16)
for i in range(16):
    r=CH[(i//2)%8][0]
    for s in(0,1,2,3): c.put(i*4+s,kick(),.85)
    for s in(1,3): c.put(i*4+s,snare(),.55)
    for s in range(16): c.put(i*4+s*.25,hat(.02 if s%4 else .035),.16 if s%2==0 else .09,.35*(-1)**s)
    for s in range(8): d=.24; x=filt(saw(midi(r-12+(12 if s in(3,6) else 0)),d,.004,3),30,900 if s%2 else 1500)*np.clip((d-T(d))/.05,0,1)*np.clip(T(d)/.004,0,1); c.put(i*4+s*.5,x,.62)
    if i%4==3: [c.put(i*4+2.5+k*.25,tom(150-k*18),.5,(-.4,.4)[k%2]) for k in range(6)]
c.verb(.5,.12); c.save('combat',.75)
f=Stem(112,16)
for i in range(16):
    r,h=CH[(i//2)%8]
    for s in range(16): f.put(i*4+s*.25,pluck(midi(h[(s*3+i)%5]+12),.4,5200),.30 if s%4==0 else .19,.6*np.sin(s*.9))
    for s in(0,.75,1.5,2.5,3.25): f.put(i*4+s,tom(82),.55)
    d=f.b*4; f.put(i*4,filt(saw(midi(r),d,.012,5),60,1100+500*(i%4))*(.55+.45*np.abs(np.sin(np.pi*2*T(d)/f.b))),.30)
    if i%8>=4: n=h[(i*2)%5]+12; d=f.b*3.6; f.put(i*4,filt(saw(midi(n),d,.005,4),0,3200)*np.clip(T(d)/.08,0,1)*np.clip((d-T(d))/.3,0,1),.28)
f.verb(.9,.3); f.save('final',.72)
v=Stem(112,4)
for b_,ns in((0,(62,69,74)),(1,(64,69,76)),(1.5,(65,72,77)),(2.5,(67,72,79)),(4,(69,74,78,81,86))):
    for n in ns: d=v.b*(6 if b_==4 else 1.2); v.put(b_,filt(saw(midi(n),d,.006,5),0,3800)*np.clip(T(d)/.02,0,1)*np.clip((d-T(d))/(d*.6),0,1),.3)
    v.put(b_,kick(),.8)
v.verb(1.4,.4); v.save('victory',.9); x=v.x.mean(1)
save('victory',verb(add(*[(i*.10,tone(q,1.0,.3)) for i,q in enumerate((587,740,880,1175))]),1.0,.35),.6)
for w in os.listdir(sys.argv[1]):
    y,sr=sf.read(f'{sys.argv[1]}/{w}'); n=int(len(y)*SR/sr); y=np.interp(np.arange(n)*sr/SR,np.arange(len(y)),y); y=filt(y,140,9500); save('vo_'+w[:-4],verb(y,.35,.14,400,5000),.92,1.4)
print(len(os.listdir(O)),'files')
