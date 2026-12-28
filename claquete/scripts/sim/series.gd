class_name Series
extends RefCounted
## Séries de TV e streaming: criação, piloto, venda ao canal, temporadas, audiência por episódio e renovação.

const FORMATOS := {"semanal": ["Série semanal", 22, 1950, 0.62], "curta": ["Temporada curta", 10, 1995, 1.0], "minisserie": ["Minissérie", 6, 1970, 1.15], "novela": ["Novela", 120, 1960, 0.16]}
const NOME_FASE := {"desenvolvimento": "Em criação", "piloto": "Gravando o piloto", "oferta": "Piloto pronto", "producao": "Gravando a temporada", "no_ar": "No ar", "decisao": "À espera de renovação", "encerrada": "Encerrada"}
const DESDE := 1950
const NOME_CANAL := {"American Broadcasting Company": "ABC", "broadcast syndication": "Emissoras independentes", "Fox Broadcasting Company": "Fox", "TV Globo": "Globo"}
## Jeito de contar a temporada: [nome, o que muda].
const RUMOS := {"casos": ["Um caso por episódio", "Qualquer pessoa entra no meio. Público firme, crítica morna."],
	"arco": ["Uma história só", "Cresce até o último capítulo e a crítica gosta. Quem perde um episódio desiste."],
	"risco": ["Ousar", "Cada episódio é uma aposta: obra-prima ou desastre. E a fórmula descansa."]}


## Série real no formato de obra.
static func real(m: Mundo, i: int) -> Dictionary:
	var s: Array = Banco.S[i]
	var id := "Q%d" % int(s[0])
	if m._obras.has(id): return m._obras[id]
	var el := []
	for p in s[9]: el.append(Banco.id_de(int(p)))
	var g: Array = s[7]
	var d := {"id": id, "i": i, "serie": true, "real": true, "meu": false, "titulo": s[1], "ano": int(s[3]), "fim": int(s[4]), "semana": 0, "semana_abs": m.semana_abs(int(s[3]), 0), "genero": Banco.GEN[int(g[0])] if g else "drama", "genero2": Banco.GEN[int(g[1])] if g.size() > 1 else "",
		"elenco": el, "diretor": Banco.id_de(int(s[10][0])) if s[10] else "", "critica": float(s[6]), "bil": 0.0, "est": true, "pais": String(s[8]).get_slice(",", 0), "estudio": s[13], "n": int(s[5]), "lingua": Banco.paises.get(String(s[8]).get_slice(",", 0), {}).get("lingua", "en"), "eps": int(s[11]), "temporadas": int(s[12]), "dur": 0}
	d.audiencia = 1.2 + pow(float(s[5]), 1.05) * 0.16
	m._obras[id] = d
	return d


static func obra(m: Mundo, s: Dictionary) -> Dictionary:
	var u: Dictionary = s.temporadas[-1] if s.temporadas else {}
	return {"id": s.id, "serie": true, "real": false, "meu": true, "titulo": s.titulo, "ano": m.ano0 + int(s.get("estreou", m.semana)) / 52, "fim": 0, "semana": 0, "semana_abs": s.get("estreou", m.semana), "genero": s.genero, "genero2": s.genero2, "elenco": s.papeis.map(func(p): return p.ator),
		"diretor": s.criacao, "critica": u.get("critica", 0.0), "bil": 0.0, "est": false, "pais": m.estudio.pais, "estudio": s.canal, "n": 20, "lingua": s.lingua, "eps": s.eps, "temporadas": s.temporada, "dur": 0, "audiencia": u.get("media", 0.0)}


static func custo_episodio(m: Mundo, genero: String, formato: String, verba := 1.0) -> float:
	var i := m.indice() * (0.05 + 0.95 * Banco.custo_pais(m.estudio.pais))
	return (0.9 + float(Banco.generos[genero].orc) * 0.045) * float(FORMATOS[formato][3]) * i * (0.5 if m.ano() < 1990 else 1.0) * verba


