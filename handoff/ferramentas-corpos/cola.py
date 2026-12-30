import sys
from PIL import Image
ims=[Image.open(p).convert('RGB') for p in sys.argv[2:]]
W,H=450,440; out=Image.new('RGB',(W*4,H*len(ims)))
for r,im in enumerate(ims):
    for k in range(4): out.paste(im.crop(((k%2)*644,(k//2)*444,(k%2)*644+W,(k//2)*444+H)),(k*W,r*H))
out.save(sys.argv[1])
