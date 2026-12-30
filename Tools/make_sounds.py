# Makes the draft combat sounds and their dull twins into the folder given as argument.
import sys,os,numpy as np,soundfile as sf
from scipy.signal import butter,sosfilt
out=sys.argv[1]; os.makedirs(out,exist_ok=True); R=44100; rng=np.random.default_rng(5)
t=lambda s:np.arange(int(R*s))/R
def noise(s,lo,hi,decay):
    x=sosfilt(butter(2,[lo,hi],'band',fs=R,output='sos'),rng.standard_normal(int(R*s))); return x/np.abs(x).max()*np.exp(-t(s)/decay)
def sweep(s,a,b,fall,decay):
    f=b+(a-b)*np.exp(-t(s)/fall); return np.sin(2*np.pi*np.cumsum(f)/R)*np.exp(-t(s)/decay)
def mix(*p):
    n=max(int(R*o)+len(x) for o,g,x in p); y=np.zeros(n)
    for o,g,x in p: i=int(R*o); y[i:i+len(x)]+=g*x
    return y
def sizzle():
    # Plasma burns into metal: a dull thud, then hissing and crackling. Nothing that rings.
    r=np.random.default_rng(8); n=int(R*.6)
    band=lambda x,lo,hi:sosfilt(butter(2,[lo,hi],'band',fs=R,output='sos'),x)
    hiss=band(r.standard_normal(n),2800,9500); hiss/=np.abs(hiss).max()
    pops=band((r.random(n)<.0022)*r.uniform(.3,1,n),1500,7000); pops/=np.abs(pops).max()
    rng.standard_normal(int(R*.18)) # keeps the sounds below as they were
    return mix((0,1,sweep(.14,210,70,.02,.035)),(0,.6,band(r.standard_normal(n),200,1500)/3*np.exp(-t(.6)/.03)),(.01,.55,hiss*np.exp(-t(.6)/.16)),(.02,.5,pops*np.exp(-t(.6)/.22)))
S={
'pistol':mix((0,.9,noise(.35,400,9000,.03)),(0,.8,sweep(.35,900,70,.02,.07)),(.01,.3,noise(.5,150,1500,.12))),
'rifle':mix((0,.9,noise(.25,600,10000,.02)),(0,.7,sweep(.25,1300,90,.012,.045)),(.01,.2,noise(.35,200,1800,.08))),
'shotgun':mix((0,1,noise(.5,150,7000,.06)),(0,1,sweep(.5,420,42,.03,.14)),(.02,.45,noise(.8,90,900,.2))),
'eject':mix((0,.7,noise(.4,2500,9000,.12)),(0,.5,sweep(.1,2100,900,.02,.02)),(.28,.35,sweep(.2,3300,3100,.1,.05))),
'insert':mix((0,.6,sweep(.06,1500,500,.01,.015)),(.09,.9,mix((0,1,noise(.08,900,6000,.012)),(0,.6,sweep(.1,500,180,.02,.03))))),
'impact':sizzle(),
**dict.fromkeys([],noise(.2,2000,9000,.04)), # the old shield sounds, so those below stay as they were
**dict.fromkeys([],noise(.6,900,7000,.15)),
'flesh':mix((0,.8,noise(.15,120,1400,.025)),(0,.7,sweep(.15,220,70,.02,.04))),
'detonation':mix((0,1,noise(1.4,60,5000,.22)),(0,1,sweep(1.2,260,32,.06,.35)),(.05,.4,noise(1.2,2000,9000,.25)))}
# Drawing a gun (Serijas), one sound for each kind. The last beat comes just before the gun is
# ready, draw_time in Weapons.dm: pistols .5 seconds, rifles .7, shotguns .8, snipers .9. Change both.
# Nothing here may sound cute (Serijas): no clean or high tones, only noise, low metal that is
# out of tune with itself, and distortion. Each sound has its own random numbers, so changing
# one leaves the others as they are.
def band(x,lo,hi): return sosfilt(butter(2,[lo,hi],'band',fs=R,output='sos'),x)
def loud(x): return x/np.abs(x).max()
def rough(x,drive): return np.tanh(drive*x)/np.tanh(drive)
def metal(r,size,decay=1,s=.3):
    # A heavy piece hits another. A larger size is lower and rings longer.
    u=t(s); y=np.zeros(len(u))
    for tone,part,ring in ((310,1,.030),(437,.8,.024),(689,.6,.017),(1013,.45,.012),(1571,.3,.008)):
        y+=part*np.sin(2*np.pi*tone/size*u+r.uniform(0,6))*np.exp(-u/(ring*size**.5*decay))
    hit=band(r.standard_normal(len(u)),350/size,3800/size**.5)
    return rough(loud(loud(y)*.7+loud(hit*np.exp(-u/(.009*size**.5*decay)))),2.2)
