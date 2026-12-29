class_name Acervo
extends RefCounted
## O acervo do cinema: prateleiras, movimentos, sabatina e a coleção de quem joga. Só fatos da base e da partida.

const PREMIO := {"oscar_filme": "Oscar de melhor filme", "oscar_direcao": "Oscar de direção", "oscar_ator": "Oscar de ator", "oscar_atriz": "Oscar de atriz", "oscar_ator_coad": "Oscar de ator coadjuvante", "oscar_atriz_coad": "Oscar de atriz coadjuvante",
	"oscar_roteiro_orig": "Oscar de roteiro original", "oscar_roteiro_adap": "Oscar de roteiro adaptado", "oscar_fotografia": "Oscar de fotografia", "oscar_trilha": "Oscar de trilha", "oscar_internacional": "Oscar de filme internacional",
	"oscar_animacao": "Oscar de animação", "oscar_montagem": "Oscar de montagem", "oscar_efeitos": "Oscar de efeitos", "oscar_figurino": "Oscar de figurino", "oscar_arte": "Oscar de direção de arte", "cannes_palma": "Palma de Ouro em Cannes",
	"veneza_leao": "Leão de Ouro em Veneza", "berlim_urso": "Urso de Ouro em Berlim", "globo_drama": "Globo de Ouro de drama", "globo_comedia": "Globo de Ouro de comédia ou musical", "bafta_filme": "BAFTA de melhor filme", "cesar_filme": "César de melhor filme",
	"david_filme": "David di Donatello de melhor filme", "emmy_drama": "Emmy de série dramática", "emmy_ator_drama": "Emmy de ator em drama", "emmy_atriz_drama": "Emmy de atriz em drama"}
const PERGUNTAS := 10
const DESCANSO := 4

static var _gente := {}       ## nome sem acento -> linha de quem tem mais talento
static var _mov := {}         ## movimento -> linhas de F


static func comecar(m: Mundo) -> void:
	m.acervo = {"notas": {}, "quer": [], "quiz": -99, "recorde": 0, "sabatinas": 0, "acertos": 0}


# ---------------------------------------------------------------- movimentos

static func movimentos(m: Mundo) -> Array:
	return Banco.movimentos.movimentos.filter(func(x): return int(x.de) <= m.ano())


static func gente_do(x: Dictionary) -> Array:
	if _gente.is_empty():
		var quer := {}
		for v in Banco.movimentos.movimentos: for n in v.gente: quer[Banco.simples(n)] = true
		var ns := Banco.busca()
		for i in ns.size(): if quer.has(ns[i]) and (not _gente.has(ns[i]) or Banco.g_tal[i] > Banco.g_tal[_gente[ns[i]]]): _gente[ns[i]] = i
	return x.gente.map(func(n): return _gente.get(Banco.simples(n), -1)).filter(func(i): return i >= 0)


## Filmes do movimento: no país e na época dele, dirigidos por um dos nomes ou com dois deles no elenco.
static func filmes_do(m: Mundo, x: Dictionary) -> Array:
	if not _mov.has(x.id):
		var g := gente_do(x)
		var v := []
		for a in range(int(x.de), int(x.ate) + 1):
			for i in Banco.filmes_do_ano(a):
				var f: Array = Banco.F[i]
				var pais := false
				for p in String(f[7]).split(","): if p in x.iso: pais = true
				if not pais: continue
				var dir := false
				for q in f[9]: if int(q) in g: dir = true
				if not dir:
					var n := 0
					for q in f[8]: if int(q) in g: n += 1
					if n < 2 and not (x.get("elenco", false) and n > 0): continue
				if x.has("gen") and not f[6].any(func(k): return Banco.GEN[int(k)] in x.gen): continue
				v.append(i)
		v.sort_custom(func(a, b): return Banco.F[a][4] > Banco.F[b][4])
		_mov[x.id] = v
	return _mov[x.id].filter(func(i): return _saiu(m, i))


static func _saiu(m: Mundo, i: int) -> bool:
	return Rivais.estreia_real(m, i) <= m.semana


## Movimentos de que um filme real faz parte.
static func do_filme(m: Mundo, o: Dictionary) -> Array:
	if not o.has("i") or o.get("serie", false): return []
	return movimentos(m).filter(func(x): return int(x.de) <= int(o.ano) and int(x.ate) >= int(o.ano) and int(o.i) in filmes_do(m, x))


# ---------------------------------------------------------------- prateleiras

