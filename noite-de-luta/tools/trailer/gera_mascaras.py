"""Fotos de brincadeira (máscaras de luta livre) para mostrar os mods nos vídeos sem usar gente de verdade."""
from PIL import Image,ImageDraw,ImageFilter
import math
cols=[((200,20,40),(255,205,70),(255,255,255)),((20,70,190),(240,240,250),(255,190,40)),((15,130,80),(255,215,60),(20,20,24)),((110,30,160),(60,230,220),(255,255,255)),((25,25,30),(230,30,50),(250,250,250)),((240,130,10),(30,30,36),(255,255,255)),((210,210,220),(20,90,200),(220,30,50)),((170,20,100),(255,225,120),(20,20,24))]
S=1024
for i,(a,b,c) in enumerate(cols):
    im=Image.new("RGBA",(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
    sk=[(120,76,52),(198,146,112),(90,56,38),(224,176,144)][i%4]
    d.polygon([(110,1024),(170,850),(400,770),(624,770),(854,850),(914,1024)],fill=sk+(255,))
    d.rectangle([410,650,614,830],fill=tuple(int(x*.85) for x in sk)+(255,))
    d.ellipse([272,90,752,760],fill=a+(255,))
    # chama/estrela na testa
    k=i%4
    if k==0: d.polygon([(512,110),(590,330),(512,290),(434,330)],fill=b)
    if k==1: d.polygon([(512+math.cos(-math.pi/2+j*math.pi/5)*(110 if j%2==0 else 46),235+math.sin(-math.pi/2+j*math.pi/5)*(110 if j%2==0 else 46)) for j in range(10)],fill=b)
    if k==2: d.polygon([(545,115),(445,265),(510,265),(470,370),(590,220),(520,220)],fill=b)
    if k==3: d.polygon([(400,300),(400,170),(456,235),(512,140),(568,235),(624,170),(624,300)],fill=b)
    for s in(-1,1):
        X=lambda x:512+s*x
        d.polygon([(X(30),430),(X(90),350),(X(205),330),(X(190),450),(X(100),490)],fill=b)
        d.ellipse([min(X(70),X(170)),385,max(X(70),X(170)),450],fill=(250,250,250)); d.ellipse([min(X(100),X(140)),392,max(X(100),X(140)),444],fill=(30,20,16))
        d.polygon([(X(215),500),(X(130),600),(X(190),640)],fill=b)
    d.polygon([(480,450),(544,450),(565,555),(459,555)],fill=c)
    d.ellipse([410,585,614,690],fill=c); d.ellipse([432,603,592,672],fill=sk); d.line([(445,638),(579,638)],fill=(90,30,30),width=10)
    # volume
    sh=Image.new("L",(S,S),0); sd=ImageDraw.Draw(sh); sd.ellipse([330,60,860,800],fill=255); sh=sh.filter(ImageFilter.GaussianBlur(70))
    dark=Image.new("RGBA",(S,S),(0,0,0,255)); al=im.getchannel("A"); m=Image.eval(sh,lambda v:int((255-v)*.5)); m=Image.composite(m,Image.new("L",(S,S),0),al); im.paste(dark,(0,0),m); im.putalpha(al)
    im.save(f"/tmp/mascaras/m{i}.png")