def scrape(r,s,lo,hi,teeth):
    # Metal drags over metal, with the teeth of the rail in it.
    u=t(s); x=band(r.standard_normal(len(u)),lo,hi); teeth_now=.45+.55*np.abs(np.sin(np.pi*teeth*u))
    return rough(loud(x*teeth_now),1.8)*np.sin(np.pi*np.minimum(u/s,1)**.7)
def beat(high,low,s,decay):
    # A deep beat that growls. Two tones close together make it throb.
    u=t(s); p=2*np.pi*np.cumsum(low+(high-low)*np.exp(-u/.02))/R
    return np.tanh(2.6*(np.sin(p)+.6*np.sin(1.5*p+.4)+.45*np.sin(2.06*p))*np.exp(-u/decay))*np.minimum(u/.002,1)*np.minimum((s-u)/.03,1)
def rattle(r,s):
    # Loose, heavy parts that shake faster and louder.
    y=np.zeros(int(R*(s+.2))); at=0.; gap=.066
    while at<s:
        up=at/s; x=metal(r,1.9-.7*up,.6,.12); i=int(R*at); y[i:i+len(x)]+=(.3+.7*up)*r.uniform(.75,1)*x
        at+=gap*r.uniform(.8,1.2); gap=max(.024,gap*.88)
    return y
def crackle(r,s):
    # Sharp sparks, denser and louder towards the last one.
    y=np.zeros(int(R*(s+.06))); at=0.
    while at<s:
        up=at/s; u=t(.02); x=band(r.standard_normal(len(u))*np.exp(-u/.0013),1800,9000); i=int(R*at); y[i:i+len(u)]+=(.35+.65*up)*r.uniform(.6,1)*loud(x)
        at+=r.uniform(.003,.013)*(1.3-.7*up)
    u=t(.045); x=band(r.standard_normal(len(u))*np.exp(-u/.007),1100,9000); i=int(R*s); y[i:i+len(u)]+=1.3*loud(x)
    return y
def power_up(r):
    # A machine wakes up: four rising steps of a rough, dark tone over a climbing bass. It turns
    # into a hiss that gets sharper and stops short when the gun is ready.
    u=t(.76); f=np.select([u<.14,u<.28,u<.42],[55,65.4,77.8],110.)
    f=sosfilt(butter(1,18,'low',fs=R,output='sos'),f-55)+55; p=np.cumsum(f)/R; y=np.zeros(len(u))
    for off in (.993,1,1.009): y+=2*((p*off)%1)-1
    y/=3; k=np.clip(u/.42,0,1); dark=sosfilt(butter(3,260,'low',fs=R,output='sos'),y); open_=sosfilt(butter(3,1300,'low',fs=R,output='sos'),y)
    step=np.ones(len(u))
    for o in (0,.14,.28,.42): step*=1-.55*np.exp(-np.abs(u-o)/.012)
    fall=np.where(u<.46,1,np.exp(-(u-.46)/.09))
    q=2*np.pi*np.cumsum(38+34*k)/R; bass=np.tanh(2*(np.sin(q)+.5*np.sin(2*q)))
    x=r.standard_normal(len(u)); h=np.clip((u-.26)/.42,0,1)
    hiss=(1-h)*loud(band(x,900,4000))+h*loud(band(x,4500,12000))
    return rough((loud((1-k)*dark+k*open_)*1.1*step+.8*bass)*np.minimum(u/.03,1)*fall,1.6)+1.2*hiss*h**1.5*np.where(u<.68,1,np.exp(-(u-.68)/.012))
