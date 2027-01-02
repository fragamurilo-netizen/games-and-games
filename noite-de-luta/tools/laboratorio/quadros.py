import numpy as np, sys
raw=np.fromfile(sys.argv[1],dtype='<f4').reshape(-1,320)
i=int(sys.argv[2]); a=int(sys.argv[3]); b=int(sys.argv[4]); st=int(sys.argv[5]) if len(sys.argv)>5 else 2
p=raw[:,10+i*155:10+i*155+51].reshape(-1,17,3)
ex=raw[:,10+i*155+147:10+i*155+155]
for k in range(a,b,st):
    h=p[k,0]; r=ex[k,1:3]
    print(k,"root %.2f %.2f"%tuple(r),"hip %.2f %.2f %.2f"%tuple(h)," ".join("toe%d %.2f %.2f %.2f"%((s,)+tuple(p[k,15+s])) for s in (0,1)),"mat %.2f %.2f"%tuple(raw[k,8:10]))
