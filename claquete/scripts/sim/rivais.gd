class_name Rivais
extends RefCounted
## O resto do mercado. Até 2026 são os filmes reais, estreando no ano em que existiram. De 2027 em diante o jogo
## inventa a temporada com os estúdios e as pessoas que estão na ativa. "Obra" é o formato comum aos dois e aos do jogador.

const ULTIMO_REAL := 2026
static var _calend := {}   ## ano -> [linhas de F em destaque naquele ano]


## Semana de estreia estável para cada filme real (a base só tem o ano).
static func semana_de(i: int) -> int:
	var f: Array = Banco.F[i]
	var h := absi(hash("s%d" % int(f[0])))
	var r := (h % 1000) / 1000.0
	var forte := absf(f[14]) / Banco.indice(f[3])
	var g: String = Banco.GEN[int(f[6][0])] if not f[6].is_empty() else "drama"
	if g == "terror" and r < 0.45: return 38 + h / 1000 % 6
	if forte > 220.0: return (17 + h / 1000 % 15) if r < 0.6 else (45 + h / 1000 % 6 if r < 0.9 else 8 + h / 1000 % 8)
	if int(f[5]) >= 86 and g in ["drama", "historico", "romance"]: return 38 + h / 1000 % 13
	return h / 1000 % 51


static func genero_de(i: int) -> String:
	var g: Array = Banco.F[i][6]
	return Banco.GEN[int(g[0])] if not g.is_empty() else "drama"


static func retencao(genero: String, nota: float, ano: int) -> float:
	var r := clampf(float(Banco.generos[genero].pernas) + ((nota if nota > 0 else 60.0) - 58.0) / 140.0, 0.3, 0.86)
	return r if ano >= 1975 else lerpf(r, 0.88, 0.45)


## Filme real no formato de obra, já com as mudanças que a partida provocou.
static func real(m: Mundo, i: int) -> Dictionary:
	var f: Array = Banco.F[i]
	var id := "Q%d" % int(f[0])
	if m._obras.has(id): return m._obras[id]
	var alt: Dictionary = m.alterados.get(id, {})
	var el := []
	for p in f[8]:
		var q := Banco.id_de(int(p))
		if not alt.get("perdeu", []).has(q): el.append(q)
	var dirs := []
	for p in f[9]: dirs.append(Banco.id_de(int(p)))
	var gen := genero_de(i)
	var sem := semana_de(i)
	var est := []
	for e in f[18]: est.append(Banco.nomes.produtoras[int(e)])
	var d := {"id": id, "i": i, "real": true, "titulo": f[1], "ano": int(f[3]), "semana": sem, "semana_abs": m.semana_abs(int(f[3]), sem), "genero": gen,
		"genero2": Banco.GEN[int(f[6][1])] if f[6].size() > 1 else "", "elenco": el, "diretor": dirs[0] if not dirs.is_empty() and not alt.get("perdeu", []).has(dirs[0]) else "", "critica": clampf(float(f[5]) + alt.get("critica", 0.0), 0, 99) if f[5] > 0 else 0.0,
		"bil": absf(f[14]) * alt.get("mult", 1.0), "est": f[14] < 0.0 or alt.has("mult"), "pais": String(f[7]).get_slice(",", 0), "estudio": est[0] if not est.is_empty() else "", "n": int(f[4]), "lingua": f[17], "dur": int(f[16]), "custo": f[15], "meu": false}
	d.ret = retencao(gen, d.critica, d.ano)
	m._obras[id] = d
	return d


## Nota para comparar: a real quando existe, senão uma estimativa pela projeção do filme.
static func nota(o: Dictionary) -> float:
	if o.critica > 0: return o.critica
	return clampf(48.0 + sqrt(float(o.get("n", 8))) * 2.6, 40, 80)


## Os filmes do ano que entram nas paradas: renda alta, crítica alta ou muita projeção.
static func calendario(m: Mundo, ano: int) -> Array:
	if ano > ULTIMO_REAL:
		return m.gerados.get(ano, [])
	if not _calend.has(ano):
		var v: Array = Banco.filmes_do_ano(ano).duplicate()
		v.sort_custom(func(a, b): return _peso(a) > _peso(b))
		_calend[ano] = v.slice(0, 170)
	return _calend[ano].map(func(i): return real(m, i))


