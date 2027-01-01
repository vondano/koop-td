"""Erzeugt alle Klaenge des Spiels aus dem Kenney-Paket 'Sci-Fi Sounds' (CC0) und Synthese.
Aufruf: klaenge.py <entpacktes Kenney-Paket> <Zielordner>"""
import sys,os,wave,subprocess,numpy as np
D,O=sys.argv[1:3]; SR=44100; R=np.random.default_rng(7)
def load(n,_c={}):
    if n not in _c:
        b=subprocess.run(['ffmpeg','-v','error','-i',f'{D}/Audio/{n}.ogg','-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True,check=True).stdout
        x=np.frombuffer(b,'<f4').astype(float); a=np.abs(x); i=np.argmax(a>a.max()*.03); x=x[i:]; _c[n]=x/a.max()
    return _c[n].copy()
def pit(x,r): return np.interp(np.arange(0,len(x)-1,r),np.arange(len(x)),x)
def filt(x,lo=0,hi=1e9):
    n=len(x); m=n+4096; f=np.fft.rfftfreq(m,1/SR); X=np.fft.rfft(x,m)
    g=1/np.sqrt(1+(f/hi)**4)
    if lo: g=g*(f/lo)**2/np.sqrt(1+(f/lo)**4)
    return np.fft.irfft(X*g,m)[:n]
def t(s): return np.arange(int(s*SR))/SR
def dec(x,tau,att=.001):
    k=np.arange(len(x))/SR; return x*np.exp(-k/tau)*np.minimum(1,k/att)
def noise(s,lo,hi,tau): 
    x=dec(filt(R.standard_normal(int(s*SR)),lo,hi),tau); return x/np.abs(x).max()
def sub(f0,f1,s,tau):
    k=t(s); f=f1+(f0-f1)*np.exp(-k/(s*.18)); return dec(np.sin(2*np.pi*np.cumsum(f)/SR),tau,.002)
def fade(x,s=.03):
    n=min(len(x),int(s*SR)); x=x.copy(); x[-n:]*=np.linspace(1,0,n); return x
def add(b,x,at,g=1.):
    i=int(at*SR); n=min(len(x),len(b)-i)
    if n>0: b[i:i+n]+=x[:n]*g
def sat(x,d): return np.tanh(x*d)/np.tanh(d)
def norm(x,p=.9): return x*p/np.abs(x).max()
def rev(x,s=1.,wet=.2,hi=5000):
    n=int(s*SR); out=[]
    for c in range(2):
        ir=filt(np.random.default_rng(c+3).standard_normal(n)*np.exp(-np.arange(n)/SR/(s/5)),150,hi); ir/=np.sqrt((ir**2).sum())
        m=len(x)+n; w=np.fft.irfft(np.fft.rfft(x,m)*np.fft.rfft(ir,m),m); d=np.zeros(m); d[:len(x)]=x; out.append(d+w*wet)
    return np.array(out).T
# --- Einzelklaenge, mono
def mg(v=0):
    b=np.zeros(int(.22*SR)); p=R.uniform(.94,1.06)
    add(b,noise(.05,1800,9000,.008),0,.55); add(b,dec(pit(load(f'explosionCrunch_00{v%3}'),1.5*p),.035),0,1.)
    add(b,sub(190*p,70,.12,.035),0,.9); add(b,dec(filt(pit(load(f'impactMetal_00{v%5}'),1.7*p),1200),.03),.012,.22)
    return norm(sat(b,2.2))
def haub():
    b=np.zeros(int(2.6*SR))
    add(b,noise(.12,900,7000,.018),0,.7); add(b,pit(load('explosionCrunch_003'),.72),0,.8); add(b,sub(130,34,1.1,.32),0,1.3)
    add(b,filt(pit(load('lowFrequency_explosion_000'),.9),0,900),0,.8); b=sat(b,1.9)
    add(b,filt(pit(load('doorClose_001'),.8),250),.85,.28); add(b,pit(load('impactMetal_003'),.7),1.25,.2)
    return norm(fade(b))
def rail():
    b=np.zeros(int(2.8*SR)); k=t(.75); f=140*np.exp(k*2.6)
    c=sum(np.sin(2*np.pi*np.cumsum(f*h)/SR+a)/h for h,a in((1,0),(2.01,1),(3.02,2),(5.03,.5)))*(k/.75)**2.2
    c*=1+.35*np.sin(2*np.pi*np.cumsum(20+60*k)/SR); add(b,fade(c,.01),0,.2)
    add(b,filt(pit(load('forceField_002'),1.3),500),.1,.12)
    add(b,noise(.1,2500,14000,.012),.77,1.1); add(b,pit(load('laserLarge_002'),.62),.77,.75); add(b,sub(240,42,.6,.14),.77,1.2)
    add(b,dec(pit(load('explosionCrunch_002'),1.05),.25),.77,.7); b[int(.77*SR):]=sat(b[int(.77*SR):],1.8)
    e=dec(filt(pit(load('thrusterFire_001'),1.6)[:int(1.3*SR)],2500),.4,.05); add(b,e,.95,.16)
    return norm(fade(b))
def schrei(s=.6,f0=900,f1=420,seed=1,rauh=55):
    r=np.random.default_rng(seed); k=t(s); w=np.convolve(r.standard_normal(len(k)),np.ones(500)/500,'same')*18
    f=(f1+(f0-f1)*np.sin(np.pi*(k/s)**.7)**.8)*(1+.10*w+.05*np.sin(2*np.pi*31*k)); ph=np.cumsum(f)/SR
    x=2*(ph%1)-1+.7*(2*((ph*1.51)%1)-1)
    x=x*(.55+.45*np.sin(2*np.pi*rauh*k))+.35*r.standard_normal(len(k))
    x=.5*filt(x,250,900)+filt(x,1300,2600)+.5*filt(x,3200,6500)
    return norm(x*np.sin(np.pi*np.minimum(1,(k/s)**.45))**.7,1)
def knurr(s=1.1,seed=2):
    r=np.random.default_rng(seed); k=t(s); w=np.convolve(r.standard_normal(len(k)),np.ones(900)/900,'same')*24
    ph=np.cumsum(62*(1+.25*w)*(1-.2*k/s))/SR; x=(ph%1)**6*2-.3; x+=.25*r.standard_normal(len(k))*(ph%1)**3
    x=filt(x,60,420)+1.3*filt(x,500,1500); return norm(x*np.sin(np.pi*k/s)**.6,1)
def knack(n,s,seed):
    r=np.random.default_rng(seed); b=np.zeros(int((s+.1)*SR))
    for a in np.sort(r.uniform(0,s,n)): add(b,filt(pit(load(f'impactMetal_00{r.integers(5)}'),r.uniform(2.6,4))[:900],1500,6000)*np.exp(-np.arange(900)/160),a,r.uniform(.3,1))
    return norm(b,1)
def platz(v=0):
    b=np.zeros(int(.9*SR)); p=[1,.85,1.18][v%3]
    add(b,sub(170*p,50,.2,.05),0,.8); add(b,pit(load('slime_000'),.8*p),0,1.1); add(b,dec(pit(load('slime_001'),1.2*p),.25),.03,.7)
    add(b,dec(filt(load('explosionCrunch_000'),200,3000),.06),0,.55); add(b,knack(7,.25,v+5),.02,.3)
    return norm(sat(b,1.6))
def alien():
    b=np.zeros(int(3.6*SR)); add(b,knurr(),0,.55); add(b,knack(9,.7,3),.25,.16); add(b,filt(pit(load('slime_001'),.7)[:int(1.*SR)],100,3000),.1,.25)
    add(b,schrei(.65,1000,430,4),1.15,.75); add(b,schrei(.45,1250,260,9,38),2.0,.6); add(b,platz(0),2.3,1.)
    return norm(fade(b))
def expl():
    b=np.zeros(int(3.2*SR)); add(b,noise(.15,600,9000,.03),0,.8); add(b,pit(load('explosionCrunch_004'),.62),0,1.); add(b,pit(load('explosionCrunch_001'),.95),.03,.5)
    add(b,sub(110,28,1.6,.45),0,1.5); add(b,filt(pit(load('lowFrequency_explosion_000'),.7),0,700),.02,.9); b=sat(b,2.1)
    for a in R.uniform(.5,2.2,14): add(b,filt(pit(load(f'impactMetal_00{R.integers(5)}'),R.uniform(.9,2)),600,5000),a,R.uniform(.02,.08)*(2.6-a))
    return norm(fade(b,.2))
def alarm():
    b=np.zeros(int(1.9*SR))
    for a,f in((0,392),(.32,311),(.75,392),(1.07,311)):
        k=t(.28); x=sum(np.sin(2*np.pi*f*h*k)/h for h in(1,2,3,4,5)); add(b,fade(np.sin(np.pi*k/.28)**.35*filt(x,200,3500),.05),a,.4); add(b,sub(80,48,.3,.12),a,.5)
    return norm(b)

def hall(x,s=.6,wet=.15,hi=4000):
    r=rev(x,s,wet,hi).mean(1); a=np.abs(r); k=np.nonzero(a>a.max()*.002)[0][-1]; return fade(r[:k+1],.05)
def lauf(f,ph=0): return np.sin(2*np.pi*np.cumsum(f)/SR+ph)
def chor(f,s,det=(-.4,0,.4),h=(1,2,3,4,5)): 
    k=t(s); return sum(np.sin(2*np.pi*f*2**(d/12)*n*k+n*d*9)/n for d in det for n in h)
def schleife(x,ub=.5):
    """nahtlos: das Ende blendet in den Anfang ueber"""
    n=int(ub*SR); m=len(x)-n; y=x[:m].copy(); w=np.sin(np.linspace(0,np.pi/2,n)); y[:n]=x[:n]*w+x[m:]*np.cos(np.linspace(0,np.pi/2,n)); return y
def sfx(name,x,peak=.8):
    x=fade(np.asarray(x),.02); x=x*peak/np.abs(x).max(); w=wave.open(f'{O}/{name}.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
def ogg(name,x,peak=.7):
    x=x*peak/np.abs(x).max(); ch=1 if x.ndim==1 else 2
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac',str(ch),'-i','-','-c:a','libvorbis','-q:a','4',f'{O}/{name}.ogg'],input=x.astype('<f4').tobytes(),check=True)
# --- Tuerme
for j in range(6): sfx(f'mg_{j+1}',hall(mg(j),.35,.1),.75)
for j in range(4):
    b=np.zeros(int(.4*SR)); add(b,pit(mg(j+3),.8),0); add(b,sub(120,48,.25,.07),0,.5); b=norm(sat(b,1.5)); sfx(f'held_mg_{j+1}',hall(b,.4,.12),.8)
H=haub()
for j,p in enumerate((1,.93,1.08)): sfx(f'haubitze_{j+1}',hall(pit(H,p),.9,.16,3000),.85)
def einschlag(p,tief=1.):
    b=np.zeros(int(1.5*SR)); add(b,noise(.08,500,7000,.02),0,.6); add(b,pit(load('explosionCrunch_001'),.85*p),0,1); add(b,sub(120*p,36,.8,.2),0,1.1*tief); add(b,filt(pit(load('lowFrequency_explosion_001'),.9*p),0,800),.01,.7); return norm(fade(sat(b,1.9),.2))
for j,p in enumerate((1,.88,1.12)): sfx(f'einschlag_{j+1}',hall(einschlag(p),.8,.15,3000),.82)
for j,p in enumerate((1.5,1.75,1.35)): sfx(f'knall_{j+1}',hall(einschlag(p,.6)[:int(.8*SR)],.4,.1,3500),.75)
E=expl(); sfx('explosion_1',hall(E,1.6,.2,2500),.88); sfx('explosion_2',hall(pit(expl(),.9),1.6,.2,2500),.88)
b=np.zeros(int(6.5*SR)); add(b,expl(),0,1); add(b,pit(load('explosionCrunch_004'),.35),.05,.9); add(b,sub(75,22,4.,1.3),0,1.6); add(b,dec(filt(np.resize(load('spaceEngineLow_001'),int(5*SR)),0,300),1.5,.3),.4,1.1); sfx('atom',hall(fade(sat(b,1.8),1.),2.6,.25,1800),.95)
Rr=rail(); c=int(.77*SR); sfx('rail_laden',Rr[int(.05*SR):c],.4)
for j,p in enumerate((1,1.1)): sfx(f'rail_{j+1}',hall(pit(Rr[c:],p),1.,.16),.85)
def blitz(p):
    b=np.zeros(int(1.9*SR)); add(b,noise(.3,1500,14000,.05),0,1); r=np.random.default_rng(int(p*10))
    for a in np.cumsum(r.exponential(.03,22)): add(b,noise(.03,1200,12000,.006),a,.8*np.exp(-a*2.5))
    add(b,sub(150*p,30,1.4,.35),0,1.3); add(b,pit(load('explosionCrunch_004'),.8*p),.02,.7); add(b,dec(pit(load('laserLarge_004'),.45*p),.3),0,.5); return norm(fade(sat(b,1.9),.3))
sfx('blitz_1',hall(blitz(1),1.4,.2),.88); sfx('blitz_2',hall(blitz(1.2),1.4,.2),.88)
def zisch(p):
    b=np.zeros(int(.3*SR)); r=np.random.default_rng(int(p*100))
    for a in np.cumsum(r.exponential(.014,14)): add(b,noise(.02,2500,12000,.004),a,np.exp(-a*9)*r.uniform(.5,1))
    return norm(b+.25*np.pad(dec(chor(170*p,.2)[:int(.2*SR)],.06),(0,int(.1*SR))))
for j,p in enumerate((1,1.2,.85)): sfx(f'kette_{j+1}',zisch(p),.5)
def frost(p):
    b=np.zeros(int(1.*SR)); r=np.random.default_rng(int(p*31))
    for a in r.uniform(0,.45,16):
        f=r.uniform(2200,6200)*p; add(b,dec(np.sin(2*np.pi*f*t(.25))+.5*np.sin(2*np.pi*f*2.76*t(.25)),r.uniform(.02,.07)),a,r.uniform(.2,.7)*(1-a))
    add(b,dec(filt(R.standard_normal(int(.8*SR)),3000,9000),.2,.05),0,.12); return b
for j,p in enumerate((1,.85)): sfx(f'frost_{j+1}',hall(frost(p),.8,.25,8000),.5)
def brand(p):
    x=pit(load('thrusterFire_002'),1.1*p)[:int(1.*SR)]; b=np.zeros(int(1.1*SR)); add(b,dec(filt(x,120,5000),.3,.03),0,1.2); add(b,sub(110*p,45,.4,.12),0,.8); add(b,noise(.1,300,3000,.03),0,.4); return norm(fade(sat(b,1.5),.1))
for j,p in enumerate((1,1.2)): sfx(f'brand_{j+1}',brand(p),.75)
k=t(2.6); f=55+240*(k/2.6)**3; b=(lauf(f)+.5*lauf(f*1.5,1)+.3*lauf(f*2.02,2))*(k/2.6)**.5*(1+.4*np.sin(2*np.pi*np.cumsum(6+18*k)/SR)); b+=.5*filt(R.standard_normal(len(k)),300,1800)*(k/2.6)**2; b=np.pad(fade(b,.04),(0,int(.8*SR))); add(b,einschlag(.8),2.55,1.8); sfx('sog',hall(b,1.2,.2,3000),.8)
# --- Dauertoene
fl=filt(load('thrusterFire_002'),110,5200); ogg('flamme_dauer',schleife(sat(norm(fl),1.6)),.6)
k=t(4); b=chor(110,4,(-.12,0,.12),(1,2,3,4,6,8))*(1+.12*np.sin(2*np.pi*9*k)); b+=.35*filt(R.standard_normal(len(k)),2500,9000)*(.6+.4*np.sin(2*np.pi*28*k)); ogg('laser_dauer',schleife(b),.5)
# Gefechtsteppich: viele ferne Schuesse und Treffer
b=np.zeros(int(9*SR)); a=0
FAR=[filt(mg(j),90,2300) for j in range(8)]; PL=[filt(platz(j),120,4000) for j in range(3)]
while a<8.6: add(b,FAR[R.integers(8)],a,R.uniform(.1,.5)); a+=R.exponential(.022)
a=0
while a<8.4: add(b,PL[R.integers(3)],a,R.uniform(.1,.35)); a+=R.exponential(.13)
ogg('gefecht_dauer',schleife(sat(norm(b),2.)),.6)
# Kettengeschuetze: Viele Tuerme verschmelzen zu einem Rauschen aus sehr dichten, kurzen Schuessen. Es atmet unregelmaessig,
# damit es nicht eintoenig wird. Nur aus den fertigen mg_1 bis mg_6, laeuft deshalb auch allein (rauschen.py).
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'rauschen.py')).read())
# Schwarm: Trippeln, Knurren, Zirpen
b=np.zeros(int(8*SR)); a=0
TR=[knack(1,.01,s) for s in range(12)]; 
while a<7.8: add(b,TR[R.integers(12)],a,R.uniform(.05,.4)); a+=R.exponential(.012)
for s in range(16): add(b,pit(knurr(R.uniform(.7,1.4),40+s),R.uniform(.8,1.3)),R.uniform(0,6.4),R.uniform(.25,.6))
for s in range(9): add(b,filt(schrei(R.uniform(.12,.3),R.uniform(1200,2000),R.uniform(500,800),60+s,40),400,4000),R.uniform(0,7.4),R.uniform(.05,.14))
ogg('schwarm_dauer',schleife(b),.6)
# Umgebung je Akt, stereo
def wind(s,lo,hi,seed,tempo=.12):
    out=[]
    for c in range(2):
        r=np.random.default_rng(seed+c); n=int(s*SR); g=filt(r.standard_normal(n),0,tempo); g=(g-g.min())/(g.max()-g.min()); out.append(filt(r.standard_normal(n),lo,hi)*(.25+g**1.6))
    return np.array(out).T
