# id, tag, peso, extras, when, titulo, texto, opcoes [(rotulo, fx, saida, extras)]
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
G="gancho"
# ---------- ganchos
ev("rival_nasce","Um nome para guardar","{rival} desce do ringue, para na sua frente e estende a mão. \"A gente ainda se encontra. Sem capacete.\" O ginásio inteiro ouviu.",[
 ("Apertar a mão",{"moral":4},"Você aperta firme. {amigo} anota o nome na parede da academia."),
 ("Responder: \"Traz ambulância\"",{"fame":1,"at_coracao":0.5},"A frase corre pelos corredores. Agora são dois esperando esse dia.")],tag=G)
ev("lesao_camp","Sangue no sparring","O treino parou. {treinador} olha o machucado, olha o calendário e não fala nada por um tempo. \"Dá para lutar assim. Dá para adiar. Quem decide é você.\"",[
 ("Lutar assim mesmo",{"hurt":1,"moral":3},"Fica entre vocês. Curativo, silêncio e volta ao treino."),
 ("Pedir mais quatro semanas",{"delay":4,"rel_promotora":-4},"A promotora reclama, mas acha outra data."),
 ("Cancelar a luta",{"cancel":10,"rel_promotora":-10,"moral":-5},"O cartaz já estava na rua. Você vê alguém colar outro nome por cima do seu.")],tag=G)
ev("rival_fora","Sem rival","{proximo} se machucou no treino e está fora. {empresario} já está no telefone. \"Tem gente querendo a vaga. Ou a gente espera.\"",[
 ("Aceitar um substituto",{"swap":"leve"},"Rival novo, estudo jogado fora, mesma data."),
 ("Pedir um nome mais forte",{"swap":"duro"},"<x:Ele|Ela> cobra mais caro, e você também."),
 ("Esperar outra data",{"cancel":3,"moral":-4},"Semanas de treino sem luta no fim. Pelo menos o joelho desinchou.")],tag=G)
ev("rival_fora_hora","Faltando seis dias","{proximo} não passou no exame médico. O salão está vendido, a promotora está desesperada e tem alguém num ônibus vindo de outra cidade.",[
 ("Lutar com quem chegar",{"swap":"leve","rel_promotora":8},"{chefe} te abraça no corredor. Vai lembrar disso."),
 ("Lutar, mas pela bolsa certa",{"swap":"duro","rel_promotora":2},"A bolsa sobe enquanto o ônibus ainda está na estrada."),
 ("Não subir",{"cancel":3,"rel_promotora":-9,"rel_torcida":-4},"A fila do ingresso vaia o seu nome até a rua esvaziar.")],tag=G)
ev("conta_no_vermelho","Conta no vermelho","O cartão não passou na farmácia. Você olha o extrato duas vezes. Faltam onze dias para o aluguel.",[
 ("Voltar a trabalhar",{"job":"entregas","moral":-3},"Treino de manhã, rua à tarde, dor nas pernas à noite."),
 ("Pedir adiantamento à promotora",{"money":4000,"rel_promotora":-7},"O dinheiro cai no mesmo dia, com um recibo para você assinar.",{"when":{"house":True}}),
 ("Cortar tudo que der",{"level":-1,"moral":-5},"Mudança num sábado, com a ajuda de {amigo} e de uma perua emprestada.")],tag=G)
ev("fugindo","Dizem que você foge","Três propostas recusadas e um vídeo com o seu rosto e uma galinha. Já passou de duzentas mil pessoas.",[
 ("Aceitar a próxima, seja qual for",{"rel_torcida":4,"rel_promotora":5,"moral":3},"Você liga para a promotora. \"Pode mandar o contrato.\""),
 ("Explicar: a bolsa era ruim",{"fame":1,"rel_torcida":-2,"rel_empresario":3},"Metade entende. A outra metade manda mais galinhas."),
 ("Não responder",{"rel_torcida":-5},"O vídeo some em uma semana. Em algumas academias você ainda é a galinha.")],tag=G)
ev("estreia_venceu","A primeira vitória","Vestiário pequeno, um chuveiro para seis pessoas. Seu nome ainda estava escrito errado no cartaz, mas o resultado saiu certo.",[
 ("Guardar o cartaz",{"moral":8},"Ele vai para a parede da sala, com o erro e tudo."),
 ("Ligar para casa",{"rel_familia":6,"moral":5},"{Familia} atende no primeiro toque. Já sabia.")],tag=G)
ev("estreia_perdeu","Começo torto","Perder na estreia. Ninguém fala nada no carro. {treinador} desliga o rádio. \"Metade dos campeões que eu vi começou pior.\"",[
 ("\"Me mostra onde errei\"",{"rel_treinador":6,"at_defesa":1.0,"moral":4},"Vocês veem a luta três vezes naquela noite."),
 ("Sumir uma semana",{"rel_treinador":-4,"load":-12,"moral":1},"A academia manda mensagem no quarto dia. Você responde no sétimo.")],tag=G)
ev("primeira_derrota","O zero foi embora","Acabou a invencibilidade. No dia seguinte o telefone toca menos. {treinador} está no lugar de sempre, com a mesma manopla.",[
 ("Voltar ao básico",{"at_defesa":1.2,"at_qi":0.8,"rel_treinador":5},"Um mês de jab e perna, com {treinador} contando em voz alta."),
 ("Pedir a revanche agora",{"fame":1,"moral":5,"trilogy":1},"{ultimo} sorri na entrevista. \"<e:Ele|Ela> que entre na fila.\""),
 ("Procurar um culpado",{"rel_treinador":-10,"moral":3},"No dia seguinte, ninguém na academia senta perto de você.")],tag=G)
ev("nocaute_sofrido","O que você não lembra","Você viu a queda pela tela do celular de outra pessoa. Da luta, mesmo, sobrou o barulho e o teto do ginásio.",[
 ("Parar três meses",{"rest":14,"head":-6,"rel_familia":6},"Caminhada, luz baixa e nada de sparring. {Familia} dorme melhor."),
 ("Voltar quando a comissão deixar",{"moral":4,"head":3},"Você conta os dias da suspensão num papel."),
 ("Mudar a guarda",{"at_defesa":1.4,"at_potencia":-0.6,"rel_treinador":4},"A mão direita passa a morar colada no queixo.")],tag=G)
ev("campeao_nacional","<e:Campeão|Campeã> do país","O cinturão pesa mais do que parecia na televisão. Um senhor na fila do aeroporto pede para segurar e chora.",[
 ("Levar à academia onde começou",{"rel_treinador":5,"rel_torcida":5,"moral":6},"Vinte crianças tiram foto com ele na cintura. Arrasta no chão."),
 ("Pensar no próximo",{"moral":3,"at_coracao":0.6},"Você põe o cinturão no armário e pede o nome do líder do ranking.")],tag=G)