## Muda verba, rumo ou jeito de lançar enquanto a temporada ainda não começou a ser gravada.
static func ajustar(m: Mundo, s: Dictionary, k: String, v: Variant) -> void:
	if s.fase not in ["desenvolvimento", "oferta", "decisao"]: return
	s[k] = v
	if k == "verba" and s.canal == "": s.custo_ep = custo_episodio(m, s.genero, s.formato, v)


## Cena que ilustra um episódio: sai do acervo de cenas do gênero, sempre a mesma para o mesmo episódio.
static func cena(s: Dictionary, temporada: int, k: int) -> Dictionary:
	var l: Array = Banco.roteiros.cenas.filter(func(c): return s.genero in c.generos)
	if l.is_empty(): l = Banco.roteiros.cenas
	var c: Dictionary = l[absi(hash("%s|%d|%d" % [s.id, temporada, k])) % l.size()]
	var quem := []
	var q := 1 + absi(hash("%s%d" % [s.id, k])) % 2
	for x in c.quem: quem.append(0 if x == "P" else mini(s.papeis.size() - 1, q + quem.filter(func(y): return y > 0).size()))
	return {"set": c.set, "tipo": c.tipo, "noite": c.noite, "ext": c.ext, "quem": quem}


## A série no formato que o desenhista de quadros entende.
static func quadro(m: Mundo, s: Dictionary, temporada: int, k: int, w: int) -> ImageTexture:
	var f := {"id": "%s|%d|%d" % [s.id, temporada, k], "cenas": [cena(s, temporada, k)], "papeis": s.papeis, "loc": s.loc, "epoca": s.epoca, "genero": s.genero, "temas": [], "formato": "pb" if m.ano() < 1965 else "cor"}
	return Quadro.textura(m, f, 0, w, {"semente": absi(hash(s.id)) % 1000})


# ---------------------------------------------------------------- viradas na trama

## Uma por temporada, com a série no ar: [nome, descrição, efeito no episódio seguinte, efeito que fica, nota].
const VIRADAS := {"adeus": ["Tirar alguém da trama", "O último episódio de um personagem querido. Pico enorme, e o elenco perde um nome.", 1.34, 0.96, 6.0],
	"visita": ["Participação especial", "Um nome famoso aparece por um episódio. Quanto maior a fama, maior o pico e o cachê.", 1.0, 1.0, 2.0],
	"casamento": ["Casar dois personagens", "O país inteiro para. Depois disso a tensão acaba, e o público sente.", 1.28, 0.985, 1.0],
	"musical": ["Episódio diferente de todos", "Cantado, sem falas ou num plano só. A crítica guarda para sempre, se der certo.", 1.05, 1.0, 9.0],
	"salto": ["Saltar cinco anos no tempo", "Todo mundo recomeça a adivinhar. Pode salvar uma temporada cansada.", 1.1, 1.05, -2.0]}


static func impede_virada(m: Mundo, s: Dictionary, k: String) -> String:
	if s.fase != "no_ar": return "Só com a série no ar"
	var t: Dictionary = s.temporadas[-1]
	if t.has("virada"): return "Uma virada por temporada"
	if t.aud.size() < 1: return "Espere a estreia"
	if k == "adeus" and s.papeis.size() < 3: return "Elenco pequeno demais"
	if k == "visita" and convidado(m, s).is_empty(): return "Ninguém disponível"
	if k == "visita" and convidado(m, s)[1] > m.estudio.caixa: return "O caixa não paga"
	return ""


## Quem toparia aparecer por um episódio: [id, cachê].
static func convidado(m: Mundo, s: Dictionary) -> Array:
	var ch := "%s|%d" % [s.id, s.temporada]
	if s.get("convite", {}).get("ch", "") != ch:
		var v := Elenco.procurar(m, {"cargo": "ator", "lingua": s.lingua, "fama_min": 30.0, "quantos": 40}).filter(func(id): return not s.papeis.any(func(p): return p.ator == id))
		s.convite = {"ch": ch, "id": v[absi(hash(ch)) % mini(14, v.size())] if v.size() else ""}
	if s.convite.id == "": return []
	return [s.convite.id, snappedf(Elenco.preco(m, s.convite.id) * 0.06, 0.0001)]