r=np.random.default_rng(31)
S['draw_pistol']=mix((0,.55,scrape(r,.13,500,3600,70)),(.12,.7,metal(r,1.3)),(.25,.5,metal(r,.75,.5)),(.39,.4,scrape(r,.06,600,4200,90)),(.45,1,metal(r,1.35)),(.45,1,beat(150,50,.22,.09)))
r=np.random.default_rng(32)
S['draw_rifle']=power_up(r)
r=np.random.default_rng(33)
S['draw_shotgun']=mix((0,.75,rattle(r,.36)),(.40,.5,scrape(r,.07,300,2600,60)),(.46,.8,metal(r,1.8)),(.46,.6,beat(150,42,.15,.12)),(.55,.5,scrape(r,.07,350,3000,60)),(.62,1,metal(r,2.2,1.3)),(.62,1.1,beat(165,36,.2,.16)),(.70,1.7,crackle(r,.09)))
r=np.random.default_rng(34)
S['holster']=mix((0,.45,scrape(r,.17,250,1700,40)),(.2,.8,metal(r,2,.7)),(.2,.5,beat(110,48,.12,.04)))
# The energy shield (Serijas, 27 December): one electromagnetic field in different conditions.
# Every sound is built from the same three parts: field(), the shivering resonance, crackle_burn(),
# electricity that eats its way through like fire, and a blow with controlled bass. Never glass,
# chimes, beeps or a laser, and never long. Each has its own random numbers.
def low(x,hi,n=2): return sosfilt(butter(n,hi,'low',fs=R,output='sos'),x)
def field(r,f,shake,unrest):
    # f is the pitch and shake the speed of the shivering, both for every sample. unrest from 0 to 1
    # tears the tone apart. The parts are out of tune, so it hums like a coil and is no clean note.
    n=len(f); x=low(r.standard_normal(n),70); x/=np.abs(x).max(); w=low(r.standard_normal(n),420); w/=np.abs(w).max()
    g=2*np.pi*np.cumsum(f*(1+.12*unrest*x))/R; q=2*np.pi*np.cumsum(shake)/R; y=np.zeros(n)
    for ratio,a in ((.5,.7),(1,1),(1.503,.8),(2.02,.65),(2.76,.5),(3.98,.35)): y+=a*np.sin(ratio*g+(2.2+2.5*unrest)*np.sin(q)+3*x+4*unrest*w)
    return rough(loud(y)*(.45+.55*np.abs(np.sin(q/2)))*(1-.75*unrest*(w>.18)),3+4*unrest)
def crackle_burn(r,s,rate,fall,hiss=.5):
    # Sharp discharges, and the sizzle between them that flares up and dies like fire.
    n=int(R*s); u=t(s); now=np.exp(-u/fall)
    pops=np.where(r.random(n)<rate*now,r.uniform(.35,1,n)*r.choice([-1,1],n),0)
    pops=band(pops,700,7500)+.8*band(pops,250,1400); fire=np.abs(low(r.standard_normal(n),34)); fire=(fire/fire.max())**1.3
    burn=band(r.standard_normal(n),1800,8500); return rough(loud(pops)*np.minimum(1,.35+now)+hiss*loud(burn)*fire*now,2.4)
