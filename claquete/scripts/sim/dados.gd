class_name Dados
extends RefCounted
## Estatísticas do cinema inteiro até a data da partida: rankings, história por década e caminhos entre pessoas.
## BIL e CUSTO saem em unidades do índice. NOMINAL usa US$ milhões da estreia, ING usa milhões de ingressos.

enum {ID, TIT, ANO, G1, G2, PAIS, BIL, EST, NOTA, CUSTO, DUR, N, ELENCO, DIR, OUTROS, CASA, MEU, NOMINAL, ING, FONTE, ING_EST}
const QUEM := {"filmes": "Filmes", "ator": "Elenco", "direcao": "Direção", "roteiro": "Roteiro", "musica": "Música", "fotografia": "Fotografia", "montagem": "Montagem", "casas": "Produtoras", "paises": "Países", "generos": "Gêneros"}
const FONTES := {"": "Todas as origens", "arquivo": "Documentada", "estimada": "Estimada", "partida": "Simulada"}
const POR := {"bil": "Renda corrigida", "nominal": "Renda nominal", "ing": "Ingressos", "nota": "Nota da crítica", "retorno": "Retorno por dólar gasto", "custo": "Custo", "dur": "Duração", "tombo": "Perda estimada", "n": "Número de filmes", "media": "Nota média", "bons": "Filmes elogiados", "premios": "Prêmios", "porfilme": "Bilheteria por filme"}
const DE_FILME := ["bil", "nominal", "ing", "nota", "retorno", "tombo", "custo", "dur"]
const DE_GENTE := ["bil", "nominal", "ing", "n", "media", "bons", "porfilme", "premios"]
const CAMPO := {"roteiro": 10, "musica": 11, "fotografia": 12, "montagem": 13}

static var _chave := ""
static var _base := []
static var _hist := {}
static var _teia := {}      ## última origem calculada: {"de", "passo", "pai", "por"}


## Uma linha por filme já lançado na data da partida, real, inventado ou da casa.
static func base(m: Mundo) -> Array:
	var ch := "%d|%d|%d|%d" % [m.get_instance_id(), m.semana, m.lancados().size(), m.alterados.size()]
	if ch == _chave: return _base
	_chave = ch
	_hist = {}
	_teia = {}
	_base = []
	var hoje := m.ano()
	var precos := {}
	for i in Banco.F.size():
		var f: Array = Banco.F[i]
		var a := int(f[3])
		if a > mini(hoje, Rivais.ULTIMO_REAL): continue
		var id := "Q%d" % int(f[0])
		if a >= hoje - 1 or m.alterados.has(id):
			var o := Rivais.real(m, i)
			if o.semana_abs > m.semana: continue
			var linha := _da_obra(o, false)
			linha[OUTROS] = i
			linha[CASA] = f[18]
			linha[BIL] = Banco.corrige(o.bil, a)
			if not m.alterados.has(id): linha[DIR] = f[9]
			_base.append(linha)
			continue
		if not precos.has(a): precos[a] = Bilheteria.preco_ingresso(a)
		_base.append([id, f[1], a, int(f[6][0]) if f[6] else 3, int(f[6][1]) if f[6].size() > 1 else -1, String(f[7]).get_slice(",", 0), Banco.corrige(absf(f[14]), a), f[14] < 0.0, float(f[5]), float(f[15]) / Banco.indice(a), int(f[16]), int(f[4]), f[8], f[9], i, f[18], false, absf(f[14]), absf(f[14]) / precos[a], "estimada" if f[14] < 0 else "arquivo", true])
	for a in m.gerados:
		for o in m.gerados[a]: if o.semana_abs <= m.semana: _base.append(_da_obra(o, false))
	for f in m.lancados():
		var o := m.obra(f.id)
		o.ingressos = f.ingressos
		_base.append(_da_obra(o, true))
	return _base


static func _da_obra(o: Dictionary, meu: bool) -> Array:
	var ix := Banco.indice(o.ano)
	var el := []
	for p in o.elenco:
		if p == "": continue
		var chave: Variant = chave_de(p)
		if chave not in el: el.append(chave)
	var origem := "partida"
	if o.real and not o.get("alternativa", false): origem = "estimada" if o.est else "arquivo"
	var estimado := not o.has("ingressos") or o.has("ingressos_parciais")
	var ingressos: float = o.bil / Bilheteria.preco_ingresso(o.ano) if estimado else o.ingressos
	return [o.id, o.titulo, int(o.ano), Banco.GEN.find(o.genero), Banco.GEN.find(o.get("genero2", "")), o.pais, o.bil / ix, o.get("est", false), float(o.critica), float(o.get("custo", 0.0)) / ix, int(o.get("dur", 0)), int(o.get("n", 10)), el, [chave_de(o.diretor)] if o.diretor != "" else [], -1, [o.estudio], meu, o.bil, ingressos, origem, estimado]