static func virar(m: Mundo, s: Dictionary, k: String) -> String:
	var nao := impede_virada(m, s, k)
	if nao: return nao
	var t: Dictionary = s.temporadas[-1]
	var v: Array = VIRADAS[k]
	var pico: float = v[2]
	var quem := ""
	if k == "visita":
		var c := convidado(m, s)
		quem = c[0]
		m.pagar(c[1])
		s.gasto += c[1]
		pico = 1.06 + pow(m.fama_em(quem, m.estudio.pais) / 100.0, 2.0) * 0.5
		m.mudar_relacao(quem, 4.0)
	elif k == "adeus":
		var i: int = s.papeis.size() - 1 - absi(hash(s.id + str(s.temporada))) % 2
		quem = s.papeis[i].ator
		t.sai = i
	t.virada = {"tipo": k, "em": t.aud.size(), "pico": pico, "fica": v[3], "nota": float(v[4]) * (1.0 if k != "musical" or m.rng.randf() < 0.6 else -1.0), "quem": quem}
	m.noticia("serie", {"adeus": "O próximo episódio de %s será o último de um dos personagens.", "visita": "%s terá uma participação especial na semana que vem.", "casamento": "Vai ter casamento em %s.", "musical": "%s prepara um episódio diferente de tudo o que já fez.", "salto": "%s vai saltar cinco anos no tempo."}[k] % s.titulo, s.id, quem)
	return "A sala de roteiro está reescrevendo tudo. Vai ao ar no próximo episódio."


static func criar(m: Mundo, o: Dictionary) -> Dictionary:
	var r := Roteiro.criar(m, {"genero": o.genero, "genero2": o.get("genero2", ""), "titulo": o.get("titulo", ""), "autor": o.get("criacao", ""), "epoca": o.get("epoca", ""), "tom": o.get("tom", 50.0), "base": 0.0})
	var fm: Array = FORMATOS[o.formato]
	var custo_ep := custo_episodio(m, o.genero, o.formato, float(o.get("verba", 1.0)))
	var s := {"id": m.novo_id("t"), "titulo": r.titulo, "genero": r.genero, "genero2": r.genero2, "tom": r.tom, "premissa": r.premissa, "sinopse": r.sinopse, "partes": r.partes, "lingua": r.lingua, "epoca": r.epoca, "loc": r.loc, "papeis": r.papeis.slice(0, 5), "criacao": r.autor, "formato": o.formato,
		"eps": int(fm[1]), "custo_ep": custo_ep, "verba": o.get("verba", 1.0), "fase": "desenvolvimento", "semana_fase": 0, "temporada": 1, "temporadas": [], "canal": "", "licenca": 0.0, "gasto": 0.0, "receita": 0.0, "premios": [], "cansaco": 0.0, "tecnica": "live", "estudio": "jogador", "franquia": "", "publico": r.publico,
		"rumo": "casos" if o.formato == "semanal" else "arco", "maratona": bool(o.get("maratona", false)), "criada": m.semana}
	s.preco = m.custo_encomenda(r.autor) * 0.6
	m.pagar(s.preco)
	s.gasto += s.preco
	m.series[s.id] = s
	return s


