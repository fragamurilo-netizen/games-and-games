"""Monta data/world/coletiva.json: cada frase do adversário tem a sua pergunta, e cada assunto tem as respostas."""
import json,re,sys
L=[]  # (frase do adversário, assunto, pergunta)
def f(l,t,q): L.append((l,t,q))
# --- esquentado
f("%s nunca enfrentou ninguém como eu. Sábado acaba a brincadeira.","desprezo","%s disse que você nunca enfrentou ninguém como {ele|ela}. Quem foi o adversário mais duro até hoje?")
f("Vou mandar %s de volta para as preliminares.","desprezo","Preliminares: foi para lá que %s prometeu mandar você. Onde fica o seu lugar no card?")
f("Pode avisar a família de %s: não passa do segundo round.","ameaca","%s mandou avisar a sua família que não passa do segundo round. Para quantos rounds você treinou?")
f("Olha a cara de %s. Já está com medo.","ameaca","%s disse que viu medo na sua cara. O que {ele|ela} viu?")
f("Sábado eu tiro esse sorriso da cara de %s.","ameaca","%s quer tirar o sorriso do seu rosto. Do que você está rindo?")
f("Me deram %s de presente. Vou abrir sábado à noite.","desprezo","%s chamou você de presente. Quem está recebendo o presente?")
f("%s é b[om|oa] de treino. Luta de verdade é outra coisa.","treino","Para %s, você só rende no treino. O que muda quando a porta do octógono fecha?")
f("Depois de sábado todo mundo vai lembrar de %s, mas pelo motivo errado.","desprezo","%s falou do que vão lembrar de você depois de sábado. O que você quer que lembrem?")
f("Eu vou bater até o árbitro ficar com pena.","ameaca","%s falou em bater até o árbitro ter pena. Você já entrou numa luta pensando nisso?")
f("Pode trazer a equipe inteira. Vai precisar de mais gente para apanhar.","ameaca","%s mandou você trazer a equipe inteira. O que a sua equipe achou do recado?")
f("Já mandei fazer o pôster da minha próxima luta. %s não está nele.","desprezo","O pôster da próxima luta de %s já está pronto, sem você. E o seu, já tem adversário?")
f("Sábado eu faço %s pedir para sair da categoria.","desprezo","%s quer ver você em outra categoria. Já pensou em mudar de peso?")
f("Não vim para coletiva. Vim avisar o que vai acontecer.","ameaca","%s disse que veio só dar um aviso. Você recebeu?")
f("%s treinou para uma luta. Eu treinei para uma demolição.","treino","Luta para você, demolição para %s. O que tinha no seu treino que {ele|ela} não viu?")
# --- humilde
f("Respeito muito %s. Treinei duro e que vença o melhor.","elogio","%s fala de você com respeito. Fica mais difícil bater em quem fala assim?")
f("É uma honra dividir o octógono com %s.","elogio","Honra: essa foi a palavra de %s para a luta. Qual é a sua?")
f("%s é dur[o|a]. Vai ser uma guerra bonita.","guerra","%s espera uma guerra. É o tipo de luta que você quer?")
f("Cada luta é um aprendizado. Sábado eu quero aprender e vencer.","aprender","%s diz que quer aprender no sábado. O que dá para ensinar em quinze minutos?")
f("Admiro o caminho de %s. Por isso me preparei tanto.","elogio","%s diz que admira o seu caminho. O que você sabe do caminho {dele|dela}?")
f("Não tenho nada de ruim para falar. Que seja uma noite bonita para os dois.","elogio","%s não achou nada de ruim para falar de você. Você acha?")
f("Agradeço a %s por aceitar. Quero uma luta que o público lembre.","elogio","%s agradeceu por você ter aceitado. Pensou em dizer não?")
f("Minha família vai estar aqui. Vou dar o meu melhor por eles.","motivo","A família de %s vai estar na arena. Quem vai estar lá por você?")
f("Sei que %s vem forte. Respeito, mas não vou recuar.","guerra","%s avisou que não recua. E você, dá passo para trás se precisar?")
f("Sou grat{o|a} por estar nesse card. Sábado é dar tudo.","motivo","%s agradeceu só por estar no card. Para você, estar aqui já é suficiente?")
f("Deus no comando e muito treino nas costas. É isso.","motivo","%s falou em fé e treino. Em que você se apoia na hora de entrar?")
# --- frio
f("Não tenho nada a dizer. Sábado eu falo lá dentro.","silencio","%s não quis dizer nada. Você tem alguma coisa para dizer a {ele|ela}?")
f("Palavra não ganha luta.","silencio","Palavra não ganha luta, disse %s. Então para que serve esta coletiva?")
f("Treinei. Agora é lutar.","silencio","Quatro palavras de %s e pronto. Você consegue responder com menos?")
f("Sábado.","silencio","A resposta de %s foi uma palavra só: sábado. Isso é confiança ou pressa de ir embora?")
f("Perguntas sobre a luta? Respondo no octógono.","silencio","%s deixou as perguntas para o octógono. Qual você faria a {ele|ela}?")
f("Não assisto às lutas de %s. Não precisa.","indiferenca","%s diz que não assiste às suas lutas. Você assistiu às {dele|dela}?")
f("Eu não faço show. Eu faço trabalho.","silencio","%s diz que não faz show. Quem compra ingresso deve esperar o quê de você?")
f("Peso batido, camp feito. Mais nada.","silencio","%s falou do peso, do camp e parou aí. Ficou faltando alguma coisa?")
f("Vocês vão ver. Eu não preciso falar.","silencio","%s só disse que vamos ver. O que você acha que vamos ver?")
f("Tanto faz quem está do outro lado.","indiferenca","Para %s, tanto faz quem está do outro lado. Isso ofende você?")
# --- comum
f("Chegou a hora. Sábado vocês vão ver a minha melhor versão.","camp","%s promete a melhor versão {dele|dela}. Em que versão você chega?")
f("Fiz o melhor camp da minha vida.","camp","Melhor camp da vida, segundo %s. E o seu, como foi?")
f("Vim para vencer, o resto é conversa.","trabalho","O resto é conversa, disse %s. O que não é conversa nesta luta?")
f("Não importa quem está do outro lado. Eu estou pront{o|a}.","indiferenca","%s disse que não importa quem está do outro lado. E para você, importa que seja {ele|ela}?")
f("Sábado é dia de trabalho. Vou bater o ponto e ir para casa com a vitória.","trabalho","%s falou em bater o ponto e ir para casa. É só mais um dia de trabalho para você?")
f("Mudei muita coisa nesse camp. Sábado vocês vão ver outra versão de mim.","camp","%s diz que mudou muita coisa no camp. Você se preparou para quem {ele|ela} era ou para quem {ele|ela} diz que é?")
f("%s é dur[o|a], mas eu estou num momento muito bom.","fome","%s reconhece que você é um páreo duro e conta com o momento {dele|dela}. Como está o seu?")
f("Treinei cada situação dessa luta. Não tem surpresa.","camp","%s diz que não existe surpresa nesta luta. Você trouxe alguma?")
f("O plano está pronto. É só executar.","camp","%s já tem o plano pronto. O que derruba um plano?")
f("Fiquei tempo demais esperando essa luta. Estou com fome.","fome","%s falou que esperou demais por esta luta. Você também esperou?")
f("Ganhar é o mínimo. Quero ganhar bonito.","bonus","%s não quer só ganhar, quer ganhar bonito. Vitória feia serve para você?")
f("Essa luta me coloca onde eu mereço estar.","fome","Para %s, a vitória coloca {ele|ela} no lugar certo. Onde ela coloca você?")
f("Quero a vitória e quero o bônus da noite.","bonus","%s já está contando com o bônus da noite. E você, já gastou o seu?")
f("Corte de peso tranquilo, cabeça boa. Sábado é festa.","camp","Festa: foi assim que %s chamou o sábado. Como foi o seu corte de peso?")
# --- momento
f("Ninguém me para faz tempo. Sábado não vai ser diferente.","sequencia","Ninguém para %s faz tempo. O que os outros erraram?")
f("Venho ganhando de todo mundo. %s é só o próximo da fila.","sequencia","%s colocou você na fila. Em que lugar da sua fila {ele|ela} está?")
f("Sequência boa não é sorte. É trabalho.","sequencia","%s diz que a sequência {dele|dela} não é sorte. Você concorda?")
f("Cada vitória me deixa com mais fome. Sábado tem mais uma.","sequencia","%s já conta com mais uma vitória no sábado. Como se tira a confiança de quem vem ganhando?")
f("Perdi a última e não dormi direito desde então. Sábado eu me recupero.","volta","%s perdeu a última e diz que não dorme direito. Quem vem de derrota é mais perigoso?")
f("Derrota ensina. Eu aprendi tudo que precisava.","aprender","%s garante que aprendeu com a derrota. Você viu essa luta?")
f("Todo mundo me deu como acabad{o|a}. Sábado eu respondo.","volta","%s diz que deram a carreira {dele|dela} por encerrada. Você também deu?")
f("Voltei para a academia no dia seguinte da derrota. Estou com sangue no olho.","volta","%s voltou a treinar no dia seguinte da derrota. O que você faz no dia seguinte de uma luta?")
f("A última ficou para trás. %s vai pagar por ela.","volta","%s quer que você pague pela derrota {dele|dela}. Aceita a conta?")
f("Aqui é a minha casa. Ninguém vem aqui e sai com a vitória.","casa","%s diz que ninguém ganha na casa {dele|dela}. Já ganhou com a arena inteira contra?")
f("Essa torcida vai me carregar. %s vai sentir o barulho.","casa","%s aposta no barulho da torcida. O barulho mexe com você?")
f("Lutar em casa me dá outro gás. Sábado é a minha noite.","casa","%s luta em casa e diz que isso dá outro gás. O que você ganha lutando fora?")
f("Minha cidade inteira vai estar aqui. Não tem como perder.","casa","A cidade inteira vai estar com %s. O que você vai ouvir quando entrar?")
f("Tenho mais luta do que %s tem de treino.","veterano","%s diz ter mais luta do que você tem de treino. Quanto pesa a experiência?")
f("Juventude não ganha luta. Experiência ganha.","veterano","%s aposta na experiência contra a sua idade. Quem está certo?")
f("Já vi muita promessa chegar e sumir. Sábado %s entra na lista.","veterano","%s falou de uma lista de promessas que sumiram e pôs você nela. Conhece alguém dessa lista?")
f("Os novatos sempre acham que é a vez deles. Ainda não é.","veterano","%s diz que ainda não é a sua vez. Quem decide isso?")
f("Meu tempo é agora. %s já teve o seu.","jovem","%s diz que o seu tempo já passou. Você sente isso no treino?")
f("Cheguei para ficar. Sábado é só o começo.","jovem","%s diz que chegou para ficar. O que você diria a {ele|ela} sobre ficar?")
f("Pode me chamar de novat{o|a}. Sábado eu sou {o|a} novat{o|a} que venceu.","jovem","%s aceita ser chamado de novato e fala em vencer. Você lembra da sua primeira luta grande?")
f("Tenho fôlego para cinco rounds e vontade para dez.","jovem","%s falou em fôlego de sobra. Até que round você vai no mesmo ritmo?")
f("Luta principal é lugar de quem decide. Eu decido.","principal","%s diz que luta principal é para quem decide. O que você já decidiu?")
f("Fechar a noite é responsabilidade. Eu gosto disso.","principal","%s gosta de fechar a noite. A espera no vestiário incomoda você?")
f("O povo pagou para ver a luta principal. Vou entregar.","principal","%s prometeu entregar o que o público pagou. O que o público leva de você?")
f("Últim{o|a} a entrar, primeir{o|a} a sair com o braço levantado.","principal","%s já se vê de braço levantado no fim da noite. E você, o que vê quando fecha os olhos?")
# --- história dos dois
f("Dessa vez não tem desculpa, %s.","rival","Sem desculpa desta vez, disse %s. Você deu alguma?")
f("Eu não esqueci. Sábado a conta chega.","rival","%s diz que não esqueceu. De que conta {ele|ela} está falando?")
f("%s falou demais nos últimos meses. Sábado acaba o assunto.","rival","%s reclama do que você falou nos últimos meses. Retira alguma coisa?")
f("Isso aqui é pessoal. Não vou fingir que não é.","rival","%s assumiu que é pessoal. Para você também é?")
f("Não gosto de %s e nunca vou gostar. Sábado todo mundo vai ver.","rival","%s disse na sua frente que não gosta de você. Dá para lutar com a cabeça fria assim?")
f("Tem coisa que só se resolve dentro do octógono. Essa é uma delas.","rival","%s só vê solução dentro do octógono. Depois de sábado, está resolvido?")
f("Da última vez foi detalhe. Agora é diferente.","perdeu","Detalhe: assim %s explicou a derrota para você. Foi detalhe?")
f("Assisti àquela luta cem vezes. Sei exatamente o que mudar.","perdeu","%s diz que viu a primeira luta cem vezes. Quantas vezes você viu?")
f("%s teve uma noite boa. Não vai ter duas.","perdeu","%s chamou a sua vitória de noite boa. Como você chama?")
f("Eu pedi essa revanche. Agora é cobrar.","perdeu","%s pediu a revanche e conseguiu. O que você ganha dando essa chance?")
f("Aquela derrota me ensinou mais do que muita vitória.","perdeu","%s diz que aprendeu muito ao perder para você. O que você aprendeu ao ganhar?")
f("Já ganhei uma vez. Vou ganhar de novo.","ganhou","%s já ganhou de você uma vez. O que foi diferente no camp agora?")
f("O resultado não muda. Só a data.","ganhou","Só muda a data, disse %s. O que mais mudou?")
f("%s quer revanche? Vai levar a segunda.","ganhou","%s falou em segunda derrota sua. O que você viu naquela luta que {ele|ela} não viu?")
f("Fiz uma vez, faço de novo e mais rápido.","ganhou","%s promete repetir, e mais rápido. Em que momento você perdeu a primeira?")
f("Nada mudou desde a última. Eu só melhorei.","ganhou","Nada mudou, segundo %s. Prove que mudou: o que é diferente em você?")
f("O cinturão é meu e vai continuar comigo.","campeao","%s diz que o cinturão continua com {ele|ela}. O que faz de você a pessoa que muda isso?")
f("Todo mundo quer o que é meu. Ninguém leva.","campeao","%s diz que todos tentam e ninguém leva. O que os outros não tentaram?")
f("Já defendi esse cinturão antes. Sábado é mais uma.","campeao","Mais uma defesa: é assim que %s vê o sábado. Como você vê?")
f("%s está ótim[o|a] para desafiante. Para [campeão|campeã], falta muito.","campeao","%s diz que falta muito para você ter o cinturão. Falta o quê?")
f("Quem quiser esse cinturão vai ter que arrancar de mim.","campeao","%s mandou arrancar o cinturão {dele|dela}. Por onde se começa?")
f("%s só está guardando o cinturão para mim.","desafiante","%s diz que você só está guardando o cinturão. Quanto pesa guardar?")
f("Faz tempo que eu espero essa chance. Não vou desperdiçar.","desafiante","%s esperou muito por esta chance. Você lembra da sua?")
f("Sábado tem {campeão novo|campeã nova}.","desafiante","%s já anunciou troca de cinturão para sábado. O que você responde para quem acreditou?")
f("%s vai lembrar desse cinturão com saudade.","desafiante","%s falou em saudade do cinturão. Já pensou na vida sem ele?")
f("Eu nasci para esse cinturão.","desafiante","%s diz que nasceu para o seu cinturão. E você, nasceu ou construiu?")

