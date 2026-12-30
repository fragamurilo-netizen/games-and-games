class_name Cartaz
extends RefCounted
## O lado do cartaz que interessa ao jogo: junta os dados do filme, propõe capas com a cara do gênero e da época e dá nota ao resultado.

const AcervoArte := preload("res://scripts/sim/arte_acervo.gd")
const AR := {"acao": {"brasas": 4, "feixes": 2, "chuva": 1}, "aventura": {"feixes": 3, "po": 3, "nevoa": 1}, "comedia": {"confete": 2}, "drama": {"po": 2, "feixes": 2, "chuva": 1}, "romance": {"petalas": 3, "luzes": 3, "feixes": 1},
	"suspense": {"nevoa": 2, "chuva": 2, "feixes": 1}, "terror": {"nevoa": 5, "po": 1}, "ficcao": {"feixes": 3, "po": 2, "luzes": 2}, "fantasia": {"po": 4, "feixes": 3, "nevoa": 1}, "musical": {"luzes": 4, "confete": 3, "feixes": 2},
	"policial": {"nevoa": 3, "chuva": 2, "feixes": 1}, "historico": {"po": 2, "feixes": 2, "nevoa": 1}}
const AR_FUNDO := {"neve": "neve", "fogo": "brasas", "trincheira": "nevoa", "floresta": "nevoa", "flores": "petalas", "palco": "feixes"}
const LARGAS := ["epico", "porta", "sombra", "circulo", "frente", "carta"]   ## o título ocupa uma faixa: só formatos largos
const GRUDADAS := ["epico", "frente", "circulo", "solo", "dupla", "trio", "cabecas", "gigante", "meio", "perfis", "tiras", "quadrinhos", "corpo", "linha", "rasgo", "carta", "grade", "estilhaco", "diagonais", "colunas", "fotogramas", "polaroides", "bolhas", "gomos", "fila", "diagonal", "coroa", "cerco", "metades", "fatias", "costas", "carrossel", "dentro", "tv", "espia", "binoculo", "vhs", "hq", "jornal", "ficha_policial", "selo", "colagem", "colosso", "real_montagem", "real_dois", "real_penumbra", "real_dupla_exposicao", "real_elenco", "real_ceu", "real_faixas", "real_contorno", "real_abraco", "real_vidro", "real_agua", "real_branco", "real_fotograma", "real_fuga", "real_trono", "real_horizonte"]
const FINAS := ["PoiretOne", "GreatVibes", "Caveat", "Monoton", "RockSalt", "Michroma", "SpecialElite", "Pacifico", "UnifrakturCookBold", "MetalMania", "SixCaps", "AmaticSC", "Gruppo", "Megrim", "MajorMono", "MarckScript", "Parisienne", "LondrinaShadow", "BungeeShade", "Fredericka", "VT323", "RubikGlitch", "MedievalSharp"]
const DIFICEIS := {"UnifrakturCookBold": 0.76, "RockSalt": 0.8, "Monoton": 0.78, "MetalMania": 0.8, "GreatVibes": 0.76, "Creepster": 0.9, "Caveat": 0.88, "Pacifico": 0.92, "PoiretOne": 0.86, "Limelight": 0.93, "Megrim": 0.72, "Gruppo": 0.84, "MajorMono": 0.8, "MarckScript": 0.84, "Parisienne": 0.76, "LondrinaShadow": 0.7, "BungeeShade": 0.76, "RubikGlitch": 0.7, "Butcherman": 0.8, "Eater": 0.82, "StalinistOne": 0.86, "Plaster": 0.82, "SixCaps": 0.9, "Fredericka": 0.86, "UncialAntiqua": 0.88, "PirataOne": 0.88, "FasterOne": 0.9}


# ---------------------------------------------------------------- dados

static func dados(m: Mundo, f: Dictionary) -> Dictionary:
	var l := Banco.locacao(f.loc)
	var d := {"id": f.id, "titulo": f.titulo, "genero": f.genero, "genero2": f.genero2, "ano": m.ano(), "iso": l.get("iso", f.pais), "pais": f.pais, "epoca": f.epoca, "tema": f.temas[0] if f.temas.size() else "", "visual": l.get("visual", "cidade"), "loc": f.loc,
		"real": false, "estudio": m.estudio.nome, "nomes": [], "fama": 0.0, "ficha": [], "selos": []}
	d.objeto = f.get("objeto", "")
	d.parte = int(f.get("parte", 1))
	var ps: Array = f.papeis.duplicate()
	ps.sort_custom(func(a, b): return (a.peso + (0.5 if a.nome_cartaz else 0.0)) > (b.peso + (0.5 if b.nome_cartaz else 0.0)))
	d.pers = []
	d.mirim = Mirins.tem(f)
	for p in ps.slice(0, 6):
		var fi := {}
		if p.ator != "":
			var q := m.pessoa(p.ator)
			if q.get("ficticio", false): fi = Figurino.ficticia(q, m.ano())
		d.pers.append(Figurino.personagem(p, d, hash(f.id), fi).merged({"nome": p.nome}))
		if fi: d.pers[-1].op.idade = Figurino.idade(m.pessoa(p.ator), m.ano0 + int(f.get("filmado", m.semana)) / 52)
	for p in ps:
		if p.ator == "": continue
		if p.nome_cartaz or p.peso >= 0.4: d.nomes.append(m.pessoa(p.ator).nome)
		d.fama = maxf(d.fama, m.fama(p.ator) * (1.0 if p.peso >= 0.6 else 0.6))
	if f.equipe.direcao.id != "": d.ficha.append(["Um filme de", m.pessoa(f.equipe.direcao.id).nome])
	var k := 0
	for p in ps:
		if p.ator != "":
			d.ficha.append(["com" if k == 0 else "", m.pessoa(p.ator).nome])
			k += 1
	for q in [["música", "musica"], ["fotografia", "fotografia"], ["montagem", "montagem"]]:
		if f.equipe[q[1]].id != "": d.ficha.append([q[0], m.pessoa(f.equipe[q[1]].id).nome])
	d.ficha.append(["roteiro", m.pessoa(f.get("autor", "")).get("nome", "")])
	d.ficha.append(["produção", m.estudio.nome])
	d.ficha = d.ficha.filter(func(x): return x[1] != "")
	for p in f.premios:
		if d.selos.size() < 3: d.selos.append("%s|%s|%d" % [Banco.categorias.get(p[1], "Melhor filme"), p[0], int(p[2])])
	d.estreia = "%s nos cinemas" % String(m.data_txt(f.data)).left(-8) if f.data >= 0 and f.lancado < 0 else ("Em cartaz" if f.fase == "cartaz" else "Em breve")
	return d


## Filme de outra casa: sem gente identificável, só paisagem, símbolo, silhueta e letra.
static func dados_obra(m: Mundo, o: Dictionary) -> Dictionary:
	var d := {"id": o.id, "titulo": o.titulo, "genero": o.genero, "genero2": o.get("genero2", ""), "ano": o.ano, "iso": o.pais, "pais": o.pais, "epoca": "atual", "tema": "", "visual": "", "real": true, "estudio": o.get("estudio", ""), "nomes": [], "fama": 50.0, "ficha": [], "selos": [], "estreia": ""}
	for a in o.elenco:
		if a and m.pessoa(a).get("nome", ""): d.nomes.append(m.pessoa(a).nome)
		if d.nomes.size() == 3: break
	if o.get("diretor", "") != "": d.ficha.append(["Criação" if o.get("serie", false) else "Um filme de", m.pessoa(o.diretor).nome])
	if d.estudio != "": d.ficha.append(["produção", d.estudio])
	d.pers = [Figurino.personagem({"nome": o.titulo, "sexo": "F" if hash(o.id) % 5 < 2 else "M", "idade_min": 28, "idade_max": 40}, d, hash(o.id))]
	if o.get("anterior", false) and o.elenco:
		var pessoa := m.pessoa(o.elenco[0])
		if pessoa.get("ficticio", false):
			var idade := Figurino.idade(pessoa, o.ano)
			d.pers = [Figurino.personagem({"nome": o.papel, "sexo": pessoa.sexo, "idade_min": idade, "idade_max": idade}, d, hash(o.id), Figurino.ficticia(pessoa, o.ano))]
	return d