ev("campeao_mundial","<e:Campeão|Campeã> do mundo","São quatro da manhã e ninguém consegue dormir. O cinturão está em cima da mesa do hotel, ao lado de uma caixa de pizza.",[
 ("Desfilar em {cidade}",{"money":-3000,"fame":3,"rel_torcida":12,"moral":8},"Carro aberto, buzina, gente na janela. Você acena até o braço cansar."),
 ("Uma semana só com a família",{"rel_familia":14,"rel_par":10,"load":-20,"moral":10},"Ninguém fala de boxe por sete dias. Quase ninguém."),
 ("Treinar na segunda-feira",{"rel_treinador":8,"at_coracao":0.8,"rel_par":-6},"{treinador} chega às seis. Você já estava no aquecimento.")],tag=G)
ev("venceu_rival","Conta acertada","{rival} entra no seu vestiário com o rosto inchado. \"Hoje foi seu.\" Dessa vez é <r:ele|ela> quem fica com o braço estendido.",[
 ("Abraçar",{"moral":9,"rel_torcida":5},"Alguém fotografa pela fresta da porta. Vira a foto do ano."),
 ("\"Dá tempo de mais uma\"",{"moral":5,"fame":2},"<r:Ele|Ela> ri, com dor. O público vai querer ver.")],tag=G)
ev("perdeu_cinturao","O armário vazio","O lugar do cinturão ficou marcado na madeira. {empresario} diz que o telefone ainda toca. Só que agora toca com outro preço.",[
 ("Buscar a revanche",{"moral":6,"trilogy":1},"Você liga a tela e vê a luta inteira, sem pular o fim."),
 ("Descansar de verdade",{"load":-30,"head":-4,"rel_familia":6},"Dois meses sem balança. O corpo lembra que é um corpo."),
 ("Mudar de treinador",{"kin_out":1,"rel_treinador":-20,"moral":2},"A conversa dura cinco minutos. Você ensaiou por cinco dias.")],tag=G)
ev("olho","Uma sombra no canto","Desde a luta existe uma mancha no olho. O médico fala em retina, em cirurgia e em meses. Também fala em nunca mais, mas baixo.",[
 ("Operar",{"money":-9000,"rest":32,"eye":-24,"moral":-4},"Duas semanas de bruços. Depois, o mundo volta com foco."),
 ("Esconder da comissão",{"eye":12,"moral":-6,"flag":"olho_escondido"},"Só você e {treinador} sabem. A mancha continua no mesmo lugar.")],tag=G)
ev("mao_cronica","A mão que avisa","Você não consegue fechar a mão direita de manhã. O médico mostra a radiografia e balança a cabeça.",[
 ("Operar",{"money":-6000,"rest":20,"hand":-40},"Pinos, gesso e cinco meses de jab com a outra mão."),
 ("Infiltrar e seguir",{"money":-700,"hand":10,"moral":2},"Na mesma tarde você volta a bater forte no saco."),
 ("Bater menos forte no treino",{"hand":-12,"at_potencia":-0.8},"Saco de areia só duas vezes por semana, com luva grande.")],tag=G)
ev("roubo","O ginásio vaiou","Dois jurados viram outra luta. {ultimo} nem levantou o braço direito. {empresario} já está gritando com alguém da comissão.",[
 ("Protestar na comissão",{},"",ch(0.3,{"rel_torcida":6,"moral":8,"trilogy":1},"Uma jurada admite o erro. A derrota fica, a revanche também.",{"moral":-5},"Resposta em duas linhas: resultado mantido.")),
 ("Reclamar na entrevista",{"fame":3,"rel_torcida":4,"rel_promotora":-4},"O trecho roda o mundo. A promotora preferia silêncio."),
 ("Engolir e treinar",{"at_coracao":0.8,"rel_treinador":4},"\"Da próxima, não deixa com eles\", diz {treinador}.")],tag=G)
ev("aviso_obrigatoria","Carta da entidade","Papel timbrado, três parágrafos e uma data. Ou você enfrenta o desafiante obrigatório, ou o cinturão muda de dono sem luta.",[
 ("\"Marca logo\"",{"rel_empresario":2},"A equipe começa a procurar local."),
 ("Deixar a carta na mesa",{"moral":1},"A data não muda por causa disso.")],tag=G)
ev("cinturao_tirado","Tiraram o cinturão","Não teve gongo nem jurado. Foi um comunicado às cinco da tarde de uma sexta-feira: prazo vencido, título vago.",[
 ("Ir buscar de volta",{"moral":-6,"at_coracao":0.6},"Você imprime o comunicado e prega em cima do saco de pancada."),
 ("Chamar de vergonha",{"fame":2,"rel_torcida":3,"moral":-8},"Os torcedores concordam. A entidade não responde.")],tag=G)
ev("contrato_promotora","Fim de contrato","O contrato com a promotora acabou à meia-noite. Às nove da manhã, {chefe} já tinha mandado café da manhã para a sua casa.",[
 ("Renovar",{"house_again":1,"rel_promotora":10},"Assinatura nova, luvas novas, mesma cadeira."),
 ("Ficar livre no mercado",{"house_end":1,"moral":4},"Seu nome sai na lista de quem está sem contrato. O telefone toca duas vezes antes do almoço.")],tag=G)
ev("contrato_empresario","Três anos depois","O contrato com {empresario} chega ao fim. Vocês se conhecem há tempo demais para fazer rodeio.",[
 ("Renovar por dois anos",{"renew":1,"rel_empresario":8},"Aperto de mão antes do papel."),
 ("Seguir outro caminho",{"no_agent":1,"rel_empresario":-20},"{empresario} guarda a caneta devagar. \"Boa sorte. De verdade.\"")],tag=G)
ev("hora_de_parar","Conversa de portão","{treinador} te espera na calçada, com as chaves da academia na mão. \"Eu já vi esse filme. Não quero ver com você.\"",[
 ("\"Só mais uma\"",{"rel_treinador":-6,"moral":5},"Ele destranca a porta sem responder."),
 ("Parar hoje",{"retire":"treinador"},"Você entrega as luvas. Ele não consegue falar."),
 ("Procurar quem acredite",{"kin_out":1,"rel_treinador":-30},"O terceiro treinador que você procura diz sim.")],tag=G)
ev("exame_atencao","Uma linha a mais no laudo","A licença saiu, com uma observação em letra miúda: repetir o exame da cabeça em seis meses.",[
 ("Diminuir o sparring",{"head":-5,"ritmo":-6,"rel_familia":4},"Três rounds no lugar de oito. {treinador} aprova."),
 ("Guardar o papel na gaveta",{"moral":1},"A gaveta já tem outros papéis assim.")],tag=G)
ev("exame_suspensa","Licença suspensa","Seis meses sem lutar, por ordem médica. A comissária fala devagar, como quem já deu essa notícia antes.",[
 ("Cumprir e cuidar",{"head":-12,"load":-20,"rel_familia":8,"moral":-6},"Meses de sono cedo. As dores de cabeça somem uma a uma."),
 ("Treinar escondido",{"head":4,"moral":2,"gas":8},"A porta dos fundos da academia fica destrancada para você.")],tag=G)