def blow(r,bass,s=.2):
    # Compressed: all of it at once, then nothing.
    u=t(s); x=band(r.standard_normal(len(u)),160,3200)*np.exp(-u/.009)
    return rough(loud(x)*.9+bass*beat(210,62,s,.045)+.45*loud(band(r.standard_normal(len(u)),80,460))*np.exp(-u/.035),3.2)
def thump(r,weight,s=.17):
    # What gives a hit its weight: a click of a few milliseconds, then a low-mid knock from 330 down
    # to 125 Hz that even small speakers can play. Compressed, so all of it comes at once.
    u=t(s); n=len(u); p=2*np.pi*np.cumsum(125+205*np.exp(-u/.014))/R
    knock=np.tanh(3.2*(np.sin(p)+.5*np.sin(2.03*p+.6)+.3*np.sin(3.07*p))*np.exp(-u/(.025*weight)))
    click=band(r.standard_normal(n),900,6500)*np.exp(-u/.0022); dust=band(r.standard_normal(n),220,1500)*np.exp(-u/.016)
    return rough(1.1*loud(click)+1.15*knock+.75*loud(dust)+.35*weight*beat(150,70,s,.05),2.2)*np.minimum((s-u)/.03,1)
def press(x,hard=.6,fall=.05):
    # A compressor: what is quiet comes closer to what is loud, except for the first moment.
    n=len(x); step=64; top=np.array([np.abs(x[k:k+step]).max() for k in range(0,n,step)]); q=np.exp(-step/(R*fall)); hold=0
    for k in range(len(top)): hold=max(top[k],hold*q); top[k]=hold
    return x/np.maximum(np.interp(np.arange(n),np.arange(len(top))*step,top),.02)**hard
def shield_hit(level,crit=0):
    # Click and thump first, the electricity right behind them, and quickly gone (Serijas: punchy but
    # restrained). level 0 is a full shield and 5 one that is about to fail: higher, and torn apart by
    # its own electricity. A critical hit is the same with a bit more weight and resonance.
    r=np.random.default_rng(51); up=level/5; s=.42 if crit else .34; u=t(s); n=len(u)
    f=(165 if crit else 190)*2**(level*2.6/12)*(1+.22*np.exp(-u/.03))
    tone=field(r,f*1.5,np.full(n,34+13*level),.2+.6*up+.1*crit)*np.minimum(u/.006,1)*np.exp(-u/(.07+.015*up+.03*crit))
    spark=crackle_burn(r,s-.02,.006+.008*up+.002*crit,.075+.04*up+.02*crit)
    rest=press(mix((0,.7,tone),(.004,1.3+.3*up,spark)),.45)*np.exp(-u/.16)
    y=mix((0,1.3,thump(r,1.3 if crit else 1)),(.014,1.7+.35*up,rest))
    if crit: y=mix((0,1,y),(.01,.45,beat(135,62,.26,.08)),(.03,.3,field(r,np.full(int(R*.33),82.),np.full(int(R*.33),18.),.3)*np.exp(-t(.33)/.09)))
    return rough(loud(y),2.6)*np.minimum((len(y)-np.arange(len(y)))/(R*.05),1)
def shield_on():
    # The first "wom-womp", now a surge: two quick heaves of the coil while the resonance shoots up,
    # and at .34 seconds the field stands and only hums for a moment.
    r=np.random.default_rng(43); s=.82; u=t(s); n=len(u)
    def swell(a,b): return np.clip(np.sin(np.pi*np.clip((u-a)/(b-a),0,1)),0,1)**1.1
    one,two=swell(0,.17),swell(.13,.46)
    p=np.cumsum(np.interp(u,[0,.09,.15,.25,.44,s],[50,72,54,92,66,66]))/R; coil=np.zeros(n)
    for off in (.991,1,1.008): coil+=2*((p*off)%1)-1
    coil/=3; dark,mid,wide=low(coil,110),low(coil,380),low(coil,1100); deep=np.sin(2*np.pi*p)+.45*np.sin(4*np.pi*p+.5)
    body=one*(1.2*deep+1.3*dark+1.1*mid)+two*(1.5*deep+1.6*dark+1.4*mid+.9*wide*two)
    k=np.clip((u-.03)/.31,0,1); stands=np.where(u<.36,1,.42*np.exp(-(u-.36)/.16)+.58*np.exp(-(u-.36)/.03))
    surge=field(r,92*2**(1.9*k**1.2),12+34*k,.12+.2*k*(u<.36))*k**.9*stands
    snap=np.pad(blow(r,.5,.12),(int(R*.325),0)); snap=np.pad(snap,(0,n-len(snap)))
    return rough((body+.95*surge+.5*snap)*np.minimum((s-u)/.12,1),1.7)
