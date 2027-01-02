class_name Press
extends RefCounted
## A semana da luta do empresário: a coletiva antes da noite e a entrevista no octógono depois.
##
## Coletiva (`presser_*`): o adversário fala primeiro, pelo jeito dele e pela história dos dois
## (rival, revanche, cinturão), e o lutador do jogador responde de um de três jeitos:
## - respeitar: moral e cabeça fria na luta;
## - provocar: hype da luta, rivalidade e fama, mas o adversário vem mais motivado. Esquentado
##   pode partir para cima (confusão, mais hype, multa da comissão); humilde não gosta de provocar;
## - prometer nocaute (ou finalização, para quem é do chão): fama agora e mais pressão na luta, com
##   menos fôlego. Depois da luta a promessa é cobrada (`after_fight`).
## A resposta fica guardada na luta (`Bout.press`), pesa na noite (`fight_mods`, somado à pesagem
## em Career.engine_for) e no hype da luta (`hype_reasons`, em Hype.bout).
##
## Entrevista no octógono (`talk_*`): logo depois do resultado, uma fala: pedir o cinturão, chamar
## alguém do ranking, agradecer a equipe, pedir revanche, reconhecer a derrota ou reclamar dos
## juízes. Chamar alguém esquenta a rivalidade, e rival aparece mais nas propostas (Matchmaker).

const OPP_HOT := [
	"%s nunca enfrentou ninguém como eu. Sábado acaba a brincadeira.",
	"Vou mandar %s de volta para as preliminares.",
	"Pode avisar a família de %s: não passa do segundo round.",
	"Olha a cara de %s. Já está com medo.",
	"Sábado eu tiro esse sorriso da cara de %s.",
	"Me deram %s de presente. Vou abrir sábado à noite.",
	"%s é b[om|oa] de treino. Luta de verdade é outra coisa.",
	"Depois de sábado todo mundo vai lembrar de %s, mas pelo motivo errado.",
	"Eu vou bater até o árbitro ficar com pena.",
	"Pode trazer a equipe inteira. Vai precisar de mais gente para apanhar.",
	"Já mandei fazer o pôster da minha próxima luta. %s não está nele.",
	"Sábado eu faço %s pedir para sair da categoria.",
	"Não vim para coletiva. Vim avisar o que vai acontecer.",
	"%s treinou para uma luta. Eu treinei para uma demolição.",
]
const OPP_HUMBLE := [
	"Respeito muito %s. Treinei duro e que vença o melhor.",
	"É uma honra dividir o octógono com %s.",
	"%s é dur[o|a]. Vai ser uma guerra bonita.",
	"Cada luta é um aprendizado. Sábado eu quero aprender e vencer.",
	"Admiro o caminho de %s. Por isso me preparei tanto.",
	"Não tenho nada de ruim para falar. Que seja uma noite bonita para os dois.",
	"Agradeço a %s por aceitar. Quero uma luta que o público lembre.",
	"Minha família vai estar aqui. Vou dar o meu melhor por eles.",
	"Sei que %s vem forte. Respeito, mas não vou recuar.",
	"Sou grat{o|a} por estar nesse card. Sábado é dar tudo.",
	"Deus no comando e muito treino nas costas. É isso.",
]
const OPP_COLD := [
	"Não tenho nada a dizer. Sábado eu falo lá dentro.",
	"Palavra não ganha luta.",
	"Treinei. Agora é lutar.",
	"Sábado.",
	"Perguntas sobre a luta? Respondo no octógono.",
	"Não assisto às lutas de %s. Não precisa.",
	"Eu não faço show. Eu faço trabalho.",
	"Peso batido, camp feito. Mais nada.",
	"Vocês vão ver. Eu não preciso falar.",
	"Tanto faz quem está do outro lado.",
]
const OPP_PLAIN := [
	"Chegou a hora. Sábado vocês vão ver a minha melhor versão.",
	"Fiz o melhor camp da minha vida.",
	"Vim para vencer, o resto é conversa.",
	"Não importa quem está do outro lado. Eu estou pront{o|a}.",
	"Sábado é dia de trabalho. Vou bater o ponto e ir para casa com a vitória.",
	"Mudei muita coisa nesse camp. Sábado vocês vão ver outra versão de mim.",
	"%s é dur[o|a], mas eu estou num momento muito bom.",
	"Treinei cada situação dessa luta. Não tem surpresa.",
	"O plano está pronto. É só executar.",
	"Fiquei tempo demais esperando essa luta. Estou com fome.",
	"Ganhar é o mínimo. Quero ganhar bonito.",
	"Essa luta me coloca onde eu mereço estar.",
	"Quero a vitória e quero o bônus da noite.",
	"Corte de peso tranquilo, cabeça boa. Sábado é festa.",
]
## O que o momento do adversário puxa para a fala dele (somado ao jeito dele).
const OPP_STREAK := [
	"Ninguém me para faz tempo. Sábado não vai ser diferente.",
	"Venho ganhando de todo mundo. %s é só o próximo da fila.",
	"Sequência boa não é sorte. É trabalho.",
	"Cada vitória me deixa com mais fome. Sábado tem mais uma.",
]
const OPP_AFTER_LOSS := [
	"Perdi a última e não dormi direito desde então. Sábado eu me recupero.",
	"Derrota ensina. Eu aprendi tudo que precisava.",
	"Todo mundo me deu como acabad{o|a}. Sábado eu respondo.",
	"Voltei para a academia no dia seguinte da derrota. Estou com sangue no olho.",
	"A última ficou para trás. %s vai pagar por ela.",
]
const OPP_HOME := [
	"Aqui é a minha casa. Ninguém vem aqui e sai com a vitória.",
	"Essa torcida vai me carregar. %s vai sentir o barulho.",
	"Lutar em casa me dá outro gás. Sábado é a minha noite.",
	"Minha cidade inteira vai estar aqui. Não tem como perder.",
]
const OPP_VET := [
	"Tenho mais luta do que %s tem de treino.",
	"Juventude não ganha luta. Experiência ganha.",
	"Já vi muita promessa chegar e sumir. Sábado %s entra na lista.",
	"Os novatos sempre acham que é a vez deles. Ainda não é.",
]
const OPP_YOUNG := [
	"Meu tempo é agora. %s já teve o seu.",
	"Cheguei para ficar. Sábado é só o começo.",
	"Pode me chamar de novat{o|a}. Sábado eu sou {o|a} novat{o|a} que venceu.",
	"Tenho fôlego para cinco rounds e vontade para dez.",
]
const OPP_MAIN := [
	"Luta principal é lugar de quem decide. Eu decido.",
	"Fechar a noite é responsabilidade. Eu gosto disso.",
	"O povo pagou para ver a luta principal. Vou entregar.",
	"Últim{o|a} a entrar, primeir{o|a} a sair com o braço levantado.",
]