ev("exame_negada","Licença negada","Dessa vez não há prazo para repetir. O médico vira a tela para você ver a imagem e explica onde olhar.",[
 ("Aceitar",{"retire":"exame"},"Você agradece. Ele estranha. Quase ninguém agradece."),
 ("Tentar uma comissão mais branda",{},"",ch(0.35,{"money":-5000,"head":8,"flag":"licenca_fora","rest":10},"Um carimbo em outra cidade. Ninguém fez perguntas.",{"retire":"exame"},"Nenhuma assina. Acabou aqui."))],tag=G)
# ---------- amador
ev("turno_dobrado","Turno dobrado","O chefe precisa de alguém no horário do treino a semana inteira. Paga em dobro.",[
 ("Trabalhar",{"money":380,"ritmo":-7,"rel_treinador":-4},"A luva fica pendurada até sexta."),
 ("Treinar",{"rel_treinador":4,"gas":5},"Ele arruma outro. Não garante a vaga no mês que vem."),
 ("Fazer os dois",{"money":380,"load":16,"cond":-10},"Você dorme no ônibus e perde o ponto duas vezes.")],{"job":True})
ev("luva_rasgada","A luva abriu","A costura cedeu no meio da manopla. Luva boa custa quase um mês de mercado.",[
 ("Comprar uma nova",{"money":-160,"moral":4,"hand":-3},"Cheiro de couro novo. Você dorme com ela no quarto."),
 ("Remendar com fita",{"hand":5},"Aguenta. O punho sente cada soco."),
 ("Pedir emprestada",{"rel_amigo":2,"hand":1},"{amigo} empresta a dele, dois números maior.")],{"max_money":2500,"max_fights":6})
ev("peneira","Convite da seleção","Dez dias no centro de treinamento da seleção, com os melhores do país. Sem salário, com três refeições por dia.",[
 ("Ir",{"at_qi":1.4,"at_movimentacao":1.0,"load":14,"fame":0.5,"flag":"selecao"},"Você apanha no primeiro dia, empata no quinto e escolhe o parceiro no décimo."),
 ("Ficar com {treinador}",{"rel_treinador":8,"moral":2},"Ele finge que não ligou. Ligou.")],{"phase":"amador","no_flag":"selecao"},once=True,w=1.6)
ev("provocacao_rua","Na saída do mercado","Um sujeito reconhece você e quer saber se <e:boxeador|boxeadora> apanha de gente comum. Os amigos dele já filmam.",[
 ("Ir embora",{"at_coracao":0.3,"moral":-1},"Ele ganha um vídeo de dez segundos das suas costas."),
 ("Convidar para a academia",{},"",ch(0.55,{"rel_treinador":3,"moral":5},"Ele aparece na quarta. Na sexta já está pagando mensalidade.",{"moral":1},"Ele nunca apareceu. O convite continua de pé.")),
 ("Dar uma lição",{"hand":9,"fame":1,"rel_familia":-8,"money":-300},"Meio segundo de luta e três horas de delegacia.")],{"max_fame":30},cool=150)
ev("padrinho","Açougue Dois Irmãos","O dono do açougue do bairro quer o nome da loja no seu calção. Paga pouco, mas paga em carne também.",[
 ("Fechar negócio",{"money":450,"rel_torcida":3,"gas":3},"Ninguém na academia come melhor que você neste mês."),
 ("Agradecer e recusar",{"moral":1},"Ele insiste num quilo de alcatra. Você aceita o quilo.")],{"max_fame":18},once=True,w=1.3)
ev("amigo_larga","{amigo} quer parar","{amigo} chega sem a mochila. Arrumou emprego de verdade, com salário fixo. Queria contar primeiro para você.",[
 ("\"Você fez certo\"",{"rel_amigo":10,"moral":-2},"Ele passa a aparecer nas lutas, na primeira fila."),
 ("\"Treina comigo mais um ano\"",{},"",ch(0.45,{"rel_amigo":6,"ritmo":8},"Ele fica. Vai ser o seu sparring em todos os camps.",{"rel_amigo":-8},"Ele sorri sem graça. Na semana seguinte não vem."))],{"min_rel_amigo":40},once=True)
ev("video_sparring","Quinze segundos","Alguém filmou o seu sparring e pôs música. Um milhão de visualizações, e você nem sabia que estavam filmando.",[
 ("Repostar",{"fame":2.5,"rel_torcida":4},"Chegam trezentas mensagens. Uma é de uma marca de creatina."),
 ("Pedir para apagar",{"rel_treinador":4,"leitura":4},"{treinador} agradece. Ali dava para ver tudo o que vocês ensaiaram.")],{"max_fame":40},cool=120)
ev("prova_final","Prova na mesma semana","A última prova do curso cai na semana do treino mais pesado. {Familia} pergunta todo dia se você já estudou.",[
 ("Estudar",{"rel_familia":9,"ritmo":-6,"at_qi":0.6},"Você passou. O diploma vai para a parede, do lado das medalhas."),
 ("Treinar",{"rel_familia":-7,"ritmo":5},"Você promete para o ano que vem.")],{"max_age":22},once=True)
# ---------- comeco da carreira
ev("ingressos","Oitenta ingressos","A promotora entrega um envelope com oitenta ingressos. \"Sua bolsa é o que você vender.\" É assim que começa para quase todo mundo.",[
 ("Vender de porta em porta",{},"",ch(0.6,{"money":900,"rel_torcida":6,"load":5},"Vendeu todos. Metade do bairro vai gritar o seu nome.",{"money":250,"load":7},"Sobraram cinquenta. {Familia} ficou com seis.")),
 ("Deixar com {amigo}",{"money":350,"rel_amigo":-2},"Ele vende o que dá e anota tudo num caderno."),
 ("Devolver o envelope",{"rel_promotora":-6,"moral":3},"O contrato é para lutar. Eles anotam isso.")],{"phase":"pro","max_fights":9,"camp":True},w=2.0,cool=40)
ev("primeiro_cheque","Cheque pequeno","Treinador, cutman, exame, licença, passagem. O que sobra da bolsa cabe numa nota de mercado.",[
 ("Dar metade em casa",{"money":-180,"rel_familia":9,"moral":4},"{Familia} não queria aceitar. Aceitou."),
 ("Comprar tênis de corrida",{"money":-150,"gas":5},"O antigo tinha um buraco que só você sabia."),
 ("Guardar tudo",{"moral":1},"Uma lata, embaixo da cama. Cabe mais do que parecia.")],{"phase":"pro","min_fights":1,"max_fights":4},once=True,w=3)
