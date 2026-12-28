class_name Nomes
extends RefCounted
## Gerador de nomes: gente por país, sexo e época em que nasceu; personagens de qualquer era; títulos de filme por
## fórmula, gênero e lugar, com avaliação; estúdios e séries. As peças vêm da base real (nomes_gente.json) e de
## data/titulos.json. Combinação que já é de alguém de verdade é recusada.

const ESTILOS := [["tudo", "Surpreenda"], ["classico", "Clássico"], ["frase", "Frase"], ["uma", "Uma palavra"], ["nome", "Nome próprio"], ["lugar", "Lugar"], ["numero", "Número"], ["par", "Dois opostos"], ["sub", "Com subtítulo"]]
const MIUDAS := ["de", "da", "do", "das", "dos", "e", "em", "no", "na", "nos", "nas", "a", "o", "as", "os", "à", "às", "ao", "aos", "para", "por", "com", "sem", "sob", "um", "uma", "d'"]
const ROMANO := ["IT", "ES", "PT", "FR", "GB", "DE", "RO", "BR"]
const GREGO := ["GR", "CY", "TR"]
const ORIENTE := ["EG", "IQ", "SY", "LB", "JO", "IL", "IR", "MA", "TN", "LY", "SA"]
const EUROPA := ["GB", "IE", "FR", "IT", "DE", "AT", "ES", "PT", "CZ", "HU", "RO", "PL", "IS", "NO", "SE", "DK", "US", "BR", "CA", "AU", "NL", "BE", "CH", "GR"]

static var _listas := {}


static func _l(t: String) -> PackedStringArray:
	if not _listas.has(t): _listas[t] = t.split("|", false)
	return _listas[t]


static func _um(rng: RandomNumberGenerator, t: String) -> String:
	var v := _l(t)
	return v[rng.randi() % v.size()] if v.size() else ""


## Os primeiros da lista são os mais comuns e saem mais.
static func _comum(rng: RandomNumberGenerator, t: String) -> String:
	var v := _l(t)
	return v[mini(v.size() - 1, int(pow(rng.randf(), 1.45) * v.size()))]


# ---------------------------------------------------------------- gente

static func _tabela(iso: String) -> Dictionary:
	var T: Dictionary = Banco.nomes_gente
	var k := iso if T.pais.has(iso) else String(T.alias.get(iso, ""))
	if k == "":
		var lg: String = Banco.paises.get(iso, {}).get("lingua", "en")
		k = "US"
		for x in T.pais:
			if Banco.paises.get(x, {}).get("lingua", "") == lg:
				k = x
				break
		T.alias[iso] = k
	return T.pais[k]


## Nome completo de alguém inventado, no costume do país e da geração.
static func pessoa(rng: RandomNumberGenerator, iso: String, sexo: String, nasc := 1985) -> String:
	var d := _tabela(iso)
	var faixa := 0
	for c in Banco.nomes_gente.cortes: if nasc >= int(c): faixa += 1
	var n := ""
	for i in 14:
		var a := _comum(rng, d["F" if sexo == "F" else "M"][faixa])
		var b := _comum(rng, d.SF if sexo == "F" and d.has("SF") else d.S)
		if a == b: continue
		n = "%s %s" % [b, a] if d.get("antes", 0) and not a.begins_with("~") else "%s %s" % [a.trim_prefix("~"), b]
		if not Banco.tem_nome(n): return n
	return n


## Personagem de filme: a era da trama manda no nome.
static func personagem(rng: RandomNumberGenerator, iso: String, sexo: String, epoca := "atual", idade := 35, ano := 2027) -> String:
	var A: Dictionary = Banco.titulos.antigos
	match epoca:
		"antiguidade":
			var k := "romano" if iso in ROMANO else ("grego" if iso in GREGO else ("oriente" if iso in ORIENTE else ""))
			if k: return _um(rng, A["%s_%s" % [k, sexo]])
		"medieval": if iso in EUROPA: return _um(rng, A["medieval_" + sexo])
		"espaco": if rng.randf() < 0.55: return _um(rng, A["espaco_" + sexo])
		"fabula":
			var s: Dictionary = Banco.titulos.silabas
			var n := _um(rng, s["ini_" + sexo]) + _um(rng, s["fim_" + sexo])
			return n + (" " + _um(rng, s.lugar) if rng.randf() < 0.45 else "")
	var h := int(Banco.roteiros.epocas.get(epoca, {}).get("ano", 0))
	return pessoa(rng, iso, sexo, (h if h != 0 else ano) - idade)


