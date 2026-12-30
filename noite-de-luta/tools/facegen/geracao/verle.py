import cv2,numpy as np,sys
V=[]
for i in sys.argv[2:]:
    im=cv2.imread(f'/opt/w/prod/ler/{i}.png',-1).astype(float)/255; a=im[...,3:]
    V.append(np.vstack([im[...,:3]*a+(1-a)*np.array(b) for b in ((.05,.05,.05),(.5,.2,.9))]))
v=np.hstack(V); v=cv2.resize(v,None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA); cv2.imwrite(sys.argv[1],(v*255).astype(np.uint8))
