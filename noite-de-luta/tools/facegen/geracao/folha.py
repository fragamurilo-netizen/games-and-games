"""folha.py saida.png lado colunas arq... : prancha"""
import sys; from PIL import Image, ImageDraw
s,c=int(sys.argv[2]),int(sys.argv[3]); fs=sys.argv[4:]
W=Image.new('RGB',(c*s,-(-len(fs)//c)*s),(40,42,48)); d=ImageDraw.Draw(W)
for k,f in enumerate(fs):
    i=Image.open(f); i=i.convert('RGBA').resize((s,s),Image.LANCZOS); W.paste(i,((k%c)*s,k//c*s),i); d.text(((k%c)*s+4,k//c*s+4),f.split('/')[-1][:-4],fill=(255,60,60))
W.save(sys.argv[1])