# --- fatos do seu lutador: última hora, fase ruim, empate
f("Treinei dois meses para outro nome. %s caiu de paraquedas.","ultimahora","%s disse que você caiu de paraquedas nesta luta. Por que aceitar sem camp completo?")
f("Trocaram o adversário e eu nem perguntei quem era.","ultimahora","%s nem perguntou quem era o novo adversário. O que {ele|ela} deveria saber?")
f("%s aceitou de última hora. Coragem tem, preparo eu duvido.","ultimahora","%s reconhece a sua coragem e duvida do preparo. Quantos rounds você tem hoje?")
f("%s não ganha faz tempo. Não vai ser comigo que volta a ganhar.","fase","%s lembrou que você não ganha faz tempo. O que está dando errado?")
f("Vi as últimas derrotas de %s. Está tudo lá, é só repetir.","fase","%s diz que as suas derrotas ensinam o caminho. O que mudou desde a última?")
f("Eu sei como é estar numa fase ruim. Só não vou ajudar %s a sair dela.","fase","%s falou da sua fase com respeito, mas não vai aliviar. O seu emprego está em jogo no sábado?")
f("Empate não paga conta. Desta vez alguém ganha.","empate","%s quer um vencedor desta vez. Para você, quem ganhou a primeira?")
f("Fiquei com aquela luta entalada. Sábado eu resolvo.","empate","Aquele empate ficou entalado em %s. Ficou em você também?")
f("Faltou um round na primeira. Eu trouxe ele hoje.","empate","%s diz que faltou um round na primeira luta. O que você teria feito nele?")

