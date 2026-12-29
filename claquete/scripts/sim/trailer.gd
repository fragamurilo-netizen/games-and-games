class_name Trailer
extends RefCounted
## Trailer do filme: um roteiro de cortes montado na batida da música, com letreiros da época. A sala de montagem refaz,
## a pessoa mexe corte a corte, e a nota pesa na campanha.
## f.trailer = {cortes, promessa, seg, revela, semente, solto, nota, itens, vistas}
## corte: {t, dur, cena, plano, foco, sem, mov, trans, txt, sub, parte}. t: quadro, cartela, estudio, credito, titulo, data, preto, selo.

const PECAS := {"teaser": "Teaser", "principal": "Principal", "spot": "Spot", "internacional": "Internacional"}
const DURACOES := {15: "Spot, 15 s", 30: "Teaser, 30 s", 60: "Trailer, 1 min", 90: "Trailer longo, 1 min 30"}
const REVELA := ["Quase nada", "O bastante", "O filme inteiro"]
const MOVS := {"aprox": "Aproxima", "afasta": "Afasta", "dir": "Corre à direita", "esq": "Corre à esquerda", "sobe": "Sobe", "desce": "Desce", "treme": "Câmera na mão", "fixo": "Parada"}
const TRANS := {"corte": "Corte seco", "fade": "Fusão", "preto": "Pelo preto", "flash": "Clarão", "iris": "Íris", "cortina": "Cortina", "chicote": "Chicote", "zoom": "Mergulho", "queima": "Película queimada", "falha": "Falha de sinal"}
## Jeitos de montar. ano: desde quando existe; bom: gêneros em que funciona melhor.
const ESTILOS := {"classico": {"nome": "Como manda o figurino", "ano": 0, "bom": [], "desc": "Apresenta, vira o jogo, acelera e termina no título."},
	"silencio": {"nome": "Quase em silêncio", "ano": 1960, "bom": ["drama", "terror", "suspense", "ficcao", "romance"], "desc": "Poucos planos longos, letra pequena e muito espaço. Chama a crítica e os cinéfilos."},
	"clipe": {"nome": "Videoclipe", "ano": 1966, "bom": ["musical", "acao", "comedia", "policial", "ficcao"], "desc": "Corte em toda batida, tela dividida e câmera que chicoteia."},
	"narrado": {"nome": "Com narrador", "ano": 1930, "bom": ["aventura", "historico", "fantasia", "comedia", "policial"], "desc": "Uma voz conta a história por cima das imagens, sem parar para ler letreiro."},
	"cena": {"nome": "Uma cena inteira", "ano": 1932, "bom": ["suspense", "terror", "drama", "comedia"], "desc": "Mostra uma cena quase completa e corta antes da resposta."},
	"palavras": {"nome": "Palavra por palavra", "ano": 1964, "bom": ["suspense", "acao", "ficcao", "policial", "terror"], "desc": "Uma frase só, uma palavra gigante por vez, com imagens cada vez mais curtas no meio."}}
const ELOGIO := ["critica", "louros"]
const PARTES := {"abre": "Abertura", "vira": "Virada", "sobe": "Subida", "climax": "Clímax", "fim": "Final"}
const CALMOS := ["emocao", "dialogo", "romance", "humor", "espetaculo", "numero"]
const FORTES := {"acao": ["acao", "perseguicao", "luta", "espetaculo", "confronto"], "comedia": ["humor", "dialogo", "numero"], "romance": ["romance", "emocao", "dialogo"], "suspense": ["tensao", "susto", "revelacao", "confronto"], "terror": ["susto", "tensao"],
	"drama": ["emocao", "revelacao", "confronto", "dialogo"], "musical": ["numero", "espetaculo", "romance"], "aventura": ["espetaculo", "acao", "perseguicao"], "ficcao": ["espetaculo", "tensao", "revelacao"], "fantasia": ["espetaculo", "acao", "revelacao"],
	"policial": ["confronto", "tensao", "perseguicao"], "historico": ["espetaculo", "emocao", "confronto"]}


static func era(ano: int) -> String:
	return "mudo" if ano < 1929 else ("classico" if ano < 1960 else ("moderno" if ano < 1980 else ("video" if ano < 2000 else "atual")))


static func formato(ano: int) -> float:
	return 1.333 if ano < 1953 else (1.85 if ano < 1966 else 2.2)


static func pode(f: Dictionary) -> bool:
	return f.get("cenas", []).filter(func(c): return c.filmada >= 0).size() >= 4


## Cenas que já existem em película. revela 0 esconde a segunda metade; 1 guarda o final; 2 mostra tudo.
static func cenas_prontas(f: Dictionary, revela: int) -> Array:
	var teto: int = [4, 5, 9][clampi(revela, 0, 2)]
	var v := []
	for i in f.cenas.size():
		var c: Dictionary = f.cenas[i]
		if int(c.filmada) < 0 or int(c.slot) > teto or not c.get("corte", true): continue
		if revela < 2 and (c.get("segredo", false) or c.get("tipo", "") == "revelacao"): continue
		v.append(i)
	return v


## Enquadramentos possíveis numa cena.
static func enquadra(f: Dictionary, k: int) -> Array:
	return Quadro.PLANOS.keys().filter(func(p): return Quadro.cabe(p, f.cenas[k], f.epoca))


