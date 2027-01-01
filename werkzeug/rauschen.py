"""Dauerton fuer viele Kettengeschuetze, aus mg_1.wav bis mg_6.wav.
Allein: rauschen.py <Ordner view/klang/toene>. Sonst ruft ihn klaenge.py am Ende der Turmklaenge auf."""
import sys,subprocess,wave,numpy as np
if __name__=='__main__' and 'schleife' not in globals():
    O=sys.argv[1]; SR=44100
    def filt(x,lo=0,hi=1e9):
        n=len(x); m=n+4096; f=np.fft.rfftfreq(m,1/SR); X=np.fft.rfft(x,m); g=1/np.sqrt(1+(f/hi)**4)
        if lo: g=g*(f/lo)**2/np.sqrt(1+(f/lo)**4)
        return np.fft.irfft(X*g,m)[:n]
    def pit(x,r): return np.interp(np.arange(0,len(x)-1,r),np.arange(len(x)),x)
    def add(b,x,at,g=1.):
        i=int(at*SR); n=min(len(x),len(b)-i)
        if n>0: b[i:i+n]+=x[:n]*g
    def schleife(x,ub=.5):
        n=int(ub*SR); m=len(x)-n; y=x[:m].copy(); w=np.linspace(0,np.pi/2,n); y[:n]=x[:n]*np.sin(w)+x[m:]*np.cos(w); return y
    def ogg(name,x,peak=.7):
        x=x*peak/np.abs(x).max()
        subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-c:a','libvorbis','-q:a','4',f'{O}/{name}.ogg'],input=x.astype('<f4').tobytes(),check=True)
Z=np.random.default_rng(33)
def _wav(n):
    w=wave.open(f'{O}/{n}.wav'); x=np.frombuffer(w.readframes(w.getnframes()),'<i2').astype(float)/32768; return x.reshape(-1,w.getnchannels())[:,0]
def _welle(n,langsam):
    """langsames, unregelmaessiges Auf und Ab um 1"""
    p=Z.standard_normal(int(n/SR/langsam)+3); return np.interp(np.arange(n),np.arange(len(p))*langsam*SR,p)
S=[_wav(f'mg_{j+1}')[:int(.11*SR)]*np.linspace(1,0,int(.11*SR))**1.5 for j in range(6)]
L=11.5; b=np.zeros(int(L*SR)); a=0
while a<L-.15:
    add(b,pit(S[Z.integers(6)],Z.uniform(.72,1.45)),a,Z.uniform(.25,1.)**2); a+=Z.exponential(.0085)
b=filt(b,160,7500)
r=filt(Z.standard_normal(len(b)),700,6000); r*=np.std(b)/np.std(r)*.75
b=b*(1+.16*_welle(len(b),.35))+r*(1+.28*_welle(len(b),.6))
b=np.tanh(b/np.std(b)*.55); ogg('mg_dauer',schleife(b,1.2),.6)