R={}  # assunto: respeito, provocar, ko, fin
R["ameaca"]=(["Cada um vende a luta do seu jeito. Eu treinei a luta inteira e respeito quem aceita entrar lá.","Já ouvi coisa pior no treino, de amigo. Deixa %s falar, eu escuto a minha equipe."],
 ["%s fala alto para ver se acredita.","Gravei o recado de %s. Vou usar de despertador."],
 ["Está avisado também: %s vai dormir antes da entrevista.","Aviso por aviso, o meu cabe numa mão só."],
 ["Ameaça não solta pescoço. %s vai bater três vezes e parar de falar.","Quando eu travar o quadril, %s vai procurar o microfone para pedir desculpa."])
R["desprezo"]=(["Não preciso que %s goste de mim. Preciso lutar bem no sábado.","É a opinião de quem vai estar na minha frente. Eu respeito a luta que vem com ela."],
 ["Engraçado, eu também procurei a melhor vitória de %s. Ainda estou procurando.","Tudo isso para esconder que aceitou a luta sem ler o meu nome direito."],
 ["Vou colocar o meu nome na memória de %s com um golpe só.","Quem fala de futuro assim não viu a minha mão chegando. Sábado termina em nocaute."],
 ["No chão ninguém é importante. %s vai descobrir isso com o meu braço no pescoço.","Pode me chamar do que quiser. Depois de bater, a gente conversa sobre lugar no card."])