## A ficha da capa de qualquer obra: a do jogador, se já existe, ou a sugerida, sempre a mesma.
static func de(m: Mundo, o: Dictionary) -> Dictionary:
	if o.has("papeis"):
		if not o.capa.is_empty(): return o.capa
		var d := dados(m, o)
		var saga := Franquias.capa(m, o, d)
		return saga if saga else sugerir(d, hash(o.id))
	if m.filmes.has(o.id): return de(m, m.filmes[o.id])
	# Filme inventado pela temporada: tem direito a todas as composições, com personagens inventados.
	if not o.get("real", true) and not o.get("serie", false) and not o.has("i") and o.get("semana_abs", -1) >= 0: return sugerir(dados_temporada(m, o), hash([o.id, o.titulo]))
	return AcervoArte.catalogo(dados_obra(m, o), o)


static func dados_temporada(m: Mundo, o: Dictionary) -> Dictionary:
	var d := dados_obra(m, o)
	var h := absi(hash([o.id, "temporada"]))
	var l: Dictionary = Banco.locacoes[h % Banco.locacoes.size()]
	d.merge({"real": false, "parte": int(o.get("parte", 1)), "objeto": "", "loc": l.id, "visual": l.get("visual", "cidade"), "iso": l.get("iso", o.pais), "fama": m.fama(o.elenco[0]) if o.elenco else 0.0, "mirim": false}, true)
	d.estreia = "%s nos cinemas" % String(m.data_txt(o.semana_abs)).left(-8) if o.semana_abs > m.semana else "Em cartaz"
	d.pers = []
	for i in 4 + h % 3:
		var mulher := (h >> i) % 2 == 0
		var idade := 22 + (h / (7 + i * 3)) % 38
		var p := {"nome": o.titulo + str(i), "sexo": "F" if mulher else "M", "idade_min": idade, "idade_max": idade + 4, "tipo": ""}
		d.pers.append(Figurino.personagem(p, d, hash([o.id, "gente"])).merged({"nome": p.nome}))
	return d


# ---------------------------------------------------------------- sugestão

static func _peso(r: RandomNumberGenerator, d: Dictionary) -> String:
	return Fisico.pesado(r, d)


static func _um(r: RandomNumberGenerator, l: Array) -> Variant:
	return l[r.randi() % l.size()]


static func estilos(ano: int) -> Array:
	ano = clampi(ano, 1920, 2027)
	return Banco.capas.estilos.filter(func(x): return ano >= x.de and ano <= x.ate)


## Escolas de cinema que usam a composição, de preferência no gênero e no ano do filme.
static func _escolas_reais(comp: String, g: String, ano: int) -> Array:
	var v: Array = Banco.capas.estilos.filter(func(x): return x.has("real") and x.comp.has(comp))
	for f in [func(x): return ano >= x.de and ano <= x.ate, func(x): return g in x.gen]:
		var q := v.filter(f)
		if q.size(): v = q
	return v


## Quanto um estilo combina com o filme: escolas de um país valem mais para filme de lá e raramente aparecem fora.
static func _peso_estilo(x: Dictionary, d: Dictionary) -> float:
	if not x.has("pal"): return 3.0
	if x.has("gen") and d.genero not in x.gen: return 0.0
	if not x.has("iso"): return 1.2 * float(x.get("peso", 1.0))
	return 2.4 if d.iso in x.iso or d.pais in x.iso else 0.15


static func escola(e: Dictionary) -> Dictionary:
	if e.get("escola", "") == "": return {}
	for x in Banco.capas.estilos: if x.nome == e.escola: return x
	return {}


## A paleta, a letra ou o cenário é da escola que a capa segue?
static func _da_escola(e: Dictionary, k: String, q: String) -> bool:
	return e.get(q, "") in escola(e).get(k, [])


## Lista de nomes de uma tabela que combinam com o gênero e já existiam no ano. ig e ia são as posições do gênero e do ano na linha.
static func combinam(tab: Dictionary, g: String, ano: int, ig: int, ia: int) -> Array:
	var v := []
	ano = clampi(ano, 1920, 2027)
	for k in tab:
		if ano < int(tab[k][ia]) or ano > int(tab[k][ia + 1]): continue
		if ig < 0 or g in tab[k][ig]: v.append(k)
	return v


static func fundos_de(d: Dictionary) -> Array:
	var C: Dictionary = Banco.capas
	var v := []
	if C.epocas.has(d.epoca): v.append_array(C.epocas[d.epoca][0])
	if d.visual != "" and d.epoca not in ["espaco", "fabula"]: v.append_array(C.visuais.get(d.visual, []))
	v.append_array(C.tema_fundo.get(d.tema, []))
	if marco(d): v.append_array(["postal_" + d.loc, "postal_" + d.loc])
	return v


const ANO_EPOCA := {"antiguidade": 0, "medieval": 1200, "colonial": 1700, "sec19": 1870, "guerra1": 1916, "entreguerras": 1930, "guerra2": 1943, "anos50": 1955, "anos70": 1975, "anos80": 1985}


## O cartão-postal do lugar da história serve de fundo quando o marco já existia na época contada.
static func marco(d: Dictionary) -> bool:
	if d.get("loc", "") == "" or d.epoca in ["espaco", "fabula", "antiguidade", "medieval", "futuro"]: return false
	return Postal.LUGARES.has(d.loc) and Postal.existe(d.loc, ANO_EPOCA.get(d.epoca, d.get("ano", 2027)))


static func motivos_de(d: Dictionary) -> Array:
	var C: Dictionary = Banco.capas
	var v: Array = C.temas.get(d.tema, []).duplicate()
	if C.epocas.has(d.epoca): v.append_array(C.epocas[d.epoca][1])
	return v


