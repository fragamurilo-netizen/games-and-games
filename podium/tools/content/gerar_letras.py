from fontTools.ttLib import TTFont
from fontTools.merge import Merger
import glob,os
RAIZ=os.path.abspath(os.path.join(os.path.dirname(__file__),'..','..'))+'/'; P=RAIZ+'assets/fonts/'
C=glob.glob('/tmp/npm/x_*condensed*/package/files')[0]; B=[d for d in glob.glob('/tmp/npm/x_*/package/files') if d!=C][0]
def conv(d,base,w,st,out):
    fs=[]
    for sub in ('latin','latin-ext'):
        f=TTFont(f'{d}/{base}-{sub}-{w}-{st}.woff2'); f.flavor=None; p=f'/tmp/npm/{base}-{sub}-{w}-{st}.ttf'; f.save(p); fs.append(p)
    try:
        m=Merger().merge(fs); m.save(P+out)
    except Exception as e:
        print('merge',e); TTFont(fs[0]).save(P+out)
conv(C,'barlow-condensed',600,'normal','titulo.ttf')
conv(C,'barlow-condensed',800,'italic','destaque.ttf')
conv(C,'barlow-condensed',700,'normal','numero.ttf')
conv(B,'barlow',500,'normal','texto.ttf')
conv(B,'barlow',700,'normal','texto_forte.ttf')
from PIL import Image,ImageDraw,ImageFont
S=128
im=Image.new('L',(8*S,5*S),0); d=ImageDraw.Draw(im); f=ImageFont.truetype(P+'numero.ttf',150)
for i,ch in enumerate('ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'):
    g=Image.new('L',(300,300),0); gd=ImageDraw.Draw(g); gd.text((100,60),ch,font=f,fill=255); b=g.getbbox(); g=g.crop(b)
    h=S-16; w=min(int(g.width*h/g.height*1.45),S-14); g=g.resize((w,h),Image.LANCZOS)
    im.paste(g,((i%8)*S+(S-w)//2,(i//8)*S+8))
im.save(RAIZ+'assets/ui/letras.png')
