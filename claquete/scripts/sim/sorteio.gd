class_name Sorteio
extends RefCounted
## O dado da casa. Sorteia um estúdio inteiro com fundador, o rosto dele, cidade e época; e propõe roteiros completos,
## com cadeado em cada peça para sortear de novo só o que não agradou. Nada aqui mexe na semente da partida.

const PECAS := [["genero", "Gênero"], ["genero2", "Com um pé em"], ["temas", "Temas"], ["epoca", "Quando"], ["loc", "Onde"], ["tom", "Clima"], ["publico", "Classificação"], ["papeis", "Personagens"], ["enredo", "Enredo"], ["titulo", "Título"]]
const LEMAS := ["Histórias de perto", "Cinema feito à mão", "Para ver no escuro", "Filmes que ficam", "O mundo cabe numa sala", "Alguém tinha de contar", "Uma história por vez", "Onde a luz acende", "Sem final fácil",
	"Todo mundo tem um filme", "Do bairro para o mundo", "Feito para a tela grande", "Cinema com sotaque", "O próximo rolo é nosso", "Contra a pressa", "Grandes emoções, sempre", "A noite é nossa", "Vire a esquina e entre", "Risco calculado", "Imagem primeiro"]
const EDITORIAIS := ["Revelar talentos locais", "Terror de autor com orçamento curto", "Grandes aventuras para a família toda", "Dramas de gente comum", "Comédias que atravessam fronteiras", "Primeiros filmes de diretores novos", "Histórias reais que ninguém contou",
	"Ficção científica com alma", "Romances fora do roteiro", "Cinema de gênero com assinatura", "Adaptações da literatura nacional", "Musicais para cantar no ônibus", "Filmes de baixo orçamento e ideias altas", "Policiais com sujeira na unha", "Filmes que dividem a plateia"]
const AMBICOES := ["Dirigir meu primeiro longa", "Ganhar um festival antes dos cinquenta", "Pagar a dívida da família com um sucesso", "Descobrir a maior estrela da geração", "Fazer o filme que meu avô não conseguiu fazer", "Ter um prédio com o meu nome", "Provar que dá para filmar aqui", "Levar uma história da minha rua para o mundo", "Nunca mais pedir licença", "Fazer um filme por ano até o fim"]
const HISTORIAS := ["Cresci na cabine de projeção do cinema da minha tia.", "Vendi pipoca, depois ingresso, depois a ideia de um filme.", "Meu primeiro curta passou para onze pessoas. Nove eram da família.", "Larguei um emprego seguro numa quinta-feira de chuva.",
	"Aprendi montagem consertando fitas que os outros jogavam fora.", "Passei dez anos escrevendo filmes que outras pessoas assinaram.", "Uma professora me emprestou uma câmera e nunca pediu de volta.", "Fui figurante em quarenta filmes. Decorei todos os sets."]
const FORMACOES := ["Autodidata", "Escola de cinema", "Faculdade de letras", "Curso técnico de som", "Teatro de bairro", "Administração", "Belas-artes", "Jornalismo"]


static func _de(rng: RandomNumberGenerator, v: Array) -> Variant:
	return v[rng.randi() % v.size()]