R["treino"]=(["O treino me trouxe até aqui e eu tenho orgulho dele. O resto se vê com a porta fechada.","Eu treino como luto. %s também deve treinar bem, senão não estaria aqui."],
 ["Meus parceiros de treino batem mais forte que %s. E eles pedem desculpa.","%s anda perguntando do meu treino. Já é preocupação."],
 ["O que eu treino é nocaute. Sábado %s vê a versão completa.","Demolição leva tempo. Eu só preciso de um golpe."],
 ["Treinei a mesma finalização até enjoar. Falta aplicar em %s.","No treino eu solto quando batem. No sábado também, mas só depois que %s bater."])
R["elogio"]=(["O respeito é igual do lado de cá. Quem fala assim merece a minha melhor luta.","Agradeço. %s tem história e eu quero estar à altura no sábado."],
 ["Muito educad{o|a} eu também sou. Até a porta fechar.","%s fala bonito. Tomara que se defenda igual."],
 ["Retribuo o carinho aqui fora. Lá dentro é nocaute.","Gosto de %s. Vou ajudar a levantar depois do nocaute."],
 ["Aceito o abraço de %s. Só que o meu termina em finalização.","Com todo o respeito, sábado %s vai ter que bater."])
R["guerra"]=(["Se for guerra, que seja limpa. %s vai encontrar alguém que veio para lutar.","Não tenho medo de luta dura. Foi para isso que a gente treinou."],
 ["Guerra precisa de dois. Vamos ver se %s fica até o fim.","%s diz que não recua. Eu vi as lutas: recua, sim."],
 ["Guerra comigo é curta. Alguém cai, e não sou eu.","Se %s ficar parad[o|a] na minha frente, é nocaute."],
 ["Pode vir para cima. Quem vem para cima cai no meu clinch e termina batendo.","A guerra acaba quando a luta for para o chão."])
R["motivo"]=(["Todo mundo aqui luta por alguém. Eu respeito o motivo {dele|dela} e tenho o meu.","Quem me apoia não aparece na televisão. Sábado eu luto por essa gente."],
 ["Bonito. Mas a família não entra no octógono, e eu estou lá.","Eu não vim agradecer por estar aqui. Vim tomar o lugar de %s."],
 ["Que venha todo mundo. Vão ver um nocaute de perto.","Luto por quem me apoia e prometi um nocaute em casa. Vou cumprir."],
 ["Prometi levar uma finalização para casa. %s vai me ajudar com isso.","Vou agradecer do meu jeito: finalizando."])
R["aprender"]=(["Todo mundo aprende aqui, inclusive quem ganha. Quero uma boa luta.","Derrota ensina mesmo. Eu já tive as minhas aulas e estudei."],
 ["Se %s quer aula, sábado eu dou. A prova é no mesmo dia.","%s está sempre aprendendo. Já eu vim cobrar a matéria."],
 ["A lição de sábado é curta: mão alta. %s vai aprender do jeito difícil.","Vou ensinar como termina uma luta minha. Em nocaute."],
 ["Sábado a aula é de chão, com prova de estrangulamento.","%s vai aprender a hora de bater. É a lição mais importante."])
