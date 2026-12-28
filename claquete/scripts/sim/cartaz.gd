class_name Cartaz
extends RefCounted
## O lado do cartaz que interessa ao jogo: junta os dados do filme, propõe capas com a cara do gênero e da época e dá nota ao resultado.

const GRUDADAS := ["solo", "dupla", "trio", "cabecas", "gigante", "meio", "perfis", "tiras", "quadrinhos", "corpo", "linha"]
const DIFICEIS := {"UnifrakturCookBold": 0.76, "RockSalt": 0.8, "Monoton": 0.78, "MetalMania": 0.8, "GreatVibes": 0.76, "Creepster": 0.9, "Caveat": 0.88, "Pacifico": 0.92, "PoiretOne": 0.86, "Limelight": 0.93}


# ---------------------------------------------------------------- dados

static func dados(m: Mundo, f: Dictionary) -> Dictionary:
	var l := Banco.locacao(f.loc)
	var d := {"id": f.id, "titulo": f.titulo, "genero": f.genero, "genero2": f.genero2, "ano": m.ano(), "iso": l.get("iso", f.pais), "pais": f.pais, "epoca": f.epoca, "tema": f.temas[0] if f.temas.size() else "", "visual": l.get("visual", "cidade"),
		"real": false, "estudio": m.estudio.nome, "nomes": [], "fama": 0.0, "ficha": [], "selos": []}
	var ps: Array = f.papeis.duplicate()
	ps.sort_custom(func(a, b): return (a.peso + (0.5 if a.nome_cartaz else 0.0)) > (b.peso + (0.5 if b.nome_cartaz else 0.0)))
	d.pers = []
	for p in ps.slice(0, 6):
		var fi := {}
		if p.ator != "":
			var q := m.pessoa(p.ator)
			if q.get("ficticio", false): fi = Figurino.ficticia(q)
		d.pers.append(Figurino.personagem(p, d, hash(f.id), fi).merged({"nome": p.nome}))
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
		if d.selos.size() < 3: d.selos.append("%s|%s|%d" % [p.get("nome", "Melhor filme"), p.get("cer", ""), int(p.get("ano", d.ano))])
	d.estreia = "%s nos cinemas" % String(m.data_txt(f.data)).left(-8) if f.data >= 0 and f.lancado < 0 else ("Em cartaz" if f.fase == "cartaz" else "Em breve")
	return d


## Filme de outra casa: sem gente identificável, só paisagem, símbolo, silhueta e letra.
static func dados_obra(m: Mundo, o: Dictionary) -> Dictionary:
	var d := {"id": o.id, "titulo": o.titulo, "genero": o.genero, "genero2": o.get("genero2", ""), "ano": o.ano, "iso": o.pais, "pais": o.pais, "epoca": "atual", "tema": "", "visual": "", "real": true, "estudio": o.get("estudio", ""), "nomes": [], "fama": 50.0, "ficha": [], "selos": [], "estreia": ""}
	for a in o.elenco.slice(0, 3): d.nomes.append(m.pessoa(a).nome)
	if o.get("diretor", "") != "": d.ficha.append(["Um filme de", m.pessoa(o.diretor).nome])
	if d.estudio != "": d.ficha.append(["produção", d.estudio])
	d.pers = [Figurino.personagem({"nome": o.titulo, "sexo": "F" if hash(o.id) % 5 < 2 else "M", "idade_min": 28, "idade_max": 40}, d, hash(o.id))]
	return d


## A ficha da capa de qualquer obra: a do jogador, se já existe, ou a sugerida, sempre a mesma.
static func de(m: Mundo, o: Dictionary) -> Dictionary:
	if o.has("papeis"):
		if not o.capa.is_empty(): return o.capa
		var d := dados(m, o)
		return sugerir(d, hash(o.id))
	return sugerir(dados_obra(m, o), hash(o.id))


# ---------------------------------------------------------------- sugestão

static func _peso(r: RandomNumberGenerator, d: Dictionary) -> String:
	return Fisico.pesado(r, d)


static func _um(r: RandomNumberGenerator, l: Array) -> Variant:
	return l[r.randi() % l.size()]