## Gente real vira a linha da base; gente inventada fica com o próprio código.
static func chave_de(id: String) -> Variant:
	var i := Banco.linha(id)
	return i if i >= 0 else id


static func id_da(k: Variant) -> String:
	return k if k is String else Banco.id_de(int(k))


static func _casa(k: Variant) -> String:
	return k if k is String else Banco.nomes.produtoras[int(k)]


## Filtro por ano de estreia, gênero, país e origem da receita.
static func filtra(m: Mundo, o: Dictionary) -> Array:
	var de: int = o.get("de", 0)
	var ate: int = o.get("ate", 9999)
	var g := Banco.GEN.find(o.get("genero", ""))
	var p: String = o.get("pais", "")
	var fonte: String = o.get("fonte", "")
	if de == 0 and ate == 9999 and g < 0 and p == "" and fonte == "": return base(m)
	return base(m).filter(func(x): return x[ANO] >= de and x[ANO] <= ate and (g < 0 or x[G1] == g or x[G2] == g) and (p == "" or x[PAIS] == p) and (fonte == "" or fonte == x[FONTE]))


## Uma única regra de atribuição na tabela e na abertura da amostra.
static func _creditos(m: Mundo, x: Array, quem: String) -> Array:
	match quem:
		"filmes": return [x[ID]]
		"ator": return x[ELENCO]
		"direcao": return x[DIR]
		"casas": return x[CASA].map(_casa)
		"paises": return [x[PAIS]] if x[PAIS] != "" else []
		"generos": return [x[G1]]
	if x[OUTROS] >= 0: return Banco.F[x[OUTROS]][CAMPO[quem]]
	if x[MEU]:
		var f: Dictionary = m.filmes[x[ID]]
		var id: String = f.autor if quem == "roteiro" else f.equipe.get(quem, {}).get("id", "")
		if id != "" and m.pessoa(id): return [chave_de(id)]
	return []


static func _por_pessoa(quem: String) -> bool:
	return quem in ["ator", "direcao", "roteiro", "musica", "fotografia", "montagem"]


static func _obras(m: Mundo, quem: String, o: Dictionary) -> Array:
	var filtro := o.duplicate()
	if _por_pessoa(quem): filtro.erase("pais")
	return filtra(m, filtro)


## Ranking pronto para a tela: [{id, nome, v, sub, est, n}], do primeiro ao último.
static func ranking(m: Mundo, quem: String, por: String, o := {}, quantos := 50) -> Array:
	var r := []
	if quem == "filmes":
		for x in filtra(m, o):
			var v := 0.0
			match por:
				"bil": v = x[BIL]
				"nominal": v = x[NOMINAL]
				"ing": v = x[ING]
				"nota": v = x[NOTA] if x[NOTA] > 0 and x[N] >= 12 else 0.0
				"custo": v = x[CUSTO]
				"retorno": v = x[NOMINAL] / (x[CUSTO] * Banco.indice(x[ANO])) if x[CUSTO] > 0.05 and not x[EST] else 0.0
				"tombo": v = x[CUSTO] - x[BIL] * 0.5 if x[CUSTO] > 0.0 and not x[EST] else 0.0
				"dur": v = x[DUR]
			if v > 0.0: r.append([v, x])
		r.sort_custom(func(a, b): return a[1][N] > b[1][N] if a[0] == b[0] else a[0] > b[0])
		return r.slice(0, quantos).map(func(q): return {"id": q[1][ID], "nome": q[1][TIT], "v": q[0], "sub": "%d, %s" % [q[1][ANO], Banco.genero(Banco.GEN[q[1][G1]]).to_lower()], "est": q[1][ING_EST] if por == "ing" else q[1][EST] and por in ["bil", "nominal"], "meu": q[1][MEU], "pais": q[1][PAIS]})
	var gente := _por_pessoa(quem)
	var pais_dela: String = o.get("pais", "") if gente else ""
	var s := {}   # bilheteria, filmes, soma das notas, filmes com nota, elogiados, renda nominal, ingressos
	for x in _obras(m, quem, o):
		for k in _creditos(m, x, quem):
			if k is String and k.is_empty(): continue
			if k is float: k = int(k)
			var q: Array = s.get(k, [])
			if q.is_empty():
				q = [0.0, 0, 0.0, 0, 0, 0.0, 0.0, false]
				s[k] = q
			q[0] += x[BIL]
			q[1] += 1
			q[5] += x[NOMINAL]
			q[6] += x[ING]
			if (x[ING_EST] if por == "ing" else x[EST] and por in ["bil", "porfilme", "nominal"]): q[7] = true
			if x[NOTA] > 0.0:
				q[2] += x[NOTA]
				q[3] += 1
				if x[NOTA] >= 75.0: q[4] += 1
	var minimo := 5 if o.get("de", 0) == 0 and o.get("genero", "") == "" else 3
	for k in s:
		if pais_dela != "" and (k is String and m.pessoa(k).get("pais", "") != pais_dela or k is int and Banco.G[k][7] != pais_dela): continue
		var q: Array = s[k]
		var v := 0.0
		match por:
			"bil": v = q[0]
			"nominal": v = q[5]
			"ing": v = q[6]
			"n": v = q[1]
			"media": v = q[2] / q[3] if q[3] >= minimo and (q[3] * 2 >= q[1] or quem in ["paises", "generos"]) else 0.0
			"bons": v = q[4]
			"porfilme": v = q[0] / q[1] if q[1] >= minimo else 0.0
			"premios": v = _premios(m, k, o) if gente else 0.0
		if v > 0.0: r.append([v, k, q])
	r.sort_custom(func(a, b): return a[2][0] > b[2][0] if a[0] == b[0] else a[0] > b[0])
	return r.slice(0, quantos).map(func(q): return _linha(m, quem, q))


