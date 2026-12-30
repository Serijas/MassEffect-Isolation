# Draws Blood.dmi. Run it in the ME5 folder: python Tools\draw_blood.py . (needs numpy and Pillow)
#
# The 12 splatters in blood_serijas.txt are drawn by Serijas, pixel for pixel. They are used as they
# are, and everything else is put together from them, turned, mirrored and laid over each other.
# The rules for the style are Serijas's, too: gritty, one flat color, no shading, no outline, no half
# transparent pixels, ragged edges, and gaps and loose chunks between the splatters.
# The game turns the red into the color of each race and darkens it, see BloodColor() in Blood.dm.
import math,os,random,sys
import numpy as np
from PIL import Image,PngImagePlugin
N=64; RED=(124,20,20)
FX,FY=32,48                                   # between the feet
S,NO,E,W=(0,1),(0,-1),(1,0),(-1,0)
WAYS=[S,NO,E,W,(1,1),(-1,1),(1,-1),(-1,-1)]   # the order in a DMI: S N E W SE SW NE NW

# ---- Serijas's splatters
HAND={}
for part in open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'blood_serijas.txt')).read().strip().split('\n\n'):
    lines=part.split('\n'); HAND[lines[0]]=np.array([[c=='#' for c in line] for line in lines[1:]])

def trim(m):
    y,x=np.nonzero(m.any(1))[0],np.nonzero(m.any(0))[0]
    return m[y[0]:y[-1]+1,x[0]:x[-1]+1] if len(y) else m[:1,:1]
# Splits a picture into what hangs together.
def pieces(m):
    left=m.copy(); out=[]
    for y,x in zip(*np.nonzero(m)):
        if not left[y,x]: continue
        left[y,x]=False; todo=[(y,x)]; one=np.zeros_like(m)
        while todo:
            a,b=todo.pop(); one[a,b]=True
            for c in range(max(0,a-1),min(m.shape[0],a+2)):
                for d in range(max(0,b-1),min(m.shape[1],b+2)):
                    if left[c,d]: left[c,d]=False; todo.append((c,d))
        out.append(one)
    return out
CHUNKS=[trim(p) for m in HAND.values() for p in pieces(m)]
TINY=[c for c in CHUNKS if c.sum()<=5]
LOOSE=[c for c in CHUNKS if 3<=c.sum()<=30 and max(c.shape)<=8]

