# Draws the energy shield into the folder given as argument: ShieldSparks.dmi and ShieldField.dmi.
# It is an electromagnetic field (Serijas): no glass, no water rings, no frames and no white blots,
# only jagged discharges, sparks and light that clings to the body. Hard pixels in few steps of
# light. Everything is drawn in blue, and the game turns it red, see ShieldColor(). Every state
# can be redrawn by hand in Aseprite. ShieldEffects.dm plays them.
import sys,math
import numpy as np
from PIL import Image
from PIL.PngImagePlugin import PngInfo
out=sys.argv[1]
def dmi(path,states,w,h):
    names=list(states); cols=8; rows=math.ceil(len(names)/cols); sheet=Image.new('RGBA',(cols*w,rows*h))
    d=f'# BEGIN DMI\nversion = 4.0\n\twidth = {w}\n\theight = {h}\n'
    for i,n in enumerate(names):
        sheet.paste(states[n],(i%cols*w,i//cols*h)); d+=f'state = "{n}"\n\tdirs = 1\n\tframes = 1\n'
    info=PngInfo(); info.add_text('Description',d+'# END DMI\n',zip=True); sheet.save(path,'PNG',pnginfo=info)
class Light:
    # Every pixel has a light from 0, deep blue, to 1, blue-white, and an alpha. Brighter wins.
    def __init__(s,w,h): s.w,s.h=w,h; s.v=np.zeros((h,w)); s.a=np.zeros((h,w))
    def dot(s,x,y,v,a):
        x,y=int(round(x)),int(round(y))
        if 0<=x<s.w and 0<=y<s.h and a>=s.a[y,x]*.8: s.v[y,x]=max(v,s.v[y,x]*.6); s.a[y,x]=max(a,s.a[y,x])
    def halo(s,x,y,a):
        for dx,dy in((1,0),(-1,0),(0,1),(0,-1)):
            X,Y=int(round(x))+dx,int(round(y))+dy
            if 0<=X<s.w and 0<=Y<s.h and s.a[Y,X]<a: s.a[Y,X]=a; s.v[Y,X]=.3
    def line(s,x0,y0,x1,y1,v,a,glow=0):
        n=max(1,int(max(abs(x1-x0),abs(y1-y0)))); P=[(x0+(x1-x0)*i/n,y0+(y1-y0)*i/n) for i in range(n+1)]
        for x,y in P: s.dot(x,y,v,a)
        if glow:
            for x,y in P: s.halo(x,y,glow)
    def image(s):
        stops=np.array([(20,62,150),(34,112,224),(62,164,255),(140,212,255),(222,243,255)],float)
        k=np.clip(np.round(s.v*4),0,4).astype(int); a=np.clip(np.round(s.a*8)/8,0,1)
        return Image.fromarray(np.dstack([stops[k],a*255]).round().astype('uint8'),'RGBA')
def arc(L,r,x,y,way,length,v,a,squeeze=1,branch=.22,glow=.3,start=0):
    # A jagged discharge: short straight pieces with sharp corners. squeeze keeps it on the body,
    # which is far taller than wide. With start, only the part after it is left.
    done=0
    while done<length:
        step=r.uniform(3,7); turn=way+r.choice([-1,1])*r.uniform(.35,1.05)
        nx,ny=x+math.cos(turn)*step*squeeze,y+math.sin(turn)*step; up=done/length
        if done>=start*length: L.line(x,y,nx,ny,v*(1-.35*up),a*(1-.45*up),glow*(1-up))
        if r.random()<branch: arc(L,r,nx,ny,way+r.choice([-1,1])*r.uniform(.6,1.3),(length-done)*.45,v*.75,a*.75,squeeze,0,0)
        x,y=nx,ny; done+=step

# ---- Discharges, 128 x 128: "size_variant_frame". Size 4 is a critical hit: hardly wider than the
# others, but with far more current in it.
N=128; M=63.5; FRAMES=7
def discharge(size,variant,f):
    arcs,reach,sparks,far=((3,13,5,17),(5,19,8,23),(7,26,12,30),(14,42,26,46))[size-1]
    p=f/(FRAMES-1); L=Light(N,N); s=np.random.default_rng(100*size+variant)
    # The arcs keep their directions but jump to another way with every frame, and let go of the
    # place that was hit before they die.
    ways=[i*2*math.pi/arcs+s.uniform(-.5,.5) for i in range(arcs)]; reaches=s.uniform(.55,1.1,arcs); dies=s.uniform(.65,1.3,arcs)
    r=np.random.default_rng(1000*size+100*variant+f)
    for w,k,e in zip(ways,reaches,dies):
        if p<e: arc(L,r,M,M,w,reach*k*min(1,.55+p*1.8),1-.35*p,1-.45*p,.72,.28 if size<4 else .4,.5*(1-.6*p),max(0,p-.25))
    # Sparks fly off in short streaks and fall a little.
    for i in range(sparks):
        w=s.uniform(0,2*math.pi); v=s.uniform(.45,1); e=s.uniform(.7,1.4); q=p+.06
        if q>=e: continue
        at=lambda z:(M+math.cos(w)*far*v*(1-(1-min(z,1))**2),M+math.sin(w)*far*v*(1-(1-min(z,1))**2)+9*z*z)
        (x0,y0),(x1,y1)=at(max(0,q-.13)),at(q); L.line(x0,y0,x1,y1,.55,.6*(1-p*.5)); L.dot(x1,y1,1,1-.3*p)
    # The place itself: a small, torn knot of light that burns out quickly.
    if p<.6:
        rad=(2.6,3.4,4.2,5.4)[size-1]*(1-p*1.2); yy,xx=np.mgrid[:N,:N]-M; t=np.arctan2(yy,xx); d=np.hypot(xx,yy)
        edge=rad*(1+.3*np.sin(5*t+r.uniform(0,6))+.35*np.sin(8*t+r.uniform(0,6)))
        on=d<edge; L.a[on]=.85*(1-.5*p); L.v[on]=.8; on=d<edge*.45; L.a[on]=1; L.v[on]=1
    return L.image()
dmi(out+'/ShieldSparks.dmi',{f'{s}_{v}_{f+1}':discharge(s,v,f) for s in(1,2,3,4) for v in(1,2) for f in range(FRAMES)},N,N)

# ---- The field around the body, 128 x 192, the body (64 x 128) in the middle of it.
W,H=128,192; Y,X=np.mgrid[:H,:W]; r=np.random.default_rng(12); field={}
def white(alpha): return Image.fromarray(np.dstack([np.full((H,W,3),255.),np.clip(np.round(alpha*8)/8,0,1)*255]).astype('uint8'),'RGBA')
def cloud(r,size):
    # Uneven current, coarse and in hard pixels.
    small=r.random((H//size+3,W//size+3)); y,x=Y/size,X/size; i,j=y.astype(int),x.astype(int); fy,fx=y-i,x-j
    c=(small[i,j]*(1-fy)+small[i+1,j]*fy)*(1-fx)+(small[i,j+1]*(1-fy)+small[i+1,j+1]*fy)*fx; return (c-c.min())/(c.max()-c.min())
# Masks: only their alpha counts, the light is the body itself. `storm_1` to `storm_4` are the
# whole field under current: filaments that crawl over it, over a weak and uneven glow.
def storm(seed):
    r=np.random.default_rng(seed); L=Light(W,H)
    for i in range(17): arc(L,r,r.uniform(36,92),r.uniform(34,158),r.uniform(0,6.28),r.uniform(24,62),1,1,.8,.35,.6)
    c=.6*cloud(r,13)+.4*cloud(r,5); return np.maximum(L.a,.2+.42*c)
for i in range(4): field[f'storm_{i+1}']=white(storm(40+i))
# `trail_up` and `trail_down` follow the two rings: full of current behind the ring, calmer further
# away. The ring is at the middle, row 96.
rag=np.round((cloud(r,3)-.5)*8); base=np.maximum(storm(50)*.8,.3)
for name,way in(('trail_up',1),('trail_down',-1)):
    d=(Y-95.5)*way+rag; a=np.where(d>=0,np.clip(base+.7*np.exp(-d/11.),0,1)*np.clip(1.05-d/190,0,1),0); field[name]=white(a)
# `patch_1` to `patch_4`: how much of the surface a hit disturbs, by its size.
for i,(rx,ry) in enumerate(((11,13),(15,19),(20,27),(40,58))):
    d=np.hypot((X-63.5)/rx,(Y-95.5)/ry)+.55*(cloud(r,6)-.5); a=np.clip(1.15-d,0,1)*(.55+.6*storm(60+i)); field[f'patch_{i+1}']=white(np.where(d<1.1,a,0))
# The two halves of a thin ring around the body, seen a little from above. The half behind it is
# left out where the body hides it.
def ring(seed):
    r=np.random.default_rng(seed); L=Light(W,H)
    for i in range(520):
        t=i*2*math.pi/520; x,y=63.5+33*math.cos(t),95.5+6*math.sin(t); front=math.sin(t)>-.12
        if not front and abs(x-63.5)<17: continue
        y+=(r.random()<.05)*r.choice([-1,1]); L.dot(x,y,1 if front else .5,1 if front else .5)
        if front and i%2: L.halo(x,y,.3)
    for i in range(5):
        t=r.uniform(.2,2.9); arc(L,r,63.5+33*math.cos(t),95.5+6*math.sin(t),r.choice([-1.57,1.57]),r.uniform(4,9),.8,.75,.6,0,0)
    return L.image()
field['ring_1'],field['ring_2']=ring(1),ring(2)
# `rupture_1` to `rupture_7`: the field lets go. A few short discharges close to the body, and sparks
# that hardly leave it (Serijas: no explosion).
s=np.random.default_rng(77); bits=[(s.uniform(0,2*math.pi),s.uniform(.75,1),s.uniform(5,12),s.uniform(.5,1.1)) for i in range(18)]
places=[s.uniform(0,2*math.pi) for i in range(6)]
for f in range(FRAMES):
    p=f/(FRAMES-1); L=Light(W,H); r=np.random.default_rng(700+f)
    for i,t in enumerate(places):
        if p>.35+.12*i: continue
        x,y=63.5+math.cos(t)*15,95.5+math.sin(t)*48; arc(L,r,x,y,r.uniform(0,2*math.pi),r.uniform(7,14),1-.3*p,1-.5*p,.8,.2,.35*(1-p))
    for t,k,far,e in bits:
        q=p+.1
        if q>=e: continue
        x0,y0=63.5+math.cos(t)*17*k,95.5+math.sin(t)*54*k; at=lambda z:(x0+math.cos(t)*far*(1-(1-min(z,1))**2),y0+math.sin(t)*far*(1-(1-min(z,1))**2)+4*z*z)
        a,b=at(max(0,q-.25)),at(q); L.line(*a,*b,.6,.6*(1-.5*p)); L.dot(*b,1,1-.4*p)
    field[f'rupture_{f+1}']=L.image()
dmi(out+'/ShieldField.dmi',field,W,H)