static func _linha(m: Mundo, quem: String, q: Array) -> Dictionary:
	var id: String
	var nome: String
	match quem:
		"casas": id = _casa(q[1]); nome = id
		"paises": id = q[1]; nome = Banco.pais(q[1])
		"generos": id = Banco.GEN[q[1]]; nome = Banco.genero(id)
		_: id = id_da(q[1]); nome = m.pessoa(id).get("nome", "")
	return {"id": id, "nome": nome, "v": q[0], "sub": "%s %s" % [milhar(q[2][1]), "filme" if q[2][1] == 1 else "filmes"], "est": q[2][7], "meu": quem == "casas" and nome == m.estudio.nome, "pais": m.pessoa(id).get("pais", "") if quem not in ["casas", "paises", "generos"] else ""}


static func milhar(n: int) -> String:
	return "%d.%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)


static func _premios(m: Mundo, k: Variant, o: Dictionary) -> float:
	var de: int = o.get("de", 0)
	var ate: int = mini(o.get("ate", 9999), m.ano())
	var n := 0
	if k is int:
		for x in Banco.G[k][17]:
			if (int(x[1]) >= de and int(x[1]) <= ate) if int(x[1]) > 0 else (de == 0 and m.ano() >= 2020): n += 1
	for x in m.vivo(id_da(k)).get("premios", []) if m.vivos.has(id_da(k)) else []: if int(x[1]) >= de and int(x[1]) <= ate: n += 1
	return n


# ---------------------------------------------------------------- a história em números

## década -> {n, gen[12], paises{iso: n}, dur, nota, custo, bil}, com médias prontas.
static func historia(m: Mundo) -> Dictionary:
	base(m)
	if _hist: return _hist
	for x in _base:
		var d: int = x[ANO] / 10 * 10
		if d < 1910: continue
		if not _hist.has(d):
			var z := []
			z.resize(12)
			z.fill(0)
			_hist[d] = {"n": 0, "gen": z, "paises": {}, "_d": [0.0, 0], "_c": [0.0, 0], "_n": [0.0, 0], "bil": 0.0}
		var h: Dictionary = _hist[d]
		h.n += 1
		h.gen[x[G1]] += 1
		h.bil += x[BIL]
		if x[PAIS] != "": h.paises[x[PAIS]] = h.paises.get(x[PAIS], 0) + 1
		if x[DUR] > 39 and x[DUR] < 400: h._d[0] += x[DUR]; h._d[1] += 1
		if x[CUSTO] > 0.0: h._c[0] += x[CUSTO]; h._c[1] += 1
		if x[NOTA] > 0.0: h._n[0] += x[NOTA]; h._n[1] += 1
	for d in _hist:
		var h: Dictionary = _hist[d]
		h.dur = h._d[0] / maxi(1, h._d[1])
		h.custo = h._c[0] / maxi(1, h._c[1])
		h.nota = h._n[0] / maxi(1, h._n[1])
	return _hist


# ---------------------------------------------------------------- caminhos entre pessoas

