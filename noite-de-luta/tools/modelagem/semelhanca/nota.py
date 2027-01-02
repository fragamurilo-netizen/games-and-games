"""nota.py PREFIXO CELL PER nomes... : semelhança (rede de reconhecimento) das pranchas de tools/semelhanca_sheet.gd"""
import sys
src=open('/root/work/scripts/semelhanca.py').read().split("def main():")[0]; exec(src)
z=np.load('/root/work/galeria.npz'); G=(z['n'],z['e'])
pre,cell,per=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]); nomes=sys.argv[4:]
V={'frente':[], '3/4':[], 'perfil':[]}
for i,k in enumerate(nomes):
    a=load(f'{pre}_{i//per}.png')
    if a is None: print('sem',k); continue
    y=(i%per)*cell; row=f'{k:22s}'
    for v,nm in enumerate(V):
        c0=a[y:y+cell,(v+1)*cell:(v+2)*cell]; q=cell//2; c0=cv2.copyMakeBorder(c0,q,q,q,q,cv2.BORDER_CONSTANT,value=(60,60,60)); e=embed(c0)
        if e is None: row+=f' {nm}: sem rosto      '; V[nm].append((0,99)); continue
        own,rank,top,bs=nota(e,k,G); V[nm].append((own,rank)); row+=f' {nm}: {own:5.2f} #{rank:<2d} ({top[:12]} {bs:.2f})'
    print(row)
print('MEDIA '+'  '.join(f"{k}: {np.mean([x[0] for x in v]):.3f} 1o {np.mean([x[1]==1 for x in v])*100:.0f}%" for k,v in V.items() if v))
