import sys
from PIL import Image
o,*f=sys.argv[1:]; n=len(f); c=2 if n>1 else 1; w,h=(800,450) if n>1 else (1280,720); W=Image.new('RGB',(c*w,((n+c-1)//c)*h))
for i,p in enumerate(f):
    try: W.paste(Image.open(p).convert('RGB').resize((w,h)),((i%c)*w,(i//c)*h))
    except Exception as e: print(e)
W.save(o,quality=88)
