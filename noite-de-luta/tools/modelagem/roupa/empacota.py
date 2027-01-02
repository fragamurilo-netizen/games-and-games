"""empacota.py SAIDA.bin : as malhas da camiseta, o casco do corpo que empurra o pano e as amarras, num arquivo só"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, json, pickle, struct, zstandard
from scipy.spatial import ConvexHull
from molde import corpo, D, M
from gera import NIV, monta
import bloco
NB=json.load(open(D+'bones.json'))+["elbow_l","elbow_r","knee_l","knee_r","radius_l","radius_r"]; BI={n:i for i,n in enumerate(NB)}
B=np.fromfile(D+'bones.i32','i4').reshape(-1,4); W=np.fromfile(D+'weights.f32','f4').reshape(-1,4); T=np.fromfile(D+'tris_body.i32','i4').reshape(-1,3)
n=len(B); cheio=np.zeros((n,len(NB)),'f4')
for k in range(4): np.add.at(cheio,(np.arange(n),B[:,k]),W[:,k])
usa=np.zeros(n,bool); usa[np.unique(T)]=True
c0,P0,J0=corpo(0); c1,P1,J1=corpo(1)
def fib(k):
    i=np.arange(k)+.5; f=np.arccos(1-2*i/k); t=np.pi*(1+5**.5)*i; return np.stack([np.cos(t)*np.sin(f),np.cos(f),np.sin(t)*np.sin(f)],1)
def w(*ns): return sum(cheio[:,BI[x]] for x in ns)
def casco(mask,k=90):
    ids=np.flatnonzero(mask&usa); e=set()
    for P in (P0,P1):
        h=ids[ConvexHull(P[ids]).vertices]; d=fib(k)@P[h].T; e|=set(h[d.argmax(1)])
    return sorted(e)
y0,z0=P0[:,1],np.abs(P0[:,2]); lado=lambda s:(P0[:,2]>0) if s==0 else (P0[:,2]<0)
braco=w('uarm_l','uarm_r','utw_l','utw_r','farm_l','farm_r','ftw_l','ftw_r','hand_l','hand_r','elbow_l','elbow_r','radius_l','radius_r')+cheio[:,24:54].sum(1)
FUNDO=-.50 if 'roupao' in ' '.join(sys.argv[2:]) else -.34 # a coxa vai até onde o pano alcança
G=[]
G.append(('pelvis',casco((w('pelvis')>.35)&(braco<.05)&(y0<.14)&(y0>-.10))))
G.append(('waist',casco((w('waist')>.30)&(braco<.05))))
G.append(('spine',casco((w('spine')>.35)&(braco<.10)&(z0<.215))))
G.append(('chest',casco((w('chest')>.35)&(braco<.15)&(y0<.60)&(z0<.19))))
for s,l in enumerate('lr'):
    G.append((f'clav_{l}',casco((w(f'clav_{l}')>.30)&(braco<.45)&lado(s))))
    a=w(f'uarm_{l}',f'utw_{l}'); G.append((f'uarm_{l}',casco((a>.50)&lado(s),70)))
    G.append((f'farm_{l}',casco((w(f'farm_{l}',f'ftw_{l}')>.6)&lado(s),40)))
    G.append((f'thigh_{l}',casco((w(f'thigh_{l}')>.5)&lado(s)&(y0>FUNDO)&(y0<.02),60)))
G.append(('neck',casco((w('neck')>.3)&(y0<.70),40)))
# a bola do ombro e a dobra do quadril vão no meio do caminho entre os dois ossos
for s,l in enumerate('lr'):
    a=w(f'uarm_{l}',f'utw_{l}'); G.append((f'clav_{l}+uarm_{l}',casco((a>.12)&(a<.90)&lado(s)&(y0>.36),80)))
    a=w(f'thigh_{l}'); G.append((f'pelvis+thigh_{l}',casco((a>.15)&(a<.85)&lado(s)&(y0>-.22)&(y0<.10),50)))
# Na manga comprida o cotovelo e o punho também seguram o pano: sem eles o braço saía pela emenda entre os dois sólidos.
if FUNDO<-.4 or 'moletom' in ' '.join(sys.argv[2:]):
    for s,l in enumerate('lr'):
        a=w(f'uarm_{l}',f'utw_{l}'); b=w(f'farm_{l}',f'ftw_{l}',f'radius_{l}'); e=w(f'elbow_{l}'); cot=np.array([.022,.255,.386*(1-2*s)]); G.append((f'uarm_{l}+farm_{l}',casco(lado(s)&(np.linalg.norm(P0-cot,axis=1)<.085)&(braco>.9),60)))
        G=[(n,casco((w(f'farm_{l}',f'ftw_{l}',f'radius_{l}',f'hand_{l}')>.55)&lado(s)&(braco>.9)&(np.linalg.norm(P0-cot,axis=1)<.34),60)) if n==f'farm_{l}' else (n,c) for n,c in G]
if __name__=='__main__':
    nomes=[g[0] for g in G]; print({g:len(i) for g,i in G}); bl={}
    bl['casco']=('u2' if False else 'i2',np.array(sum([list(i) for _,i in G],[])).astype('<i2')); bl['casco_de']=('i2',np.cumsum([0]+[len(i) for _,i in G])); bl['casco_osso']=('u1',np.array([[BI[x] for x in (g.split('+') if '+' in g else (g,g))] for g in nomes]))
    info={'niveis':{}}; bloco.T['f2']='<f2'
    for k in (sys.argv[2:] or ['celular','medio']):
        R=monta(*NIV[k]); V=R['ctrl']; nm=R['nome']; cfg=R['cfg']; rev={}
        for a,b in nm.items(): rev.setdefault(b,[]).append(a)
        # quanto cada ponto é da manga (0 no tronco, 1 na boca da manga) e de que lado
        man=np.zeros(len(V)); ld=np.zeros(len(V),int)
        for i,ks in rev.items():
            for a in ks:
                if a[0]=='m': man[i]=min(1,a[2]/cfg['RS']*(3.4 if cfg['longa'] else 1.6)); ld[i]=a[1]
        anel=[i for i,ks in rev.items() if any(a[0]=='g' for a in ks)]; gola=[i for i in np.unique(R['cq'][R['cp']=='g'])]; folha=k.split('_')[-1]
        if cfg['cinto']: # o cinto amarrado prende uma fileira na cintura
            rc=round((cfg['cinto'][0]-cfg['hem'])/(cfg['yA']-cfg['hem'])*cfg['RT']); gola+=[nm[('t',rc,c)] for c in range(cfg['NR'])]
        ante=np.zeros(len(V)) # quanto cada ponto da manga comprida já é do antebraço
        if cfg['longa']:
            for i,ks in rev.items():
                for a in ks:
                    if a[0]=='m': u=np.clip((a[2]/cfg['RS']*(.305+cfg['longa'])-.24)/.13,0,1); ante[i]=u*u*(3-2*u)
        # de que pele cada ponto do pano é vizinho: a diferença entre este corpo e o médio passa para o molde, e os ossos dela também
        tr=np.flatnonzero(usa&(braco<.55)&(w('head')<.4)&(P0[:,1]>-.30-(.20 if cfg['hem']<-.2 else 0))); br=np.flatnonzero(usa&(w('uarm_l','uarm_r','utw_l','utw_r')+w('clav_l','clav_r')+(w('farm_l','farm_r','ftw_l','ftw_r','elbow_l','elbow_r','radius_l','radius_r') if cfg['longa'] else 0)>.45))
        LI=np.zeros((len(V),8),int); LW=np.zeros((len(V),8)); BW=np.zeros((len(V),len(NB)))
        for i,p in enumerate(V):
            c=br if man[i]>.3 else (np.union1d(br,tr) if man[i]>0 or p[1]>.42 else tr); c=c[(P0[c,2]*p[2]>0)|(abs(P0[c,2])<.02)] if abs(p[2])>.03 else c
            d=np.linalg.norm(P0[c]-p,axis=1); o=np.argsort(d)[:40]; esc=[o[0]]
            while len(esc)<8: esc.append(max(o,key=lambda a:min(np.linalg.norm(P0[c[a]]-P0[c[e]]) for e in esc)-.6*d[a]))
            g=np.exp(-.5*((d[esc]-d[esc].min())/.030)**2); LI[i]=c[esc]; LW[i]=g/g.sum(); BW[i]=(LW[i][:,None]*cheio[LI[i]]).sum(0)
        q4=np.argsort(-BW,1)[:,:4]; w4=np.take_along_axis(BW,q4,1); w4/=w4.sum(1,keepdims=True)
        bl[k+'_pele']=('i2',LI); bl[k+'_pele_peso']=('f2',LW); bl[k+'_media']=('f4',(LW[...,None]*P0[LI]).sum(1)); bl[k+'_osso']=('u1',q4); bl[k+'_osso_peso']=('f2',w4)
        import os
        cd=os.path.join(os.path.dirname(os.path.abspath(__file__)),f'caido_{k}.f32'); bl[k+'_caido']=('f4',np.fromfile(cd,'<f4').reshape(-1,3) if os.path.exists(cd) and os.path.getsize(cd)==len(V)*12 else np.zeros((len(V),3)))
        # quatro ossos por ponto do desenho, para quem só acompanha o esqueleto
        DW=np.zeros((len(R['I']),len(NB)))
        for c_ in range(16): DW+=np.clip(R['W'][:,c_,:1],0,None)*BW[R['I'][:,c_]]
        dq=np.argsort(-DW,1)[:,:4]; dw=np.take_along_axis(DW,dq,1); dw/=dw.sum(1,keepdims=True); bl[k+'_osso_d']=('u1',dq); bl[k+'_osso_d_peso']=('f2',dw)
        # A barra dobrada de duas agulhas não vira: amarras que pulam uma e duas fileiras, no tronco e na manga
        ar_={}
        for q_ in R['cq']:
            for j in range(4): ar_.setdefault(tuple(sorted((int(q_[j]),int(q_[(j+1)%4])))),[]).append(tuple(int(x) for x in q_))
        def sobe(e,q_): # a aresta oposta do quadrado, na mesma ordem
            o=list(q_); i0=o.index(e[0]); i1=o.index(e[1]); return (o[(i0-1)%4],o[(i1+1)%4]) if (i1-i0)%4==1 else (o[(i0+1)%4],o[(i1-1)%4])
        rija=[]
        for e,l in ar_.items():
            if len(l)!=1 or V[e[0]][1]>.53 and man[e[0]]<=0: continue
            f0=e; q_=l[0]; f1=sobe(f0,q_); n1=[x for x in ar_[tuple(sorted(f1))] if x!=q_]
            if not n1: continue
            f2=sobe(f1,n1[0]); n2=[x for x in ar_[tuple(sorted(f2))] if x!=n1[0]]; rija+=[(f0[0],f2[0],f0[1]),(f0[1],f2[1],f2[0])]
            if n2: f3=sobe(f2,n2[0]); rija+=[(f1[0],f3[0],f1[1])]
        bl[k+'_rija']=('i2',np.array(rija)); print('barra',len(rija))
        K=16; est=np.concatenate([R['I'][...,None],R['W']],-1).astype('f4'); nr=len(est)
        # normal para fora: sinal por carta
        sinal={0:1,1:-1,2:-1,3:1}; sg=np.array([sinal[c] for c in R['carta']])
        uv=np.concatenate([R['uv'],R['carta'][:,None],sg[:,None]],1).astype('f4')
        bl[k+'_ponto']=('f4',V); bl[k+'_ante']=('f4',ante); bl[k+'_manga']=('f4',np.stack([man,ld],1)); bl[k+'_quadro']=('i2',R['cq']); bl[k+'_preso']=('i2',np.array(sorted(anel))); bl[k+'_gola']=('i2',np.array(sorted(gola)))
        # quanto cada ponto do desenho dista da costura da gola, da cava, da barra e da costura do ombro: 255 = 6,4 cm
        from scipy.spatial import cKDTree
        d0=(V[R['I']]*R['W'][...,:1]).sum(1); ct=R['carta']
        # pontos do desenho que moram em duas cartas são a costura; aresta de um triângulo só é a barra
        chave={}; 
        for i,pt in enumerate(np.round(d0,6)): chave.setdefault(tuple(pt),[]).append(i)
        grupo=np.zeros(len(d0),int)
        for g_,(kk,l) in enumerate(chave.items()): grupo[l]=g_
        cartas=[set() for _ in chave]; ss=[[] for _ in chave]
        for i in range(len(d0)): cartas[grupo[i]].add(int(ct[i])); ss[grupo[i]].append((int(ct[i]),R['uv'][i,0],R['uv'][i,1]))
        tri=R['tri']; ar=np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]); ga=np.sort(grupo[ar],1); u_,inv,con=np.unique(ga,axis=0,return_inverse=True,return_counts=True); solta=con[inv.ravel()]==1
        def fio(f): # arestas cujos dois pontos obedecem a f
            m=np.array([f(k) for k in range(len(chave))]); e=ar[m[grupo[ar]].all(1)]; p=[d0[e[:,0]]*(1-t)+d0[e[:,1]]*t for t in np.linspace(0,1,9)]; return cKDTree(np.concatenate(p))
        borda=ar[solta]; bt=lambda c:cKDTree(np.concatenate([d0[borda[:,0]][c(borda[:,0])]*(1-t)+d0[borda[:,1]][c(borda[:,0])]*t for t in np.linspace(0,1,9)]))
        def emenda(k): l=[x for x in ss[k] if x[0]==0]; return any(abs(a[1]-b[1])>.05 and abs(abs(a[1]-b[1])-R['C'])>.01 for a in l for b in l)
        gola=fio(lambda k:0 in cartas[k] and 1 in cartas[k]); cava=fio(lambda k:0 in cartas[k] and (2 in cartas[k] or 3 in cartas[k])); ombro=fio(emenda)
        b0=bt(lambda i:ct[i]==0); b2=bt(lambda i:ct[i]>=2); b1=bt(lambda i:ct[i]==1)
        dist=np.stack([gola.query(d0)[0],cava.query(d0)[0],np.where(ct==0,b0.query(d0)[0],np.where(ct==1,b1.query(d0)[0],b2.query(d0)[0])),ombro.query(d0)[0]],1); dist[ct==1,1]=1; dist[ct==1,3]=1; dist[ct>=2,3]=1
        bl[k+'_costura']=('u1',np.clip(dist/.064*255+.5,0,255))
        bl[k+'_peso']=('f2',est); bl[k+'_uv']=('f4',uv); bl[k+'_tri']=('i2',R['tri']); info['niveis'][k]=[len(V),nr,len(R['tri']),round(float(R['C']),4)]
        print(k,info['niveis'][k])
    bloco.T['f2']='<f2'
    juntas={g:{j:[round(float(x),5) for x in J[j]] for j in ('neck','l-shoulder','l-elbow','l-upper-leg','spine-1','spine-3','l-clavicle','head')} for g,J in (('0',J0),('1',J1))}
    nomes={'niveis':info['niveis'],'juntas':juntas,'volta':None}
    # medidas do corpo médio em cinco alturas: pontos extremos de cada lado, para o molde crescer com o atleta
    def extremos(y,t=.022):
        q=np.flatnonzero(usa&(braco<.12)&(abs(y0-y)<t)); return [int(q[P0[q,0].argmax()]),int(q[P0[q,0].argmin()]),int(q[P0[q,2].argmax()]),int(q[P0[q,2].argmin()])]
    bl['regua']=('i2',np.array([extremos(y) for y in (-.05,.06,.17,.28,.38,.47,.56)])); nomes['alturas']=[-.05,.06,.17,.28,.38,.47,.56]
    bl['regua_media']=('f4',np.array([[P0[i] for i in e] for e in bl['regua'][1]]))
    bl['ruga']=('u1',np.load(D+'ruga.npy'))
    print('tamanho',bloco.grava(sys.argv[1],nomes,bl)//1024,'KB')