def beide(x): return np.stack([schleife(x[:,0],2.),schleife(x[:,1],2.)],1)
def drauf(b,x,a,g,p): 
    i=int(a*SR); n=min(len(x),len(b)-i); b[i:i+n,0]+=x[:n]*g*np.cos((p+1)*np.pi/4); b[i:i+n,1]+=x[:n]*g*np.sin((p+1)*np.pi/4)
S=22; w=wind(S,140,900,100); ogg('umgebung_1',beide(w/np.abs(w).max()+.25*wind(S,1200,3200,110,.3)),.5)
w=wind(S,35,170,120,.2); w=w/np.abs(w).max()
for i in range(46): x=dec(sub(R.uniform(90,170),R.uniform(170,320),.22,.07),.08,.02); drauf(w,x,R.uniform(0,S-1),R.uniform(.05,.28),R.uniform(-.8,.8))
for i in range(120): drauf(w,noise(.04,900,6000,.006),R.uniform(0,S-1),R.uniform(.02,.12),R.uniform(-.9,.9))
ogg('umgebung_2',beide(w),.5)
w=wind(S,200,1200,130); w=w/np.abs(w).max()*.35
for i in range(34):
    f=R.uniform(1800,4200); n=R.integers(3,9); x=np.concatenate([np.pad(dec(np.sin(2*np.pi*f*t(.05)*(1+.02*q)),.012),(0,int(R.uniform(.02,.07)*SR))) for q in range(n)]); drauf(w,x,R.uniform(0,S-2),R.uniform(.03,.13),R.uniform(-.9,.9))
