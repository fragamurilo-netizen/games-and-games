E=[]
def ev(id,title,text,opts,when=None,w=1.0,tag="",once=False,cool=60):
    d={"id":id,"title":title,"text":text}
    if tag: d["tag"]=tag
    if w!=1.0: d["w"]=w
    if once: d["once"]=True
    if cool!=60: d["cool"]=cool
    if when: d["when"]=when
    o=[]
    for x in opts:
        t,fx,out=x[:3]; e=dict(x[3]) if len(x)>3 else {}
        q={"t":t}
        if fx: q["fx"]=fx
        if out: q["out"]=out
        q.update(e); o.append(q)
    d["opts"]=o; E.append(d)
def ch(p,okfx,okt,badfx,badt,**k):
    r={"chance":p,"ok":{"fx":okfx,"out":okt},"bad":{"fx":badfx,"out":badt}}; r.update(k); return r
G="gancho"; M="mesa"
# ---------- ganchos
ev("lesao_camp","Ligação da academia","{boxeador} se machucou no sparring. {treinador} manda a foto do corte e pergunta o que você quer fazer. A comissão ainda não sabe.",[
 ("Pedir mais quatro semanas",{"delay":4,"ties":-0.6,"trust":4},"A promotora reclama dez minutos e depois abre a agenda."),
 ("Manter a data",{"hurt":1,"trust":-5},"{treinador} desliga sem se despedir. O curativo segura até a luta."),
 ("Cancelar",{"cancel":8,"ties":-1.5,"trust":7,"moral":-3},"{boxeador} fica com raiva no dia e agradece na semana seguinte.")],tag=G)
ev("conta_no_vermelho","Saldo negativo","O gerente do banco ligou duas vezes. Aluguel, ajudas de custo e salários saíram. As comissões ainda não entraram.",[
 ("Cortar as ajudas pela metade",{"all_trust":-7,"money":900},"Os boxeadores aceitam. Dois deles perguntam até quando."),
 ("Vender o carro",{"money":8500,"rep":-0.5},"Você passa a chegar de metrô nas reuniões."),
 ("Tomar dinheiro com juros",{"money":14000,"flag":"agiota"},"O dinheiro chega numa sacola de mercado, contado.",{"then":["agiota",24]})],tag=G)
ev("agiota","Chegou o dia","O homem da sacola está sentado na sua cadeira quando você abre a porta. Ele quer vinte e um mil.",[
 ("Pagar",{"money":-21000,"unflag":"agiota"},"Ele conta nota por nota, agradece e elogia o seu sofá."),
 ("Negociar",{},"",ch(0.45,{"money":-16000,"unflag":"agiota","nego":0.15},"Ele aceita dezesseis para não voltar mais aqui.",{"money":-26000,"unflag":"agiota","rep":-2},"A conversa subiu o preço. A notícia correu as academias."))],tag=G)
ev("falencia","Fim da linha","Seis meses no vermelho. O oficial de justiça faz a lista: mesa, computador, a bolsa de couro. Os contratos ele não pode levar, mas quase ninguém quer ficar.",[
 ("Recomeçar na mesa da cozinha",{"broke":1},"Um telefone, um caderno e quem ainda acredita em você.")],tag=G)
ev("promessa_quebrada","Você prometeu","{boxeador} chega com o contrato dobrado no bolso e o dedo em cima de uma linha. O combinado não foi cumprido e <b:ele|ela> quer ouvir o motivo.",[
 ("Assumir o erro e dar um bônus",{"money":-2500,"trust":11},"<b:Ele|Ela> guarda o papel. Vocês marcam uma data para conversar de novo.",{"need":2500}),
 ("Baixar a sua comissão",{"cut":-0.04,"trust":13},"Vocês riscam o número antigo e assinam do lado."),
 ("Culpar o mercado",{},"",ch(0.35,{"trust":2},"Hoje colou. <b:Ele|Ela> sai fazendo contas nos dedos.",{"trust":-12,"moral":-5},"<b:Ele|Ela> escuta até o fim e diz que já ouviu isso antes."))],tag=G)
