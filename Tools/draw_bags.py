# Draws the draft pictures of the bags: python draw_bags.py <folder of the game>
# Running it overwrites changes made to Bags.dmi by hand.
import sys
import numpy as np
from PIL import Image,ImageDraw
from PIL.PngImagePlugin import PngInfo
D,M,L,H,X='#23262b','#3d4238','#565d4c','#7c8469','#f08a24'
def outline(im):
    a=np.asarray(im)[...,3]>0; g=a.copy()
    g[1:]|=a[:-1]; g[:-1]|=a[1:]; g[:,1:]|=a[:,:-1]; g[:,:-1]|=a[:,1:]
    o=np.asarray(im).copy(); o[g&~a]=(20,22,27,255); return Image.fromarray(o,'RGBA')
def art(boxes):
    im=Image.new('RGBA',(64,64)); d=ImageDraw.Draw(im)
    for place,color in boxes:
        if isinstance(place,tuple): d.rectangle(place,fill=color)
        else: d.polygon(place,fill=color)
    return outline(im)
pouch=lambda x,y,w,h:[((x,y,x+w,y+h),L),((x,y,x+w,y+2),H),((x,y+h,x+w,y+h),D),((x+w//2,y+2,x+w//2,y+4),D)]
rig=art([([(17,17),(23,17),(26,27),(38,27),(41,17),(47,17),(47,46),(17,46)],M),((17,17,19,28),L),((45,17,47,28),L),((17,30,47,30),D)]+pouch(18,33,8,11)+pouch(28,33,8,11)+pouch(38,33,8,11)+[((43,21,45,22),X)])
back=art([((26,9,38,12),D),((28,11,36,12),M),([(18,14),(22,11),(42,11),(46,14),(47,52),(17,52)],M),((19,14,45,16),L),((19,24,45,25),D),((22,20,42,21),L),((12,32,16,48),M),((48,32,52,48),M),((12,32,16,33),H),((48,32,52,33),H),((17,50,47,52),D)]+pouch(22,31,20,16)+[((38,36,40,37),X)])
belt=art([((8,28,56,33),D),((8,28,56,28),M)]+pouch(12,26,8,12)+pouch(23,26,8,12)+pouch(34,26,8,12)+pouch(45,26,8,12))
states={'rig':rig,'backpack':back,'belt':belt}
sheet=Image.new('RGBA',(128,128)); text='# BEGIN DMI\nversion = 4.0\n\twidth = 64\n\theight = 64\n'
for i,name in enumerate(states):
    sheet.paste(states[name],(i%2*64,i//2*64)); text+=f'state = "{name}"\n\tdirs = 1\n\tframes = 1\n'
info=PngInfo(); info.add_text('Description',text+'# END DMI\n',zip=True)
sheet.save(sys.argv[1]+'/Bags.dmi','PNG',pnginfo=info)