R["silencio"]=(["Eu entendo quem não gosta de falar. A luta é a parte boa mesmo.","Respeito o jeito {dele|dela}. Sábado a gente se entende."],
 ["%s economiza palavra porque a memória não ajuda na hora de explicar derrota.","Nunca vi alguém tão quiet[o|a] antes de apanhar."],
 ["Então falo pelos dois: acaba em nocaute.","%s não fala agora e não vai conseguir falar depois. Nocaute."],
 ["O único som que eu quero ouvir de %s é a mão batendo no chão.","Silêncio combina com finalização. Sábado vocês ouvem as três batidas."])
R["indiferenca"]=(["Eu assisti a tudo de %s e gostei do que vi. É luta séria.","Para mim importa, sim. Estudei %s e respeito a luta que vem."],
 ["%s não assistiu às minhas lutas? Explica a tranquilidade.","Tanto faz agora. Domingo %s vai lembrar o meu nome inteiro."],
 ["Quem não estuda descobre na hora. %s vai descobrir caindo.","Um nocaute resolve essa indiferença."],
 ["Quem não viu o meu jogo de chão vai conhecer por dentro. %s vai bater.","Tudo bem não saber quem eu sou. É só lembrar de bater."])
R["camp"]=(["Acredito que o camp foi bom. O meu também foi. Melhor para quem comprou ingresso.","Os dois chegam prontos. É assim que tem que ser."],
 ["Todo mundo faz o melhor camp da vida até a porta fechar.","%s tem plano. Eu tenho pressa de estragar."],
 ["Plano nenhum prevê a minha mão entrando. Sábado é nocaute.","O meu camp foi sobre uma coisa só: nocautear %s."],
 ["Eu treinei um caminho até as costas de %s. O resto é finalização.","Pode mudar o que quiser no camp. O pescoço continua no mesmo lugar."])
R["trabalho"]=(["É trabalho, e trabalho a gente faz direito. Respeito quem pensa assim.","Eu também vim para vencer. Sem conversa e sem raiva."],
 ["Bater o ponto? Sábado %s sai antes do fim do expediente.","%s quer ir cedo para casa. Eu ajudo."],
 ["O expediente de %s termina num nocaute.","Meu trabalho é nocaute. Sábado eu entrego."],
 ["Vou fazer hora extra no chão até %s bater.","Meu serviço é finalizar. Está combinado para sábado."])
R["fome"]=(["Fome eu também tenho. Que bom, a luta merece dois com vontade.","%s está num momento bom, e é contra gente assim que eu quero lutar."],
 ["Fome passa. Sábado %s sai de barriga cheia.","Se %s esperou tanto, podia ter esperado mais um pouco. Era mais seguro."],
 ["Vou resolver essa fome com um nocaute.","O lugar que %s quer está ocupado. E eu defendo com nocaute."],
 ["A espera de %s termina com três tapas no chão.","Quem chega com fome se joga. E quem se joga para cima de mim termina batendo."])
R["bonus"]=(["Bônus é consequência. Primeiro eu preciso ganhar de alguém bom como %s.","Vitória feia também conta. Se for bonita para os dois, melhor."],
 ["%s já está gastando dinheiro que é meu.","Ganhar bonito? Sábado %s vai se contentar em sair andando."],
 ["O bônus da noite sai do meu nocaute. Pode anotar.","Vai ser bonito, sim. Nocaute costuma ficar bem na foto."],
 ["O bônus de finalização já tem dono.","Bonito é ver alguém bater sem saber de onde veio o golpe. Sábado tem."])
R["sequencia"]=(["Sequência assim ninguém ganha de presente. %s merece o respeito, e eu quero a chance de parar.","Tiro o chapéu para o momento de %s. Sábado eu faço o meu trabalho."],
 ["Toda sequência acaba. Essa tem data: sábado.","Vi contra quem foi. %s vai estranhar quando alguém responder."],
 ["Vou parar %s do jeito mais rápido que existe. Nocaute.","A sequência termina na minha mão."],
 ["Ninguém parou %s ainda porque ninguém levou para o chão. Eu levo, e termina lá.","A sequência acaba com três batidas no chão."])
R["volta"]=(["Quem levanta depois de perder merece respeito. Espero a melhor versão de %s.","Derrota não acaba com ninguém. Vou lutar como se %s viesse de dez vitórias."],
 ["Eu não tenho nada a ver com a última de %s. Mas aceito a próxima.","Se %s já não dormia direito, é melhor nem pensar no sábado."],
 ["A recuperação fica para outro dia. Sábado é nocaute.","%s quer resposta. Vai receber uma, e vai estar deitad[o|a] para ouvir."],
 ["%s quer se levantar. Primeiro vai ter que sair de baixo de mim, e eu não solto.","Vou colocar mais uma no histórico. Dessa vez por finalização."])
R["casa"]=(["Vou ser bem recebid{o|a} ou vaiad{o|a}, e as duas coisas são normais. Respeito a casa de %s.","Torcida bonita faz a noite melhor para os dois. Lá dentro somos só nós dois."],
 ["Vou deixar a casa em silêncio. É a minha parte preferida.","A torcida grita, mas não levanta o braço para se defender."],
 ["A cidade inteira vai ver %s cair.","Nocaute em casa dos outros vale mais. É o que eu vim buscar."],
 ["Vai ficar tão quieto que todo mundo vai ouvir %s bater.","A torcida vai carregar %s mesmo. Depois da finalização."])
