import json,numpy as np,sys
J='/home/user/games-and-games/noite-de-luta/data/world/scan_rostos.json'; D=json.load(open(J)); A=D['atletas']
z=np.load(sys.argv[1]+'_molde.npz'); k=z['k']; F=z['foto']/255.; R=z['ret']/255.
m=np.zeros((160,160),bool)
for x0,x1,y0,y1 in [(.30,.42,.44,.53),(.58,.70,.44,.53),(.38,.62,.24,.30),(.47,.53,.38,.48)]: m[int(y0*160):int(y1*160),int(x0*160):int(x1*160)]=1
m&=z['ok']; f=np.median(F[:,m],1); r=np.median(R[:,m],1); q=f/np.maximum(r,.02); print('razao media',q.mean(0),q.std(0))
for i,n in enumerate(k):
    n=str(n)
    if n not in A: continue
    t=np.array([int(A[n].get('t','b37b65')[j:j+2],16)/255 for j in (0,2,4)]) if 't' in A[n] else r[i]
    t=np.clip(t*np.clip(q[i],.6,1.6)**float(sys.argv[2]),.03,.96); A[n]['t']=''.join('%02x'%round(v*255) for v in t)
if len(sys.argv)>3:
    c=z['cor']/255.; ok=c[:,3]>0; q=c[:,:3]/np.maximum(c[:,3:],.03); print('cabelo',q[ok].mean(0),q[ok].std(0))
    for i,n in enumerate(k):
        n=str(n)
        if n in A and ok[i] and 'h' in A[n]:
            t=np.array([int(A[n]['h'][j:j+2],16)/255 for j in (0,2,4)]); qi=np.clip(q[i],.55,1.9); t=np.clip(t*qi**.8,.03,.95); A[n]['h']=''.join('%02x'%round(v*255) for v in t)
    c=z['bc']/255.; ok=c[:,3]>0; q=c[:,:3]/np.maximum(c[:,3:],.03); print('barba',q[ok].mean(0),q[ok].std(0))
    for i,n in enumerate(k):
        n=str(n)
        if n in A and ok[i] and 'f' in A[n]:
            t=np.array([int(A[n]['f'][j:j+2],16)/255 for j in (0,2,4)]); t=np.clip(t*np.clip(q[i],.6,1.9)**1.2,.03,.9); A[n]['f']=''.join('%02x'%round(v*255) for v in t)
json.dump(D,open(J,'w'),separators=(',',':'),ensure_ascii=False)