for i in range(9): drauf(w,filt(pit(schrei(R.uniform(.5,1.),R.uniform(500,800),260,200+i,18),.6),150,1600),R.uniform(0,S-3),R.uniform(.05,.12),R.uniform(-.9,.9))
for i in range(14): drauf(w,filt(pit(load('slime_000'),R.uniform(.4,.7)),80,1500),R.uniform(0,S-2),R.uniform(.05,.16),R.uniform(-.8,.8))
ogg('umgebung_3',beide(w),.5)
# --- Aliens
for j in range(6):
    b=np.zeros(int(1.*SR)); add(b,schrei(R.uniform(.18,.34),R.uniform(1000,1600),R.uniform(280,450),300+j,R.uniform(35,60)),0,.4); add(b,platz(j),R.uniform(.05,.12),1); sfx(f'alien_tod_{j+1}',hall(pit(b,R.uniform(.9,1.15)),.4,.1),.7)
for j in range(4): sfx(f'alien_schrei_{j+1}',hall(schrei(R.uniform(.35,.7),R.uniform(800,1300),R.uniform(300,450),320+j,R.uniform(30,58)),.8,.2),.6)
b=np.zeros(int(1.5*SR)); add(b,pit(schrei(.5,900,250,340,30),.7),0,.5); add(b,pit(platz(0),.6),.2,1); add(b,pit(platz(1),.7),.38,.8); add(b,sub(90,35,.8,.2),.2,1); sfx('gross_tod_1',hall(sat(b,1.5),.9,.16,3000),.82)
def saeure(p):
    b=np.zeros(int(.6*SR)); add(b,pit(load('slime_000'),1.3*p),0,1); add(b,sub(420*p,90,.25,.06),0,.7); add(b,dec(filt(R.standard_normal(int(.4*SR)),1800,7000),.09),.03,.25); return norm(sat(b,1.5))
