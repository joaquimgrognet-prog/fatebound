import numpy as np, wave, subprocess, os
R=44100; A='/home/user/fatebound/assets/audio/'; S='/tmp/claude-0/s/345595177370/scratchpad/'
rng=np.random.default_rng(7)
def save(p,x,r=R):
    x=np.asarray(x); x=x/np.max(np.abs(x))*.85
    d=(x*32767).astype('<i2')
    with wave.open(p,'wb') as w:
        w.setnchannels(1 if x.ndim==1 else 2); w.setsampwidth(2); w.setframerate(r); w.writeframes(d.tobytes())
def t(d): return np.arange(int(R*d))/R
def lp(x,fc):
    X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/R); return np.fft.irfft(X/(1+(f/fc)**4),len(x))
def hp(x,fc): return x-lp(x,fc)
def n(d): return rng.standard_normal(int(R*d))
def sweep(a,b,d): u=t(d); f=a*(b/a)**(u/d); return np.sin(2*np.pi*np.cumsum(f)/R)
u=t(.7); save(A+'fire.wav', lp(n(.7),900)*np.exp(-u*5)*4+sweep(160,50,.7)*np.exp(-u*6)*.5)
u=t(1.1); save(A+'boom.wav', lp(n(1.1),500)*np.exp(-u*4)*6+sweep(110,28,1.1)*np.exp(-u*3.5)*1.3)
u=t(.8); save(A+'ice.wav', sum(np.sin(2*np.pi*f*u)*np.exp(-u*k) for f,k in((1760,7),(2637,9),(3520,12),(4699,15)))+hp(n(.8),4000)*np.exp(-u*14)*.5)
u=t(.6); save(A+'bolt.wav', hp(n(.6),1200)*np.exp(-u*9)*(rng.random(len(u))>.35)+np.sign(sweep(900,70,.6))*np.exp(-u*9)*.5)
u=t(.25); save(A+'jump.wav', sweep(260,620,.25)*np.exp(-u*9))
u=t(.3); save(A+'hurt.wav', np.sign(sweep(240,90,.3))*np.exp(-u*10)+lp(n(.3),1500)*np.exp(-u*14))
u=t(.9); p=np.zeros(len(u))
for i,f in enumerate((659,880,1319)):
    k=int(i*.08*R); v=u[:len(u)-k]; p[k:]+=np.sin(2*np.pi*f*v)*np.exp(-v*5)
save(A+'pickup.wav',p)
u=t(1.6); save(A+'portal.wav',(sweep(110,440,1.6)+sweep(165,661,1.6)*.6+lp(n(1.6),1500)*.8)*np.sin(np.pi*u/1.6)**2)
# ---- music, D minor, 100 bpm
B=.6
def mid(m): return 440*2**((m-69)/12)
CH=[(38,[50,57,62,65]),(34,[46,53,58,62]),(41,[53,57,60,65]),(36,[48,55,60,64])]
def saw(f,u): return sum(np.sin(2*np.pi*f*k*u)/k for k in range(1,9))
def track(bars,plan,end=0):
    L=int(R*(bars*4*B+end)); o=np.zeros((L,2))
    def add(at,x,g=1,pan=0):
        i=int(at*R)
        if i>=L: return
        x=x[:L-i]; o[i:i+len(x),0]+=x*g*(1-pan)*.7; o[i:i+len(x),1]+=x*g*(1+pan)*.7
    kd=t(.7); taiko=sweep(130,42,.7)*np.exp(-kd*6)+lp(n(.7),700)*np.exp(-kd*22)*2
    sn=t(.25); snare=hp(n(.25),900)*np.exp(-sn*18)
    ht=t(.06); hat=hp(n(.06),6000)*np.exp(-ht*70)
    for b in range(bars):
        lay=plan[b]; root,ch=CH[b%4]; T=b*4*B; d=4*B
        u=t(d+.5); env=np.minimum(1,u/.35)*np.minimum(1,np.maximum(0,(d+.5-u)/.5))
        if 'p' in lay:
            for j,m in enumerate(ch):
                add(T,lp(saw(mid(m)*1.003,u)+saw(mid(m)*.997,u),1100 if 'd' in lay else 650)*env,.055,(j-1.5)*.4)
        if 'b' in lay:
            for q in range(8):
                v=t(B/2); add(T+q*B/2,lp(saw(mid(root),v),380)*np.exp(-v*5),.3)
        if 'a' in lay:
            for q in range(16):
                m=ch[[0,2,1,3,2,1,3,2][q%8]]+12; v=t(.5); s=(np.sin(2*np.pi*mid(m)*v)+.3*np.sin(4*np.pi*mid(m)*v))*np.exp(-v*8)
                for e in range(3): add(T+q*B/4+e*.225,s,.1*.4**e,(-1)**(q+e)*.5)
        if 'm' in lay:
            for (s0,le,m) in [[(0,3,69),(3,1,72)],[(0,2,74),(2,2,70)],[(0,3,69),(3,1,65)],[(0,2,67),(2,2,64)]][b%4]:
                v=t(le*B+.25); add(T+s0*B,lp(saw(mid(m)*(1+.003*np.sin(2*np.pi*5*v)/1),v),1900)*np.minimum(1,v/.06)*np.minimum(1,(v[-1]-v)/.25),.11)
        if 'd' in lay:
            for q in (0,.75,1.5,2,2.75,3.5): add(T+q*B,taiko,.5 if q in(0,2) else .3)
            for q in (1,3): add(T+q*B,snare,.22)
            for q in range(8): add(T+q*B/2,hat,.12,.3)
        elif 't' in lay: add(T,taiko,.5)
        if 'r' in lay:
            v=t(d); add(T,hp(n(d),1500)*(v/d)**3,.2)
    if end:
        v=t(end); T=bars*4*B; add(T,taiko,.8)
        for m in (38,50,57,62,65,69): add(T,lp(saw(mid(m),v),900)*np.exp(-v*1.0),.12)
    return np.tanh(o*1.3)
g=track(16,['p','pa','pa','pat']+['pba']*4+['pbat']*4+['pbm','pbm','pbma','pbma'])
save(S+'g.wav',g); subprocess.run(['ffmpeg','-v','error','-y','-i',S+'g.wav','-c:a','libvorbis','-q:a','3',A+'theme.ogg'],check=True)
p=['p','pt','pat','patr']+['pbad']*4+['pbadm']*4+['pr','pbadm','pbadm']
save(S+'trailer_music.wav',track(15,p,4))
