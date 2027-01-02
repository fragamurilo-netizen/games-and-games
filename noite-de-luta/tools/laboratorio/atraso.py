import numpy as np, sys
P=np.percentile
for f in sys.argv[1:]:
    raw=np.fromfile(f,dtype='<f4').reshape(-1,320)
    for i in (0,1):
        p=raw[:,10+i*155:10+i*155+51].reshape(-1,17,3); ex=raw[:,10+i*155+147:10+i*155+155]
        com=p[:,0]+(p[:,1]-p[:,0])*0.30
        d=np.hypot(com[:,0]-ex[:,1],com[:,2]-(ex[:,2]+ex[:,5]))
        alt=p[:,15:17,1]; ar=(alt>0.03)
        # passos por segundo e tamanho
        n=0; tam=[]; dur=[]
        for s in (0,1):
            a=ar[:,s]; ini=np.flatnonzero(a[1:]&~a[:-1]); fim=np.flatnonzero(~a[1:]&a[:-1])
            for k in ini:
                e=fim[fim>k]
                if len(e): dur.append((e[0]-k)/60.); tam.append(np.hypot(*(p[min(e[0]+1,len(p)-1),15+s,[0,2]]-p[max(k-1,0),15+s,[0,2]]))*25.974)
            n+=len(ini)
        print("  atraso U p50 %.2f p90 %.2f p99 %.2f | %.1f passos/s, tamanho cm p50 %.0f p90 %.0f, duração p50 %.2f"%(*P(d,[50,90,99]),n/(len(p)/60.),*P(tam,[50,90]),P(dur,50)))