static func genero(f: Dictionary, promessa: String) -> String:
	var g: String = Banco.trailers.promessas[promessa].genero
	return f.genero if g == "" else g


static func musica(f: Dictionary, tr: Dictionary) -> Dictionary:
	if tr.has("som"): return tr.som
	return Banco.trailers.musicas[genero(f, tr.promessa)]


static func _corte(t: String, dur: float, parte: String, op := {}) -> Dictionary:
	return {"t": t, "dur": dur, "parte": parte, "cena": -1, "plano": "geral", "foco": 0, "sem": 0, "mov": "aprox", "trans": "corte", "txt": "", "sub": ""}.merged(op, true)


static func _nomes(f: Dictionary, t: String) -> String:
	var d := {}
	for q in [["P", 0], ["C", 1], ["A", 2], ["S", 3]]: d[q[0]] = Nomes.chama(f.papeis[q[1]]) if q[1] < f.papeis.size() else "Alguém"
	return t.format(d)


## Monta o trailer inteiro. op: {promessa, seg, revela, semente}.
static func montar(m: Mundo, f: Dictionary, op := {}) -> Dictionary:
	var tr := {"promessa": "fiel", "seg": 60, "revela": 1, "semente": hash(f.id)}.merged(op, true)
	tr.merge({"solto": -1, "nota": 0.0, "itens": [], "vistas": 0.0, "verba": 0.0, "alvo": "todos", "ritmo": 1.0, "estilo": "",
		"peca": "spot" if tr.seg <= 15 else ("teaser" if tr.seg <= 30 else "principal")})
	if not op.has("revela") and tr.peca in ["teaser", "spot"]: tr.revela = 0
	var r := RandomNumberGenerator.new()
	r.seed = tr.semente
	var g := genero(f, tr.promessa)
	var ano: int = m.ano()
	var e := era(ano)
	if tr.peca == "spot": tr.estilo = "classico"
	elif not ESTILOS.has(tr.estilo): tr.estilo = _estilo_sugerido(m, f, g, r)
	var b: float = 60.0 / (float(musica(f, tr).bpm) * clampf(tr.ritmo, 0.75, 1.25))   # uma batida
	var ks := cenas_prontas(f, tr.revela)
	if ks.is_empty():
		# Mesmo sem material autorizado ainda se pode fazer uma chamada tipográfica.
		tr.cortes = [_corte("estudio", 2.6, "abre", {"txt": m.estudio.nome}),
			_corte("cartela", 3.2, "vira", {"txt": "Até onde você iria?"}),
			_corte("preto", 0.6, "climax"), _corte("titulo", 4.0, "fim"),
			_corte("data", 3.0, "fim", {"txt": _data(m, f, e)})]
		tr.ano = ano
		avaliar(m, f, tr)
		return tr
	var fortes: Array = ks.filter(func(k): return f.cenas[k].tipo in FORTES[g])
	var calmas: Array = ks.filter(func(k): return f.cenas[k].tipo in CALMOS)
	if fortes.size() < 2: fortes = ks
	if calmas.is_empty(): calmas = ks
	fortes.sort_custom(func(x, y): return f.cenas[x].nota > f.cenas[y].nota)
	var uso := {}
	# o quadro menos gasto, com enquadramento que ainda não apareceu para aquela cena
	var pega := func(lista: Array, planos: Array) -> Dictionary:
		var melhor := {}
		var custo := 1e9
		for k in lista:
			for p in planos:
				var n: int = f.cenas[k].quem.size()
				if not Quadro.cabe(p, f.cenas[k], f.epoca): continue
				for q in (n if p in Quadro.DE_FOCO else 1):
					var c: float = uso.get([k, p, q], 0) * 6.0 + uso.get(k, 0) * 0.8 + (uso.get(p, 0) * 0.5) - f.cenas[k].nota * 0.012 + r.randf() * 1.6
					if c < custo:
						custo = c
						melhor = {"cena": k, "plano": p, "foco": q}
		if melhor.is_empty(): melhor = {"cena": lista[0], "plano": "vazio", "foco": 0}
		for q in [[melhor.cena, melhor.plano, melhor.foco], melhor.cena, melhor.plano]: uso[q] = uso.get(q, 0) + 1
		melhor.sem = r.randi() % 4 if uso[[melhor.cena, melhor.plano, melhor.foco]] > 1 else 0
		return melhor
	var mov := func(parte: String) -> String:
		if ano < 1930: return "fixo" if r.randf() < 0.7 else "aprox"
		if parte == "climax": return ["treme", "aprox", "dir", "esq", "afasta"][r.randi() % 5] if ano >= 1965 else ["aprox", "dir", "esq"][r.randi() % 3]
		return ["aprox", "aprox", "afasta", "dir", "esq", "sobe"][r.randi() % 6]
	# transições de cada época: o chicote é dos anos 60, a película queimada dos 70 e o sinal falho dos digitais
	var corta := func(parte: String) -> String:
		if e == "classico": return "cortina" if r.randf() < 0.3 and parte == "sobe" else "corte"
		if ano < 1962: return "corte"
		var x := r.randf()
		if tr.estilo == "clipe": return "chicote" if x < 0.24 else ("zoom" if x < 0.44 else "corte")
		if tr.estilo == "silencio": return "fade" if x < 0.35 else "corte"
		if x < 0.09 and g in ["acao", "comedia", "policial", "aventura"]: return "chicote"
		if x < 0.17 and ano >= 1998 and g in ["acao", "ficcao", "aventura", "fantasia"]: return "zoom"
		if x < 0.15 and ano >= 1999 and g in ["ficcao", "terror", "suspense"]: return "falha"
		if x < 0.12 and ano in range(1968, 1999): return "queima"
		return "corte"
	var fr: Array = Banco.trailers.frases[g]
	var falas: Array = fr[r.randi() % fr.size()].map(func(x): return _nomes(f, x))
	# Um gancho do próprio roteiro. Só cita uma tomada que o jogador liberou.
	if tr.promessa == "fiel":
		var ganchos := []
		for k in ks:
			var cena: Dictionary = f.cenas[k]
			if cena.get("segredo", false) or cena.get("entrada", 0) > 3 or cena.get("funcao", "") not in ["pergunta", "pista", "pacto"]: continue
			var frase := str(Producao.Negativo.tomada(cena).get("fala", "")).strip_edges()
			if frase.length() >= 8 and frase.length() <= 58 and frase not in ganchos: ganchos.append(frase)
		for i in mini(ganchos.size(), falas.size()): falas[i] = ganchos[i]
	var gritos: Array = Banco.trailers.gritos[g]
	var troca: String = {"mudo": "iris", "classico": "cortina", "moderno": "corte", "video": "fade", "atual": "preto"}[e]
	var le := func(s: float) -> float: return maxf(2.0, roundf(s / b))   # tempo de leitura, em batidas inteiras
	var v := []
	var curto: bool = tr.seg <= 30
	var longo: bool = tr.seg >= 90
	# abertura: a marca da casa, o lugar e a primeira frase
	v.append(_corte("estudio", b * le.call(2.4 if curto else 3.2), "abre", {"txt": m.estudio.nome, "trans": "fade"}))
	var n_abre := 1 if curto else (4 if longo else 3)
	var abre := [["longe", "vazio", "geral"], ["costas", "geral", "medio", "carro"], ["close", "dois", "janela", "espelho"], ["detalhe", "medio", "fresta"]]
	for i in n_abre:
		var q: Dictionary = pega.call(calmas, abre[i])
		v.append(_corte("quadro", b * (4 if curto else (6 if i == 0 else 4)), "abre", q.merged({"mov": mov.call("abre"), "trans": "fade" if e != "mudo" else "iris"})))
		if e == "classico":
			if i < gritos.size() - 1: v[-1].txt = gritos[i]
		elif i < 2: v.append(_corte("cartela", b * le.call(2.3 if ano >= 1929 else 3.2), "abre", {"txt": falas[i], "trans": troca if i == 0 else "corte"}))
	# virada
	if not curto:
		v.append(_corte("preto", b * 1, "vira"))
		v.append(_corte("quadro", b * 3, "vira", pega.call(fortes, ["close", "contra", "ombro", "olhos", "fresta"]).merged({"mov": "aprox", "trans": "flash" if ano >= 1965 else "corte"})))
		if e != "classico": v.append(_corte("cartela", b * le.call(1.9 if ano >= 1929 else 3.0), "vira", {"txt": falas[2]}))
	# subida: imagens cada vez mais curtas entre os créditos
	var cred := []
	var dir: String = f.equipe.direcao.id
	if dir != "": cred.append(["Um filme de", m.pessoa(dir).nome])
	var ps: Array = f.papeis.duplicate()
	ps.sort_custom(func(x, y): return (x.peso + (0.5 if x.get("nome_cartaz", false) else 0.0)) > (y.peso + (0.5 if y.get("nome_cartaz", false) else 0.0)))
	for p in ps.slice(0, 2 if curto else (4 if longo else 3)): if p.ator != "": cred.append(["", m.pessoa(p.ator).nome])
	if f.premios.size() > 0: cred.push_front(["%s de %d" % [f.premios[0][0], int(f.premios[0][2])], Banco.categorias.get(f.premios[0][1], "Melhor filme")])
	else:
		var antes: Array = m.lancados().filter(func(x): return x.id != f.id and x.critica >= 70.0)
		antes.sort_custom(func(x, y): return x.bilheteria > y.bilheteria)
		if antes.size() and not curto: cred.push_front(["Do estúdio de", antes[0].titulo])
	var passos: Array = [[3, 2], [2, 2, 2], [2, 1, 2], [2, 1, 1, 1], [1, 1, 1, 1]] if longo else ([[3, 2], [2, 2], [2, 1]] if curto else [[3, 2], [2, 2], [2, 1, 1], [1, 1, 1]])
	for i in passos.size():
		for x in passos[i]: v.append(_corte("quadro", b * x, "sobe", pega.call(fortes if r.randf() < 0.65 else ks, ["medio", "dois", "geral", "ombro", "close", "contra", "detalhe", "carro", "espelho", "janela", "costas", "baixo", "longe", "fresta"]).merged({"mov": mov.call("sobe"), "trans": corta.call("sobe")})))
		if i < cred.size(): v.append(_corte("credito", b * le.call(1.7 if ano < 1980 else 1.35), "sobe", {"txt": cred[i][1], "sub": cred[i][0]}))
	for i in range(passos.size(), cred.size()): v.append(_corte("credito", b * le.call(1.35), "sobe", {"txt": cred[i][1], "sub": cred[i][0]}))
	# clímax: rajada
	var rajada := 5 if curto else (18 if longo else 12)
	if ano < 1965: rajada = rajada / 2
	for i in rajada:
		var meio: bool = ano >= 1965 and (i % 4 > 1 or i > rajada * 0.6)
		v.append(_corte("quadro", b * (0.5 if meio else (2.0 if ano < 1965 and b < 0.62 else 1.0)), "climax", pega.call(fortes, ["close", "contra", "geral", "olhos", "ombro", "dois", "baixo", "grupo", "fresta"]).merged({"mov": mov.call("climax"), "trans": "flash" if ano >= 1975 and i % 5 == 4 else corta.call("climax")})))
	# final: silêncio, título, última imagem e a data
	if ano >= 1970: v.append(_corte("preto", b * le.call(1.1), "fim"))
	if ano >= 1970 and not curto: v.append(_corte("quadro", b * 3, "fim", pega.call(fortes, ["close", "olhos", "costas"]).merged({"mov": "aprox", "trans": "fade"})))
	v.append(_corte("titulo", b * le.call(4.4), "fim", {"trans": "corte" if e in ["atual", "video"] else "fade"}))
	if g in ["comedia", "terror", "suspense"] and ano >= 1970 and not curto: v.append(_corte("quadro", b * 2, "fim", pega.call(fortes, ["close", "contra"]).merged({"mov": "treme" if g == "terror" else "fixo"})))
	v.append(_corte("data", b * le.call(3.4), "fim", {"txt": _data(m, f, e), "sub": f.capa.get("frase", "") if not f.capa.is_empty() else "", "trans": "fade" if e != "atual" else "corte"}))
	# quem já foi visto e gostado: louros de festival e uma linha da crítica entram antes dos nomes
	var elogio := _elogios(m, f, b, le)
	if elogio.size() and tr.peca != "spot":
		var onde := 0
		for i in v.size(): if v[i].t == "credito" and onde == 0: onde = i
		if onde == 0: onde = v.size() - 2
		for i in elogio.size(): v.insert(mini(onde + i * 3, v.size() - 2), elogio[i])
	if tr.estilo != "classico" and tr.peca != "spot": v = _montagem(m, f, tr, v, {"b": b, "g": g, "e": e, "pega": pega, "mov": mov, "le": le, "falas": falas, "calmas": calmas, "fortes": fortes, "ks": ks, "r": r})
	elif ano >= 1966 and not curto and g in ["acao", "comedia", "policial", "musical", "aventura"]: _divide(v, pega, fortes, r, 1)
	if tr.peca == "principal" and ano >= 1970: v.push_front(_corte("classifica", 2.0, "abre", {"txt": _idade(f), "sub": "Verifique a classificação indicativa do filme."}))
	# acerta a duração pedida esticando só os planos longos
	var sobra: float = tr.seg - duracao(v)
	# música lenta estoura o tempo: saem planos do meio, um sim e outro não, sem tirar frase nem nome
	while sobra < -tr.seg * 0.06:
		var saem: Array = range(v.size()).filter(func(i): return v[i].t == "quadro" and v[i].parte in ["sobe", "climax"] and not v[i].has("junto"))
		if saem.size() < 7: break
		var i: int = saem[(int(-sobra * 10.0) + saem.size() / 2) % saem.size()]
		sobra += v[i].dur
		v.remove_at(i)
	var estica: Array = v.filter(func(x): return x.t == "quadro" and x.parte in ["abre", "sobe"] and x.dur >= b * 1.9)
	if sobra > b and estica.size():
		var cada := floorf(sobra / b / estica.size())
		for x in estica: x.dur += b * minf(cada, 3.0)
	if tr.peca == "spot":
		v = [_corte("quadro", 2.5, "abre", pega.call(calmas, ["geral"])),
			_corte("cartela", 2.5, "vira", {"txt": falas[0]}),
			_corte("quadro", 2.0, "sobe", pega.call(fortes, ["medio"])),
			_corte("quadro", 1.5, "climax", pega.call(fortes, ["close"])),
			_corte("preto", 0.5, "fim"), _corte("titulo", 3.2, "fim"), v[-1]]
		v[-1].dur = 2.8
	elif tr.peca == "internacional":
		v.insert(1, _corte("cartela", 2.8, "abre", {"txt": Banco.pais(f.pais).to_upper(), "trans": "fade"}))
	if ks.size() < 3:
		# Com pouco negativo, menos repetição. Nunca se amplia a permissão para preencher a duração.
		var resto := []
		var limite := ks.size() * 3
		for p in v:
			if p.t == "quadro":
				if limite <= 0: continue
				limite -= 1
			resto.append(p)
		v = resto
	Trucagem.aplicar(m,f,v,true)
	tr.cortes = v
	tr.ano = ano
	avaliar(m, f, tr)
	return tr


