"""folha.py SAIDA CELL pasta1,pasta2 nomes..."""
import sys; from PIL import Image
o,c,d,n=sys.argv[1],int(sys.argv[2]),sys.argv[3].split(','),sys.argv[4:]
import os
per=max(1,1600//(c*(len(d)+1))); W=(len(d)+1)*c*per; H=-(-len(n)//per)*c; s=Image.new('RGB',(W,H),(51,55,62))
for i,k in enumerate(n):
    for j,f in enumerate(['/root/work/std/%s.png'%k]+['/root/work/r2d/%s/%s.png'%(x,k) for x in d]):
        if not os.path.exists(f): continue
        a=Image.open(f).convert('RGBA').resize((c,c),Image.LANCZOS); s.paste(a,((i%per*(len(d)+1)+j)*c,i//per*c),a)
s.save(o)