ev("onibus","Catorze horas de ônibus","A luta é no interior de outro estado. A promotora paga ônibus. Avião sai do seu bolso.",[
 ("Ir de ônibus",{"cond":-7,"rel_amigo":4},"Você conhece cada posto de gasolina do caminho."),
 ("Pagar o avião",{"money":-420,"cond":3},"Chega um dia antes, dorme e acorda leve.")],{"phase":"pro","max_fights":14,"camp":True,"max_left":2,"max_money":20000},w=2.2,cool=50)
ev("sparring_campeao","Três semanas de camp alheio","<e:Um campeão|Uma campeã> mundial precisa de alguém com o seu jeito para três semanas de camp. Diária boa, hotel ruim, pancada de verdade.",[
 ("Ir",{"money":1900,"at_qi":1.6,"at_defesa":1.0,"load":20,"head":3},"No último dia <e:ele|ela> pede o seu telefone. \"Você vai longe. Protege o lado esquerdo.\""),
 ("Recusar",{"rel_treinador":2},"{treinador} não queria ver você apanhando para o cinturão dos outros.")],{"phase":"pro","min_fights":5,"min_rank":20,"camp":False},w=1.5,cool=110)
ev("largar_emprego","Dois trabalhos","É a quarta vez que você chega tarde ao treino. {treinador} fecha a porta. \"Ou é boxe, ou é hora extra.\"",[
 ("Largar o emprego",{"job":"","rel_treinador":8,"rel_familia":-5,"gas":6},"Carta entregue numa segunda. O medo bate na terça."),
 ("Negociar meio turno",{"money":-120,"rel_treinador":3},"O chefe topa. Descobriu que tem <e:um boxeador|uma boxeadora> na equipe e agora conta para todo mundo."),
 ("Continuar nos dois",{"load":10,"rel_treinador":-5},"Café, estrada, café, luva.")],{"phase":"pro","job":True,"min_fights":3},w=2.4,cool=40)
ev("rival_no_hospital","Notícia do hospital","{ultimo} ainda está no hospital desde a luta. Os médicos dizem que vai ficar bem. Você não dorme direito desde sábado.",[
 ("Visitar",{"moral":4,"rel_torcida":6,"at_coracao":0.5},"Quem abre a porta é a família, em silêncio. Depois vem um abraço."),
 ("Mandar dinheiro em silêncio",{"money":-1200,"moral":5},"Ninguém fica sabendo. Era essa a ideia."),
 ("Falar com alguém",{"moral":7,"money":-200},"Uma hora por semana, numa sala com plantas. Ajuda mais do que você achava.")],{"phase":"pro","min_kos":3,"lost_last":False,"min_streak":1,"max_weeks_off":6},w=0.8,cool=260)
ev("bolsa_sem_fundo","Cheque sem fundo","O banco devolveu o pagamento da última luta. A secretária da promotora diz que {chefe} está viajando.",[
 ("Esperar na porta do escritório",{},"",ch(0.6,{"money":700,"rel_promotora":-3},"Às seis da tarde <c:ele|ela> volta de viagem. Da sala ao lado.",{"money":-500,"moral":-4},"A sala esvaziou. Levaram até o bebedouro.")),
 ("Chamar um advogado",{"money":-300,"rel_promotora":-8,"moral":2},"Três cartas depois, pagam. Em quatro vezes.")],{"phase":"pro","max_fights":14,"min_fights":3},w=0.8,cool=200)
# ---------- treinador
ev("academia_grande","O convite da academia grande","Ginásio com gelo, piscina e seis campeões na parede. Querem você lá a partir de segunda. {treinador} ainda não sabe.",[
 ("Ficar com {treinador}",{"rel_treinador":14,"moral":4},"Você conta mesmo assim. Ele vira o rosto e manda você aquecer."),
 ("Aceitar o convite",{"kin_out":1,"rel_treinador":-10,"rel_familia":-4,"money":-600},"Ele aperta a sua mão com as duas dele. \"Já estava na hora.\"")],{"phase":"pro","min_fights":9,"max_rank":180,"min_rel_treinador":30},once=True,w=2)
ev("ciume_treinador","Gente demais no canto","O preparador manda correr, {treinador} manda pular corda. Os dois pararam de se falar e os dois falam com você.",[
 ("Ficar do lado de {treinador}",{"rel_treinador":8,"gas":-5},"O preparador vira figura de fim de semana."),
 ("Ficar do lado do preparador",{"rel_treinador":-9,"gas":9},"Seu fôlego melhora. {treinador} para de dar bom-dia."),
 ("Sentar com os dois",{},"",ch(0.55,{"rel_treinador":5,"gas":6,"ritmo":3},"Duas horas, uma lousa e um plano só.",{"rel_treinador":-5,"moral":-4},"Terminou com uma cadeira no chão."))],{"phase":"pro","min_fights":8,"camp":True},cool=140)
ev("treinador_doente","{treinador} no hospital","Ele caiu no vestiário, com a manopla ainda na mão. Coração. Vai ficar umas semanas longe do ringue.",[
 ("Pagar o tratamento",{"money":-2500,"rel_treinador":18,"moral":3},"Ele reclama da comida e manda recado sobre a sua guarda.",{"need":2500}),
 ("Visitar todo dia",{"rel_treinador":10,"ritmo":-6},"Você leva o celular com os vídeos do próximo rival. A enfermeira finge que não vê."),
 ("Treinar com o assistente",{"rel_treinador":-3,"ritmo":2},"O assistente é bom. Não é a mesma voz.")],{"phase":"pro","min_fights":6},w=0.5,once=True)
ev("golpe_novo","O gancho que faltava","{treinador} parou o treino no meio. \"Seu gancho de esquerda não machuca ninguém. Vamos desmontar e fazer de novo.\"",[
 ("Desmontar",{"at_potencia":2.2,"ritmo":-10},"Duas semanas horríveis. Na terceira, o saco rasga."),
 ("Deixar como está",{"ritmo":3},"Time que está ganhando também perde, diz ele, saindo da sala.")],{"phase":"pro","min_rel_treinador":45,"camp":False},cool=130)
ev("sparring_pesado","Um quilo ou dez a mais","O parceiro de hoje é duas categorias acima. {treinador} quer ver como você reage quando dói.",[
 ("Fazer os oito rounds",{"at_coracao":1.4,"at_queixo":0.5,"head":4,"load":14},"Você termina em pé. Ele guarda o protetor sem dizer nada, e isso é um elogio."),
 ("Fazer quatro, técnicos",{"at_qi":0.6,"load":5},"Aprendeu a não estar onde o soco cai."),
 ("Dizer não",{"rel_treinador":-4},"Ele troca o parceiro e passa o resto do treino sem falar.")],{"camp":True,"min_left":2},cool=90)
ev("cabeca_de_luta","Mãos geladas","Falta pouco e você não está dormindo. Não é medo de apanhar. É medo de fazer feio.",[
 ("Contar para {treinador}",{"rel_treinador":6,"moral":6},"\"Eu vomitei antes de todas\", ele diz. \"Todas.\""),
 ("Procurar uma psicóloga do esporte",{"money":-250,"moral":9,"at_qi":0.5},"Ela ensina a respirar. Parece bobagem até funcionar."),
 ("Fingir que está tudo bem",{"moral":-5},"Três da manhã, teto, relógio, teto.")],{"camp":True,"max_moral":58,"max_left":4},w=1.5,cool=70)