## As respostas da coletiva, por postura e por contexto (quem é o adversário, onde é a luta). Cada
## luta sorteia uma frase fixa (hash da luta), preferindo as que cabem no contexto (todas as que
## valem entram juntas no sorteio).
const RESPECT := [
	"Respeito todo adversário. Sábado vence quem treinou mais.",
	"%s merece estar aqui. Eu também. Sábado a gente resolve com respeito.",
	"Não tenho nada contra %s. É trabalho, e eu levo o meu trabalho a sério.",
	"Fiz a minha parte no camp. Agora é entrar, lutar e apertar a mão depois.",
	"Grande atleta. Por isso mesmo eu treinei como nunca.",
	"Respeito muito o que %s construiu. Sábado eu quero construir o meu.",
	"Não preciso diminuir ninguém para acreditar em mim.",
	"Que seja uma grande luta. O resto a gente vê sábado.",
	"O trabalho foi feito em silêncio. Sábado ele aparece.",
	"Estou focad{o|a} em mim, não em %s.",
	"Agradeço pela oportunidade. Vou honrar cada minuto dela.",
	"Cada um tem o seu jogo. Sábado o melhor jogo vence.",
	"Não tem inimigo aqui. Tem dois atletas querendo a mesma coisa.",
	"Treinei para tudo que %s faz bem. Agora é mostrar.",
	"Respeito fora, guerra dentro. É assim que eu sou.",
]
const RESPECT_HOT := [
	"Fala o que quiser. Eu vim para lutar.",
	"Grito não ganha round. Sábado a conversa é outra.",
	"Deixa %s falar. Quem fala muito costuma cansar antes.",
	"Quem grita é quem tem medo. Eu estou tranquil{o|a}.",
	"Pode falar o que quiser. Eu escuto o meu treinador.",
	"Tanta energia gasta aqui vai faltar no terceiro round.",
	"Não vou descer para esse nível. Sábado eu subo.",
	"Fica nervoso agora. Sábado eu fico calm{o|a}.",
]
const RESPECT_VET := [
	"Cresci vendo %s lutar. Vai ser uma honra, mas eu vim para vencer.",
	"%s abriu caminho para gente como eu. Por isso mesmo eu quero vencer.",
	"Experiência ganha luta. Mas fome também.",
	"Lutar com %s é uma prova. Quero passar nela.",
	"Respeito a história de %s. Sábado eu escrevo a minha.",
]
const RESPECT_CHAMP := [
	"O cinturão está em boas mãos. Sábado ele muda de dono.",
	"%s honrou esse cinturão. Agora é a minha vez.",
	"[Campeão|Campeã] merece respeito. Eu vim tirar o cinturão com respeito.",
	"Sábado eu luto contra o melhor da categoria. É assim que eu queria.",
	"Não estou aqui para tirar foto com o cinturão. Vim levar.",
	"O cinturão pesa. Eu treinei para carregar.",
]
const RESPECT_HOME := [
	"Lutar em casa é outra coisa. Vou dar orgulho para essa gente.",
	"Minha cidade me criou. Sábado eu devolvo com vitória.",
	"Vou ouvir essa torcida e vou lutar por cada um deles.",
	"Lutar perto da família muda tudo. Vou dar orgulho.",
	"Essa arena vai tremer. E eu vou estar pront{o|a}.",
	"Cresci sonhando lutar aqui. Não vou desperdiçar.",
]
const RESPECT_REMATCH := [
	"Da primeira vez foi duro. Dessa vez vai ser também.",
	"A gente se conhece bem. Vai ser uma luta de xadrez.",
	"Ninguém faz revanche à toa. É porque a primeira foi grande.",
	"Assisti a nossa primeira luta muitas vezes. Estou pront{o|a} para a segunda.",
	"O que passou, passou. Sábado é outra história.",
]
const RESPECT_STREAK := [
	"%s vem numa sequência bonita. Toda sequência acaba um dia.",
	"Ganhar seguido é difícil. Por isso quero ser quem interrompe.",
	"Respeito a fase de %s. Mas a minha também é boa.",
	"Sequência é estatística. Sábado é luta.",
]
const RESPECT_YOUNG := [
	"%s tem futuro. Sábado eu mostro que o presente é meu.",
	"Promessa boa. Mas promessa não ganha round.",
	"Gosto de ver gente nova chegando. Só não vou facilitar.",
	"Já fui jovem e com pressa. A pressa costuma perder.",
]
const RESPECT_MAIN := [
	"Fechar a noite é um privilégio. Vou fazer valer.",
	"Luta principal é o lugar que eu sempre quis. Vou honrar.",
	"Todo mundo vai estar olhando. Melhor ainda.",
	"O card inteiro vai esperar por nós. Que seja a melhor luta da noite.",
]
const TAUNT := [
	"Pode treinar o quanto quiser. Sábado não vai adiantar.",
	"%s é b[om|oa] de entrevista. Pena que a luta não é no microfone.",
	"Assisti às lutas de %s. Dormi no segundo round.",
	"Sábado eu mostro para %s por que ninguém quis essa luta comigo.",
	"Fizeram o pôster com nós dois do mesmo tamanho. Foi generosidade.",
	"%s tem um bom treinador. Pena que o treinador não luta no sábado.",
	"Vi o camp de %s nas redes. Muita foto, pouco treino.",
	"Sábado vai ser rápido. Pode deixar o carro ligado.",
	"%s está aqui para completar o card.",
	"Não vou nem suar. Pode guardar a toalha.",
	"Escolhi essa luta. Escolhi porque é fácil.",
	"Assisti %s treinar. Fiquei com sono de novo.",
	"Pode vir com o plano que quiser. Eu já sei todos.",
	"%s é a última parada antes do que eu quero de verdade.",
]
const TAUNT_VS_GRAPPLER := [
	"Quero ver %s me derrubar. Vai ter que me carregar no colo.",
	"Se %s quiser abraço, que procure a família. Comigo é trocação.",
	"%s vai passar a luta olhando para as minhas pernas. E levando joelhada.",
	"Tenta a queda, %s. O uppercut fica esperando.",
	"Abraço é para o fim da luta, quando eu ajudar %s a levantar.",
	"Sem chão, %s não tem nada. E eu não vou dar chão.",
	"Pode tentar agarrar. Vai ser a coisa mais cansativa que %s já fez.",
]
const TAUNT_VS_STRIKER := [
	"%s só sabe lutar em pé. No chão eu mostro o resto do esporte.",
	"Mão pesada não serve de nada de costas para a lona.",
	"Na primeira queda %s vai lembrar que MMA não é kickboxing.",
	"Mão pesada só serve de pé. Eu não vou deixar %s ficar de pé.",
	"%s nunca sentiu peso em cima. Sábado vai sentir o meu.",
	"Pode chutar o ar. Eu entro na cintura e acabou.",
	"Já finalizei gente mais perigosa em pé do que %s.",
]
const TAUNT_AFTER_LOSS := [
	"%s ainda não se recuperou da última. Sábado vai lembrar dela.",
	"%s vem de derrota e vai sair com outra.",
	"Ainda dá tempo de desistir da luta, %s.",
	"A última derrota foi aviso. A de sábado vai ser certeza.",
	"Sei que %s ainda sonha com a última luta. Sábado tem pesadelo novo.",
]
const TAUNT_VET := [
	"Respeito a carreira de %s. Sábado eu aposento.",
	"%s já foi b[om|oa] de luta. Já foi.",
	"Sábado eu faço a festa de despedida de %s.",
	"Respeito os mais velhos. Por isso vou acabar rápido.",
	"%s tem mais cicatriz que futuro.",
	"Sábado eu pego o bastão. Pena que vai ser no queixo.",
]
const TAUNT_HOT := [
	"Fala bastante. Sábado quem fala sou eu.",
	"Grita mais alto, %s. Sábado não vai ter voz.",
	"Quanto mais %s fala, mais eu quero que chegue sábado.",
	"Esse showzinho é medo. Todo mundo aqui sabe.",
	"Guarda a raiva para o octógono. Vai precisar.",
]
const TAUNT_ME_HOT := [
	"Pode ir se despedindo do ranking, %s.",
	"Olha bem para mim, %s. É a última coisa que você vai ver de pé.",
	"Olha para mim quando eu falo com você, %s.",
	"Vou bater tanto que a sua família vai me pedir desculpa, %s.",
	"Sábado eu te pego, %s. E ninguém vai separar.",
	"Vem aqui agora, %s. Não precisa esperar sábado.",
	"Não suporto nada em você, %s. Sábado eu resolvo.",
]
const TAUNT_REMATCH_WON := [
	"Já te venci uma vez, %s. Vou repetir para você decorar.",
	"%s pediu revanche. Eu dou: mesmo resultado, menos tempo.",
	"Não sei o que %s espera de diferente. Eu continuo igual. Melhor.",
	"Da primeira vez eu fui educad{o|a}. Dessa vez não.",
]
const TAUNT_REMATCH_LOST := [
	"%s ganhou uma. Não vai contar essa história duas vezes.",
	"Aquela vitória subiu à cabeça de %s. Sábado eu desço.",
	"Você teve sorte, %s. Sorte não dura.",
	"Sonho com essa luta desde o dia da derrota. Sábado eu acordo vencendo.",
]
const TAUNT_CHAMP := [
	"Esse cinturão está bonito em %s. Vai ficar melhor em mim.",
	"%s defendeu o cinturão contra gente fraca. Agora chegou gente de verdade.",
	"[Campeão|Campeã] de papel. Sábado eu rasgo.",
	"Pode polir o cinturão, %s. Quero ele brilhando quando eu levar.",
	"%s está no topo porque ainda não lutou comigo.",
]
const TAUNT_HOME := [
	"Você veio na minha casa, %s. Aqui a regra é minha.",
	"Essa torcida vai te engolir antes de mim, %s.",
	"Ninguém sai daqui com vitória sobre mim. Nem %s.",
	"Aproveita a vista da minha cidade, %s. É a última coisa bonita do fim de semana.",
]
const TAUNT_YOUNG := [
	"%s ainda está aprendendo. Sábado eu dou a aula.",
	"Vou ensinar para %s o que a academia não ensinou.",
	"Promessa? Sábado eu cancelo.",
	"%s chegou cedo demais na luta errada.",
]
const PROMISE_KO := [
	"Não passa do segundo round. Pode escrever.",
	"Primeiro round. Uma mão certa e acabou.",
	"Avisa o árbitro para ficar perto. Vai acabar cedo.",
	"Os juízes podem tirar folga sábado.",
	"Meu palpite? Vitória por nocaute. Pode guardar esse vídeo.",
	"Contei: três golpes. Não preciso de mais.",
	"%s não vai ouvir o gongo do segundo round.",
	"Vai ter nocaute e vai ser bonito. Tira o celular do bolso.",
	"Minha mão direita já sabe o endereço.",
	"Vou apagar a luz de %s antes do intervalo.",
	"Pode reservar o bônus de nocaute da noite. É meu.",
	"Uma entrada certa e %s acorda no vestiário.",
]
const PROMISE_SUB := [
	"Vai bater antes do terceiro round. Pode escrever.",
	"Quando a luta for para o chão, %s vai bater. É só questão de tempo.",
	"Já escolhi o braço. Só falta %s descobrir qual.",
	"Os juízes podem tirar folga sábado.",
	"Sábado %s vai bater. Braço ou pescoço, eu decido lá.",
	"Quando eu pegar as costas, acabou.",
	"Vou finalizar e ainda vou ajudar %s a levantar.",
	"Já ensaiei a finalização mil vezes. Sábado é a mil e uma.",
	"No chão eu sou outro esporte. %s vai descobrir.",
	"%s vai bater tão rápido que o árbitro nem chega perto.",
	"Triângulo, chave de braço ou mata-leão. %s escolhe, eu executo.",
	"Pode mandar o bônus de finalização para a minha conta.",
]
const OPP_RIVAL := [
	"Dessa vez não tem desculpa, %s.",
	"Eu não esqueci. Sábado a conta chega.",
	"%s falou demais nos últimos meses. Sábado acaba o assunto.",
	"Isso aqui é pessoal. Não vou fingir que não é.",
	"Não gosto de %s e nunca vou gostar. Sábado todo mundo vai ver.",
	"Tem coisa que só se resolve dentro do octógono. Essa é uma delas.",
]
const OPP_REMATCH_LOST := [
	"Da última vez foi detalhe. Agora é diferente.",
	"Assisti àquela luta cem vezes. Sei exatamente o que mudar.",
	"%s teve uma noite boa. Não vai ter duas.",
	"Eu pedi essa revanche. Agora é cobrar.",
	"Aquela derrota me ensinou mais do que muita vitória.",
]
const OPP_REMATCH_WON := [
	"Já ganhei uma vez. Vou ganhar de novo.",
	"O resultado não muda. Só a data.",
	"%s quer revanche? Vai levar a segunda.",
	"Fiz uma vez, faço de novo e mais rápido.",
	"Nada mudou desde a última. Eu só melhorei.",
]
const OPP_REMATCH_DRAW := [
	"Empate não paga conta. Desta vez alguém ganha.",
	"Fiquei com aquela luta entalada. Sábado eu resolvo.",
	"Faltou um round na primeira. Eu trouxe ele hoje.",
]
## O que ele diz de quem aceitou de última hora e de quem vem perdendo.
const OPP_SHORT := [
	"Treinei dois meses para outro nome. %s caiu de paraquedas.",
	"Trocaram o adversário e eu nem perguntei quem era.",
	"%s aceitou de última hora. Coragem tem, preparo eu duvido.",
]
const OPP_SLUMP := [
	"%s não ganha faz tempo. Não vai ser comigo que volta a ganhar.",
	"Vi as últimas derrotas de %s. Está tudo lá, é só repetir.",
	"Eu sei como é estar numa fase ruim. Só não vou ajudar %s a sair dela.",
]
const OPP_CHAMP := [
	"O cinturão é meu e vai continuar comigo.",
	"Todo mundo quer o que é meu. Ninguém leva.",
	"Já defendi esse cinturão antes. Sábado é mais uma.",
	"%s está ótim[o|a] para desafiante. Para [campeão|campeã], falta muito.",
	"Quem quiser esse cinturão vai ter que arrancar de mim.",
]
const OPP_CHALLENGER := [
	"%s só está guardando o cinturão para mim.",
	"Faz tempo que eu espero essa chance. Não vou desperdiçar.",
	"Sábado tem {campeão novo|campeã nova}.",
	"%s vai lembrar desse cinturão com saudade.",
	"Eu nasci para esse cinturão.",
]