ev("quer_sair","Conversa marcada","{boxeador} pede para conversar e traz um advogado. O telefone <b:dele|dela> não para de vibrar em cima da mesa.",[
 ("Ouvir e mudar o que der",{},"",ch(0.5,{"trust":26,"cuidado":0.1},"Duas horas depois, o advogado já pediu café. <b:Ele|Ela> fica.",{"leave":"quer_sair","rep":-1},"<b:Ele|Ela> agradece por tudo e sai com a pasta debaixo do braço.")),
 ("Cobrir a proposta de fora",{"money":-6000,"trust":20,"cut":-0.03},"Novo contrato, nova porcentagem, mesma mesa.",{"need":6000}),
 ("Liberar sem briga",{"leave":"dispensa","rep":1.2,"money":1500},"Vocês se despedem bem. Duas academias ficam sabendo de como você tratou o assunto.")],tag=G)
ev("hora_de_parar","O que ninguém quer dizer","{boxeador} perdeu de novo. {treinador} pede que você fale, porque <b:ele|ela> não escuta mais ninguém. As promotoras ainda compram o nome.",[
 ("Pedir que pare",{"quit":1,"rep":3,"cuidado":0.3},"<b:Ele|Ela> fica um tempo calad<b:o|a>, pergunta quem vai contar para os filhos e depois te abraça."),
 ("Marcar uma despedida em casa",{"trust":8,"moral":8,"rest":6},"Cartaz com fotos antigas, rival escolhido com carinho."),
 ("Aceitar o que aparecer",{"trust":-4,"head":3,"rep":-1.5,"money":1200},"Entrou um adiantamento. {treinador} não fala mais com você.")],tag=G)
ev("campeao_do_mundo","Campe<b:ão|ã> do mundo","{boxeador} dorme com o cinturão no travesseiro. No corredor do hotel, três promotoras querem falar com você antes do café.",[
 ("Café com todas ao mesmo tempo",{"ties":2,"nego":0.2,"rep":1},"Uma mesa, três crachás e ninguém quer ser a primeira a dizer um número."),
 ("Levar o cinturão à academia onde começou",{"trust":9,"contatos":0.2,"rep":1},"Quarenta garotos na fila para encostar no couro. Dois deles sabem bater."),
 ("Cobrar os patrocinadores",{"money":14000,"fame":2},"Em duas horas você fecha o que levou dois anos tentando.")],tag=G)
ev("depois_do_nocaute","Duas semanas depois","{boxeador} diz que está ótim<b:o|a>. {treinador} conta que <b:ele|ela> esqueceu o caminho da academia na terça-feira.",[
 ("Pagar exames e três meses de pausa",{"money":-1800,"rest":13,"head":-9,"trust":8,"cuidado":0.15},"O médico mostra as imagens e pede descanso. <b:Ele|Ela> reclama e cumpre.",{"need":1800}),
 ("Esperar a liberação da comissão",{"rest":5,"head":-2},"O carimbo sai no prazo mínimo."),
 ("Marcar logo uma luta fácil",{"head":5,"trust":-3,"moral":6},"{boxeador} gostou da ideia. {treinador} não.")],tag=G)
ev("fim_da_invencibilidade","A primeira derrota","Dois jornais perguntam se {boxeador} era invenção sua. <b:Ele|Ela> não sai do quarto desde domingo.",[
 ("Ir até a casa <b:dele|dela>",{"trust":9,"moral":11,"time":-1},"Vocês veem a luta juntos, com o som desligado. No sexto round <b:ele|ela> começa a falar."),
 ("Responder aos jornais",{"fame":2,"moral":4,"rep":0.5},"A manchete vira uma lista de campeões que perderam cedo."),
 ("Cobrar mais treino",{"effort":0.15,"moral":-4,"trust":-4},"Segunda-feira, seis da manhã. <b:Ele|Ela> estava lá.")],tag=G)
ev("primeira_vitoria","Estreia com vitória","{boxeador} desce do ringue procurando você na plateia. A bolsa mal paga o jantar.",[
 ("Pagar o jantar e abrir mão da comissão",{"money":-180,"trust":9,"moral":6},"Oito pessoas na pizzaria. <b:Ele|Ela> conta o nocaute de três jeitos diferentes."),
 ("Mostrar o plano dos próximos dois anos",{"trust":5,"effort":0.1},"Você desenha num guardanapo. <b:Ele|Ela> leva o guardanapo.")],tag=G)