## Os dois nomes que um filme de outra casa precisa para batizar a obra.
static func dupla(m: Mundo, iso: String) -> Array:
	var h := {"nome": pessoa(m.rng, iso, "M", m.ano() - 34), "iso": iso}
	var f := {"nome": pessoa(m.rng, iso, "F", m.ano() - 30), "iso": iso}
	return [h, f] if m.rng.randf() < 0.5 else [f, h]


## Como a pessoa é chamada na história: o prenome, que em coreano, chinês e vietnamita vem no fim.
static func chama(p: Dictionary) -> String:
	if p.has("chama"): return p.chama
	return apelido(p.get("nome", ""), p.get("iso", ""))


static func apelido(nome: String, iso: String) -> String:
	var t := nome.split(" ", false)
	if t.size() < 2: return nome
	var d := _tabela(iso) if iso else {}
	if d.get("antes", 0) and t[0] in _l(d.S): return t[1] if t.size() == 2 else t[-1]
	return t[0]


static func sobrenome(nome: String, iso: String) -> String:
	var t := nome.split(" ", false)
	if t.size() < 2: return nome
	var d := _tabela(iso) if iso else {}
	if d.get("antes", 0) and t[0] in _l(d.S): return t[0]
	return " ".join(t.slice(1))


# ---------------------------------------------------------------- títulos

static func maiusculas(t: String) -> String:
	var v := t.split(" ", false)
	for i in v.size():
		if i == 0 or v[i].to_lower() not in MIUDAS or v[i - 1].ends_with(":"): v[i] = v[i].left(1).to_upper() + v[i].substr(1)
	return " ".join(v)


static func _pool(tab: String, g: String) -> PackedStringArray:
	var d: Dictionary = Banco.titulos[tab]
	var k := tab + "|" + g
	if not _listas.has(k): _listas[k] = _l(d.get("*", "")) + _l(d.get(g, "")) + (_l(d.get(g, "")) if d.has("*") else PackedStringArray())   # o próprio do gênero sai em dobro
	return _listas[k]


static func _sai(rng: RandomNumberGenerator, tab: String, g: String) -> String:
	var v := _pool(tab, g)
	return v[rng.randi() % v.size()]


## {em}, {de} e {para} do lugar da trama. Espaço e fábula têm lugares próprios.
static func lugar(rng: RandomNumberGenerator, r: Dictionary) -> Dictionary:
	var L: Dictionary = Banco.titulos.longe
	if L.has(r.get("epoca", "")):
		var x := _um(rng, L[r.epoca])
		return {"em": "em " + x, "de": "de " + x, "para": "para " + x, "lugar": x}
	var id: String = r.get("loc", "")
	if id == "": id = Banco.locacoes[rng.randi() % Banco.locacoes.size()].id
	var f = Banco.titulos.lugares.get(id)
	if f == null:
		var n: String = Banco.locacao(id).get("nome", "Lisboa")
		return {"em": "em " + n, "de": "de " + n, "para": "para " + n, "lugar": n}
	var para: String = f[0]
	for par in [["nos ", "para os "], ["nas ", "para as "], ["no ", "para o "], ["na ", "para a "], ["em ", "para "]]:
		if para.begins_with(par[0]):
			para = par[1] + para.substr(par[0].length())
			break
	return {"em": f[0], "de": f[1], "para": para, "lugar": f[2]}


static func _concorda(adj: String, art: String) -> String:
	var plural := art.ends_with("s")
	if adj.contains(";"): return adj.get_slice(";", 1 if plural else 0)
	return adj.replace("@", "a" if art.begins_with("a") else "o") + ("s" if plural else "")


static func _de(art: String) -> String:
	return {"o": "do ", "a": "da ", "os": "dos ", "as": "das "}[art]