## A série vista como filme, para usar as mesmas contas de encaixe, interesse e cachê (por temporada).
static func como_filme(m: Mundo, s: Dictionary) -> Dictionary:
	var f := {"id": s.id, "titulo": s.titulo, "genero": s.genero, "genero2": s.genero2, "formato": "cor", "tecnica": "live", "lingua": s.lingua, "papeis": s.papeis, "equipe": {"direcao": {"id": "", "cache": 0.0, "pct": 0.0}}, "leitura": {"geral": (s.partes.estrutura + s.partes.personagens + s.partes.dialogos) / 3.0},
		"epoca": "atual", "locais": [], "orcamento": s.custo_ep * s.eps, "franquia": "", "parte": 1, "publico": s.publico, "fase": "desenvolvimento", "ensaio": 1, "alcance": "casa", "critica": 60.0, "premios": [], "partes": s.partes}
	return f


static func cache_temporada(m: Mundo, s: Dictionary, k: int, id: String) -> float:
	return Elenco.preco(m, id) * float(s.papeis[k].peso) * (0.8 if s.formato != "novela" else 1.1) * 0.8


static func escalar(m: Mundo, s: Dictionary) -> void:
	var f := como_filme(m, s)
	for k in s.papeis.size():
		if s.papeis[k].ator != "": continue
		for x in Elenco.sugerir(m, f, "p%d" % k, 5):
			if s.papeis.any(func(p): return p.ator == x[0]): continue
			s.papeis[k].ator = x[0]
			s.papeis[k].cache = cache_temporada(m, s, k, x[0])
			m.mexe(x[0])
			break


static func gravar_piloto(m: Mundo, s: Dictionary) -> bool:
	var c: float = s.custo_ep * 2.0
	if s.papeis.any(func(p): return p.ator == "") or c > m.estudio.caixa: return false
	m.pagar(c)
	s.gasto += c
	s.fase = "piloto"
	s.semana_fase = 0
	return true


static func qualidade(m: Mundo, s: Dictionary) -> float:
	var f := como_filme(m, s)
	var e := 0.0
	var p := 0.0
	for x in s.papeis:
		e += Elenco.encaixe_papel(m, x.ator, f, x) * x.peso
		p += x.peso
	var rot: float = f.leitura.geral
	var tal: float = m.pessoa(s.criacao).talento if s.criacao != "" else 50.0
	return clampf(57.0 + (rot * 0.42 + e / p * 0.34 + tal * 0.16 + 60.0 * pow(float(s.verba), 0.35) * 0.08 + m.nivel("producao") * 1.2 - s.cansaco - 66.0) * 1.7, 6, 98)


static func semana(m: Mundo, s: Dictionary) -> void:
	s.semana_fase += 1
	match s.fase:
		"piloto":
			if s.semana_fase >= 5:
				s.fase = "oferta"
				s.piloto = clampf(qualidade(m, s) + m.rng.randfn(0, 4), 5, 98)
				_ofertas(m, s)
		"producao":
			var total: float = s.custo_ep * s.eps
			for p in s.papeis: total += p.cache
			var prazo := maxi(4, int(s.eps * (0.5 if s.formato != "novela" else 0.12)))
			m.pagar(total / prazo)
			s.gasto += total / prazo
			if s.semana_fase >= prazo:
				s.fase = "no_ar"
				s.semana_fase = 0
				if not s.has("estreou"): s.estreou = m.semana
				var q := clampf(qualidade(m, s) + m.rng.randfn(0, 5), 5, 98)
				var rumo: String = s.get("rumo", "casos")
				s.temporadas.append({"n": s.temporada, "ano": m.ano(), "q": q, "rumo": rumo, "critica": clampf(q + m.rng.randfn(0, 4) + (s.partes.original - 50.0) * 0.12 + {"casos": -2.0, "arco": 2.5, "risco": 1.0}[rumo], 4, 99),
					"publico": clampf(q + 3.0 + m.rng.randfn(0, 4), 4, 99), "aud": [], "notas": [], "media": 0.0})
				m.noticia("serie", ("%s estreia em %s." % [s.titulo, s.canal]) if s.temporada == 1 else ("%s volta com a temporada %d em %s." % [s.titulo, s.temporada, s.canal]), s.id)
		"no_ar": _episodio(m, s)


