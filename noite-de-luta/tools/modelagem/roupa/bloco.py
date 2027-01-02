"""bloco.py ARQUIVO.bin [NOME=ARQ.npy:tipo ...] [-NOME] : põe, troca ou tira blocos do arquivo de medidas (CPL1)"""
import sys, json, struct, numpy as np, zstandard
T={'u1':'u1','i1':'i1','i2':'<i2','f4':'<f4','i4':'<i4'}
def abre(f):
    b=open(f,'rb').read(); assert b[:4]==b'CPL1'; h,cru,z=struct.unpack('<3i',b[4:16]); info=json.loads(b[16:16+h]); dados=zstandard.ZstdDecompressor().decompress(b[16+h:16+h+z],max_output_size=cru); nomes=info.pop('nomes'); return nomes,info,dados
def le(f,nome):
    _,i,d=abre(f); t,s,at=i[nome]; return np.frombuffer(d,T[t],int(np.prod(s)),at).reshape(s)
def grava(f,nomes,bl):
    b=bytearray(); h={'nomes':nomes}
    for n,(t,a) in bl.items():
        while len(b)%4: b+=b'\0'
        h[n]=[t,list(a.shape),len(b)]; b+=np.ascontiguousarray(a.astype(T[t])).tobytes()
    h=json.dumps(h,ensure_ascii=False,separators=(',',':')).encode(); z=zstandard.ZstdCompressor(level=19,write_content_size=True).compress(bytes(b))
    open(f,'wb').write(b'CPL1'+struct.pack('<3i',len(h),len(b),len(z))+h+z); return 16+len(h)+len(z)
def muda(f,novos={},tira=()):
    nomes,info,d=abre(f); bl={n:(t,np.frombuffer(d,T[t],int(np.prod(s)),at).reshape(s)) for n,(t,s,at) in info.items() if n not in tira}; bl.update(novos); return grava(f,nomes,bl)
if __name__=='__main__':
    f=sys.argv[1]
    if len(sys.argv)==2: print({k:v[:2] for k,v in abre(f)[1].items()})
    else:
        nv={};ti=[]
        for a in sys.argv[2:]:
            if a[0]=='-': ti.append(a[1:])
            else: n,r=a.split('='); p,t=r.rsplit(':',1); nv[n]=(t,np.load(p))
        print(round(muda(f,nv,ti)/1024),'KB')