## O que sai na imprensa depois de cada resposta (%s = o seu lutador; na provocação, o adversário).
const NEWS_RESPECT := [
	"%s não entra no jogo e sai da coletiva com a cabeça no lugar.",
	"%s responde com calma e a coletiva acaba sem confusão.",
	"A imprensa queria briga, mas %s não morde a isca. A equipe gosta.",
	"%s fala pouco, sorri para as câmeras e vai embora pensando só na luta.",
]
const NEWS_TAUNT := [
	"A provocação vira manchete e a luta contra %s ganha interesse.",
	"As redes compram a briga: todo mundo quer ver a luta contra %s.",
	"A provocação a %s corre o país e os ingressos começam a sumir.",
	"%s não gosta do que ouve, e a luta vira o assunto da semana.",
]
const NEWS_PROMISE_KO := [
	"%s promete nocaute e a imprensa compra a promessa.",
	"%s crava o nocaute ao vivo. Agora vai ter que cumprir.",
	"%s promete vencer por nocaute e a torcida já cobra o resultado.",
]
const NEWS_PROMISE_SUB := [
	"%s promete finalização e a imprensa compra a promessa.",
	"%s garante que a luta termina com alguém batendo.",
	"Promessa feita: %s diz que a luta acaba no chão.",
]

## Entrevista no octógono: as falas de cada escolha (%s = quem é chamado, a equipe ou o adversário).
const TALK_BELT := [
	"Eu quero o cinturão. %s, você sabe onde me achar.",
	"%s, chega de fugir. O próximo sou eu.",
	"Já fiz tudo que tinha que fazer. %s, agora é você e eu.",
	"Ninguém na categoria quer me enfrentar. Então me dá o campeão: %s.",
	"%s, guarda bem esse cinturão. Ele já tem dono novo.",
	"Presidente, está vendo? Me coloca com %s.",
	"Essa foi a última parada antes do título. %s, se prepara.",
	"%s, agora quero uma chance pelo seu cinturão. Vamos marcar?",
]
const TALK_CALL_TOP := [
	"Quem é o próximo? %s, estou esperando.",
	"%s, você é o próximo da fila? Então vem.",
	"Limpei a categoria. Falta %s.",
	"%s, eu sei que você assistiu. Quero você.",
	"Mais um na conta. %s, a sua vez chegou.",
]
const TALK_CALL := [
	"%s, a sua vez está chegando.",
	"%s, eu vi você rindo na plateia. Agora fala aqui.",
	"Quero %s. Ninguém mais.",
	"%s, você está na minha frente no ranking. Não por muito tempo.",
	"Me dá %s na próxima. Pode ser em casa ou fora.",
	"%s, para de me provocar nas redes e assina o contrato.",
]
const TALK_TEAM := [
	"Essa vitória é da minha equipe. Obrigad{o|a}, %s!",
	"Ninguém ganha sozinho. %s, isso aqui é de vocês!",
	"Meu treinador acreditou quando ninguém acreditava. Valeu, %s!",
	"Cada round foi ensaiado na academia. %s, esse braço levantado é nosso!",
	"Quero agradecer a todo mundo da %s. Vocês aguentaram o meu humor no corte de peso.",
	"Família, equipe e torcida. %s, a gente chegou!",
]
const TALK_TEAM_DRAW := [
	"Não foi o resultado que eu queria, mas a minha equipe foi gigante. Obrigad{o|a}, %s!",
	"Empate dói, mas eu saio de cabeça erguida. %s, valeu por tudo.",
]
const TALK_REMATCH := [
	"Quero a revanche. Essa história não acabou.",
	"%s, essa não acabou. Quero de novo.",
	"Uma noite ruim não define nada. Me dá a revanche.",
	"Quero %s de novo, no mesmo lugar, o quanto antes.",
	"Vou voltar e vou cobrar essa, %s.",
]
const TALK_REMATCH_DRAW := [
	"Empate não resolve nada. Quero de novo.",
	"Ninguém saiu daqui satisfeito. %s, vamos de novo.",
	"Essa luta merece um vencedor. Quero de novo.",
	"Mais um round e eu ganhava. %s, me dá a revanche.",
]
const TALK_JUDGES := [
	"Eu ganhei essa luta. Os juízes viram outra coisa.",
	"Todo mundo aqui viu quem ganhou. Menos três pessoas.",
	"Respeito %s, mas não esse resultado.",
	"Eu vi a luta de dentro e eu venci. Quero que revisem.",
	"Essa decisão é ruim para o esporte.",
]
const TALK_ACCEPT := [
	"Hoje não foi o meu dia. Volto mais forte.",
	"Parabéns para %s. Mereceu.",
	"Perdi para alguém muito bom. Amanhã eu volto para a academia.",
	"Dói, mas faz parte. Obrigad{o|a} a quem ficou comigo.",
	"Não tem desculpa. Hoje %s estava melhor.",
	"Vou assistir, aprender e voltar. Isso não termina aqui.",
]