static func _ofertas(m: Mundo, s: Dictionary) -> void:
	var cs := canais(m)
	var op := []
	for k in 3:
		var c: Dictionary = cs[(absi(hash(s.id)) + k * 7) % cs.size()]
		if op.any(func(x): return x.canal == c.nome): continue
		var lic: float = s.custo_ep * (0.8 + s.piloto / 150.0 + m.rng.randf_range(-0.08, 0.14)) * c.paga
		op.append({"t": c.nome, "det": "%s por episódio" % m.dinheiro(lic), "canal": c.nome, "lic": lic, "alc": c.alcance, "custo": 0.0})
	op = op.filter(func(o): return s.piloto > 44.0 or o.lic < s.custo_ep)
	op.append({"t": "Guardar o piloto na gaveta", "det": "encerra o projeto", "canal": "", "lic": 0.0, "alc": 0.0, "custo": 0.0})
	m.pendencias.append({"tipo": "serie", "serie": s.id, "acao": "vender", "titulo": s.titulo, "texto": "O piloto ficou pronto com nota %d na sala de exibição. Quem leva a série? São %d episódios a %s cada, mais o elenco." % [int(s.piloto), s.eps, m.dinheiro(s.custo_ep)], "opcoes": op})


## Canais da época: os que mais exibiram séries reais naquele período, de casa e de fora.
static func canais(m: Mundo) -> Array:
	var c := {}
	for a in range(m.ano() - 6, m.ano() + 1):
		for i in Banco.series_do_ano(a):
			var s: Array = Banco.S[i]
			if s[13] == "" or String(s[13]).begins_with("Q"): continue
			var casa: bool = String(s[8]).contains(m.estudio.pais)
			if not casa and String(s[8]) != "US": continue
			c[s[13]] = c.get(s[13], 0.0) + (40.0 if casa else 0.8)
	# País com pouca série registrada na base ganha emissoras inventadas para haver disputa.
	var ns := c.keys()
	if ns.filter(func(x): return c[x] >= 40.0).size() < 3: for x in ["Rede Nacional", "Canal Um"]: c[x] = 39.0
	ns = c.keys()
	ns.sort_custom(func(x, y): return c[x] > c[y])
	if ns.is_empty(): ns = ["Canal Um", "Rede Nacional", "Teleamérica"]
	var v := []
	for k in mini(12, ns.size()): v.append({"nome": NOME_CANAL.get(ns[k], ns[k]), "alcance": 1.0 - k * 0.05, "paga": 1.12 - k * 0.025})
	return v


static func decidir(m: Mundo, p: Dictionary, op: Dictionary) -> String:
	var s: Dictionary = m.series[p.serie]
	match p.acao:
		"vender":
			if op.canal == "":
				s.fase = "encerrada"
				return "O piloto foi para a gaveta."
			s.canal = op.canal
			s.licenca = op.lic
			s.alcance = op.alc
			_gravar(m, s)
			return "%s fechou %d episódios de %s." % [op.canal, s.eps, s.titulo]
		"renovar":
			if op.sim:
				s.temporada += 1
				s.licenca *= op.fator
				for x in s.papeis: x.cache *= 1.12
				s.cansaco += 1.6 + s.temporada * 0.5
				_gravar(m, s)
				m.noticia("serie", "%s é renovada para a temporada %d." % [s.titulo, s.temporada], s.id)
				return "Temporada %d confirmada." % s.temporada
			s.fase = "encerrada"
			m.noticia("serie", "%s chega ao fim depois de %d temporada%s." % [s.titulo, s.temporada, "" if s.temporada == 1 else "s"], s.id)
			_fechar(m, s)
			return "A série terminou."
	return ""


static func _gravar(m: Mundo, s: Dictionary) -> void:
	s.fase = "producao"
	s.semana_fase = 0
	for p in s.papeis: m.compromisso(p.ator, m.semana, m.semana + maxi(4, int(s.eps * (0.5 if s.formato != "novela" else 0.12))), s.titulo, s.id)