R["veterano"]=(["Aprendi vendo gente como %s. Por isso levo a sério cada palavra.","Experiência pesa, e eu respeito. Sábado eu mostro o que já aprendi."],
 ["%s conta as lutas. Eu conto as pancadas que já levou.","A lista de %s está velha. O meu nome vai em outra."],
 ["Experiência não segura queixo. Sábado é nocaute.","Vou aposentar esse discurso com um golpe."],
 ["%s conhece todas as posições. Vai reconhecer a que vai bater.","No chão a idade aparece rápido. Eu espero e finalizo."])
R["jovem"]=(["É bom ver gente nova com essa vontade. Vou dar a %s a luta que está pedindo.","Todo mundo começa com essa pressa. Respeito a coragem e não vou facilitar."],
 ["%s fala em tempo. Sábado vai conhecer o relógio: um round demora.","Chegou para ficar? Fica, então. No chão."],
 ["Todo mundo tem um primeiro nocaute sofrido. O de %s pode ser sábado.","Fôlego para dez rounds não ajuda em quem apaga no primeiro."],
 ["%s tem pressa. Pressa entrega o pescoço, e eu pego.","Vai aprender cedo a bater. Não é vergonha, é saúde."])
R["principal"]=(["Fechar a noite é um privilégio. Quero fazer uma luta que mereça esse lugar.","O público fica até tarde por nossa causa. %s e eu devemos uma boa luta."],
 ["%s gosta da luta principal. Vai gostar menos da parte em que eu entro.","Vou devolver o público mais cedo para casa. %s primeiro."],
 ["Vou fechar a noite com um nocaute. Ninguém vai precisar esperar as papeletas.","Principal comigo termina em nocaute, com a arena em pé."],
 ["A última cena da noite é %s batendo.","Fecho a noite no chão, com o braço de %s preso."])
R["rival"]=(["Já falei o que tinha para falar. No sábado eu quero lutar bem, só isso.","Não gosto de tudo o que aconteceu entre nós. Respeito que %s vai estar lá."],
 ["Não retiro nada. Se quiser, repito mais devagar para %s.","Pessoal? Eu nem lembrava de %s até mandarem o contrato."],
 ["Essa história acaba com um nocaute meu.","Não vai ter mais conversa depois de sábado. %s vai estar apagad[o|a]."],
 ["Vou segurar a finalização um segundo a mais. O árbitro que me tire.","Quando %s bater, o assunto está encerrado."])
R["perdeu"]=(["%s foi dur[o|a] na primeira e vai ser mais ainda agora. Comecei do zero no treino.","Ganhei uma vez, e isso não vale ponto no sábado. Respeito a revanche."],
 ["Cem vezes? Então %s já sabe como termina.","Foi detalhe, sim. O detalhe era eu."],
 ["Na revanche eu não deixo dúvida. Nocaute.","Dou a chance que %s pediu. Vai durar até a primeira mão entrar."],
 ["Vou finalizar para ninguém pedir a terceira.","%s estudou a luta em pé. Desta vez eu levo para o chão e acabo lá."])
R["ganhou"]=(["%s venceu e mereceu. Eu voltei para o treino e trabalhei em cima do que faltou.","Reconheço aquela noite. Sábado eu quero mostrar o que mudou."],
 ["%s ganhou de quem eu era. Vai ser estranho encontrar quem eu sou.","A data muda, e a sorte também."],
 ["Desta vez os juízes não opinam. Nocaute.","Fiquei esse tempo todo com um golpe guardado para %s."],
 ["Vou empatar a conta com uma finalização.","Estudei onde %s descansa na luta. É ali que eu pego o braço."])
R["campeao"]=(["Quem tem o cinturão merece respeito. Eu vim pedir do único jeito que se pede.","%s defendeu esse cinturão com coragem. Sábado eu tento ser melhor por uma noite."],
 ["Aproveita a foto com o cinturão, %s. É a última.","%s está há tanto tempo com ele que esqueceu que é emprestado."],
 ["Vou tomar o cinturão com um nocaute. Ninguém vai pedir para rever.","Falta uma mão bem dada. Sábado eu entrego."],
 ["%s não vai entregar o cinturão. Vai bater, e aí eu pego.","Começo pelo pescoço. O cinturão vem depois."])
R["desafiante"]=(["Lembro da minha primeira chance. Respeito a fome de quem chega.","%s fez por merecer estar aqui. Eu faço por merecer continuar."],
 ["Entra na fila das pessoas que nasceram para este cinturão.","%s já escolheu a parede. Pode pendurar um quadro."],
 ["Defendo este cinturão com nocaute. %s vai ver de perto e deitad[o|a].","Sonho termina quando a pessoa apaga. Sábado é nocaute."],
 ["O cinturão fica. %s leva a marca do estrangulamento.","Vou defender no chão, onde ninguém tira nada de mim. %s vai bater."])

R["ultimahora"]=(["Me ligaram e eu disse sim. É para isso que eu fico em forma. Respeito quem treinou para outro nome.","Não tive o camp inteiro. Tive a chance, e agradeço por ela."],
 ["%s teve dois meses de camp. Eu tive uma ligação. Vamos ver quem dormiu melhor.","Treinou tanto para outro nome que nem sabe o meu ponto fraco. Boa sorte."],
 ["Aceitei porque não pretendo ficar muito tempo lá dentro. Nocaute cedo.","Sem camp, o plano é curto: um golpe e casa."],
 ["Quem vem de última hora não quer luta longa. Eu vou finalizar.","Só preciso de uma chance no pescoço de %s. Ela aparece."])