static func _classico(rng: RandomNumberGenerator, g: String, dados: Dictionary, moderno: float, art := "", sub := "") -> String:
	if art == "":
		var x := _sai(rng, "nome", g)
		art = x.get_slice(" ", 0)
		sub = x.substr(art.length() + 1)
	match _peso(rng, [0.5, 1.2, 1.7, 0.8, 0.4, 0.6, 0.35 + moderno * 0.5, 0.3 + moderno * 0.6]):
		0: return "%s %s" % [art, sub]
		1: return "%s %s %s" % [art, sub, _concorda(_sai(rng, "adj", g), art)]
		2: return "%s %s %s" % [art, sub, _sai(rng, "compl", g)]
		3: return "%s %s %s" % [art, _concorda(_um(rng, Banco.titulos.antes), art), sub]
		4: return "%s %s de %s" % [art, sub, dados.n]
		5: return "%s %s %s" % [art, sub, dados.de]
		6: return "%s %s" % [sub, _concorda(_sai(rng, "adj", g), art)]
	return "%s %s" % [sub, _sai(rng, "compl", g)]


static func _peso(rng: RandomNumberGenerator, ps: Array) -> int:
	var tot := 0.0
	for p in ps: tot += p
	var x := rng.randf() * tot
	for i in ps.size():
		x -= ps[i]
		if x <= 0.0: return i
	return ps.size() - 1


## Artigo mais provável de uma palavra solta escrita pelo jogador.
static func artigo(p: String) -> String:
	var w := p.to_lower()
	for g in Banco.titulos.nome:
		for x in _l(Banco.titulos.nome[g]):
			if x.substr(x.get_slice(" ", 0).length() + 1) == w: return x.get_slice(" ", 0)
	var s := w.trim_suffix("s")
	var fem: bool = (s.ends_with("a") and s not in _l(Banco.titulos.masculinas_em_a)) or s.ends_with("ade") or s.ends_with("ção") or s.ends_with("são") or s.ends_with("gem") or s in ["noite", "flor", "luz", "cor", "dor", "mãe", "ponte", "morte", "sorte", "paz", "voz", "cruz", "neve", "febre", "fome", "arte", "mulher", "irmã", "manhã", "lei", "fé"]
	return ("a" if fem else "o") + ("s" if w.ends_with("s") and w.length() > 3 and w not in ["deus", "adeus", "ônibus", "lápis", "vírus"] else "")


static func _com_palavra(rng: RandomNumberGenerator, p: String, g: String, d: Dictionary, moderno: float) -> String:
	var art := artigo(p)
	match rng.randi() % 9:
		0: return _classico(rng, g, d, moderno, art, p)
		1: return "%s e %s" % [p, _sai(rng, "par", g)]
		2:
			var x := _sai(rng, "nome", g)
			return x + " " + _de(art) + p
		3: return "%s e %s %s" % [d.n, art, p]
		4: return "Quando %s %s %s" % [art, p, _um(rng, Banco.titulos.verbo) + ("m" if art.ends_with("s") else "")]
		5: return "%s %s" % [p, d.em]
		6: return "Além " + _de(art) + p
		7: return "%s %s %s" % [art, p, _sai(rng, "compl", g)]
	return "%s %s" % [p, _sai(rng, "compl", g)]


## Título novo para um roteiro. op: estilo, palavra (tem de aparecer).
static func titulo(rng: RandomNumberGenerator, r: Dictionary, ano: int, op := {}) -> String:
	var T: Dictionary = Banco.titulos
	var g: String = r.get("genero", "drama")
	var moderno := smoothstep(1945.0, 2012.0, float(ano))
	var pp: Array = r.get("papeis", [])
	var d := lugar(rng, r)
	d.n = chama(pp[0]) if pp.size() else apelido(pessoa(rng, r.get("pais", "BR"), "F" if rng.randf() < 0.5 else "M", ano - 34), "")
	d.n2 = chama(pp[1]) if pp.size() > 1 else apelido(pessoa(rng, r.get("pais", "BR"), "M", ano - 34), "")
	d.s = sobrenome(pp[0].nome, pp[0].get("iso", "")) if pp.size() else pessoa(rng, r.get("pais", "BR"), "M", ano - 34).get_slice(" ", 1)
	if String(d.s).begins_with("de ") or String(d.s).begins_with("d'"): d.s = d.n
	d.num = _um(rng, T.num)
	d.d = str([3, 7, 9, 11, 12, 13, 17, 21, 29, 40, 88, 99, 101][rng.randi() % 13])
	var h := int(Banco.roteiros.epocas.get(r.get("epoca", "atual"), {}).get("ano", 0))
	d.ano = str(absi(h) if h != 0 else ano + (rng.randi_range(20, 90) if g == "ficcao" else -rng.randi_range(0, 30)))
	var t := ""
	if String(op.get("palavra", "")).strip_edges() != "":
		t = _com_palavra(rng, String(op.palavra).strip_edges(), g, d, moderno)
	else:
		var e: String = op.get("estilo", "tudo")
		if e == "tudo":
			var pes: float = 1.0 if g in ["drama", "romance", "historico", "musical", "comedia"] else 0.35
			var ép: float = 1.0 if g in ["acao", "aventura", "ficcao", "fantasia", "terror"] else 0.25
			e = ["classico", "frase", "uma", "nome", "lugar", "numero", "par", "sub"][_peso(rng, [lerpf(4.0, 2.4, moderno), 2.6, 0.25 + 1.1 * moderno, pes, 0.8, 0.55, 0.45, 0.0 if ano < 1977 else 0.9 * ép])]
		match e:
			"classico": t = _classico(rng, g, d, moderno)
			"frase": t = _um(rng, T.frase[g])
			"uma": t = _um(rng, T.uma[g])
			"nome": t = ["{n}", "{n} {s}", "{n} e {n2}", "Adeus, {n}", "A Lenda de {n}", "O Mundo de {n}", "Meu Nome É {n}", "{n}, {n2} e o Resto", "Só {n}"][rng.randi() % 9]
			"lugar": t = _um(rng, T.lugar)
			"numero": t = "%s %s" % [d.num, _sai(rng, "cont", g)]
			"par":
				t = _sai(rng, "par", g)
				var o := _sai(rng, "par", g)
				for i in 6: if o == t: o = _sai(rng, "par", g)
				t += " e " + o
			"sub": t = "%s: %s" % [_um(rng, T.palavra[g]), _sai(rng, "sub", g)]
	return maiusculas(t.format(d).strip_edges())