static func sugerir(d: Dictionary, semente: int, comp := "", estilo := {}) -> Dictionary:
	var C: Dictionary = Banco.capas
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var g: String = d.genero
	var G: Dictionary = C.generos[g]
	var ano := clampi(d.ano, 1920, 2027)
	var e := Capa.vazia()
	var es: Dictionary = estilo
	if es.is_empty() or es.has("familia"):
		var l := estilos(ano)
		if es.get("familia", "") == "cinema": l = l.filter(func(x): return x.has("real") and g in x.gen)
		var pe := {}
		for i in l.size(): pe[str(i)] = _peso_estilo(l[i], d)
		es = l[int(_peso(r, pe))] if l.size() else C.estilos[-1]
	e.semente = r.randi() & 0xffffff
	e.pers = d.pers
	e.titulo = d.titulo
	if es.has("pal"): e.escola = es.nome
	# composição
	if comp == "":
		var pesos := {}
		for k in C.composicoes:
			var q: Array = C.composicoes[k]
			if q.size() > 3 and ano < int(q[3]): continue
			if int(q[1]) > d.pers.size(): continue
			if d.get("mirim", false) and not Mirins.capa_cabe(k): continue
			if d.real and q[2] not in ["conceito", "longe"]: continue
			var p := float(G.comp.get(k, 0)) * (0.0 if es.has("real") else (0.12 if es.has("pal") else 1.0)) + float(es.comp.get(k, 0)) * (2.0 if es.has("pal") else 0.8)
			if d.real: p = maxf(p, 1.0)
			if p > 0.0: pesos[k] = p
		comp = _peso(r, pesos) if pesos.size() else "motivo"
	e.comp = comp
	if CapaReal.tem(comp) and not es.has("real"):   # composição de cinema pede letra, cor e acabamento de cinema
		es = _um(r, _escolas_reais(comp, g, ano))
		e.escola = es.nome
	# paleta
	var pl := combinam(C.paletas, g, ano, 2, 3)
	if ano < 1960: pl.append_array(["pb"] if g in ["drama", "policial", "suspense"] else [])
	if pl.is_empty(): pl = combinam(C.paletas, "", ano, -1, 3)
	e.pal = _um(r, pl)
	if es.has("pal") and r.randf() < 0.8:
		var ps: Array = es.pal.filter(func(x): return x in pl)
		e.pal = _um(r, ps if ps.size() and r.randf() < 0.7 else es.pal)
	elif r.randf() < 0.1 and e.pal not in ["pb", "pb_vermelho"]: e.cores = Capa.harmonia(r)
	# cenário
	var proprios := fundos_de(d)
	var grupos := {"genero": 5, "estilo": 3 if not es.has("pal") else 9}
	if proprios.size(): grupos["proprio"] = 7
	if C.paises.has(d.iso) and d.epoca not in ["espaco", "futuro"]: grupos["pais"] = 2 if g not in ["historico", "fantasia"] else 5
	match _peso(r, grupos):
		"proprio": e.fundo = _um(r, proprios)
		"pais": e.fundo = _um(r, C.paises[d.iso])
		"estilo": e.fundo = _um(r, es.fundo)
		_: e.fundo = _um(r, G.fundo)
	if comp in ["gigante", "meio", "perfis"] and r.randf() < 0.6: e.fundo = "liso"
	if comp in ["motivo", "letras"] and r.randf() < 0.55: e.fundo = _um(r, ["liso", "claro", "raios", "formas", "claro", "papel"] if g not in ["terror", "suspense", "policial"] else ["liso", "liso", "claro", "espiral", "rua"])
	if comp in ["silhueta", "vista", "exposicao", "janela", "epico", "porta", "circulo"] and e.fundo in ["liso", "claro", "formas", "listras", "leque", "papel", "mapa", "flores", "janela", "espiral"]:
		var abertos: Array = (proprios + G.fundo).filter(func(x): return x not in ["liso", "claro", "formas", "listras", "leque", "papel", "mapa", "flores", "janela", "espiral", "raios"])
		e.fundo = _um(r, abertos) if abertos.size() else "montanhas"
	e.h = r.randf_range(1.78, 2.05)
	# letra
	var fs := combinam(C.fontes, g, ano, 1, 2)
	e.fonte = _um(r, fs) if fs.size() else "LeagueGothic"
	if es.has("fonte") and r.randf() < 0.8:
		var fe: Array = es.fonte.filter(func(x): return x in fs)
		e.fonte = _um(r, fe if fe.size() and r.randf() < 0.6 else es.fonte)
	if CapaReal.tem(comp): e.fonte = _um(r, es.fonte)
	var fm: Array = C.formato_genero[g]
	e.fmt = _um(r, fm)
	if e.fonte.get_slice(":", 0) in ["Pacifico", "GreatVibes", "Caveat", "Parisienne", "MarckScript", "Lobster", "KaushanScript"] and e.fmt in ["pequeno", "vertical", "bloco"]: e.fmt = "linha"
	if e.fonte.get_slice(":", 0) in ["UnifrakturCookBold", "Creepster", "MetalMania"] and e.fmt == "pequeno": e.fmt = "bloco"
	if d.titulo.length() > 24 and e.fmt in ["linha", "vertical", "arco"]: e.fmt = "bloco"
	var ef: Array = C.efeito_genero[g].filter(func(x): return ano >= int(C.efeitos[x][1]) and ano <= int(C.efeitos[x][2]))
	var ef2 := ef.filter(func(x): return x in es.efeito)
	e.efeito = _um(r, ef2 if ef2.size() and r.randf() < 0.75 else (ef if ef.size() else ["liso"]))
	if CapaReal.tem(comp) or (es.has("pal") and r.randf() < 0.8): e.efeito = _um(r, es.efeito)
	if e.fonte in ["Monoton"] and e.efeito in ["contorno", "neon", "vazado", "extrusao"]: e.efeito = "liso"
	if e.fmt == "pequeno" and e.efeito not in ["liso", "ouro", "sombra"]: e.efeito = "liso"
	# tratamento, textura e moldura da época
	e.trato = _um(r, es.trato)
	if e.pal in ["pb", "pb_vermelho"]: e.trato = "pb"
	_filma(e, d, r)
	e.textura = _um(r, es.textura)
	e.moldura = _um(r, es.moldura)
	if CapaReal.tem(comp) and ano >= 1988:   # papel novo: sem dobra, sem amarelado, sem friso de época
		if e.textura not in ["nenhuma", "grao"]: e.textura = "grao"
		if e.moldura != "preta": e.moldura = "nenhuma"
	if es.has("tecnica") and r.randf() < 0.55: e.tecnica = _um(r, es.tecnica)
	elif not es.has("pal") and r.randf() < 0.07: e.tecnica = _um(r, ["gravura", "aquarela", "chapada", "papel"].filter(func(x): return Impressao.NOMES.has(x)))
	if e.tecnica != "" and e.textura in ["pontos", "tramas"]: e.textura = "nenhuma"
	e.lado = 1.0 if r.randf() < 0.5 else -1.0
	# lugar do título
	match comp:
		"corpo": e.ty = 0.86 if r.randf() < 0.6 else 0.18
		"linha": e.ty = 0.2 if r.randf() < 0.5 else 0.87
		"silhueta", "vista": e.ty = r.randf_range(0.17, 0.26) if r.randf() < 0.7 else 0.8
		"letras":
			e.ty = 0.46
			e.tam = 1.05
			if e.fmt in ["pequeno", "vertical"]: e.fmt = "bloco"
		"exposicao", "perfis": e.ty = 0.84
		"epico", "porta", "sombra", "circulo": e.ty = 0.82
		"frente":
			e.ty = 0.2
			if e.fmt in ["pequeno", "vertical", "arco", "caixa"]: e.fmt = "bloco"
		"olhos": e.ty = 0.7 if r.randf() < 0.75 else 0.17
		"rasgo": e.ty = 0.72
		"carta":
			e.ty = 0.5
			if e.fmt in ["vertical", "escada", "arco"]: e.fmt = "bloco"
		"janela":
			e.ty = 0.47
			e.tam = 1.05
			e.fmt = "bloco" if d.titulo.length() > 9 or r.randf() < 0.5 else "vertical"
		"meio":
			if e.fmt == "vertical" or (r.randf() < 0.35 and d.titulo.length() < 18): e.fmt = "vertical"
			else: e.ty = 0.82
		_: e.ty = 0.82
	if comp in LARGAS and e.fmt in ["pilha", "escada", "vertical", "pequeno"]: e.fmt = "bloco"
	if e.fmt == "vertical" and comp not in ["meio", "gigante", "motivo", "solo"]: e.fmt = "bloco"
	_ideia(e, d, r)
	if comp == "janela" and e.fonte.get_slice(":", 0) in FINAS: e.fonte = _um(r, ["Anton", "LeagueGothic", "AbrilFatface", "Ultra"])
	_ilumina(e, d, r, ano)
	# símbolo
	var ms: Array = motivos_de(d) + G.motivo
	if comp == "motivo":
		e.motivo = _um(r, ms)
		e.mt = r.randf_range(1.0, 1.5)
		e.my = r.randf_range(1.05, 1.25)
		e.mc = 3 if r.randf() < 0.65 else (0 if e.fundo in Capa.CLAROS else 2)
		if r.randf() < 0.25 and e.fmt != "vertical":
			e.ty = 0.2
			e.my = 1.75
	elif comp == "quadrinhos": e.motivo = _um(r, ms)
	elif comp == "silhueta" and r.randf() < 0.35: # figura diante de um grande disco
		e.motivo = _um(r, ["sol", "lua"])
		e.mt = r.randf_range(1.15, 1.6)
		e.my = e.h - r.randf_range(0.25, 0.6)
		e.mc = 3 if r.randf() < 0.7 else 2
	elif comp in ["solo", "corpo"] and e.fundo in ["liso", "claro", "raios", "papel"] and r.randf() < 0.3:
		e.motivo = _um(r, ["sol", "lua", "engrenagem", "estrela"])
		e.mt = 1.5
		e.my = 1.0
	# textos
	e.nomes = d.nomes.slice(0, 3 if r.randf() < 0.6 else 2)
	e.fonte2 = _um(r, ["LeagueGothic", "LeagueGothic", "BebasNeue", "LibreFranklin:wght=600"])
	e.frase = _um(r, C.frases[g]) if r.randf() < (0.7 if not d.real else 0.0) else ""
	if comp == "carta" or comp in CapaIdeias.SEM_FRASE or comp in CapaAutor.SEM_FRASE: e.frase = ""
	if comp in CapaIdeias.SEM_NOMES or comp in CapaAutor2.SEM_NOMES: e.nomes = []
	e.ficha = d.ficha if comp not in CapaAutor.SEM_FICHA else []
	e.estreia = d.estreia if comp not in CapaAutor.SEM_FICHA else ""
	e.estudio = d.estudio
	e.selos = d.selos.duplicate()
	return e