# ---------- com um boxeador
ev("aluguel","Três aluguéis atrasados","{boxeador} aparece no escritório sem avisar. A família vai ser despejada na sexta.",[
 ("Dar o dinheiro",{"money":-1100,"trust":13},"<b:Ele|Ela> anota o valor num papel e diz que vai devolver. Você sabe que vai mesmo.",{"need":1100}),
 ("Aumentar a ajuda mensal",{"allow":150,"trust":8},"Cabe no orçamento, apertando um pouco."),
 ("Dizer que não dá",{"trust":-9},"<b:Ele|Ela> entende. Na semana seguinte começa a entregar comida de bicicleta.")],{"max_fights":14,"max_fame":30},cool=40,w=1.5)
ev("delegacia","Três e dez da manhã","{boxeador} liga de uma delegacia. Briga na porta de um bar. O outro está inteiro, a vitrine não.",[
 ("Ir buscar",{"money":-700,"trust":10,"time":-1},"Vocês voltam com o rádio baixo. <b:Ele|Ela> pede desculpa na segunda esquina."),
 ("Mandar o advogado",{"money":-250,"trust":4},"Resolvido antes do almoço, sem uma linha no jornal.",{"when":{"lawyer":True}}),
 ("Deixar até de manhã",{"trust":-8,"effort":0.08,"moral":-6},"Às nove <b:ele|ela> está na calçada, com a jaqueta do avesso.")],{"max_disciplina":42},cool=70,w=1.6)
ev("acima_do_peso","Seis quilos acima","{treinador} manda uma foto da balança e uma foto da mesa do almoço de domingo. Faltam poucas semanas.",[
 ("Pagar um nutricionista",{"money":-450,"kg":-3.2,"gas":2},"A geladeira <b:dele|dela> passa a ter etiquetas."),
 ("Ir buscar para correr todo dia",{"kg":-2.6,"trust":-2,"time":-1,"effort":0.08},"Você de bicicleta atrás, com um cronômetro e um casaco."),
 ("Confiar na sauna",{"kg":-1.5,"gas":-7,"cond":-6},"{treinador} compra plástico para a corrida e não diz nada.")],{"camp":True,"max_disciplina":55,"max_left":6},cool=50,w=1.8)
ev("treinador_quer_mais","O treinador quer mais","{treinador} diz que descobriu {boxeador} com onze anos e que dez por cento já não cobrem o que faz.",[
 ("Tirar da sua parte",{"cut":-0.02,"trust":8,"moral":3},"Ele volta para a academia assobiando."),
 ("Pagar um bônus por vitória",{"money":-900,"trust":3},"Combinado de boca, com três testemunhas."),
 ("Negar",{"trust":-5,"effort":-0.06},"Ele continua. Chega na hora e sai na hora.")],{"min_fights":6},cool=130)
ev("cunhado","O cunhado entende de boxe","Um parente de {boxeador} passou a responder as suas mensagens. Acha que as lutas são poucas e que a sua comissão é muita.",[
 ("Chamar o parente para almoçar",{"money":-120,"trust":7},"No fim da sobremesa ele pede emprego. Você dá um crachá e um horário."),
 ("Falar só com {boxeador}",{},"",ch(0.5,{"trust":6},"<b:Ele|Ela> agradece. O cunhado também falava pel<b:o|a> irm<b:ão|ã> no mercado.",{"trust":-7},"Família é família. Agora são dois de cara fechada.")),
 ("Mostrar todas as contas",{"trust":9,"time":-1},"Quarenta páginas. Na décima o cunhado pede licença para ir fumar.")],{"min_fights":5,"max_lealdade":70},cool=100,w=1.2)
ev("postagem","Apagou, mas alguém salvou","{boxeador} escreveu de madrugada o que pensa da promotora, do rival e da sua gravata. Tem quarenta mil compartilhamentos.",[
 ("Nota de desculpas",{"ties":1,"fame":-0.5,"trust":-3},"Quatro linhas que ninguém acredita que <b:ele|ela> escreveu."),
 ("Usar para vender a luta",{"fame":4,"ties":-1,"moral":4},"Em dois dias existe camiseta com a frase."),
 ("Deixar com o assessor",{"fame":2,"ties":0.5},"Ele transforma a briga em entrevista e a entrevista em ingresso.",{"when":{"press_agent":True}})],{"min_vaidade":55,"min_fame":10},cool=90,w=1.3)