static func _idade(f: Dictionary) -> String:
	var p := str(f.get("publico", "12"))
	return p if p in ["10", "12", "14", "16", "18"] else "L"


## O jeito de montar que combina com o filme e com a época. Metade das vezes, o de sempre.
static func _estilo_sugerido(m: Mundo, f: Dictionary, g: String, r: RandomNumberGenerator) -> String:
	var v := ESTILOS.keys().filter(func(k): return k == "classico" or (m.ano() >= ESTILOS[k].ano and g in ESTILOS[k].bom))
	if m.ano() < 1930 or r.randf() < 0.42: return "classico"
	if m.estudio.get("selo", {}).get("autor", false) and "silencio" in v and r.randf() < 0.6: return "silencio"
	return v[r.randi() % v.size()]


static func estilos(ano: int) -> Array:
	return ESTILOS.keys().filter(func(k): return ano >= ESTILOS[k].ano)


## Festivais em que o filme entrou, prêmios e a melhor frase da crítica. Só o que aconteceu na partida.
static func _elogios(m: Mundo, f: Dictionary, b: float, le: Callable) -> Array:
	var v := []
	var nomes := []
	var subs := []
	for x in f.get("premios", []):
		if nomes.size() >= 3 or x[0] in nomes: continue
		nomes.append(x[0])
		subs.append("Vencedor")
	if f.get("festival", "") != "" and f.get("fest_fase", "") in ["selecionado", "exibido", "sessao"]:
		var c := Premios.festival(f.festival)
		if c and c.nome not in nomes and nomes.size() < 3:
			nomes.append(c.nome)
			subs.append("Seleção oficial")
	if nomes: v.append(_corte("louros", b * le.call(2.6), "vira", {"txt": "|".join(nomes), "sub": "|".join(subs), "trans": "fade"}))
	if float(f.get("critica", 0.0)) >= 65.0:
		var rs: Array = f.get("resenhas", []).filter(func(x): return x is Dictionary and float(x.get("nota", 0)) >= 75.0 and str(x.get("txt", x.get("frase", ""))) != "")
		rs.sort_custom(func(x, y): return float(x.nota) > float(y.nota))
		for x in rs.slice(0, 2):
			var frase := str(x.get("txt", x.get("frase", ""))).get_slice(".", 0).strip_edges()
			if frase.length() in range(8, 78): v.append(_corte("cartela", b * le.call(2.4), "vira", {"txt": "“%s”" % frase, "sub": Banco.publico.criticos[int(x.c)].get("veiculo", Banco.publico.criticos[int(x.c)].nome) if x.has("c") else ""}))
	return v