def shield_down():
    # The field lets go: a tenth of a second of shrill current, one hard knock, a short crackle, and
    # silence. No explosion. The knock comes when the shimmer breaks, FIELD_SHIMMERS in ShieldEffects.dm.
    r=np.random.default_rng(54); u=t(.13); k=u/.13
    surge=field(r,250*2**(1.3*k),40+50*k,.45+.45*k)*(.35+.65*k)*np.minimum(u/.004,1)
    v=t(.34); fall=field(r,90+330*np.exp(-v/.05),50*np.exp(-v/.1)+9,.7)*np.exp(-v/.075)
    y=mix((0,.6,surge),(.12,1.3,thump(r,1.35)),(.13,1.5,crackle_burn(r,.34,.02,.075,.6)),(.135,.7,fall))
    return rough(loud(y),2.3)*np.minimum((len(y)-np.arange(len(y)))/(R*.06),1)
for level in range(6): S[f'shield_hit{level+1}']=shield_hit(level); S[f'shield_crit{level+1}']=shield_hit(level,1)
S['shield_on'],S['shield_down']=shield_on(),shield_down()
# The sniper rifles (Serijas: punchy but restrained). All of the force is in the first hundredth
# of a second, then the tail. The Mantis is a high caliber rifle and "not a bowling ball" (Serijas,
# 28 December): it starts VERY loud with a hard, bright crack and reverberates into silence. What
# makes it loud is the range from 700 to 5000 Hz, not the bass, so keep that part. Its hit has a
# strong, bassy sound of its own. The Incisor is dry and
# short, because three of them come within a quarter of a second.
def shot(r,top,bottom,weight,s,tail):
    u=t(s); n=len(u); crack=band(r.standard_normal(n),1400,11000)*np.exp(-u/.0035)
    body=band(r.standard_normal(n),180,2600)*np.exp(-u/(.022*weight)); air=band(r.standard_normal(n),120,1100)*np.exp(-u/tail)
    p=2*np.pi*np.cumsum(bottom+(top-bottom)*np.exp(-u/.018))/R; punch=np.tanh(2.8*np.sin(p)*np.exp(-u/(.05*weight)))
    return rough(1.2*loud(crack)+.8*loud(body)+1.1*punch+.28*loud(air),2.6)*np.minimum((s-u)/.05,1)
def tear(r,s,fall):
    # The crack of thunder: the air tears in many tiny snaps, so close together that it is one.
    n=int(R*s); u=t(s); x=np.where(r.random(n)<.035*np.exp(-u/fall),r.uniform(.4,1,n)*r.choice([-1,1],n),0); x[:30]+=r.uniform(-1,1,30)*2
    return rough(loud(band(x,900,9000)+.9*band(x,250,1800)),3.5)
def hall(r,s,fall):
    # The sound of a large hall: no single echoes, only one tail in which the high parts die first
    # and the rumble last, until nothing is left.
    u=t(s); y=np.zeros(len(u))
    for lo,hi,g,part in ((70,300,.7,1),(300,1100,1,.85),(1100,3500,.8,.6),(3500,8000,.35,.35)):
        x=band(r.standard_normal(len(u)),lo,hi); y+=g*x/np.std(x)*np.exp(-u/(fall*part))
    return loud(y)*np.minimum((s-u)/(.3*s),1)**1.5
