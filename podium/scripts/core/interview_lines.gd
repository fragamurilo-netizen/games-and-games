extends RefCounted
## Zona mista. Só lê o placar final e o último confronto concluído.
## A voz pertence ao atleta. A pergunta acompanha a tentativa e o resultado.

# Momentos em que um atleta desta disciplina costuma prestar atenção no replay.
const DETAIL := {
	"100m": "a saída dos blocos", "110mb": "a passada entre as barreiras", "4x100": "a troca do bastão",
	"distancia": "a entrada na tábua", "triplo": "a distância do segundo salto", "altura": "a curva antes da impulsão",
	"vara": "o encaixe da vara", "peso_arr": "o apoio da perna da frente", "disco": "a saída do disco da mão",
	"martelo": "a velocidade dos giros", "dardo": "a posição do braço na hora de lançar",
	"50livre": "a primeira braçada depois do mergulho", "100costas": "a aproximação da parede",
	"100peito": "o tempo entre a braçada e a pernada", "100borboleta": "a altura da respiração",
	"200medley": "a passagem de costas para peito", "remo": "a entrada das pás na água",
	"canoagem": "a cadência das remadas", "800m": "a posição na última curva",
	"maratona": "o ritmo na segunda metade", "aguas": "a passagem pelas boias",
	"estrada": "a escolha da roda no pelotão", "keirin": "o momento de sair pro sprint",
	"triatlo": "a transição da bicicleta pra corrida", "arco": "a mão na hora de soltar a corda",
	"pistola": "a pressão do dedo no gatilho", "carabina": "o apoio da coronha",
	"skeet": "o movimento do cano depois do disparo", "golfe": "a leitura do green",
	"peso": "a trajetória da barra", "plataforma": "a posição das mãos na entrada",
	"trampolim3": "o impulso da prancha", "sincro10": "o tempo de saída da dupla",
	"cama": "a posição dos pés no centro da tela", "mesa": "a altura do segundo voo",
	"solo": "a última diagonal", "trave": "o equilíbrio nas ligações", "paralelas": "a troca de barras",
	"barra": "a retomada da barra", "fita": "o desenho das espirais", "nado_art": "a sincronia do grupo",
	"boxe": "a distância do jab", "tkd": "a altura dos chutes", "espada": "o alcance do afundo",
	"judo": "a disputa pela pegada", "luta": "a entrada nas pernas", "tenis": "a devolução do saque",
	"tenis_mesa": "a leitura do efeito no saque", "badminton": "a volta ao centro da quadra",
	"squash": "a posição na hora de devolver", "volei": "a formação do bloqueio",
	"praia": "a cobertura da dupla", "fut": "a movimentação sem a bola", "hand": "o espaço na linha de seis metros",
	"hoq": "a chegada na área", "polo": "a troca de passes na frente do gol",
	"lax": "a movimentação por trás do gol", "basq": "o posicionamento no rebote",
	"b3": "a saída da bola depois do rebote", "rug": "a linha de passe depois do contato",
	"flag": "a mudança de direção nas rotas", "surfe": "a escolha das ondas",
	"skate_rua": "a aproximação do corrimão", "skate_park": "a velocidade nas transições",
	"bmx_free": "a volta das rodas à rampa", "bmx_race": "a saída do portão", "mtb": "a frenagem nas descidas",
	"esc_vel": "a sequência de pés", "esc_guia": "a escolha dos descansos", "esc_boul": "a posição do quadril",
	"vela_bote": "a mudança de bordo", "vela_wind": "a inclinação da vela", "vela_skiff": "a subida do balão", "slalom_k1": "a saída das portas",
	"slalom_x": "a entrada na corrente", "beisebol": "o tempo da rebatida", "softbol": "a leitura do lançamento",
	"cricket": "a escolha das bolas pra atacar", "hip_saltos": "a contagem das passadas",
	"hip_adestramento": "a transição entre andamentos", "hip_cce": "o galope na aproximação dos obstáculos",
	"pent": "a chegada ao estande de tiro",
}