ev("peso_travado","A balança travou","Três semanas de dieta e o ponteiro não desce. {treinador} tira a pilha da balança, sopra, põe de volta. Nada.",[
 ("Sauna e corrida com plástico",{"kg":-1.6,"gas":-7,"cond":-5},"Desceu. Você precisa de ajuda para levantar do banco."),
 ("Trocar o cardápio",{"money":-220,"kg":-1.0},"Peixe, arroz e uma planilha colada na geladeira."),
 ("Confiar no último dia",{"kg":0.4,"gas":3},"Ainda dá tempo. Sempre deu.")],{"camp":True,"max_left":4,"min_fights":2},w=1.3,cool=70)
ev("noite_fora","Aniversário do {amigo}","Festa, sexta-feira, a dois quarteirões da sua casa. Faltam semanas para a luta. \"É só passar e dar um abraço.\"",[
 ("Passar e dar um abraço",{},"",ch(0.55,{"rel_amigo":8,"moral":5},"Uma água, um abraço, cama às onze.",{"rel_amigo":8,"load":10,"cond":-8,"rel_treinador":-5,"kg":0.6},"Você acorda com o sol na cara e quatro chamadas perdidas de {treinador}.")),
 ("Mandar um presente",{"money":-80,"rel_amigo":2,"rel_treinador":2},"Ele manda foto do bolo.")],{"camp":True,"min_left":2},cool=70)
ev("hotel","Três da manhã no hotel","Música no corredor, telefone tocando sem ninguém do outro lado, alguém batendo na porta errada. Luta fora de casa tem dessas coisas.",[
 ("Trocar de hotel agora",{"money":-350,"cond":2},"{treinador} dirige de pijama. Vocês riem disso até hoje."),
 ("Tampão no ouvido",{"cond":-5,"at_coracao":0.3},"Você dorme aos pedaços."),
 ("Ir ao corredor resolver",{"cond":-7,"moral":4,"fame":0.5},"Eram torcedores <x:dele|dela>. Agora são quatro torcedores assustados.")],{"camp":True,"away":True,"max_left":1},w=5,cool=40)
ev("juizes","Três jurados da casa","Saiu a lista. Os três jurados moram na cidade do seu rival. {empresario} quer saber até onde você vai com isso.",[
 ("Exigir um neutro",{},"",ch(0.5,{"moral":5,"rel_promotora":-2},"Trocam um dos três. É o que dava.",{"rel_promotora":-5,"moral":-2},"Negado. E agora eles sabem que isso te preocupa.")),
 ("\"Então não vai para os jurados\"",{"at_potencia":0.5,"moral":5,"fame":1},"A frase vira manchete. Vai ter que bancar.")],{"camp":True,"away":True,"min_fights":8,"max_left":4},w=3,cool=60)
# ---------- empresario e promotora
ev("empresario_sumido","Caixa postal","{empresario} não atende há nove dias. A última mensagem foi um polegar para cima.",[
 ("Ir até o escritório",{},"",ch(0.6,{"rel_empresario":4,"money":300},"Estava fechando um patrocínio para você. Esqueceu de avisar.",{"rel_empresario":-10},"O escritório é uma sala alugada por hora.")),
 ("Ligar direto para a promotora",{"rel_empresario":-7,"rel_promotora":5},"{chefe} gosta de falar sem intermediário."),
 ("Esperar",{"moral":-3},"No décimo primeiro dia, outro polegar.")],{"phase":"pro","agent":True,"camp":False},cool=110)
ev("desconto_estranho","Conta que não fecha","Um amigo contador olhou os seus contratos. A bolsa que a promotora pagou não é a bolsa que chegou.",[
 ("Cobrar com papel na mão",{"audit":1,"rel_empresario":-25,"moral":3},"{empresario} devolve tudo em uma semana. Diz que foi erro da contabilidade."),
 ("Cobrar e demitir",{"audit":1,"fire_agent":1,"moral":4},"Você recupera o dinheiro e perde o telefone <m:dele|dela>."),
 ("Fingir que não viu",{"moral":-8,"rel_empresario":2},"Agora são dois que sabem.")],{"phase":"pro","agent":True,"min_stolen":1500},w=6,cool=40)
ev("emprestimo","Dinheiro fácil","{empresario} empurra um envelope pela mesa. \"Adiantamento. Depois a gente acerta na bolsa.\" Ninguém falou em juros.",[
 ("Pegar",{"money":3500,"rel_empresario":-4,"flag":"devendo"},"O aluguel do semestre está pago. {empresario} guarda o seu recibo no cofre.",{"then":["cobranca",26]}),
 ("Recusar",{"rel_empresario":-2,"moral":3},"<m:Ele|Ela> guarda o envelope. \"A oferta fica.\"")],{"phase":"pro","agent":True,"max_money":3000,"max_honest":0.7,"no_flag":"devendo"},w=2,cool=150)
ev("cobranca","O acerto","Chegou a hora do adiantamento. Com uma planilha que só {empresario} entende, três mil e quinhentos viraram seis mil.",[
 ("Pagar e encerrar",{"money":-6000,"unflag":"devendo","moral":-3},"Você rasga a planilha na saída."),
 ("Brigar pelo valor certo",{},"",ch(0.5,{"money":-3800,"unflag":"devendo","rel_empresario":-10},"<m:Ele|Ela> recua quando ouve a palavra comissão.",{"money":-6800,"unflag":"devendo","rel_empresario":-15},"Tinha assinatura sua em todas as páginas."))],tag=G)
ev("geladeira","Na geladeira","Quatro meses sem luta. A promotora tem contrato com você, mas a agenda é dos outros.",[
 ("Reclamar em público",{"fame":2,"rel_promotora":-10,"rel_torcida":4},"{chefe} responde com uma nota de três linhas."),
 ("Almoçar com {chefe}",{},"",ch(0.55,{"rel_promotora":12,"moral":3},"Entre o café e a conta, <c:ele|ela> anota uma data no guardanapo.",{"rel_promotora":3,"money":-120},"Você pagou o almoço. A data não veio.")),
 ("Romper o contrato",{"house_end":1,"money":-2500,"moral":5},"Advogado, multa e a agenda na sua mão.")],{"phase":"pro","house":True,"camp":False,"min_weeks_off":16},w=5,cool=30)
ev("documentario","Câmera no banheiro","Uma produtora quer filmar você por dois meses. Tudo: treino, pesagem, briga em casa.",[
 ("Topar",{"money":5000,"fame":4,"ritmo":-5,"rel_par":-6},"O diretor pede para você repetir um choro. Você não repete."),
 ("Só na academia",{"money":1800,"fame":1.5},"Ficou curto e bom."),
 ("Não",{"rel_par":3,"rel_familia":2},"O diretor convida outro boxeador na mesma semana.")],{"phase":"pro","min_fame":26},cool=200)