for j,p in enumerate((1,1.18,.87)): sfx(f'saeure_{j+1}',saeure(p),.7)
def bruell(s,f0,seed,dist=2.6):
    r=np.random.default_rng(seed); k=t(s); w=np.convolve(r.standard_normal(len(k)),np.ones(1200)/1200,'same')*28; h=np.sin(np.pi*(k/s)**.55); f=f0*(.75+.5*h)*(1+.10*w); ph=np.cumsum(f)/SR
    x=(2*(ph%1)-1)+.8*(2*((ph*.502)%1)-1)+.6*(2*((ph*1.98)%1)-1)*h; x+=.5*r.standard_normal(len(k))*(.4+.6*(ph%1)); x*=.7+.3*np.sin(2*np.pi*23*k)
    x=1.2*filt(x,40,260)+filt(x,320,800)+.7*filt(x,1100,2400); return norm(sat(norm(x)*h**.6,dist))
b=np.zeros(int(4.2*SR)); add(b,bruell(3.2,78,1),0,1); add(b,schrei(2.2,520,240,350,24),.4,.22); add(b,sub(60,28,3,1.1),0,.8); sfx('boss_bruell',hall(sat(b,1.4),2.6,.3,2500),.95)
b=np.zeros(int(1.4*SR)); add(b,bruell(1.3,95,2),0,1)
k=t(1.3); add(b,lauf(50+90*k/1.3)*(k/1.3)**2,0,.5); sfx('boss_ausholen',hall(b,.8,.15),.8)
b=np.zeros(int(3.*SR)); add(b,expl(),0,.8); add(b,sub(95,24,2.2,.6),0,1.8); add(b,pit(load('impactMetal_003'),.4),0,.4); add(b,pit(load('explosionCrunch_003'),.5),0,.8); sfx('boss_schlag',hall(sat(b,2.),1.8,.2,2000),.95)
b=np.zeros(int(4.5*SR)); add(b,bruell(2.6,105,3),0,.9); add(b,pit(platz(1),.4),1.7,1); add(b,expl(),2.0,1); sfx('boss_tod',hall(sat(b,1.5),2.2,.25,2500),.95)
b=np.zeros(int(2.*SR)); add(b,bruell(1.7,125,4),0,1); add(b,schrei(1.1,700,330,360,28),.2,.3); sfx('mini_bruell_1',hall(b,1.6,.25),.85); sfx('mini_bruell_2',hall(pit(b,1.16),1.6,.25),.85)
b=np.zeros(int(1.4*SR)); add(b,zisch(.6),0,.8); add(b,zisch(.8),.15,.5); f=np.interp(t(1.1),[0,1.1],[900,60]); add(b,dec(sat(lauf(f),3),.4),0,.6); add(b,sub(140,40,.5,.12),0,1); sfx('strom_aus',hall(b,.8,.18),.75)
b=np.zeros(int(1.2*SR)); add(b,pit(load('forceField_001'),.6),0,1); add(b,chor(98,1.)*np.exp(-t(1.)/.3),0,.12); sfx('schild',hall(b,.9,.2),.6)
b=np.zeros(int(1.6*SR)); add(b,pit(load('slime_001'),.7)[:int(1.2*SR)],0,.9); add(b,dec(filt(R.standard_normal(int(1.3*SR)),900,5000),.5,.05),0,.3); sfx('gift',hall(fade(b,.4),.6,.15),.65)
b=np.zeros(int(1.6*SR)); add(b,dec(filt(R.standard_normal(int(1.4*SR)),60,700),.35,.04),0,1)
for a in R.uniform(0,.9,26): add(b,noise(.05,250,2200,.012),a,R.uniform(.1,.45)*(1-a*.8))
sfx('erde',hall(fade(b,.4),.5,.1,2500),.7); add(b,bruell(1.2,115,5),.05,.7); add(b,sub(90,30,1.2,.35),0,1.4); sfx('ausbruch',hall(sat(b,1.6),1.2,.2),.88)
# --- Held
def lade(s,f0,f1,det=(-.1,0,.1)): 
    k=t(s); f=f0*(f1/f0)**(k/s); return sum(lauf(f*2**(d/12)*n)/n for d in det for n in(1,2,3,4))*(k/s)**.6