## Divide a tela em n cortes da subida e do clímax.
static func _divide(v: Array, pega: Callable, lista: Array, r: RandomNumberGenerator, n: int) -> void:
	var cabem := range(v.size()).filter(func(i): return v[i].t == "quadro" and v[i].parte in ["sobe", "climax"] and v[i].get("junto", []).is_empty())
	for i in mini(mini(n, 3), cabem.size() / 3):
		var k: int = cabem[(cabem.size() / 3) * (i + 1) - 1]
		var partes: int = [2, 3, 3, 4][r.randi() % 4]
		var v2 := []
		for j in partes - 1:
			var q: Dictionary = pega.call(lista, ["close", "olhos", "medio"] if partes == 3 else ["medio", "geral", "close", "contra", "detalhe"])
			v2.append({"cena": q.cena, "plano": q.plano, "foco": q.foco, "sem": q.sem, "mov": ["aprox", "sobe", "desce", "afasta"][j % 4]})
		v[k].junto = v2
		v[k].dur = maxf(v[k].dur, 0.46 * partes + 0.5)
		v[k].trans = "corte"


## Troca a montagem clássica pela do estilo escolhido, com os mesmos tijolos.
static func _montagem(m: Mundo, f: Dictionary, tr: Dictionary, v: Array, x: Dictionary) -> Array:
	var b: float = x.b
	var r: RandomNumberGenerator = x.r
	var pega: Callable = x.pega
	var le: Callable = x.le
	var fim := v.filter(func(c): return c.t in ["titulo", "data"])
	var marca: Dictionary = v.filter(func(c): return c.t == "estudio")[0]
	var nomes := v.filter(func(c): return c.t == "credito")
	var elogio := v.filter(func(c): return c.t == "louros" or (c.t == "cartela" and c.txt.begins_with("“")))
	var alvo := float(tr.seg)
	var n := []
	match tr.estilo:
		"silencio":
			n = [marca]
			var planos := [["longe", "vazio", "geral"], ["costas", "janela"], ["detalhe", "vazio"], ["olhos", "close"], ["contra", "longe"], ["espelho", "fresta", "medio"], ["dois", "geral"], ["close", "olhos"], ["carro", "vazio"], ["costas", "longe"]]
			var gasto: float = marca.dur + duracao(fim) + 4.0
			var i := 0
			var fila := elogio.duplicate()
			while gasto < alvo and i < 14:
				var q: Dictionary = pega.call(x.calmas if i % 3 < 2 else x.fortes, planos[i % planos.size()])
				var parte: String = "abre" if i < 2 else ("vira" if i < 3 else ("sobe" if i < 7 else "climax"))
				var d := b * roundf((5.2 - 0.24 * i) / b)
				n.append(_corte("quadro", d, parte, q.merged({"mov": ["aprox", "fixo", "afasta", "dir"][r.randi() % 4], "trans": ["fade", "corte", "preto"][r.randi() % 3]})))
				gasto += d
				if i == 2 or i == 6:
					var c: Dictionary = _corte("cartela", b * le.call(2.6), parte, {"txt": x.falas[0 if i == 2 else 2], "trans": "fade"})
					if i == 6 and fila: c = fila.pop_front()
					n.append(c)
					gasto += c.dur
				i += 1
			for c in nomes.slice(0, 2):
				c.parte = "fim"
				n.append(c)
			n.append(_corte("preto", b * le.call(1.4), "fim"))
			fim[0].trans = "fade"
			return n + fim
		"clipe":
			n = v.filter(func(c): return c.t != "cartela" or c in elogio)
			_divide(n, pega, x.fortes, r, 4 if tr.seg > 30 else 2)
			for c in n:
				if c.t == "quadro" and c.parte in ["sobe", "climax"] and c.trans == "corte" and r.randf() < 0.3: c.trans = ["chicote", "zoom"][r.randi() % 2]
				if c.t == "quadro" and c.parte == "abre": c.dur = maxf(b * 2.0, c.dur * 0.6)
			return n
		"narrado":
			# as frases viram voz por cima da imagem
			var frases: Array = x.falas.duplicate()
			for c in v:
				if c.t == "cartela" and c not in elogio: continue
				n.append(c)
				if c.t == "quadro" and frases.size() and c.parte in ["abre", "vira"] and c.dur > 0.9:
					var fala: String = frases.pop_front()
					c.legenda = "Narrador  —  " + fala
					c.locutor = -1
					c.dur = maxf(c.dur, b * roundf((1.0 + fala.length() / 14.0) / b))
			return n
		"cena":
			# a melhor cena com gente, em campo e contracampo, até a hora da resposta
			var boas: Array = x.fortes.filter(func(k): return f.cenas[k].quem.size() >= 1)
			if boas.is_empty(): return v
			var k: int = boas[0]
			for c in boas: if f.cenas[c].quem.size() > f.cenas[k].quem.size(): k = c
			var quantos: int = f.cenas[k].quem.size()
			var t := Producao.Negativo.tomada(f.cenas[k])
			n = [marca, _corte("quadro", b * roundf(4.0 / b), "abre", {"cena": k, "plano": "geral" if quantos > 1 else "vazio", "trans": "fade"})]
			var ordem := ["medio", "ombro", "close", "detalhe", "ombro", "close", "olhos", "contra", "close", "olhos"]
			var gasto: float = marca.dur + n[1].dur + duracao(fim) + duracao(nomes.slice(0, 3)) + 2.0
			var i := 0
			while gasto < alvo and i < 22:
				var p: String = ordem[i % ordem.size()]
				if not Quadro.cabe(p, f.cenas[k], f.epoca): p = "close"
				var d := b * maxf(1.0, roundf((3.4 - 0.13 * i) / b))
				var parte := "abre" if i < 3 else ("vira" if i < 5 else ("sobe" if i < 10 else "climax"))
				n.append(_corte("quadro", d, parte, {"cena": k, "plano": p, "foco": i % maxi(1, quantos), "sem": i / ordem.size(), "mov": ["aprox", "fixo", "aprox"][i % 3]}))
				gasto += d
				i += 1
			if str(t.get("fala", "")) != "" and n.size() > 4: n[3].legenda = "%s  —  %s" % [t.get("voz", ""), t.fala]
			n.append(_corte("preto", b * le.call(1.2), "fim"))
			n.append_array(elogio)
			n.append_array(nomes.slice(0, 3))
			return n + fim
		"palavras":
			var frase: String = x.falas[2] if x.falas[2].length() > 12 else x.falas[1]
			var ps: Array = Array(frase.replace(".", "").replace("?", "").replace("!", "").replace(",", "").split(" ", false))
			var juntas := []
			for p in ps:
				if juntas and (p.length() <= 2 or juntas[-1].length() <= 2) and (juntas[-1] + " " + p).length() <= 12: juntas[-1] += " " + p
				else: juntas.append(p)
			for c in v:
				if c.t == "cartela" and c not in elogio: continue
				n.append(c)
			var lugares := range(n.size()).filter(func(i): return n[i].t == "quadro" and n[i].parte in ["vira", "sobe", "climax"])
			var passo := maxf(1.0, lugares.size() * 0.72 / maxf(juntas.size(), 1.0))
			for j in range(juntas.size() - 1, -1, -1):
				var onde := int(j * passo)
				if onde < lugares.size(): n.insert(lugares[onde], _corte("cartela", maxf(b, 0.42) if j < juntas.size() - 1 else b * le.call(1.0), "sobe", {"txt": juntas[j]}))
			return n
	return v