static func estilos(ano: int) -> Array:
	ano = clampi(ano, 1920, 2027)
	return Banco.capas.estilos.filter(func(x): return ano >= x.de and ano <= x.ate)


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
	return v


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
	if es.is_empty():
		var l := estilos(ano)
		es = _um(r, l) if l.size() else C.estilos[-1]
	e.semente = r.randi() & 0xffffff
	e.pers = d.pers
	e.titulo = d.titulo
	# composição
	if comp == "":
		var pesos := {}
		for k in C.composicoes:
			var q: Array = C.composicoes[k]
			if int(q[1]) > d.pers.size(): continue
			if d.real and q[2] not in ["conceito", "longe"]: continue
			var p := float(G.comp.get(k, 0)) + float(es.comp.get(k, 0)) * 0.8
			if d.real: p = maxf(p, 1.0)
			if p > 0.0: pesos[k] = p
		comp = _peso(r, pesos) if pesos.size() else "motivo"
	e.comp = comp
	# paleta
	var pl := combinam(C.paletas, g, ano, 2, 3)
	if ano < 1960: pl.append_array(["pb"] if g in ["drama", "policial", "suspense"] else [])
	if pl.is_empty(): pl = combinam(C.paletas, "", ano, -1, 3)
	e.pal = _um(r, pl)
	# cenário
	var proprios := fundos_de(d)
	var grupos := {"genero": 5, "estilo": 3}
	if proprios.size(): grupos["proprio"] = 7
	if C.paises.has(d.iso) and d.epoca not in ["espaco", "futuro"]: grupos["pais"] = 2 if g not in ["historico", "fantasia"] else 5
	match _peso(r, grupos):
		"proprio": e.fundo = _um(r, proprios)
		"pais": e.fundo = _um(r, C.paises[d.iso])
		"estilo": e.fundo = _um(r, es.fundo)
		_: e.fundo = _um(r, G.fundo)
	if comp in ["gigante", "meio", "perfis"] and r.randf() < 0.6: e.fundo = "liso"
	if comp in ["motivo", "letras"] and r.randf() < 0.55: e.fundo = _um(r, ["liso", "claro", "raios", "formas", "claro", "papel"] if g not in ["terror", "suspense", "policial"] else ["liso", "liso", "claro", "espiral", "rua"])
	if comp in ["silhueta", "vista", "exposicao"] and e.fundo in ["liso", "claro", "formas", "listras", "leque", "papel", "mapa", "flores", "janela", "espiral"]:
		var abertos: Array = (proprios + G.fundo).filter(func(x): return x not in ["liso", "claro", "formas", "listras", "leque", "papel", "mapa", "flores", "janela", "espiral", "raios"])
		e.fundo = _um(r, abertos) if abertos.size() else "montanhas"
	e.h = r.randf_range(1.78, 2.05)
	# letra
	var fs := combinam(C.fontes, g, ano, 1, 2)
	e.fonte = _um(r, fs) if fs.size() else "LeagueGothic"
	var fm: Array = C.formato_genero[g]
	e.fmt = _um(r, fm)
	if e.fonte.get_slice(":", 0) in ["Pacifico", "GreatVibes", "Caveat"] and e.fmt in ["pequeno", "vertical", "bloco"]: e.fmt = "linha"
	if e.fonte.get_slice(":", 0) in ["UnifrakturCookBold", "Creepster", "MetalMania"] and e.fmt == "pequeno": e.fmt = "bloco"
	if d.titulo.length() > 24 and e.fmt in ["linha", "vertical", "arco"]: e.fmt = "bloco"
	var ef: Array = C.efeito_genero[g].filter(func(x): return ano >= int(C.efeitos[x][1]) and ano <= int(C.efeitos[x][2]))
	var ef2 := ef.filter(func(x): return x in es.efeito)
	e.efeito = _um(r, ef2 if ef2.size() and r.randf() < 0.75 else (ef if ef.size() else ["liso"]))
	if e.fonte in ["Monoton"] and e.efeito in ["contorno", "neon", "vazado", "extrusao"]: e.efeito = "liso"
	if e.fmt == "pequeno" and e.efeito not in ["liso", "ouro", "sombra"]: e.efeito = "liso"
	# tratamento, textura e moldura da época
	e.trato = _um(r, es.trato)
	if e.pal in ["pb", "pb_vermelho"]: e.trato = "pb"
	e.textura = _um(r, es.textura)
	e.moldura = _um(r, es.moldura)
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
		"meio":
			if e.fmt == "vertical" or (r.randf() < 0.35 and d.titulo.length() < 18): e.fmt = "vertical"
			else: e.ty = 0.82
		_: e.ty = 0.82
	if e.fmt == "vertical" and comp not in ["meio", "gigante", "motivo", "solo"]: e.fmt = "bloco"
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
	elif comp in ["solo", "corpo"] and e.fundo in ["liso", "claro", "raios", "papel"] and r.randf() < 0.3:
		e.motivo = _um(r, ["sol", "lua", "engrenagem", "estrela"])
		e.mt = 1.5
		e.my = 1.0
	# textos
	e.nomes = d.nomes.slice(0, 3 if r.randf() < 0.6 else 2)
	e.fonte2 = _um(r, ["LeagueGothic", "LeagueGothic", "BebasNeue", "LibreFranklin:wght=600"])
	e.frase = _um(r, C.frases[g]) if r.randf() < (0.7 if not d.real else 0.0) else ""
	e.ficha = d.ficha
	e.estreia = d.estreia
	e.estudio = d.estudio
	e.selos = d.selos.duplicate()
	return e


