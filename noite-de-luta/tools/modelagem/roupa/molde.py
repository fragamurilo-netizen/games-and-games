"""Molde da camiseta: malha de controle (frente, costas, mangas, gola), medidas do tecido e a subdivisão que alisa o desenho."""
import numpy as np, scipy.sparse as sp, json
import os
D=os.environ.get('PANO','/tmp/pano').rstrip('/')+'/'; M=3.85
def corpo(g=0):
    c=json.load(open(D+f'corpo_{g}.json')); P=np.fromfile(D+f'corpo_{g}_pos.f32','f4').reshape(-1,3)/M
    J={k:np.array(v)/M for k,v in c['juntas'].items()}; return c,P,J
def arco(a_x,a_z,cx,n=2.3,N=4000):
    """superelipse: devolve função comprimento→ponto (x,z), 0 na frente, para +z; e o perímetro"""
    t=np.linspace(0,2*np.pi,N+1); x=cx+a_x*np.sign(np.cos(t))*np.abs(np.cos(t))**(2/n); z=a_z*np.sign(np.sin(t))*np.abs(np.sin(t))**(2/n)
    L=np.concatenate([[0],np.cumsum(np.hypot(np.diff(x),np.diff(z)))]); return (lambda s:np.stack([np.interp(np.mod(s,L[-1]),L,x),np.interp(np.mod(s,L[-1]),L,z)],-1)),L[-1]
def curva(pts,n):
    """n+1 pontos igualmente espaçados numa Catmull-Rom pelos pontos dados"""
    p=np.array(pts,float); q=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]); o=[]
    for i in range(1,len(q)-2):
        for t in np.linspace(0,1,60,endpoint=False):
            a,b,c,d=q[i-1:i+3]; o.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    o.append(p[-1]); o=np.array(o); L=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(o,axis=0),axis=1))]); s=np.linspace(0,L[-1],n+1); return np.stack([np.interp(s,L,o[:,k]) for k in range(3)],1)
