"""Ajusta o retrato a cada lutador real e grava so os numeros.
  11_scan.py banco            miniaturas dos doadores (refaca se o banco mudar)
  11_scan.py mede R M [lista] mede os atletas de resto R na divisao por M
  11_scan.py junta            escreve data/world/scan_rostos.json
As fotos ficam em SCAN, no computador de quem prepara, e nunca no jogo."""
import sys
from scan_base import *
import base64
# Conferidos na foto: o ajuste tinha escolhido um corte com os lados raspados que o atleta nao usa.
CORTES={148:"abdi-iniestra marat-gafurov tanner-boser yusaku-nakamura andrew-sanchez hyuma-yasui luke-riley yuma-kurooka jean-alexander-romano",
    78:"abdullah-sultani anton-yanchev chersi-dudaev dmitry-klimov donghun-choi eriglent-prizreni paulo-victor-santos-silva davlatmand-chuponov ibragim-magomedov kamil-magomedov karen-ghazaryan saul-tijerina tae-young-yoon",
    8:"akhmad-gasanov rony-henrique erson-yamamoto takahiro-ashida",
    62:"baissangour-chamsoudinov jakub-batfalsky kacper-fornalski lukasz-rajewski mantas-kondratavicius mikhail-dolgov moritz-merten igor-zhirkov",
    95:"kacper-matyszewski karim-henniene lucas-seibert tom-mullen",
    44:"maheshate-hayisaer murtazali-magomedov",
    1:"viet-anh-do",
    143:"eric-nolan melsik-baghdasaryan",
    145:"hassan-shaaban",
    131:"cam-nelson ryan-kuse",
    55:"claudio-puelles mamoru-uoi",
    129:"jarno-errens",
    153:"taisei-nishitani",
    116:"brajan-przysiwek tomasz-romanowski wojciech-janusz leo-brichta",
    147:"khanyo-maqam",
    71:"leidiane-fernandes"}


def banco():
    PEL=[];CAB=[];BAR=[];EMB=[];LUM=[];SEG=[]
    rb=cv2.resize(cam.regiao_barba(M),(N,N),interpolation=cv2.INTER_AREA)
    for a,i in enumerate(IDS):
        le=lambda s:cv2.resize(cv2.imread(f'{W}/cam/{i}_{s}.png',-1),(N,N),interpolation=cv2.INTER_AREA) if os.path.exists(f'{W}/cam/{i}_{s}.png') else np.zeros((N,N,4),np.uint8)
        pk=importlib.import_module('6_empacota'); PEL.append(le('pele'));CAB.append(np.zeros((N,N,4),np.uint8) if i in fontes.SEM_CABELO else pk.arredonda_topo(le('cabelo')));BAR.append(pk.apara_barba(le('barba')) if os.path.exists(f'{W}/cam/{i}_barba.png') and i not in fontes.SEM_BARBA else np.zeros((N,N,4),np.uint8))
        im=cv2.imread(f'{W}/seg/{i}.png',-1); al=im[...,3:]/255.; im=(im[...,:3]*al+150*(1-al)).astype(np.uint8)
        s=np.load(f'{W}/seg/{i}.npz'); p=s['p']; EMB.append(embute([im],[p[CINCO,:2]])[0])
        LUM.append(desdobra(im,FO[a])); SEG.append(desdobra(s['seg'],FO[a],cv2.INTER_NEAREST))
    np.savez(SCAN+'/banco.npz',ids=IDS,pel=np.stack(PEL),cab=np.stack(CAB),bar=np.stack(BAR),emb=np.stack(EMB),im=np.stack(LUM),seg=np.stack(SEG),rb=rb)
    e=np.stack(EMB); s=e@e.T; np.fill_diagonal(s,0); print(len(IDS),s.max(1).mean(),s.mean())


