# Draws the draft pictures of the combat files into the folder given as argument.
import sys,os,math,random
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
from PIL.PngImagePlugin import PngInfo
out=sys.argv[1]; os.makedirs(out+'/reticle',exist_ok=True)
def dmi(path,states,w,h,hot=None):
    names=list(states); cols=math.ceil(math.sqrt(len(names)))
    if len(names)==2: cols=2
    rows=math.ceil(len(names)/cols)
    sheet=Image.new('RGBA',(cols*w,rows*h)); d=f'# BEGIN DMI\nversion = 4.0\n\twidth = {w}\n\theight = {h}\n'
    for i,n in enumerate(names):
        sheet.paste(states[n],(i%cols*w,i//cols*h)); d+=f'state = "{n}"\n\tdirs = 1\n\tframes = 1\n'
        if hot: d+=f'\thotspot = {hot[0]},{hot[1]},1\n'
    info=PngInfo(); info.add_text('Description',d+'# END DMI\n',zip=True); sheet.save(path,'PNG',pnginfo=info)

# ---- Reticle. Red, green and blue say how much of the color, its bright and its dark shade.
S=8
# The space around it is for the sway in PointerSway.dm.
def reticle(level):
    n=128*S; c=n/2; r=(4+1.4*level)*S
    def lay(extra):
        m=Image.new('L',(n,n)); d=ImageDraw.Draw(m); e=extra*S
        w=.85*S+e; d.ellipse([c-r-w,c-r-w,c+r+w,c+r+w],fill=255); d.ellipse([c-r+w,c-r+w,c+r-w,c+r-w],fill=0)
        return m
    def ticks(extra):
        m=Image.new('L',(n,n)); d=ImageDraw.Draw(m); e=extra*S
        a,b,w=r+2*S-e,r+(4.5+.1*level)*S+e,1.0*S+e
        for k in range(3):
            t=math.radians(120*k); x,y=math.sin(t),-math.cos(t); px,py=-y,x
            d.polygon([(c+x*a+px*w,c+y*a+py*w),(c+x*b+px*w,c+y*b+py*w),(c+x*b-px*w,c+y*b-py*w),(c+x*a-px*w,c+y*a-py*w)],fill=255)
        w=1.0*S+e; d.ellipse([c-w,c-w,c+w,c+w],fill=255)
        return m
    f=lambda m:np.asarray(m.resize((128,128),Image.BOX),float)/255
    rim=np.maximum(f(lay(.9)),f(ticks(.9)))*.75; ring=f(lay(0)); tick=f(ticks(0))
    a=np.zeros((128,128)); rgb=np.zeros((128,128,3))
    for m,col in((rim,(0,0,1)),(ring,(.25,.75,0)),(tick,(0,1,0))):
        na=m+a*(1-m); rgb=(np.array(col)*m[...,None]+rgb*(a*(1-m))[...,None])/np.maximum(na,1e-6)[...,None]; a=na
    return Image.fromarray(np.dstack([rgb*255,a*255]).round().astype('uint8'),'RGBA')
# The last three are only for drawing and holstering a gun.
for i in range(19):
    p=reticle(i); dmi(f'{out}/reticle/Reticle{i}.dmi',{'':p,'over':p},128,128,(64,64))

# Empty, with the click point 54 pixels from the middle, for a strong recoil to that side
# (SWAY_ROOM in PointerSway.dm). It counts from the top left.
empty=Image.new('RGBA',(128,128))
for y,down in(('North',54),('',0),('South',-54)):
    for x,left in(('West',54),('',0),('East',-54)):
        if x or y: dmi(f'{out}/reticle/Space{y}{x}.dmi',{'':empty,'over':empty},128,128,(64+left,64+down))

# ---- Guns, barrel to the right, around the middle of 64 x 64.
O,D,M,L,H,X='#14161b','#2b2f38','#454b58','#69717f','#98a2b2','#f08a24'
def outline(im):
    a=np.asarray(im)[...,3]>0; g=a.copy()
    g[1:]|=a[:-1]; g[:-1]|=a[1:]; g[:,1:]|=a[:,:-1]; g[:,:-1]|=a[:,1:]
    o=np.asarray(im).copy(); o[g&~a]=(20,22,27,255); return Image.fromarray(o,'RGBA')
def art(boxes,w=64,h=64):
    im=Image.new('RGBA',(w,h)); d=ImageDraw.Draw(im)
    for b in boxes:
        if isinstance(b[0],tuple): d.rectangle(b[0],fill=b[1])
        else: d.polygon(b[0],fill=b[1])
    return outline(im)
pistol=art([((24,28,42,32),M),((24,28,42,29),L),((26,28,30,28),H),((24,33,36,34),D),([(25,34),(31,34),(29,42),(23,42)],D),((26,36,28,40),M),((33,35,33,37),D),((31,37,34,37),D),((38,30,41,30),X),((43,29,44,31),D)])
rifle=art([((15,29,45,34),M),((15,29,45,30),L),((20,29,28,29),H),((46,31,54,32),D),((52,30,55,33),D),((8,30,14,32),D),([(6,30),(11,30),(11,37),(6,36)],D),([(24,35),(29,35),(27,42),(22,42)],D),([(32,35),(38,35),(39,40),(34,40)],D),((22,26,34,27),D),((24,25,31,25),M),((40,32,45,32),X),((30,32,33,32),X)])
shotgun=art([((16,29,40,35),M),((16,29,40,30),L),((41,29,53,31),D),((41,33,50,34),M),((41,29,53,29),L),([(7,31),(15,30),(15,35),(7,38)],D),([(22,36),(27,36),(25,42),(20,42)],D),((36,32,46,36),D),((37,33,45,33),L),((18,32,24,33),X)])
dmi(out+'/Weapons.dmi',{'pistol':pistol,'rifle':rifle,'shotgun':shotgun},64,64)

# ---- Gear
def clip(hot):
    c=('#ffd08a','#ff7a2b','#c8341a') if hot else ('#c3ccd8','#8a94a3','#5a6370')
    im=art([((27,34,37,44),c[1]),((27,34,29,44),c[0]),((35,34,37,44),c[2]),((28,31,36,33),D),((27,38,37,38),c[2])])
    if hot:
        g=Image.new('RGBA',(64,64)); ImageDraw.Draw(g).ellipse([20,27,44,51],fill=(255,110,30,150)); g=g.filter(ImageFilter.GaussianBlur(4)); g.alpha_composite(im); im=g
    return im
shield=art([((20,30,44,44),M),((20,30,44,31),L),((23,34,41,41),D),((28,35,36,40),'#2f7fd6'),((30,36,34,39),'#a6d6ff'),((17,34,19,40),D),((45,34,47,40),D)])
armor=art([([(16,22),(26,18),(38,18),(48,22),(45,30),(43,46),(21,46),(19,30)],M),([(26,18),(38,18),(34,24),(30,24)],D),((22,27,30,34),L),((34,27,42,34),L),((22,27,30,28),H),((34,27,42,28),H),((24,38,40,40),D),((31,24,33,46),D),((38,30,40,31),X)])
medigel=art([((26,27,38,45),'#dfe6ec'),((26,27,28,45),'#ffffff'),((36,27,38,45),'#aeb9c4'),((29,23,35,26),D),((26,32,38,41),'#3fbf8f'),((31,33,33,40),'#ffffff'),((29,35,35,37),'#ffffff')])
kit=art([((18,28,46,46),'#8a5a24'),((18,28,46,30),'#c08237'),((27,24,37,25),D),((27,24,28,28),D),((36,24,37,28),D),((29,34,35,40),H),((31,32,33,42),H),((18,45,46,46),'#5c3a14')])
dmi(out+'/Gear.dmi',{'clip':clip(0),'clip_hot':clip(1),'shield':shield,'armor':armor,'medigel':medigel,'repair_kit':kit},64,64)

# ---- Cover, 64 x 96
crate=art([((2,46,61,60),L),((2,46,61,47),H),((2,61,61,93),M),((6,65,57,89),D),((9,68,54,86),M),((2,61,61,62),H),((29,61,34,93),L),((29,61,30,93),H),((41,74,50,76),X),((41,78,47,79),X),((2,92,61,93),D),((5,63,6,64),H),((57,63,58,64),H)],64,96)
bar=art([([(4,10),(59,10),(61,20),(2,20)],L),([(4,10),(59,10),(59,11),(4,11)],H),((2,21,61,93),M),((2,21,61,22),H),((7,27,56,50),D),((9,29,54,48),M),((7,56,56,86),D),((9,58,54,84),M),((2,52,61,53),D),((14,35,49,36),X),((14,39,30,40),X),((2,89,61,93),D),((4,24,5,25),H),((58,24,59,25),H)],64,96)
dmi(out+'/Cover.dmi',{'crate':crate,'barrier':bar},64,96)

# ---- Shots
def glow(draw,blur,col,core=None):
    m=Image.new('L',(256,256)); draw(ImageDraw.Draw(m),1); m=m.filter(ImageFilter.GaussianBlur(blur*4)).resize((64,64),Image.BOX)
    a=np.minimum(np.asarray(m,float)*1.5,255); im=np.zeros((64,64,4)); im[...,:3]=col; im[...,3]=a
    r=Image.fromarray(im.astype('uint8'),'RGBA')
    if core:
        k=Image.new('L',(256,256)); draw(ImageDraw.Draw(k),0); k=np.asarray(k.resize((64,64),Image.BOX))
        c=np.zeros((64,64,4),'uint8'); c[...,:3]=core; c[...,3]=k; r.alpha_composite(Image.fromarray(c,'RGBA'))
    return r
def star(seed,n,r0,r1,w):
    def f(d,big):
        rn=random.Random(seed)
        for i in range(n):
            a=(i+rn.uniform(-.3,.3))*6.2832/n; r=(rn.uniform(r0,r1))*4
            d.line([(128,128),(128+math.cos(a)*r,128+math.sin(a)*r)],fill=255,width=int((w+1.2*big)*4))
    return f
tr=np.zeros((64,64,4),'uint8'); tr[29:35]=(50,125,255,90); tr[30:34]=(85,165,255,170); tr[31:33]=(215,236,255,255)
ring=lambda r,w:(lambda d,big:d.ellipse([128-r*4,128-r*4,128+r*4,128+r*4],outline=255,width=int((w+big)*4)))
# Shots are mass effect field plasma, so the line, the flash and the bloom of every gun are blue
# (Serijas). A soft bloom without sparks, smoke, and the holes they burn, which glow like hot metal.
yy,xx=np.mgrid[:64,:64]-31.5
def rgba(col,a): return Image.fromarray(np.dstack([np.broadcast_to(np.asarray(col,float),(64,64,3)),np.clip(a,0,255)]).round().astype('uint8'),'RGBA')
def bloom(r,col,core):
    d=np.hypot(xx,yy); im=rgba(col,230*np.clip(1-d/r,0,1)**1.3); im.alpha_composite(rgba(core,255*np.clip((r*.42-d)/1.5,0,1))); return im
def wobble(seed,r):
    rn=random.Random(seed); t=np.arctan2(yy,xx); return r*(1+sum(rn.uniform(.04,.13)*np.sin(k*t+rn.uniform(0,6.28)) for k in(2,3,5)))
def hole(seed,r):
    # Black inside, a molten rim, lit from above, and soot around it.
    d=np.hypot(xx,yy); w=wobble(seed,r); im=rgba((18,14,13),150*np.clip(1-(d-w)/(r*1.5),0,1)**1.6)
    lip=np.clip((150-yy*14)/2,40,125)[...,None]*np.array([1,.95,.92]); im.alpha_composite(rgba(lip,255*((d<w+1.1)&(d>=w))))
    im.alpha_composite(rgba((8,7,8),255*(d<w))); return im
def floor(seed,r):
    # Seen from above and a little flat: a shallow molten dent with a wide burned ring.
    d=np.hypot(xx,yy/.75); w=wobble(seed,r); im=rgba((14,11,10),175*np.clip(1-(d-w)/(r*2.2),0,1)**1.4)
    im.alpha_composite(rgba(np.clip((150+yy*12)/2,45,120)[...,None]*np.array([1,.9,.82]),255*((d<w+1)&(d>=w))))
    k=np.clip(1-d/w,0,1)[...,None]; im.alpha_composite(rgba(np.array([42,33,30])*(1-k)+np.array([12,9,9])*k,255*(d<w))); return im
def floor_hot(seed,r):
    d=np.hypot(xx,yy/.75); w=wobble(seed,r); im=rgba((255,110,35),200*np.clip(1-(d-w)/(r*2.2),0,1)**1.8)
    k=np.clip(1-d/(w+1),0,1)[...,None]; im.alpha_composite(rgba(np.array([255,150,50])*(1-k)+np.array([255,246,205])*k,255*(d<w+1))); return im
def hot(seed,r):
    d=np.hypot(xx,yy); w=wobble(seed,r); im=rgba((255,120,40),190*np.clip(1-(d-w)/(r*1.9),0,1)**2)
    k=np.clip(1-d/(w+1.1),0,1)[...,None]; im.alpha_composite(rgba(np.array([255,170,60])*(1-k)+np.array([255,250,215])*k,255*(d<w+1.1))); return im
def smoke():
    rn=random.Random(4); d=np.zeros((64,64))
    for i in range(6): d=np.maximum(d,np.clip(1-np.hypot(xx-rn.uniform(-3,3),yy+rn.uniform(-5,4))/rn.uniform(4,7),0,1))
    return rgba((150,145,142),150*d)
fx={'tracer':Image.fromarray(tr,'RGBA'),
 'flash':glow(lambda d,b:d.polygon([(116,128),(140,112),(200,128),(140,144)],fill=255),2,(60,140,255),(215,236,255)),
 'impact':bloom(13,(25,110,255),(215,236,255)),
 'shield':glow(ring(19,2),2.5,(70,160,255),(190,228,255)),
 'shield_down':glow(star(8,16,14,28,1),2,(70,160,255),(200,232,255)),
 'blood':glow(star(5,8,4,12,1.5),1,(150,20,16),(120,14,12)),
 'detonation':glow(star(11,22,14,30,3),3,(255,110,30),(255,225,160))}
fx['smoke']=smoke()
for name,r in(('hole',3.6),('pellet',2.4)):
    for i in(1,2,3): fx[f'{name}{i}']=hole(i*7+int(r),r); fx[f'{name}{i}_hot']=hot(i*7+int(r),r)
    for i in(1,2,3): fx[f'floor_{name}{i}']=floor(i*5+int(r),r+.4); fx[f'floor_{name}{i}_hot']=floor_hot(i*5+int(r),r+.4)
dmi(out+'/CombatEffects.dmi',fx,64,64)

# ---- The panel, in greys, because the game gives it the color of the style
W,Hh=226,128
f=Image.new('RGBA',(W*4,Hh*4)); d=ImageDraw.Draw(f)
P=[(0,0),(W-14,0),(W,14),(W,Hh),(14,Hh),(0,Hh-14)]; q=[(min(x*4,W*4-2),min(y*4,Hh*4-2)) for x,y in P]
d.polygon(q,fill=(38,38,38,178)); d.line(q+[q[0]],fill=(255,255,255,150),width=5)
d.line([(8,2),(300,2)],fill=(255,255,255,255),width=9)
def slot(b,h): d.rectangle([12*4,(Hh-b-h)*4,180*4-1,(Hh-b)*4-1],fill=(0,0,0,150))
for b,h in((86,8),(71,6),(58,12),(18,6)): slot(b,h)
d.line([(12*4,(Hh-50)*4),((W-12)*4,(Hh-50)*4)],fill=(255,255,255,70),width=4)
f.resize((W,Hh),Image.LANCZOS).save(out+'/HudFrame.png')
b=np.zeros((12,168,4),'uint8'); b[...,3]=255
b[...,:3]=np.linspace(255,205,12)[:,None,None]; Image.fromarray(b,'RGBA').save(out+'/HudBar.png')

# ---- Solid cover: black from the far side of the cover on. The player faces up.
y=(np.arange(512)-256)/21.33; t=np.clip((y-1.45)/.7,0,1); t=t*t*(3-2*t)
v=np.zeros((512,512,4),'uint8'); v[...,3]=(t*250)[:,None]; Image.fromarray(v,'RGBA').save(out+'/VisionCover.png')
