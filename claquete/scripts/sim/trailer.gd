class_name Trailer
extends RefCounted
## Trailer do filme: um roteiro de cortes montado na batida da música, com letreiros da época. A sala de montagem refaz,
## a pessoa mexe corte a corte, e a nota pesa na campanha.
## f.trailer = {cortes, promessa, seg, revela, semente, solto, nota, itens, vistas}
## corte: {t, dur, cena, plano, foco, sem, mov, trans, txt, sub, parte}. t: quadro, cartela, estudio, credito, titulo, data, preto, selo.

const DURACOES := {30: "Teaser, 30 s", 60: "Trailer, 1 min", 90: "Trailer longo, 1 min 30"}
const REVELA := ["Quase nada", "O bastante", "O filme inteiro"]
const MOVS := {"aprox": "Aproxima", "afasta": "Afasta", "dir": "Corre à direita", "esq": "Corre à esquerda", "sobe": "Sobe", "desce": "Desce", "treme": "Câmera na mão", "fixo": "Parada"}
const TRANS := {"corte": "Corte seco", "fade": "Fusão", "preto": "Pelo preto", "flash": "Clarão", "iris": "Íris", "cortina": "Cortina"}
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
	return cenas_prontas(f, 2).size() >= 4


## Cenas que já existem em película. revela 0 esconde a segunda metade; 1 guarda o final; 2 mostra tudo.
static func cenas_prontas(f: Dictionary, revela: int) -> Array:
	var teto: int = [4, 5, 9][revela]
	var v := []
	for i in f.cenas.size(): if int(f.cenas[i].filmada) >= 0 and int(f.cenas[i].slot) <= teto: v.append(i)
	return v


## Enquadramentos possíveis numa cena.
static func enquadra(f: Dictionary, k: int) -> Array:
	var n: int = f.cenas[k].quem.size()
	return Quadro.PLANOS.keys().filter(func(p): return p == "vazio" or (p == "detalhe" and Banco.trailers.adereco.has(f.cenas[k].set)) or (p not in ["vazio", "detalhe"] and n > (1 if p in ["dois", "ombro"] else 0)))


static func genero(f: Dictionary, promessa: String) -> String:
	var g: String = Banco.trailers.promessas[promessa].genero
	return f.genero if g == "" else g


