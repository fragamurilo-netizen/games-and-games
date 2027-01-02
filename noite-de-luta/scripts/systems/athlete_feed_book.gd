extends RefCounted
## As palavras das redes do atleta: as legendas que ele escreve, os comentários de quem segue e as conversas que aparecem
## embaixo da foto. {o|a} é o atleta; {opp} é o adversário; {brand} é o patrocinador; {city} é a cidade da luta.

## Legenda por assunto e por fase. Falta a fase? Vale a "livre".
const SAY := {
	"treino": {
		"luta": ["O corpo reclama. Eu finjo que não ouvi.", "Cinco rounds, um minuto de descanso. O cronômetro é o único que nunca me elogia.",
			"O parceiro de hoje pediu para não aparecer no vídeo. Respeitei.", "Seis da manhã, academia vazia, saco de pancada sem ter para onde fugir.",
			"Cada marca no braço tem dia e horário. A de hoje foi às dez e quinze."],
		"livre": ["Sem luta marcada e com treino marcado. O telefone toca quando quer, eu já estou pront{o|a}.", "Hoje um faixa-azul me pegou no estrangulamento. Recomendo.",
			"Duzentas vezes o mesmo jab. Amanhã tem mais duzentas."],
		"venceu": ["Mandaram descansar uma semana. Aguentei três dias.", "Voltei para arrumar o que quase deu errado na luta."],
		"perdeu": ["Segunda-feira. Mesma porta, mesmo saco, outra cabeça.", "Revi a luta quatro vezes. Hoje comecei a consertar."],
		"inscrito": ["Três rounds de três minutos. Parece pouco até chegar o segundo.", "Caneleira emprestada. Ela já ganhou mais medalha do que eu.",
			"Cinquenta entradas de queda seguidas. A cinquenta e uma saiu."],
		"medalha": ["Medalha na gaveta, luva na mão. Segunda-feira é igual para todo mundo."],
		"sem": ["Voltei na segunda. O saco de pancada não perguntou nada.", "Anotei três erros na viagem de volta. Hoje comecei pelo primeiro."],
		"machucado": ["O que não dói, treina.", "O médico disse repouso. Não disse repouso do outro lado do corpo."],
		"resposta": ["Minha resposta está no vídeo.", "Enquanto uns digitam, outros treinam."]},
	"fas": {
		"luta": ["Com que música eu entro? Vale tudo, menos a que vocês pediram da última vez.", "Tenho dois ingressos na mão. Me convençam nos comentários.",
			"Quem vai estar lá gritando? Escreve aqui de que cidade você vem.", "Uma hora respondendo todo mundo. Depois some o celular até a luta."],
		"livre": ["Podem perguntar qualquer coisa. Menos o meu peso de hoje.", "Mandem vídeo de vocês treinando. Vou repostar o mais torto.",
			"Quem começou a treinar este ano? Qual foi a primeira coisa que doeu?"],
		"venceu": ["Li tudo o que vocês escreveram. Levei dois dias. Obrigad{o|a}.", "Essa foi de quem gritou até perder a voz."],
		"perdeu": ["Não vou sumir. Obrigad{o|a} a quem ficou.", "Li os recados bons e os ruins. Os ruins eu colei na parede do treino."],
		"inscrito": ["Campeonato chegando. Quem mora perto do ginásio guarda um lugar e um grito.", "Me perguntaram quanto eu ganho para lutar. Uma medalha, se der certo."],
		"medalha": ["Obrigad{o|a} a quem gritou na arquibancada de cimento. Eu ouvi cada um."],
		"sem": ["Não deu. Obrigad{o|a} a quem ficou comigo até fecharem o ginásio."],
		"machucado": ["Me contem alguma coisa boa. O médico me proibiu de quase tudo."]},
	"humor": {
		"luta": ["Dieta de hoje: alface, água e raiva.", "Sonhei com uma pizza. Acordei chorando e meio quilo mais leve.",
			"Mandei um bolo para a academia de {opp}. Alguém tem que comer nesta categoria.", "Meu técnico sorriu hoje. Estou com medo."],
		"livre": ["Minha orelha está pegando rádio.", "Fui dançar. Meu joelho pediu para não postar. Meu joelho não manda aqui.",
			"Aprenda comigo a perder a chave do carro em três movimentos."],
		"venceu": ["O rosto está inchado, mas é de alegria. E de cotovelada.", "Comi um sanduíche do tamanho do meu antebraço. Recomendo ganhar luta."],
		"perdeu": ["Calma, gente, eu estou bem. Quem apanhou esta noite foi o travesseiro."],
		"inscrito": ["Vendo tudo o que tem na minha geladeira. Motivo: balança.", "A caneleira do campeonato é tamanho único. O meu pé não sabia."],
		"medalha": ["Dormi de medalha. Acordei com a marca dela na cara."],
		"sem": ["Viajei horas para descobrir que o chão daquele ginásio é gelado."],
		"resposta": ["Mostrei para a minha avó o que {opp} falou. Ela riu antes de mim.", "{opp} falou de mim de novo. Vou começar a cobrar aluguel."]},
	"provocar": {
		"luta": ["{opp}, come bem esta semana. Depois vai ser de canudinho.", "Assisti às lutas de {opp}. Em velocidade dobrada, para não dormir.",
			"Já reservei a mesa do jantar. Não vai demorar, {opp}.", "Pergunta sincera: alguém avisou {opp} que a luta é de verdade?"],
		"livre": ["{opp}, seu telefone quebrou ou é medo mesmo?", "Todo mundo desta categoria atende quando eu ligo. Menos {opp}."],
		"venceu": ["Próximo da fila: {opp}. Pode trazer o cartório.", "Falta um nome na minha parede. Ele começa com {opp}."],
		"perdeu": ["Perdi uma. Agora quem quer ver a próxima? {opp}, estou falando com você."],
		"resposta": ["{opp}, eu li. Minha resposta dura até quinze minutos e passa na televisão.", "Guarda um pouco desse fôlego para o segundo round, {opp}."]},
	"casa": {
		"luta": ["Última folga antes da semana da luta. A cama daqui nunca fez dieta.", "Em casa ninguém pergunta da luta. Perguntam do lixo."],
		"livre": ["Domingo de família. Perdi no dominó e ainda lavei a louça.", "O melhor corner que eu já tive fica nesta cozinha."],
		"venceu": ["Cheguei em casa e me mandaram tirar o sapato. A fama acabou na porta."],
		"perdeu": ["Aqui ninguém conta round. Eu precisava disso."],
		"inscrito": ["Ensaiei a entrada no corredor de casa. Ninguém se impressionou."],
		"medalha": ["A medalha já tem dono aqui em casa. Não sou eu."],
		"sem": ["Cheguei sem medalha. O prato veio cheio do mesmo jeito."]},
	"podio": {
		"1": ["Acordei cedo a vida inteira por causa de cinco minutos em cima de uma caixa.", "Para quem perguntou se valia a pena treinar de graça.", "Essa vai para a parede da academia. O prego já está lá."],
		"2": ["Prata. Chorei cinco minutos e já quero a próxima.", "Faltou uma luta. Ela ainda vai ouvir falar de mim."],
		"3": ["Bronze, joelho inchado e o melhor sanduíche da minha vida.", "Terceiro lugar no pódio e {primeiro|primeira} na fila do gelo."]},
	"marca": {
		"livre": ["{brand} está comigo desde o treino das seis. Obrigad{o|a} pela confiança.", "Chegou caixa da {brand}. Abri com a delicadeza de sempre: cotovelada.",
			"Não indico o que não uso. {brand}, eu uso."]},
}