## Troca o cenário desenhado pela paisagem de cinema: sempre nas composições de cinema, às vezes nas outras.
static func _filma(e: Dictionary, d: Dictionary, r: RandomNumberGenerator) -> void:
	var real := CapaReal.tem(e.comp)
	if e.fundo.begins_with("filme_") or (e.comp in ["real_fotograma", "real_imensidao", "real_horizonte"] and e.fundo.begins_with("postal_")): return
	if not real and (e.trato not in ["cinema", "natural", "pintura", "pb"] or r.randf() < 0.45 or e.comp in CapaIdeias.LISAS or not Paisagem.DE.has(e.fundo)): return
	e.fundo = _um(r, Paisagem.DE[e.fundo]) if Paisagem.DE.has(e.fundo) else _um(r, Paisagem.DE_GENERO[d.genero])


## Arruma título, símbolo e textos das composições de CapaIdeias e de CapaReal.
static func _ideia(e: Dictionary, d: Dictionary, r: RandomNumberGenerator) -> void:
	if CapaReal.tem(e.comp):
		var z: Array = CapaReal.TITULO[e.comp]
		e.ty = z[0]
		if e.fmt not in ["bloco", "linha", "pequeno"]: e.fmt = z[2]
		e.motivo = ""
		if e.luz == "nenhuma" or (e.luz == "estudio" and e.comp != "real_branco"): e.luz = "cinema"
		return
	if CapaAutor.tem(e.comp):
		var z: Array = CapaAutor.TITULO[e.comp]
		e.ty = z[0]
		if e.fmt not in ["bloco", "linha", "pequeno"] or (e.fmt == "pequeno" and e.comp not in ["au_geometria", "au_passos"]): e.fmt = z[2]
		if e.comp in CapaAutor.SEM_FRASE: e.frase = ""
		if e.comp in CapaAutor.COM_MOTIVO:
			var ms: Array = motivos_de(d) + Banco.capas.generos[d.genero].motivo
			e.motivo = _um(r, ms)
		else: e.motivo = ""
		e.clima = ""
		if e.comp in CapaAutor.LISAS and e.moldura not in ["nenhuma", "fina", "branca"]: e.moldura = "nenhuma"
		if e.comp in ["au_borda", "au_ingresso", "au_passaporte", "au_planta", "au_revista"]: e.moldura = "nenhuma"
		if e.comp == "au_borda": e.tam = 0.78
		if e.comp == "au_letreiro":
			e.efeito = _um(r, ["neon", "aceso", "neon", "sombra"])
			e.cor_t = 2
			if e.fonte.get_slice(":", 0) in FINAS: e.fonte = _um(r, ["Lobster", "BebasNeue", "Righteous", "Limelight"])
		elif e.comp == "au_quadro": e.efeito = "liso"
		elif e.comp == "au_revista" and e.fonte.get_slice(":", 0) in FINAS: e.fonte = _um(r, ["Anton", "AbrilFatface", "BebasNeue"])
		if e.tecnica != "" and e.comp in ["au_termica", "au_passaporte", "au_vitral", "au_linhas", "au_palavras", "au_planta", "au_retrovisor"]: e.tecnica = ""
		return
	if not CapaIdeias.tem(e.comp): return
	var q: Array = CapaIdeias.TITULO[e.comp]
	e.ty = q[0]
	if q[2] == "linha" or e.fmt not in ["bloco", "linha"]: e.fmt = q[2]
	if e.comp in ["tipos", "repete"]: e.efeito = "liso"
	if e.comp in CapaIdeias.SEM_FRASE: e.frase = ""
	if e.comp in CapaIdeias.SEM_NOMES: e.nomes = []
	if e.comp == "repete" and e.fonte.get_slice(":", 0) in FINAS: e.fonte = _um(r, ["Anton", "BebasNeue", "AbrilFatface"])
	if e.comp == "tipos" and e.motivo == "": e.motivo = _um(r, motivos_de(d) + Banco.capas.generos[d.genero].motivo)
	if e.comp in CapaIdeias.COM_MOTIVO and (e.motivo == "" or (e.comp == "dentro" and e.motivo not in CapaIdeias.SOLIDOS)):
		var v: Array = motivos_de(d) + Banco.capas.generos[d.genero].motivo
		if e.comp == "dentro": v = v.filter(func(x): return x in CapaIdeias.SOLIDOS)
		e.motivo = _um(r, v if v.size() else ["estrela", "coracao", "lua"])
	elif e.comp not in CapaIdeias.COM_MOTIVO and e.comp != "tipos": e.motivo = ""


## Luz do elenco e o que passa na frente da lente, conforme o gênero, a década e o cenário.
static func _ilumina(e: Dictionary, d: Dictionary, r: RandomNumberGenerator, ano: int) -> void:
	var g: String = d.genero
	var l := {"cinema": 6, "contra": 2, "estudio": 2}
	if g in ["terror", "suspense", "policial"]: l.merge({"baixo": 4 if g == "terror" else 1, "cinema": 8, "estudio": 0}, true)
	elif g in ["romance", "drama", "historico"]: l.merge({"contra": 5}, true)
	elif g in ["comedia", "musical"]: l.merge({"estudio": 7, "cinema": 2}, true)
	if ano >= 1980 and g in ["ficcao", "acao", "musical", "terror"]: l["neon"] = 4
	if ano < 1935: l.merge({"estudio": 6}, true)
	e.luz = _peso(r, l)
	var cl := {"": 4 if ano >= 1970 else 9}
	cl.merge(AR.get(g, {}))
	if AR_FUNDO.has(e.fundo): cl[AR_FUNDO[e.fundo]] = 8
	if e.fundo in ["claro", "papel", "mapa", "formas"]: cl = {"": 1}
	e.clima = _peso(r, cl)


## Na virada da semana o departamento compara fichas, sem ocupar a fila de imagens da tela.
## Só a finalista vira prova. A prancheta continua medindo cada proposta desenhada no mural.
static func melhor(m: Mundo, f: Dictionary, tentativas: int, semente: int) -> Dictionary:
	var d := dados(m, f)
	var finalista := {}
	var maior := -INF
	for i in maxi(1, tentativas):
		var e := sugerir(d, semente + i * 7919)
		var cores := Capa.cores(e)
		var base := Capa.brilho(cores[0])
		var tinta := Capa.brilho(cores[2])
		var leitura := clampf((Capa.contraste(base, tinta) - 1.5) / 6.0, 0.0, 1.0)
		if e.fmt == "pequeno" or (e.fonte.get_slice(":", 0) in FINAS and e.titulo.length() > 18): leitura *= 0.4
		var ideia := _palpite(d, e) + leitura
		if (e.comp in GRUDADAS) == (d.fama >= 40.0): ideia += 0.65
		if e.motivo != "" and e.motivo == d.objeto: ideia += 0.6
		var igual := 0.0
		for outro in m.filmes.values():
			if outro.id != f.id and outro.get("capa", {}): igual = maxf(igual, parecidas(e, outro.capa))
		ideia -= maxf(0.0, igual - 0.45) * 2.0
		if ideia > maior:
			maior = ideia
			finalista = e
	var prova := Capa.monta(finalista, 90)
	return {"capa": finalista, "nota": avaliar(m, d, finalista, prova).nota}