R["fase"]=(["É verdade, a fase não é boa. Eu não fujo da pergunta e nem do treino.","As derrotas são minhas. Aprendi com cada uma e respeito quem me venceu."],
 ["%s escolheu a pior hora para me encontrar: eu não tenho mais nada a perder.","Quem conta com a minha fase ruim costuma esquecer de treinar."],
 ["A fase acaba com um nocaute. Sábado.","Repetir? Quero ver %s repetir alguma coisa com a minha mão no queixo."],
 ["Vou sair dessa fase com uma finalização, e %s vai estar na foto.","Uma finalização muda qualquer conversa. Sábado a conversa muda."])
R["empate"]=(["Foi uma luta dura e o empate foi justo. Quero ganhar sem deixar dúvida, com o mesmo respeito.","Ninguém saiu feliz daquela noite. Os dois merecem um resultado."],
 ["%s comemorou aquele empate. Eu vi.","Empate foi o melhor resultado que %s vai ter comigo."],
 ["Desta vez os juízes não precisam somar nada. Nocaute.","O round que faltou acaba em nocaute."],
 ["Vou resolver o empate no chão, com %s batendo.","Aquela luta terminou em pé. Esta termina numa finalização."])

QUEM={"livia":["silencio","indiferenca","trabalho","bonus","sequencia","principal","ultimahora","empate","perdeu","motivo","casa"],
 "nestor":["ameaca","desprezo","rival","campeao","desafiante","fome","jovem","ganhou"],
 "jair":["treino","camp","guerra","aprender","elogio","volta","veterano","fase"]}
P={ # presidente, depois da noite. %s = o atleta citado
"extra_fim":[("Acabei com a luta e vou para casa sem bônus?","nestor","%s acabou com a luta e ficou sem bônus. Quem escolheu errado?"),
 ("Fiz o que o público queria ver. Alguém da organização estava olhando?","nestor","%s perguntou se a organização estava olhando. Estava?"),
 ("O bônus ia pagar a reforma da casa da minha mãe. Paciência.","livia","%s contava com o bônus da noite. Vai ficar por isso mesmo?")],
"extra_dec":[("Ganhei, fiz a minha parte e o bônus foi para outro canto.","livia","%s venceu e ficou fora dos bônus. Qual foi o critério?"),
 ("Luta dura também devia contar para bônus.","jair","Eu já ganhei luta assim, e dói no dia seguinte. %s merecia alguma coisa a mais?")],
"juizes":[("Um juiz viu a minha luta. Os outros dois viram outra.","livia","Um juiz deu a vitória a %s. A organização concorda com ele?"),
 ("Eu ganhei. Quero que alguém me explique essas papeletas.","nestor","%s quer uma explicação para as papeletas. Você tem alguma?"),
 ("Não sei mais o que fazer para convencer esse pessoal.","jair","Eu perdi uma assim e nunca esqueci. O que você diz a %s hoje?")],
"anuncia":[("Pode mandar quem for. Eu assino hoje.","nestor","%s diz que assina hoje. Tem contrato em cima da mesa?"),
 ("O cinturão está aqui. Falta me dizerem contra quem.","livia","%s quer saber contra quem defende o cinturão. Você já sabe?")],
"aposenta":[("Eu ainda tenho luta para dar. Quem decide a hora sou eu.","jair","Eu disse a mesma coisa antes de parar. %s ainda tem luta para dar?"),
 ("Foram só umas noites ruins. Volto em três meses.","livia","%s fala em voltar em três meses. A organização vai marcar?")],
"casa_cheia":[("","livia","Casa cheia hoje. Quando a organização volta para cá?"),("","nestor","Venderam todos os lugares. Foi o card ou foi a cidade?")],
"elogio":[("","livia","Que nota você dá para a noite?"),("","jair","O pessoal do vestiário perguntou se você gostou. Gostou?")]}

# --- boxe: as mesmas frases, sem o que só existe no MMA, mais o que só se diz no ringue
BANE=re.compile(r'chão|finaliz|pescoço|a porta|MMA|quinze minutos|cinco rounds|preliminares|card\b|bônus',re.I)
def ringue(x):
    y=x.replace('no octógono','no ringue').replace('do octógono','do ringue').replace('o octógono','o ringue')
    return None if BANE.search(y) or 'octógono' in y else y
