class_name Estrelato
extends RefCounted
## Do anonimato à lenda. Todo ano chega gente inventada ao mercado; cada pessoa faz a própria carreira fora do seu estúdio,
## estoura, esfria e às vezes vira estrela. Os degraus valem para todo mundo; vida própria e golpes de sorte, só para
## personagens inventados e adultos. Tudo sorteia à parte e não desloca a sorte do resto da partida.

const VERSAO := 1
const INICIAIS := 240
## [fama a partir de, nome F, nome M, o que muda]
const DEGRAUS := [[0.0, "Anônima", "Anônimo", "Ninguém sabe o nome. O cachê é mínimo e quase todo papel serve."],
	[15.0, "Promessa", "Promessa", "A crítica já anotou o nome. O público ainda não."],
	[28.0, "Rosto conhecido", "Rosto conhecido", "Reconhecem na rua, mas não lembram de onde."],
	[43.0, "Nome de cartaz", "Nome de cartaz", "O nome vai para o cartaz e ajuda a vender ingresso."],
	[58.0, "Estrela", "Estrela", "Abre um filme sozinha no fim de semana de estreia."],
	[73.0, "Superestrela", "Superestrela", "O mundo inteiro conhece. O cachê pesa no orçamento."],
	[87.0, "Lenda", "Lenda", "O nome já é maior que os filmes."]]
## ação: [nome, o que faz, custo em rondas de imprensa, fama mínima, desde o ano, ícone]
const ACOES := {
	"imprensa": ["Ronda de entrevistas", "Rádio, jornal e TV. Pouco risco, ganho certo.", 1.0, 0.0, 1920, "comentario"],
	"visual": ["Mudar o visual", "Figurino, cabelo e postura. Uma vez por ano, aumenta o carisma.", 1.4, 0.0, 1920, "estrela"],
	"revista": ["Capa de revista", "O retrato na banca. Rende mais para quem já é reconhecido.", 2.2, 20.0, 1920, "jornal"],
	"festa": ["Noite de tapete vermelho", "Fotógrafos, flashes e o vestido do ano. Pode sair muito bem ou passar em branco.", 1.8, 12.0, 1928, "trofeu"],
	"redes": ["Desafio nas redes", "Ou vira assunto do mês ou vira piada. Risco alto.", 0.7, 0.0, 2010, "fogo"],
	"causa": ["Abraçar uma causa", "Dá menos fama e mais respeito.", 0.8, 28.0, 1950, "coracao"],
	"turne": ["Turnê internacional", "Doze cidades em três semanas. Para quem já tem nome.", 5.0, 43.0, 1935, "globo"]}
const ESPERA := 10          ## semanas entre um plano e outro para a mesma pessoa
const PAISES := ["US", "US", "BR", "BR", "GB", "KR", "IN", "FR", "JP", "MX", "ES", "IT", "CN", "NG", "AR", "DE", "AU", "TR", "SE", "PL", "PT", "EG", "ZA", "CO", "CL", "CA", "IE", "IR", "TH", "ID"]


# ---------------------------------------------------------------- degraus

static func degrau(fama: float) -> int:
	var n := 0
	for i in DEGRAUS.size(): if fama >= DEGRAUS[i][0]: n = i
	return n


static func nome_degrau(m: Mundo, id: String) -> String:
	return DEGRAUS[degrau(m.fama(id))][1 if m.pessoa(id).get("sexo", "M") == "F" else 2]


## Quanto falta para o próximo degrau, de 0 a 1. Uma lenda já chegou.
static func caminho(fama: float) -> float:
	var d := degrau(fama)
	if d == DEGRAUS.size() - 1: return 1.0
	return clampf((fama - DEGRAUS[d][0]) / (DEGRAUS[d + 1][0] - DEGRAUS[d][0]), 0.0, 1.0)


# ---------------------------------------------------------------- a gente

static func _a_parte(m: Mundo, marca: String, fn: Callable) -> void:
	var semente := m.rng.seed
	var estado := m.rng.state
	m.rng.seed = hash([semente, m.semana, "estrelato", marca])
	fn.call()
	m.rng.seed = semente
	m.rng.state = estado


static func preparar(m: Mundo) -> void:
	if int(m.estudio.get("estrelato", 0)) >= VERSAO: return
	m.estudio.estrelato = VERSAO
	_a_parte(m, "comeco", func():
		for i in INICIAIS:
			var x := i % 25
			var papel: String = "ator" if x < 17 else (["direcao", "direcao", "direcao", "roteiro", "roteiro", "fotografia", "musica", "montagem"][x - 17])
			var p := _nasce(m, papel, m.rng.randi_range(18, 58) if papel == "ator" else m.rng.randi_range(25, 62), "n_safra_%03d" % i)
			# A maioria está começando; um punhado já tem nome quando a partida abre.
			var sorte := m.rng.randf()
			p.fama = m.rng.randf_range(9, 26) if sorte < 0.6 else (m.rng.randf_range(26, 44) if sorte < 0.88 else m.rng.randf_range(44, 70))
			p.talento = clampi(int(p.talento + (p.fama - 25.0) * 0.12), 30, 97))


