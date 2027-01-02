from cores import *
def razao(k):
    c,al,s=pic(k); I=lin(c); q=np.load(f'/root/work/medidas/std/{k}.npz')['p'][:,:2]; out=[]
    for ctr,ring,eye in ((468,[469,470,471,472],EYES[0]),(473,[474,475,476,477],EYES[1])):
        o=q[ctr]; r=np.mean([np.linalg.norm(q[i]-o) for i in ring]); 
        yy,xx=np.mgrid[int(o[1]-2.6*r):int(o[1]+2.6*r)+1,int(o[0]-3*r):int(o[0]+3*r)+1]
        op=np.zeros(c.shape[:2],'uint8'); cv2.fillPoly(op,[np.round(q[eye]).astype(int)],1)
        R=np.hypot(xx-o[0],yy-o[1])/r; inn=op[yy,xx]>0; v=I[yy,xx]; L=v@LR
        m=inn&(R>.45)&(R<.9)&(yy>o[1]-.35*r)
        w=inn&(R>1.12)&(R<2.2)
        if m.sum()<8 or w.sum()<6: continue
        x=v[m]; l=L[m]; lo,hi=np.percentile(l,[25,80]); a=np.median(x[(l>=lo)&(l<=hi)],0)
        y=v[w]; l=L[w]; b=np.median(y[l>=np.percentile(l,60)],0); out.append(np.concatenate([a/np.maximum(b,.01),a,b]))
    return np.mean(out,0) if out else None
if __name__=='__main__':
    import json
    A=json.load(open('/home/user/games-and-games/noite-de-luta/data/world/atletas_reais.json'))['atletas']
    for k in sys.argv[1:]:
        z=razao(k); print(f'{k:24s}', None if z is None else z[:3].round(2), None if z is None else 'matiz b/r %.2f g/r %.2f'%(z[2]/z[0],z[1]/z[0]), 'ey',(A.get(k) or {}).get('ey'))