B=[ # (estilo do rival, frase, repórter, pergunta, assunto)
("pressao","A luta inteira andando para a frente. %s vai cansar de fugir.","jair","%s promete andar para a frente a luta toda. Você aguenta na corda?","corda"),
("pressao","O ringue tem quatro cantos e eu vou usar os quatro.","nestor","%s quer prender você nos quatro cantos. Qual é a saída?","corda"),
("distancia","%s não vai achar o meu rosto. Vai achar o meu jab.","jair","O jab de %s chega primeiro em quase todo mundo. Como se passa por ele?","jab"),
("distancia","Eu decido a distância. Sempre decidi.","livia","%s diz que decide a distância. Quem decide no sábado?","jab"),
("contra","Pode atacar. Eu gosto quando atacam.","nestor","%s convidou você a atacar. Vai aceitar o convite?","espera"),
("contra","Quem erra comigo paga no mesmo segundo.","jair","%s vive do erro dos outros. Você erra pouco?","espera"),
("corpo","Bato na costela até o braço baixar. Depois é fácil.","jair","%s avisou que vai na costela. Você treinou abdômen ou perna?","costela"),
("corpo","No quinto round %s vai estar respirando pela boca.","livia","%s marcou o quinto round para você perder o ar. Como está o seu preparo?","costela"),
("equilibrado","Luto do jeito que a luta pedir.","livia","%s diz que se adapta a qualquer luta. O que você vai pedir a {ele|ela}?","leitura"),
("equilibrado","Já vi de tudo no ringue. %s não traz novidade.","nestor","%s não espera novidade de você. Tem alguma guardada?","leitura"),
]
BR={"corda":(["Quem anda para a frente a luta inteira merece respeito. Eu treinei para girar e responder.","Vai ter hora na corda, sim. Faz parte, e eu me preparei para ela."],
  ["%s anda para a frente porque nunca aprendeu a andar para o lado.","A corda é minha amiga. Quem vai se machucar nela é %s."],
  ["Quem vem reto encontra a minha direita no caminho. Nocaute.","Não preciso fugir. Preciso de um passo para o lado e uma mão."]),
"jab":(["É um dos melhores jabs da categoria. Estudei muito e respeito.","%s tem alcance e sabe usar. O meu trabalho é diminuir o ringue."],
  ["Jab não derruba ninguém. O meu cruzado derruba.","%s vai jogar o jab e procurar onde eu estava."],
  ["Por baixo do jab tem espaço. É por ali que entra o nocaute.","Entro uma vez, limpo, e o árbitro conta até dez."]),
"espera":(["%s é inteligente e espera bem. Vou precisar de paciência.","Contra quem responde assim, cada ataque tem que ser pensado. Respeito isso."],
  ["Se %s só espera, vai esperar a noite inteira pelo resultado.","Quem vive do erro dos outros passa fome comigo."],
  ["Vou atacar e vou acabar com a luta. O convite está aceito.","A resposta de %s chega depois do meu nocaute."]),
"costela":(["Golpe no corpo dói mais que no rosto. Treinei muito para receber e para responder.","%s trabalha bem embaixo. Fiz o camp inteiro pensando nisso."],
  ["Quem abaixa para bater na costela oferece o queixo. Obrigad{o|a}, %s.","Pode bater na costela. Eu conto as que entrarem com uma mão só."],
  ["Quando %s abaixar a mão para buscar o corpo, acabou. Nocaute.","No quinto round %s já vai estar no vestiário."]),
"leitura":(["Quem se adapta assim é perigoso. Vou ter que mudar junto.","%s é completo. Uma luta dessas faz a gente melhorar."],
  ["Faz tudo e não faz nada muito bem. Conheço o tipo.","Se %s já viu de tudo, vai reconhecer a derrota."],
  ["Novidade? A mão que %s não vai ver chegar.","A luta vai pedir um nocaute, e eu vou dar."])}
BQUEM={"corda":"jair","jab":"jair","espera":"nestor","costela":"jair","leitura":"livia"}
BOXE_T=["ameaca","desprezo","elogio","guerra","motivo","aprender","silencio","indiferenca","camp","trabalho","fome","sequencia","volta","veterano","jovem","rival","perdeu","ganhou","campeao","desafiante","fase","empate"]
def boxe():
    resp={}
    for t in BOXE_T:
        r=[[y for y in map(ringue,g) if y] for g in R[t][:3]]
        assert all(r),(t,r)
        resp[t]={"respeito":r[0],"provocar":r[1],"ko":r[2]}
    for t,r in BR.items(): resp[t]={"respeito":r[0],"provocar":r[1],"ko":r[2]}
    quem={t:a for a,ts in QUEM.items() for t in ts}
    fr=[]
    for l,t,q in L:
        if t not in BOXE_T: continue
        a,c=ringue(l),ringue(q)
        if a and c: fr.append({"origem_fala":l,"diz":a,"tema":t,"quem":quem[t],"pergunta":c})
    est=[{"estilo":e,"diz":l,"tema":t,"quem":a,"pergunta":q,"rounds":8 if "quinto" in l else 0} for e,l,a,q,t in B]
    print('boxe:',len(fr),'frases aproveitadas',len(est),'de estilo')
    return {"frases":fr,"estilos":est,"respostas":resp}

def main(out):
    quem={t:a for a,ts in QUEM.items() for t in ts}
    assert set(quem)==set(R),set(quem)^set(R)
    temas={t:{"quem":quem[t],"respeito":r[0],"provocar":r[1],"ko":r[2],"fin":r[3]} for t,r in R.items()}
    usados={t for _,t,_ in L}
    assert usados==set(temas),(usados^set(temas))
    vistos=set()
    for l,t,q in L:
        assert l not in vistos,l; vistos.add(l)
    todas=[x for r in R.values() for g in r for x in g]
    assert len(set(todas))==len(todas)
    for x in todas+[q for _,_,q in L]+[x for r in BR.values() for g in r for x in g]+[x for r in B for x in (r[1],r[3])]+[x for v in P.values() for d,_,q in v for x in (d,q) if x]:
        assert x.count('%s')<=1,x
        assert '—' not in x and '  ' not in x and x[-1] in '.?!',x
    json.dump({"_":"Coletiva da semana da luta. Cada frase do adversário (Press.OPP_*) tem a pergunta que nasce dela e um assunto; cada assunto tem as respostas do atleta. Escrito à mão. %s é o adversário. Na pergunta, {ele|ela} segue o adversário; na resposta, {o|a} segue quem fala.",
      "frases":[{"diz":l,"tema":t,"pergunta":q} for l,t,q in L],"respostas":temas,
      "presidente":{k:[{"diz":d,"quem":q,"pergunta":p} for d,q,p in v] for k,v in P.items()},
      "boxe":boxe()},open(out,'w'),ensure_ascii=False,indent=1)
    print(len(L),'frases',len(temas),'assuntos',len(todas),'respostas')
if __name__=='__main__': main(sys.argv[1])