ev("quer_luta","Parad<b:o|a> há meses","{boxeador} manda mensagem todo dia às sete: \"E aí?\". Hoje mandou às seis.",[
 ("Ligar para três promotoras agora",{"contatos":0.12,"trust":5,"time":-1},"Uma não atende, uma promete e uma pede o vídeo da última luta."),
 ("Pagar pelo tempo parado",{"money":-800,"trust":7},"Paga o mês. Na terça já tem mensagem às seis de novo."),
 ("Pedir paciência",{"trust":-6},"Amanhã às cinco tem outra mensagem.")],{"min_idle":18,"camp":False},cool=40,w=2.4)
ev("medo","O que <b:ele|ela> contou no carro","{boxeador} desliga o rádio. Diz que não dorme, que sonha com a contagem e que não quer que {treinador} saiba.",[
 ("Pagar uma psicóloga",{"money":-500,"moral":14,"trust":8,"cuidado":0.15},"Primeira sessão na quinta. Na sexta <b:ele|ela> dorme oito horas."),
 ("Contar a sua própria história",{"moral":8,"trust":9},"Você nunca tinha contado aquilo para ninguém do meio."),
 ("Dizer que passa",{"moral":-5,"trust":-4},"<b:Ele|Ela> liga o rádio de novo.")],{"max_coragem":48,"camp":True},cool=90,w=1.6)
ev("saudade","Cinco mil quilômetros","{boxeador} passa as noites em chamada de vídeo com a família. A comida daqui não desce e o quarto é frio.",[
 ("Trazer a família por um mês",{"money":-2600,"trust":14,"moral":14},"A academia inteira janta na casa nova. Alguém ensina {treinador} a dançar.",{"need":2600}),
 ("Mandar para casa por duas semanas",{"money":-900,"moral":9,"trust":6,"gas":-4},"<b:Ele|Ela> volta com três quilos a mais e outra cara."),
 ("Arranjar um quarto melhor",{"money":-350,"moral":3,"trust":2},"Tem aquecedor. Já é alguma coisa.")],{"foreign":True},cool=90,w=1.8)
ev("noitada","Foto no camarote","Mandaram para você uma foto de {boxeador} num camarote, às quatro da manhã, no meio do camp.",[
 ("Multar",{"money":300,"trust":-7,"effort":0.1},"Está no contrato, página seis."),
 ("Chamar para conversar",{},"",ch(0.55,{"trust":4,"effort":0.1},"Era aniversário da irmã. Não se repete.",{"effort":-0.1,"cond":-6},"<b:Ele|Ela> concorda com tudo e sai por outro lado.")),
 ("Mudar o camp para o interior",{"money":-1300,"effort":0.18,"gas":5},"Sem sinal de celular e sem camarote.")],{"camp":True,"max_disciplina":48},cool=60,w=1.7)
ev("bebe","Nasceu","{boxeador} liga chorando. Três quilos e duzentos, saúde perfeita. Quer umas semanas em casa.",[
 ("Dar as semanas e mandar o berço",{"money":-400,"trust":14,"moral":14,"rest":5},"O berço chega montado. <b:Ele|Ela> desmonta para ver como é."),
 ("Parabéns, mas a agenda está apertada",{"trust":-5,"moral":4},"<b:Ele|Ela> chega no treino com leite na camiseta.")],{"min_age":22,"max_age":36,"camp":False,"female":False},cool=160,w=0.9)
ev("medico_liga","O médico ligou primeiro para você","O exame de {boxeador} mostra um problema na retina. Ele deixa claro que é obrigado a informar a comissão até amanhã.",[
 ("Pagar a cirurgia",{"money":-7000,"rest":30,"trust":13,"cuidado":0.2},"Seis meses parad<b:o|a>. <b:Ele|Ela> manda foto com o tapa-olho e um polegar para cima.",{"need":7000}),
 ("Contar e deixar <b:ele|ela> decidir",{"trust":9,"rest":24,"moral":-6},"<b:Ele|Ela> opera pelo serviço público. A fila anda devagar."),
 ("Pedir que o médico espere a luta passar",{"rep":-7,"trust":-9,"rest":24},"Ele desliga e informa a comissão no mesmo minuto.")],{"min_fights":12},cool=200,w=0.6)