# ---------------------------------------------------------------- gerador

## Partes da capa que podem ser seguradas, trocadas sozinhas ou herdadas de outra capa.
const PARTES := {
	"gente": ["Personagens", ["pers", "pos", "zoom", "dx", "dy"]],
	"comp": ["Composição", ["comp", "lado", "ty", "tam", "giro", "veu", "alinhar"]],
	"fundo": ["Cenário", ["fundo", "semente", "h"]],
	"cor": ["Cores", ["pal", "cores", "trato"]],
	"letra": ["Letra", ["fonte", "fonte2", "fmt", "efeito", "cor_t"]],
	"simbolo": ["Símbolo", ["motivo", "mt", "mx", "my", "mc", "ideia_visual", "perspectiva", "mistura", "recorte"]],
	"luz": ["Luz e clima", ["luz", "clima"]],
	"fim": ["Acabamento", ["tecnica", "textura", "moldura", "escola"]],
	"texto": ["Textos", ["titulo", "nomes", "frase", "ficha", "estreia", "estudio", "selos"]]}
const ABERTOS := ["silhueta", "vista", "exposicao", "epico", "porta", "circulo", "reflexo", "colosso", "plateia", "inicial", "tv", "selo"]
const FECHADOS := ["liso", "claro", "formas", "listras", "leque", "papel", "mapa", "flores", "janela", "espiral", "raios"]


static func _herda(e: Dictionary, de_: Dictionary, partes: Array) -> void:
	for p in partes:
		for k in PARTES[p][1]:
			if de_.has(k): e[k] = de_[k].duplicate(true) if de_[k] is Dictionary or de_[k] is Array else de_[k]
			else: e.erase(k)


## Capa de uma saga: a letra, a moldura e o acabamento são os do primeiro; a cor gira e a ideia varia dentro da mesma escola.
static func da_colecao(d: Dictionary, base: Dictionary, semente: int, parte: int, laco := "") -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var es := escola(base)
	var irma: String = base.get("comp", "") if int(Banco.capas.composicoes.get(base.get("comp", ""), ["", 0, ""])[1]) <= d.pers.size() else ""
	if laco in ["derivado", "encontro"] or r.randf() < 0.35: irma = ""
	var e := sugerir(d, semente, irma, es if irma == "" or irma in es.get("comp", {}) else {})
	for k in ["fonte", "efeito", "escola", "moldura", "textura", "trato", "tecnica"] + (["fmt", "ty", "tam", "fonte2"] if e.comp == base.get("comp", "") else []):
		if base.has(k): e[k] = base[k]
	# cor do capítulo: a mesma família, girada em volta do círculo
	var c := Capa.cores(base)
	var giro := fmod((parte - 1) * 0.19 + (0.5 if laco == "derivado" else 0.0), 1.0)
	e.cores = c.map(func(x: Color) -> String:
		var y := Color.from_hsv(fposmod(x.h + giro, 1.0), x.s, x.v)
		return (y if x.s > 0.12 else x).to_html(false))
	_acerta(e, d, r)
	return e


## Desfaz combinações que não funcionam depois de misturar pedaços de capas diferentes.
static func _acerta(e: Dictionary, d: Dictionary, r: RandomNumberGenerator, presas := []) -> void:
	var C: Dictionary = Banco.capas
	if int(C.composicoes[e.comp][1]) > e.pers.size(): e.comp = "motivo"
	if e.comp == "motivo" and e.motivo == "":
		e.motivo = _um(r, motivos_de(d) + C.generos[d.genero].motivo)
		e.mt = r.randf_range(1.0, 1.5)
		e.mx = 1.0
		e.my = 1.15
	if e.fmt == "vertical" and e.comp not in ["meio", "gigante", "motivo", "solo", "janela"]: e.fmt = "bloco"
	if e.comp in LARGAS and e.fmt in ["pilha", "escada", "vertical", "pequeno"]: e.fmt = "bloco"
	if e.comp in ["letras", "janela"] and e.fmt not in ["bloco", "vertical", "pilha"]: e.fmt = "bloco"
	if e.comp == "carta" and e.fmt in ["escada", "arco"]: e.fmt = "bloco"
	_ideia(e, d, r)
	# técnica de traço enche o fundo de detalhe: a letra precisa de corpo e a frase miúda some
	if e.get("tecnica", "") in ["xilo", "gravura", "pontos", "chapada", "carvao", "mosaico", "pixels", "tapecaria", "xerox"]:
		if "texto" not in presas: e.frase = ""
		if "letra" not in presas and e.comp not in CapaIdeias.LISAS and e.efeito in ["liso", "vazado", "giz", "pontilhado", "aceso", "neon", "sombra", "fio"]: e.efeito = _um(r, ["tijolo", "contorno", "faixa"])
		if e.fmt == "pequeno" and "letra" not in presas: e.fmt = "bloco"
		if e.fonte.get_slice(":", 0) in FINAS and "letra" not in presas: e.fonte = _um(r, ["Anton", "Staatliches", "AbrilFatface", "LondrinaSolid"])
	if e.comp == "janela" and e.fonte.get_slice(":", 0) in FINAS and "letra" not in presas: e.fonte = "Anton"
	if e.comp in ABERTOS + ["janela"] and e.fundo in FECHADOS and "fundo" not in presas:
		var v: Array = (fundos_de(d) + C.generos[d.genero].fundo).filter(func(x): return x not in FECHADOS)
		e.fundo = _um(r, v) if v.size() else "montanhas"
	if e.fonte == "Monoton" and e.efeito in ["contorno", "neon", "vazado", "extrusao"]: e.efeito = "liso"
	if e.fmt == "pequeno" and e.efeito not in ["liso", "ouro", "sombra"]: e.efeito = "liso"
	if "cor" not in presas and e.pal in ["pb", "pb_vermelho"]: e.trato = "pb"
	elif "cor" not in presas and e.trato == "pb": e.trato = "cinema"


## O que dá para dizer de uma capa antes de desenhar: cores, letra e cenário do gênero, e cara da época.
static func _palpite(d: Dictionary, e: Dictionary) -> float:
	var C: Dictionary = Banco.capas
	var ano := clampi(d.ano, 1920, 2027)
	var v := 0.0
	if _da_escola(e, "pal", "pal") or d.genero in C.paletas.get(e.pal, ["", []])[2 if C.paletas.has(e.pal) else 1]: v += 1.0
	if _da_escola(e, "fonte", "fonte") or d.genero in C.fontes.get(e.fonte, ["", []])[1]: v += 1.0
	if _da_escola(e, "fundo", "fundo") or e.fundo in C.generos[d.genero].fundo or e.fundo in fundos_de(d): v += 1.0
	for x in estilos(ano): if e.comp in x.comp and (e.efeito in x.efeito or e.fundo in x.fundo):
		v += 1.0
		break
	return v - (0.8 if e.get("escola", "") != "" else 0.0)