static func _data(m: Mundo, f: Dictionary, e: String) -> String:
	if f.data > m.semana: return "%s%s" % [m.data_txt(f.data).left(-8), "" if e != "mudo" else ", neste cinema"]
	return {"mudo": "Brevemente nesta sala", "classico": "Brevemente nos cinemas", "moderno": "Em breve", "video": "Em breve num cinema perto de você", "atual": "Em breve, só nos cinemas"}[e]


static func duracao(v: Array) -> float:
	var t := 0.0
	for c in v: t += c.dur
	return t


# ---------------------------------------------------------------- nota

## Preenche tr.itens [[nome, nota, comentário]] e tr.nota.
static func avaliar(m: Mundo, f: Dictionary, tr: Dictionary) -> void:
	var v: Array = tr.cortes
	var g := genero(f, tr.promessa)
	var it := []
	var qs: Array = v.filter(func(c): return c.t == "quadro" and c.cena >= 0)
	# 1. material
	var s := 0.0
	var p := 0.0
	for c in qs:
		s += f.cenas[c.cena].nota * sqrt(c.dur)
		p += sqrt(c.dur)
	var ma := clampf(s / maxf(p, 0.01) * 1.05 + 6.0, 4, 99) if p > 0.0 else 5.0
	it.append(["Material", ma, "As melhores imagens do filme estão aqui." if ma > 72 else ("Tem imagem fraca ocupando tempo de tela." if ma > 45 else "As cenas escolhidas não vendem o filme.")])
	# 2. ritmo: começa respirando e acelera até o título
	var ds: Array = qs.map(func(c): return c.dur)
	var ri := 20.0
	if ds.size() >= 5:
		var n := ds.size() / 3
		var a := 0.0
		var z := 0.0
		for i in n:
			a += ds[i] / n
			z += ds[ds.size() - 2 - i] / n
		var ace := a / maxf(z, 0.05)
		var alvo := 1.8 if m.ano() < 1965 else 3.2
		ri = 100.0 - 42.0 * absf(log(ace / alvo)) - maxf(0.0, 9.0 - ds.size()) * 5.0
		var med: float = duracao(qs) / qs.size()
		var bom := 2.6 if m.ano() < 1965 else (1.6 if g in ["drama", "romance", "historico"] else 1.15)
		var jeito: String = tr.get("estilo", "classico")
		if jeito in ["silencio", "cena"]:   # aqui a demora é de propósito
			bom = 4.0 if jeito == "silencio" else 2.0
			ri = maxf(ri, 86.0 - 14.0 * absf(log(ace / 1.5)))
		ri -= 22.0 * absf(log(med / bom))
	it.append(["Ritmo", clampf(ri, 5, 99), "Respira, acelera e para na hora certa." if ri > 72 else ("Falta contraste: comece mais devagar e corte mais curto no fim." if ds.size() >= 5 else "Tem pouca imagem para prender alguém.")])
	# 3. curiosidade
	var fim := 0.0
	var usadas := {}
	for c in qs:
		usadas[c.cena] = true
		if int(f.cenas[c.cena].slot) >= 6: fim += c.dur
	var cu := 92.0 - fim * 9.0 - maxf(0.0, usadas.size() - 5.0) * 6.0
	if tr.revela == 0: cu += 4.0
	var est: Dictionary = ESTILOS.get(tr.get("estilo", ""), ESTILOS.classico)
	if est.bom: cu += 6.0 if g in est.bom else -12.0
	if v.any(func(c): return c.t == "louros"): cu += 5.0
	it.append(["Curiosidade", clampf(cu, 5, 99), "Dá vontade de saber o resto." if cu > 72 else "Quem viu o trailer já viu o filme."])
	# 4. clareza
	var tem := func(t: String) -> bool: return v.any(func(c): return c.t == t)
	var cl := 34.0 + (30.0 if tem.call("titulo") else 0.0) + (12.0 if tem.call("data") else 0.0) + (14.0 if v.any(func(c): return c.t == "cartela" or c.txt != "" and c.t == "quadro" or c.get("legenda", "") != "") else 0.0)
	var cedo := false
	for c in qs.slice(0, 5): if 0 in f.cenas[c.cena].quem and c.plano not in ["vazio", "detalhe", "contra"]: cedo = true
	cl += 10.0 if cedo else -6.0
	if usadas.size() < 3: cl -= 14.0
	it.append(["Clareza", clampf(cl, 5, 99), "Em um minuto se entende quem, onde e por quê." if cl > 78 else ("Falta o título!" if not tem.call("titulo") else ("Demora a apresentar quem é o centro da história." if not cedo else "Faltam letreiros para costurar as imagens."))])
	# 5. nomes
	var fama := 0.0
	for x in f.papeis: if x.ator != "": fama = maxf(fama, m.fama(x.ator))
	var cred := v.filter(func(c): return c.t == "credito").size()
	var no := 72.0 if fama < 40.0 else (92.0 if cred > 0 else 40.0)
	if cred > 6: no -= (cred - 6) * 8.0
	it.append(["Nomes", clampf(no, 5, 99), "Os nomes certos aparecem no tempo certo." if no > 80 else ("O elenco famoso ficou de fora dos letreiros." if fama >= 40.0 and cred == 0 else "Sem estrelas, quem vende é a história.")])
	# 6. promessa
	var ho := 96.0
	if g != f.genero: ho = 78.0 if g == f.genero2 else (62.0 if f.genero in Banco.roteiros.temas.get(f.temas[0] if f.temas else "", {}).get("bom", []) and g in Banco.roteiros.temas[f.temas[0]].bom else 42.0)
	it.append(["Honestidade", ho, "Quem gostar do trailer vai gostar do filme." if ho > 75 else "Vende um filme que não existe. Enche a estreia e irrita a plateia."])
	var ps := [0.26, 0.24, 0.18, 0.16, 0.08, 0.08]
	var tot := 0.0
	for i in 6: tot += it[i][1] * ps[i]
	tr.itens = it
	tr.nota = clampf(tot, 1, 99)


