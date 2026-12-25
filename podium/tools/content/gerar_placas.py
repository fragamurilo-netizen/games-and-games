import os
from PIL import Image,ImageDraw,ImageFont
RAIZ=os.path.abspath(os.path.join(os.path.dirname(__file__),'..','..'))+'/'; P=RAIZ+'assets/'
f=lambda s,n='destaque.ttf': ImageFont.truetype(P+'fonts/'+n,s)
W,H=2048,128
cols=['#0B1437','#FF5A4E','#FFC83D','#17C3B2','#6C3BD1']
im=Image.new('RGB',(W,H*4),'#0B1437'); d=ImageDraw.Draw(im)
def tri(x,y,c,s=1): d.polygon([(x,y+H),(x+60*s,y),(x+130*s,y),(x+70*s,y+H)],fill=c)
rows=[('#0B1437',['PODIUM','JOGOS MUNDIAIS 2028'],'#ffffff'),('#6C3BD1',['MAIS RÁPIDO','MAIS ALTO','MAIS FORTE'],'#ffffff'),('#FF5A4E',['JOGOS MUNDIAIS 2028','PODIUM'],'#ffffff'),('#17C3B2',['PODIUM','TODOS OS ESPORTES'],'#0B1437')]
for r,(bg,t,fg) in enumerate(rows):
    y=r*H; d.rectangle((0,y,W,y+H),fill=bg); x=30; k=0
    while x<W-500 or k<len(t):
        s=t[k%len(t)]; w=d.textlength(s,font=f(96))
        if x+w>W-200: break
        d.text((x,y+4),s,font=f(96),fill=fg); x+=w+40
        for i,c in enumerate([c for c in cols if c!=bg][:3]): tri(x+i*62,y,c,.55)
        x+=3*62+80; k+=1
im.save(P+'ui/placas.png')