## Uma leva de propostas bem diferentes entre si. op: estilo (ficha do estilo), comp (composição fixa), base (capa de onde vêm as
## partes presas), segura (nomes das partes), olho (nível do departamento, que joga fora as mais fracas). Devolve [{e, txt}].
static func leva(d: Dictionary, semente: int, quantas: int, op := {}) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var base: Dictionary = op.get("base", {})
	var presas: Array = op.get("segura", []) if base else []
	var comp: String = op.get("comp", "")
	if "comp" in presas: comp = base.comp
	if comp != "" and int(Banco.capas.composicoes[comp][1]) > d.pers.size(): comp = ""
	var c := []
	for i in quantas * 5:
		var e := sugerir(d, r.randi(), comp, op.get("estilo", {}))
		_herda(e, base, presas)
		if op.get("tecnica", "") != "": e.tecnica = op.tecnica
		_acerta(e, d, r, presas)
		_herda(e, base, presas)
		c.append([e, 0.0, _palpite(d, e)])
	c.sort_custom(func(a, b): return a[2] > b[2])
	c.resize(int(quantas * (5.0 - 0.55 * clampi(op.get("olho", 1), 1, 5))))
	# cada escolhida é a que menos lembra as que já estão na parede
	var v := []
	var q: Array = c.pop_front()
	while true:
		v.append({"e": q[0], "txt": conceito(q[0])})
		if v.size() >= quantas or c.is_empty(): break
		var melhor := 0
		for i in c.size():
			c[i][1] = maxf(c[i][1], parecidas(c[i][0], q[0])) + (0.06 if c[i][0].comp == q[0].comp else 0.0)
			if c[i][1] - c[i][2] * 0.02 < c[melhor][1] - c[melhor][2] * 0.02: melhor = i
		q = c.pop_at(melhor)
	return v


## Variações de uma capa: cada uma troca uma ou duas partes e diz o que trocou.
static func variacoes(d: Dictionary, base: Dictionary, semente: int, quantas: int, op := {}) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var roda := [["cor"], ["letra"], ["fundo"], ["comp"], ["cor", "letra"], ["simbolo"], ["fundo", "cor"], ["fim", "cor"], ["comp", "letra"], ["letra", "fundo"]]
	var livres: Array = roda.filter(func(x): return x.all(func(p): return p not in op.get("segura", [])))
	if livres.is_empty(): return [{"e": base.duplicate(true), "txt": "Libere uma camada para variar"}]
	var v := [{"e": base.duplicate(true), "txt": "a original"}]
	var i := 0
	while v.size() < quantas and i < quantas * 6:
		var partes: Array = livres[i % livres.size()]
		i += 1
		if partes == ["simbolo"] and base.motivo == "": continue
		var novo := sugerir(d, r.randi(), "" if "comp" in partes else base.comp, op.get("estilo", {}))
		var e := base.duplicate()
		e.erase("chave")
		_herda(e, novo, partes)
		if "simbolo" in partes and e.motivo == "": e.motivo = _um(r, motivos_de(d) + Banco.capas.generos[d.genero].motivo)
		if "comp" in partes: e.erase("pos")
		_acerta(e, d, r, PARTES.keys().filter(func(p): return p not in partes))
		_herda(e, base, op.get("segura", []))
		if v.any(func(x): return _mesma(x.e, e)): continue
		v.append({"e": e, "txt": "mudou: " + ", ".join(partes.map(func(p): return PARTES[p][0].to_lower()))})
	return v