static func _peso(i: int) -> float:
	var f: Array = Banco.F[i]
	return absf(f[14]) / Banco.indice(f[3]) + float(f[4]) * 1.2 + (maxf(0.0, f[5] - 70.0) * 1.5)


## Obras que estreiam a até n semanas da data (as minhas também).
static func proximos(m: Mundo, semana: int, n: int) -> Array:
	var v := []
	var a := m.ano0 + int(floor(semana / 52.0))
	for ano in [a - 1, a, a + 1]:
		if (ano < a and semana % 52 > n) or (ano > a and semana % 52 < 52 - n): continue
		for o in calendario(m, ano):
			if absi(o.semana_abs - semana) <= n: v.append(o)
	for f in m.filmes.values():
		if f.data >= 0 and absi(int(f.data) - semana) <= n: v.append(m.obra(f.id))
	return v


## Renda da obra concorrente numa semana de exibição (0 = estreia).
static func renda_semana(o: Dictionary, k: int) -> float:
	if k < 0 or k > 26: return 0.0
	return o.bil * (1.0 - o.ret) * pow(o.ret, k)


## Parada da semana: [{obra, renda, total, semanas}], do maior para o menor.
static func parada(m: Mundo, semana: int, quantos := 15) -> Array:
	var v := []
	var a := m.ano0 + int(floor(semana / 52.0))
	for ano in [a - 1, a]:
		if ano < a and semana % 52 > 24: continue
		for o in calendario(m, ano):
			var k: int = semana - int(o.semana_abs)
			if k < 0 or k > 24: continue
			var r := renda_semana(o, k)
			if r > 0.0: v.append({"obra": o, "renda": r, "total": o.bil * (1.0 - pow(o.ret, k + 1)), "semanas": k + 1})
	for f in m.filmes.values():
		if f.lancado >= 0 and not f.semanas_bil.is_empty():
			var k2: int = semana - int(f.lancado)
			if k2 >= 0 and k2 < f.semanas_bil.size():
				var t := 0.0
				for j in k2 + 1: t += f.semanas_bil[j]
				v.append({"obra": m.obra(f.id), "renda": f.semanas_bil[k2], "total": t, "semanas": k2 + 1})
	v.sort_custom(func(x, y): return x.renda > y.renda)
	return v.slice(0, quantos)


## Ranking do ano (ou de um intervalo), por renda corrigida ou não.
static func maiores(m: Mundo, de: int, ate: int, quantos := 20, corrigido := false) -> Array:
	var v := []
	for ano in range(de, ate + 1):
		if ano > m.ano(): break
		for o in calendario(m, ano):
			if o.semana_abs <= m.semana: v.append(o)
	for f in m.filmes.values():
		if f.lancado >= 0:
			var o := m.obra(f.id)
			if o.ano >= de and o.ano <= ate: v.append(o)
	if corrigido: v.sort_custom(func(a, b): return a.bil / Banco.indice(a.ano) > b.bil / Banco.indice(b.ano))
	else: v.sort_custom(func(a, b): return a.bil > b.bil)
	return v.slice(0, quantos)


# ---------------------------------------------------------------- e se...

## Quem assinou com o jogador some das filmagens reais que batem com a agenda: o filme perde um nome e um pouco de renda.
static func trocar_elenco(m: Mundo, f: Dictionary) -> void:
	for cargo in Producao.cargos(f):
		var id := Producao.quem(f, cargo)
		var i := Banco.linha(id)
		if i < 0: continue
		var v := m.vivo(id)
		var c: Dictionary = {}
		for x in v.get("agenda", []):
			if x.filme == f.id: c = x
		if c.is_empty(): continue
		for o in Banco.filmes_da(i):
			var r: Array = Banco.F[o[0]]
			if int(r[3]) < m.ano() or int(r[3]) > m.ano() + 1: continue
			var ab := m.semana_abs(int(r[3]), semana_de(int(o[0])))
			if ab - 38 > int(c.ate) or ab - 26 < int(c.de) or ab <= m.semana: continue
			var q := "Q%d" % int(r[0])
			var alt: Dictionary = m.alterados.get(q, {"perdeu": [], "mult": 1.0, "critica": 0.0, "por": f.id})
			if alt.perdeu.has(id): continue
			var lugar: int = r[8].find(float(i))
			var peso := 0.3 if (int(o[1]) & 2) else (0.24 if lugar == 0 else (0.12 if lugar == 1 else 0.05))
			alt.perdeu.append(id)
			alt.mult *= 1.0 - peso
			alt.critica -= peso * 22.0
			m.alterados[q] = alt
			m._obras.erase(q)
			if peso >= 0.12 or int(r[4]) > 25:
				m.noticia("elenco", "Com %s em %s, %s procura outro nome." % [m.pessoa(id).nome, f.titulo, r[1]], f.id, id)