# Cada resposta começa com uma frase que o jogador vê antes de escolher.
# Alegria, pódio, decepção e a maneira de contar a história.
const VOICE := {
	"calmo": ["Agora dá pra soltar o ar.", "Ainda estou entendendo o que aconteceu.", "Vou precisar de um tempo pra digerir.", "Vou sentar com a equipe e conversar sem pressa."],
	"explosivo": ["Quase perdi a voz quando vi o resultado!", "Ainda estou com o coração disparado.", "Dá uma raiva na hora, sabe?", "Preciso gastar um pouco dessa energia antes de dormir."],
	"showman": ["Eu queria ouvir esse barulho de novo!", "A torcida fez a parte dela.", "Queria ter dado outra alegria pra torcida.", "Fiquei procurando o pessoal lá da última fileira."],
	"timido": ["Eu nem sei pra onde olhar agora.", "Vi minha família comemorando antes de olhar o placar.", "É difícil falar logo depois.", "Vou ligar pra casa. É onde eu consigo contar tudo."],
	"focado": ["Hoje eu consegui executar o plano.", "Consegui manter a cabeça no lugar.", "Estou repassando tudo na cabeça.", "Ainda hoje eu vou anotar o que senti antes que esqueça."],
	"brincalhao": ["Acho que agora vão me deixar escolher a música!", "Já tenho história pra contar na volta.", "Dessa vez a piada vai ser comigo.", "A turma vai me lembrar dessa entrevista por um bom tempo."],
	"frio": ["Era esse o resultado que eu buscava.", "Estou contente, mas sei onde dá pra melhorar.", "A expectativa era outra.", "Prefiro separar o que eu senti do que os números mostram."],
	"emotivo": ["Se eu falar da minha família, vou chorar.", "Eu queria abraçar tanta gente agora.", "Hoje apertou aqui no peito.", "Pensei em todo mundo que acordou cedo pra treinar comigo."],
}

const MEDALS := ["ouro", "prata", "bronze"]


static func build(ev: Dictionary, results: Array, attempt: int, training: bool, record: bool, last: Dictionary = {}) -> Dictionary:
	for i in results.size():
		var row: Dictionary = results[i]
		var p: Dictionary = row.get("p", {})
		if p.get("eu", false) and p.has("spec"):
			return _write(ev, row, p, i + 1, attempt, training, record, last)
	return {}


