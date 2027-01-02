import sys; sys.path.insert(0,'/root/work/r2d'); from banco import *
from multiprocessing import Pool
S=256; W='/root/work/'
ROT=json.load(open(W+'rotulos_final.json')); PT=json.load(open(W+'pontos.json')); K=sorted(ROT)
C=canon*S/1024
T478=tri[(tri<478).all(1)]
HI=[i for i,p in enumerate(P) if 'cabelo' in p]; BI=[i for i,p in enumerate(P) if 'barba' in p]
HA={i:full(P[i]['cabelo'],S) for i in HI}; BA={i:full(P[i]['barba'],S) for i in BI}
CROWS=[11,20,45,50,53,65,71,79,89,100,106,108,119,64,104]; RIDGE=[40,42,46,49,52,63,72,75,98,110,136,130,149,12,122,69,14,32]
CURL=[3,15,95,96,114,143,144,151,4,60,33,21,155,13]; CRESP=[7,39,58,94,115,123,147,141,140,68,82,102,87,76,90,17]; AFRO=[134,162,25,29,7]
LONG=[131,135,156,157,161,163,154,148,126,129,132]; 
KIND={'S':('liso',), }
def kind_gap(c,i,fem):
    f=P[i]['fem']; t=P[i]['cabeleira']; g=0.
    if f!=fem: g+=.10 if (c in 'NDLB' or (fem and c in 'SPTFXK')) else .30
    crow=i in CROWS; ridge=i in RIDGE; curl=i in CURL; cres=i in CRESP; afro=i in AFRO; lng=i in LONG
    if c=='N': g+=0 if crow else .30
    elif crow: g+=.25
    if c=='D': g+=0 if i in (126,132,87,82) else .2
    if c=='M': g+=0 if ridge else .25
    elif ridge: g+=.22
    if c in 'XA': g+=0 if (cres or afro) else .22
    elif cres and c in 'SPTFLBU': g+=.12
    if c=='K': g+=0 if curl or (fem and i in (21,33,156)) else .16
    elif i in (143,144,15,3,156): g+=.10 if c!='X' else .05
    if i in (21,33) and c not in 'K': g+=.10
    if fem and c in 'SPTF': g+=-.08 if i in (31,32,19) else (.12 if i in CROWS or P[i]['cabeleira'].get('tipo')=='preso' else 0)
    if fem and c in 'SPTF' and P[i]['fem'] and t['tex'] in ('tranca','locs'): g+=.08
    if c in 'ST' and i in (3,151,15,95): g+=.05
    if c in 'LU': g+=0 if lng else .12
    elif lng and c!='D' and not (c in 'FT' and i in (148,129)): g+=.12
    if c=='B': g+=.0 if (f and fem) or i in (133,138,142,150,142) else .10
    return g