## Comentários por assunto. 2 = pegou fogo, 1 = normal, 0 = passou batido.
const CROWD := {
	"treino": [["De novo saco?", "Acho que já vi esse vídeo."],
		["Bora!", "Que cardio é esse?", "Minha perna doeu só de ver.", "Foco total.", "Essa mão está pesada."],
		["Esse saco devia ganhar adicional de insalubridade.", "Mostrei para o meu treinador e ele me mandou embora.", "Passei dez minutos vendo isso em looping.", "Quem aceita lutar depois de ver isso?"]],
	"fas": [["Escrevi e ninguém respondeu.", "Oi?"],
		["Vou de ônibus, doze horas, mas vou!", "Aqui em casa todo mundo para na hora da luta.", "Treino há quatro meses por sua causa.", "Respondeu! Vou emoldurar."],
		["RESPONDEU MEU COMENTÁRIO. Posso morrer.", "Isso aqui virou a melhor live do ano.", "Nunca vi lutador responder tanta gente.", "Virei fã hoje e nem gosto de luta."]],
	"humor": [["Não entendi.", "Volta para o treino."],
		["Ri no ônibus e me olharam torto.", "O técnico viu isso?", "Essa foi boa.", "Seguindo só pelas piadas."],
		["Estou chorando de rir.", "Já virou figurinha no grupo da família.", "Contratem para um programa de televisão.", "Mandei para todo mundo que eu conheço."]],
	"provocar": [["Fala menos.", "Ganha primeiro, depois fala."],
		["Esquentou!", "Quero ver falar isso na encarada.", "Já comprei a pipoca.", "{opp} não vai gostar."],
		["MEU DEUS, ALGUÉM TIRA O CELULAR DESSA CRIATURA.", "Essa luta tem que ser amanhã.", "{opp} apagou o aplicativo depois dessa.", "Printado para a eternidade."]],
	"casa": [["Cadê a luta?", "Bonita a cortina."],
		["Que família linda.", "Lavou a louça direito?", "Gente como a gente.", "Essa cozinha tem cheiro de comida boa."],
		["Chorei com essa foto.", "É por isso que eu torço por você.", "Todo mundo queria almoçar aí.", "Melhor foto do seu perfil."]],
	"podio": [["Parabéns.", "Qual campeonato é esse?"],
		["Que orgulho!", "Eu estava lá!", "De onde é essa academia?", "Cabe mais medalha nesse pescoço.", "Meu filho quer saber se é de chocolate."],
		["Anota esse nome.", "Vi lutar de manhã, vi lutar à tarde e quem cansou fui eu.", "Daqui a cinco anos eu mostro este post para todo mundo.", "Isso já dá para vender ingresso."]],
	"marca": [["Mais um anúncio.", "Deixei de seguir."],
		["Tem cupom?", "Uso também, aprovo.", "Pelo menos essa é boa."],
		["Comprei na hora.", "A única propaganda que eu assisto até o fim."]],
}

