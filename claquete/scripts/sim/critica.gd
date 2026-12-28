class_name Critica
extends RefCounted
## O que o mundo acha do filme: críticos com gosto próprio, plateia por segmento, comentários e jornais de cada época.

## O que cada tipo de plateia sente do tom, da idade e do ritmo.
const TOM_SEG := {"familia": 72.0, "jovens": 55.0, "casais": 62.0, "adultos": 44.0, "maduros": 50.0, "cinefilos": 34.0}


static func avaliar(m: Mundo, f: Dictionary) -> void:
	var g: Dictionary = Banco.generos[f.genero]
	var fm: Dictionary = Banco.mercado.formatos[f.formato]
	var final: Array = Producao.FINAIS[f.corte.final]
	f.sorte_critica = f.get("sorte_critica", m.rng.randfn(0, 3.0))
	f.sorte_publico = f.get("sorte_publico", m.rng.randfn(0, 3.0))
	var base_c: float = f.qualidade + float(g.critica) + (f.partes.original - 52.0) * 0.17 + (50.0 - f.tom) * 0.03 + f.aj_critica + final[1] + float(fm.critica) * (1.0 if m.ano() > 1968 or f.formato != "pb" else 0.0) + f.sorte_critica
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
		f.resenhas.append({"c": i, "nota": int(n), "txt": _texto(m, f, cr, n, visto)})
	f.resenhas.sort_custom(func(a, b): return a.nota > b.nota)
	if not lista.is_empty(): f.critica = clampf(soma / lista.size() * 0.75 + f.critica * 0.25, 3, 99)
	# Distribuição das notas do público, de 0,5 a 5 estrelas.
	var h := []
	var d := 13.0 + absf(f.partes.original - 50.0) * 0.12
	for k in 10:
		var x := 10.0 * k + 7.0
		h.append(exp(-pow(x - f.publico_nota - 6.0, 2.0) / (2.0 * d * d)) + (0.05 if k in [0, 9] else 0.0))
	var t := 0.0
	for x in h: t += x
	f.histograma = h.map(func(x): return x / t)


static func _texto(m: Mundo, f: Dictionary, cr: Dictionary, nota: float, visto: Dictionary) -> String:
	var R: Dictionary = Banco.publico.resenha
	var faixa := "0"
	for x in ["80", "65", "48"]:
		if nota >= x.to_float():
			faixa = x
			break
	var ks := visto.keys()
	ks.sort_custom(func(a, b): return visto[a] * (0.6 + 0.2 * float(cr.pesos[a])) > visto[b] * (0.6 + 0.2 * float(cr.pesos[b])))
	var t := [m.sortear(R.abre[faixa])]
	var bom: String = ks[0]
	var ruim: String = ks[-1]
	if nota >= 60.0:
		t.append(m.sortear(R.bom[bom]))
		var ant: Array = f.cenas.filter(func(c): return c.antologica and c.corte)
		if not ant.is_empty() and m.rng.randf() < 0.55: t.append(String(m.sortear(R.cena)).replace("{c}", ant[0].nome))
		elif nota < 78.0 and visto[ruim] < 62.0: t.append(m.sortear(R.ruim[ruim]))
	else:
		t.append(m.sortear(R.ruim[ruim]))
		if visto[bom] >= 66.0: t.append("Salva-se algo: " + _min(m.sortear(R.bom[bom])))
	return " ".join(t).format({"f": f.titulo, "d": m.pessoa(f.equipe.direcao.id).nome, "a": m.pessoa(f.papeis[0].ator).nome})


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