static func publicado(f: Dictionary) -> Dictionary:
	var tr: Dictionary = f.get("trailer", {})
	if tr.get("solto", -1) >= 0: return tr
	return f.campanha_video[-1] if f.get("campanha_video", []) else {}


static func disponiveis(f: Dictionary) -> Array:
	return PECAS.keys().filter(func(k): return not f.get("campanha_video", []).any(func(x): return x.peca == k))


## A marca que abre o filme: a que ele guardou na estreia ou, antes disso, a que a casa usa hoje.
static func marca_de(m: Mundo, f: Dictionary) -> Dictionary:
	if f.has("marca"): return f.marca
	return m.estudio.get("marca", {"nome": m.estudio.nome}) if f.get("estudio", "jogador") == "jogador" else {"nome": str(f.get("estudio", ""))}


static func congelar(m: Mundo, f: Dictionary, tr: Dictionary) -> void:
	tr.imagens = {}
	tr.marca = marca_de(m, f).duplicate(true)
	tr.titulo = f.titulo
	tr.capa = Cartaz.de(m, f).duplicate(true)
	tr.versao = 1
	tr.genero = genero(f, tr.promessa)
	tr.formato = f.formato
	tr.som = musica(f, tr).duplicate(true)
	tr.som.bpm *= float(tr.get("ritmo", 1.0))
	for c in tr.cortes:
		if c.t != "quadro": continue
		var x: Dictionary = f.cenas[c.cena]
		var t := Producao.Negativo.tomada(x)
		c.fonte = str(t.get("id", "antiga-%d" % c.cena))
		if tr.imagens.has(c.fonte): continue
		var d: Dictionary = t.quadro if t else Quadro.base(m, f, c.cena, {"ano": m.ano0 + int(x.filmada) / 52})
		tr.imagens[c.fonte] = d.duplicate(true)