## O que a torcida anda pedindo. É daqui que se lê o que vai render na semana que vem.
const WANT := {
	"treino": ["Sumiu o treino? Mostra como está essa mão!", "Posta treino, a gente quer ver trabalho.", "Cadê os vídeos da academia?", "Quero ver o camp por dentro."],
	"fas": ["Responde a gente uma vez na vida!", "Abre uma caixa de perguntas.", "Mandei mensagem há três meses e ainda espero.", "Conversa com a torcida, vai."],
	"humor": ["Saudade de quando você postava besteira.", "Este perfil está sério demais.", "Faz a gente rir, a semana está difícil.", "Conta aquela história engraçada do vestiário."],
	"provocar": ["E {opp}, vai ficar por isso mesmo?", "Fala de {opp}, por favor!", "Queria ver você colocando {opp} no lugar.", "Ninguém vai cutucar {opp}?"],
	"podio": ["Cadê a foto da medalha?", "Mostra esse pódio!", "Soube do campeonato pela sua família. Posta!"],
	"casa": ["Como é a sua casa? Mostra a família!", "Queria ver sua vida fora da academia.", "Quem cozinha aí na sua casa?", "Posta o domingo, não só a segunda."],
}

const NOISE := ["Vem lutar na minha cidade!", "Meu primo te ganhou no videogame.", "Cheguei cedo hoje.", "Troca esse calção.", "Quem está vendo isso escondido no trabalho?",
	"Tamanho da orelha!", "Boa noite, família.", "Alguém sabe que horas é a luta?", "Manda um abraço para o Jair da padaria.", "Assisto desde o amador."]