## Público de TV do mundo por época, em milhões de pessoas por episódio de um sucesso médio.
static func alcance_base(ano: float) -> float:
	return Banco.entre([[1950, 3.0], [1960, 12.0], [1975, 17.0], [1990, 16.0], [2005, 12.0], [2015, 9.0], [2027, 8.0]], ano)


## Quantos episódios vão ao ar por semana. Quem libera tudo de uma vez queima a temporada em quinze dias.
static func por_semana(s: Dictionary) -> int:
	if s.formato == "novela": return 6
	return ceili(int(s.eps) / 2.0) if s.get("maratona", false) else 1


## Nome fixo de cada episódio, sem repetir dentro da temporada.
static func nome_ep(s: Dictionary, temporada: int, k: int) -> String:
	if k == 0 and temporada == 1: return "Piloto"
	var l: Array = Banco.roteiros.episodios
	var passo: int = [7, 11, 13, 17, 19, 23][absi(hash(s.id + str(temporada))) % 6]
	return l[(absi(hash("%s|%d" % [s.id, temporada])) + k * passo) % l.size()]


static func _episodio(m: Mundo, s: Dictionary) -> void:
	var t: Dictionary = s.temporadas[-1]
	var por := por_semana(s)
	var unid := 6 if s.formato == "novela" else 1   # a novela conta por semana
	var total := ceili(float(s.eps) / unid)
	var rumo: String = t.get("rumo", "casos")
	var notas: Array = t.get_or_add("notas", [])
	var astro := 0.0
	for p in s.papeis: astro = maxf(astro, m.fama_em(p.ator, m.estudio.pais) / 100.0)
	var base: float = alcance_base(m.ano_f()) * s.get("alcance", 1.0) * (0.35 + pow(t.publico / 100.0, 1.7) * 1.7) * (0.75 + astro * 0.5) * (0.3 + 2.6 * sqrt(m.fatia(m.estudio.pais))) * {"casos": 1.04, "arco": 0.97, "risco": 0.99}[rumo]
	var pago := 0
	for _i in (por if unid == 1 else 1):
		var k: int = t.aud.size()
		if k >= total: break
		var pos := k / maxf(1.0, total - 1.0)
		var onda := (3.0 if k == 0 else 0.0) + (10.0 * pow(pos, 3.0) - 3.0 if rumo == "arco" else 0.0)
		var nota := clampf(t.q + onda + m.rng.randfn(0.0, {"casos": 2.4, "arco": 3.0, "risco": 8.5}[rumo]), 4, 99)
		var vir: Dictionary = t.get("virada", {})
		if vir and int(vir.em) == k: nota = clampf(nota + vir.nota, 4, 99)
		if k == 0: t.aud.append(base * (1.05 if s.temporada > 1 else 0.85) * m.rng.randf_range(0.94, 1.06) * (1.3 if por > 1 and unid == 1 else 1.0))
		else:
			var boca: float = (t.publico * 0.6 + float(notas[-1]) * 0.4 - 62.0) / 900.0 * (2.0 if k < 8 else 1.0) * {"casos": 0.85, "arco": 1.35, "risco": 1.1}[rumo]
			t.aud.append(maxf(0.05, t.aud[-1] * (1.0 + boca - (0.035 if por > 1 and unid == 1 else 0.0) + m.rng.randfn(0, 0.035))))
			if vir and int(vir.em) == k: t.aud[-1] *= vir.pico
			elif vir and int(vir.em) == k - 1: t.aud[-1] *= vir.fica / vir.pico
		notas.append(int(round(nota)))
		pago += unid
		if k == 0 or k == 4 or nota >= 92 or nota <= 25:
			var bom := nota > 62
			var fr: Array = Banco.publico.serie["bom" if bom else "ruim"]
			m.postar(m.sortear(Banco.publico.contas[Critica.era(m.ano()).id]), String(m.sortear(fr)).format({"f": s.titulo}), s.id, int(t.aud[-1] * 300), int(t.aud[-1] * 40), "bom" if bom else "ruim")
	m.receber(s.licenca * pago)
	s.receita += s.licenca * pago
	if t.aud.size() >= total:
		var soma := 0.0
		for x in t.aud: soma += x
		t.media = soma / t.aud.size()
		s.temporada_em = m.semana
		if rumo == "risco": s.cansaco = maxf(0.0, s.cansaco - 3.0)
		_fim_de_temporada(m, s, t, base)


