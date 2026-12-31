class_name Critica
extends RefCounted
## O que o mundo acha do filme: críticos com gosto próprio, plateia por segmento, comentários e jornais de cada época.

## O que cada tipo de plateia sente do tom, da idade e do ritmo.
const TOM_SEG := {"familia": 72.0, "jovens": 55.0, "casais": 62.0, "adultos": 44.0, "maduros": 50.0, "cinefilos": 34.0}


static func avaliar(m: Mundo, f: Dictionary) -> void:
	var g: Dictionary = Banco.generos[f.genero]
	var fm: Dictionary = Banco.mercado.formatos[f.formato]
	var final: Array = Producao.FINAIS[f.corte.final]
	if not f.has("sorte_critica"): f.sorte_critica = m.rng.randfn(0, 3.0)
	if not f.has("sorte_publico"): f.sorte_publico = m.rng.randfn(0, 3.0)
	var base_c: float = f.qualidade + float(g.critica) + (f.partes.original - 52.0) * 0.17 + (50.0 - f.tom) * 0.03 + f.aj_critica + final[1] + float(fm.critica) * (1.0 if m.ano() > 1968 or f.formato != "pb" else 0.0) + f.sorte_critica + float(Regras.v(m, "critica"))
	var base_p: float = f.qualidade + 8.5 + (f.partes.comercial - 50.0) * 0.17 + (f.comp.efeitos - 60.0) * 0.06 + f.aj_publico + final[2] + f.sorte_publico
	if f.formato == "mudo" and m.ano() >= 1930: base_p -= 9.0
	f.base_critica = base_c
	f.seg = {}
	var tot := 0.0
	var peso := 0.0
	for s in Banco.mercado.segmentos:
		var gosto := float(g.seg[s])
		if f.genero2 != "": gosto = gosto * 0.8 + float(Banco.generos[f.genero2].seg[s]) * 0.2
		var v := base_p + (gosto - 0.68) * 19.0 - absf(f.tom - TOM_SEG[s]) * 0.1
		if s == "cinefilos": v = v * 0.45 + base_c * 0.55 + 3.0
		if s == "familia" and f.publico in ["16", "18"]: v -= 14.0
		if s == "familia" and f.tecnica != "live": v += 7.0
		if s == "jovens" and f.publico == "livre" and f.tecnica == "live": v -= 5.0
		f.seg[s] = clampf(v, 3, 99)
		var w := float(Banco.mercado.segmentos[s].peso) * gosto
		tot += f.seg[s] * w
		peso += w
	f.publico_nota = clampf(tot / peso, 3, 99)
	f.critica = clampf(base_c, 3, 99)


# ---------------------------------------------------------------- críticos

static func criticos(ano: int) -> Array:
	var v := []
	for i in Banco.publico.criticos.size():
		var c: Dictionary = Banco.publico.criticos[i]
		if ano >= int(c.de) and ano <= int(c.ate): v.append(i)
	return v


## Cada crítico pesa os componentes do próprio jeito. A nota do filme na crítica passa a ser a média de quem viu.
static func resenhar(m: Mundo, f: Dictionary) -> void:
	var c: Dictionary = f.comp
	var visto := {"roteiro": c.roteiro, "direcao": c.direcao, "elenco": c.elenco, "visual": c.fotografia * 0.5 + c.arte * 0.5, "espetaculo": c.efeitos * 0.6 + c.cenas * 0.4, "original": f.partes.original, "emocao": f.partes.personagens * 0.5 + c.musica * 0.25 + c.elenco * 0.25}
	var media := 0.0
	for k in visto: media += visto[k] / visto.size()
	f.resenhas = []
	var soma := 0.0
	var lista := criticos(m.ano())
	var ditas := {}
	for i in lista:
		var cr: Dictionary = Banco.publico.criticos[i]
		var s := 0.0
		var p := 0.0
		for k in cr.pesos:
			s += (visto[k] - media) * float(cr.pesos[k])
			p += float(cr.pesos[k])
		var n: float = f.base_critica + s / maxf(1.0, p) * 0.75 - float(cr.rigor) * 1.1 + 1.0 + m.rng.randfn(0.0, 4.5)
		if f.genero in cr.gosta: n += 4.5
		if f.genero in cr.evita: n -= 6.5
		n = clampf(n, 2, 100)
		soma += n
		f.resenhas.append({"c": i, "nota": int(n), "txt": _texto(m, f, cr, n, visto, ditas)})
	f.resenhas.sort_custom(func(a, b): return a.nota > b.nota)
	if not lista.is_empty(): f.critica = clampf(soma / lista.size() * 0.75 + f.critica * 0.25, 3, 99)
	# Até a primeira sessão ainda não há votos. O corte, a promessa de
	# campanha e as expectativas ficam congelados para toda a pesquisa.
	f.histograma = []
	f.plateia = _questionario(f)