const BOOK := "res://data/world/coletiva.json"
const Vozes := preload("res://scripts/systems/combate_vozes.gd")
static var _book: Dictionary = {}

## Rivalidade que a provocação acende (com confusão, mais).
const TAUNT_HEAT := 16.0
const BRAWL_HEAT := 28.0
## Multa da comissão na confusão (parte da bolsa de entrada de quem partiu para cima).
const BRAWL_FINE := 0.1
## Entrevista: o calor que cada chamada acende.
const CALL_HEAT := 20.0
const REMATCH_CALL_HEAT := 22.0
const JUDGES_HEAT := 12.0


# --- Coletiva ------------------------------------------------------------------------------

## O lutador do jogador nesta luta (ou null). Presidente não dá coletiva de lutador.
static func mine(w: GameWorld, b: Bout) -> Fighter:
	if w == null or b == null or w.is_president():
		return null
	var fa := w.fighter(b.a)
	if w.is_user_fighter(fa):
		return fa
	var fb := w.fighter(b.b)
	return fb if w.is_user_fighter(fb) else null


## A coletiva espera resposta: semana da luta, luta marcada, ninguém falou ainda.
static func presser_open(w: GameWorld, b: Bout) -> bool:
	return b != null and b.status == "marcada" and b.week == w.week and not b.press.has("k") and mine(w, b) != null


static func done(b: Bout) -> bool:
	return b != null and b.press.has("k")


static func _rng(w: GameWorld, b: Bout, tag: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, b.id, tag])
	return r


static func _pick(lst: Array, seed_v: int) -> String:
	return String(lst[absi(seed_v) % lst.size()])


static var _sx: RegEx
static var _cx: RegEx


## A frase pronta: "%s" vira o nome de quem é citado, "{o|a}" concorda com quem fala e "[o|a]" com
## quem é citado.
static func _say(line: String, speaker: Fighter, who: String, cited: Fighter = null) -> String:
	if line.contains("%s"):
		line = line % who
	if line.contains("|"):
		if _sx == null:
			_sx = RegEx.create_from_string("\\{([^{}|]*)\\|([^{}|]*)\\}")
			_cx = RegEx.create_from_string("\\[([^\\[\\]|]*)\\|([^\\[\\]|]*)\\]")
		line = _sx.sub(line, "$2" if speaker != null and speaker.is_female() else "$1", true)
		line = _cx.sub(line, "$2" if cited != null and cited.is_female() else "$1", true)
	return line


## Junta as listas de contexto que valem nesta luta (vazia se nenhuma).
static func _ctx(pairs: Array) -> Array:
	var out: Array = []
	for pr: Array in pairs:
		if bool(pr[0]):
			out.append_array(pr[1])
	return out


## Se a luta é revanche: 0 não, 1 o meu lutador venceu a última, -1 perdeu a última, 2 empate.
static func _rematch(me: Fighter, opp: Fighter) -> int:
	var r := 0
	for h: Dictionary in me.history:
		if int(h.get("opp", -1)) == opp.id:
			var res := String(h.get("res", ""))
			r = 1 if res == "V" else (-1 if res == "D" else 2)
	return r


## O que o adversário diz primeiro (pelo jeito dele, pela história dos dois e pelo momento dele).
static func opp_line(w: GameWorld, b: Bout) -> String:
	if b.press.has("ol"):
		return String(b.press["ol"])
	var me := mine(w, b)
	if me == null:
		return ""
	return _say(_opp_raw(w, b, me), w.fighter(b.other(me.id)), me.short_name(), me)


## A frase dele antes de entrar o nome: é ela que aponta o assunto no livro da coletiva.
static func _opp_raw(w: GameWorld, b: Bout, me: Fighter) -> String:
	var opp := w.fighter(b.other(me.id))
	var s := hash([b.id, "fala"])
	if Rivalry.heat(w, me, opp) >= Rivalry.NAMED:
		return _pick(OPP_RIVAL, s)
	if b.title and w.rank_of(opp) == 0:
		return _pick(OPP_CHAMP, s)
	if b.title and w.rank_of(me) == 0:
		return _pick(OPP_CHALLENGER, s)
	if b.short_notice == me.id:
		return _pick(OPP_SHORT, s)
	match _rematch(me, opp):
		1: return _pick(OPP_REMATCH_LOST, s)
		-1: return _pick(OPP_REMATCH_WON, s)
		2: return _pick(OPP_REMATCH_DRAW, s)
	if me.streak <= -2 and absi(s) % 10 < 6:
		return _pick(OPP_SLUMP, s / 10)
	var lst: Array = OPP_PLAIN
	if Persona.hothead(opp):
		lst = OPP_HOT
	elif Persona.has(opp, "humilde"):
		lst = OPP_HUMBLE
	elif Persona.has(opp, "frio"):
		lst = OPP_COLD
	# O momento dele entra às vezes (o frio quase nunca fala disso).
	var ev := w.event(b.event_id)
	var lost_last := not opp.history.is_empty() and String((opp.history.back() as Dictionary).get("res", "")) == "D"
	var ctx := _ctx([
		[opp.streak >= 3, OPP_STREAK], [lost_last, OPP_AFTER_LOSS],
		[ev != null and ev.nation == opp.nation and ev.nation != me.nation, OPP_HOME],
		[w.age_of(opp) >= 34 and w.age_of(me) <= w.age_of(opp) - 5, OPP_VET],
		[w.age_of(opp) <= 24 and w.age_of(me) >= w.age_of(opp) + 4, OPP_YOUNG], [b.main_event, OPP_MAIN],
	])
	var share := 2 if lst == OPP_COLD else 5
	if not ctx.is_empty() and absi(s) % 10 < share:
		lst = ctx
	return _pick(lst, s / 10)


# --- O livro da coletiva -------------------------------------------------------------------

## Cada frase do adversário tem a pergunta que nasce dela e um assunto, e cada assunto tem as
## respostas (`data/world/coletiva.json`, escrito à mão).
static func _pages() -> Dictionary:
	if _book.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(BOOK))
		if data is Dictionary:
			var lines := {}
			for row: Dictionary in (data as Dictionary).get("frases", []):
				lines[String(row["diz"])] = row
			_book = {"frases": lines, "respostas": data.get("respostas", {}), "presidente": data.get("presidente", {}), "boxe": data.get("boxe", {})}
	return _book


## O que o repórter pergunta sobre a frase que acabou de ouvir: {diz, tema, pergunta}.
static func _page(w: GameWorld, b: Bout, me: Fighter) -> Dictionary:
	return (_pages().get("frases", {}) as Dictionary).get(_opp_raw(w, b, me), {})


static func _answers(tema: String) -> Dictionary:
	return (_pages().get("respostas", {}) as Dictionary).get(tema, {})


## Assuntos que se parecem: a resposta de um quase serve no outro, então nunca entra como isca.
const KIN := [["ameaca", "desprezo", "guerra", "rival", "indiferenca", "treino"], ["elogio", "aprender", "motivo", "trabalho"],
	["camp", "treino", "fome", "ultimahora"], ["sequencia", "volta", "fase", "perdeu", "ganhou", "empate"],
	["campeao", "desafiante", "principal", "bonus", "fome"], ["veterano", "jovem", "aprender"]]
## Assuntos que só servem a uma conversa: dá para ver que a resposta está fora de lugar.
const BAIT := ["casa", "veterano", "jovem", "campeao", "desafiante", "ultimahora", "empate", "sequencia", "bonus", "motivo", "elogio", "silencio", "camp", "volta", "aprender", "principal"]


