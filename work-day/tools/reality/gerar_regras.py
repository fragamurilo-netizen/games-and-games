# Gera regras.json, atividades.json, publico.json e tracos.json
import json, os
D=os.path.join(os.path.dirname(__file__),"../../data/reality/")
def W(n,o): json.dump(o,open(D+n,"w",encoding="utf8"),ensure_ascii=False,indent=1)
# semana: dia do ciclo (1..L) -> [minuto, etapa]
W("regras.json",{
 "programa":"VIGIADOS","slogan":"Ninguém se esconde de todo mundo.",
 "padrao":{"participantes":20,"dias":90,"finalistas":3,"premio":3000000,"voto_aberto":False,"votos_por_pessoa":1,"bate_volta":True,"contragolpe":True,
   "imunidade":True,"castigo":True,"festas":2,"roda_verdade":True,"quarto_secreto":True,"repescagem":False,"dinamicas":0.6,"banquete":True,"adulto":True,"alcool":True,"desistencia":True,"dificuldade":0.5},
 "ciclos":{
  "7":{"1":[[1290,"roda_verdade"]],"2":[[1330,"eliminacao"]],"3":[[1320,"festa"]],"4":[[1300,"lider"],[1420,"banquete"]],"5":[[1080,"dinamica"]],"6":[[840,"imunidade"],[1330,"festa"]],"7":[[1290,"paredao"]]},
  "5":{"1":[[1290,"lider"],[1400,"banquete"]],"2":[[1080,"dinamica"],[1320,"festa"]],"3":[[840,"imunidade"],[1290,"paredao"]],"4":[[1260,"roda_verdade"]],"5":[[1320,"eliminacao"]]},
  "4":{"1":[[1290,"lider"],[1400,"banquete"]],"2":[[840,"imunidade"],[1320,"festa"]],"3":[[1290,"paredao"]],"4":[[1260,"dinamica"],[1330,"eliminacao"]]},
  "3":{"1":[[840,"lider"],[1320,"festa"]],"2":[[840,"imunidade"],[1290,"paredao"]],"3":[[1290,"eliminacao"]]}},
 "etapas":{"lider":"Prova do Líder","imunidade":"Prova do Escudo","paredao":"Formação do Paredão","eliminacao":"Eliminação","festa":"Festa","roda_verdade":"Roda da Verdade","dinamica":"Surpresa da produção","banquete":"Divisão da comida","final":"Grande Final","chegada":"Entrada na casa"},
 "dinamicas":[
  {"id":"telefone","nome":"Telefone Vermelho","peso":3,"texto":"O telefone tocou. Quem atende primeiro decide o próprio destino."},
  {"id":"voto_duplo","nome":"Voto em Dobro","peso":2,"texto":"Uma pessoa sorteada terá peso dois na próxima votação."},
  {"id":"voto_aberto","nome":"Cara a Cara","peso":2,"texto":"A próxima votação será aberta, na frente de todos."},
  {"id":"visao","nome":"Espiadinha","peso":2,"texto":"Alguém vai ouvir um trecho de uma conversa da casa."},
  {"id":"troca_quarto","nome":"Muda Tudo","peso":2,"texto":"Os quartos foram sorteados de novo."},
  {"id":"carta_casa","nome":"Carta de Casa","peso":2,"texto":"Uma carta da família chegou. Só uma pessoa pode ler a sua."},
  {"id":"veto","nome":"Poder do Veto","peso":2,"texto":"Uma pessoa poderá tirar alguém do próximo paredão."}],
 "festas":[
  {"id":"tropical","nome":"Noite Tropical","musica":"pop","cores":["#ff7a3d","#ffd23f","#19e3a8"]},{"id":"neon","nome":"Neon Total","musica":"eletronica","cores":["#ff2e7e","#19e3ff","#8a5bff"]},
  {"id":"baile","nome":"Baile da Laje","musica":"funk","cores":["#ff2e2e","#ffc93c","#ff2e7e"]},{"id":"arraia","nome":"Arraiá da Casa","musica":"forro","cores":["#ffb03c","#e8452c","#3cc7ff"]},
  {"id":"roda","nome":"Roda de Samba","musica":"samba","cores":["#2ecc71","#ffd23f","#ffffff"]},{"id":"modao","nome":"Noite do Modão","musica":"sertanejo","cores":["#d98c4a","#ffcf87","#a63d2f"]},
  {"id":"anos80","nome":"Fita Cassete","musica":"pop","cores":["#c13cff","#ff5fa8","#3cffe6"]},{"id":"branco","nome":"Todo de Branco","musica":"pop","cores":["#ffffff","#bfe3ff","#ffe9b8"]},
  {"id":"futurista","nome":"Ano 3000","musica":"eletronica","cores":["#19e3ff","#6b7bff","#e8f6ff"]},{"id":"mascaras","nome":"Baile de Máscaras","musica":"eletronica","cores":["#8a1538","#d4af37","#3a1a5e"]}],
 "estrategias":{
  "individual":{"nome":"Joga sozinho","t":{"autoconfianca":.8,"nec_aprovacao":-.6,"trabalho_grupo":-.7},"voto":{"ressentimento":.8,"ameaca":.6,"grupo":-.2}},
  "dominante":{"nome":"Monta grupo forte","t":{"lideranca":1.0,"int_estrategica":.6,"persuasao":.4},"voto":{"grupo":1.0,"ameaca":.7,"consenso":.4}},
  "protetor":{"nome":"Protege os seus","t":{"lealdade":1.0,"empatia":.6},"voto":{"grupo":.8,"ressentimento":.7,"afinidade":.8}},
  "paz":{"nome":"Evita conflito","t":{"evita_conflito":1.1,"medo_rejeicao":.5},"voto":{"consenso":1.1,"afinidade":.8}},
  "cacador":{"nome":"Mira nos fortes","t":{"competitividade":.8,"int_estrategica":.7,"risco":.3},"voto":{"ameaca":1.6,"popularidade":.6}},
  "controle":{"nome":"Tira os imprevisíveis","t":{"int_estrategica":.6,"organizacao":.4,"risco":-.5},"voto":{"imprevisivel":1.3,"grupo":.4}},
  "popular":{"nome":"Joga para o público","t":{"nec_atencao":.8,"carisma":.7,"leitura_social":.4},"voto":{"rejeitado":1.2,"ressentimento":.4}},
  "discreto":{"nome":"Fica na moita","t":{"extroversao":-.7,"paciencia":.6,"int_estrategica":.3},"voto":{"consenso":1.3,"afinidade":.5}},
  "protagonista":{"nome":"Quer ser protagonista","t":{"nec_atencao":1.0,"extroversao":.5,"evita_conflito":-.5},"voto":{"rivalidade":1.3,"ressentimento":.6}},
  "camaleao":{"nome":"Muda de lado","t":{"adaptacao":.9,"lealdade":-.8,"consistencia_moral":-.5},"voto":{"consenso":.9,"ameaca":.7,"sobrevivencia":.8}},
  "coracao":{"nome":"Vota com o coração","t":{"sensibilidade":.8,"int_estrategica":-.7,"honestidade":.4},"voto":{"afinidade":1.6,"ressentimento":.8}},
  "rancor":{"nome":"Não esquece nada","t":{"perdao":-1.1,"orgulho":.7},"voto":{"ressentimento":1.8,"reciproco":1.4}},
  "sobrevivente":{"nome":"Joga para sobreviver","t":{"res_pressao":.4,"adaptacao":.5,"inseguranca":.4,"ambicao":.3},"voto":{"reciproco":1.2,"sobrevivencia":1.5,"consenso":.4}}}
})
def A(id,nome,tag,dur,need,util,pose,h=None,outfit="",ev="",soz=0): return dict(id=id,nome=nome,tag=tag,dur=dur,need=need,util=util,pose=pose,hora=h or [0,1440],outfit=outfit,ev=ev,sozinho=soz)
W("atividades.json",[
 A("dormir","Dormindo","dormir",[380,520],{"sono":1,"energia":1,"calma":.3},{},"dormir",outfit="pijama"),
 A("cochilar","Cochilando","dormir",[40,90],{"sono":.25,"energia":.25},{"preguica":.35},"deitado",[780,1140]),
 A("cama_pensando","Pensando na vida","dormir",[20,60],{"privacidade":.4,"conforto":.4,"energia":.05},{"extroversao":-.25,"preguica":.2},"deitado",[540,1430],soz=1),
 A("comer","Comendo","comer",[18,35],{"fome":.75,"sede":.3,"social":.05},{},"comer"),
 A("beliscar","Beliscando na geladeira","geladeira",[4,8],{"fome":.25,"sede":.3},{"impulsividade":.15,"organizacao":-.1},"petiscar"),
 A("beber_agua","Bebendo água","geladeira",[2,4],{"sede":.8},{},"beber"),
 A("cozinhar","Cozinhando","cozinhar",[35,70],{"reconhecimento":.2,"diversao":.1},{"trabalho_grupo":.35,"organizacao":.2,"preguica":-.6},"cozinhar",[600,1290],ev="cozinhou"),
 A("lavar_louca","Lavando louça","louca",[12,25],{"calma":.04},{"organizacao":.6,"trabalho_grupo":.4,"preguica":-.8},"lavar_louca",[480,1430]),
 A("limpar","Limpando a casa","limpar",[20,40],{"calma":.05},{"organizacao":.7,"trabalho_grupo":.2,"preguica":-.8},"limpar",[480,1200]),
 A("lavar_roupa","Lavando roupa","lavar_roupa",[15,30],{"privacidade":.15},{"organizacao":.4,"preguica":-.5},"lavar_roupa",[480,1200]),
 A("banho","No banho","banho",[10,22],{"higiene":1,"conforto":.2,"privacidade":.25,"calma":.12},{"vaidade":.15},"banho",outfit="banho"),
 A("ducha","Na ducha do jardim","ducha",[8,18],{"higiene":.7,"diversao":.3,"calma":.12},{"extroversao":.3,"vaidade":.1},"banho",[570,1140],"banho"),
 A("passar_mal","Passando mal","vaso",[6,12],{"energia":.05},{},"vomitar",[0,1440]),
 A("escovar","Escovando os dentes","pia",[3,5],{"higiene":.15},{"organizacao":.1},"escovar"),
 A("banheiro","No banheiro","vaso",[4,9],{"conforto":.15,"privacidade":.1},{},"sentado"),
 A("espelho","Se arrumando no espelho","espelho",[8,25],{"reconhecimento":.15,"higiene":.05},{"vaidade":.8},"espelho",[480,1430]),
 A("treinar","Treinando","treinar",[35,70],{"exercicio":.9,"calma":.25,"reconhecimento":.08},{"competitividade":.25,"autoconfianca":.1,"preguica":-.8,"vaidade":.2},"treinar",[480,1260],"treino"),
 A("esteira","Na esteira","esteira",[20,45],{"exercicio":.8,"calma":.25,"privacidade":.1},{"preguica":-.7},"esteira",[480,1260],"treino"),
 A("nadar","Na piscina","nadar",[15,40],{"exercicio":.5,"diversao":.6,"calma":.2,"higiene":.1},{"extroversao":.25,"vaidade":.1},"nadar",[600,1110],"banho"),
 A("sol","Tomando sol","sol",[30,80],{"conforto":.4,"calma":.3,"diversao":.15},{"vaidade":.4,"preguica":.2},"sol",[600,960],"banho"),
 A("piscina_borda","Na beira da piscina","piscina_borda",[15,40],{"diversao":.3,"conforto":.2,"calma":.2,"social":.1},{},"sentado_borda",[600,1380],"banho"),
 A("sofa","De bobeira no sofá","sentar",[20,60],{"conforto":.6,"energia":.05,"social":.15},{"preguica":.45},"relaxar",[480,1439]),
 A("varanda","Olhando o jardim","conversar",[8,25],{"privacidade":.5,"calma":.25},{"extroversao":-.3,"sensibilidade":.2},"respirar",soz=1),
 A("fumar","Fumando no jardim","fumo",[6,11],{"calma":.12},{},"fumar",[0,1440]),
 A("jogos","Montando cartas","jogo",[20,45],{"diversao":.55,"calma":.1},{},"jogar_cartas",[540,1430]),
 A("despensa","Conferindo a despensa","despensa",[5,12],{"privacidade":.2},{"organizacao":.3,"int_estrategica":.1},"prateleira",[540,1320]),
 A("confessionario","No confessionário","confessar",[8,18],{"privacidade":.3,"calma":.3,"reconhecimento":.3},{"nec_atencao":.2,"vulnerabilidade":.2},"sentado_falando",[600,1430],ev="confessionario"),
 A("dancar","Dançando","dancar",[15,40],{"diversao":.8,"social":.2,"exercicio":.2},{"extroversao":.5},"dancar",outfit="festa"),
 A("bar","No bar da festa","bar",[6,14],{"sede":.5,"diversao":.25,"social":.1},{"impulsividade":.3,"autocontrole":-.3},"beber",outfit="festa"),
 A("dj","Mexendo na música","dj",[10,20],{"diversao":.5,"reconhecimento":.2},{"nec_atencao":.3},"dj",outfit="festa"),
 A("cafe","Tomando um café","cafe",[5,12],{"sede":.35,"energia":.06,"calma":.1,"social":.05},{"organizacao":.05},"cafe",[390,1230]),
 A("sinuca","Jogando sinuca","sinuca",[15,35],{"diversao":.6,"social":.12,"calma":.05},{"competitividade":.3,"extroversao":.1},"sinuca",[540,1430]),
 A("guarda_roupa","Escolhendo roupa","guarda_roupa",[4,9],{"reconhecimento":.1,"privacidade":.05},{"vaidade":.5},"cabide",[450,1380])
])
S=lambda id,nome,tam,eng,pref,vol=.5: dict(id=id,nome=nome,tam=tam,eng=eng,pref=pref,vol=vol)
W("publico.json",{"segmentos":[
 S("estrategistas","Fãs de jogo",.12,1.2,{"estrategia":.9,"traicao":.3,"lideranca":.5,"vitoria":.5,"autenticidade":.3,"romance":-.2,"falsidade":-.2,"injustica":-.3,"humor":.2,"conflito":.2}),
 S("carisma","Fãs de gente carismática",.16,1.1,{"humor":.9,"carinho":.5,"autenticidade":.6,"festa":.4,"falsidade":-.7,"vulnerabilidade":.4,"injustica":-.5,"conflito":-.1}),
 S("romance","Fãs de casal",.12,1.3,{"romance":1.0,"carinho":.6,"vulnerabilidade":.5,"traicao":-.8,"conflito":-.2,"falsidade":-.4,"injustica":-.4}),
 S("treta","Fãs de entretenimento",.14,1.1,{"conflito":.8,"humor":.5,"fofoca":.6,"traicao":.4,"festa":.5,"estrategia":.3,"autenticidade":.4,"carinho":-.1},.8),
 S("autentico","Quem valoriza autenticidade",.13,.9,{"autenticidade":1.0,"falsidade":-1.0,"vulnerabilidade":.5,"traicao":-.6,"injustica":-.8,"carinho":.3}),
 S("paz","Quem rejeita briga",.12,.7,{"conflito":-.9,"carinho":.7,"injustica":-1.0,"fofoca":-.5,"traicao":-.6,"humor":.4,"vulnerabilidade":.4},.3),
 S("casual","Espectador casual",.17,.4,{"humor":.5,"vitoria":.4,"conflito":-.1,"romance":.3,"injustica":-.5,"lideranca":.2,"vulnerabilidade":.3},.6),
 S("onda","Quem segue o assunto do momento",.04+.0,.9,{"conflito":.2,"humor":.4,"romance":.3,"traicao":-.3,"falsidade":-.4},1.0)],
 "tipos":{
  # tags por papel: a = quem fez, b = quem recebeu
  "conversa":[{"autenticidade":.1},{"autenticidade":.1}],"piada":[{"humor":.8},{"humor":.3}],"desabafo":[{"vulnerabilidade":.8,"autenticidade":.5},{"carinho":.4}],
  "consolo":[{"carinho":.9},{"vulnerabilidade":.4}],"elogio":[{"carinho":.3},{}],"critica":[{"conflito":.4,"autenticidade":.3},{}],"provocacao":[{"conflito":.6,"injustica":.3,"humor":.1},{"conflito":.1}],
  "briga":[{"conflito":1,"autenticidade":.2,"injustica":.25},{"conflito":.6,"vulnerabilidade":.2}],"pazes":[{"carinho":.6,"autenticidade":.5},{"carinho":.6}],"desculpa":[{"autenticidade":.6,"vulnerabilidade":.4},{"carinho":.2}],
  "perdao":[{"carinho":.7},{}],"abraco":[{"carinho":.4},{"carinho":.3}],"flerte":[{"romance":.6,"humor":.1},{"romance":.4}],"beijo":[{"romance":1,"festa":.2},{"romance":1}],"fora":[{"vulnerabilidade":.5,"humor":.3},{}],
  "casal":[{"romance":1,"carinho":.5},{"romance":1,"carinho":.5}],"termino":[{"conflito":.3,"vulnerabilidade":.3},{"vulnerabilidade":.8}],"danca":[{"festa":.6,"romance":.15,"humor":.2},{"festa":.6}],"segredo":[{"vulnerabilidade":.8,"autenticidade":.6},{}],
  "fofoca":[{"fofoca":.8,"falsidade":.35},{"fofoca":.3}],"mentira":[{"falsidade":.9,"estrategia":.5},{}],"mentira_descoberta":[{"falsidade":1,"traicao":.5},{"injustica":-.6,"vulnerabilidade":.3}],"promessa":[{"estrategia":.3,"carinho":.2},{}],
  "promessa_quebrada":[{"traicao":1,"falsidade":.7,"estrategia":.4},{"vulnerabilidade":.6}],"alianca":[{"estrategia":.7,"lideranca":.4},{"estrategia":.5}],"rompimento":[{"conflito":.5,"autenticidade":.4,"traicao":.2},{}],
  "defesa":[{"autenticidade":.6,"carinho":.5,"lideranca":.3},{}],"acusacao":[{"conflito":.7,"autenticidade":.4},{"conflito":.2}],"exclusao":[{"injustica":1},{"vulnerabilidade":.7,"injustica":-.6}],"choro":[{"vulnerabilidade":.7},{}],
  "cozinhou":[{"carinho":.4},{}],"louca_suja":[{"conflito":.4,"humor":.2},{"humor":.2}],"combinou_voto":[{"estrategia":.8,"lideranca":.3},{"estrategia":.4}],"voto":[{"estrategia":.2},{}],"indicacao":[{"lideranca":.5,"estrategia":.4},{}],
  "salvo":[{"vitoria":.6},{}],"lider":[{"vitoria":1,"lideranca":.5},{}],"imune":[{"vitoria":.7},{}],"castigo":[{"injustica":.2,"humor":.4},{"vulnerabilidade":.3,"humor":.3}],"poder":[{"estrategia":.5,"vitoria":.3},{}],"prova_venceu":[{"vitoria":.8},{}],
  "prova_perdeu":[{"vulnerabilidade":.2},{}],"festa":[{"festa":.4},{"festa":.3}],"confessionario":[{"autenticidade":.6,"estrategia":.3},{}],"quarto_secreto":[{"vitoria":.6,"vulnerabilidade":.4},{}],"volta":[{"vitoria":1},{}],
  "roda_verdade":[{"conflito":.6,"autenticidade":.6},{"vulnerabilidade":.3}],"telefone":[{"vitoria":.3},{}],"comida_pouca":[{"vulnerabilidade":.3},{}],"bebedeira":[{"festa":.6,"humor":.6,"falsidade":.1},{}],"saudade":[{"vulnerabilidade":.8,"carinho":.3},{"carinho":.4}],
  "paredao":[{"vulnerabilidade":.3},{}],"chegada":[{"autenticidade":.2},{}],"voto_contra":[{},{}],
  "agressao":[{"conflito":1,"injustica":1.7},{"vulnerabilidade":.7,"injustica":-.6}],"expulsao":[{"injustica":.5},{}],"advertencia":[{"injustica":.25,"conflito":.2},{}],"noite_juntos":[{"romance":1,"vulnerabilidade":.2},{"romance":1,"vulnerabilidade":.2}],
  "separou":[{"carinho":.6,"lideranca":.7,"autenticidade":.4},{}],"bebida_cara":[{"conflito":1,"humor":.5,"injustica":.35},{"vulnerabilidade":.35}],
  # ações livres e cenas da casa: o tom diz como o público lê
  "livre_engracado":[{"humor":.8,"autenticidade":.2},{"humor":.3}],"livre_carinhoso":[{"carinho":.7},{"carinho":.4}],"livre_generoso":[{"carinho":.6,"lideranca":.2},{"carinho":.2}],"livre_corajoso":[{"autenticidade":.5,"lideranca":.3},{}],
  "livre_irritante":[{"conflito":.35,"injustica":.3,"humor":.25},{"vulnerabilidade":.1}],"livre_agressivo":[{"conflito":.8,"injustica":.35},{"vulnerabilidade":.2}],"livre_nojento":[{"humor":.3,"injustica":.25},{}],"livre_triste":[{"vulnerabilidade":.8},{"carinho":.4}],
  "livre_estranho":[{"autenticidade":.3,"humor":.3},{}],"livre_calmo":[{"autenticidade":.2},{}],"livre_neutro":[{},{}]}})