## A melhor de algumas tentativas: é o que o departamento de marketing entrega.
static func melhor(m: Mundo, f: Dictionary, tentativas: int, semente: int) -> Dictionary:
	var d := dados(m, f)
	var bom := {}
	var nota := -1.0
	for i in tentativas:
		var e := sugerir(d, semente + i * 7919)
		var a := avaliar(m, d, e, Capa.monta(e, 120))
		if a.nota > nota:
			nota = a.nota
			bom = e
	return {"capa": bom, "nota": nota}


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
	var lido := (_faixa(con, 1.25, 5.0) * 0.55 + _faixa(letra, 0.045, 0.24) * 0.45) * float(DIFICEIS.get(fbase, 1.0))
	var tx := "O título se lê do outro lado da rua."
	if con < 2.2: tx = "O título se perde no fundo. Mude a cor da letra ou reforce o véu."
	elif letra < 0.1: tx = "O título está pequeno: some quando a capa vira miniatura."
	elif DIFICEIS.get(fbase, 1.0) < 0.85: tx = "A letra é bonita, mas custa a ser lida de longe."
	elif lido < 75: tx = "Dá para ler, mas o título ainda não manda na capa."
	v.append(["Leitura", lido, tx])
	# 2. cara do gênero
	var pf := fundos_de(d)
	var pg := [100.0 if g in C.paletas.get(e.pal, ["", [], []])[2] or e.cores.size() == 4 else 35.0, 100.0 if g in C.fontes.get(e.fonte, ["", []])[1] else 35.0,
		100.0 if e.fundo in G.fundo or e.fundo in pf else (60.0 if e.fundo in ["liso", "claro"] or e.fundo in C.paises.get(d.iso, []) else 30.0)]
	if e.motivo != "": pg.append(100.0 if e.motivo in G.motivo or e.motivo in motivos_de(d) else 50.0)
	var s := 0.0
	for x in pg: s += x
	s /= pg.size()
	tx = "Quem bate o olho já sabe que é %s." % Banco.genero(g).to_lower()
	if pg[0] < 50 and pg[0] <= pg[1]: tx = "As cores prometem outro gênero."
	elif pg[1] < 50: tx = "A letra tem cara de outro tipo de filme."
	elif pg[2] < 50: tx = "O cenário não conversa com a história."
	v.append(["Gênero", s, tx])
	# 3. composição
	var co := 88.0
	tx = "O olhar entra e sai no lugar certo."
	var t: Rect2 = info.get("titulo", Rect2())
	var tapa := 0.0
	var fora := 0.0
	for q in info.get("rostos", []):
		if q.size.x < 0.25: continue
		tapa = maxf(tapa, t.intersection(q).get_area() / maxf(q.get_area(), 0.01))
		var c: Vector2 = q.get_center()
		if e.comp not in ["gigante", "meio"] and (c.x < 0.1 or c.x > 1.9 or c.y < 0.1 or c.y > 2.6): fora = 1.0
	co -= tapa * 90.0 + fora * 30.0
	var peso: int = info.get("rostos", []).size() + (2 if e.motivo != "" else 0) + e.selos.size() + (1 if e.frase != "" else 0) + (1 if e.efeito not in ["liso", "sombra"] else 0)
	if peso > 7: co -= (peso - 7) * 7.0
	if e.comp in ["vista", "letras"] and e.motivo == "" and e.textura == "nenhuma": co -= 14.0
	var sobe: bool = t.position.x < 0.02 or t.end.x > 1.98 or t.position.y < 0.03 or t.end.y > 2.97
	if sobe: co -= 28.0
	if absf(t.get_center().y - 1.5) > 0.6: co += 8.0
	if e.comp in ["exposicao", "silhueta", "motivo", "perfis"] and tapa < 0.05: co += 5.0
	if sobe: tx = "O título está saindo da folha."
	elif tapa > 0.18: tx = "O título cobre um rosto."
	elif fora > 0.0: tx = "Tem personagem cortado pela borda."
	elif peso > 7: tx = "Tem coisa demais disputando atenção."
	elif co < 78: tx = "Falta um ponto de interesse."
	v.append(["Composição", clampf(co, 5, 100), tx])
	# 4. época
	var ano: int = clampi(d.ano, 1920, 2027)
	var velho := 0.0
	for q in [C.paletas.get(e.pal, ["", [], [], 1920, 2027]).slice(3), C.fontes.get(e.fonte, ["", [], 1920, 2027]).slice(2), C.efeitos[e.efeito].slice(1)]:
		velho += clampf(maxf(int(q[0]) - ano, ano - int(q[1])) / 18.0, 0.0, 1.0)
	var ep := 100.0 - velho * 40.0
	var tem := false
	for x in estilos(ano): if e.comp in x.comp and (e.efeito in x.efeito or e.fundo in x.fundo): tem = true
	if not tem: ep -= 14.0
	tx = "É a cara do que se vê nos cinemas em %d." % int(d.ano) if ep > 80 else ("Tem um jeito fora de moda, que pode ser charme ou descuido." if ep > 50 else "Parece cartaz de outra década.")
	v.append(["Época", clampf(ep, 5, 100), tx])
	# 5. elenco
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
	# 6. originalidade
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
	var ps := [0.27, 0.19, 0.2, 0.09, 0.12, 0.13]
	for i in v.size(): nota += v[i][1] * ps[i]
	# um defeito grave puxa a capa inteira
	nota = lerpf(nota, minf(v[0][1], v[2][1]), 0.18)
	return {"nota": clampf(nota, 1, 100), "itens": v}