b=np.zeros(int(1.7*SR)); add(b,lade(.5,70,220),0,.35); add(b,sub(130,40,.9,.25),.48,1.4); add(b,chor(73.4,1.1,(-.15,0,.15,7),(1,2,3,4,5,6))*np.exp(-t(1.1)/.45),.48,.25); add(b,dec(filt(load('thrusterFire_002')[:int(1.*SR)],100,4000),.35),.48,.8); sfx('berserker',hall(sat(b,2.),1.,.18),.82)
b=np.zeros(int(2.4*SR)); add(b,expl()[:int(2*SR)],0,.7); add(b,sat(lauf(np.interp(t(1.6),[0,1.6],[420,45])),2)*np.exp(-t(1.6)/.8),.1,.4); sfx('held_tot',hall(fade(b,.4),1.4,.2),.85)
b=np.zeros(int(.7*SR)); add(b,dec(filt(R.standard_normal(int(.5*SR)),500,4500),.12,.03),0,.8); add(b,sub(210,70,.2,.05),0,1); add(b,filt(pit(load('doorOpen_001'),1.2),200),0,.4); sfx('wurf',hall(b,.3,.08),.6)
b=np.zeros(int(1.6*SR)); add(b,lade(.6,120,1500),0,.25); add(b,pit(load('forceField_003'),1.2),.45,.9); add(b,noise(.3,1500,9000,.07),.55,.7); add(b,sub(200,45,.6,.15),.55,1.1); sfx('teleport',hall(b,1.4,.28),.75)
def klang(noten,s=.5,ab=.09,h=(1,2,3,4),tau=.22):
    b=np.zeros(int((s+ab*len(noten)+.2)*SR))
    for i,f in enumerate(noten): add(b,dec(filt(chor(f,s,(-.06,0,.06),h),120,4200),tau,.004),i*ab,.4)
    return b