ev("gastanca","O dinheiro da última bolsa","Relógio, moto, uma televisão do tamanho da parede. {boxeador} pergunta se você adianta a próxima.",[
 ("Montar uma poupança obrigatória",{"trust":-2,"cuidado":0.12,"flag":"poupanca","rep":1},"Um terço de cada bolsa fica onde <b:ele|ela> não alcança. <b:Ele|Ela> assina resmungando."),
 ("Adiantar",{"money":-3500,"trust":8},"<b:Ele|Ela> sai feliz. O contador não.",{"need":3500}),
 ("Negar",{"trust":-5},"A televisão volta para a loja em três semanas.")],{"min_earned":30000,"min_vaidade":45},cool=110,w=1.3)
ev("irmao","Tem outro em casa","{boxeador} trouxe alguém da família para você ver. Mais magro, mais quieto e com as mãos mais rápidas.",[
 ("Ver treinar",{"gift":1,"time":-1,"trust":4},"Três rounds no saco. Você pede o telefone antes do quarto."),
 ("Agradecer e deixar para depois",{"trust":-3},"Um mês depois ele treina com outro empresário.")],{"min_trust":55},once=False,cool=200,w=0.8)
ev("sparring_fora","Três semanas com o campeão","Um campeão mundial quer {boxeador} como sparring. Pagam bem, batem forte.",[
 ("Mandar",{"money":700,"trust":5,"gas":8,"head":3,"load":14,"moral":5},"<b:Ele|Ela> volta com um olho roxo e dois golpes novos."),
 ("Recusar",{"trust":-3},"{treinador} concorda com você. {boxeador}, não.")],{"min_fights":6,"camp":False,"min_rank":16},cool=110,w=1.2)
ev("nome_duro","Quer alguém de verdade","{boxeador} diz que está cansad<b:o|a> de bater em poste. Quer um nome do ranking e quer agora.",[
 ("Prometer o próximo passo",{"trust":8,"moral":6},"Você escreve três nomes no quadro. <b:Ele|Ela> fica olhando para o do meio."),
 ("Explicar o plano",{},"",ch(0.55,{"trust":5,"effort":0.05},"<b:Ele|Ela> não gosta, mas entende.",{"trust":-7,"moral":-4},"<b:Ele|Ela> diz que plano é coisa de quem tem medo."))],{"min_coragem":62,"min_streak":5,"min_rank":16,"camp":False},cool=90,w=1.7)
ev("descobridor","O homem do primeiro treino","Um senhor de boina diz que ensinou {boxeador} a fechar a mão e que nunca recebeu nada por isso. Trouxe fotos.",[
 ("Pagar e agradecer",{"money":-900,"trust":9,"rep":1,"contatos":0.1},"Ele fica com os olhos molhados e indica outro garoto da rua."),
 ("Dar ingresso de primeira fila",{"trust":5,"rep":0.5},"Ele grita as mesmas instruções de doze anos atrás."),
 ("Mostrar a porta",{"trust":-9,"rep":-1},"{boxeador} fica sabendo por ele.")],{"min_fights":8,"min_fame":14},once=False,cool=200)
ev("repetida","A mesma história","{boxeador} contou a história do cachorro. Dez minutos depois, contou de novo, do começo.",[
 ("Marcar o neurologista",{"money":-900,"head":-8,"rest":10,"trust":6,"cuidado":0.2},"<b:Ele|Ela> brinca no caminho. Na volta, ninguém brinca."),
 ("Falar com {treinador}",{"head":-4,"load":-10,"effort":-0.05},"Acabaram os sparrings de sexta-feira."),
 ("Rir de novo",{"trust":-2,"head":2},"Era uma boa história.")],{"min_head":45},cool=90,w=4)
ev("apelido","O apelido","{boxeador} quer entrar no ringue com outro apelido, capa até o chão e duas pessoas jogando papel prateado.",[
 ("Bancar a fantasia",{"money":-1100,"fame":4,"moral":7,"trust":4},"O papel prateado gruda no suor. A foto sai em todos os lugares."),
 ("Só a capa",{"money":-300,"fame":1.5,"trust":1},"A costureira do bairro fez em dois dias."),
 ("\"Você já tem nome\"",{"trust":-3,"effort":0.05},"Calção preto, toalha branca e caminhada curta.")],{"min_vaidade":62,"min_fights":5},cool=150)
