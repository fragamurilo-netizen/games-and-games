extends RefCounted
## As conversas das viradas da carreira (athlete_turns.gd): o corte, a volta, o peso novo, a luta que ele largou, o rival
## que não esqueceu e a hora de parar. Mesmo formato de athlete_story_book.gd; "sai": só abre quando o sistema chama.
## Efeitos daqui: "adeus" anuncia a despedida, "revanche" põe o empresário atrás dela, "abre" leva a uma página,
## "rumo" muda o pedido ao empresário. Marca própria: #liga.
const STORIES := {
	# --- O corte -------------------------------------------------------------------------------
	"cortado": {"who": "empresario", "fora": "tecnico", "sai": true, "real": true, "s": {
		"a": {"t": ["O #liga ligou. Não foi para marcar luta.", "Você está fora. Eles disseram obrigado três vezes, e foi assim que eu entendi."], "o": [
			["Eu volto por baixo. Me arruma luta.", {"rumo": "ritmo", "moral": 4, "v": 4, "em": ["estrada", 5]}, "Duas vitórias lá fora e eles atendem de novo. Começo a ligar hoje."],
			["Acho que o problema é o peso.", {"v": 2, "abre": "categoria", "em": ["estrada", 9]}, "Então sobe na balança e olha com calma. Se for mudar, é agora, que ninguém está olhando."],
			["Preciso sumir um pouco.", {"cond": 10, "moral": -2, "em": ["sumiu", 6]}, "Some. Mas deixa o telefone ligado para mim."]]},
		"estrada": {"t": ["Falei com quem decide. Eles não esqueceram você.", "Não esquecer não é contrato. Ganha duas e eu volto lá com o vídeo na mão."], "fx": {"v": 2}},
		"sumiu": {"t": ["Seis semanas. Já deu para sentir falta?"], "o": [
			["Já. Pode ligar para todo mundo.", {"rumo": "ritmo", "moral": 5, "v": 5}, "Eu já tinha ligado. Estava esperando você responder."],
			["Ainda não sei se volto.", {"moral": -3, "em": ["sabe", 8]}, "Não precisa saber hoje. Só não decide à noite."]]},
		"sabe": {"t": ["Passei aí na frente e a luz estava apagada.", "Me responde quando puder. Não é sobre trabalho."], "fx": {"v": 4, "moral": 3}}}},
	"corte_casa": {"who": "mae", "fora": "par", "when": ["tn_cortado"], "cool": 0, "min": 0, "w": 3.0, "s": {
		"a": {"t": ["Uma moça no mercado perguntou por que você não aparece mais na televisão.", "Eu disse que você está de férias. Está?"], "o": [
			["Estou voltando, só que pela porta dos fundos.", {"v": 5, "moral": 4}, "Porta é porta."],
			["Me mandaram embora.", {"v": 7, "moral": 2}, "Já mandaram seu avô embora de três lugares. No quarto ele virou o dono."],
			["Não quero falar disso.", {"v": -3}, "Então não fala. Come."]]}}},
	"volta_perto": {"who": "empresario", "fora": "tecnico", "when": ["tn_volta_perto"], "real": true, "cool": 0, "min": 0, "w": 4.0, "s": {
		"a": {"t": ["Mandei o vídeo das suas duas últimas. Responderam em onze minutos.", "Ninguém responde em onze minutos por educação."], "o": [
			["Diz que eu aceito qualquer data.", {"v": 4, "moral": 5}, "Nunca fala isso em voz alta. Mas eu digo."],
			["Diz que agora custa mais caro.", {"v": 6, "pop": 1}, "Essa é a frase que eu estava esperando desde que te conheci."]]}}},
	"de_volta": {"who": "empresario", "fora": "tecnico", "sai": true, "real": true, "s": {
		"a": {"t": ["Está assinado. Você está de volta ao #liga.", "Guardei a mensagem em que eles te dispensaram. Quer que eu apague?"], "o": [
			["Imprime e cola na parede do vestiário.", {"moral": 9, "v": 6}, "Já está colada. Mandei fazer em tamanho grande."],
			["Apaga. Começou outra coisa.", {"moral": 7, "v": 4, "resp": 2}, "Apagada. Boa sorte, estreante."]]}}},
	# --- O peso novo ---------------------------------------------------------------------------
	"peso_sobe": {"who": "tecnico", "sai": true, "real": true, "s": {
		"a": {"t": ["Hoje você treina com os grandes.", "Vai descobrir que eles também são rápidos. Só que pesam."], "o": [
			["Deixa eu sentir logo.", {"moral": 3, "v": 3, "em": ["sentiu", 3]}, "Devagar. Ninguém carrega você no colo nessa categoria."],
			["Vou comer de verdade pela primeira vez em anos.", {"moral": 6, "kin": 2, "em": ["sentiu", 3]}, "Come limpo. Sobremesa não bate por você."]]},
		"sentiu": {"t": ["Você parou de ganhar no empurrão e começou a ganhar no ângulo.", "Era isso que eu queria desta mudança."], "fx": {"v": 4, "rt": {"read": 3}}}}},
	"peso_desce": {"who": "tecnico", "sai": true, "real": true, "s": {
		"a": {"t": ["Você vai ser o maior da sala e o mais mal-humorado.", "Joga fora o que tem no armário. Eu espero."], "o": [
			["Já joguei.", {"moral": -1, "v": 4, "em": ["fome", 4]}, "E o pacote atrás do arroz?"],
			["Deixa só o chocolate.", {"moral": 2, "v": -1, "em": ["fome", 4]}, "Não."]]},
		"fome": {"t": ["Olhei a planilha. Seu peso está onde a gente combinou.", "Seu humor não, mas isso não sobe na balança."], "fx": {"v": 4, "moral": 1}}}},
	# --- A luta que ele largou -----------------------------------------------------------------
	"saiu_corpo": {"who": "tecnico", "sai": true, "real": true, "s": {
		"a": {"t": ["Fez certo.", "Ninguém vai te bater palma por isso. Eu estou batendo."], "o": [
			["Em quanto tempo eu volto?", {"v": 3, "moral": 2}, "Três semanas de piscina. Depois a gente conversa com saco de areia."],
			["Parece que eu fugi.", {"v": 4, "moral": 3}, "Quem foge não fica com essa cara."]]}}},
	"saiu_peso": {"who": "empresario", "fora": "tecnico", "sai": true, "real": true, "s": {
		"a": {"t": ["Passei a manhã pedindo desculpa em seu nome.", "O outro lado fez dieta também. Ele lembrou disso umas quatro vezes."], "o": [
			["Talvez essa categoria não seja mais minha.", {"v": 3, "abre": "categoria"}, "Talvez. Olha os números antes de responder para mim."],
			["Não vai acontecer de novo.", {"v": 2}, "Anotei a data de hoje."]]}}},
	"saiu_cabeca": {"who": "amigo", "fora": "tecnico", "sai": true, "s": {
		"a": {"t": ["Vi a notícia. Não vou perguntar por quê.", "Estou passando aí com comida e sem assunto."], "o": [
			["Traz a comida.", {"v": 8, "moral": 8}, "Chego em vinte minutos."],
			["Hoje eu queria ficar só.", {"v": 2, "moral": 3, "em": ["porta", 1]}, "Deixo na porta, então."]]},
		"porta": {"t": ["O pote voltou lavado. Bom sinal."], "fx": {"v": 3, "moral": 2}}}},
	"saiu_demais": {"who": "empresario", "fora": "tecnico", "sai": true, "real": true, "s": {
		"a": {"t": ["Terceira vez.", "Hoje ninguém gritou comigo. Disseram que vão pensar, e isso é muito pior."], "o": [
			["Me consegue uma luta na hora ruim. Eu pago essa conta.", {"rumo": "ritmo", "v": 5, "resp": 2}, "Assim eu consigo defender você."],
			["Eu não devo nada a ninguém.", {"v": -8, "img": -3}, "Então eu também não vou ligar para ninguém esta semana."]]}}},
	# --- O rival que não esquece ---------------------------------------------------------------
	"rv_bateu": {"who": "rival", "when": ["rival", "tn_ganhou_dele", "livre"], "min": 10, "cool": 34, "w": 1.5, "s": {
		"a": {"t": ["Você ainda tem a foto da nossa luta no seu perfil?", "Eu tenho a minha versão. Nela eu estava com a mão quebrada desde o primeiro round."], "o": [
			["Cura a mão e assina.", {"calor": 10, "revanche": true, "v": 4, "moral": 2}, "Já curou. Estou esperando o seu empresário."],
			["Não sabia da mão. Lutou muito, então.", {"calor": -14, "resp": 3, "v": 16}, "Agora eu fiquei sem resposta pronta."],
			["Na minha versão você estava deitado.", {"calor": 22, "img": -2, "pop": 1, "em": ["publico", 2], "opf": "Na minha versão você estava deitada."}, "Guarda essa. Você vai precisar engolir inteira."]]},
		"publico": {"t": ["Coloquei a sua mensagem na televisão do vestiário.", "Meu time inteiro treinou olhando para ela."], "fx": {"calor": 10, "desafia": true, "revanche": true}}}},
	"rv_apanhou": {"who": "rival", "when": ["rival", "tn_perdeu_dele", "livre"], "min": 6, "cool": 34, "w": 1.6, "s": {
		"a": {"t": ["Achei o seu protetor bucal. Caiu do meu lado e veio junto na mala.", "Mando pelo correio ou você vem buscar?"], "o": [
			["Guarda. Eu busco na revanche.", {"calor": 10, "revanche": true, "moral": 5, "v": 6}, "Está na prateleira, do lado do troféu."],
			["Pode jogar fora.", {"moral": -2}, "Não vou jogar. Um dia você pede."],
			["Apaga este número.", {"calor": 18, "moral": 2, "em": ["foto", 3]}, "Apago. Depois de postar."]]},
		"foto": {"t": ["Postei a foto do protetor. Duzentos comentários.", "Cento e noventa pediram a segunda luta."], "fx": {"calor": 8, "pop": 1, "revanche": true}}}},
	"rv_trilogia": {"who": "rival", "when": ["rival", "tn_trilogia"], "min": 20, "cool": 0, "w": 3.5, "s": {
		"a": {"t": ["Meu filho perguntou quem é a pessoa na parede do meu escritório.", "É você. Nós dois sangrando, na segunda luta. Falei que era o meu melhor professor."], "o": [
			["Tenho a mesma foto.", {"calor": -40, "resp": 5, "img": 4, "moral": 8, "v": 40}, "Eu sabia."],
			["Ainda cabe uma quarta.", {"calor": 6, "revanche": true, "moral": 4, "v": 15}, "Minha esposa acabou de ler isso por cima do meu ombro. Não cabe, não. Mas cabe."]]}}},
	# --- A hora de parar -----------------------------------------------------------------------
	"hora": {"who": "tecnico", "when": ["tn_duvida", "livre"], "real": true, "min": 0, "cool": 24, "w": 9.0, "s": {
		"a": {"t": ["Fecha a porta. Senta.", "Você continua sendo o primeiro a chegar. Mas o soco que você via sair, agora você vê chegar."], "o": [
			["Mais uma. A última.", {"adeus": true, "v": 8, "moral": 6, "em": ["inteira", 2]}, "Então essa a gente faz inteira. Do jeito certo, com todo mundo olhando."],
			["Ainda tenho o que fazer lá dentro.", {"v": -1, "em": ["olho", 9]}, "Eu sei. Mas vou ficar te olhando de mais perto."],
			["Acabou, não acabou?", {"v": 10, "moral": -2, "abre": "parar"}, "Quem responde isso é você. Eu fico do seu lado nas duas respostas."]]},
		"inteira": {"t": ["Contei para os mais novos que é a sua última.", "Amanhã vai ter fila para ser seu parceiro. Não seja bonzinho."], "fx": {"moral": 4, "v": 3}},
		"olho": {"t": ["Anotei três treinos em que você saiu com a mão na cabeça.", "Você disse que era o capacete. Eu deixei você dizer."], "o": [
			["Vou fazer os exames.", {"v": 7, "cash": -400, "cond": 4, "em": ["exame", 2]}, "Obrigado."],
			["Era o capacete.", {"v": -5}, "Então amanhã eu troco o capacete."]]},
		"exame": {"t": ["Li o laudo duas vezes. Está limpo.", "Limpo não quer dizer de graça. Mas hoje eu durmo."], "fx": {"v": 4, "moral": 5}}}},
	"dor": {"who": "par", "fora": "mae", "when": ["tn_nocautes", "livre"], "min": 12, "cool": 60, "w": 1.6, "s": {
		"a": {"t": ["Ontem você contou a mesma história duas vezes no jantar.", "Eu ri nas duas. Na segunda eu estava com medo."], "o": [
			["Marca o médico. Eu vou.", {"v": 9, "cash": -400, "moral": 2, "em": ["laudo", 2]}, "Já marquei. Quinta, dez horas."],
			["Era cansaço.", {"v": -4, "em": ["terceira", 7]}, "Tomara."],
			["Estou pensando em parar.", {"v": 8, "abre": "parar"}, "Não pensa por mim. Mas pensa."]]},
		"laudo": {"t": ["O médico disse que está tudo bem e pediu para você dormir mais e apanhar menos.", "Colei na geladeira. A parte do apanhar está grifada."], "fx": {"v": 5, "moral": 4, "cond": 4}},
		"terceira": {"t": ["Hoje você contou de novo.", "Eu não consegui rir."], "fx": {"v": -3, "moral": -4}}}},
	"ultima_casa": {"who": "pai", "fora": "mae", "when": ["tn_adeus", "perto"], "min": 0, "cool": 0, "w": 9.0, "s": {
		"a": {"t": ["Comprei passagem para a sua última. Ida e volta, janela.", "Nunca te disse, mas eu fui em todas as do começo. Ficava atrás do pilar para você não se distrair."], "o": [
			["Desta vez você senta na frente.", {"v": 15, "moral": 10, "torce": true}, "Na frente eu não sei onde pôr as mãos."],
			["Eu sabia, pai. Dava para ver o boné.", {"v": 14, "moral": 9, "torce": true}, "Aquele boné nunca prestou para nada."]]}}},
}
