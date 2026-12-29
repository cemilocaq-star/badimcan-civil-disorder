import numpy as np,wave
R=22050
# id: (saniyə, başlanğıc Hz, son Hz, küy, sönmə, titrəmə Hz)
S=dict(pistol=(.18,420,90,.6,22,0),rifle=(.12,300,80,.7,30,0),shotgun=(.45,180,40,.85,10,0),banana=(.35,260,900,0,6,0),
 chicken=(.5,700,500,.05,4,14),slipper=(.2,160,60,.5,18,0),plunger=(.4,120,620,.05,5,0),fish=(.6,220,55,.25,5,7),
 meme=(.55,520,130,0,3,5),confetti=(.7,900,1500,.55,5,23))
rng=np.random.default_rng(1)
for n,(d,a,b,noise,decay,wob) in S.items():
    t=np.arange(int(R*d))/R;f=np.linspace(a,b,len(t))*(1+.25*np.sin(2*np.pi*wob*t));ph=2*np.pi*np.cumsum(f)/R
    x=((1-noise)*(np.sin(ph)+.3*np.sign(np.sin(ph)))+noise*rng.uniform(-1,1,len(t)))*np.exp(-decay*t)*np.minimum(1,t*400)
    with wave.open(f'weapons/sfx/{n}.wav','wb') as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(R);w.writeframes((x/abs(x).max()*26000).astype('<i2').tobytes())