ev("patrocinio_bebida","Cerveja no calção","Uma cervejaria quer o seu calção por um ano. O dinheiro é grande. Na primeira fila tem criança com camiseta sua.",[
 ("Assinar",{"money":9000,"rel_torcida":-5,"rel_familia":-5,"flag":"patrocinio"},"O logotipo fica bem no meio. Impossível não ver."),
 ("Recusar e dizer por quê",{"rel_torcida":9,"fame":1,"moral":4},"Uma escola imprime a entrevista e põe no mural.")],{"phase":"pro","min_fame":20},cool=240)
ev("patrocinio_bom","Marca de material esportivo","Querem a marca deles nos seus pés, nas suas mãos e na foto. O contrato tem onze páginas.",[
 ("Pagar um advogado para ler",{"money":5200,"flag":"patrocinio","moral":3},"Ele risca a página nove inteira. Valeu cada centavo."),
 ("Assinar logo",{"money":6500,"flag":"patrocinio","hand":5},"Luva bonita, espuma fraca. Estava na página nove.")],{"phase":"pro","min_fame":15,"no_flag":"patrocinio"},cool=150)
ev("exibicao","Luta com influenciador","Quatro rounds com um sujeito de internet, luva grande, capacete. Pagam mais que as suas últimas três lutas.",[
 ("Aceitar",{"money":32000,"fame":4,"rel_torcida":-7,"cond":-10,"rel_treinador":-5},"Você não bate. Ele acha que foi bem."),
 ("Recusar",{"rel_treinador":5,"rel_torcida":4,"moral":2},"\"Obrigado\", diz {treinador}. É a primeira vez que ele agradece.")],{"phase":"pro","min_fame":36,"camp":False},cool=260)
ev("convite_mma","Oito lados","Uma organização de MMA oferece uma luta só. Dinheiro de verdade, regras que não são as suas.",[
 ("Ouvir e agradecer",{"moral":2,"fame":1},"Você sai com um boné e a certeza de que não sabe cair."),
 ("Usar para negociar",{"rel_promotora":-3,"money":2500,"fame":2},"A foto da reunião vaza. A promotora liga em uma hora, com um bônus.")],{"phase":"pro","min_fame":32},cool=300)
# ---------- dinheiro e fama
ev("primo","Primo de quem?","Tem gente nova no vestiário. Um carrega a toalha, um filma, um come. Todos dizem que são da equipe.",[
 ("Pagar a turma",{"share":-0.05,"moral":4,"rel_amigo":-4},"A mesa do restaurante agora é para doze."),
 ("Cortar a lista",{"rel_amigo":7,"moral":-2,"rel_treinador":4},"Ficaram quatro. Os quatro que estavam lá antes."),
 ("Deixar {amigo} resolver",{"rel_amigo":3,"share":-0.015},"Ele faz crachás. Funciona melhor do que devia.")],{"phase":"pro","min_fame":24,"min_money":30000},cool=170)
ev("carro","O carro da vitrine","O vendedor viu a sua luta. Já adesivou o seu nome no banco. \"Gente famosa não anda de carona.\"",[
 ("Comprar",{"share":-0.22,"moral":9,"fame":1},"O motor acorda a rua inteira. {Familia} manda estacionar longe."),
 ("Alugar por um fim de semana",{"money":-400,"moral":5},"Fotos, buzinas, devolução na segunda às oito."),
 ("Sair a pé",{"rel_familia":3},"O adesivo fica com você.")],{"phase":"pro","min_money":25000},cool=260)
ev("imposto","Carta da receita","Três anos de bolsas, um carnê que ninguém pagou e juros sobre juros. O contador antigo mudou de cidade.",[
 ("Pagar de uma vez",{"share":-0.16,"moral":-2},"Dói uma vez só."),
 ("Parcelar",{"share":-0.06,"moral":-5},"Quarenta e oito meses. Você já vai ter parado de lutar quando acabar."),
 ("Contratar um contador sério",{"share":-0.1,"money":-800,"flag":"contador","moral":2},"Ele separa as notas por cor. Nunca mais chega carta.")],{"phase":"pro","min_money":60000,"no_flag":"contador"},cool=220,w=1.2)
ev("pizzaria","A pizzaria do {amigo}","{amigo} tem o ponto, a receita da avó e um caderno de contas. Falta o dinheiro.",[
 ("Entrar na sociedade",{"money":-9000},"",ch(0.42,{"money":26000,"rel_amigo":10,"moral":5},"Fila na porta às sextas. Tem uma pizza com o seu nome, e é boa.",{"rel_amigo":-6,"moral":-5},"Fechou em oito meses. Sobraram duas mesas, que foram para a sua cozinha.")),
 ("Emprestar sem entrar",{"money":-3000,"rel_amigo":6},"Ele paga em pizza. Por anos."),
 ("Ficar fora",{"rel_amigo":-3},"Ele entende. Demora, mas entende.")],{"phase":"pro","min_money":22000},once=True)
ev("mural","O muro da esquina","Pintaram você no muro da esquina, com dois andares de altura, no centro de {cidade}. O nariz ficou diferente, mas é você.",[
 ("Passar lá de surpresa",{"rel_torcida":10,"moral":7},"Você assina a parede. No dia seguinte tem uma fila para tirar foto."),
 ("Mandar material para o pintor",{"money":-500,"rel_torcida":7,"moral":4},"Ele promete consertar o nariz.")],{"phase":"pro","min_rel_torcida":62,"min_fame":22},once=True,w=1.4)
ev("crianca","Mini boxeador","Um menino de oito anos copia tudo o que você faz no treino, um passo atrás, com luvas de cozinha.",[
 ("Parar e ensinar o jab",{"moral":6,"rel_torcida":3,"ritmo":-2},"Ele volta todo dia. Chega antes de você."),
 ("Dar o seu primeiro par de luvas",{"moral":8,"rel_familia":2},"Ele dorme com elas. A mãe manda foto.")],{"min_fights":3},cool=200,w=0.8)
ev("projeto","O projeto sem telhado","O projeto social de {cidade} perdeu o telhado na chuva. Duzentas crianças sem aula.",[
 ("Pagar o telhado",{"money":-7000,"rel_torcida":14,"moral":9,"fame":1},"Ninguém filmou. Alguém contou mesmo assim.",{"need":7000}),
 ("Doar o calção da última luta",{"rel_torcida":6,"moral":3},"O leilão pagou metade. Um vizinho pagou o resto."),
 ("Divulgar",{"rel_torcida":3},"Em dois dias aparecem telhas.")],{"phase":"pro","min_fights":8},once=True)