ev("imposto_boxeador","A carta que <b:ele|ela> não abriu","Embaixo das luvas de {boxeador} tem onze envelopes da receita. Todos fechados.",[
 ("Resolver com o seu contador",{"money":-1500,"trust":10,"rep":1},"Ele parcela, explica e faz {boxeador} assinar com a própria mão."),
 ("Avisar e deixar com <b:ele|ela>",{"trust":1},"<b:Ele|Ela> abre dois e guarda os outros nove.")],{"min_earned":60000},cool=220)
ev("patrocinio","Um patrocínio para {boxeador}","Uma marca de relógios quer o pulso <b:dele|dela> em doze fotos. Pedem exclusividade por um ano.",[
 ("Fechar",{"money":2800,"fame":2,"trust":6},"<b:Ele|Ela> usa o relógio até para dormir."),
 ("Pedir o dobro",{},"",ch(0.45,{"money":5600,"fame":2,"trust":9,"nego":0.1},"A marca reclama e paga.",{"trust":-3},"Contrataram um jogador de tênis."))],{"min_fame":22},cool=90,w=1.5)
ev("outro_empresario","Cartão de visita no armário","{boxeador} deixou cair um cartão de {rival}. Ficou vermelh<b:o|a> e disse que não era nada.",[
 ("Perguntar direto",{},"",ch(0.6,{"trust":8},"<b:Ele|Ela> conta o que ofereceram. Não chegava perto.",{"trust":-6},"<b:Ele|Ela> muda de assunto três vezes.")),
 ("Levar para jantar",{"money":-250,"trust":7},"Ninguém fala no cartão. Os dois sabem por que estão ali."),
 ("Ligar para {rival}",{"rep":0.5,"nego":0.1,"trust":1},"Conversa curta e educada, com muita pausa.")],{"max_trust":60,"min_fame":8},cool=80,w=1.6)
ev("oferta_suja","Um envelope para <b:ele|ela> cair","Um homem bem-vestido quer que {boxeador} perca no quinto round. Fala baixo e sabe o nome dos seus filhos.",[
 ("Procurar a polícia",{"rep":3,"trust":6,"time":-2,"flag":"denunciou"},"Depoimento de três horas. Por um mês tem viatura na porta da academia."),
 ("Mandar embora",{"trust":3},"Ele deixa um cartão em branco na mesa.")],{"camp":True,"min_fights":8,"no_flag":"denunciou"},once=True,w=0.6)
ev("filme","Convite para um filme","Um diretor quer {boxeador} num papel pequeno: dois dias de filmagem e uma cena de briga que não parece briga.",[
 ("Aceitar",{"money":1800,"fame":4,"effort":-0.06,"moral":5},"Cortaram a fala. Ficou o soco."),
 ("Só depois da próxima luta",{"trust":-1,"effort":0.04},"O diretor promete esperar.")],{"min_fame":30},cool=220,w=0.9)
ev("escola","Visita à escola","A diretora pede que {boxeador} fale com duzentas crianças. Sem cachê, com lanche.",[
 ("Levar",{"fame":1.5,"moral":8,"trust":4,"rep":0.5},"<b:Ele|Ela> treme mais do que no ringue. Depois não quer ir embora."),
 ("Não há tempo",{"moral":-1},"A diretora chama um bombeiro.")],{"min_fights":4},cool=140,w=0.8)
# ---------- na mesa
ev("presente_promotora","Um presente de {chefe}","{chefe} oferece uma comissão por fora se os seus boxeadores lutarem só na {promotora}. \"Todo mundo faz.\"",[
 ("Recusar",{"rep":2.5,"ties":-0.5,"all_trust":3},"<c:Ele|Ela> dá de ombros e continua ligando."),
 ("Aceitar",{"money":9000,"ties":1},"",ch(0.5,{"rep":-0.5},"Ninguém ficou sabendo.",{"rep":-9,"all_trust":-16},"Um secretário falou demais. Você lê no jornal o valor exato."))],tag=M,cool=150)
ev("jantar","A mesa do fundo","Jantar anual das promotoras. Uma mesa vale mais que dez telefonemas, e custa quase isso.",[
 ("Pagar a mesa",{"money":-1400,"ties":4,"contatos":0.25},"Você volta com nove cartões e uma luta quase marcada."),
 ("Ir de penetra",{},"",ch(0.5,{"ties":2.5,"contatos":0.15,"rep":0.5},"O garçom achou que você era da comissão.",{"rep":-1.5},"O segurança era seu ex-boxeador. Ficou chato para os dois.")),
 ("Ficar em casa",{"time":1},"")],tag=M,cool=52,w=1.3)
