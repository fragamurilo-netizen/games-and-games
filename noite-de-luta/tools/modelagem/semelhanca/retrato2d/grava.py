import json,re
J='/home/user/games-and-games/noite-de-luta/data/world/'
D=json.load(open(J+'scan_rostos.json')); A=D['atletas']; X=json.load(open('casa.json')); COR=json.load(open('cor.json')); OL=json.load(open('/root/work/olhos.json')); I=json.load(open('v0/info_0.json')); R=json.load(open(J+'atletas_reais.json'))
IRIS=["170F0B","26180F","382315","4A3824","433D2A","40566A","485259"]; no=0
for k,x in X.items():
    if k not in A: no+=1; continue
    a=A[k]; look=I.get(k) or {}; rr=R.get(k) or R.get('atletas',{}).get(k) or {}
    hs=look.get('hs',-9) if look else rr.get('hs',-9); bd=look.get('bd',-9) if look else rr.get('bd',-9)
    c,t=x['type'][0],int(x['type'][1])
    for q in ('hs','bd','c','b','h','f','n','e'): a.pop(q,None)
    if hs>=0: a['hs']=hs
    if bd>=0: a['bd']=bd
    a['c']=x['cap']; a['b']=x['beard']
    cu={'C':10+min(.5,x['couro'])*95,'R':50+min(.6,x['couro'])*65}.get(c,0)
    so=[6,34,16,22,20,10,10,20][t]; 
    a['n']=[round(cu),so,round(100*min(1,max(.55,x.get('fio',0)*1.15)))]
    o=COR.get(k,{})
    if 'cabelo' in o: a['h']=o['cabelo']
    if 'barba' in o: a['f']=o['barba']
    a['e']=IRIS[OL[k]].lower()
json.dump(D,open(J+'scan_rostos.json','w'),separators=(',',':'),ensure_ascii=False); print('sem linha',no)