def mit_wucht(x,g=.7): b=np.pad(x,(0,2000)); add(b,sub(120,55,.3,.08),0,g*np.abs(x).max()); return b
sfx('level',hall(mit_wucht(klang((196,293.7,392,587.3))),1.2,.25),.6)
sfx('wieder_da',hall(klang((146.8,220,293.7),.6),1.2,.25),.55)
# --- Meldungen
sfx('alarm',hall(alarm(),.9,.15),.75)
sfx('gut',hall(mit_wucht(klang((261.6,392,523.3),.6,.11)),1.3,.25),.6); sfx('schlecht',hall(mit_wucht(klang((311.1,233.1,155.6),.6,.15)),1.3,.25),.65)
b=np.zeros(int(4.5*SR))
for a,c in((0,(146.8,220,293.7)),(.45,(174.6,261.6,349.2)),(.9,(220,293.7,440)),(1.35,(293.7,370,440,587.3))): 
    for f in c: add(b,dec(filt(chor(f/2,2.4 if a>1 else .5,(-.1,0,.1),(1,2,3,4,5,6)),80,3000),1. if a>1 else .3,.02),a,.2)
    add(b,sub(110,40,.6,.18),a,1.)
sfx('sieg',hall(sat(b,1.4),2.4,.3,3500),.85)
b=np.zeros(int(4.5*SR))
for a,c in((0,(146.8,174.6,220)),(.8,(130.8,155.6,196)),(1.6,(98,116.5,146.8))):
    for f in c: add(b,dec(filt(chor(f/2,2.6,(-.12,0,.12),(1,2,3,4,5,6)),60,1800),1.,.05),a,.2)
    add(b,sub(80,30,1.,.3),a,1.)