## filtro: tipo (filmes, series), de, ate, genero, pais, texto, ordem (fama, nota, ano, antigo, bil), quantos. Devolve códigos de obra.
static func prateleira(m: Mundo, o: Dictionary) -> Array:
	var ordem: String = o.get("ordem", "fama")
	var txt := String(o.get("texto", "")).strip_edges()
	var n: int = o.get("quantos", 14)
	if o.get("tipo", "filmes") == "series":
		var g := Banco.GEN.find(o.get("genero", ""))
		var v := []
		for i in Banco.S.size():
			var s: Array = Banco.S[i]
			if int(s[3]) > m.ano() or int(s[3]) < int(o.get("de", 0)) or int(s[3]) > int(o.get("ate", 9999)): continue
			if o.get("pais", "") != "" and String(s[8]).get_slice(",", 0) != o.pais: continue
			if g >= 0 and not s[7].any(func(k): return int(k) == g): continue
			if txt != "" and not s[1].containsn(txt) and not s[2].containsn(txt) and not apelidos(s[0]).containsn(txt): continue
			v.append([{"nota": s[6], "ano": s[3], "antigo": -s[3]}.get(ordem, s[5]), "Q%d" % int(s[0])])
		v.sort_custom(func(a, b): return a[0] > b[0])
		return v.slice(0, n).map(func(x): return x[1])
	var b := Dados.filtra(m, o)
	if txt != "": b = b.filter(func(x): return x[Dados.TIT].containsn(txt) or (x[Dados.OUTROS] >= 0 and (String(Banco.F[x[Dados.OUTROS]][2]).containsn(txt) or apelidos(Banco.F[x[Dados.OUTROS]][0]).containsn(txt))))
	if o.has("joias"): b = b.filter(func(x): return x[Dados.NOTA] >= 88 and x[Dados.N] < 26)
	if o.has("tombos"): b = b.filter(func(x): return x[Dados.CUSTO] > 20.0 and not x[Dados.EST] and x[Dados.BIL] < x[Dados.CUSTO] * 0.9)
	if o.has("animacao"): b = b.filter(func(x): return x[Dados.ELENCO].is_empty())
	var ks := []
	for x in b:
		var v := 0.0
		match ordem:
			"nota": v = x[Dados.NOTA] + minf(x[Dados.N], 200) / 1000.0
			"ano": v = x[Dados.ANO] + minf(x[Dados.N], 300) / 1000.0
			"antigo": v = -x[Dados.ANO] + minf(x[Dados.N], 300) / 1000.0
			"bil": v = x[Dados.BIL]
			"tombo": v = x[Dados.CUSTO] - x[Dados.BIL] * 0.5
			_: v = x[Dados.N]
		ks.append([v, x[Dados.ID]])
	ks.sort_custom(func(a, c): return a[0] > c[0])
	return ks.slice(0, n).map(func(x): return x[1])


## As estantes da entrada: [{nome, filtro}]. Giram um pouco a cada semana.
static func estantes(m: Mundo) -> Array:
	var a := m.ano()
	var h := absi(hash(m.semana / 4))
	var gs: Array = Banco.GEN.duplicate()
	var isos := ["BR", "KR", "FR", "JP", "IT", "IN", "MX", "AR", "GB", "HK", "DE", "ES", "CN", "SE", "IR", "PL", "NG", "EG"]
	var v := [{"nome": "Chegaram agora", "o": {"de": a - 1, "ordem": "ano"}}, {"nome": "Os mais lembrados de todos", "o": {}}, {"nome": "Séries que todo mundo comenta", "o": {"tipo": "series"}}]
	v.append({"nome": "Cinema brasileiro", "o": {"pais": "BR"}})
	var p1: String = isos[1 + h % (isos.size() - 1)]
	if a > 1955: v.append({"nome": "Cinema coreano" if a >= 1990 else "Cinema japonês", "o": {"pais": "KR" if a >= 1990 else "JP"}})
	v.append({"nome": "Joias pouco vistas", "o": {"joias": 1, "ordem": "nota"}})
	if p1 not in ["BR", "KR"]: v.append({"nome": "Viagem: %s" % Banco.pais(p1), "o": {"pais": p1}})
	v.append({"nome": "Noite de %s" % Banco.genero(gs[h / 7 % 12]).to_lower(), "o": {"genero": gs[h / 7 % 12]}})
	var d: int = 1920 + (h / 91 % maxi(1, (a - 1920) / 10 + 1)) * 10
	v.append({"nome": "Direto dos anos %s" % (str(d % 100) if d % 100 and d < 2000 else str(d)), "o": {"de": d, "ate": d + 9}})
	if a > 1965: v.append({"nome": "Tombos caros", "o": {"tombos": 1, "ordem": "tombo"}})
	return v