## A coletiva jogada pelo atleta: `n` falas do adversário que cabem nesta luta (uma delas vem do repórter), cada uma com quatro
## respostas. Duas são do assunto, em tons diferentes; as outras duas respondem a outra conversa.
## [{"press", "name", "said", "t", "tema", "opts": [{"t", "tone", "ok", "id"}]}]
static func duel(w: GameWorld, b: Bout, n: int) -> Array:
	var me := mine(w, b)
	if me == null:
		return []
	var opp := w.fighter(b.other(me.id))
	var r := _rng(w, b, "duelo")
	var lines: Array = [_opp_raw(w, b, me)]
	var more := _opp_pool(w, b, me)
	for i in more.size():
		var k := r.randi_range(i, more.size() - 1)
		var keep: Variant = more[i]
		more[i] = more[k]
		more[k] = keep
	lines.append_array(more)
	var spare := OPP_PLAIN.duplicate()
	for i in spare.size():
		lines.append(spare[(i + absi(b.id)) % spare.size()])
	var fin := promise_kind(me)
	var used := {}
	var out: Array = []
	for raw: String in lines:
		if out.size() >= n:
			break
		var page: Dictionary = (_pages().get("frases", {}) as Dictionary).get(raw, {})
		var tema := String(page.get("tema", ""))
		if tema == "" or used.has(tema):
			continue
		used[tema] = true
		var ask := out.size() == 1
		out.append({"press": ask, "name": Vozes.name_of(String(_answers(tema).get("quem", ""))) if ask else opp.short_name(),
			"said": _say(I18n.t(raw), opp, me.short_name(), me), "t": _say(I18n.t(String(page["pergunta"])), opp, opp.short_name(), opp) if ask else _say(I18n.t(raw), opp, me.short_name(), me), "tema": tema})
	# A conversa esquenta: as falas mais duras ficam para o fim.
	var hot := func(x: Dictionary) -> int: return 0 if bool(x.press) else (2 if x.tema in KIN[0] else 1)
	if out.size() > 2:
		out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(hot.call(x)) < int(hot.call(y)))
		# O repórter entra depois da primeira troca.
		if bool(out[0].press):
			out.insert(1, out.pop_front())
	for row: Dictionary in out:
		row["opts"] = _duel_opts(r, String(row.tema), used, fin, me, opp)
	return out


## A coletiva vista de fora (empresário, presidente, fã): `n` trocas entre os dois, cada um no próprio jeito. Alterna quem abre; quem
## ouve responde ao assunto. [{"fid", "t", "hot"}]
static func film(w: GameWorld, b: Bout, n: int) -> Array:
	var r := _rng(w, b, "filme")
	var out: Array = []
	var used := {}
	var said := {}
	for i in n:
		var a := w.fighter(b.a if i % 2 == 0 else b.b)
		var z := w.fighter(b.other(a.id))
		var pool := [_opp_raw(w, b, z)] if i < 2 else []
		var more := _opp_pool(w, b, z)
		for j in more.size():
			pool.append(more.pop_at(r.randi() % more.size()))
		for raw: String in pool:
			var tema := String(((_pages().get("frases", {}) as Dictionary).get(raw, {}) as Dictionary).get("tema", ""))
			if tema == "" or used.has(tema) or said.has(raw):
				continue
			used[tema] = true
			said[raw] = true
			var way := SemanaLuta.jeito(w, b, z, "coletiva")
			var tone := promise_kind(z) if way == "prometer" else way
			var back := _duel_row(r, tema, tone, true, z, a)
			out.append({"fid": a.id, "t": _say(I18n.t(raw), a, z.short_name(), z), "hot": tema in KIN[0]})
			out.append({"fid": z.id, "t": String(back.t), "hot": tone == "provocar"})
			break
	return out


static func _duel_opts(r: RandomNumberGenerator, tema: String, used: Dictionary, fin: String, me: Fighter, opp: Fighter) -> Array:
	var tones := ["respeito", "provocar", fin]
	tones.remove_at(r.randi() % 3)
	var out: Array = []
	for tone: String in tones:
		out.append(_duel_row(r, tema, tone, true, me, opp))
	var kin := {}
	for group: Array in KIN:
		if tema in group:
			for k: String in group:
				kin[k] = true
	var baits := BAIT.filter(func(k: String) -> bool: return k != tema and not kin.has(k) and not used.has(k))
	for i in 2:
		if baits.is_empty():
			break
		var k: String = baits.pop_at(r.randi() % baits.size())
		out.append(_duel_row(r, k, ["respeito", "provocar", fin][r.randi() % 3], false, me, opp))
	for i in out.size():
		var j := r.randi_range(i, out.size() - 1)
		var keep: Variant = out[i]
		out[i] = out[j]
		out[j] = keep
	return out


static func _duel_row(r: RandomNumberGenerator, tema: String, tone: String, ok: bool, me: Fighter, opp: Fighter) -> Dictionary:
	var rows: Array = _answers(tema)[tone]
	var i := r.randi() % rows.size()
	return {"t": _say(I18n.t(String(rows[i])), me, opp.short_name(), opp), "tone": tone if tone in ["respeito", "provocar"] else "prometer", "ok": ok, "id": "%s:%s:%d" % [tema, tone, i]}


## Tudo o que o adversário poderia dizer desta luta sem inventar nada.
static func _opp_pool(w: GameWorld, b: Bout, me: Fighter) -> Array:
	var opp := w.fighter(b.other(me.id))
	var ev := w.event(b.event_id)
	var lost_last := not opp.history.is_empty() and String((opp.history.back() as Dictionary).get("res", "")) == "D"
	var rm := _rematch(me, opp)
	var base: Array = OPP_HOT if Persona.hothead(opp) else (OPP_HUMBLE if Persona.has(opp, "humilde") else (OPP_COLD if Persona.has(opp, "frio") else OPP_PLAIN))
	return base + _ctx([
		[Rivalry.heat(w, me, opp) >= Rivalry.NAMED, OPP_RIVAL], [b.title and w.rank_of(opp) == 0, OPP_CHAMP], [b.title and w.rank_of(me) == 0, OPP_CHALLENGER],
		[b.short_notice == me.id, OPP_SHORT], [rm == 1, OPP_REMATCH_LOST], [rm == -1, OPP_REMATCH_WON], [rm == 2, OPP_REMATCH_DRAW], [me.streak <= -2, OPP_SLUMP],
		[opp.streak >= 3, OPP_STREAK], [lost_last, OPP_AFTER_LOSS], [ev != null and ev.nation == opp.nation and ev.nation != me.nation, OPP_HOME],
		[w.age_of(opp) >= 34 and w.age_of(me) <= w.age_of(opp) - 5, OPP_VET], [w.age_of(opp) <= 24 and w.age_of(me) >= w.age_of(opp) + 4, OPP_YOUNG], [b.main_event, OPP_MAIN],
	])


## Quem do Combate faz a pergunta desta coletiva.
static func asker(w: GameWorld, b: Bout) -> String:
	var me := mine(w, b)
	if me == null:
		return ""
	return Vozes.name_of(String(_answers(String(_page(w, b, me).get("tema", ""))).get("quem", "")))


## A pergunta da coletiva do presidente sobre um assunto da noite: {diz, quem, pergunta}.
static func boardroom(ev: FightEvent, key: String, f: Fighter = null) -> Dictionary:
	var rows: Array = (_pages().get("presidente", {}) as Dictionary).get(key, [])
	if rows.is_empty():
		return {}
	var row: Dictionary = rows[absi(hash([ev.id, key, "pergunta"])) % rows.size()]
	var who := f.short_name() if f != null else ""
	return {"diz": _say(I18n.t(String(row["diz"])), f, who), "quem": Vozes.name_of(String(row["quem"])), "pergunta": _say(I18n.t(String(row["pergunta"])), f, who)}


## Nocaute ou finalização: o que ele promete é o que ele sabe fazer.
static func promise_kind(f: Fighter) -> String:
	if Styles.family(f.base) == "agarrada" and f.a("finalizacao") >= f.a("potencia") - 4.0:
		return "fin"
	return "ko"