ev("entrevista_isca","A pergunta atravessada","O entrevistador espera a câmera ligar. \"Dizem que o seu cartel foi escolhido a dedo. Você já lutou com alguém de verdade?\"",[
 ("\"Me dá o nome de um\"",{"fame":2,"moral":4,"rel_promotora":2},"Ele dá. Agora tem contrato circulando."),
 ("Rir e mudar de assunto",{"moral":1},"O trecho dura quatro segundos e ninguém comenta."),
 ("Levantar e sair",{"fame":3,"rel_torcida":-4,"moral":-2},"A cadeira girando sozinha virou figurinha.")],{"phase":"pro","min_fights":8,"min_fame":14},cool=140)
ev("rival_provoca","{rival} ao vivo","{rival} passou uma hora ao vivo falando de você. Mostrou a foto do amador e perguntou se alguém sabe onde você anda.",[
 ("Entrar na transmissão",{"fame":3,"moral":3,"rel_promotora":4},"Cem mil pessoas assistem aos dois sem dizer nada por dez segundos. Depois dizem tudo."),
 ("Responder com um vídeo de treino",{"fame":1,"ritmo":4},"Trinta segundos de saco. Sem legenda."),
 ("Silêncio",{"rel_treinador":4},"\"Guarda\", diz {treinador}. \"Guarda tudo para o dia.\"")],{"phase":"pro","rival":True,"min_fights":6},cool=90,w=1.4)
ev("rival_queda","{rival} na lona","{rival} perdeu feio ontem. Saiu de maca, com a toalha no rosto. O seu telefone não para de tocar.",[
 ("Mandar mensagem",{"moral":4,"rel_torcida":3},"Duas horas depois chega a resposta: \"Me espera\"."),
 ("Comentar a luta na televisão",{"fame":2,"money":600,"moral":-2},"Você fala bem. Sai do estúdio com gosto ruim na boca.")],{"phase":"pro","rival":True,"rival_down":True},cool=150,w=5)
# ---------- familia e amor
ev("par_conhece","Fila do cinema","Uma pessoa na fila não faz ideia de quem você é. Pergunta o que aconteceu com o seu olho. Chama-se {novo}.",[
 ("\"Bati no armário\"",{"par":1,"moral":8},"Riso solto, telefone anotado no ingresso. O filme nem importou."),
 ("\"Trabalho com isso\"",{"par":1,"moral":6,"fame":0.3},"Três horas de conversa na calçada do cinema."),
 ("Foco na luta",{"moral":-3,"rel_treinador":2},"O ingresso fica na carteira por um ano.")],{"partner":False,"min_age":19},w=1.3,cool=80)
ev("par_reclama","Cama vazia","{par} cansou de jantar com a cadeira. Oito semanas de camp, cinco lutas no ano, nenhum aniversário.",[
 ("Levar junto para o camp",{"rel_par":12,"ritmo":-4,"money":-400},"{treinador} torce o nariz. Depois pede a receita do bolo."),
 ("Prometer que passa",{"rel_par":-5},"Passou mesmo. O camp, não a mágoa."),
 ("Um fim de semana fora",{"rel_par":10,"load":-6,"ritmo":-3,"money":-300},"Dois dias sem telefone. Parece um mês.")],{"partner":True,"camp":True,"max_rel_par":72},w=1.6,cool=60)
ev("casamento","O pedido","Vocês já escolheram geladeira, cachorro e nome de filho. Falta a pergunta.",[
 ("Pedir no ringue, depois da luta",{"rel_par":14,"fame":1.5,"rel_torcida":5,"flag":"casamento","moral":8},"O locutor chora antes de todo mundo."),
 ("Pedir em casa, sem ninguém",{"rel_par":18,"flag":"casamento","moral":9},"O cachorro foi a única testemunha."),
 ("Ainda não",{"rel_par":-9},"{par} não pergunta. Você percebe que percebeu.")],{"partner":True,"min_rel_par":74,"no_flag":"casamento"},w=2,cool=70)
ev("filho","Dois riscos","{par} deixa o teste em cima da sua luva. Você olha, olha de novo e senta no chão do vestiário.",[
 ("Ligar para todo mundo",{"kid":1,"rel_par":10,"rel_familia":12,"moral":12},"{Familia} já tinha comprado um macacão com luvinhas bordadas."),
 ("Ficar em silêncio um minuto",{"kid":1,"rel_par":8,"at_coracao":1.2,"moral":10},"Depois você abraça {par} e perde a hora do treino.")],{"partner":True,"flag":"casamento","female":False,"max_kids":2,"min_rel_par":60},w=1.2,cool=130)
ev("filho_dela","Dois riscos","O teste está na sua mão e faltam oito minutos para o treino. Você lê a bula de novo, do começo.",[
 ("Contar para {par} e parar um ano",{"kid":1,"rel_par":12,"rel_familia":14,"moral":12,"rest":58,"load":-40},"{treinador} guarda as suas luvas no armário dele. A volta já tem data marcada no calendário da academia."),
 ("Contar primeiro para {treinador}",{"kid":1,"rel_treinador":10,"rel_par":6,"rel_familia":10,"moral":10,"rest":54,"load":-30},"Ele fica sem fala e manda você sentar. Depois começa a planejar a volta.")],{"partner":True,"flag":"casamento","female":True,"camp":False,"max_kids":1,"min_rel_par":60},w=0.7,cool=260)
ev("separacao","Duas malas","As malas de {par} estão na porta. Ninguém gritou. Vocês dois estão cansados.",[
 ("Pedir mais uma chance",{},"",ch(0.35,{"rel_par":30,"moral":4},"Uma mala volta para o quarto. Depois a outra.",{"par":0,"unflag":"casamento","moral":-14},"{par} deixa a chave em cima da geladeira.")),
 ("Ajudar a carregar",{"par":0,"unflag":"casamento","moral":-10,"rel_familia":4},"Vocês se abraçam na calçada. O táxi espera.")],{"partner":True,"max_rel_par":24},w=8,cool=20)
ev("familia_medo","A cadeira virada","{Familia} assiste às suas lutas de costas para a televisão. Hoje pediu, sem olhar: \"Promete que para antes\".",[
 ("Prometer",{"rel_familia":12,"flag":"promessa_parar","moral":2},"A palavra fica na mesa, entre os pratos."),
 ("Explicar que é a sua vida",{"rel_familia":-4,"moral":3},"{Familia} balança a cabeça e volta para a cozinha."),
 ("Convidar para o canto",{},"",ch(0.4,{"rel_familia":14,"moral":6},"Primeira luta de frente. Gritou mais que todo mundo.",{"rel_familia":-2},"\"Nunca mais me chama para isso.\""))],{"phase":"pro","min_losses":1},cool=200)