# ---------------------------------------------------------------- temporadas inventadas (2027 em diante)

static func gerar_ano(m: Mundo, ano: int) -> void:
	if ano <= ULTIMO_REAL or m.gerados.has(ano): return
	var ests := estudios()
	var v := []
	var usados := {}
	var astros := Elenco.procurar(m, {"cargo": "ator", "fama_min": 30.0, "quantos": 900})
	var dirs := Elenco.procurar(m, {"cargo": "direcao", "fama_min": 22.0, "quantos": 420})
	# Além dos grandes, cada país com premiação própria e o país do estúdio têm a sua safra.
	var casas := {m.estudio.pais: 1}
	for c in Banco.cerimonias: if c.so != "" and c.so != "US": casas[c.so] = 1
	var locais := []
	for iso in casas: for k in 13: locais.append(iso)
	for k in 120 + locais.size():
		var e: Array = ests[m.rng.randi() % ests.size()] if k > 60 else ests[int(pow(m.rng.randf(), 1.6) * 14.0)]
		if k >= 120:
			var iso: String = locais[k - 120]
			var dali := ests.filter(func(x): return x[1] == iso)
			e = m.sortear(dali) if dali and m.rng.randf() < 0.6 else ["Produção independente", iso, Banco.GEN]
		var g: String = m.sortear(e[2]) if m.rng.randf() < 0.7 else m.sortear(Banco.GEN)
		var d: String = _pega(m, dirs, usados, e[1], 0.9)
		if d == "": continue
		var el := []
		for j in m.rng.randi_range(3, 6):
			var a := _pega(m, astros, usados, e[1], 0.55 + j * 0.25)
			if a != "": el.append(a)
		if el.is_empty(): continue
		var g2 := ""
		if m.rng.randf() < 0.5: g2 = m.sortear(Banco.GEN)
		var r := {"genero": g, "loc": m.sortear(Banco.locacoes).id, "papeis": [{"nome": Roteiro.nome_pessoa(m, e[1], "M")}, {"nome": Roteiro.nome_pessoa(m, e[1], "F")}]}
		var q := clampf(float(m.pessoa(d).talento) * 0.45 + float(m.pessoa(el[0]).talento) * 0.2 + m.rng.randfn(16.0, 13.0), 18, 97)
		var est := 0.0
		for a in el: est += pow(m.fama(a) / 100.0, 2.4)
		var orc := float(Banco.generos[g].orc) * clampf(exp(m.rng.randfn(-0.25 if k > 60 else 0.2, 0.5)), 0.15, 2.4) * Banco.custo_pais(e[1])
		var bil := float(Banco.generos[g].alcance) * pow(orc / Banco.custo_pais(e[1]) / float(Banco.generos[g].orc), 0.45) * (0.2 + pow(q / 100.0, 1.6) * 1.9) * (0.6 + est / el.size() * 1.3) * exp(m.rng.randfn(0.0, 0.45)) * (1.0 if e[1] == "US" else (0.55 if k < 120 else 0.1 + 2.2 * m.fatia(e[1])))
		var sem := m.rng.randi() % 51
		if bil > 260.0: sem = 17 + m.rng.randi() % 15 if m.rng.randf() < 0.6 else 45 + m.rng.randi() % 6
		var o := {"id": m.novo_id("g"), "real": false, "titulo": Roteiro.titulo(m, r), "ano": ano, "semana": sem, "semana_abs": m.semana_abs(ano, sem), "genero": g, "genero2": g2 if g2 != g else "", "elenco": el, "diretor": d,
			"critica": float(int(q)), "bil": bil * Banco.indice(ano), "est": false, "pais": e[1], "estudio": e[0], "n": 20, "lingua": Banco.paises[e[1]].lingua, "dur": int(float(Banco.generos[g].duracao) + m.rng.randfn(0, 10)), "custo": orc * Banco.indice(ano), "meu": false}
		o.ret = retencao(g, q, ano)
		v.append(o)
	v.sort_custom(func(a, b): return a.bil > b.bil)
	m.gerados[ano] = v


