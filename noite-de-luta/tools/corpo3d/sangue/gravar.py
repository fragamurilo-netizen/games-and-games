"""Junta os mapas em data/corpo3d/sangue.bin, com reduções que não apagam o filete fino."""
import numpy as np, json, os, struct, gzip, sys
O=os.environ.get('SANGUE_TMP','/tmp/sangue')+'/'
def reduz(a,ks):
    """a: H,W,C em 0..1; ks: por canal, quanto a redução puxa para o menor valor (o molhado) do grupo."""
    niv=[a]
    while min(niv[-1].shape[:2])>1:
        p=niv[-1]; h,w=p.shape[:2]; q=p[:h//2*2,:w//2*2].reshape(h//2,2,w//2,2,-1)
        m=q.mean((1,3)); mn=q.min((1,3)); n=len(niv)-1
        k=np.array(ks)*[.80,.62,.42,.25,.12][min(n,4)]
        niv.append(m-(m-mn)*k)
    return niv
def pot(a,W,H):
    from PIL import Image
    return np.stack([np.asarray(Image.fromarray((a[...,k]*255).astype(np.uint8)).resize((W,H),Image.LANCZOS))/255. for k in range(a.shape[2])],-1)
L={k:np.load(O+k+'.npy')/255. for k in 'ABCDEF'}
L['E']=L['E'][...,:2]
itens=[('correr','A',(1,1,1,1)),('deitado','B',(1,1,1,1)),('ferida','C',(.7,.5,.5,1)),('roxo','D',(0,0,0,0)),('raspado','E',(.6,0)),('tronco','F',(1,1,.5,0))]
toc={}; blob=b''
for nome,k,ks in itens:
    a=L[k]; 
    if k=='D': a=a[::2,::2]
    b=b''.join(np.clip(np.round(m*255),0,255).astype(np.uint8).tobytes() for m in reduz(a,ks))
    toc[nome]=[a.shape[1],a.shape[0],a.shape[2],len(blob),len(b)]; blob+=b
cab=json.dumps(toc).encode(); raw=b'NLS1'+struct.pack('<I',len(cab))+cab+blob
d=gzip.compress(raw,9,mtime=0); p=sys.argv[1]; open(p,'wb').write(d); print(p,len(raw)//1024,'KB cru',len(d)//1024,'KB', {k:v[:3] for k,v in toc.items()})