static func _fim_de_temporada(m: Mundo, s: Dictionary, t: Dictionary, base: float) -> void:
	if t.has("sai") and s.papeis.size() > 2: s.papeis.remove_at(int(t.sai))
	for p in s.papeis:
		m.soma_fama(p.ator, clampf((t.publico - 56.0) * 0.06 + log(maxf(0.1, t.media / 6.0)) * 1.2, -1.5, 5.0) * maxf(0.3, p.peso))
		m.mudar_relacao(p.ator, 3.0)
		var e := m.mexe(p.ator)
		if s.id not in e.filmes: e.filmes.append(s.id)
	m.estudio.prestigio = clampf(m.estudio.prestigio + (t.critica - 58.0) * 0.045 * (1.1 - m.estudio.prestigio / 110.0), 1, 100)
	if s.formato == "minisserie":
		s.fase = "encerrada"
		m.noticia("serie", "%s termina com média de %s de espectadores." % [s.titulo, Mundo.gente_txt(t.media)], s.id)
		_fechar(m, s)
		return
	s.fase = "decisao"
	var quer: bool = t.media > alcance_base(m.ano_f()) * (0.3 + 2.6 * sqrt(m.fatia(m.estudio.pais))) * 0.55
	var op := []
	if quer: op.append({"t": "Renovar para a temporada %d" % (s.temporada + 1), "det": "licença %s%%" % ("+12" if t.media > base * 0.95 else "+4"), "sim": true, "fator": 1.12 if t.media > base * 0.95 else 1.04, "custo": 0.0})
	else: op.append({"t": "Insistir com desconto", "det": "licença -25%", "sim": true, "fator": 0.75, "custo": 0.0})
	op.append({"t": "Encerrar a série", "det": "e vender reprises", "sim": false, "fator": 1.0, "custo": 0.0})
	m.pendencias.append({"tipo": "serie", "serie": s.id, "acao": "renovar", "titulo": s.titulo, "texto": "A temporada %d fechou com média de %s de espectadores e nota %d da crítica. A %s %s." % [s.temporada, Mundo.gente_txt(t.media), int(t.critica), s.canal, "quer mais" if quer else "pensa em cancelar"], "opcoes": op})


## Reprises e licenças valem mais quando há muitos episódios.
static func _fechar(m: Mundo, s: Dictionary) -> void:
	if s.temporadas.is_empty(): return
	var n: int = s.temporadas.size() * int(s.eps)
	var v: float = s.custo_ep * n * clampf(0.08 + n / 500.0, 0.08, 0.35) * (s.temporadas[-1].publico / 65.0)
	if v > 0.0: m.recebiveis.append({"filme": s.id, "valor": v / 104.0, "semanas": 104})


# ---------------------------------------------------------------- o que passa na TV

static var _reais := {}   ## ano -> linhas das séries reais no ar


## Séries reais e inventadas no ar no ano, no formato de obra.
static func no_ar(m: Mundo, ano: int) -> Array:
	if not _reais.has(ano):
		var v := PackedInt32Array()
		for i in Banco.S.size():
			var s: Array = Banco.S[i]
			var de := int(s[3])
			var ate := int(s[4]) if int(s[4]) > 0 else de + clampi(int(s[12]) - 1, 0, 12)
			if de <= ano and ate >= ano: v.append(i)
		_reais[ano] = v
	var l := []
	for i in _reais[ano]: l.append(real(m, i))
	for a in m.tv: for o in m.tv[a]: if o.ano <= ano and o.fim >= ano: l.append(o)
	return l