const FOLK := ["leo.do.muaythai", "carlinha_bjj", "tio_do_pastel", "manu_strike", "seu_osvaldo58", "jef.grappler", "bia.rounds", "marcao_pesado", "duda.na.grade", "profe_ritinha",
	"caio_sem_guarda", "nanda.cage", "velho_do_boxe", "gui_kimura", "tati.corner", "rafa_lowkick", "junior.da.van", "lu_esparadrapo", "beto_gongo", "iris.fightnight",
	"davi_faixabranca", "sol.do.octogono", "zeca_cutman", "malu_clinch", "toninho_ring", "ana.da.portaria", "vini_cardio", "paula_round3", "kaue.gancho", "dona_neusa_luta"]

## Conversas que aparecem embaixo da foto. Cada resposta: [o que ele escreve, efeito, o que acontece depois].
## Efeito: fo = seguidores (multiplicador), im = imagem, re = respeito, mo = moral, heat = rivalidade, cash = dinheiro.
## "when": "" sempre, "luta" só com luta marcada, "fa" só fora da semana da luta.
const TALKS := {
	"menino": {"who": "mae.do.theo", "t": "Meu filho tem oito anos e treina por sua causa. Ele faz aniversário amanhã.", "when": "", "a": [
		["Me manda o endereço. Vai chegar uma luva aí.", {"im": 3.0, "mo": 1.5, "cash": -120.0}, "Ele dormiu com a luva no travesseiro. Olha a foto."],
		["Parabéns, Theo! Guarda alta e come verdura.", {"im": 1.5, "fo": 1.01}, "Ele leu quatro vezes em voz alta."]]},
	"sofa": {"who": "rei_do_sofa", "t": "Só ganhou de ninguém até hoje.", "when": "", "a": [
		["E você, ganhou de quem?", {"fo": 1.03, "im": -1.0}, "Do controle remoto. Três vezes."],
		["Justo. Estou tentando piorar essa lista.", {"fo": 1.015, "im": 1.5}, "Droga, agora gostei de você."]]},
	"mestre": {"who": "mestre_aposentado", "t": "Você baixa a esquerda quando sai do jab. De nada.", "when": "", "a": [
		["Fui ver o vídeo. O senhor tem razão.", {"re": 2.5, "mo": 0.5}, "Trinta anos de academia, minha filha digita para mim. Levanta essa mão."],
		["Baixo de propósito.", {"fo": 1.01, "re": -1.0}, "Foi o que disse o último que eu vi cair."]]},
	"moto": {"who": "junior.da.van", "t": "Apostei a minha moto em você. Sem pressão.", "when": "luta", "a": [
		["Vende a moto antes, pelo amor de Deus.", {"fo": 1.02, "im": 1.0}, "Tarde demais. Já estou indo de ônibus para torcer."],
		["Então já escolhe a cor da próxima.", {"fo": 1.03, "mo": 1.0}, "VERMELHA!"]]},
	"fa_dele": {"who": "team_rival_oficial", "t": "{opp} vai te desmontar em dois rounds.", "when": "luta", "a": [
		["Guarda esse print.", {"fo": 1.02, "heat": 3.0}, "Guardado e com data."],
		["Tomara que seja uma boa luta.", {"re": 1.5}, "Assim não tem graça discutir com você."]]},
	"tatuagem": {"who": "marcao_pesado", "t": "Tatuei o seu rosto nas costas. Ficou parecido?", "when": "", "a": [
		["Ficou melhor do que eu.", {"fo": 1.02, "im": 1.0}, "Minha mãe chorou. Não sei se foi de alegria."],
		["Você me deve direito de imagem.", {"fo": 1.02}, "Pago em pastel."]]},
	"loja": {"who": "luvas_do_bairro", "t": "Somos uma loja pequena de luvas. Grava um vídeo e a gente paga o que pode.", "when": "", "a": [
		["Manda o par. O vídeo sai hoje.", {"cash": 400.0, "im": 0.5}, "Vendemos em uma tarde o que a gente vende no mês!"],
		["Guarda o dinheiro. Posto de graça.", {"im": 3.0, "fo": 1.01}, "Sua foto foi para a parede da loja."]]},
	"mesa": {"who": "mesa_redonda_mma", "t": "Faltou chão na última luta. Errado?", "when": "", "a": [
		["Faltou. Estou resolvendo.", {"re": 2.0}, "Resposta rara. Vamos falar disso no programa."],
		["Faltou você lá dentro comigo.", {"fo": 1.025, "re": -1.0}, "Anotado. Vamos falar disso no programa também."]]},
	"escola": {"who": "ana.da.portaria", "t": "Estudei com você na quinta série. Você chorava na educação física.", "when": "", "a": [
		["Mentira. Era na aula de matemática.", {"fo": 1.02, "im": 1.0}, "Tenho foto."],
		["Não conta para ninguém.", {"fo": 1.015}, "Já contei."]]},
	"peso": {"who": "duda.na.grade", "t": "Esse rosto está redondo para quem tem balança daqui a pouco.", "when": "luta", "a": [
		["Estou com fome. Cuidado comigo.", {"fo": 1.03}, "Retiro o que eu disse."],
		["Na sexta eu te mostro.", {"mo": 1.0}, "Vou estar na frente da televisão com a calculadora."]]},
	"vestibular": {"who": "davi_faixabranca", "t": "Largo a faculdade para lutar? Responde sério.", "when": "", "a": [
		["Termina a faculdade. O tatame abre à noite.", {"im": 2.5, "re": 1.0}, "Minha mãe mandou te agradecer."],
		["Aguenta dois anos de treino às seis. Depois me pergunta de novo.", {"re": 2.0}, "Amanhã às seis, então."]]},
	"pedido": {"who": "caio_sem_guarda", "t": "Vou pedir a minha namorada em casamento na sua luta. Combina comigo?", "when": "luta", "a": [
		["Combinado. Mas espera eu ganhar.", {"fo": 1.025, "mo": 1.0}, "Ela disse que só casa se você ganhar mesmo."],
		["Faz antes. Vai que demora.", {"fo": 1.02}, "Ela leu isto aqui. Obrigado por nada."]]},
}