sfx('niederlage',hall(sat(b,1.4),2.6,.3,2500),.85)
# --- Bedienung: Metall
def tick(p,g=1): 
    b=np.zeros(int(.16*SR)); add(b,dec(filt(pit(load('impactMetal_004'),2.4*p),700,7000),.018),0,1); add(b,sub(300*p,140,.06,.014),0,.8*g); return norm(b)
sfx('klick_1',tick(1),.45); sfx('klick_2',tick(1.15),.45); sfx('klick_leise',tick(1.7,.3),.25)
def einrasten(p):
    b=np.zeros(int(.8*SR)); add(b,filt(pit(load('doorClose_001'),1.25*p),120),0,.7); add(b,sub(130*p,52,.35,.09),.05,1.3); add(b,dec(pit(load('impactMetal_002'),.9*p),.12),.05,.7); add(b,dec(filt(pit(load('impactMetal_004'),1.7*p),900),.04),.2,.35); return norm(fade(sat(b,1.6),.1))
for j,p in enumerate((1,.92,1.1)): sfx(f'bauen_{j+1}',hall(einrasten(p),.4,.1),.7)
b=np.zeros(int(1.1*SR)); add(b,filt(pit(load('doorOpen_002'),.8),150),0,.8)
for a in (.05,.16,.24,.37): add(b,pit(load(f'impactMetal_00{int(a*30)%5}'),R.uniform(.7,1.1)),a,.5*(1-a))
add(b,sub(90,40,.4,.1),0,.9); sfx('abreissen_1',hall(sat(b,1.4),.5,.1),.65)
b=np.zeros(int(.4*SR)); add(b,dec(filt(chor(98,.12,(0,.2),(1,2,3,5,7)),100,1800),.07),0,.5); add(b,dec(filt(chor(82.4,.2,(0,.2),(1,2,3,5,7)),100,1800),.09),.12,.5); sfx('geht_nicht',b,.5)
sfx('vormerken',hall(klang((440,),.12,.05,(1,2),.05),.3,.1),.35)
b=np.zeros(int(1.4*SR)); add(b,lade(.45,110,440),0,.3); add(b,einrasten(.9),.42,1); add(b,klang((293.7,440),.5,.07),.45,.5); sfx('upgrade',hall(b,.9,.2),.7)
b=np.zeros(int(1.3*SR)); add(b,einrasten(.8),0,1); add(b,klang((220,329.6),.6,.1),.08,.5); sfx('bereit',hall(b,.9,.2),.65)
# --- Helden seit 0.29, nur Synthese
def klinge(p):
    k=t(.32); x=R.standard_normal(len(k)); b=sum(filt(x,f,f*1.6)*np.exp(-((k-.05-j*.028)/.035)**2) for j,f in enumerate((900,1500,2400,3600,5200)))
    b=norm(b); ring=sum(np.sin(2*np.pi*p*f*k)*np.exp(-k/d) for f,d in((2150,.09),(3310,.07),(4720,.05),(6100,.03))); add(b,ring*.16,.06); add(b,sub(210*p,80,.15,.04),.05,.5); return norm(b)