## Audiência de uma série na semana, em milhões, com a oscilação normal de quem está no ar.
static func audiencia(m: Mundo, o: Dictionary, semana_: int) -> float:
	var forca: float = o.get("audiencia", 2.0) / 9.0 * alcance_base(m.ano_f())
	return forca * (1.0 + 0.16 * sin(semana_ * 0.55 + absi(hash(o.id)) % 60)) * (1.0 + 0.1 * sin(semana_ * 1.7 + absi(hash(o.id)) % 17))


## Ranking da semana: [[obra, audiência em milhões, é minha]].
static func parada(m: Mundo, quantos := 20, iso := "") -> Array:
	var v := []
	for o in no_ar(m, m.ano()):
		if iso != "" and o.pais != iso: continue
		v.append([o, audiencia(m, o, m.semana), false])
	for s in m.series.values():
		if s.fase == "no_ar" and s.temporadas[-1].aud and (iso == "" or iso == m.estudio.pais): v.append([obra(m, s), s.temporadas[-1].aud[-1], true])
	v.sort_custom(func(a, b): return a[1] > b[1])
	return v.slice(0, quantos)


## De 2027 em diante a TV também precisa de séries novas: o jogo inventa a safra do ano com quem está na ativa.
static func gerar_ano(m: Mundo, ano: int) -> void:
	if ano <= Rivais.ULTIMO_REAL or m.tv.has(ano): return
	var astros := Elenco.procurar(m, {"cargo": "ator", "fama_min": 18.0, "quantos": 700})
	var cria := Elenco.procurar(m, {"cargo": "roteiro", "fama_min": 8.0, "quantos": 260})
	var cs := canais(m)
	var v := []
	for k in 46:
		var iso: String = m.sortear(["US", "US", "US", "GB", "KR", "KR", "BR", "JP", "ES", "FR", "IN", "TR", "MX", "DE", "IT"]) if k > 5 else m.estudio.pais
		var dali := astros.filter(func(a): return m.pessoa(a).pais == iso)
		if dali.size() < 3: continue
		var el := []
		for j in m.rng.randi_range(3, 5):
			var a: String = dali[int(pow(m.rng.randf(), 1.4) * dali.size())]
			if a not in el: el.append(a)
		var g: String = m.sortear(["drama", "drama", "comedia", "comedia", "policial", "suspense", "romance", "fantasia", "ficcao", "historico", "terror", "acao"])
		var autor: Array = cria.filter(func(a): return m.pessoa(a).pais == iso)
		var r := {"genero": g, "loc": m.sortear(Banco.locacoes).id, "pais": iso, "papeis": Nomes.dupla(m, iso)}
		var q := clampf(m.rng.randfn(64.0, 14.0), 22, 97)
		v.append({"id": m.novo_id("v"), "serie": true, "real": false, "meu": false, "titulo": Nomes.serie(m.rng, r, ano), "ano": ano, "fim": ano + (0 if q < 48 else m.rng.randi_range(0, 5)), "semana": 0, "semana_abs": m.semana_abs(ano, 0), "genero": g, "genero2": "", "elenco": el, "diretor": m.sortear(autor) if autor else "",
			"critica": float(int(q)), "bil": 0.0, "est": false, "pais": iso, "estudio": m.sortear(cs).nome if iso in ["US", m.estudio.pais] else "Netflix", "n": 20, "lingua": Banco.paises[iso].lingua, "eps": [8, 10, 10, 13, 22][m.rng.randi() % 5], "temporadas": 1, "dur": 0,
			"audiencia": (1.5 + pow(q / 100.0, 2.0) * 10.0) * exp(m.rng.randfn(0.0, 0.5)) * (1.0 if iso == "US" else 0.35 + 2.0 * m.fatia(iso))})
	m.tv[ano] = v