ev("licenca","Renovação da licença","A comissão pede taxa, certidões e uma declaração de que você não tem parte em nenhuma promotora.",[
 ("Pagar e assinar",{"money":-350},"Carimbo, foto nova, mais um ano.")],tag=M,cool=52,w=0.9)
ev("boato","O que {rival} anda dizendo","{rival} espalhou que você fica com metade das bolsas. Três boxeadores já ouviram.",[
 ("Abrir as contas para todos",{"all_trust":5,"rep":1.5,"time":-1},"Você projeta a planilha na parede da academia."),
 ("Responder na imprensa",{"rep":0.5,"all_trust":1},"A briga rende duas semanas de assunto."),
 ("Ignorar",{"all_trust":-4},"Um dos três pergunta, como quem não quer nada, quanto você ganhou no ano.")],{"min_stable":2},tag=M,cool=100,w=1.2)
ev("dica","Mensagem de um porteiro","O porteiro de um ginásio a duas horas daqui diz que tem um garoto lá que ninguém consegue acertar.",[
 ("Pegar a estrada",{"money":-120,"time":-1,"gift":1},"O garoto existe. Chegou de chinelo e calçou luvas emprestadas."),
 ("Pedir um vídeo",{},"",ch(0.35,{"gift":1},"Dez segundos tremidos. Foi o bastante.",{"moral":0},"O vídeo nunca chegou."))],tag=M,cool=60,w=1.4)
ev("academia_bairro","A academia vai fechar","A academia onde metade da cidade aprendeu a bater perdeu o aluguel. Faltam seis meses de dívida.",[
 ("Pagar metade",{"money":-3000,"rep":3,"contatos":0.3,"gift":1,"all_trust":2},"Eles pintam o seu nome perto da porta. Um dos garotos já tem altura de peso-pesado.",{"need":3000}),
 ("Fazer uma vaquinha",{"time":-1,"rep":1.5,"contatos":0.15},"Um rifão, duas churrascadas e três meses pagos."),
 ("Não é com você",{"rep":-1},"Em março vira farmácia.")],tag=M,cool=200)
ev("imposto","Malha fina","A receita quer saber por que o escritório declara prejuízo e compra passagem para a Ásia.",[
 ("Contratar um contador de verdade",{"money":-2200,"rep":0.5},"Ele pede todas as notas desde o primeiro ano."),
 ("Explicar por conta própria",{},"",ch(0.45,{"nego":0.15},"Quatro horas de conversa e um carimbo.",{"money":-5200},"Multa, juros e um curso obrigatório."))],{"min_money":40000},tag=M,cool=150)
ev("jantar_em_casa","Cadeira vazia","A família jantou sem você de novo. Deixaram um prato no micro-ondas e um desenho na porta da geladeira.",[
 ("Desligar o telefone por uma semana",{"time":-2,"cuidado":0.2,"rep":-0.2},"Três ligações perdidas de um promotor. Um campeonato de dominó vencido."),
 ("Levar todos à próxima luta",{"money":-300,"cuidado":0.1},"Seu filho dorme antes da principal, com protetor de ouvido."),
 ("Comer e voltar ao trabalho",{"time":1},"O desenho era de você, com um telefone na mão.")],tag=M,cool=80)
ev("perfil","Perfil no jornal de domingo","Uma repórter quer acompanhar o seu dia. Pergunta se pode gravar também as ligações.",[
 ("Deixar gravar tudo",{},"",ch(0.55,{"rep":4,"contatos":0.15},"Página inteira. O título usa a palavra honesto.",{"rep":-2.5,"ties":-1},"Ela publicou a ligação em que você imita um promotor.")),
 ("Só a parte boa",{"rep":1},"Foto sorrindo, duas colunas.")],{"min_rep":22},tag=M,cool=130)
ev("comentarista","Cadeira na televisão","A emissora precisa de alguém para explicar contratos ao vivo. Pagam por noite.",[
 ("Aceitar",{"money":1600,"rep":2,"time":-1},"Você fala difícil nos primeiros cinco minutos. Depois esquece a câmera."),
 ("Recusar",{"time":1},"Chamam {rival}. <r:Ele|Ela> é bo<r:m|a> nisso.")],{"min_rep":30},tag=M,cool=110)