## Uma leva de títulos diferentes entre si, que ninguém usou, do mais forte ao mais fraco.
static func leva(m: Mundo, rng: RandomNumberGenerator, r: Dictionary, quantos := 12, op := {}) -> Array:
	var fora := []
	var vistos := {}
	var prim := {}
	for i in quantos * 14:
		if fora.size() >= quantos: break
		var t := titulo(rng, r, m.ano(), op)
		var c := t.get_slice(" ", 0) + t.get_slice(" ", 1)
		if vistos.has(t) or t.length() > 40 or prim.get(c, 0) > 1: continue
		vistos[t] = true
		if m.titulos.has(t) or Banco.obra_de_titulo(t) != null: continue
		prim[c] = prim.get(c, 0) + 1
		fora.append([t, avalia(m, t, r)])
	fora.sort_custom(func(a, b): return a[1].v > b[1].v)
	return fora


static var _de_genero := {}   ## palavra -> {gênero: true}
static var _uso := {}         ## palavra -> em quantos filmes reais aparece

static func _miolo(t: String) -> PackedStringArray:
	var v := PackedStringArray()
	for w in t.to_lower().replace(",", "").replace(":", "").replace("!", "").replace("?", "").replace(".", "").split(" ", false):
		if w not in MIUDAS: v.append(w)
	return v


static func _prepara() -> void:
	if not _de_genero.is_empty(): return
	var T: Dictionary = Banco.titulos
	for tab in ["uma", "nome", "adj", "compl", "palavra", "cont"]:
		for g in T[tab]:
			if g == "*": continue
			for x in _l(T[tab][g]):
				for w in _miolo(x.replace("@", "o")):
					if not _de_genero.has(w): _de_genero[w] = {}
					_de_genero[w][g] = true
	for f in Banco.F:
		for w in _miolo(f[1]): _uso[w] = _uso.get(w, 0) + 1


