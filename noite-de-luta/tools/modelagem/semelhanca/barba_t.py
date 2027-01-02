"""Textura do pelo: contraste fino do logaritmo, para separar barba de sombra."""
from pele2 import *
def textura(I,A):
    L=np.log(np.clip(I@lw,.004,None)+.02*(A@lw)).astype('f4')
    hp=L-cv2.GaussianBlur(L,(0,0),3.0); return np.sqrt(cv2.GaussianBlur(hp*hp,(0,0),5.0))
if __name__=='__main__':
    ims=[]
    for k in sys.argv[2:]:
        o=le(k); e=pele(k,o); t=textura(o['I'],e['A'])
        f=lambda m: cv2.applyColorMap((np.clip(m,0,1)*255).astype('uint8'),cv2.COLORMAP_VIRIDIS)
        l2=np.exp(np.log(np.clip(e['l'],.012,3))-(e['F']@lw))
        ims.append(np.vstack([ver(e)[1],f(t/.35),f(l2/1.3),f(e['beard'])]))
    cv2.imwrite(sys.argv[1],cv2.resize(np.hstack(ims),None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA))