def slam(r,s,hold,lo,hi,drive):
    # A wall of noise at full level that holds for a moment and then breaks off.
    u=t(s); x=band(r.standard_normal(len(u)),lo,hi)
    return np.tanh(drive*x/np.std(x)*.5*np.where(u<hold,1,np.exp(-(u-hold)/(.6*hold))))
r=np.random.default_rng(61); u=t(.5)
p=2*np.pi*np.cumsum(70+650*np.exp(-u/.012)+110*np.exp(-u/.05))/R; kick=np.tanh(3.5*np.sin(p)*np.exp(-u/.07))
S['mantis']=mix((0,1.35,slam(r,.5,.075,650,4600,3)),(0,.6,slam(r,.12,.012,2500,14000,3)),(0,1.1,kick),(.004,.95,slam(r,.7,.13,260,1500,2)),(.03,.75,hall(r,3,.6)))
# Where it hits (Serijas: bassy, loud, high speed): it cracks through the plate, the bass drops like
# a hammer, and the metal tears open.
r=np.random.default_rng(65); u=t(.75)
p=2*np.pi*np.cumsum(52+420*np.exp(-u/.018)+80*np.exp(-u/.1))/R
drop=np.tanh(4.2*(np.sin(p)+.7*np.sin(2*p+.5)+.55*np.sin(3.01*p)+.35*np.sin(4.98*p))*np.exp(-u/.12))*np.minimum((.75-u)/.12,1)
S['mantis_impact']=mix((0,1.35,drop),(0,1.25,slam(r,.4,.075,600,4200,3)),(0,.6,slam(r,.1,.01,2500,13000,3)),(.012,.6,metal(r,2.2,1.4,.5)),(.05,.35,scrape(r,.22,500,3800,55)),(.03,.3,hall(r,.72,.2)))
r=np.random.default_rng(62)
S['incisor']=shot(r,760,85,.75,.26,.05)
# The heat leaves the gun (Serijas). A gun that locks at its limit lets off steam for 3 of its 4
# seconds: a valve bursts open, the pressure sinks and with it the pitch, and it sputters out.
# Venting by hand is finer, higher and as long as RELOAD_TIME in Weapons.dm. Both get quieter to
# the end, and the game plays them louder the hotter the gun is.
def steam(r,s,lo,hi,fall,sputter):
    u=t(s); n=len(u); k=u/s; x=r.standard_normal(n)
    y=(1-k)*loud(band(x,lo,hi))+k*loud(band(x,lo*.55,hi*.6))
    slow=low(r.standard_normal(n),22); slow/=np.abs(slow).max()
    return y*(1+sputter*(.25+.75*k)*slow)*np.minimum(u/.012,1)*np.exp(-u/fall)*np.minimum((1-k)/.25,1)
r=np.random.default_rng(63)
S['steam']=mix((0,.55,metal(r,1.7,.7)),(.01,1,steam(r,3,1500,8200,1.25,.6)),(.01,.35,loud(band(r.standard_normal(int(R*1.2)),180,900))*np.exp(-t(1.2)/.3)))
r=np.random.default_rng(66)
S['steam_fine']=mix((0,.3,metal(r,1.1,.5)),(.01,1,steam(r,1.2,4200,12500,.5,.35)))
# Ready again (Serijas): two struck notes, C sharp and the F sharp above it, after a piano
# recording of his. Pitches, overtones, spacing and decay are measured from it, the sound itself is
# made here. The second note falls on the moment the gun can fire, READY_TIME in Weapons.dm.
r=np.random.default_rng(67)
def key(r,s,parts,hold,bump):
    # Struck, not blown: all of it starts at once, the high overtones die first, a soft hammer.
    u=t(s); y=np.zeros(len(u))
    for f,db,fall in parts: y+=10**(db/20)*np.sin(2*np.pi*f*u+r.uniform(0,6))*np.exp(-u/fall)
    felt=loud(band(r.standard_normal(len(u)),120,1100))*np.exp(-u/.012)
    return (loud(y)+bump*felt)*np.minimum(u/.004,1)*np.where(u<hold,1,np.exp(-(u-hold)/.03))*np.minimum((s-u)/.08,1)