## Filhas de duas capas: cada parte vem de uma ou da outra.
static func mistura(d: Dictionary, a: Dictionary, b: Dictionary, semente: int, quantas: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var v := []
	var ks := ["comp", "fundo", "cor", "letra", "simbolo", "fim"]
	for i in quantas * 6:
		if v.size() >= quantas: break
		var e := a.duplicate()
		var veio := ks.filter(func(_k): return r.randf() < 0.5)
		if veio.is_empty() or veio.size() == ks.size(): continue
		_herda(e, b, veio)
		if "comp" in veio: _herda(e, b, ["gente"])
		_acerta(e, d, r)
		if _mesma(e, a) or _mesma(e, b) or v.any(func(x): return _mesma(x.e, e)): continue
		v.append({"e": e, "txt": "da segunda: " + ", ".join(veio.map(func(k): return PARTES[k][0].to_lower()))})
	return v


static func _mesma(a: Dictionary, b: Dictionary) -> bool:
	return ["comp", "fundo", "pal", "fonte", "fmt", "efeito", "motivo", "trato", "textura", "moldura", "tecnica"].all(func(k): return a.get(k, "") == b.get(k, ""))


## A capa em poucas palavras: composição, cenário ou símbolo, e paleta.
static func conceito(e: Dictionary) -> String:
	if e.comp == "motivo" and e.get("ideia_visual", "") in Capa.Ensaio.NOMES:
		return "%s · %s" % [Capa.Ensaio.NOMES[e.ideia_visual], Motivos.TODOS.get(e.motivo, "símbolo").to_lower()]
	var C: Dictionary = Banco.capas
	var v := [C.composicoes[e.comp][0]]
	if CapaReal.tem(e.comp):
		var n := String(v[0])
		if n.begins_with("Cinema: "):   # traduz inteiro antes de tirar o começo: a chave do idioma é a frase toda
			n = Fala.t(n)
			n = n.substr(n.find(": ") + 2)
		v = [n.left(1).to_upper() + n.substr(1)] + ([String(e.escola).to_lower()] if e.get("escola", "") != "" else [])
	elif e.get("escola", "") != "": v = [e.escola, C.composicoes[e.comp][0].to_lower()]
	if e.comp in ["motivo", "quadrinhos"] and e.motivo != "": v.append(Motivos.TODOS.get(e.motivo, "").to_lower())
	elif e.fundo not in ["liso", "claro"] and e.comp != "tiras": v.append(Fundos.nome(e.fundo))
	v.append(C.paletas[e.pal][0].to_lower() if e.cores.size() != 4 else "cores próprias")
	if e.get("tecnica", "") != "": v.append(String(Impressao.NOMES[e.tecnica]).to_lower())
	return ", ".join(v)


## Capa avulsa, sem filme: título, gênero, ano, lugar e época inventados na hora. Serve para brincar e para testar ideias.
static func avulsa(m: Mundo, o: Dictionary) -> Dictionary:
	var l := Banco.locacao(o.get("loc", "")) if o.get("loc", "") != "" else {}
	var d := {"id": "avulsa", "titulo": o.titulo, "genero": o.genero, "genero2": "", "ano": o.ano, "iso": l.get("iso", o.get("iso", m.estudio.pais)), "pais": m.estudio.pais, "epoca": o.get("epoca", "atual"), "tema": o.get("tema", ""),
		"loc": o.get("loc", ""), "visual": l.get("visual", ""), "real": false, "estudio": m.estudio.nome, "nomes": [], "fama": 0.0, "ficha": [["produção", m.estudio.nome]], "selos": [], "estreia": "Em breve", "pers": []}
	for i in 6:
		var p := {"nome": "Personagem %d" % (i + 1), "sexo": "F" if (hash([o.semente, i]) % 2 == 0) else "M", "idade_min": 24 + i * 6, "idade_max": 34 + i * 7, "tipo": ""}
		d.pers.append(Figurino.personagem(p, d, hash([o.semente, "gente"])).merged({"nome": p.nome}))
	return d


# ---------------------------------------------------------------- nota

static func _faixa(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0) * 100.0


static func parecidas(a: Dictionary, b: Dictionary) -> float:
	var t := 0.0
	for q in [["comp", 0.4], ["fundo", 0.2], ["pal", 0.25], ["fonte", 0.15]]:
		if a.get(q[0], "") == b.get(q[0], "-"): t += q[1]
	return t


## info é o que Capa.monta devolveu. Cada item: [nome, nota, comentário].
static func avaliar(m: Mundo, d: Dictionary, e: Dictionary, info: Dictionary) -> Dictionary:
	var C: Dictionary = Banco.capas
	var g: String = d.genero
	var G: Dictionary = C.generos[g]
	var v := []
	# 1. leitura do título
	var con: float = info.get("contraste", 1.0)
	var letra: float = info.get("letra", 0.1)
	var fbase: String = e.fonte.get_slice(":", 0)
	var lido := (_faixa(con, 1.25, 6.5) * 0.55 + _faixa(letra, 0.045, 0.3) * 0.45) * float(DIFICEIS.get(fbase, 1.0))
	var tx := "O título se lê do outro lado da rua."
	if con < 3.5: tx = "O título se perde no fundo. Mude a cor da letra ou reforce o véu."
	elif letra < 0.1: tx = "O título está pequeno: some quando a capa vira miniatura."
	elif DIFICEIS.get(fbase, 1.0) < 0.85: tx = "A letra é bonita, mas custa a ser lida de longe."
	elif lido < 75: tx = "Dá para ler, mas o título ainda não manda na capa."
	v.append(["Leitura", lido, tx])
	# 2. impacto: o que sobra da capa vista de longe
	var vi: Array = info.get("vista", [0.2, 0.05, 0.1])
	var im := 14.0 + _faixa(vi[0], 0.09, 0.27) * 0.42 + _faixa(vi[1], 0.01, 0.095) * 0.22 + _faixa(vi[2], 0.03, 0.2) * 0.26
	tx = "Salta aos olhos no meio de uma parede cheia."
	if im < 78:
		if _faixa(vi[0], 0.09, 0.27) < 45: tx = "Vista de longe vira uma mancha só. Falta claro contra escuro."
		elif _faixa(vi[2], 0.03, 0.2) < 35: tx = "O centro não se separa das bordas: nada chama primeiro."
		elif _faixa(vi[1], 0.01, 0.095) < 35: tx = "As cores são parecidas demais entre si."
		else: tx = "Prende o olhar, mas não para ninguém na calçada."
	v.append(["Impacto", clampf(im, 5, 100), tx])
	# 3. cara do gênero
	var pf := fundos_de(d)
	var pg := [100.0 if g in C.paletas.get(e.pal, ["", [], []])[2] or e.cores.size() == 4 else (90.0 if _da_escola(e, "pal", "pal") else 35.0), 100.0 if g in C.fontes.get(e.fonte, ["", []])[1] else (90.0 if _da_escola(e, "fonte", "fonte") else 35.0),
		100.0 if e.fundo in G.fundo or e.fundo in Paisagem.DE_GENERO.get(g, []) or _da_escola(e, "fundo", "fundo") or e.fundo in pf else (60.0 if e.fundo in ["liso", "claro"] or e.fundo in C.paises.get(d.iso, []) else 30.0)]
	if e.motivo != "": pg.append(100.0 if e.motivo in G.motivo or e.motivo in motivos_de(d) else 50.0)
	var s := 0.0
	for x in pg: s += x
	s /= pg.size()
	tx = "Quem bate o olho já sabe que é %s." % Banco.genero(g).to_lower()
	if pg[0] < 50 and pg[0] <= pg[1]: tx = "As cores prometem outro gênero."
	elif pg[1] < 50: tx = "A letra tem cara de outro tipo de filme."
	elif pg[2] < 50: tx = "O cenário não conversa com a história."
	v.append(["Gênero", s, tx])
	# 4. composição
	var co := 82.0
	tx = "O olhar entra e sai no lugar certo."
	var t := Capa.area_titulo(e, info.get("titulo", Rect2()))
	var tapa := 0.0
	var fora := 0.0
	for q in info.get("rostos", []):
		if q.size.x < 0.25: continue
		tapa = maxf(tapa, t.intersection(q).get_area() / maxf(q.get_area(), 0.01))
		var c: Vector2 = q.get_center()
		if e.comp not in ["gigante", "meio", "real_penumbra", "real_olhos"] and (c.x < 0.1 or c.x > 1.9 or c.y < 0.1 or c.y > 2.6): fora = 1.0
	var bate := 0.0
	if e.motivo != "" and e.comp in ["motivo", "vista"]:
		var mo := Rect2(Vector2(e.mx, e.my) - Vector2.ONE * e.mt * 0.38, Vector2.ONE * e.mt * 0.76)
		bate = t.intersection(mo).get_area() / maxf(minf(mo.get_area(), t.get_area()), 0.01)
	co -= tapa * 90.0 + fora * 30.0 + bate * 45.0
	var peso: int = info.get("rostos", []).size() + (2 if e.motivo != "" else 0) + e.selos.size() + (1 if e.frase != "" else 0) + (1 if e.efeito not in ["liso", "sombra"] else 0)
	if peso > 7: co -= (peso - 7) * 7.0
	if e.comp in ["vista", "letras"] and e.motivo == "" and e.textura == "nenhuma": co -= 14.0
	var sobe: bool = t.position.x < 0.02 or t.end.x > 1.98 or t.position.y < 0.03 or t.end.y > 2.97
	if sobe: co -= 28.0
	if absf(t.get_center().y - 1.5) > 0.6: co += 8.0
	if e.comp in ["exposicao", "silhueta", "motivo", "perfis"] and tapa < 0.05: co += 5.0
	if sobe: tx = "O título está saindo da folha."
	elif tapa > 0.18: tx = "O título cobre um rosto."
	elif bate > 0.2: tx = "O título e o símbolo brigam pelo mesmo lugar."
	elif fora > 0.0: tx = "Tem personagem cortado pela borda."
	elif peso > 7: tx = "Tem coisa demais disputando atenção."
	elif co < 78: tx = "Falta um ponto de interesse."
	v.append(["Composição", clampf(co, 5, 100), tx])
	# 5. época
	var ano: int = clampi(d.ano, 1920, 2027)
	var velho := 0.0
	var de_escola := escola(e)
	for q in [C.paletas.get(e.pal, ["", [], [], 1920, 2027]).slice(3), C.fontes.get(e.fonte, ["", [], 1920, 2027]).slice(2), C.efeitos[e.efeito].slice(1)]:
		velho += clampf(maxf(int(q[0]) - ano, ano - int(q[1])) / 18.0, 0.0, 1.0)
	var ep := 100.0 - velho * (40.0 if de_escola.is_empty() else 14.0)
	var tem := false
	for x in estilos(ano): if e.comp in x.comp and (e.efeito in x.efeito or e.fundo in x.fundo): tem = true
	if not tem: ep -= 14.0
	tx = "É a cara do que se vê nos cinemas em %d." % int(d.ano) if ep > 80 else ("Tem um jeito fora de moda, que pode ser charme ou descuido." if ep > 50 else "Parece cartaz de outra década.")
	v.append(["Época", clampf(ep, 5, 100), tx])
	# 6. elenco
	var fama: float = d.fama
	var rosto: bool = e.comp in GRUDADAS
	var el := 70.0
	if fama >= 40.0:
		el = 30.0 + (35.0 if e.nomes.size() > 0 else 0.0) + (35.0 if rosto else 12.0)
		tx = "Nome conhecido em destaque: metade da venda está feita." if e.nomes.size() > 0 and rosto else ("Falta o nome de quem leva gente ao cinema." if e.nomes.is_empty() else "O elenco é famoso e quase não aparece.")
	else:
		el = 86.0 if not rosto else 66.0
		tx = "Sem estrela no elenco, vender a ideia foi a escolha certa." if not rosto else "O público ainda não conhece estes nomes. Uma ideia forte venderia mais."
	v.append(["Elenco", el, tx])
	# 7. originalidade
	var tot := 0.0
	for k in G.comp: tot += G.comp[k]
	var cl: float = float(G.comp.get(e.comp, 0)) / maxf(tot, 1.0)
	var orig := 96.0 - cl * 150.0
	var igual := 0.0
	for x in m.filmes.values():
		if x.id != d.id and not x.capa.is_empty(): igual = maxf(igual, parecidas(e, x.capa))
	if igual > 0.45: orig -= (igual - 0.45) * 90.0
	tx = "Ninguém na sala ao lado tem um cartaz assim." if orig > 78 else ("Está parecida demais com outra capa sua." if igual > 0.6 else "Segue a receita do gênero. Seguro, mas já visto.")
	v.append(["Originalidade", clampf(orig, 5, 100), tx])
	var nota := 0.0
	var ps := [0.21, 0.18, 0.12, 0.18, 0.08, 0.1, 0.13]
	for i in v.size(): nota += v[i][1] * ps[i]
	# um defeito grave puxa a capa inteira, e os últimos pontos são os mais difíceis
	nota = lerpf(nota, minf(v[0][1], v[3][1]), 0.18)
	return {"nota": clampf(100.0 * pow(nota / 100.0, 1.3), 1, 100), "itens": v}


## O elemento de cena persiste em todos os formatos, inclusive se o título mudar.
static func ideias(d: Dictionary, base := {}, presas := []) -> Array:
	var v := []
	var objeto: String = d.get("objeto", "")
	if objeto not in Motivos.TODOS: objeto = Banco.capas.generos[d.genero].motivo[0]
	for k in Capa.Ensaio.NOMES:
		var e := Capa.vazia()
		var i := v.size()
		for j in ["pers", "titulo", "nomes", "estudio", "ficha", "selos", "estreia"]:
			e[j] = d.get(j, e[j])
		e.merge({"ideia_visual": k, "motivo": objeto, "comp": "motivo", "cores": Capa.Ensaio.PALETAS[i].duplicate(),
			"semente": hash([d.id, k]), "fonte": ["Anton", "AbrilFatface", "LeagueGothic"][i], "ty": 0.751,
			"tam": 0.86, "mt": 0.914, "my": 1.08, "cor_t": 2, "veu": 0.0}, true)
		# Mede o título antes de compor a imagem: os acentos e os créditos mudam a área livre.
		if base: _herda(e, base, presas)
		if e.comp == "motivo" and "simbolo" not in presas:
			var faixa := 0.235 if e.nomes else 0.08
			var fim := minf(1.99, Capa._titulo(e).caixa.position.y - 0.07)
			e.mt = clampf((fim - faixa) * 0.51, 0.29, 1.0)
			e.my = faixa + e.mt
		if v.any(func(x): return x.e == e): continue
		v.append({"e": e.duplicate(true), "txt": conceito(e)})
	return v


const SEGURA := Rect2(0.055, 0.08, 1.89, 2.84)
const AVISOS := {"fora": "Título fora da margem", "contraste": "Letra sem contraste", "rosto": "Letra sobre o rosto", "mini": "Letra miúda na vitrine", "repete": "Composição repetida"}


static func assinatura(e: Dictionary) -> int:
	return hash([e.comp, e.get("ideia_visual", ""), e.fundo, e.motivo, e.fmt, e.lado, e.ty > 0.5, e.get("pos", {})])


## Confere a área efetiva da letra, mesmo em escada e após o giro.
static func conferir(e: Dictionary, info: Dictionary, repetiu := false) -> Array:
	var a := Capa.area_titulo(e, info.get("titulo", Rect2()))
	var v := []
	if not SEGURA.encloses(a): v.append("fora")
	if info.get("contraste", 0) < 3.5: v.append("contraste")
	if float(info.get("letra", 0)) < _minima(e.fonte): v.append("mini")
	for q in info.get("rostos", []):
		if a.intersection(q).get_area() > 0.16 * maxf(0.001, q.get_area()):
			v.append("rosto")
			break
	if repetiu: v.append("repete")
	return v


## A vitrine de 104 px exige mais altura de fontes finas.
static func _minima(fonte: String) -> float:
	return (6.5 if fonte.get_slice(":", 0) in FINAS else 4.6) / 52.0


## Compara a tinta real sem desenhar o cenário nem montar os caminhos SVG.
## Prefere manter a letra, depois outra da mesma escola, antes de usar uma condensada.
static func _tipografia(x: Dictionary) -> void:
	var orig: String = x.fonte
	var familia: Array = escola(x).get("fonte", [])
	var melhor := -INF
	var escolha := [orig, x.fmt]
	for fonte in [orig] + familia + ["Anton", "Staatliches", "LeagueGothic"]:
		x.fonte = fonte
		for fmt in ["bloco", "linha", "pilha"]:
			x.fmt = fmt
			var t := Capa._titulo(x, false)
			if not SEGURA.encloses(t.caixa): continue
			var razao := float(t.alts.min()) / _minima(fonte)
			var pontos := minf(razao, 1.45)
			if razao >= 1.0: pontos += 1.0
			if fonte == orig: pontos += 0.26
			elif fonte in familia: pontos += 0.13
			if pontos > melhor:
				melhor = pontos
				escolha = [fonte, fmt]
	x.fonte = escolha[0]
	x.fmt = escolha[1]


## Escolhe a posição pelo espaço que o título realmente ocupa e pelo que encobriria.
static func _posicionar(x: Dictionary, rostos: Array, em_cima: bool) -> void:
	var original: float = x.ty
	var melhor := INF
	var altura := original
	for y in ([0.13, 0.21, 0.28] if em_cima else [original, 0.84, 0.76, 0.68, 0.13, 0.21, 0.28]):
		x.ty = y
		var a := Capa.area_titulo(x, Capa._titulo(x, false).caixa)
		var custo := absf(original - y) * 0.1
		if not SEGURA.encloses(a): custo += 10.0
		for rosto in rostos:
			var bate := a.intersection(rosto).get_area() / maxf(0.001, rosto.get_area())
			custo += bate + (1.0 if bate > 0.16 else 0.0)
		if x.comp in ["motivo", "vista"] and x.motivo != "":
			var simbolo := Rect2(Vector2(x.mx, x.my) - Vector2.ONE * x.mt * 0.43, Vector2.ONE * x.mt * 0.86)
			custo += a.intersection(simbolo).get_area() / maxf(0.001, a.get_area())
		if custo < melhor:
			melhor = custo
			altura = y
	x.ty = altura


## A revisão em lote só mexe em provas com alerta. A prancheta pode pedir alternativas.
static func corrigir(e: Dictionary, info: Dictionary, travas := [], repetiu := false, em_cima := false, alternativa := false) -> Dictionary:
	var avisos := conferir(e, info, repetiu)
	var x := e.duplicate(true)
	if avisos.is_empty() and not alternativa: return x
	if repetiu and "comp" not in travas: x.lado *= -1
	if avisos == ["repete"] and not alternativa: return x
	if "comp" not in travas:
		if "fora" in avisos or alternativa:
			x.giro = 0.0
			x.alinhar = ""
		if "mini" in avisos or "fora" in avisos or alternativa: x.tam = 1.0
		if "contraste" in avisos: x.veu = -1.0
	if "letra" not in travas:
		if "fora" in avisos: x.fmt = "bloco"
		if "mini" in avisos or alternativa: _tipografia(x)
		if "contraste" in avisos or alternativa:
			x.cor_t = -1
			if "contraste" in avisos and x.comp not in ["janela", "tipos"]: x.efeito = "faixa"
			elif alternativa: x.efeito = "sombra"
	if "comp" not in travas: _posicionar(x, info.get("rostos", []), em_cima)
	return x


static func formatos(ano: int) -> Dictionary:
	var v := {"cinema": ["Cinema", 2.0 / 3.0], "festival": ["Festival", 0.75]}
	if ano >= 1976: v.video = ["Vídeo doméstico", 1.0]
	if ano >= 2007: v.streaming = ["Streaming", 16.0 / 9.0]
	return v


static func familia(e: Dictionary, ano: int, iso: String, titulo: String, travas := []) -> Array:
	var v := []
	for k in formatos(ano):
		var x := e.duplicate(true)
		if "texto" not in travas:
			if not titulo.strip_edges().is_empty(): x.titulo = titulo.strip_edges()
			if k != "cinema": x.estreia = {"festival": "Em exibição", "video": "Edição para colecionadores", "streaming": "Assista agora"}[k]
		v.append({"e": x, "ano": ano, "iso": iso, "midia": k, "nome": formatos(ano)[k][0], "aspecto": formatos(ano)[k][1]})
	return v