ev("caderno","O caderno do velho","Um empresário antigo está se aposentando. Oferece o caderno de telefones: quarenta anos de nomes, com observações a lápis.",[
 ("Comprar",{"money":-2500,"contatos":0.9,"ties":1.5},"Do lado de um promotor famoso está escrito: \"só atende depois das onze\".",{"need":2500}),
 ("Convidar para trabalhar com você",{"olho":0.5,"contatos":0.4,"rep":0.5},"Ele aparece às terças, toma café e acerta quase tudo o que diz.")],tag=M,once=True,w=1.3)
ev("ex_boxeador","Quem bate à porta","Um ex-boxeador de quarenta e dois anos pede trabalho. Sabe varrer, dirigir e reconhecer medo de longe.",[
 ("Contratar para olhar treinos",{"money":-900,"olho":0.6},"Na primeira semana ele manda você esquecer dois nomes e anotar um."),
 ("Indicar para uma academia",{"rep":0.5},"Ele vira treinador de crianças e manda foto todo mês.")],tag=M,cool=180)
ev("patrocinador_noite","Patrocinador da noite","Uma loja de colchões quer o nome no centro da lona. O dono pede para tocar o gongo.",[
 ("Aceitar tudo",{"money":3800,"rep":-0.5},"Ele toca o gongo nove segundos antes da hora. O público adora."),
 ("Só a lona",{"money":2400},"O nome fica bem onde alguém vai cair.")],{"show":True},tag=M,cool=30,w=5)
ev("goteira","Goteira em cima do ringue","Faltam poucos dias para a sua noite e chove dentro do salão, bem no meio da lona.",[
 ("Pagar o telhado às pressas",{"money":-1900,"rep":1},"O pedreiro termina às quatro da manhã e pede dois ingressos."),
 ("Lona, baldes e fé",{},"",ch(0.55,{"rep":0.3},"Não choveu. Você olhou para o céu a noite inteira.",{"rep":-3,"money":-800},"Choveu. Pausa de vinte minutos no terceiro combate, com toalhas."))],{"show":True},tag=M,cool=30,w=5)
ev("cambista","Trezentos ingressos sumiram","Os melhores lugares da sua noite estão à venda na esquina pelo triplo do preço.",[
 ("Mudar a cor do ingresso",{"money":-500,"rep":1},"Trezentas pessoas trocam na porta. Os cambistas trocam de calçada."),
 ("Fechar acordo com eles",{"money":1700,"rep":-3},"Salão cheio. Muita gente pagou caro e sabe o seu nome.")],{"show":True},tag=M,cool=40,w=3)
ev("estagiario","Quem trabalha de graça","Uma estudante de direito quer aprender o negócio. Já leu todos os seus contratos públicos e marcou quatro erros.",[
 ("Trazer para o escritório",{"money":-400,"nego":0.45},"Na segunda semana ela encontra o quinto."),
 ("Agradecer a correção",{"nego":0.15},"Você conserta os quatro.")],tag=M,cool=220,w=0.9)
ev("associacao","Reunião da categoria","Os empresários querem um fundo de saúde para boxeadores aposentados. Precisa de alguém que ponha o primeiro dinheiro.",[
 ("Pôr o primeiro dinheiro",{"money":-4000,"rep":4,"all_trust":4},"Seis nomes assinam depois do seu. {rival} assina por último.",{"need":4000}),
 ("Apoiar sem pagar",{"rep":0.5},"Palmas educadas."),
 ("Ser contra",{"rep":-3,"ties":0.5},"Alguém anotou quem levantou a mão.")],{"min_rep":18},tag=M,cool=300)
ev("aposta_rival","Aposta com {rival}","{rival} aposta um jantar e cinco mil que o próximo boxeador do seu escritório a lutar não passa do quarto round.",[
 ("Apertar a mão",{},"",ch(0.55,{"money":5000,"rep":1},"<r:Ele|Ela> paga o jantar sem tirar os olhos do celular.",{"money":-5000,"rep":-0.5},"Você paga. <r:Ele|Ela> pede lagosta.")),
 ("\"Não aposto em gente\"",{"all_trust":2,"rep":0.5},"Um dos seus estava na mesa ao lado e ouviu.")],{"min_money":9000,"min_stable":1},tag=M,cool=140,w=0.8)