# ---------------------------------------------------------------- a coleção de quem joga

static func avaliar(m: Mundo, id: String, nota: float) -> void:
	if nota <= 0.0 or m.acervo.notas.get(id, 0.0) == nota: m.acervo.notas.erase(id)
	else:
		m.acervo.notas[id] = nota
		m.acervo.quer.erase(id)


static func querer(m: Mundo, id: String) -> void:
	if id in m.acervo.quer: m.acervo.quer.erase(id)
	else: m.acervo.quer.push_front(id)


## Prêmios reais que o filme ou a série ganhou até a data: [[nome, ano, quem]].
static func premios(m: Mundo, o: Dictionary) -> Array:
	var v := []
	for x in m.filmes[o.id].premios if m.filmes.has(o.id) else []: v.append([str(x), o.ano, ""])
	if not o.has("i"): return v
	var col := 3 if o.get("serie", false) else 2
	for k in Banco.galeria:
		for l in Banco.galeria[k]:
			if int(l[col]) != int(o.i) or int(l[0]) > m.ano() or int(l[0]) < int(o.ano): continue
			var quem: String = Banco.G[int(l[1])][1] if int(l[1]) >= 0 and k not in ["oscar_filme", "cannes_palma", "veneza_leao", "berlim_urso"] else ""
			var nome: String = PREMIO.get(k, k)
			var ja: Array = v.filter(func(x): return x[0] == nome)
			if ja.is_empty(): v.append([nome, int(l[0]), quem])
			elif quem != "" and not ja[0][2].contains(quem): ja[0][2] = quem if ja[0][2] == "" else ja[0][2] + " e " + quem
	return v


# ---------------------------------------------------------------- sabatina

static func pode_sabatina(m: Mundo) -> int:
	return maxi(0, int(m.acervo.quiz) + DESCANSO - m.semana)