## Pergunta do repórter. Trabalha só com fatos disponíveis naquele momento.
static func question(w: GameWorld, b: Bout) -> String:
	var me := mine(w, b)
	if me == null:
		return ""
	var opp := w.fighter(b.other(me.id))
	if opp == null:
		return ""
	var who := opp.short_name()
	if b.status == "feita":
		if not String(b.press.get("followup", "")).is_empty():
			return I18n.t("Na coletiva você fez uma promessa. O que aconteceu lá dentro?")
		if FightWeek._split(b):
			return I18n.t("Um juiz discordou dos outros dois. Qual round você quer rever?")
		if int(b.result.get("winner_id", -1)) == me.id:
			if b.title and w.rank_of(me) == 0:
				return I18n.t("Com o cinturão na cintura, quem merece a próxima chance?")
			if b.short_notice == me.id:
				return I18n.t("Você aceitou em cima da hora. O que fez a diferença contra %s?") % who
			return I18n.t("Depois dessa vitória sobre %s, o que vem agora?") % who
		if int(b.result.get("winner_id", -1)) < 0:
			return I18n.t("Ficou alguma coisa por resolver contra %s?") % who
		return I18n.t("O que você leva para casa depois dessa luta com %s?") % who
	var page := _page(w, b, me)
	if not page.is_empty():
		return _say(I18n.t(String(page["pergunta"])), opp, who)
	if b.short_notice == me.id:
		return I18n.t("Quase sem tempo de preparação. Por que aceitar essa luta agora?")
	if b.title:
		return I18n.t("Quanto pesa a responsabilidade de defender o cinturão?") if w.rank_of(me) == 0 else I18n.t("Você chegou à disputa do cinturão. O que espera de %s?") % who
	match _rematch(me, opp):
		1: return I18n.t("Você já venceu %s. O que muda no reencontro?") % who
		-1: return I18n.t("Depois da derrota para %s, por que acreditar na revanche?") % who
		2: return I18n.t("O primeiro encontro terminou sem vencedor. Desta vez vai ser diferente?")
	if me.streak < -1:
		return I18n.t("São %d derrotas seguidas. Como lidar com a pressão?") % absi(me.streak)
	if opp.streak >= 3:
		return I18n.t("%s vem de %d vitórias seguidas. Como quebrar essa sequência?") % [who, opp.streak]
	return I18n.t("%s acabou de falar sobre você. Qual é a sua resposta?") % who


static func _fit(f: Fighter, key: String) -> int:
	# O custo para quem é humilde já existe na provocação.
	return 0 if key == "provocar" and Persona.has(f, "humilde") else Persona.mic_fit(f, key)


static func _apply_fit(w: GameWorld, f: Fighter, key: String, fx: Array) -> void:
	var fit := _fit(f, key)
	if fit != 0:
		Morale.bump(w, f, 1.5 * float(fit), I18n.t("À vontade no microfone") if fit > 0 else I18n.t("Desconforto com a exposição"))
		fx.append([I18n.t("Confiança no microfone"), fit > 0])


## O que a equipe pode apontar na gravação sem inventar uma explicação.
static func _review(b: Bout, me: Fighter) -> String:
	var side := 0 if me.id == b.a else 1
	var stats: Array = b.result.stats if b.result.get("stats") is Array else []
	if stats.size() != 2 or not stats[side] is Dictionary or not stats[1 - side] is Dictionary:
		return ""
	var mine_stats: Dictionary = stats[side]
	var theirs: Dictionary = stats[1 - side]
	if int(theirs.get("td", 0)) >= 2:
		return I18n.t("Sofri %d quedas. Vou sentar com a equipe e rever cada entrada.") % int(theirs.td)
	if int(mine_stats.get("counters", 0)) >= 3:
		return I18n.t("Foram %d contragolpes. Vou rever com o corner as vezes em que acertei o tempo e as que deixei passar.") % int(mine_stats.counters)
	if int(mine_stats.get("td", 0)) >= 2:
		return I18n.t("Consegui %d quedas. Quero estudar o que dava para fazer melhor por cima.") % int(mine_stats.td)
	if FightWeek._split(b):
		return I18n.t("Quando a decisão é dividida, eu volto para o vídeo. Quero rever a luta com o som da torcida desligado.")
	if int(mine_stats.get("sig_att", 0)) >= 12:
		return I18n.t("Acertei %d de %d golpes significativos. Quero entender onde fiquei fora da distância.") % [int(mine_stats.get("sig_land", 0)), int(mine_stats.sig_att)]
	return ""


## As três respostas: [{key, title, quote, tag, icon, fx}]. `fx` mostra antes da escolha o que ela
## mexe ([[texto, bom?], ...]), no mesmo formato do resultado.
static func presser_options(w: GameWorld, b: Bout) -> Array:
	var me := mine(w, b)
	if me == null:
		return []
	var opp := w.fighter(b.other(me.id))
	var ko := promise_kind(me) == "ko"
	var ev := w.event(b.event_id)
	var s := hash([b.id, "resposta"])
	var opp_age := w.age_of(opp)
	var opp_fam := Styles.family(opp.base)
	var my_fam := Styles.family(me.base)
	var lost_last := not opp.history.is_empty() and String((opp.history[opp.history.size() - 1] as Dictionary).get("res", "")) == "D"
	var home := ev != null and ev.nation == me.nation
	var rm := _rematch(me, opp)
	var opp_champ := b.title and w.rank_of(opp) == 0
	# Respeitar: tudo o que cabe nesta luta entra junto no sorteio.
	var resp_ctx := _ctx([
		[Persona.hothead(opp), RESPECT_HOT], [opp_champ, RESPECT_CHAMP], [home, RESPECT_HOME],
		[opp_age >= 34, RESPECT_VET], [rm != 0, RESPECT_REMATCH], [opp.streak >= 3, RESPECT_STREAK],
		[opp_age <= 24, RESPECT_YOUNG], [b.main_event, RESPECT_MAIN],
	])
	# Provocar: o seu lutador esquentado fala do jeito dele; senão, o que cabe na luta.
	var taunt_ctx: Array = TAUNT_ME_HOT if Persona.hothead(me) else _ctx([
		[Persona.hothead(opp), TAUNT_HOT], [lost_last, TAUNT_AFTER_LOSS],
		[opp_fam == "agarrada" and my_fam != "agarrada", TAUNT_VS_GRAPPLER],
		[opp_fam == "trocacao" and my_fam == "agarrada", TAUNT_VS_STRIKER],
		[opp_age >= 35, TAUNT_VET], [rm == 1, TAUNT_REMATCH_WON], [rm == -1, TAUNT_REMATCH_LOST],
		[opp_champ, TAUNT_CHAMP], [home, TAUNT_HOME], [opp_age <= 24, TAUNT_YOUNG],
	])
	var taunt_fx: Array = [["Hype", true], ["Rivalidade", true], ["Fama", true], ["Adversário mais motivado", false]]
	if Persona.has(me, "humilde"):
		taunt_fx.append(["Moral", false])
	# A resposta cabe na pergunta: na maioria das vezes sai do assunto que o adversário puxou.
	var topic := _answers(String(_page(w, b, me).get("tema", "")))
	var options := [
		{"key": "respeito", "title": "Respeitar", "tag": "Cabeça fria", "icon": "shield",
			"quote": _reply(topic, "respeito", RESPECT, resp_ctx, s, opp, me), "fx": [["Moral", true], ["Cabeça fria na luta", true]]},
		{"key": "provocar", "title": "Provocar", "tag": "Vende a luta e esquenta a rivalidade", "icon": "bolt",
			"quote": _reply(topic, "provocar", TAUNT, taunt_ctx, s + 1, opp, me), "fx": taunt_fx},
		{"key": "prometer", "title": "Prometer nocaute" if ko else "Prometer finalização", "tag": "Fama agora, cobrança depois", "icon": "glove",
			"quote": _reply(topic, "ko" if ko else "fin", PROMISE_KO if ko else PROMISE_SUB, [], s + 2, opp, me), "fx": [["Fama", true], ["Mais pressão na luta", true], ["Menos fôlego", false], ["Cobrança depois", false]]},
	]
	for option: Dictionary in options:
		option["fit"] = _fit(me, String(option.key))
	return options


## A resposta sobre o assunto da pergunta (8 em 10 vezes) ou uma frase das listas.
static func _reply(topic: Dictionary, key: String, base: Array, ctx: Array, seed_v: int, opp: Fighter, me: Fighter) -> String:
	var own: Array = topic.get(key, [])
	if own.is_empty() or absi(hash([seed_v, "assunto"])) % 10 >= 8:
		return _line(base, ctx, seed_v, opp, me)
	return _say(_pick(own, hash([seed_v, key])), me, opp.short_name(), opp)


## Uma frase do contexto (7 em 10 vezes, quando há) ou da lista geral, com o nome de quem leva.
static func _line(base: Array, ctx: Array, seed_v: int, opp: Fighter, me: Fighter = null) -> String:
	var lst := ctx if not ctx.is_empty() and absi(seed_v) % 10 < 7 else base
	return _say(_pick(lst, seed_v / 10), me, opp.short_name(), opp)