## Força do título, de 0 a 100, com os motivos: [[1 bom | 0 neutro | -1 ruim, texto]]. igual: filme de verdade com o mesmo nome.
static func avalia(m: Mundo, t: String, r: Dictionary) -> Dictionary:
	_prepara()
	t = t.strip_edges()
	if t == "": return {"v": 0, "motivos": [[-1, "Ainda sem título"]], "igual": ""}
	var v := 56.0
	var mot := []
	var g: String = r.get("genero", "")
	var ws := _miolo(t)
	var n := t.length()
	if n <= 13: v += 10; mot.append([1, "Curto: cabe grande no cartaz e no letreiro"])
	elif n <= 21: v += 6
	elif n > 36: v -= 14; mot.append([-1, "Longo demais para o letreiro do cinema"])
	elif n > 29: v -= 5; mot.append([-1, "Comprido: a letra encolhe no cartaz"])
	var igual := ""
	var o = Banco.obra_de_titulo(t)
	if o != null:
		var l: Array = Banco.F[o] if int(o) >= 0 else Banco.S[-1 - int(o)]
		if int(l[3]) <= m.ano():
			var peso := clampf(float(l[4] if int(o) >= 0 else l[5]) / 40.0, 0.25, 1.0) * (1.0 if m.ano() - int(l[3]) < 40 else 0.6)
			v -= 26.0 * peso
			igual = "%s (%d)" % [l[1], l[3]]
			mot.append([-1, "Já existe: %s" % igual])
	elif m.titulos.has(t) and r.get("titulo", "") != t: v -= 8; mot.append([-1, "Outro filme desta partida já usou"])
	var bate := 0
	var foge := {}
	for w in ws:
		var d: Dictionary = _de_genero.get(w, {})
		if d.has(g): bate += 1
		elif d.size() == 1: foge[d.keys()[0]] = true
	if bate: v += minf(10.0, 5.0 + bate * 3.0); mot.append([1, "Soa como %s" % Banco.genero(g).to_lower()])
	elif foge.size() and not foge.has(r.get("genero2", "")): v -= 5; mot.append([-1, "Parece %s, e o filme é %s" % [Banco.genero(foge.keys()[0]).to_lower(), Banco.genero(g).to_lower()]])
	var letras := {}
	for w in ws: letras[w.left(1)] = letras.get(w.left(1), 0) + 1
	if ws.size() > 1 and letras.values().max() > 1 and ws.size() < 5: v += 6; mot.append([1, "Boa sonoridade: as palavras se repetem no som"])
	var gasta := ""
	var uso := 0
	for w in ws: if _uso.get(w, 0) > uso: uso = _uso[w]; gasta = w
	if uso > 110 and ws.size() < 3: v -= 6; mot.append([-1, "Palavra gasta: %d filmes já usam \"%s\"" % [uso, gasta]])
	elif uso < 6 and ws.size() > 0: v += 6; mot.append([1, "Ninguém usa essas palavras: fácil de achar e de lembrar"])
	if t.ends_with("?") or t.ends_with("!"): v += 4 if g in ["comedia", "suspense", "musical", "policial"] else -4
	if ws.size() == 1: v += 5.0 * smoothstep(1960.0, 2010.0, m.ano_f()) - 2.0
	if t.contains(":"):
		v += 3 if m.ano() > 1985 and g in ["acao", "aventura", "ficcao", "fantasia", "terror"] else -6
		if m.ano() < 1977: mot.append([-1, "Subtítulo ainda não é costume nesta época"])
	v += float(absi(hash(t)) % 9) - 4.0
	return {"v": int(clampf(v, 5, 98)), "motivos": mot, "igual": igual}


# ---------------------------------------------------------------- séries e estúdios

static func serie(rng: RandomNumberGenerator, r: Dictionary, ano: int) -> String:
	if rng.randf() < 0.5: return titulo(rng, r, ano)
	var pp: Array = r.get("papeis", [])
	var d := lugar(rng, r)
	d.n = chama(pp[0]) if pp.size() else "Clara"
	d.s = sobrenome(pp[0].nome, pp[0].get("iso", "")) if pp.size() else "Bastos"
	if String(d.s).begins_with("d"): d.s = d.n
	d.p = _um(rng, Banco.titulos.palavras_estudio)
	d.d = str(rng.randi_range(2, 40))
	return maiusculas(_um(rng, Banco.titulos.series).format(d))


static func estudio(rng: RandomNumberGenerator, iso: String) -> String:
	var E: Dictionary = Banco.titulos.estudios
	var lg: String = Banco.paises.get(iso, {}).get("lingua", "en")
	for i in 20:
		var a := pessoa(rng, iso, "M", 1900)
		var b := pessoa(rng, iso, "M", 1900)
		var d := {"s": sobrenome(a, iso), "s2": sobrenome(b, iso), "p": _um(rng, Banco.titulos.palavras_estudio), "p2": _um(rng, Banco.titulos.palavras_estudio)}
		if String(d.s).left(1) != String(d.s).left(1).to_upper() or d.p == d.p2 or d.s == d.s2: continue
		var n := _um(rng, E.get(lg, E["*"])).format(d)
		if n.length() < 28 and n not in Banco.nomes.produtoras: return n
	return "Estúdio Alvorada"