for j,p in enumerate((1,.9,1.12)): sfx(f'klinge_{j+1}',hall(klinge(p),.35,.12),.7)
b=np.zeros(int(1.5*SR)); add(b,noise(.1,1500,12000,.014),0,1); add(b,sub(170,36,1.,.26),0,1.5); add(b,noise(.5,300,2500,.12),0,.7); add(b,dec(sat(lauf(np.interp(t(.7),[0,.7],[900,120])),2),.2),.01,.35); b=sat(b,2.)
for j,p in enumerate((1,.92)): sfx(f'snipe_{j+1}',hall(pit(b,p),1.1,.2,3500),.9)
b=np.zeros(int(2.4*SR))
for a in (0,.55,1.1): add(b,dec(filt(chor(587.3,.4,(-.1,0,.1),(1,2,3)),200,3500),.2,.01),a,.4); add(b,sub(90,45,.4,.12),a,.7)
sfx('atom_ziel',hall(b,1.2,.2),.65)
b=np.zeros(int(1.4*SR)); add(b,lade(.35,220,660),0,.25)
for f in (293.7,440,587.3,880): add(b,dec(filt(chor(f,.9,(-.08,0,.08),(1,2,3)),120,5000),.3,.01),.32,.22)
add(b,sub(120,55,.4,.12),.32,.8); sfx('staerken',hall(b,1.1,.25),.65)
b=np.zeros(int(1.5*SR)); add(b,sat(lauf(np.interp(t(.9),[0,.9],[520,70])),2)*np.exp(-t(.9)/.4),0,.4); add(b,noise(.7,200,1800,.2),0,.5); add(b,sub(110,35,.7,.2),.05,1.); sfx('schwaechen',hall(b,1.1,.25),.7)
for j,p in enumerate((1,1.08,.93)):
    k=t(.18); b=dec(np.sin(2*np.pi*np.cumsum(np.interp(k,[0,.18],[1500*p,260*p]))/SR),.04)+.5*noise(.18,1500,8000,.012); sfx(f'puls_{j+1}',hall(b,.3,.1),.55)
# --- Tank und Magier seit 0.30, nur Synthese
def schrot(p):
    b=np.zeros(int(.7*SR)); add(b,noise(.06,1200,11000,.012),0,1); add(b,noise(.35,180,1800,.07),0,1.1); add(b,sub(150*p,42,.4,.1),0,1.5)
    for a in (.36,.44): add(b,dec(filt(R.standard_normal(int(.05*SR)),1400,5200),.012),a,.16)
    return norm(sat(b,2.2))
for j,p in enumerate((1,.9,1.1)): sfx(f'schrot_{j+1}',hall(schrot(p),.7,.16,3500),.9)
b=np.zeros(int(1.3*SR)); add(b,sub(110,30,1.,.28),0,1.6); add(b,dec(filt(R.standard_normal(int(.8*SR)),90,900),.2,.04),0,1.2); add(b,dec(lauf(np.interp(t(.6),[0,.6],[520,90])),.16,.01),0,.4); sfx('welle',hall(sat(b,1.8),.9,.18,2500),.9)
def feuer(p):
    k=t(.45); return norm(dec(filt(R.standard_normal(len(k)),250*p,2600*p),.12,.03)+.5*dec(lauf(np.interp(k,[0,.45],[420*p,130*p])),.1,.01))
for j,p in enumerate((1,1.15)): sfx(f'feuerkugel_{j+1}',hall(feuer(p),.4,.1),.7)
def meteor(p):
    b=np.zeros(int(.9*SR)); add(b,noise(.08,600,7000,.02),0,.8); add(b,noise(.6,70,900,.14),0,1.2); add(b,sub(120*p,34,.6,.16),0,1.6); return norm(sat(b,1.9))
for j,p in enumerate((1,.85)): sfx(f'meteor_{j+1}',hall(meteor(p),.7,.15,2500),.9)
