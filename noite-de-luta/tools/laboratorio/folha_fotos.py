# Junta fotos numa folha. Uso: python3 tools/laboratorio/folha_fotos.py SAIDA.jpg COLUNAS ESCALA [crop=x0,y0,x1,y1] fotos...
import sys, glob
from PIL import Image, ImageDraw
out=sys.argv[1]; cols=int(sys.argv[2]); scale=float(sys.argv[3]); files=sys.argv[4:]
crop=None
if files and files[0].startswith('crop='):
    crop=tuple(int(v) for v in files.pop(0)[5:].split(','))
ims=[]
for f in files:
    im=Image.open(f).convert('RGB')
    if crop: im=im.crop(crop)
    im=im.resize((int(im.width*scale),int(im.height*scale)),Image.LANCZOS)
    d=ImageDraw.Draw(im); d.text((4,4),f.split('/')[-1][:-4],fill=(255,255,0))
    ims.append(im)
w,h=ims[0].size
rows=(len(ims)+cols-1)//cols
s=Image.new('RGB',(w*cols,h*rows))
for i,im in enumerate(ims): s.paste(im,((i%cols)*w,(i//cols)*h))
s.save(out,quality=90)
print(s.size)