static func _nasce(m: Mundo, papel: String, idade: int, id: String) -> Dictionary:
	var iso: String = m.estudio.pais if m.rng.randf() < 0.22 else m.sortear(PAISES)
	var p := m.novo_talento(papel, iso, "F" if m.rng.randf() < 0.5 else "M", idade, 65.0)
	p.id = id
	p.safra = true
	p.entrada = m.ano()
	p.curva = []
	m.novatos[id] = p
	return p


## Turma nova todo ano. Antes de 2025 a base real ainda traz estreantes; depois ela acaba e a turma cresce.
static func virar_ano(m: Mundo) -> void:
	_a_parte(m, "turma", func():
		for i in (24 if m.ano() < 2025 else 40):
			var papel: String = "ator" if i % 6 < 4 else m.sortear(["direcao", "roteiro", "fotografia", "musica", "montagem"])
			var p := _nasce(m, papel, m.rng.randi_range(18, 27) if papel == "ator" else m.rng.randi_range(24, 38), m.novo_id("n"))
			p.fama = m.rng.randf_range(6, 20))
	for id in m.novatos:
		var p: Dictionary = m.novatos[id]
		if not p.get("ficticio", false) or int(p.morte) != 0: continue
		if not p.has("curva"): p.curva = []
		p.curva.append([m.ano(), snappedf(m.fama(id), 0.1)])
		if p.curva.size() > 70: p.curva.pop_front()
		if id != Fundador.ID and not _trabalhou(m, id): p.fama = maxf(4.0, float(p.fama) * 0.965)
	_limpa(m)


static func _trabalhou(m: Mundo, id: String) -> bool:
	return m.semana - int(m.vivo(id).get("pulso_s", -999)) < 60


## Quem tentou por anos, não aconteceu e não deixou marca na partida volta para casa.
static func _limpa(m: Mundo) -> void:
	var fora := m.novatos.keys().filter(func(id):
		var p: Dictionary = m.novatos[id]
		return p.get("safra", false) and m.ano() - int(p.entrada) >= 7 and float(p.fama) < 13.0 and int(p.morte) == 0 and not m.vivos.has(id) and not m.favoritos.has(id))
	if fora.is_empty(): return
	var guarda := Olheiros.guardados(m)
	for id in fora: if not guarda.has(id): m.novatos.erase(id)


# ---------------------------------------------------------------- carreira

static func adulto_inventado(m: Mundo, id: String) -> bool:
	return m.novatos.has(id) and m.novatos[id].get("ficticio", false) and int(m.novatos[id].morte) == 0 and not Mirins.menor(m, id)


## A cada trimestre, o que aconteceu com quem não está no seu set.
static func semana(m: Mundo) -> void:
	if m.semana % 13 == 5: _trimestre_a_parte(m)


static func _trimestre_a_parte(m: Mundo) -> void:
	_a_parte(m, "trimestre", func(): _trimestre(m))


static func _trimestre(m: Mundo) -> void:
	var ocupados := {}
	for f in m.filmes.values(): if f.fase in ["desenvolvimento", "pre", "filmagem", "pos", "pronto", "cartaz"]: for id in Producao.gente(f): ocupados[id] = true
	for s in m.series.values(): if s.fase != "encerrada": for x in s.papeis: ocupados[x.ator] = true
	var destaque := []
	for id in m.novatos.keys():
		var p: Dictionary = m.novatos[id]
		if id == Fundador.ID or not adulto_inventado(m, id) or m.vivo(id).get("apos", false): continue
		var antes := degrau(m.fama(id))
		if not ocupados.has(id) and m.rng.randf() < 0.2:
			var idade := m.ano() - int(p.nasc)
			var x := m.rng.randfn(0.0, 1.0) + (float(p.talento) - 67.0) / 15.0 + ((float(p.atrib.carisma) - 62.0) / 26.0 if int(p.bits) & 1 else 0.0) - maxf(0.0, idade - 48.0) * 0.02
			var folga := (100.0 - m.fama(id)) / 75.0
			var v := 0.0
			if x > 2.35: v = m.rng.randf_range(10.0, 21.0) * folga
			elif x > 1.1: v = m.rng.randf_range(2.0, 6.0) * folga
			elif x > -0.4: v = m.rng.randf_range(0.0, 1.3) * folga
			else: v = -m.rng.randf_range(0.8, 3.2)
			p.fama = clampf(float(p.fama) + v, 3.0, 96.0)
			if x > 2.35 and int(p.bits) & 1: destaque.append([v, id, "estouro", antes])
		var agora := degrau(m.fama(id))
		if agora >= 4 and agora > int(p.get("degrau", antes)): destaque.append([float(agora) * 4.0, id, "subiu", antes])
		p.degrau = maxi(agora, int(p.get("degrau", 0)))
	destaque.sort_custom(func(a, b): return a[0] > b[0])
	var ditos := {}
	for d in destaque:
		if ditos.size() >= 2: break
		if ditos.has(d[1]): continue
		ditos[d[1]] = true
		_conta(m, d[1], d[2])