# Quarter turns are exact. Others take the pixel that is nearest, so it stays hard and ragged.
def turned(m,degrees):
    degrees%=360
    if degrees%90==0: return np.rot90(m,degrees//90)
    h,w=m.shape; r=int(math.hypot(h,w)/2)+2; a=math.radians(degrees)
    y,x=np.mgrid[-r:r+1,-r:r+1]
    u=np.rint(x*math.cos(a)-y*math.sin(a)+(w-1)/2).astype(int); v=np.rint(x*math.sin(a)+y*math.cos(a)+(h-1)/2).astype(int)
    ok=(u>=0)&(u<w)&(v>=0)&(v<h); out=np.zeros(x.shape,bool); out[ok]=m[v[ok],u[ok]]
    return trim(out)
def any_way(m,rn):
    m=np.rot90(m,rn.randrange(4))
    return m[:,::-1] if rn.random()<.5 else m
# With its middle at this place.
def put(canvas,m,x,y):
    h,w=m.shape; top,left=int(round(y-h/2)),int(round(x-w/2))
    for a,b in zip(*np.nonzero(m)):
        if 0<=top+a<canvas.shape[0] and 0<=left+b<canvas.shape[1]: canvas[top+a,left+b]=True
def blank(n=N): return np.zeros((n,n),bool)

def paint(m):
    im=np.zeros((N,N,4),'uint8'); im[m]=RED+(255,)
    return Image.fromarray(im,'RGBA')

# ---- On the floor, seen from above
def on_floor(parts,seed=0,chunks=0,reach=20,x=FX,y=FY-4):
    rn=random.Random(seed); m=blank()
    for name,turn,mirror,dx,dy in parts:
        p=turned(HAND[name],turn); put(m,p[:,::-1] if mirror else p,x+dx,y+dy)
    for i in range(chunks):
        a=rn.uniform(0,6.28); d=rn.uniform(.6,1)*reach; put(m,any_way(rn.choice(LOOSE+TINY),rn),x+math.cos(a)*d,y+math.sin(a)*d*.65)
    return m
SPRAYS=[
    [('blot',0,0,0,0)],[('chunks',0,0,0,0)],[('small_2',0,0,0,0)],
    [('small_1',90,0,-7,2),('chunks',90,0,5,0)],[('torn',90,0,0,3),('small_2',180,0,-6,-4)],
    [('blot',90,1,4,0),('small_1',0,1,-12,4)],[('chunks',180,1,0,0),('small_2',90,0,2,2)],[('torn',270,1,-2,-3),('chunks',0,1,2,0)]]
TRAILS=[[('small_1',0,0,0,0)],[('small_2',0,1,0,0)],[('torn',90,0,0,2)]]
def trail(seed):
    rn=random.Random(seed); m=blank()
    for i in range(rn.randint(3,5)): put(m,any_way(rn.choice(LOOSE),rn),FX+rn.gauss(0,6),FY-2+rn.gauss(0,4))
    return m
# Blots on top of each other. It spreads in steps, and each step only adds to the one before.
def puddle(seed):
    rn=random.Random(seed); m=blank(); steps=[]
    core=[('blot',0,0),('burst_n',2,3),('wall_drips',0,2),('small_2',3,0)]
    for ring,(count,far) in enumerate(((2,3),(3,9),(4,14))):
        for i in range(count):
            a=6.28*(i+rn.uniform(-.3,.3))/count+seed+ring; p=any_way(HAND[rn.choice(('blot','blot','burst_n','wall_wide','small_2','burst_ne'))],rn)
            put(m,p,FX+math.cos(a)*far,FY-6+math.sin(a)*far*.5)
        steps.append(m.copy())
    for i in range(6):
        a=rn.uniform(0,6.28); put(m,any_way(rn.choice(LOOSE+TINY),rn),FX+math.cos(a)*27,FY-6+math.sin(a)*15)
    return steps+[m]
def droplet(seed):
    rn=random.Random(seed); m=blank(); put(m,any_way(rn.choice(LOOSE),rn),32,32)
    for i in range(rn.choice((0,1,1,2))): put(m,any_way(rn.choice(TINY),rn),32+rn.choice((-5,-4,4,5)),32+rn.randint(-4,4))
    return m

# ---- Squirted out of a body, for all directions. Everything is on a large picture with the body in
# the middle, and the tiles beside it are cut out of that. What would be cut off is tried again.
B=N*5; MID=B//2
class Squirt:
    def __init__(self,way,seed,tiles): self.way=way; self.rn=random.Random(seed); self.m=blank(B); self.k=math.hypot(*way); self.a=math.atan2(way[1],way[0]); self.tiles=tiles
    # Which way each splatter points as it was drawn, counted like a compass to the left from north.
    POINTS={'burst_n':0,'burst_nw':45,'burst_ne':-45,'vee':0,'streak':0,'torn':0,'small_1':0,'small_2':0,'blot':0,'chunks':0,'wall_wide':180,'wall_drips':180}
    def add(self,name,far,aside=0,lean=0,mirror=0,part=None):
        m=HAND[name]; points=self.POINTS[name]
        if part: m=m[int(m.shape[0]*part[0]):int(m.shape[0]*part[1])]
        if mirror: m=m[:,::-1]; points=-points
        to=-math.degrees(self.a)-90
        self.put(turned(m,round(to-points)+lean),far,aside)
    def put(self,m,far,aside=0):
        c,s=math.cos(self.a),math.sin(self.a); put(self.m,m,MID+c*far*self.k-s*aside,MID+s*far*self.k+c*aside)
    def loose(self,n,start,end,wide,lib=None):
        for i in range(n):
            t=self.rn.random(); far=start+(end-start)*t; self.put(any_way(self.rn.choice(lib or(LOOSE if t<.6 else TINY)),self.rn),far,self.rn.gauss(0,1)*wide*(.5+t*.7))
    def pictures(self):
        out=[]; inside=0
        for i in range(1,self.tiles+1):
            x,y=MID-N//2+self.way[0]*N*i,MID-N//2+self.way[1]*N*i; t=self.m[y:y+N,x:x+N]; inside+=t.sum(); out.append(t.copy())
        return out,self.m.sum()-inside
def squirt(draw,seed,ways=WAYS,tiles=1):
    pics=[]
    for way in ways:
        best=None
        for again in range(40):
            q=Squirt(way,seed*1000+again,tiles); draw(q,q.rn,seed%4); p,cut=q.pictures()
            if best is None or cut<best[1]: best=(p,cut)
            if not cut: break
        pics.append(best[0])
    return [[p[i] for p in pics] for i in range(tiles)]
def burst(q,rn,v):
    straight=0 in q.way
    if v==0: q.add('burst_n' if straight else 'burst_nw',52,mirror=q.way in(NO,E,(1,1),(1,-1)))
    if v==1: q.add('burst_ne' if not straight else 'burst_n',51,mirror=0); q.add('torn',70,rn.randint(-6,6)); q.loose(3,60,86,8)
    if v==2: q.add('burst_nw',52,-3); q.add('burst_ne',56,5); q.loose(3,64,88,9)
    if v==3: q.add('vee',56); q.add('burst_n',50,mirror=1); q.loose(5,58,88,9)
def single(q,rn,v):
    if v==0: q.add('streak',53)
    if v==1: q.add('torn',49); q.loose(2,64,80,3)
    if v==2: q.add('streak',50,mirror=1); q.add('streak',72,rn.randint(-3,3),part=(0,.5)); q.loose(2,60,86,5)
    if v==3: q.add('burst_ne',50); q.add('torn',66,2)
def vee(q,rn,v):
    if v==0: q.add('vee',54)
    if v==1: q.add('streak',54,-9,20); q.add('streak',54,9,-20,1); q.loose(2,60,84,6)
    if v==2: q.add('vee',52,mirror=1); q.add('torn',74,-13,18,part=(0,.7)); q.add('streak',74,13,-20,part=(0,.45))
    if v==3: q.add('streak',54,-10,26,1); q.add('torn',55,8,-22); q.loose(3,44,84,8)
def dotted(q,rn,v):
    q.loose((13,17,10,15)[v],38,88,(6,8,5,7)[v])
    if v==1: q.add('chunks',56)
    if v==2: q.add('torn',50)
def far(q,rn,v):
    q.add('streak',52,mirror=v&1); q.add(('streak','torn','streak','burst_ne')[v],80,rn.randint(-3,3),mirror=not v&1)
    q.add(('torn','streak','streak','torn')[v],108,rn.randint(-3,3),part=(0,.8)); q.loose(4,60,110,5); q.loose(5,110,148,4)

# ---- On a wall. Stays within 20 pixels around the middle.
WALLS=[[('wall_wide',0,0,0,0)],[('wall_drips',0,0,0,0)],[('wall_wide',0,1,3,3),('small_2',0,0,-10,-6)],[('wall_drips',0,1,2,4),('blot',0,0,0,-6)],
    [('burst_n',180,0,0,0)],[('blot',0,1,0,-6),('streak',0,0,-5,3),('torn',180,0,6,5)],[('torn',180,0,-6,0),('small_1',0,0,5,-6),('chunks',0,0,0,0)],[('wall_wide',0,0,0,-6),('wall_drips',0,0,0,4)]]
def on_wall(parts):
    m=on_floor(parts,x=32,y=31); keep=blank(); keep[11:53,12:52]=True
    return m&keep

# ---- Dragged along. Uneven noise takes more and more out of it, in clumps.
rough=np.random.RandomState(5)
def clumps(n):
    small=rough.rand(n//2+2,n//2+2); m=np.kron(small,np.ones((2,2)))[:n,:n]
    return (m+np.roll(m,1,0)+np.roll(m,1,1)*.7+rough.rand(n,n)*.5)/3.2
def worn(m,share):
    if share>=1: return m
    c=clumps(m.shape[0]); return m&(c<np.quantile(c[m],share)) if m.any() else m
SHARES=(1,.8,.62,.45,.3)                      # how much is left on each tile after the puddle
# From the feet to those on the next tile. The first picture ends where the second begins.
def smear(seed,way):
    rn=random.Random(seed); m=blank(N*3); cx,cy=N+FX,N+FY-2; turn=round(-math.degrees(math.atan2(way[1],way[0]))-90)
    for lane in range(-2,3):
        far=rn.uniform(6,18)
        while far<(68-abs(lane)*8+rn.uniform(-12,4)):
            p=turned(HAND[rn.choice(('streak','streak','torn') if far>30 else ('streak','burst_n','torn','burst_n'))],turn+rn.choice((0,180))+rn.choice((0,0,-6,6))); p=p[:,::-1] if way[0]==0 and rn.random()<.5 else p[::-1] if way[1]==0 and rn.random()<.5 else p
            aside=lane*4+rn.uniform(-2,2); put(m,p,cx+way[0]*far-way[1]*aside,cy+way[1]*far+way[0]*aside); far+=rn.uniform(16,30)
    x,y=N+way[0]*N,N+way[1]*N
    return m[N:2*N,N:2*N],m[y:y+N,x:x+N]
# Boot prints of the right foot, the toes on top. None of them is whole.
SOLES=[np.array([[c=='#' for c in line] for line in sole.split()]) for sole in ("""
...##...
..####.#
.#####..
.######.
.##.####
.#######
.######.
#.##.##.
..#####.
...##...
....##..
...#....
...####.
..#####.
..##.##.
...###..""","""
..#.##..
..#####.
.##.###.
.######.
########
.###.##.
.####.#.
..#####.
..##.#..
....#...
........
..#.##..
..####..
.######.
..###.#.
...##...""","""
....#...
...####.
.######.
.###.##.
.######.
..######
.##.###.
..####..
#...##..
...#....
..##....
...##...
..####.#
..###.#.
..#####.
....#...""")]
def steps(seed,way,sides):
    rn=random.Random(seed); m=blank()
    turn=round(-math.degrees(math.atan2(way[1],way[0]))-90); cx,cy=FX,FY if way[0] else 40
    for side,along in((-1,-15),(1,16)):
        if side not in sides: continue
        p=SOLES[(seed+(side<0))%3]; p=p if side>0 else p[:,::-1]; aside=side*5
        put(m,turned(p,turn),cx+way[0]*along-way[1]*aside,cy+way[1]*along+way[0]*aside)
    return m

states={}
def one(name,m): states[name]=[paint(m)]
for i,p in enumerate(SPRAYS,1): one(f'spray{i}',on_floor(p,i,(0,0,0,2,3,3,2,3)[i-1]))
# What flies up for a moment where a shot hits, and more of it for a critical one.
for i,name in enumerate(('small_1','small_2','torn','chunks'),1): one(f'hit{i}',on_floor([(name,0,0,0,0)],x=32,y=32))
for i,name in enumerate(('burst_n','burst_ne','blot','burst_nw'),1): one(f'hit_large{i}',on_floor([(name,0,0,0,0)],x=32,y=32))
for i in range(1,5): one(f'trail{i}',trail(i+10))
for i,p in enumerate(TRAILS,1): one(f'trail_heavy{i}',on_floor(p,i,2,12,y=FY-2))
grows={}
for i in range(1,5):
    p=puddle(i+40); one(f'puddle{i}',p[-1]); grows[f'puddle{i}_grow']=[paint(s) for s in p]
for i in range(1,13): one(f'droplet{i}',droplet(i+300))
for i,p in enumerate(WALLS,1): one(f'wall{i}',on_wall(p))
for i in(1,2,3,4):
    for name,draw in(('burst',burst),('single',single),('vee',vee),('dotted',dotted)): states[f'{name}{i}']=[paint(m) for m in squirt(draw,i+3)[0]]
    a,b=squirt(far,i+3,WAYS[:4],2); states[f'far{i}'],states[f'far_end{i}']=[paint(m) for m in a],[paint(m) for m in b]
for i in(1,2,3):
    both=[smear(i*10+k,way) for k,way in enumerate(WAYS[:4])]
    states[f'smear_out{i}']=[paint(p[0]) for p in both]
    for f,share in enumerate(SHARES,1):
        states[f'smear_in{i}_{f}']=[paint(worn(p[1],share)) for p in both]
        for name,sides in(('steps',(-1,1)),('left',(-1,)),('right',(1,))): states[f'{name}{i}_{f}']=[paint(worn(steps(i+80,way,sides),share)) for way in WAYS[:4]]

frames=[p for name in states for p in states[name]]+[p for name in grows for p in grows[name]]
across=math.ceil(math.sqrt(len(frames))); down=math.ceil(len(frames)/across)
sheet=Image.new('RGBA',(across*N,down*N),(0,0,0,0))
for i,p in enumerate(frames): sheet.paste(p,(i%across*N,i//across*N))
text='# BEGIN DMI\nversion = 4.0\n\twidth = 64\n\theight = 64\n'
for name in states: text+=f'state = "{name}"\n\tdirs = {len(states[name])}\n\tframes = 1\n'
for name in grows: text+=f'state = "{name}"\n\tdirs = 1\n\tframes = 4\n\tdelay = 4,4,4,4\n\tloop = 1\n'
info=PngImagePlugin.PngInfo(); info.add_text('Description',text+'# END DMI\n',zip=True)
sheet.save(os.path.join(sys.argv[1] if len(sys.argv)>1 else '.','Blood.dmi'),'PNG',pnginfo=info)
print(len(states)+len(grows),'states,',len(frames),'pictures')