## Quem está a quantos filmes de distância de alguém. Guarda a busca para achar o caminho até qualquer outra pessoa.
static func teia(m: Mundo, de: String) -> Dictionary:
	base(m)
	if _teia.get("de", "") == de: return _teia
	var ini: Variant = chave_de(de)
	# filmes que a base de gente não indexa: os da casa e os inventados depois de 2026
	var extra := {}
	for x in _base:
		if x[OUTROS] >= 0 and not m.alterados.has(x[ID]): continue
		for k in x[ELENCO] + x[DIR]:
			if not extra.has(k): extra[k] = []
			extra[k].append(x)
	var valido := {}
	for x in _base: if x[OUTROS] >= 0 and not m.alterados.has(x[ID]): valido[x[OUTROS]] = x
	var pai := {ini: null}
	var por := {}
	var usado := {}
	var passos := []
	var fila := [ini]
	while fila.size() and passos.size() < 12:
		var nova := []
		for k in fila:
			var fs: Array = extra.get(k, []).duplicate()
			if k is int and Banco._obras[k] != null:
				for o in Banco._obras[k]: if (int(o[1]) & 3) and valido.has(int(o[0])): fs.append(valido[int(o[0])])
			for x in fs:
				if usado.has(x[ID]): continue
				usado[x[ID]] = true
				for q in x[ELENCO] + x[DIR]:
					if q is float: q = int(q)
					if pai.has(q): continue
					pai[q] = k
					por[q] = x[ID]
					nova.append(q)
		if nova: passos.append(nova.size())
		fila = nova
	_teia = {"de": de, "passos": passos, "pai": pai, "por": por}
	return _teia


## Caminho mais curto: [{quem}, {filme}, {quem}...] como códigos; vazio quando não há ligação.
static func caminho(m: Mundo, a: String, b: String) -> Array:
	var t := teia(m, a)
	var k: Variant = chave_de(b)
	if not t.pai.has(k): return []
	var v := [b]
	while t.pai[k] != null:
		v.push_front(t.por[k])
		k = t.pai[k]
		v.push_front(id_da(k))
	return v


# ---------------------------------------------------------------- buscas

static func achar_filme(m: Mundo, txt: String, n := 8) -> Array:
	txt = txt.strip_edges()
	if txt.length() < 2: return []
	var r := base(m).filter(func(x): return x[TIT].containsn(txt) or (x[OUTROS] >= 0 and String(Banco.F[x[OUTROS]][2]).containsn(txt)))
	r.sort_custom(func(a, b): return a[N] + (1000 if a[MEU] else 0) + (500 if a[TIT].to_lower() == txt.to_lower() else 0) > b[N] + (1000 if b[MEU] else 0) + (500 if b[TIT].to_lower() == txt.to_lower() else 0))
	return r.slice(0, n).map(func(x): return x[ID])


# ---------------------------------------------------------------- os filmes da casa

## Conta de cada filme lançado: custo, receita, lucro, nota e bilheteria, do mais novo ao mais antigo.
static func da_casa(m: Mundo) -> Array:
	var v := []
	for f in m.lancados():
		v.append({"id": f.id, "f": f, "titulo": f.titulo, "ano": m.ano0 + int(f.lancado) / 52, "s": int(f.lancado), "custo": f.gasto, "receita": f.receita, "lucro": f.receita - f.gasto, "nota": f.critica, "publico": f.publico_nota, "bil": f.bilheteria, "genero": f.genero, "premios": f.premios.size()})
	v.sort_custom(func(a, b): return a.s > b.s)
	return v


## Quem mais trabalhou com o estúdio: [{id, n, lucro, nota}].
static func parceiros_da_casa(m: Mundo) -> Array:
	var d := {}
	for x in da_casa(m):
		for cg in Producao.cargos(x.f):
			var q := Producao.quem(x.f, cg)
			if q == "": continue
			if not d.has(q): d[q] = {"id": q, "n": 0, "lucro": 0.0, "nota": 0.0}
			d[q].n += 1
			d[q].lucro += x.lucro
			d[q].nota += x.nota
	var v := d.values()
	for x in v: x.nota /= x.n
	v.sort_custom(func(a, b): return a.n * 1000.0 + a.nota > b.n * 1000.0 + b.nota)
	return v


## Fotografia anterior ao débito. Conserva a data e o caixa da empresa certa,
## mesmo quando o titular abre outra produtora anos depois.
static func expansao(m: Mundo, setor: String, custo: float) -> void:
	if custo <= 0.0: return
	var origem := []
	for f in m.lancados():
		if f.get("marca", {}).get("nome", m.estudio.nome) != m.estudio.nome: continue
		var repasse := 0.0
		for x in f.get("extrato_salas", []):
			if x.semana > m.semana - 13 and x.semana <= m.semana: repasse += x.caixa
		if repasse > 0.0: origem.append({"id": f.id, "valor": repasse})
	origem.sort_custom(func(a, b): return a.valor > b.valor)
	m.mercado_vivo.get_or_add("expansoes", []).push_front({"s": m.semana, "empresa": m.estudio.nome,
		"setor": setor, "valor": custo, "caixa": m.estudio.caixa, "repasses": origem})