static func _pega(m: Mundo, lista: Array, usados: Dictionary, iso: String, topo: float) -> String:
	var melhor := ""
	for i in 14:
		var id: String = lista[mini(lista.size() - 1, int(pow(m.rng.randf(), 1.5) * lista.size() * clampf(topo, 0.1, 1.0)))]
		if usados.get(id, 0) >= 2 or m.vivo(id).get("agenda", []).any(func(c): return c.ate > m.semana + 20): continue
		if m.pessoa(id).pais == iso or (iso == "US" and "en" in m.pessoa(id).linguas):
			usados[id] = usados.get(id, 0) + 1
			return id
		if melhor == "": melhor = id
	if melhor != "" and iso == "US": usados[melhor] = usados.get(melhor, 0) + 1
	return melhor if iso == "US" else ""


## [nome, país, gêneros] dos estúdios que tocam as temporadas inventadas.
static func estudios() -> Array:
	return [["Warner Bros.", "US", ["acao", "ficcao", "suspense", "fantasia"]], ["Universal", "US", ["terror", "comedia", "acao", "aventura"]], ["Walt Disney", "US", ["fantasia", "aventura", "musical"]], ["Paramount", "US", ["acao", "comedia", "terror"]],
		["Columbia", "US", ["acao", "comedia", "drama"]], ["20th Century", "US", ["ficcao", "aventura", "drama"]], ["Netflix", "US", ["suspense", "comedia", "romance", "acao"]], ["Metro-Goldwyn-Mayer", "US", ["acao", "romance", "policial"]],
		["Lionsgate", "US", ["acao", "terror", "suspense"]], ["A24", "US", ["drama", "terror", "ficcao"]], ["Focus", "US", ["drama", "romance", "historico"]], ["Blumhouse", "US", ["terror", "suspense"]], ["Searchlight", "US", ["drama", "comedia"]], ["Apple", "US", ["drama", "ficcao", "historico"]],
		["Working Title", "GB", ["romance", "comedia", "historico"]], ["Film4", "GB", ["drama", "suspense"]], ["Gaumont", "FR", ["comedia", "drama", "policial"]], ["Pathé", "FR", ["historico", "comedia", "drama"]], ["StudioCanal", "FR", ["suspense", "acao", "drama"]],
		["Constantin", "DE", ["comedia", "acao", "historico"]], ["Rai Cinema", "IT", ["drama", "comedia"]], ["El Deseo", "ES", ["drama", "comedia"]], ["Toho", "JP", ["fantasia", "ficcao", "drama"]], ["Toei", "JP", ["acao", "fantasia"]], ["Shochiku", "JP", ["drama", "historico"]],
		["CJ ENM", "KR", ["suspense", "policial", "comedia"]], ["Showbox", "KR", ["policial", "historico", "acao"]], ["Lotte", "KR", ["romance", "acao", "comedia"]], ["China Film", "CN", ["historico", "acao", "ficcao"]], ["Bona Film", "CN", ["acao", "policial"]], ["Huayi Brothers", "CN", ["comedia", "drama"]],
		["Yash Raj", "IN", ["musical", "romance", "acao"]], ["Dharma", "IN", ["romance", "drama", "musical"]], ["Red Chillies", "IN", ["acao", "comedia"]], ["Globo Filmes", "BR", ["comedia", "drama", "romance"]], ["Conspiração", "BR", ["policial", "drama", "musical"]], ["O2 Filmes", "BR", ["drama", "policial"]],
		["Videocine", "MX", ["comedia", "terror", "romance"]], ["Patagonik", "AR", ["policial", "drama", "comedia"]], ["Nordisk", "DK", ["drama", "policial"]], ["SF Studios", "SE", ["policial", "drama"]], ["Mosfilm", "RU", ["historico", "drama"]], ["Hopscotch", "AU", ["drama", "comedia"]], ["EbonyLife", "NG", ["comedia", "drama"]]]
