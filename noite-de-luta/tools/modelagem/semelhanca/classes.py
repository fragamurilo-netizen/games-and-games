"""Corte e barba pelas fotos oficiais. Grava /root/work/classes.json"""
import sys; sys.path.insert(0,'/root/work/scripts')
from clip_texto import *
K,E=fotos(); print(len(K))
FEM=json.load(open('/root/work/fem.json')) if __import__('os').path.exists('/root/work/fem.json') else {}
BARBA={'limpo':["clean-shaven man with no beard","man with smooth shaved face, no facial hair"],
 'por_fazer':["man with light stubble","man with a five o'clock shadow"],
 'bigode':["man with only a mustache and shaved chin","man with a mustache"],
 'cavanhaque':["man with a goatee","man with a goatee and shaved cheeks","man with a circle beard"],
 'curta':["man with a short trimmed full beard","man with a short boxed beard"],
 'cheia':["man with a thick full beard","bearded man with a dense beard"],
 'comprida':["man with a long beard","man with a very long bushy beard hanging down"]}
CORTE={'careca':["bald man with shaved head","man with a completely bald shiny head"],
 'raspado':["man with a buzz cut","man with very short shaved hair, buzz cut"],
 'degrade':["man with a skin fade haircut, short on top","man with a fade haircut with short textured top"],
 'curto':["man with short neat hair","man with short straight hair"],
 'volume':["man with medium length hair swept back","man with a pompadour haircut, tall hair on top"],
 'franja':["man with short hair and a fringe over the forehead","man with a bowl cut, bangs"],
 'cacho':["man with curly hair","man with curly hair on top and short sides"],
 'afro':["man with an afro hairstyle","man with big afro hair"],
 'trancas':["person with cornrows braids on the head","person with braided cornrows hair"],
 'dreads':["man with dreadlocks","man with dreadlocks tied back"],
 'moicano':["man with a mohawk haircut","man with a mohawk, shaved sides"],
 'mullet':["man with a mullet haircut, long hair at the back","man with a mullet"],
 'comprido':["man with long loose hair","person with long hair down over the shoulders"],
 'preso':["man with long hair tied back in a bun","person with hair pulled back in a ponytail"]}
COR={'preto':["person with black hair"],'castanho_escuro':["person with dark brown hair"],'castanho':["person with brown hair"],'loiro':["person with blonde hair"],'platinado':["person with bleached platinum blond hair"],'ruivo':["person with red ginger hair"],'grisalho':["person with gray hair"],'colorido':["person with brightly dyed pink, green or blue hair"]}
b=classe(E[:,1],list(BARBA.values())); c=.5*classe(E[:,0],list(CORTE.values()))+.5*classe(E[:,2],list(CORTE.values())); r=classe(E[:,2],list(COR.values()))
out={}
for i,k in enumerate(K): out[k]=dict(barba={n:round(float(v),3) for n,v in zip(BARBA,b[i])},corte={n:round(float(v),3) for n,v in zip(CORTE,c[i])},cor={n:round(float(v),3) for n,v in zip(COR,r[i])})
json.dump(out,open('/root/work/classes.json','w'))
if __name__=='__main__':
    for k in sys.argv[1:]:
        o=out[k]; f=lambda d: ' '.join(f'{n}:{v:.2f}' for n,v in sorted(d.items(),key=lambda x:-x[1])[:3]); print(f'{k:22s} barba {f(o["barba"]):48s} corte {f(o["corte"]):50s} cor {f(o["cor"])}')