## Devolve apenas as obras que entram no indicador. Uma nota ausente não é zero.
static func componentes(m: Mundo, quem: String, por: String, id: String, o: Dictionary) -> Array:
	var v := []
	var alvo: Variant = id
	if _por_pessoa(quem): alvo = chave_de(id)
	elif quem == "generos": alvo = Banco.GEN.find(id)
	for x in _obras(m, quem, o):
		if por == "bons" and x[NOTA] < 75.0 or por == "media" and x[NOTA] <= 0: continue
		if quem == "filmes":
			if x[ID] == id: return [x]
			continue
		for k in _creditos(m, x, quem):
			if k is float: k = int(k)
			if typeof(k) == typeof(alvo) and k == alvo:
				v.append(x)
				break
	v.sort_custom(func(a, b): return a[BIL] > b[BIL])
	return v


static func trofeus(m: Mundo, id: String, o: Dictionary) -> Array:
	return Elenco.premios_ate(m, id).filter(func(x):
		return (x[1] >= o.get("de", 0) and x[1] <= o.get("ate", m.ano())))


static func definicao(m: Mundo, por: String, o: Dictionary) -> String:
	var minimo := 5 if o.get("de", 0) == 0 and o.get("genero", "") == "" else 3
	match por:
		"bil": return "Renda bruta em dólares de %d pelo índice de ingressos. O ajuste reduz o peso das reestreias anteriores a 1972." % m.ano()
		"nominal": return "Renda bruta em dólares do ano de estreia. A soma nominal não corrige as diferenças de preços entre épocas."
		"ing": return "Entradas nas sessões simuladas. Sem contagem, estimamos pela renda nominal dividida pelo preço médio do ano."
		"n": return "Títulos lançados com este crédito. Uma coprodução conta uma vez para cada produtora."
		"nota": return "Nota da crítica de 0 a 100, a partir de 12 avaliações. Empates favorecem a maior amostra."
		"retorno": return "Renda bruta nominal dividida pelo custo informado da produção. Exclui rendas estimadas e custos muito baixos."
		"tombo": return "Custo menos metade da renda corrigida em dólares de %d. A parte do estúdio é uma hipótese." % m.ano()
		"custo": return "Custo de produção em dólares de %d. Só entram obras com orçamento registrado." % m.ano()
		"dur": return "Duração da cópia em horas e minutos, quando informada."
		"media": return "Média de pelo menos %d notas. Para pessoas e produtoras, exigimos nota em pelo menos metade dos títulos." % minimo
		"porfilme": return "Renda corrigida em dólares de %d dividida pelos filmes do recorte, a partir de %d títulos." % [m.ano(), minimo]
		"bons": return "Títulos que chegaram a 75 de 100 na crítica."
		"premios": return "Prêmios e homenagens de carreira no período. O filtro de obra seleciona as pessoas, não limita os troféus."
	return ""


## Cada linha do CSV conserva a unidade original e a data do corte.
static func exportar(m: Mundo, v: Array, destino: String) -> int:
	var arq := FileAccess.open(destino, FileAccess.WRITE)
	if arq == null: return FileAccess.get_open_error()
	arq.store_csv_line(["Até", "ID", "Obra", "Ano", "País", "Gênero", "Origem da renda", "Renda nominal (USD)",
		"Renda corrigida (USD de %d)" % m.ano(), "Ingressos", "Origem do público", "Custo corrigido (USD de %d)" % m.ano(),
		"Crítica (0 a 100)", "Duração (min)"], ";")
	for x in v:
		arq.store_csv_line([m.data_curta(m.semana), x[ID], Licencas._texto(x[TIT]), str(x[ANO]), x[PAIS],
			Banco.genero(Banco.GEN[x[G1]]), FONTES[x[FONTE]], str(roundi(x[NOMINAL] * 1e6)),
			str(roundi(x[BIL] * m.indice() * 1e6)), str(roundi(x[ING] * 1e6)), "Estimado" if x[ING_EST] else "Simulado",
			str(roundi(x[CUSTO] * m.indice() * 1e6)) if x[CUSTO] else "", str(x[NOTA]) if x[NOTA] else "",
			str(x[DUR]) if x[DUR] else ""], ";")
	arq.flush()
	return arq.get_error()