## A resposta escolhida: aplica o efeito, guarda na luta e devolve {text, fx: [[texto, bom?], ...]}.
static func presser_pick(w: GameWorld, b: Bout, key: String) -> Dictionary:
	var me := mine(w, b)
	if me == null or not presser_open(w, b):
		return {"text": "", "fx": []}
	var opp := w.fighter(b.other(me.id))
	var ev := w.event(b.event_id)
	var evn := ev.name if ev != null else ""
	var quote := ""
	for o: Dictionary in presser_options(w, b):
		if String(o["key"]) == key:
			quote = String(o["quote"])
	if quote == "" or opp == null:
		return {"text": "", "fx": []}
	var p := {"k": key, "fid": me.id, "ol": opp_line(w, b), "q": quote}
	var fx: Array = []
	var text := ""
	match key:
		"respeito":
			Morale.bump(w, me, 3.0, "Coletiva tranquila")
			text = _say(_pick(NEWS_RESPECT, hash([b.id, "manchete"])), me, me.short_name())
			fx = [["Moral", true], ["Cabeça fria na luta", true]]
		"provocar":
			var r := _rng(w, b, "coletiva")
			var brawl_p := 0.0
			if Persona.has(me, "encrenqueiro"):
				brawl_p += 0.5
			elif Persona.has(me, "falastrao"):
				brawl_p += 0.15
			if Persona.hothead(opp):
				brawl_p += 0.25
			var brawl := r.randf() < brawl_p
			p["brawl"] = brawl
			var why := "briga na coletiva" if brawl else "provocação na coletiva"
			if Rivalry.add(w, me, opp, BRAWL_HEAT if brawl else TAUNT_HEAT, why):
				Rivalry._announce(w, me, opp, why)
			Fame.add(w, me, (4.0 if brawl else 2.5) * Persona.fame_k(me, false))
			Fame.add(w, opp, 1.0)
			fx = [["Hype", true], ["Rivalidade", true], ["Fama", true], ["Adversário mais motivado", false]]
			if Persona.has(me, "humilde"):
				Morale.bump(w, me, -3.0, "Provocar não é o seu jeito")
				fx.append(["Moral", false])
			if brawl:
				var purse := b.purse_of(me.id)
				var fine := snappedf(float(purse["show"]) * BRAWL_FINE, 100.0)
				if fine > 0.0:
					purse["show"] = float(purse["show"]) - fine
					p["fine"] = fine
					fx.append(["Multa de %s" % Fmt.money(fine), false])
				text = "Confusão na coletiva! %s parte para cima de %s e os seguranças separam." % [me.short_name(), opp.short_name()]
				w.add_news("rivalidade", "Confusão na coletiva da %s: %s parte para cima de %s e os seguranças separam. A luta vira assunto e os ingressos voam." % [evn, me.display_name(), opp.display_name()], [me.id, opp.id], true)
			else:
				text = _say(_pick(NEWS_TAUNT, hash([b.id, "manchete"])), me, opp.short_name())
				w.add_news("rivalidade", "%s provoca %s na coletiva da %s." % [me.display_name(), opp.display_name(), evn], [me.id, opp.id], true)
		"prometer":
			var kind := promise_kind(me)
			p["kind"] = kind
			Fame.add(w, me, 2.0 * Persona.fame_k(me, false))
			text = _say(_pick(NEWS_PROMISE_KO if kind == "ko" else NEWS_PROMISE_SUB, hash([b.id, "manchete"])), me, me.short_name())
			fx = [["Fama", true], ["Mais pressão na luta", true], ["Menos fôlego", false], ["Cobrança depois", false]]
	_apply_fit(w, me, key, fx)
	p["r"] = text
	b.press.merge(p, true)
	var post := Social.reaction(w, me, opp, quote, "coletiva", b.id)
	if key == "prometer":
		w.add_news("coletiva", I18n.t("%s promete %s contra %s no %s.") % [me.display_name(), I18n.t("nocaute") if p.kind == "ko" else I18n.t("finalização"), opp.display_name(), evn], [me.id, opp.id])
	if post.has("reply"):
		b.press["answer"] = post.reply
	return {"text": text, "fx": fx, "post": post}


## Ajustes de atributo na noite: [{...lado a}, {...lado b}].
static func fight_mods(w: GameWorld, b: Bout) -> Array:
	var out: Array = [{}, {}]
	if not done(b):
		return out
	var fid := int(b.press.get("fid", -1))
	var i := 0 if fid == b.a else (1 if fid == b.b else -1)
	if i < 0:
		return out
	var me := w.fighter(fid)
	var opp := w.fighter(b.other(fid))
	var m: Dictionary = out[i]
	var o: Dictionary = out[1 - i]
	match String(b.press["k"]):
		"respeito":
			m["qi"] = 4.0
			m["defesa"] = 1.5
		"provocar":
			m["coracao"] = 3.0
			m["qi"] = -3.0
			if not Persona.has(opp, "frio"):
				o["coracao"] = 3.0
				o["potencia"] = 1.5
		"prometer":
			if String(b.press.get("kind", "ko")) == "ko":
				m["potencia"] = 4.0
			else:
				m["finalizacao"] = 4.0
			m["cardio"] = -4.0
			if Persona.has(me, "nervoso"):
				m["qi"] = -3.0
	return out


## O que a coletiva pôs no hype da luta: [[texto, pontos], ...].
static func hype_reasons(b: Bout) -> Array:
	if not done(b):
		return []
	match String(b.press["k"]):
		"provocar":
			return [["Confusão na coletiva", 9.0]] if bool(b.press.get("brawl", false)) else [["Provocação na coletiva", 5.0]]
		"prometer":
			return [["Promessa de nocaute na coletiva" if String(b.press.get("kind", "ko")) == "ko" else "Promessa de finalização na coletiva", 3.0]]
	return []


## Depois da luta (Career.resolve): a promessa e a provocação são cobradas.
static func after_fight(w: GameWorld, b: Bout, winner_id: int, method: String) -> void:
	if not done(b) or b.press.has("paid"):
		return
	b.press["paid"] = true
	var me := w.fighter(int(b.press.get("fid", -1)))
	if me == null:
		return
	var opp := w.fighter(b.other(me.id))
	var won := winner_id == me.id
	var lost := winner_id >= 0 and not won
	match String(b.press["k"]):
		"prometer":
			var ko := String(b.press.get("kind", "ko")) == "ko"
			var kept := won and (method in ["KO", "TKO"] if ko else method == "FIN")
			if kept:
				Fame.add(w, me, 5.0 * Persona.fame_k(me, true))
				Morale.bump(w, me, 3.0, "Cumpriu a promessa")
				w.add_news("equipe", "%s cumpre o que prometeu na coletiva e vence %s." % [me.display_name(), opp.display_name()], [me.id, opp.id], true)
			elif lost:
				Fame.add(w, me, -4.0)
				Morale.bump(w, me, -3.0, "Prometeu e perdeu")
				w.add_news("equipe", "%s prometeu na coletiva e perdeu. A imprensa não perdoa." % me.display_name(), [me.id], true)
			elif won:
				Fame.add(w, me, -1.5)
			if method not in ["SR", "NC"]:
				var promised := I18n.t("nocaute") if ko else I18n.t("finalização")
				var message := I18n.t("Prometi %s e cumpri. Quem guardou o vídeo da coletiva?") % promised
				if won and not kept:
					message = I18n.t("Ganhei, mas prometi %s e não foi assim. O plano mudou no cage.") % promised
				elif not won:
					message = I18n.t("Falei em %s antes da luta. Hoje faltou entregar o que prometi. A responsabilidade é minha.") % promised
				b.press["followup"] = message
				Social.reaction(w, me, opp, message, "promessa", b.id)
				Social.bump(me, 1.08 if kept else (0.99 if won else 0.96))
		"provocar":
			if won:
				Fame.add(w, me, 2.0 * Persona.fame_k(me, false))
				Morale.bump(w, me, 2.0, "Calou o adversário")
			elif lost:
				Fame.add(w, me, -2.0)
				Morale.bump(w, me, -2.0, "Falou e perdeu")


# --- Entrevista no octógono ----------------------------------------------------------------

static func talk_done(b: Bout) -> bool:
	return b != null and b.press.has("t")