static func musica(f: Dictionary, tr: Dictionary) -> Dictionary:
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
	tr.merge({"solto": -1, "nota": 0.0, "itens": [], "vistas": 0.0})
	var r := RandomNumberGenerator.new()
	r.seed = tr.semente
	var g := genero(f, tr.promessa)
	var ano: int = m.ano()
	var e := era(ano)
	var b: float = 60.0 / float(musica(f, tr).bpm)   # uma batida
	var ks := cenas_prontas(f, tr.revela)
	if ks.size() < 3: ks = cenas_prontas(f, 2)
	if ks.is_empty(): return tr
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
				if p in ["dois", "ombro"] and n < 2 or (n == 0 and p not in ["vazio", "detalhe"]): continue
				if p == "detalhe" and not Banco.trailers.adereco.has(f.cenas[k].set): continue
				for q in (n if p in ["close", "medio", "ombro"] else 1):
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
	var fr: Array = Banco.trailers.frases[g]
	var falas: Array = fr[r.randi() % fr.size()].map(func(x): return _nomes(f, x))
	var gritos: Array = Banco.trailers.gritos[g]
	var troca: String = {"mudo": "iris", "classico": "cortina", "moderno": "corte", "video": "fade", "atual": "preto"}[e]
	var le := func(s: float) -> float: return maxf(2.0, roundf(s / b))   # tempo de leitura, em batidas inteiras
	var v := []
	var curto: bool = tr.seg <= 30
	var longo: bool = tr.seg >= 90
	# abertura: a marca da casa, o lugar e a primeira frase
	v.append(_corte("estudio", b * le.call(2.4 if curto else 3.2), "abre", {"txt": m.estudio.nome, "trans": "fade"}))
	var n_abre := 1 if curto else (4 if longo else 3)
	var abre := [["vazio", "geral"], ["geral", "medio"], ["close", "dois"], ["detalhe", "medio"]]
	for i in n_abre:
		var q: Dictionary = pega.call(calmas, abre[i])
		v.append(_corte("quadro", b * (4 if curto else (6 if i == 0 else 4)), "abre", q.merged({"mov": mov.call("abre"), "trans": "fade" if e != "mudo" else "iris"})))
		if e == "classico":
			if i < gritos.size() - 1: v[-1].txt = gritos[i]
		elif i < 2: v.append(_corte("cartela", b * le.call(2.3 if ano >= 1929 else 3.2), "abre", {"txt": falas[i], "trans": troca if i == 0 else "corte"}))
	# virada
	if not curto:
		v.append(_corte("preto", b * 1, "vira"))
		v.append(_corte("quadro", b * 3, "vira", pega.call(fortes, ["close", "contra", "ombro"]).merged({"mov": "aprox", "trans": "flash" if ano >= 1965 else "corte"})))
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
	var passos: Array = [[3, 2], [2, 2, 2], [2, 1, 2], [2, 1, 1, 1], [1, 1, 1, 1]] if longo else ([[2, 1]] if curto else [[3, 2], [2, 2], [2, 1, 1], [1, 1, 1]])
	for i in passos.size():
		for x in passos[i]: v.append(_corte("quadro", b * x, "sobe", pega.call(fortes if r.randf() < 0.65 else ks, ["medio", "dois", "geral", "ombro", "close", "contra", "detalhe"]).merged({"mov": mov.call("sobe"), "trans": "cortina" if e == "classico" and r.randf() < 0.3 else "corte"})))
		if i < cred.size(): v.append(_corte("credito", b * le.call(1.7 if ano < 1980 else 1.35), "sobe", {"txt": cred[i][1], "sub": cred[i][0]}))
	for i in range(passos.size(), cred.size()): v.append(_corte("credito", b * le.call(1.35), "sobe", {"txt": cred[i][1], "sub": cred[i][0]}))
	# clímax: rajada
	var rajada := 6 if curto else (18 if longo else 12)
	if ano < 1965: rajada = rajada / 2
	for i in rajada:
		var meio: bool = ano >= 1965 and (i % 4 > 1 or i > rajada * 0.6)
		v.append(_corte("quadro", b * (0.5 if meio else (2.0 if ano < 1965 and b < 0.62 else 1.0)), "climax", pega.call(fortes, ["close", "contra", "geral", "medio", "ombro", "dois"]).merged({"mov": mov.call("climax"), "trans": "flash" if ano >= 1975 and i % 5 == 4 else "corte"})))
	# final: silêncio, título, última imagem e a data
	if ano >= 1970: v.append(_corte("preto", b * le.call(1.1), "fim"))
	if ano >= 1970 and not curto: v.append(_corte("quadro", b * 3, "fim", pega.call(fortes, ["close"]).merged({"mov": "aprox", "trans": "fade"})))
	v.append(_corte("titulo", b * le.call(4.4), "fim", {"trans": "corte" if e in ["atual", "video"] else "fade"}))
	if g in ["comedia", "terror", "suspense"] and ano >= 1970 and not curto: v.append(_corte("quadro", b * 2, "fim", pega.call(fortes, ["close", "contra"]).merged({"mov": "treme" if g == "terror" else "fixo"})))
	v.append(_corte("data", b * le.call(3.4), "fim", {"txt": _data(m, f, e), "sub": f.capa.get("frase", "") if not f.capa.is_empty() else "", "trans": "fade" if e != "atual" else "corte"}))
	# acerta a duração pedida esticando só os planos longos
	var sobra: float = tr.seg - duracao(v)
	var estica: Array = v.filter(func(x): return x.t == "quadro" and x.parte in ["abre", "sobe"] and x.dur >= b * 1.9)
	if sobra > b and estica.size():
		var cada := floorf(sobra / b / estica.size())
		for x in estica: x.dur += b * minf(cada, 3.0)
	tr.cortes = v
	tr.ano = ano
	avaliar(m, f, tr)
	return tr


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
	it.append(["Curiosidade", clampf(cu, 5, 99), "Dá vontade de saber o resto." if cu > 72 else "Quem viu o trailer já viu o filme."])
	# 4. clareza
	var tem := func(t: String) -> bool: return v.any(func(c): return c.t == t)
	var cl := 34.0 + (30.0 if tem.call("titulo") else 0.0) + (12.0 if tem.call("data") else 0.0) + (14.0 if v.any(func(c): return c.t == "cartela" or c.txt != "" and c.t == "quadro") else 0.0)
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


## Lança o trailer: uma vez por filme, antes da estreia. Dá assunto, mexe nas redes e fica valendo para a campanha.
static func soltar(m: Mundo, f: Dictionary) -> bool:
	var tr: Dictionary = f.get("trailer", {})
	if tr.is_empty() or int(tr.solto) >= 0 or f.lancado >= 0: return false
	avaliar(m, f, tr)
	tr.solto = m.semana
	var forca: float = (tr.nota - 40.0) / 60.0
	f.hype += maxf(0.0, 2.0 + 11.0 * forca) * (0.6 if tr.seg <= 30 else 1.0)
	var ho: float = tr.itens[5][1]
	if ho < 75.0: f.aj_publico -= (75.0 - ho) / 9.0
	var alc: float = pow(tr.nota / 60.0, 2.2) * (0.35 + Bilheteria.estrela(m, f) * 2.4 + f.hype / 60.0)
	tr.vistas = snappedf(clampf(alc * (4.0 if m.ano() >= 2006 else 0.8) * m.rng.randf_range(0.75, 1.35), 0.02, 180.0), 0.01)
	m.noticia("estreia", "%s solta o trailer de %s. %s" % [m.estudio.nome, f.titulo, "Ninguém fala de outra coisa." if tr.nota >= 78 else ("A recepção é boa." if tr.nota >= 58 else "A recepção é morna.")], f.id)
	Critica.comentar(m, f, "anuncio", 3 if tr.nota >= 60 else 1)
	m.salvar()
	return true


## Quanto a verba de trailer rende com este trailer. Sem trailer próprio, o departamento monta um correto.
static func peso(f: Dictionary) -> float:
	var tr: Dictionary = f.get("trailer", {})
	var n: float = tr.nota if not tr.is_empty() and int(tr.get("solto", -1)) >= 0 else 48.0
	return 0.66 + n / 142.0
