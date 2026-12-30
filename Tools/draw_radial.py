# Draws the radial menu (Radial.dm): RadialRing.png, RadialShade.png and Radial.dmi.
# Usage: python draw_radial.py <folder>. It also prints RadialMiddles() for Radial.dm.
#
# Red, green and blue are not colors here. They say how much of the color, of its light shade and
# of its dark shade a pixel gets. Radial.dm puts in the colors of the interface style.
import sys,math,os,numpy as np
from PIL import Image,ImageDraw,ImageFont,PngImagePlugin
OUT=sys.argv[1]; S=704; CELL=192; F=4   # the screen, one segment, and how much finer it is drawn
OUTER,INNER=338,236                      # the ring
SIDE,LEVEL=46,44                         # half of the gaps between its three parts, up and beside
def grid(w,h,mx,my):
    # Pixels right of and above the middle of the screen. mx and my are the middle of the picture.
    x=(np.arange(w*F)+.5)/F-w/2+mx; y=h/2-(np.arange(h*F)+.5)/F+my
    return np.meshgrid(x,y)
def small(a): return a.reshape(a.shape[0]//F,F,a.shape[1]//F,F).mean((1,3))
def cut(a,b,size): return (a+b+size)/math.sqrt(2)
def cover(d): return np.clip(.5-d*F,0,1)
def picture(parts):
    # Layers from bottom to top: (coverage, how much color, light and dark).
    h,w=parts[0][0].shape; rgb=np.zeros((h,w,3)); alpha=np.zeros((h,w))
    for a,mix in parts:
        m=[np.broadcast_to(np.asarray(v,float),(h,w)) for v in mix]
        new=a+alpha*(1-a); safe=np.maximum(new,1e-6)
        for c in range(3): rgb[...,c]=(m[c]*a+rgb[...,c]*alpha*(1-a))/safe
        alpha=new
    al=small(alpha); out=np.zeros(al.shape+(4,),np.uint8)
    for c in range(3): out[...,c]=np.round(255*np.clip(small(rgb[...,c]*alpha)/np.maximum(al,1e-6),0,1))
    out[...,3]=np.round(255*al); return out
# Inside is negative, in pixels to the edge.
def arc(x,y,part):
    r=np.hypot(x,y); o,i=r-OUTER,INNER-r
    ends=[LEVEL+y] if part=='low' else [(x if part=='left' else -x)+SIDE,LEVEL-y]
    d=np.maximum(o,i)
    for e in ends: d=np.maximum.reduce([d,e,cut(o,e,7),cut(i,e,4)])
    return d
# The middle of each segment, clockwise from the top. 1 to 3 are weapons and 4 to 6 sidearms, both
# from the bottom up, and 7 to 12 abilities from left to right.
mid=(OUTER+INNER)/2; a0=math.degrees(math.asin(SIDE/mid)); a1=90-math.degrees(math.asin(LEVEL/mid)); top=(a1-a0)/3; low=(180-2*(90-a1))/6
SEG=[('left',360-a1+top*(k+.5),top,k==2,k==0) for k in range(3)]+[('right',a1-top*(k+.5),top,k==2,k==0) for k in range(3)]
SEG+=[('low',270-(90-a1)-low*(k+.5),low,k==5,k==0) for k in range(6)]
def segment(x,y,part,angle,wide):
    a=math.radians(angle); n=(math.sin(a),math.cos(a)); h=math.radians(wide/2)
    o=x*n[0]+y*n[1]-(OUTER-7)*math.cos(h); i=INNER+7-(x*n[0]+y*n[1]); sides=[]
    for s in (-1,1):
        b=a+s*h; sides.append(s*(x*math.cos(b)-y*math.sin(b))+3)
    # The ends of the ring are straight, so what lies beside them is, too.
    ends=[y+LEVEL+7] if part=='low' else [(x if part=='left' else -x)+SIDE+7,LEVEL+7-y]
    d=np.maximum(o,i)
    for e in sides: d=np.maximum.reduce([d,e,cut(o,e,9),cut(i,e,5)])
    return np.maximum.reduce([d]+ends)
def lines(y): return (np.floor(y)%3==0).astype(float)
# ---- The names of the three parts, on plates at the inner side of the ring (Serijas), so players
# know where to put what. Written along the ring, and never upside down.
FONT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','fonts','Orbitron-Bold.ttf')
TEXT,SPREAD=15,3                         # the height of the font and the space between the letters
PLATE_OUT,PLATE_IN=INNER+4,INNER-25      # the plate overlaps the edge of the ring
def name_plate(x,y,name,angle):
    font=ImageFont.truetype(FONT,TEXT*F); widths=[font.getlength(c) for c in name]
    long=sum(widths)+SPREAD*F*(len(name)-1); high=40*F; strip=Image.new('L',(int(long)+8*F,high)); pen=ImageDraw.Draw(strip); at=4*F
    for c,w in zip(name,widths): pen.text((at,high/2),c,fill=255,font=font,anchor='ls'); at+=w+SPREAD*F
    r=np.hypot(x,y); a=math.radians(angle); turned=np.arctan2(x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a))
    capital=-font.getbbox('H',anchor='ls')[1]/F; middle=(INNER-2+PLATE_IN)/2; upright=math.cos(a)>0
    # Along the ring, and up from the feet of the letters.
    along=turned*middle*(1 if upright else -1); up=(r-middle if upright else middle-r)+capital/2
    col=np.round(along*F+strip.width/2-.5).astype(int); row=np.round(high/2-up*F-.5).astype(int)
    inside=(col>=0)&(col<strip.width)&(row>=0)&(row<high)
    letters=np.where(inside,np.asarray(strip)[np.clip(row,0,high-1),np.clip(col,0,strip.width-1)]/255.,0)
    side=abs(turned)*middle-long/F/2-14; o,i=r-PLATE_OUT,PLATE_IN-r
    return np.maximum.reduce([o,i,side,cut(i,side,9)]),letters