N={"extroversao":"Extroversão","empatia":"Empatia","ambicao":"Ambição","competitividade":"Competitividade","autoconfianca":"Autoconfiança","inseguranca":"Insegurança","impulsividade":"Impulsividade","paciencia":"Paciência","int_social":"Inteligência social","int_estrategica":"Inteligência estratégica","persuasao":"Persuasão","carisma":"Carisma","sensibilidade":"Sensibilidade","orgulho":"Orgulho","honestidade":"Honestidade","lealdade":"Lealdade","vaidade":"Vaidade","humor":"Humor","tol_frustracao":"Tolerância à frustração","nec_aprovacao":"Necessidade de aprovação","nec_atencao":"Necessidade de atenção","ciume":"Ciúme","apego":"Apego emocional","flexibilidade":"Flexibilidade","adaptacao":"Adaptação","autocontrole":"Autocontrole","sinceridade":"Sinceridade","fofoca":"Tendência à fofoca","guarda_segredo":"Guarda segredo","perdao":"Capacidade de perdoar","reconhece_erro":"Reconhece erros","evita_conflito":"Evita conflito","agressividade":"Agressividade verbal","lideranca":"Liderança","vulnerabilidade":"Vulnerabilidade","trabalho_grupo":"Trabalho em grupo","res_pressao":"Resistência à pressão","consistencia_moral":"Consistência moral","leitura_social":"Leitura social","medo_rejeicao":"Medo de rejeição","risco":"Gosto pelo risco","romantismo":"Romantismo","organizacao":"Organização","preguica":"Preguiça","matinal":"Acorda cedo"}
# fatores latentes (extroversao, amabilidade, consciencia, instabilidade, abertura, honestidade): correlacionam os traços
F={"extroversao":[.9,0,0,-.1,.1,0],"empatia":[0,.8,0,.1,.1,.2],"ambicao":[.2,-.2,.4,0,.1,-.4],"competitividade":[.3,-.4,.3,0,0,-.2],"autoconfianca":[.4,0,.1,-.7,0,-.1],"inseguranca":[-.2,0,-.1,.8,0,0],"impulsividade":[.4,-.2,-.6,.3,.1,0],"paciencia":[-.2,.6,.2,-.4,0,0],"int_social":[.4,.3,0,-.2,.2,0],"int_estrategica":[0,-.2,.3,-.2,.4,-.3],"persuasao":[.5,0,.1,-.2,.2,-.2],"carisma":[.6,.2,0,-.2,.1,0],"sensibilidade":[0,.4,0,.6,.2,0],"orgulho":[.1,-.5,0,.1,0,-.4],"honestidade":[0,.2,.2,0,0,.8],"lealdade":[0,.5,.2,0,-.1,.5],"vaidade":[.3,-.1,0,.1,0,-.6],"humor":[.6,.1,-.2,-.2,.3,0],"tol_frustracao":[0,.3,.2,-.7,0,0],"nec_aprovacao":[0,.1,-.1,.6,0,-.2],"nec_atencao":[.6,-.2,-.2,.2,0,-.5],"ciume":[0,-.3,-.1,.6,-.1,-.2],"apego":[0,.4,0,.5,0,.1],"flexibilidade":[0,.5,-.1,-.2,.5,0],"adaptacao":[.2,.2,0,-.4,.4,0],"autocontrole":[-.2,.2,.7,-.4,0,.1],"sinceridade":[.2,-.2,0,0,0,.7],"fofoca":[.5,-.1,-.3,.2,0,-.4],"guarda_segredo":[-.4,.2,.4,0,0,.4],"perdao":[0,.8,0,-.2,.1,.1],"reconhece_erro":[0,.4,.2,-.1,.2,.5],"evita_conflito":[-.4,.6,0,.2,0,0],"agressividade":[.3,-.7,-.2,.3,0,0],"lideranca":[.5,0,.4,-.3,.1,-.1],"vulnerabilidade":[.1,.3,-.1,.6,.1,.2],"trabalho_grupo":[.2,.6,.3,-.1,0,.1],"res_pressao":[0,0,.3,-.8,0,0],"consistencia_moral":[0,.2,.3,0,0,.7],"leitura_social":[.1,.3,.1,0,.4,0],"medo_rejeicao":[-.3,.1,0,.7,0,0],"risco":[.4,-.2,-.3,-.2,.4,-.1],"romantismo":[.2,.3,-.1,.3,.2,0],"organizacao":[0,0,.8,0,-.1,0],"preguica":[-.1,0,-.7,.1,0,0],"matinal":[0,0,.5,0,0,0]}
assert set(N)==set(F)
W("tracos.json",{"nomes":N,"fatores":F,"emocoes":{"felicidade":"Felicidade","tristeza":"Tristeza","ansiedade":"Ansiedade","raiva":"Raiva","medo":"Medo","vergonha":"Vergonha","culpa":"Culpa","orgulho":"Orgulho","esperanca":"Esperança","frustracao":"Frustração","solidao":"Solidão","saudade":"Saudade","tedio":"Tédio","entusiasmo":"Entusiasmo","desconfianca":"Desconfiança","alivio":"Alívio","estresse":"Estresse","euforia":"Euforia","exaustao":"Exaustão"},
 "relacoes":{"afinidade":"Afinidade","confianca":"Confiança","respeito":"Respeito","admiracao":"Admiração","intimidade":"Intimidade","atracao":"Atração","lealdade":"Lealdade","ressentimento":"Ressentimento","rivalidade":"Rivalidade","ciume":"Ciúme","medo":"Medo","dependencia":"Dependência","compatibilidade":"Compatibilidade","interesse":"Interesse estratégico","conflitos":"Histórico de conflitos","credibilidade":"Credibilidade","reciprocidade":"Reciprocidade percebida"},
 "necessidades":{"fome":"Fome","sede":"Sede","sono":"Sono","energia":"Energia","higiene":"Higiene","conforto":"Conforto","diversao":"Diversão","social":"Companhia","privacidade":"Privacidade","afeto":"Afeto","reconhecimento":"Reconhecimento","exercicio":"Atividade física","calma":"Calma"}})
