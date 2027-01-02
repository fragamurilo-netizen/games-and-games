# Mapa do mundo para o jogo, de Natural Earth 1:50m (domínio público, pelo pacote world-atlas 2.0.2).
# R: distância até a costa (128 é a linha, acima é terra). G: distância até a fronteira mais perto (255 em cima dela).
import json,sys
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt as edt
W,H,S=2048,1024,4
LAT0,LAT1=78.0,-58.0   # corta os polos: nenhuma luta lá
REACH,FENCE=24.0,6.0   # alcance da distância, em pixels do arquivo
def topo(path):
    t=json.load(open(path)); sc,tr=t['transform']['scale'],t['transform']['translate']
    arcs=[]
    for a in t['arcs']:
        x=y=0; o=[]
        for d in a:
            x+=d[0]; y+=d[1]; o.append((x*sc[0]+tr[0],y*sc[1]+tr[1]))
        arcs.append(o)
    return t,arcs
def ring(arcs,ix):
    o=[]
    for i in ix:
        a=arcs[i] if i>=0 else arcs[~i][::-1]
        o+=a if not o else a[1:]
    # Quem cruza a linha da data continua andando para o mesmo lado, em vez de riscar o mapa de ponta a ponta.
    out=[o[0]]; turn=0
    for p,q in zip(o,o[1:]):
        if q[0]-p[0]>180: turn-=360
        elif q[0]-p[0]<-180: turn+=360
        out.append((q[0]+turn,q[1]))
    return out
def px(p,shift=0): return ((p[0]+shift+180)/360*W*S,(LAT0-p[1])/(LAT0-LAT1)*H*S)
def polys(g):
    if g['type']=='GeometryCollection':
        for x in g['geometries']: yield from polys(x)
    elif g['type']=='MultiPolygon': yield from g['arcs']
    elif g['type']=='Polygon': yield g['arcs']
def main():
    src=sys.argv[1]
    t,arcs=topo(src+'/land-50m.json')
    land=Image.new('L',(W*S,H*S),0); d=ImageDraw.Draw(land)
    for p in polys(t['objects']['land']):
        r=[ring(arcs,x) for x in p]
        for shift in (-360,0,360):
            d.polygon([px(q,shift) for q in r[0]],fill=255)
            for h in r[1:]: d.polygon([px(q,shift) for q in h],fill=0)
    t2,arcs2=topo(src+'/countries-50m.json')
    use={}
    for k,g in enumerate(t2['objects']['countries']['geometries']):
        for p in polys(g):
            for r in p:
                for i in r: use.setdefault(i if i>=0 else ~i,set()).add(k)
    bord=Image.new('L',(W*S,H*S),0); db=ImageDraw.Draw(bord)
    for k,v in use.items():
        if len(v)>1:
            pts=[px(z) for z in arcs2[k]]
            for a,b in zip(pts,pts[1:]):
                if abs(a[0]-b[0])<W*S/2: db.line([a,b],fill=255,width=2)
    L=np.asarray(land)>127
    dist=(edt(L)-edt(~L))/S
    B=np.asarray(bord)>127
    fence=edt(~B)/S
    def down(a): return a.reshape(H,S,W,S).mean(axis=(1,3))
    R=np.clip(128+down(dist)/REACH*127,0,255).astype(np.uint8)
    G=np.clip(255-down(fence)/FENCE*255,0,255).astype(np.uint8)
    im=Image.merge('RGB',[Image.fromarray(R),Image.fromarray(G),Image.new('L',(W,H),0)])
    im.save(sys.argv[2],lossless=True,method=6)
    print(im.size,sys.argv[2])

if __name__=='__main__': main()