static func _questionario(f: Dictionary) -> Dictionary:
	var tr := Trailer.publicado(f)
	var prometido := Trailer.genero(f, tr.get("promessa", "fiel"))
	var titulo: float = f.get("lembranca", 60.0)
	var a := {"n": 0, "soma": 0, "quadrados": 0, "votos": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
		"grupos": {}, "evolucao": [], "cenas": [], "promessa": prometido, "recomenda": 0.0, "rejeita": 0.0, "desvio": 0.0}
	var campanha := 0.0
	for canal in f.marketing: campanha += f.marketing[canal]
	for s in Banco.mercado.segmentos:
		var gosto := float(Banco.generos[f.genero].seg[s])
		var expectativa := float(Banco.generos[prometido].seg[s])
		var peso: float = Banco.mercado.segmentos[s].peso * (gosto * 0.37 + expectativa * 0.63)
		for canal in f.marketing:
			if s in Banco.mercado.canais[canal].seg: peso *= 1.0 + 0.42 * f.marketing[canal] / maxf(0.001, campanha)
		if s == tr.get("alvo", ""): peso *= 1.6
		if s == "familia" and f.publico in ["16", "18"]: peso *= 0.04
		if s == "cinefilos": peso *= 1.38 if f.gancho_campanha == "critica" else 0.95
		if s == "jovens": peso *= 1.30 if f.gancho_campanha == "espetaculo" else 1.0
		if s in ["casais", "familia"]: peso *= 0.92 + f.capa_nota / 430.0
		if s == "maduros": peso *= 0.90 + titulo / 600.0
		var base: float = f.seg[s] - maxf(0.0, expectativa - gosto) * 27.0
		a.grupos[s] = {"peso": peso, "base": base, "soma": 0, "n": 0}
	for c in f.cenas:
		if not c.corte: continue
		var divisao := absf(f.tom - 55.0) * 0.12 + maxf(0.0, f.partes.original - 55.0) * 0.16
		if c.nota < 54: divisao += 7.0
		a.cenas.append({"nome": c.nome, "nota": c.nota, "divisao": divisao, "soma": 0, "quadrados": 0, "n": 0})
	if a.cenas and f.corte.final in ["amargo", "aberto"]: a.cenas[-1].divisao += 17.0
	return a


## Uma entrevista por ingresso, limitada à amostra semanal. O público que
## chega mais tarde escolhe também pelas recomendações do próprio grupo.
static func ouvir(m: Mundo, f: Dictionary, ingressos: float) -> void:
	if ingressos <= 0.0: return
	if not f.has("plateia"): f.plateia = _questionario(f)
	var a: Dictionary = f.plateia
	var qtd := mini(floori(ingressos * 1000000.0), clampi(roundi(190 * sqrt(ingressos)), 12, 380))
	if qtd <= 0: return
	var total := 0.0
	var grupos := []
	for g in a.grupos.values():
		var eco := clampf(0.55 + g.soma / maxf(1, g.n) / 130.0, 0.55, 1.35) if g.n else 1.0
		total += g.peso * eco
		grupos.append([total, g])
	var soma := 0
	for i in qtd:
		var limiar := m.rng.randf() * total
		var grupo: Dictionary = grupos[-1][1]
		for linha in grupos:
			if linha[0] >= limiar:
				grupo = linha[1]
				break
		var nota: float = grupo.base + m.rng.randfn(0.0, 9.0)
		if a.cenas:
			var cena: Dictionary = m.sortear(a.cenas)
			var reacao: float = (cena.nota - 65.0) * 0.2 + cena.divisao * (1 if m.rng.randf() < 0.5 else -1)
			nota += reacao
			cena.soma += reacao
			cena.quadrados += reacao * reacao
			cena.n += 1
		var voto := clampi(roundi(nota / 10.0), 1, 10)
		a.votos[voto - 1] += 1
		grupo.n += 1
		grupo.soma += voto * 10
		soma += voto * 10
		a.quadrados += voto * voto * 100
	a.n += qtd
	a.soma += soma
	f.histograma = a.votos.map(func(x): return float(x) / a.n)
	f.publico_nota = float(a.soma) / a.n
	a.recomenda = f.histograma[7] + f.histograma[8] + f.histograma[9]
	a.rejeita = f.histograma[0] + f.histograma[1] + f.histograma[2] + f.histograma[3]
	a.desvio = sqrt(maxf(0.0, float(a.quadrados) / a.n - f.publico_nota * f.publico_nota))
	a.evolucao.append({"s": m.semana, "n": qtd, "nota": float(soma) / qtd})
	for s in a.grupos:
		var g: Dictionary = a.grupos[s]
		if g.n: f.seg[s] = float(g.soma) / g.n
	for c in a.cenas:
		if c.n: c.desvio = sqrt(maxf(0.0, float(c.quadrados) / c.n - pow(float(c.soma) / c.n, 2)))