ev("familia_doente","Ligação do hospital","{Familia} passou mal. Estão fazendo exames. Faltam poucas semanas para a luta e seis horas de estrada.",[
 ("Ir agora",{"rel_familia":16,"ritmo":-9,"gas":-5,"moral":3},"Era susto. Você dorme duas noites numa cadeira e acorda com a mão no seu cabelo."),
 ("Mandar dinheiro e ligar",{"money":-900,"rel_familia":-3,"moral":-4},"Era susto. No telefone dizem que está tudo bem, rápido demais."),
 ("Adiar a luta",{"delay":4,"rel_familia":18,"rel_promotora":-6},"{chefe} suspira do outro lado. \"Família é família. Vai.\"")],{"camp":True,"min_left":2},w=0.7,cool=260)
ev("casa_cheia","Domingo em casa","Vinte pessoas no quintal, a luta passando de novo na televisão, alguém imitando o seu gancho com uma coxa de frango.",[
 ("Ficar até o fim",{"rel_familia":7,"moral":8,"kg":0.5,"load":-8},"Você lava a louça. Ninguém acredita."),
 ("Comer pouco e ir dormir",{"rel_familia":-2,"rel_treinador":3,"load":-4},"{Familia} faz uma marmita. Com bilhete.")],{"camp":False},cool=110)
# ---------- etica
ev("suplemento","O frasco sem rótulo","Um sujeito simpático da academia oferece um frasco. \"Todo mundo usa. Não aparece em nada.\" Nada disso está escrito em lugar nenhum.",[
 ("Recusar",{"moral":2,"rel_treinador":3},"Dois meses depois ele some da academia, e mais três com ele."),
 ("Denunciar à comissão",{"rel_torcida":3,"moral":4,"rel_amigo":-2},"Colocam uma câmera no vestiário. Alguns param de te cumprimentar."),
 ("Tomar",{"gas":12,"at_forca":1.0},"",ch(0.5,{"head":4,"moral":-6},"O exame não pegou. Você passa a ter medo de toda ligação da comissão.",{"rest":30,"fame":-6,"rel_torcida":-25,"rel_promotora":-15,"rel_familia":-10,"moral":-15,"cancel":30},"Exame surpresa, resultado positivo, oito meses fora e o seu nome numa lista."))],{"phase":"pro","min_fights":7},cool=400,w=0.8)
ev("oferta_suja","O homem do estacionamento","Carro escuro, vidro baixo. Ele sabe a data da sua luta, o valor da sua dívida e em que round quer que você caia.",[
 ("Denunciar",{"moral":6,"rel_torcida":5,"flag":"denunciou","rel_familia":-3},"Duas viaturas rondam a academia por um mês. Ele não volta."),
 ("Virar as costas",{"moral":3,"at_coracao":0.6},"Você anda até a porta sem correr. Foi difícil não correr.")],{"phase":"pro","camp":True,"min_fights":9,"no_flag":"denunciou"},w=0.6,once=True)
# ---------- cabeca e fim
ev("velho_campeao","O campeão que treme","Um antigo campeão visita a academia. Segura o copo com as duas mãos. \"Para um dia antes do que você acha que deve.\"",[
 ("Perguntar como foi",{"at_qi":1.0,"moral":2,"head":-2},"Ele conta por duas horas. Esquece o final e começa de novo."),
 ("Tirar uma foto",{"rel_torcida":2},"Ele levanta os punhos. Por um segundo está tudo ali.")],{"phase":"pro","min_age":27},once=True,w=1.4)
ev("chaves","As chaves na geladeira","Terceira vez nesta semana. As chaves, o nome do vizinho, o caminho de casa por um segundo.",[
 ("Fazer os exames",{"money":-1500,"head":-10,"rest":10,"moral":-3},"O médico pede descanso e fala com você como quem fala com alguém inteligente."),
 ("Contar para {treinador}",{"rel_treinador":5,"head":-5,"ritmo":-5},"Acabou o sparring pesado. Sem discussão."),
 ("Rir disso",{"moral":1,"head":2},"{amigo} ri junto. Só um pouco.")],{"min_head":42},w=4,cool=80)
ev("novato_bate","O garoto do fundo","Um garoto de dezenove anos acertou você três vezes no sparring. Há cinco anos ele não acharia nenhuma.",[
 ("Ensinar o que ele não sabe",{"moral":4,"at_qi":1.0,"rel_treinador":4},"Ele aprende rápido. Você também, olhando."),
 ("Mostrar quem manda",{"moral":3,"load":12,"head":2},"Mostrou. E passou dois dias com gelo no joelho.")],{"phase":"pro","min_age":32},cool=150,w=1.3)
ev("livro","Alguém quer a sua história","Uma editora oferece um adiantamento pelo livro da sua vida. Pedem \"tudo, inclusive o que dói\".",[
 ("Contar tudo",{"money":18000,"fame":4,"rel_familia":-8,"moral":4},"{Familia} lê em uma noite. De manhã, só comenta uma vírgula."),
 ("Contar quase tudo",{"money":9000,"fame":2},"O capítulo sete tem três páginas. Podia ter trinta."),
 ("Ainda não acabou",{"moral":5},"O editor sorri. \"Então ligo de novo depois do final.\"")],{"phase":"pro","min_fame":48},once=True,w=1.5)
ev("campeao_noite","Onze dias sem correr","Quem tem cinturão não paga conta. Nem na segunda-feira, nem na terça. {treinador} já ligou seis vezes.",[
 ("Acordar às cinco amanhã",{"gas":6,"rel_treinador":6,"moral":1},"No terceiro quilômetro você para e vomita. {treinador} buzina do carro."),
 ("Aproveitar mais uma semana",{"gas":-10,"load":8,"moral":6,"kg":1.2,"rel_par":-6},"Você está na coluna social e na lista de preocupações de {treinador}.")],{"phase":"pro","champ":True,"camp":False},w=2.4,cool=90)
ev("desafio_publico","Dedo na cara","No meio de um evento, <e:um boxeador mais leve, mais novo e mais barulhento|uma boxeadora mais leve, mais nova e mais barulhenta> sobe no palco e encosta a testa na sua.",[
 ("Ficar parado, sorrindo",{"fame":2,"moral":4},"A foto que sai no jornal é a sua."),
 ("Empurrar",{"fame":3,"money":-2000,"rel_promotora":3},"Multa da comissão, ingressos esgotados."),
 ("Convidar para o sparring",{"fame":1,"rel_torcida":3,"ritmo":3},"<e:Ele foi, durou dois rounds e saiu amigo|Ela foi, durou dois rounds e saiu amiga>.")],{"phase":"pro","min_fame":28},cool=150)
ev("sonho_dinheiro","Proposta do deserto","Um evento na outra ponta do mundo, arena de luxo, rival conhecido. Dinheiro de trocar de vida. Sua torcida não vai poder ir.",[
 ("Dizer que escuta propostas",{"fame":2,"rel_torcida":-4,"rel_promotora":3,"money":6000},"O sinal cai na conta. O contrato fica para depois."),
 ("\"Minha torcida é aqui\"",{"rel_torcida":12,"moral":5},"{cidade} imprime a frase em camisetas.")],{"phase":"pro","max_rank":12,"min_fame":30},once=True,w=1.5)
