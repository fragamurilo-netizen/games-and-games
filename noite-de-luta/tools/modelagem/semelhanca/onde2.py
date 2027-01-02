"""onde2.py PREFIXO CELL PER nomes... : detalhe da pele por região, e o que acontece se o do boneco só sumir"""
import sys; sys.path.insert(0,'/root/work/scripts')
src=open('/root/work/scripts/onde_detalhe.py').read().split("T={}\nfor i,k")[0]; exec(src)
T={}
for i,k in enumerate(nomes):
    a=load(f'{pre}_{i//per}.png'); y=(i%per)*cell; f=a[y:y+cell,:cell]; r=a[y:y+cell,cell:2*cell]; pf,pr=acha(f),acha(r)
    w=warp(r,pr,pf).astype('f4'); ff=f.astype('f4'); iod=np.linalg.norm(pf[468]-pf[473]); L=iod*.12
    lin=lambda x:np.log(x.clip(1,255)); base=g(lin(w),L); own=lin(w)-base; d=lin(ff)-g(lin(ff),L)
    hull=mk(pf,[list(range(468))],0); todo=cv2.erode(hull,np.ones((3,3))); dist=cv2.distanceTransform((hull>0).astype('u1'),cv2.DIST_L2,5)/iod
    ab=mk(pf,[OE,OD],0); pal=mk(pf,[OE,OD],iod*.13); sb=mk(pf,[SB,SD],iod*.04); bo=mk(pf,[LB],iod*.06); nz=mk(pf,[NZ],iod*.06); partes=np.clip(pal+sb+bo+nz,0,1); pele=np.clip(todo-partes,0,1)
    yy=np.mgrid[:cell,:cell][0]; beira=pele*(dist<.16); dentro=pele*(dist>=.16); testa=dentro*(yy<pf[[105,334],1].mean()); queixo=dentro*(yy>pf[[61,291],1].mean()); boch=np.clip(dentro-testa-queixo,0,1)
    def mix(m,alvo): m=g(m.astype('f4'),max(.6,iod/60))[...,None]; return np.exp(base+own*(1-m)+alvo*m)
    V={'boneco':np.exp(base+own),'pele foto':mix(pele,d),'pele foto 0.5':mix(pele,d*.5),'pele lisa':mix(pele,d*0),'beira foto':mix(beira,d),'beira lisa':mix(beira,d*0),'dentro foto':mix(dentro,d),'dentro lisa':mix(dentro,d*0),'testa foto':mix(testa,d),'bochecha foto':mix(boch,d),'queixo foto':mix(queixo,d),'nariz foto':mix(nz,d),'nariz liso':mix(nz,d*0),'palp foto':mix(pal,d),'palp lisa':mix(pal,d*0),'boca foto':mix(bo,d),'boca lisa':mix(bo,d*0),'sobr foto':mix(sb,d),'sobr lisa':mix(sb,d*0),'tudo foto':mix(np.clip(todo,0,1),d),'tudo menos beira':mix(np.clip(todo-beira,0,1),d)}
    for n,v in V.items(): T.setdefault(n,[]).append(sc(v,k))
if __name__=='__main__': print('  '.join(f'{n} {np.mean(v):.3f}' for n,v in T.items()))