## A notícia de quem estourou ou mudou de patamar. Só fala de trabalho.
static func _conta(m: Mundo, id: String, tipo: String) -> void:
	var p: Dictionary = m.novatos[id]
	var F: bool = p.sexo == "F"
	var onde: Array = ["num filme pequeno que ninguém esperava", "numa peça que lotou a temporada"] + (["numa novela de rádio"] if m.ano() < 1955 else ["numa série de TV", "num telefilme"]) + (["numa série de streaming", "num curta que rodou o mundo pela internet"] if m.ano() >= 2013 else [])
	var txt := ""
	if tipo == "estouro":
		txt = "%s, %d anos, vira assunto %s. %s" % [p.nome, m.ano() - int(p.nasc), m.sortear(onde), m.sortear(["Os telefones dos agentes não param.", "Três estúdios já pediram reunião.", "A fila de roteiros começou a crescer.", "O público quer saber de onde %s saiu." % ("ela" if F else "ele")])]
	else: txt = "%s agora é %s. %s" % [p.nome, String(DEGRAUS[degrau(m.fama(id))][1 if F else 2]).to_lower(), "O cachê acompanha." if m.rng.randf() < 0.5 else "O nome passou a vender ingresso."]
	m.noticia("elenco", txt, "", id)
	if da_casa(m, id): m.estudio.prestigio = minf(100.0, m.estudio.prestigio + 0.5)


## O trabalho publicado pode ser o papel da vida: público muito acima da média empurra um nome pequeno de uma vez.
static func publicado(m: Mundo, id: String, publico: float, alcance: float, peso: float) -> void:
	if not adulto_inventado(m, id) or peso < 0.3: return
	var p: Dictionary = m.novatos[id]
	if not m.vivo(id).has("fama_antes"): m.mexe(id).fama_antes = snappedf(m.fama(id), 0.1)
	var x := (publico - 71.0) / 20.0 + alcance * 0.12
	if x <= 0.0: return
	p.fama = clampf(float(p.fama) + minf(x, 1.3) * 11.0 * peso * (100.0 - m.fama(id)) / 85.0, 3.0, 96.0)


## Quem apareceu pequeno num filme seu.
static func da_casa(m: Mundo, id: String) -> bool:
	return m.vivo(id).has("fama_antes") and not m.vivo(id).get("filmes", []).is_empty()


# ---------------------------------------------------------------- listas da tela

static func inventados(m: Mundo, atores := true) -> Array:
	return m.novatos.keys().filter(func(id): return adulto_inventado(m, id) and not m.vivo(id).get("apos", false) and (not atores or int(m.novatos[id].bits) & 1))


## Variação de fama em seis a dezoito meses: no primeiro semestre compara com o começo do ano passado.
static func variacao(m: Mundo, id: String) -> float:
	var c: Array = m.novatos.get(id, {}).get("curva", [])
	if c.is_empty(): return 0.0
	return m.fama(id) - float(c[-2 if c.size() > 1 and m.semana % 52 < 26 else -1][1])


static func em_alta(m: Mundo, n := 6) -> Array:
	var v := inventados(m)
	v.sort_custom(func(a, b): return variacao(m, a) > variacao(m, b))
	return v.filter(func(id): return variacao(m, id) > 1.0).slice(0, n)


## Nomes pequenos que o olho da casa acha grandes. Usa a leitura do departamento, com o erro dela.
static func apostas(m: Mundo, n := 6) -> Array:
	var nota := {}
	for id in inventados(m):
		if m.fama(id) < 30.0 and m.ano() - int(m.novatos[id].nasc) <= 36: nota[id] = float(Elenco.talento_visto(m, id).v) + Elenco.atrib_visto(m, id, "carisma") * 0.4
	var v := nota.keys()
	v.sort_custom(func(a, b): return nota[a] > nota[b])
	return v.slice(0, n)


## Quem cresceu depois de passar por um filme seu, do maior salto para o menor.
static func crias(m: Mundo, n := 8) -> Array:
	var v := m.vivos.keys().filter(func(id): return da_casa(m, id) and m.novatos.has(id) and m.fama(id) > float(m.vivo(id).fama_antes) + 4.0)
	v.sort_custom(func(a, b): return m.fama(a) - m.vivo(a).fama_antes > m.fama(b) - m.vivo(b).fama_antes)
	return v.slice(0, n)