S['ready']=mix((0,1,key(r,.6,((555.5,0,.6),(1112.3,-8,.42),(1672.5,-8,.4),(2236.6,-22,.25),(2807.5,-25,.2)),.47,.3)),
    (.475,.75,key(r,1.1,((742.2,0,.24),(1485.4,-25,.25),(2236.8,-19,.22),(2997.5,-21,.2),(3770,-28,.12)),1,.3)))
# .9 seconds: the stock slides out, the parts lock one after another, and a heavy bolt ends it.
r=np.random.default_rng(64)
S['draw_sniper']=mix((0,.5,scrape(r,.24,280,2400,38)),(.24,.55,metal(r,1.5,.6)),(.40,.4,scrape(r,.10,400,3000,60)),(.50,.6,metal(r,1.1,.6)),(.64,.5,scrape(r,.14,300,2600,48)),(.80,1,metal(r,2.3,1.2)),(.80,1,beat(155,38,.24,.14)))
# The radial menu (Serijas: a sci-fi "zoom out" when it opens and "zoom in" when it closes), as short
# as RADIAL_OPENS and RADIAL_CLOSES in Radial.dm. Dark air rushes past while a low hum falls and the
# ring locks with a soft knock. Closing is the same backwards: it is pulled in and snaps shut.
def zoom(r,s,out_):
    u=t(s); n=len(u); k=u/s; way=(1-(1-k)**2.2) if out_ else k**2.2
    f=(330*2**(-1.9*way)) if out_ else (88*2**(2.1*way)); p=2*np.pi*np.cumsum(f)/R
    hum=np.tanh(1.7*(np.sin(p)+.6*np.sin(1.503*p+.4)+.35*np.sin(2.02*p)))
    x=r.standard_normal(n); bands=((260,700),(700,1700),(1700,4200)); place=(1-way if out_ else way)*2
    air=sum(loud(band(x,lo,hi))*np.clip(1-abs(place-j),0,1) for j,(lo,hi) in enumerate(bands))
    shape=np.minimum(u/.006,1)*np.exp(-u/(s*.45)) if out_ else np.minimum(u/.03,1)*(.25+.75*k**1.5)*np.minimum((s-u)/.008,1)
    return (hum*.6+air*.75)*shape
r=np.random.default_rng(71)
S['radial_open']=mix((0,1,zoom(r,.34,True)),(.24,.5,metal(r,1.5,.45,.1)),(.24,.45,beat(120,58,.12,.035)))
r=np.random.default_rng(72)
S['radial_close']=mix((0,1,zoom(r,.2,False)),(.19,.6,metal(r,1.2,.35,.08)),(.19,.5,beat(140,62,.1,.028)))
for n,y in S.items():
    y=np.tanh(y*1.4); y[-400:]*=np.linspace(1,0,400); y*=(.99 if n.startswith('mantis') else .85)/np.abs(y).max()
    # Such dense noise needs the better quality, or the file overshoots and clips.
    sf.write(f'{out}/{n}.ogg',y,R,compression_level=.05 if n.startswith('mantis') else .6)
    # Only the player hears the radial menu, so it has no dull twin.
    if n.startswith('radial'): continue
    d=sosfilt(butter(4,520,'low',fs=R,output='sos'),np.concatenate([y,np.zeros(4000)])); d*=min(.8/np.abs(d).max(),3)
    sf.write(f'{out}/{n}_dull.ogg',d,R)