def camiseta(NF=12,NS=4,RT=12,RY=6,RS=6,NN=6,hem=-.132,manga=.225,punho=.063,ax=.133,az=.214,cx=.028,longa=0.,abre=0.,cinto=None,decote=None):
    """NF quadros na frente, NS embaixo do braço, RT barra→axila, RY axila→ombro, RS manga, NN no decote
    longa: quanto a manga passa do cotovelo (m). abre: quanto a barra é mais larga que a axila. cinto: (altura, aperto).
    decote: (x, y) do meio da frente, para a gola em V do roupão"""
    yA=.352; arc,C=arco(ax,az,cx); NR=2*NF+2*NS; ds=C/NR; V=[]; nome={}
    def v(key,p):
        if key in nome: return nome[key]
        nome[key]=len(V); V.append(np.array(p,float)); return nome[key]
    # coluna 0 = canto da frente do lado direito (z<0); frente 0..NF, lado esquerdo, costas, lado direito
    s0=-NF/2*ds
    for r in range(RT+1):
        y=hem+(yA-hem)*r/RT
        k=1+abre*(1-r/RT)
        if cinto: k*=1-cinto[1]*np.exp(-((y-cinto[0])/.055)**2)
        for c in range(NR): x,z=arc(s0+c*ds); v(('t',r,c),[cx+(x-cx)*k,y,z*k])
    SP=np.array([.004,.536,.206]); HPS=np.array([.002,.586,.086]); ns=(NF-NN)//2
    def topo(frente):
        meio=np.array([.098,.512,0.]) if frente else np.array([-.062,.572,0.])
        quina=np.array([.064,.542,.066]) if frente else np.array([-.042,.583,.060])
        if frente and decote: meio=np.array([*decote,0.]); quina=np.array([(decote[0]+.030)/2+.012,(decote[1]+.586)/2,.050])
        omb=curva([SP,(SP+HPS)/2+[0,.004,0],HPS],ns); gola=curva([HPS,quina,meio,quina*[1,1,-1],HPS*[1,1,-1]],NN)
        L=np.vstack([omb[:-1],gola,(omb*[1,1,-1])[::-1][1:]]); return L[::-1] # de z<0 para z>0
    for lado,frente in (('f',True),('b',False)):
        base=np.array([V[nome[('t',RT,c)]] for c in (range(NF+1) if frente else [(2*NF+NS-k) for k in range(NF+1)])]) # z<0 → z>0
        tp=topo(frente); mid=np.array([.088 if frente else -.078,.440,.181])
        bordaE=curva([base[-1],mid,SP],RY); bordaD=bordaE*[1,1,-1]
        for i in range(RY+1):
            a=i/RY
            for j in range(NF+1):
                u=j/NF; q=(1-a)*base[j]+a*tp[j]+(1-u)*bordaD[i]+u*bordaE[i]-((1-u)*(1-a)*base[0]+u*(1-a)*base[-1]+(1-u)*a*tp[0]+u*a*tp[-1])
                bulge=np.sin(np.pi*a)*np.cos(np.pi*(u-.5))**.6; q=q+[(.030 if frente else -.022)*bulge,0,0]
                if i==0: k=('t',RT,j if frente else 2*NF+NS-j)
                elif i==RY and (j<=ns or j>=NF-ns): k=('o',j)  # costura do ombro, dos dois lados
                else: k=(lado,i,j)
                v(k,q)
                nome[(lado,i,j)]=nome[k]
    Q=[] # (ids, painel)
    for r in range(RT):
        for c in range(NR): Q.append(([nome[('t',r,c)],nome[('t',r,(c+1)%NR)],nome[('t',r+1,(c+1)%NR)],nome[('t',r+1,c)]],'t'))
    for lado in 'fb':
        for i in range(RY):
            for j in range(NF):
                q=[nome[(lado,i,j)],nome[(lado,i,j+1)],nome[(lado,i+1,j+1)],nome[(lado,i+1,j)]]; Q.append((q if lado=='f' else q[::-1],lado))
    # gola: um anel a mais, para dentro e para cima
    anel=[nome[('f',RY,j)] for j in range(ns,NF-ns+1)]+[nome[('b',RY,j)] for j in range(NF-ns-1,ns,-1)]; P=np.array([V[i] for i in anel]); cen=np.array([.012,.60,0.])
    dentro=[]
    for k,i in enumerate(anel):
        p=V[i]; d=cen-p; d=np.array([d[0],0,d[2]]); d/=np.linalg.norm(d); dentro.append(v(('g',k),p+d*.011+[0,.017,0]))
    for k in range(len(anel)):
        m=(k+1)%len(anel); Q.append(([anel[k],anel[m],dentro[m],dentro[k]],'g'))
    # mangas
    for s,sg in ((0,1),(1,-1)):
        # volta da cava: canto da frente → embaixo → canto de trás → sobe as costas → ombro → desce a frente
        if sg>0: baixo=[nome[('t',RT,NF+k)] for k in range(NS+1)]; jf=NF; jb=NF
        else: baixo=[nome[('t',RT,(2*NF+2*NS-k)%NR)] for k in range(NS+1)]; jf=0; jb=0
        loop=baixo+[nome[('b',i,jb)] for i in range(1,RY+1)]+[nome[('f',i,jf)] for i in range(RY-1,0,-1)]; n=len(loop)
        omb=np.array([.022,.487,.186*sg]); dire=np.array([0.,-.229,.200*sg]); dire/=np.linalg.norm(dire); fim=omb+dire*manga
        cima=np.array([0,.200,.229*sg]); cima/=np.linalg.norm(cima); fr=np.array([1.,0,0])
        if longa:
            # Manga comprida: a linha do meio dobra no cotovelo do corpo médio e os anéis viram com ela.
            cot=np.array([.022,.255,.386*sg]); mao=np.array([.219,.123,.526*sg]); d2=(mao-cot)/np.linalg.norm(mao-cot); lin=curva([omb,(omb+cot)/2,cot,cot+d2*longa/2,cot+d2*longa],RS)
            eixo=[]; c0,f0=cima,fr
            for r in range(RS+1):
                tg=lin[min(r+1,RS)]-lin[max(r-1,0)]; tg/=np.linalg.norm(tg); c0=c0-tg*(c0@tg); c0/=np.linalg.norm(c0); f0=f0-tg*(f0@tg)-c0*(f0@c0); f0/=np.linalg.norm(f0); eixo.append((c0,f0))
        LP=np.array([V[i] for i in loop]); rel=LP-LP.mean(0); ang=np.unwrap(np.arctan2(rel@fr,rel@cima))
        # ângulos do punho igualmente espaçados, com o alto da manga no ombro
        io=loop.index(nome[('o',jf)]); passo=2*np.pi/n*np.sign(ang[-1]-ang[0]); ap=ang[io]*0+(np.arange(n)-io)*passo
        anelf=np.array([fim+punho*(np.cos(t)*cima+np.sin(t)*fr) for t in ap]); topo_=omb+dire*.02+cima*0
        ant=loop
        for r in range(1,RS+1):
            e=r/RS; cent=(1-e)*LP.mean(0)+e*fim; raio=.078*(1-e)+punho*e; ring=np.array([cent+raio*(np.cos(t)*cima+np.sin(t)*fr) for t in ap]); lp=LP+(fim-LP.mean(0))*e; ganho=1.5
            if longa: a_=np.clip(1-e*4,0,1); cent=lin[r]+(LP.mean(0)-lin[0])*a_; ring=np.array([cent+raio*(np.cos(t)*eixo[r][0]+np.sin(t)*eixo[r][1]) for t in ap]); lp=LP+(lin[r]-lin[0]); ganho=3.4
            w=np.clip(e*ganho,0,1); w=w*w*(3-2*w); pos=(1-w)*lp+w*ring; novo=[v(('m',s,r,k),pos[k]) for k in range(n)]
            for k in range(n):
                m=(k+1)%n; q=[ant[k],ant[m],novo[m],novo[k]]; Q.append((q if sg>0 else q[::-1],'e' if sg>0 else 'd'))
            ant=novo
    V=np.array(V); ids=np.array([q for q,_ in Q]); pan=np.array([p for _,p in Q])
    # orientação: normal para fora
    return dict(V=V,Q=ids,P=pan,nome=nome,cfg=dict(NF=NF,NS=NS,RT=RT,RY=RY,RS=RS,NN=NN,NR=NR,ds=ds,ns=ns,longa=longa,cinto=cinto,hem=hem,yA=yA),C=C)
if __name__=='__main__':
    for cfg in ({},dict(NF=16,NS=6,RT=16,RY=8,RS=8,NN=8),dict(NF=10,NS=4,RT=10,RY=5,RS=5,NN=6)):
        g=camiseta(**cfg); V,Q=g['V'],g['Q']; n=np.cross(V[Q[:,1]]-V[Q[:,0]],V[Q[:,3]]-V[Q[:,0]]); cen=V[Q].mean(1)
        print(cfg,len(V),'pontos',len(Q),'quadros volta',round(g['C'],3)); e=np.concatenate([np.linalg.norm(V[Q[:,k]]-V[Q[:,(k+1)%4]],axis=1) for k in range(4)]); print('arestas min %.3f med %.3f max %.3f'%(e.min(),np.median(e),e.max()))
        for p in 'tfbged':
            m=g['P']==p; o=(n[m]*(cen[m]-([0.02,.3,0] if p in 'tfb' else ([.01,.55,0] if p=='g' else [0.02,.40,(.28 if p=='e' else -.28)])))).sum(1); print(p,m.sum(),'para fora',(o>0).mean().round(2),end=' | ')
        print()