# ---- The ring
x,y=grid(S,S,0,0); d=np.minimum.reduce([arc(x,y,p) for p in ('left','right','low')]); r=np.hypot(x,y)
plates=[name_plate(x,y,n,a) for n,a in (('WEAPONS',-(a0+a1)/2),('SIDEARM',(a0+a1)/2),('ABILITY',180))]
d=np.minimum.reduce([d]+[p for p,_ in plates]); letters=np.maximum.reduce([l for _,l in plates])
glow=.30*np.exp(-np.maximum(d,0)/5)*(d>0)
ring=picture([(glow,(.5,0,.5)),(cover(d)*.86,(.06,0,.94)),(cover(d)*cover(-d-2.2),(1,0,0)),(cover(d+3.4)*cover(-d-4.2)*.35,(1,0,0)),(letters,(.08,.92,0))])
Image.fromarray(ring).save(OUT+'/RadialRing.png')
# ---- The game window behind it: clear in the middle, and denser towards the edge
far=np.clip((.55*np.hypot(x,y)/352+.45*np.maximum(abs(x),abs(y))/352-.42)/.75,0,1); far=far*far*(3-2*far)
line=lines(y); shade=picture([(.10+.62*far,(.16+.10*line+.12*far,0,.84-.10*line-.12*far))])
Image.fromarray(shade).save(OUT+'/RadialShade.png')
# ---- The segments, and the outline of a selected one
cells=[];names=[];middles=[]
for k,(part,angle,wide,_,_) in enumerate(SEG):
    a=math.radians(angle); mx,my=round(math.sin(a)*287),round(math.cos(a)*287); middles.append((mx,my))
    x,y=grid(CELL,CELL,mx,my); d=segment(x,y,part,angle,wide); r=np.hypot(x,y); line=lines(y)
    assert min(d[0].min(),d[-1].min(),d[:,0].min(),d[:,-1].min())>4,(k+1,'too large')
    up=np.clip((r-INNER)/(OUTER-INNER),0,1); fill=.20+.22*up+.13*line
    cells.append(picture([(cover(d)*.92,(fill,0,1-fill)),(cover(d)*cover(-d-1.3)*.8,(.75,0,.25))])); names.append(f'slot{k+1}')
    halo=.55*np.exp(-np.maximum(d,0)/2.6)*(d>0)+.35*np.exp(np.minimum(d,0)/6)*(d<=0)
    cells.append(picture([(halo,(1,0,0)),(cover(d)*cover(-d-1.9),(1,0,0))])); names.append(f'edge{k+1}')
sheet=np.zeros((4*CELL,6*CELL,4),np.uint8)
for k,c in enumerate(cells): sheet[k//6*CELL:k//6*CELL+CELL,k%6*CELL:k%6*CELL+CELL]=c
text=f'# BEGIN DMI\nversion = 4.0\n\twidth = {CELL}\n\theight = {CELL}\n'+''.join(f'state = "{n}"\n\tdirs = 1\n\tframes = 1\n' for n in names)+'# END DMI\n'
info=PngImagePlugin.PngInfo(); info.add_text('Description',text,zip=True)
Image.fromarray(sheet).save(OUT+'/Radial.dmi','PNG',pnginfo=info)
print(', '.join(f'list({a}, {b})' for a,b in middles))