static func novo_dado(semente := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	if semente: r.seed = semente
	else: r.randomize()
	return r


# ---------------------------------------------------------------- estúdio

## Quem funda: nome do país, rosto e corpo próprios, passado, ambição e pontos de experiência.
static func fundador(rng: RandomNumberGenerator, iso: String, ano: int, cidade := "") -> Dictionary:
	var d := Fundador.opcoes(iso, ano)
	var x := rng.randf()
	var sexo := "F" if x < 0.5 else "M"
	d.idade = rng.randi_range(22, 61)
	d.civil = Nomes.pessoa(rng, iso, sexo, ano - d.idade)
	d.artistico = d.civil
	d.pronomes = ("ela/dela" if sexo == "F" else "ele/dele") if rng.randf() < 0.94 else "elu/delu"
	d.cidade = Sedes.inicial(iso, cidade)
	d.moradia = d.cidade
	d.linguas = Sedes.idiomas(d.cidade)
	d.origem = _de(rng, Fundador.ORIGENS.keys())
	d.profissao = Fundador.ORIGENS[d.origem][1]
	d.contato = Fundador.ORIGENS[d.origem][3]
	d.experiencia = Fundador.sugestao(d.origem)
	d.jeito = _jeito(hash([d.civil, d.idade]))
	d.formacao = _de(rng, FORMACOES)
	d.historia = _de(rng, HISTORIAS)
	d.ambicao = _de(rng, AMBICOES)
	d.mentor = Nomes.pessoa(rng, iso, "F" if rng.randf() < 0.5 else "M", ano - d.idade - 28)
	var f := Fisico.sortear(rng, {"fem": 1.0 if sexo == "F" else 0.0, "regiao": Figurino.regiao(iso), "ano": ano})
	for k in Constituicao.MEDIDAS: f[k] = f.get(k, 0.0)
	f.oculos = _de(rng, ["", "", "", "redondo"])
	d.ficha = f
	var roupas := EditorFundador.roupas_de(ano)
	d.roupa = _de(rng, roupas)
	return d


## Um ou dois traços que não se anulam, tirados do nome: não gastam o dado e não mudam o resto do sorteio.
static func _jeito(semente: int) -> Array:
	var r := novo_dado(maxi(1, absi(semente)))
	var a: String = _de(r, Fundador.JEITOS.keys())
	var b: String = _de(r, Fundador.JEITOS.keys())
	return [a] if a == b or Fundador.JEITOS[a][1] == Fundador.JEITOS[b][2] or Fundador.JEITOS[a][2] == Fundador.JEITOS[b][1] else [a, b]


## {"onde", "criacao", "opt"}: tudo o que a ficha de partida nova precisa.
static func estudio(rng: RandomNumberGenerator, travas := {}) -> Dictionary:
	var ano: int = travas.get("ano", 2027 if rng.randf() < 0.35 else _de(rng, [1920, 1927, 1934, 1939, 1946, 1952, 1959, 1965, 1972, 1977, 1984, 1991, 1994, 1999, 2004, 2008, 2012, 2016, 2020]))
	var ks: Array = Sedes.CIDADES.filter(func(c): return Sedes.cidades().has(c))
	var cidade: String = travas.get("cidade", "la" if rng.randf() < 0.3 else ("ny" if rng.randf() < 0.3 else _de(rng, ks)))
	var iso: String = Sedes.cidades()[cidade].iso
	var d := fundador(rng, iso, ano, cidade)
	marca(rng, d)
	d.capital = _de(rng, ["proprio", "proprio", "credito", "socio"])
	var porte: String = _de(rng, ["sala", "independente", "independente", "medio", "medio", "gigante"])
	d.sala = porte == "sala"
	return {"onde": {"ano": ano, "cidade": cidade, "iso": iso, "pinos": []}, "opt": d,
		"criacao": {"estudio": Nomes.estudio(rng, iso).left(36), "porte": porte, "bastidor": travas.get("bastidor", 2), "semente": ""}}


## Cara da casa: lema, linha editorial, símbolo, cores e vinheta.
static func marca(rng: RandomNumberGenerator, d: Dictionary) -> void:
	d.lema = _de(rng, LEMAS)
	d.editorial = _de(rng, EDITORIAIS)
	d.simbolo = rng.randi() % Vinheta.SIMBOLOS.size()
	d.vinheta = rng.randi() % Vinheta.MOVIMENTOS.size()
	d.cores = _de(rng, Vinheta.PALETAS).duplicate()
	d.selo = _de(rng, Selo.MANIFESTOS.keys())
	var g := Logotipo.sortear(novo_dado(maxi(1, absi(hash([d.lema, d.editorial, d.simbolo, d.vinheta, d.cores, d.selo])))))   # dado à parte: o resto do sorteio não muda
	d.cores = g.cores
	d.logo = g.logo


# ---------------------------------------------------------------- roteiro proposto

## Escreve uma proposta com outra semente e devolve a partida exatamente como estava.
static func _a_parte(m: Mundo, fn: Callable) -> Dictionary:
	var estado := m.rng.state
	var n := m.contador
	var usados := m.titulos.duplicate()
	m.rng.randomize()
	var r: Dictionary = fn.call()
	m.rng.state = estado
	m.contador = n
	m.titulos = usados
	return r


## Proposta nova. antes: a proposta na mesa; travas: peças que não mudam.
static func ideia(m: Mundo, antes := {}, travas := []) -> Dictionary:
	return _a_parte(m, func():
		var o := {"autor": "", "origem": "original", "base": 50.0}
		if antes:
			for k in ["genero", "genero2", "temas", "epoca", "loc", "tom", "publico"]:
				if k in travas: o[k] = antes[k] if k != "temas" else antes[k].duplicate()
			if "papeis" in travas or "enredo" in travas: o.sexo = antes.papeis[0].sexo
			if "titulo" in travas: o.titulo = antes.titulo
			# Enredo e gente pertencem ao gênero e à época: presos juntos, para a história não virar outra pela metade.
			if "enredo" in travas or "papeis" in travas:
				o.genero = antes.genero
				o.epoca = antes.epoca
			if "enredo" in travas: o.loc = antes.loc
		var r := Roteiro.criar(m, o)
		if antes:
			if "papeis" in travas: _troca_gente(r, antes.papeis)
			if "enredo" in travas:
				var gente: Array = r.papeis
				for k in ["premissa", "sinopse", "gancho", "cenas"]: r[k] = antes[k].duplicate(true) if antes[k] is Array else antes[k]
				r.papeis = antes.papeis.duplicate(true)
				_troca_gente(r, gente)
				r.dur = antes.dur
		Mirins.regular(m, r)
		return r)


## Põe outras pessoas no lugar das atuais e corrige os nomes na sinopse e nas cenas.
static func _troca_gente(r: Dictionary, novos: Array) -> void:
	var de: Array = r.papeis.map(func(p): return Nomes.chama(p))
	r.papeis = novos.duplicate(true)
	for i in mini(de.size(), novos.size()): _nome_no_texto(r, de[i], "\u0001%d\u0002" % i)
	for i in mini(de.size(), novos.size()): _nome_no_texto(r, "\u0001%d\u0002" % i, Nomes.chama(novos[i]))


static func _nome_no_texto(r: Dictionary, de: String, para: String) -> void:
	for k in r.sinopse.size(): r.sinopse[k] = String(r.sinopse[k]).replace(de, para)
	for c in r.cenas: c.texto = String(c.texto).replace(de, para)


## Peças que contam a história: trocar gênero, época ou lugar pede outro enredo e outra gente.
const RAIZ := ["genero", "epoca", "loc"]


## O que mais fica preso quando se prende k. Prender o enredo segura o gênero, a época e o lugar em que ele acontece.
static func arrasta(k: String) -> Array:
	return {"enredo": ["genero", "epoca", "loc"], "papeis": ["genero", "epoca"]}.get(k, [])


## Tudo o que está preso, contando o que veio junto.
static func presas(travas: Array) -> Array:
	var v := travas.duplicate()
	for k in travas:
		for x in arrasta(k): if x not in v: v.append(x)
	return v


## Sorteia de novo uma peça só; o resto fica. Sempre sai uma peça diferente da que estava.
static func peca(m: Mundo, r: Dictionary, k: String, travas := []) -> Dictionary:
	var rng := novo_dado()
	match k:
		"titulo":
			for i in 8:
				var t := Nomes.titulo(rng, r, m.ano())
				if t == r.titulo: continue
				r.titulo = t
				break
			return r
		"tom":
			var faixa := clampi(int(r.tom / 20.0), 0, 4)
			return define(m, r, k, 20.0 * ((faixa + rng.randi_range(1, 4)) % 5) + 10.0, travas)
		"papeis", "enredo":
			var novo := {}
			for i in 6:
				novo = ideia(m, r, PECAS.map(func(x): return x[0]).filter(func(x): return x != k))
				if k == "papeis" or novo.gancho != r.gancho: break
			return novo
	var ops := valores(m, r, k).map(func(x): return x[0]).filter(func(x): return str(x) != str(r[k]))
	if k == "temas":
		ops = Banco.roteiros.temas.keys().filter(func(t): return Roteiro.afinidade(t, r.genero) >= 0)
		var a: String = _de(rng, ops)
		var b: String = _de(rng, ops)
		return define(m, r, k, [a] if a == b or rng.randf() < 0.3 else [a, b], travas)
	return define(m, r, k, _de(rng, ops), travas) if ops else r


## O que dá para escolher em cada peça: [[valor, nome], ...]. Vazio nas que se escrevem ou só se sorteiam.
static func valores(m: Mundo, r: Dictionary, k: String) -> Array:
	match k:
		"genero": return Banco.GEN.map(func(g): return [g, Banco.genero(g)])
		"genero2": return [["", "Nenhum"]] + Banco.GEN.filter(func(g): return g != r.genero).map(func(g): return [g, Banco.genero(g)])
		"temas": return Banco.roteiros.temas.keys().map(func(t): return [t, Banco.roteiros.temas[t].nome])
		"epoca": return Banco.roteiros.epocas.keys().filter(func(e): return not (int(Banco.roteiros.epocas[e].ano) != 0 and int(Banco.roteiros.epocas[e].ano) > m.ano() - 8 or (e == "espaco" and m.ano() < 1902))).map(func(e): return [e, Banco.roteiros.epocas[e].nome])
		"loc":
			var v: Array = Banco.locacoes.map(func(l): return [l.id, l.nome])
			v.sort_custom(func(a, b): return Banco.simples(a[1]) < Banco.simples(b[1]))
			return v
		"tom": return [[10.0, "Sombrio"], [30.0, "Sério"], [50.0, "Equilibrado"], [70.0, "Leve"], [90.0, "Solar"]]
		"publico": return Banco.roteiros.publicos.keys().map(func(p): return [p, Banco.roteiros.publicos[p].nome])
	return []


## Põe na proposta o valor escolhido à mão. Clima e classificação só mudam o tratamento; as outras peças reescrevem a
## história em volta, sem tocar no que está preso.
static func define(m: Mundo, r: Dictionary, k: String, valor: Variant, travas := []) -> Dictionary:
	var n := r.duplicate(true)
	n[k] = valor
	if k == "genero" and n.genero2 == valor: n.genero2 = ""
	if k in ["tom", "publico"]:
		Mirins.regular(m, n)
		return n
	var fica := ["genero", "genero2", "temas", "epoca", "loc", "tom", "publico"]
	if k not in RAIZ: fica.append("papeis")
	if "titulo" in travas or k not in RAIZ: fica.append("titulo")
	return ideia(m, n, fica)


static func nome_novo(m: Mundo, r: Dictionary, i: int, rng: RandomNumberGenerator = null) -> void:
	var p: Dictionary = r.papeis[i]
	var dado := rng if rng else novo_dado()
	for k in 12:
		var n := Nomes.personagem(dado, p.get("iso", r.pais), p.sexo, r.epoca, (int(p.idade_min) + int(p.idade_max)) / 2, m.ano())
		var c := Nomes.apelido(n, p.get("iso", ""))
		if r.papeis.any(func(q): return Nomes.chama(q) == c): continue
		m.batizar(r, i, n)
		return


static func nomes_novos(m: Mundo, r: Dictionary) -> void:
	var dado := novo_dado()
	for i in r.papeis.size(): nome_novo(m, r, i, dado)