## Uma publicação de cada formato. A verba extra sai aqui e não reaparece no plano de lançamento.
static func soltar(m: Mundo, f: Dictionary) -> bool:
	var tr: Dictionary = f.get("trailer", {})
	if tr.is_empty() or int(tr.solto) >= 0 or f.lancado >= 0: return false
	var peca: String = tr.get("peca", "principal")
	var verba := float(tr.get("verba", 0.0))
	if peca not in disponiveis(f) or verba < 0 or verba * (1.0 - float(f.socio.parte)) > m.estudio.caixa: return false
	var permitidas := cenas_prontas(f, tr.revela)
	if tr.cortes.any(func(c): return c.t == "quadro" and c.cena not in permitidas): return false
	if not f.has("campanha_video"): f.campanha_video = []
	tr.peca = peca
	tr.alvo = tr.get("alvo", "todos")
	avaliar(m, f, tr)
	congelar(m, f, tr)
	tr.solto = m.semana
	if verba > 0: m.paga_filme(f, verba)
	var saturacao := 0.0
	for x in f.campanha_video:
		var mesmo: bool = x.alvo == tr.alvo or x.alvo == "todos" or tr.alvo == "todos"
		saturacao += (0.32 if mesmo else 0.16) / (1.0 + float(m.semana - x.solto) / 4.0)
	tr.saturacao = minf(0.85, saturacao)
	var ganho := 1.0 - float(tr.saturacao)
	var forca: float = (tr.nota - 40.0) / 60.0
	var impulso := 1.0 + 0.28 * log(1.0 + verba / maxf(m.indice() * 0.1, 0.0001))
	f.hype += ganho * maxf(0.0, 2.0 + 11.0 * forca) * (0.6 if tr.seg <= 30 else 1.0) * impulso
	var ho: float = tr.itens[5][1]
	if ho < 75.0: f.aj_publico -= ganho * (75.0 - ho) / 9.0
	var alc: float = pow(tr.nota / 60.0, 2.2) * (0.35 + Bilheteria.estrela(m, f) * 2.4 + f.hype / 60.0)
	tr.vistas = snappedf(clampf(alc * impulso * (4.0 if m.ano() >= 2006 else 0.8) * m.rng.randf_range(0.75, 1.35), 0.02, 180.0), 0.01)
	tr.incremento = tr.vistas * ganho
	tr.conversao = clampf(ho * 0.0015 * ganho * (0.5 + tr.nota * 0.006), 0.002, 0.3)
	f.campanha_video.append(tr.duplicate(true))
	m.noticia("estreia", "%s divulga %s de %s. %s" % [m.estudio.nome, PECAS[peca].to_lower(), f.titulo, "Ninguém fala de outra coisa." if tr.nota >= 78 else ("A recepção é boa." if tr.nota >= 58 else "A recepção é morna.")], f.id)
	Critica.comentar(m, f, "anuncio", 3 if tr.nota >= 60 else 1)
	return true


## Quanto a verba de trailer rende com este trailer. Sem trailer próprio, o departamento monta um correto.
static func peso(f: Dictionary) -> float:
	var tr := publicado(f)
	var n: float = tr.nota if not tr.is_empty() and int(tr.get("solto", -1)) >= 0 else 48.0
	return 0.66 + n / 142.0