static func _texto(m: Mundo, f: Dictionary, cr: Dictionary, nota: float, visto: Dictionary, ditas := {}) -> String:
	var R: Dictionary = Banco.publico.resenha
	var faixa := "0"
	for x in ["80", "65", "48"]:
		if nota >= x.to_float():
			faixa = x
			break
	var ks := visto.keys()
	ks.sort_custom(func(a, b): return visto[a] * (0.6 + 0.2 * float(cr.pesos[a])) > visto[b] * (0.6 + 0.2 * float(cr.pesos[b])))
	var t := [_nova(m, R.abre[faixa], ditas)]
	var bom: String = ks[0]
	var ruim: String = ks[-1]
	if nota >= 60.0:
		t.append(_nova(m, R.bom[bom], ditas))
		var ant: Array = f.cenas.filter(func(c): return c.antologica and c.corte)
		if not ant.is_empty() and m.rng.randf() < 0.55: t.append(_nova(m, R.cena, ditas).replace("{c}", ant[0].nome))
		elif nota < 78.0 and visto[ruim] < 62.0: t.append(_nova(m, R.ruim[ruim], ditas))
	else:
		t.append(_nova(m, R.ruim[ruim], ditas))
		if visto[bom] >= 66.0: t.append("Salva-se algo: " + _min(_nova(m, R.bom[bom], ditas)))
	return " ".join(t).format({"f": f.titulo, "d": m.pessoa(f.equipe.direcao.id).nome, "a": m.pessoa(f.papeis[0].ator).nome})


## Sorteia uma frase e, se outro crítico já a usou neste filme, passa para a seguinte.
static func _nova(m: Mundo, v: Array, ditas: Dictionary) -> String:
	var i: int = v.find(m.sortear(v))
	for k in v.size():
		var t: String = v[(i + k) % v.size()]
		if ditas.has(t): continue
		ditas[t] = true
		return t
	return v[i]


static func _min(t: String) -> String:
	return t if t.begins_with("{") else t.left(1).to_lower() + t.substr(1)


# ---------------------------------------------------------------- redes, cartas e fóruns

static func era(ano: int) -> Dictionary:
	for e in Banco.publico.eras:
		if ano <= int(e.ate): return e
	return Banco.publico.eras[-1]


## Comentários sobre um filme do jogador. momento: anuncio, estreia, premio
static func comentar(m: Mundo, f: Dictionary, momento: String, quantos := 3) -> void:
	var e := era(m.ano())
	var fr: Dictionary = Banco.publico.frases[e.id]
	var usados := {}
	for i in quantos:
		var hum := momento
		var nota := 0.0
		if momento == "estreia":
			nota = clampf(f.publico_nota + m.rng.randfn(0, 15), 0, 100)
			hum = "bom" if nota >= 68 else ("medio" if nota >= 50 else "ruim")
		var t: String = m.sortear(fr[hum])
		if usados.has(t): continue
		usados[t] = true
		var ant: Array = f.cenas.filter(func(c): return c.antologica and c.corte)
		if t.contains("{c}") and ant.is_empty(): continue
		if t.contains("{a}") and m.fama(f.papeis[0].ator) < 35: continue
		var calor: float = pow(10.0, m.rng.randf_range(0.6, 2.2) + f.hype / 60.0 + (m.estudio.prestigio / 60.0) + Bilheteria.estrela(m, f) * 1.2)
		m.postar(m.sortear(Banco.publico.contas[e.id]), t.format({"f": f.titulo, "a": m.pessoa(f.papeis[0].ator).nome if f.papeis[0].ator != "" else "", "e": m.estudio.nome, "c": ant[0].nome if not ant.is_empty() else ""}), f.id, int(calor), int(calor * m.rng.randf_range(0.05, 0.4)), hum)
