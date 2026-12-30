#!/usr/bin/env bash
# junta.sh SAIDA.jpg largura a.png b.png ... (uma linha por imagem)
/tmp/cp/venv/bin/python - "$@" <<'P'
import sys
from PIL import Image
out,w=sys.argv[1],int(sys.argv[2]);im=[Image.open(f).convert('RGB') for f in sys.argv[3:]]
W=max(i.width for i in im);c=Image.new('RGB',(W,sum(i.height for i in im)));y=0
for i in im: c.paste(i,(0,y));y+=i.height
if w<W: c=c.resize((w,c.height*w//W),3)
c.save(out,quality=91)
P