static func _write(ev: Dictionary, row: Dictionary, p: Dictionary, place: int, attempt: int, training: bool, record: bool, last: Dictionary) -> Dictionary:
	var pr := Person.profile(p, ev)
	var mark := str(row.get("txt", "")).strip_edges()
	var invalid := mark in ["sem marca", "sem tempo", "DQ", "DESCL."]
	var podium := not training and not invalid and place <= 3
	var win := podium and place == 1
	var team := bool(ev.get("time", false))
	var rank := "%dº lugar" % place
	var result := rank if not invalid else ("Desclassificação" if mark in ["DQ", "DESCL."] else "Sem marca válida")
	if not invalid and mark != "" and mark != rank:
		result += "  ·  " + mark
	if training:
		result = "Treino  ·  " + result
	var name := str(p["nome"])
	var question: String
	var detail := str(DETAIL.get(Person.Story.discipline(p, ev), "o começo da prova"))
	var medal := str(MEDALS[place - 1]) if podium else ""
	var take := str(p.get("traco", "calmo"))
	var voice: Array = VOICE.get(take, VOICE["calmo"])
	var outcome := 0 if win else (1 if podium else 2)
	var header := "Depois da prova"
	var result_line := str(voice[outcome])
	var result_tail := str(voice[3])
	var focus := "Quero rever " + detail + "."
	var lesson := "Na hora, tudo passa rápido. Quero comparar o que senti com o que aparece na imagem."
	if invalid:
		question = "%s, hoje o resultado não valeu. Como você lida com isso?" % name
		lesson = "Antes de tentar de novo, preciso entender o que aconteceu e conferir a regra com a equipe."
	elif training:
		question = "%s, o que você leva deste treino para a competição?" % name
		header = "Sessão de treino"
		result_line = "Era o dia de testar sem medo de errar."
		result_tail = "Agora eu sei o que posso repetir quando valer medalha."
	elif record:
		question = "%s, essa é sua melhor marca nos Jogos. Que lembrança fica deste dia?" % name
		header = "Recorde pessoal" if attempt == 1 else "Revanche  ·  Recorde pessoal"
		result_line = "Dá vontade de levar uma foto desse placar pra casa."
		result_tail = "A primeira coisa que fiz foi conferir o número de novo."
	elif attempt > 1:
		header = "Revanche  ·  tentativa %d" % attempt
		question = "%s, você voltou para competir e ficou em %s. O que mudou na revanche?" % [name, rank]
		focus = "Desta vez eu observei melhor " + detail + "."
		lesson = "Já conhecia o desafio. Deu pra comparar as duas tentativas sem mudar tudo de uma vez."
		result_line = "Eu já sabia como ia sentir a pressão."
	elif team:
		var achievement := ("a " if medal == "prata" else "o ") + (medal if podium else rank)
		question = "%s, a equipe sai com %s. O que vocês vão guardar dessa disputa?" % [name, achievement]
		result_tail = "Cada um viveu esse dia de um jeito. Quero reunir todo mundo agora pra ouvir as histórias."
	elif podium:
		var article := "a " if medal == "prata" else "o "
		question = "%s, o que %s%s representa para você?" % [name, article, medal]
		header = "No pódio"
		lesson = "A gente repetiu isso até cansar. Quero guardar o vídeo pra mostrar como saiu aqui."
	elif place == 4:
		question = "%s, uma posição separou você do pódio. Como é sair daqui hoje?" % name
	else:
		question = "%s, a disputa terminou em %s. O que ficou dessa experiência?" % [name, rank]
	if not invalid and not training and not last.is_empty() and attempt == 1 and not record:
		var foe := str(last.get("foe", ""))
		var score := str(last.get("score", ""))
		if foe != "" and score != "":
			question = "%s, o que mais marcou esse último confronto?" % name
			var opponent := str(Person.country(foe)["nome"])
			header = "%s  ·  %s × %s  ·  %s" % [last.get("round", "Último jogo"), Person.country(p["pais"])["nome"], opponent, score]
	var motive := str(pr["motivacao"])
	var personal := "Quero " + motive.trim_prefix("Quer ")
	var memory := "Na hora da chamada eu pensei nisso. Foi o que me trouxe até aqui."
	if podium:
		memory = "Quando vi o resultado, foi a primeira coisa que me veio à cabeça."
	elif attempt > 1:
		memory = "Foi por isso que eu quis voltar e tentar mais uma vez."
	elif training:
		memory = "É o que me tira da cama até nos dias em que o treino pesa."
	elif invalid:
		memory = "O que aconteceu hoje não muda essa vontade."
	var reaction := ("feliz" if podium else "frustrado") if not training else "sereno"
	if take == "emotivo" and podium:
		reaction = "emocionado"
	var options := [
		{"title": "O resultado", "lead": result_line, "tail": result_tail, "mood": reaction,
			"outro": "Valeu pela conversa, %s. A gente volta com a classificação." % name},
		{"title": "A técnica", "lead": focus, "tail": lesson, "mood": "concentrado",
			"outro": "Esse é um bom detalhe para observar no replay. Obrigado pela análise, %s." % name},
		{"title": "Minha motivação", "lead": personal, "tail": memory, "mood": "emocionado" if podium else "sereno",
			"outro": "Boa sorte nesse próximo passo, %s. Até a próxima!" % name},
	]
	return {"player": p, "question": question, "header": header, "result": result, "podium": podium,
		"options": options, "event": "%s  ·  %s" % [ev["esporte"], ev["prova"]], "kit": str(ev.get("kit", "atletismo"))}