# ---------------------------------------------------------------- plano de fama

## Você só promove quem tem relação com a casa: contratado, no elenco de um filme seu ou você.
static func pode_promover(m: Mundo, id: String) -> bool:
	if id == Fundador.ID: return true
	return adulto_inventado(m, id) and (not Olheiros.da_casa(m, id).is_empty() or not m.vivo(id).get("filmes", []).is_empty() or m.filmes.values().any(func(f): return f.estudio == "jogador" and f.fase not in ["catalogo", "cancelado"] and id in Producao.gente(f)))


static func custo(m: Mundo, acao: String) -> float:
	return Olheiros.custo_imprensa(m) * float(ACOES[acao][2])


## Por que não dá agora. Vazio quando dá.
static func veto(m: Mundo, id: String, acao: String) -> String:
	var a: Array = ACOES[acao]
	if m.ano() < int(a[4]): return "Ainda não existe em %d" % m.ano()
	if m.fama(id) < float(a[3]): return "Pede fama %d" % int(a[3])
	var falta := ESPERA - (m.semana - int(m.vivo(id).get("plano_s", -99)))
	if falta > 0: return "Descanso de imagem: %s" % Mundo.semanas_txt(falta)
	if acao == "visual" and m.semana - int(m.vivo(id).get("visual_s", -99)) < 52: return "Uma vez por ano"
	if custo(m, acao) > m.estudio.caixa: return "Falta caixa"
	return ""


static func promover(m: Mundo, id: String, acao: String) -> String:
	if not pode_promover(m, id) or veto(m, id, acao) != "": return ""
	var p: Dictionary = m.novatos[id]
	var e := m.mexe(id)
	m.pagar(custo(m, acao))
	e.plano_s = m.semana
	var antes := m.fama(id)
	var folga := (100.0 - antes) / 80.0
	var car := (Elenco.atrib(m, id, "carisma") - 50.0) / 50.0
	var sorte := {"v": 0.0, "x": 0.0}
	_a_parte(m, "plano|%s|%s" % [id, acao], func():
		sorte.x = m.rng.randf()
		sorte.v = m.rng.randf())
	var ganho := 0.0
	var txt := ""
	match acao:
		"imprensa":
			ganho = 1.8 + car * 1.2 + sorte.v
			txt = "A ronda rendeu boas entrevistas."
		"visual":
			ganho = 1.2 + sorte.v
			e.visual_s = m.semana
			p.atrib.carisma = mini(98, int(p.atrib.carisma) + 2)
			txt = "O visual novo pegou. O carisma subiu dois pontos."
		"revista":
			ganho = 2.0 + antes * 0.035 + sorte.v * 1.6
			txt = "A edição esgotou em várias bancas." if sorte.x > 0.6 else "A capa foi bem recebida."
		"festa":
			ganho = 7.0 + sorte.v * 2.0 if sorte.x > 0.78 - car * 0.12 else 0.8 + sorte.v
			txt = "A foto da noite foi a dele. Saiu em todos os jornais." if ganho > 4.0 and p.sexo == "M" else ("A foto da noite foi a dela. Saiu em todos os jornais." if ganho > 4.0 else "Muita gente famosa na mesma noite. Rendeu pouco.")
		"redes":
			ganho = 9.0 + sorte.v * 4.0 if sorte.x > 0.72 - car * 0.15 else (-2.5 if sorte.x < 0.3 else 1.0)
			txt = "O vídeo passou de cem milhões de visualizações." if ganho > 4.0 else ("Virou piada por uma semana." if ganho < 0.0 else "Boa campanha, alcance comum.")
		"causa":
			ganho = 0.9 + sorte.v * 0.8
			e.oficio = clampf(float(e.get("oficio", 0)) + 2.5, -32.0, 52.0)
			txt = "Ganhou respeito fora das telas."
		"turne":
			ganho = 4.2 + car * 2.0 + sorte.v * 2.0
			txt = "Doze cidades, muito autógrafo e público novo."
	p.fama = clampf(float(p.fama) + ganho * (folga if ganho > 0.0 else 1.0), 3.0, 96.0)
	var dif := m.fama(id) - antes
	var d := degrau(m.fama(id))
	var subiu := d > degrau(antes)
	m.noticia("elenco", "%s: %s. %s" % [p.nome, String(ACOES[acao][0]).to_lower(), txt], "", id)
	return "%s Fama %s%s." % [txt, ("%+.1f" % dif).replace(".", ","), ", e agora é %s" % nome_degrau(m, id).to_lower() if subiu else ""]