## O alvo de uma chamada: quem está logo acima no ranking (fora da equipe do jogador).
static func _callout_target(w: GameWorld, me: Fighter) -> Fighter:
	var lst: Array = w.rankings.get(me.division, [])
	var r := w.rank_of(me)
	var top := (r - 1) if r >= 1 else lst.size()
	for i in range(mini(top, lst.size()) - 1, -1, -1):
		var c := w.fighter(int(lst[i]))
		if c != null and not w.is_user_fighter(c) and not c.retired and c.id != me.id and (r < 0 or r - (i + 1) <= 4):
			return c
	if r < 0 and not lst.is_empty():
		var last := w.fighter(int(lst[mini(lst.size() - 1, 14)]))
		if last != null and not w.is_user_fighter(last):
			return last
	return null


## As falas possíveis depois do resultado: [{key, title, quote, tag, target}]. Cada escolha
## sorteia uma fala fixa da luta.
static func talk_options(w: GameWorld, b: Bout) -> Array:
	var me := mine(w, b)
	if me == null or b.status != "feita":
		return []
	var team := w.team(me.team_id)
	var tn := team.name if team != null else I18n.t("minha equipe")
	var wid := int(b.result.get("winner_id", -1))
	var opp := w.fighter(b.other(me.id))
	var s := hash([b.id, "entrevista"])
	var q := func(lst: Array, salt: int, who: String) -> String:
		return _say(_pick(lst, s + salt * 7), me, who)
	var out: Array = []
	var thanks := {"key": "equipe", "title": "Agradecer a equipe", "tag": "Moral e reputação da academia",
		"quote": q.call(TALK_TEAM if wid == me.id else TALK_TEAM_DRAW, 1, tn)}
	if wid == me.id:
		var champ := w.fighter(int(w.champions.get(me.division, -1)))
		var r := w.rank_of(me)
		if r == 0:
			var nxt := w.fighter(int((w.rankings.get(me.division, []) as Array).front())) if not (w.rankings.get(me.division, []) as Array).is_empty() else null
			if nxt != null and nxt.id != opp.id and not w.is_user_fighter(nxt):
				out.append({"key": "chamar", "title": "Chamar %s" % nxt.short_name(), "tag": "Fama e rivalidade", "target": nxt.id,
					"quote": q.call(TALK_CALL_TOP, 2, nxt.short_name())})
		elif champ != null and not w.is_user_fighter(champ) and r >= 1 and r <= 6:
			out.append({"key": "cinturao", "title": "Pedir o cinturão", "tag": "Fama e rivalidade pelo cinturão", "target": champ.id,
				"quote": q.call(TALK_BELT, 3, champ.short_name())})
		var tgt := _callout_target(w, me)
		if tgt != null and tgt.id != opp.id and (champ == null or tgt.id != champ.id) and out.size() < 2:
			out.append({"key": "chamar", "title": "Chamar %s" % tgt.short_name(), "tag": "Fama e rivalidade", "target": tgt.id,
				"quote": q.call(TALK_CALL, 4, tgt.short_name())})
		out.append(thanks)
	elif wid >= 0:
		out.append({"key": "revanche", "title": "Pedir revanche", "tag": "Rivalidade e moral", "target": opp.id,
			"quote": q.call(TALK_REMATCH, 5, opp.short_name())})
		if String(b.result.get("method", "")) == "DEC":
			out.append({"key": "juizes", "title": "Reclamar dos juízes", "tag": "Polêmica e rivalidade", "target": opp.id,
				"quote": q.call(TALK_JUDGES, 6, opp.short_name())})
		out.append({"key": "aceitar", "title": "Reconhecer a derrota", "tag": "Respeito do público",
			"quote": q.call(TALK_ACCEPT, 7, opp.short_name())})
	else:
		out.append({"key": "revanche", "title": "Pedir revanche", "tag": "Rivalidade e moral", "target": opp.id,
			"quote": q.call(TALK_REMATCH_DRAW, 8, opp.short_name())})
		out.append(thanks)
	var review := _review(b, me)
	if review != "":
		out.append({"key": "analise", "title": I18n.t("Analisar a luta"), "tag": I18n.t("Respeito no meio da luta"),
			"quote": review, "icon": "tactics"})
	for option: Dictionary in out:
		option["fit"] = _fit(me, String(option.key))
	return out


## A fala escolhida: aplica o efeito e guarda na luta. Devolve {text, fx}.
static func talk_pick(w: GameWorld, b: Bout, o: Dictionary) -> Dictionary:
	var me := mine(w, b)
	if me == null or talk_done(b) or w.week < b.week or w.week > b.week + 1:
		return {"text": "", "fx": []}
	var key := String(o.get("key", ""))
	var selected := {}
	for candidate: Dictionary in talk_options(w, b):
		if candidate.key == key and int(candidate.get("target", -1)) == int(o.get("target", -1)):
			selected = candidate
			break
	if selected.is_empty():
		return {"text": "", "fx": []}
	var tgt := w.fighter(int(selected.get("target", -1)))
	if selected.has("target") and (tgt == null or tgt == me):
		return {"text": "", "fx": []}
	var text := ""
	var fx: Array = []
	match key:
		"cinturao":
			if Rivalry.add(w, me, tgt, CALL_HEAT, "pediu o cinturão"):
				Rivalry._announce(w, me, tgt, "pediu o cinturão")
			Fame.add(w, me, 2.0 * Persona.fame_k(me, false))
			text = "%s pede o cinturão ao vivo e %s responde nas redes." % [me.short_name(), tgt.short_name()]
			w.add_news("cinturao", "%s pede o cinturão de %s ainda no octógono." % [me.display_name(), tgt.display_name()], [me.id, tgt.id], true)
			fx = [["Fama", true], ["Rivalidade pelo cinturão", true]]
		"chamar":
			if Rivalry.add(w, me, tgt, CALL_HEAT, "chamou na entrevista"):
				Rivalry._announce(w, me, tgt, "chamou na entrevista")
			Fame.add(w, me, 1.5 * Persona.fame_k(me, false))
			text = "%s chama %s ao vivo e o público vai junto." % [me.short_name(), tgt.short_name()]
			w.add_news("rivalidade", "%s chama %s na entrevista depois da vitória." % [me.display_name(), tgt.display_name()], [me.id, tgt.id], true)
			fx = [["Fama", true], ["Rivalidade", true]]
		"equipe":
			Morale.bump(w, me, 4.0, "Agradeceu a equipe")
			for f: Fighter in w.user_fighters():
				if f != me:
					Morale.bump(w, f, 1.0, "")
			var team := w.team(me.team_id)
			if team != null:
				team.reputation = clampf(team.reputation + 0.6, 1.0, 100.0)
			text = "%s divide o momento com a equipe e o vestiário vibra." % me.short_name()
			fx = [["Moral", true], ["Reputação da academia", true]]
		"revanche":
			if Rivalry.add(w, me, tgt, REMATCH_CALL_HEAT, "pediu revanche"):
				Rivalry._announce(w, me, tgt, "pediu revanche")
			Morale.bump(w, me, 2.0, "Quer a revanche")
			text = "%s pede revanche ainda no octógono." % me.short_name()
			fx = [["Rivalidade", true], ["Moral", true]]
		"juizes":
			Rivalry.add(w, me, tgt, JUDGES_HEAT, "reclamou dos juízes")
			Fame.add(w, me, 1.0 * Persona.fame_k(me, false))
			Morale.bump(w, me, 2.0, "Acha que ganhou")
			text = "%s reclama dos juízes e a polêmica toma conta das redes." % me.short_name()
			fx = [["Fama", true], ["Rivalidade", true], ["Moral", true]]
		"aceitar":
			Fame.add(w, me, 1.5)
			Morale.bump(w, me, 3.0 if Persona.has(me, "humilde") else 1.5, "Reconheceu a derrota")
			text = "%s reconhece a derrota e o público aplaude." % me.short_name()
			fx = [["Respeito do público", true], ["Moral", true]]
		"analise":
			Repute.add(w, me, 0.5, 2.5, "entrevista técnica")
			text = I18n.t("%s comenta os números da luta e ganha o respeito de outros atletas.") % me.short_name()
			fx = [[I18n.t("Respeito no esporte"), true]]
	_apply_fit(w, me, key, fx)
	b.press["t"] = key
	b.press["fid"] = me.id
	b.press["tq"] = String(selected.quote)
	b.press["tr"] = text
	var post := Social.reaction(w, me, tgt, String(selected.quote), "entrevista", b.id)
	if post.has("reply"):
		b.press["reply"] = post.reply
		b.press["respondent"] = tgt.id
		if key in ["chamar", "revanche", "cinturao"]:
			Social.bump(me, 1.035)
			fx.append([I18n.t("Seguidores"), true])
	return {"text": text, "fx": fx, "post": post}