def mede(r,m,so):
    from scan_ajuste import ELE,scan,monta,medidas,erro
    if not os.path.exists(SCAN+'/formas.npz'): sys.exit('rode 10_formas.py antes')
    F2=dict(np.load(SCAN+'/formas.npz')); IX={str(k):i for i,k in enumerate(F2['ks'])}
    os.makedirs(SCAN+'/r',exist_ok=True); os.makedirs(SCAN+'/v',exist_ok=True)
    ks=sorted(ELE,key=lambda k:-ELE[k]['nivel'])
    cod=lambda v:base64.b64encode(np.round(v*48).clip(-127,127).astype(np.int8).tobytes()).decode()
    for n,k in enumerate(ks):
        if n%m!=r or (so and k not in so): continue
        o=SCAN+f'/r/{k}.json'
        if os.path.exists(o) and not so: continue
        e=ELE[k]; d=None
        try:
            if os.path.exists(SCAN+f'/m/{k}.npz'):
                a=scan(k,e['fem'])
                if a['erro']<14 and abs(a['giro'])<38:
                    d=dict(v=cod(a['v']),p=[int(x) for x in a['parts']],s=round(a['s'],3),e=round(a['erro'],1),g=round(float(a['giro']),1))
                    hx=lambda c:'%02x%02x%02x'%tuple(int(round(float(np.clip(x,0,1))*255)) for x in np.asarray(c)[::-1])
                    d['t']=hx(a['tom'])
                    sabe=e.get('sabe',[True,True])
                    if a['cabelo']>=0 and (e['cut'] or not sabe[0]) and k!='alex-pereira': d.update(c=int(a['cabelo']),hs=e['hs'],sc=round(float(a['scab'][0]),3),h=hx(a['ccab']))
                    elif a['cabelo']<0: d.update(hs=e['hs'],h=hx(a['cbar'] if a['barba']>=0 else a['ccab']))
                    if not sabe[0] and a['cabelo']<0: d['c']=-1
                    if not sabe[1] and not e['fem'] and a['barba']<0: d['b']=-1
                    if a['barba']>=0: d.update(b=int(a['barba']),bd=e['bd'],f=hx(a['cbar']))
                    cv2.imwrite(SCAN+f'/v/{k}.jpg',np.hstack([cv2.resize(a['im'],(256,256),interpolation=cv2.INTER_AREA),monta(a['parts'],a['f'],a['tom'],a['cabelo'],a['ccab'],a['barba'],a['cbar'],0.,a.get('olho'),a['raspa'])]))
            if d is None and k in IX:
                i=IX[k]
                if abs(F2['yaw'][i])<32 and F2['E0'][i]<25:
                    v,f=medidas(F2['T'][i],giro=F2['yaw'][i]+(6 if F2['larg'][i]<45 else 0)); er=erro(F2['T'][i],f)
                    if er<14: d=dict(v=cod(v),e=round(er,1),g=round(float(F2['yaw'][i]),1))
        except Exception as x: print(k,repr(x),flush=True); continue
        if d is not None:
            if e['edit']: d['ed']=1
            json.dump(d,open(o,'w'))


def junta():
    from scan_ajuste import ELE,HUES
    rgb=lambda h:np.array([int(h[i:i+2],16) for i in(0,2,4)])/255; hexa=lambda c:'%02x%02x%02x'%tuple(int(round(float(np.clip(x,0,1))*255)) for x in c); lu=np.array([.299,.587,.114])
    def confere(k,d):
        # luz colorida ou foto em preto e branco: a pele fica na faixa de pele de verdade
        c=rgb(d['t']); l=float(c@lu); m=np.array([np.interp(l,[t[0] for t in HUES],[t[j] for t in HUES]) for j in(1,2,3)]); r=c/l/m
        solta=.05 if os.path.exists(SCAN+f'/fotos/{k}.png') else .025
        c=np.clip(r,1-solta,1+solta)*m; d['t']=hexa(c*l/float(c@lu))
        # couro aparecendo entre os fios curtos le como cabelo grisalho
        if 'h' in d and ELE[k]['idade']<40:
            h=rgb(d['h']); f=rgb(d['f']) if 'f' in d else h
            if h@lu>.2 and h.max()-h.min()<.13 and f@lu<.7*(h@lu): d['h']=hexa(f)
    FIX={'pescoco','papada','orelha_tam','orelha_lobulo'}
    ks=sorted(os.listdir(SCAN+'/r')); A={}
    for f in ks:
        d=json.load(open(SCAN+'/r/'+f)); [d.pop(x,None) for x in('s','e','g','sc')]; 't' in d and confere(f[:-5],d); A[f[:-5]]=d
    for c,l in CORTES.items():
        for k in l.split(): A[k]['c']=c
    json.dump(dict(_doc="Ajuste da malha do retrato a cada lutador real: so numeros (tools/retratos_hd/11_scan.py). v = medidas em base64 (int8/48), p = doadores de pele, olhos, nariz e boca, c = cabelo, b = barba, hs/bd = corte e barba da ficha em que c e b valem.",versao=1,medidas=[n for n in NOM if n not in FIX],atletas=A),open(JOGO+'/data/world/scan_rostos.json','w'),separators=(',',':'),ensure_ascii=False)
    print(len(A),sum('p' in d for d in A.values()),sum('c' in d for d in A.values()),sum('b' in d for d in A.values()),os.path.getsize(JOGO+'/data/world/scan_rostos.json'))


if __name__=='__main__':
    q=sys.argv[1] if len(sys.argv)>1 else ''
    if q=='banco': banco()
    elif q=='mede': mede(int(sys.argv[2]),int(sys.argv[3]),sys.argv[4].split(',') if len(sys.argv)>4 else None)
    elif q=='junta': junta()
    else: sys.exit(__doc__)