def warp(a,A): return cv2.warpAffine(a,A[:2],(S,S),flags=cv2.INTER_AREA,borderMode=cv2.BORDER_REPLICATE)
def um(k):
    ph=cv2.imread(W+'std/'+k+'.png',-1); p=np.array(PT[k]['p'],'f4')[:,:2]; sg=np.load(W+'seg/'+k+'.npz')['m'].astype('f4')
    fem=bool(FEM.get(k,0)); c,t=ROT[k][0],int(ROT[k][1])
    X=np.c_[p[:468],np.ones(468)]; A=np.linalg.lstsq(X,C[:468],rcond=None)[0].T.astype('f4')   # afim: foto->molde
    hr=cv2.resize(sg[1],(512,512))/255.; 
    al=ph[...,3]/255. if ph.shape[2]==4 else np.ones((512,512))
    m=warp((hr*al).astype('f4'),A); ok=np.ones((S,S),'f4'); ok[int(.66*S):]=0.25
    hole=cv2.fillConvexPoly(np.zeros((S,S),'u1'),cv2.convexHull(C[:468].astype('i4')),1); low=(np.mgrid[:S,:S][0]>C[1,1])&(hole>0); m[low]=0
    y=cv2.cvtColor(ph[...,:3],cv2.COLOR_BGR2GRAY).astype('f4')/255; Y=warp(y,A)
    res={'k':k}
    if c in 'CR': res['cap']=-1; res['hs']=[]
    else:
        L=[]
        for i in HI:
            d=HA[i][...,3]/255.; inter=(np.minimum(m,d)*ok).sum(); un=(np.maximum(m,d)*ok).sum()+1e-3
            L.append((1-inter/un+kind_gap(c,i,fem)+.05*abs(ton(k)-np.mean(P[i]['cor'])),i))
        L.sort(); res['cap']=L[0][1]; res['hs']=[(round(float(a),2),b) for a,b in L[:4]]
    q=p[:468]; skin=np.median([y[int(np.clip(q[j,1],0,511)),int(np.clip(q[j,0],0,511))] for j in (50,280,118,347,101,330)])
    sc=np.zeros((S,S),'u1'); sc[int(.06*S):int(.20*S),int(.36*S):int(.64*S)]=1; res['couro']=float(np.clip(1-Y[sc>0].mean()/max(.05,skin),0,1)); res['pele']=float(skin)
    # barba
    res['bd']=[]; res['beard']=-1
    if not fem and t>=2:
        sel={2:[13,60,97,112,54],3:[7,17,44,58,90,74,130,133,146,115,94,152],4:[3,5,11,16,37,40,42,43,62,77,80,91,96,108,110,129,132,139,140,141,149,151,154,155,61,38,114],5:[6,10,95,42,61,114,127,128,129,138,143,11,108,80,16],6:[10,126,127,138],7:[11,61,10]}[t]
        # escuro da barba no molde, por malha
        q=p[:468]; src=np.zeros((S,S),'f4')
        skin=np.median([y[int(np.clip(q[j,1],0,511)),int(np.clip(q[j,0],0,511))] for j in (50,280,118,347,101,330)])
        D=np.clip(1-Y/max(.05,skin),0,1); D=cv2.GaussianBlur(D,(0,0),2); lipz=cv2.fillPoly(np.zeros((S,S),'u1'),[C[[61,185,40,39,37,0,267,269,270,409,291,375,321,405,314,17,84,181,91,146]].astype('i4')],1)
        zone=(hole>0)&(np.mgrid[:S,:S][0]>C[2,1]+1)&(lipz==0)
        d=D[zone]; L=[]
        for i in sel:
            b=cv2.GaussianBlur(BA[i][...,3]/255.,(0,0),2)[zone]; e=b*(1-.35*min(.9,np.mean(P[i]['pelos']['luz'])*2)); kk=np.clip((e*d).sum()/max(1e-3,(e*e).sum()),.3,1.1)
            L.append((float(np.sqrt(((d-kk*e)**2).mean())/max(.05,np.sqrt((d**2).mean()))),i,float(kk)))
        L.sort(); res['beard']=L[0][1]; res['bd']=[(round(a,2),b) for a,b,_ in L[:4]]; res['fio']=L[0][2]
    res['type']=c+str(t); return res
def ton(k): return TOM.get(k,.5)
TOM=json.load(open('/root/work/r2d/tom.json')); FEM=json.load(open('/root/work/r2d/fem.json'))
for k_,v_ in json.load(open('/home/user/games-and-games/noite-de-luta/data/world/scan_rostos.json'))['atletas'].items():
    if k_ not in FEM and 'p' in v_: FEM[k_]=int(P[v_['p'][0]]['fem'])
if __name__=='__main__':
    with Pool(4) as p: r=p.map(um,K,chunksize=8)
    json.dump({x['k']:x for x in r},open('/root/work/r2d/casa.json','w'))
    for k in ['alex-pereira','conor-mcgregor','weili-zhang','charles-oliveira','jon-jones','sean-omalley','israel-adesanya','max-holloway','khabib-nurmagomedov','ilia-topuria','amanda-nunes','valentina-shevchenko','dustin-poirier','merab-dvalishvili']:
        x=[y for y in r if y['k']==k]; print(k,x and (x[0]['type'],x[0]['cap'],x[0]['hs'],x[0]['beard'],x[0]['bd']))