## Quem falou e perdeu encontra o próprio texto de volta; quem falou e ganhou também.
const PRINT_LOST := {"who": "gui_kimura", "t": "Achei um print seu: “{old}” E a luta, como foi mesmo?", "a": [
	["Falei, perdi e estou aqui.", {"re": 2.5, "im": 1.0}, "Respeito. Apaguei o print."],
	["Guarda que eu vou usar na revanche.", {"fo": 1.03, "heat": 4.0}, "Guardado em três lugares."],
	["Apagar a publicação", {"fo": 0.97, "im": -1.0}, "Apagou! Ainda bem que eu tinha o print."]]}
const PRINT_WON := {"who": "iris.fightnight", "t": "“{old}” Esse print envelheceu muito bem.", "a": [
	["Eu avisei.", {"fo": 1.05, "im": -0.5}, "Avisou mesmo. Próximo!"],
	["Na hora eu estava tremendo.", {"fo": 1.03, "im": 2.0}, "Melhor resposta possível."]]}

## Marcas redondas: [seguidores, quem comemora, o que diz].
const MILES := [[1000, "amigo", "Mil pessoas. Eu lembro de quando era a sua mãe e eu."], [5000, "amigo", "Cinco mil! Me paga um lanche, influencer."],
	[10000, "par", "Dez mil seguidores e ainda não aprendeu a dobrar toalha."], [50000, "pai", "O moço do posto pediu foto. Comigo! Porque eu sou da sua família."],
	[100000, "empresario", "Cem mil. Agora são as marcas que ligam para mim."], [500000, "amigo", "Meio milhão. Eu não posso mais te xingar em público."],
	[1000000, "mae", "Um milhão de pessoas e você ainda não atende o telefone."], [5000000, "empresario", "Cinco milhões. Vou precisar de mais um telefone."]]