## Dez perguntas sorteadas da base: [{p, ops[4], certa, obra, quem}]. A dificuldade sobe até o fim.
static func sabatina(m: Mundo, semente: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var b := Dados.base(m).filter(func(x): return x[Dados.OUTROS] >= 0 and x[Dados.N] >= 14 and x[Dados.ELENCO].size() > 2 and x[Dados.DIR].size() > 0)
	b.sort_custom(func(a, c): return a[Dados.N] > c[Dados.N])
	var v := []
	var usados := {}
	var tipos := ["ano", "direcao", "elenco", "renda", "pais", "antigo", "intruso", "nota", "direcao", "elenco"]
	for k in PERGUNTAS:
		for tentativa in 60:
			var ate := mini(b.size(), 60 + k * 90)
			var x: Array = b[r.randi() % ate]
			if usados.has(x[Dados.ID]): continue
			var q := _pergunta(m, r, tipos[k] if tentativa < 30 else ["direcao", "ano", "elenco"][tentativa % 3], x, b.slice(0, ate))
			if q.is_empty(): continue
			usados[x[Dados.ID]] = true
			v.append(q)
			break
	return v


static func _pergunta(_m: Mundo, r: RandomNumberGenerator, tipo: String, x: Array, b: Array) -> Dictionary:
	var ops := []
	var p := ""
	var certa := ""
	var tit: String = x[Dados.TIT]
	var d := {"obra": x[Dados.ID], "mostra": true}
	match tipo:
		"ano":
			p = "Em que ano saiu %s?" % tit
			certa = str(x[Dados.ANO])
			ops = [certa]
			while ops.size() < 4:
				var a := str(mini(int(b.map(func(y): return y[Dados.ANO]).max()), x[Dados.ANO] + r.randi_range(-9, 9)))
				if a not in ops: ops.append(a)
		"direcao":
			p = "Quem dirigiu %s?" % tit
			certa = Banco.G[int(x[Dados.DIR][0])][1]
			ops = [certa]
			for t in 200:
				var y: Array = b[r.randi() % b.size()]
				var n: String = Banco.G[int(y[Dados.DIR][0])][1]
				if n not in ops and not x[Dados.DIR].any(func(q): return Banco.G[int(q)][1] == n) and absi(y[Dados.ANO] - x[Dados.ANO]) < 22: ops.append(n)
				if ops.size() == 4: break
		"elenco", "intruso":
			var el: Array = x[Dados.ELENCO].slice(0, 5).map(func(q): return Banco.G[int(q)][1])
			if el.size() < 3: return {}
			var fora := []
			for t in 300:
				var y: Array = b[r.randi() % b.size()]
				if absi(y[Dados.ANO] - x[Dados.ANO]) > 12: continue
				var q: int = int(y[Dados.ELENCO][r.randi() % mini(3, y[Dados.ELENCO].size())])
				if not x[Dados.ELENCO].any(func(z): return int(z) == q) and Banco.G[q][1] not in fora and not x[Dados.DIR].any(func(z): return int(z) == q): fora.append(Banco.G[q][1])
				if fora.size() == 3: break
			if fora.size() < 3: return {}
			if tipo == "elenco":
				p = "Quem está no elenco de %s?" % tit
				certa = el[r.randi() % 2]
				ops = [certa] + fora
			else:
				p = "Quem NÃO está no elenco de %s?" % tit
				certa = fora[0]
				ops = [certa] + el.slice(0, 3)
		"pais":
			if x[Dados.PAIS] == "": return {}
			p = "De que país é %s?" % tit
			certa = Banco.pais(x[Dados.PAIS])
			ops = [certa]
			for t in 200:
				var n := Banco.pais(b[r.randi() % b.size()][Dados.PAIS]) if t < 120 else Banco.pais(["FR", "JP", "BR", "IT", "KR", "IN", "GB"][r.randi() % 7])
				if n not in ops and n != "Outro país": ops.append(n)
				if ops.size() == 4: break
			if x[Dados.PAIS] == "US" and r.randf() < 0.85: return {}
		"renda", "antigo", "nota":
			d.mostra = false
			var c := Dados.BIL if tipo == "renda" else (Dados.ANO if tipo == "antigo" else Dados.NOTA)
			var g := [x]
			for t in 300:
				var y: Array = b[r.randi() % b.size()]
				if (tipo == "renda" and y[Dados.EST]) or (tipo == "nota" and y[Dados.NOTA] <= 0.0) or g.any(func(z): return z[Dados.TIT] == y[Dados.TIT]): continue
				var longe: float = absf(y[c] - g[0][c]) if tipo != "renda" else absf(log(maxf(0.1, y[c]) / maxf(0.1, g[0][c]))) * 10.0
				if longe < 3.0: continue
				g.append(y)
				if g.size() == 4: break
			if g.size() < 4 or (tipo == "renda" and x[Dados.EST]) or (tipo == "nota" and x[Dados.NOTA] <= 0.0): return {}
			var s := g.duplicate()
			s.sort_custom(func(q, z): return q[c] > z[c] if tipo != "antigo" else q[c] < z[c])
			if s[0][c] == s[1][c]: return {}
			p = {"renda": "Qual destes rendeu mais, em dinheiro corrigido?", "antigo": "Qual destes é o mais antigo?", "nota": "Qual destes a crítica mais elogiou?"}[tipo]
			certa = s[0][Dados.TIT]
			d.obra = s[0][Dados.ID]
			d.capas = {}
			for y in g: d.capas[y[Dados.TIT]] = y[Dados.ID]
			ops = g.map(func(y): return y[Dados.TIT])
	if ops.size() < 4: return {}
	for i in range(3, 0, -1):
		var j := r.randi() % (i + 1)
		var tmp = ops[i]
		ops[i] = ops[j]
		ops[j] = tmp
	return d.merged({"p": p, "ops": ops, "certa": ops.find(certa), "tipo": tipo})


## Fecha a sabatina: gente curiosa segue o estúdio, e quem vai muito bem ganha respeito.
static func fecha_sabatina(m: Mundo, acertos: int) -> String:
	m.acervo.quiz = m.semana
	m.acervo.sabatinas += 1
	m.acervo.acertos += acertos
	m.acervo.recorde = maxi(m.acervo.recorde, acertos)
	var seg := int(m.estudio.seguidores * 0.002 * acertos) + acertos * 12
	m.estudio.seguidores += seg
	if acertos >= 9: m.estudio.prestigio = minf(100.0, m.estudio.prestigio + 0.6)
	return "%d de %d. A conversa rendeu %d admiradores novos%s." % [acertos, PERGUNTAS, seg, " e um elogio da cinemateca" if acertos >= 9 else ""]

static func apelidos(numero: int) -> String:
	return Banco.fontes_titulos.get("Q" + str(numero), [0, ""])[1]
