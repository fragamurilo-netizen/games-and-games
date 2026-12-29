class_name Tomate
extends RefCounted
## O agregador: que parte da crítica recomenda, que parte do público gostou, quem ganha o certificado e o resumo numa frase.
## Filme real usa os números da Wikidata, sem frase inventada. O resto sai das notas da própria partida, sempre igual para o mesmo filme.

const FRESCO := 60
const CERTO := 75
const QUENTE := 90
const POR_EPOCA := [[1915, 14.0], [1940, 26.0], [1965, 42.0], [1985, 64.0], [2000, 125.0], [2012, 205.0], [2024, 265.0]]


## Aceita o filme do jogador, a obra de qualquer estúdio ou só o id. Vazio quando ainda não há o que somar.
static func de(m: Mundo, x: Variant) -> Dictionary:
	if x is String: x = m.filmes[x] if m.filmes.has(x) else m.obra(x)
	if x.is_empty(): return {}
	if x.has("papeis") and x.has("fase"): return _meu(m, x)
	if m.filmes.has(x.id): return _meu(m, m.filmes[x.id])
	if int(x.get("semana_abs", -999999)) > m.semana: return {}
	return _real(m, x) if x.get("real", false) else _outro(m, x)


static func _meu(m: Mundo, f: Dictionary) -> Dictionary:
	if f.get("resenhas", []).is_empty(): return {}
	var k: int = maxi(0, m.semana - f.lancado) if f.lancado >= 0 else 0
	var ano := m.ano0 + floori((m.semana - k) / 52.0)
	var tam: float = Producao.custo_total(f) / m.indice() + f.hype * 0.4
	var frescas: int = f.resenhas.filter(func(r): return int(r.nota) >= FRESCO).size()
	var chefes: int = f.resenhas.size()
	var d := _soma(f.id, f.critica, ano, tam, k, chefes, frescas)
	d.pct_chefes = roundi(100.0 * frescas / chefes)
	if f.get("histograma", []):
		d.pip = roundi(100.0 * (f.histograma[6] + f.histograma[7] + f.histograma[8] + f.histograma[9]))
		d.pip_n = int(f.get("plateia", {}).get("n", 0))
	else: d.pip = _gosto(f.publico_nota)
	d.consenso = _consenso(m, f.id, f.titulo, f.genero, d, _forcas(f))
	return d


static func _outro(m: Mundo, o: Dictionary) -> Dictionary:
	if o.get("critica", 0.0) <= 0.0: return {}
	var k: int = maxi(0, m.semana - int(o.get("semana_abs", m.semana - 90)))
	var d := _soma(o.id, o.critica, int(o.ano), float(o.get("escala", 20.0)) / Banco.indice(int(o.ano)), k)
	d.pip = _gosto(float(o.get("publico_nota", clampf(o.critica * 0.6 + 28.0 + _sorte(o.id + "p") * 11.0, 5, 98))))
	var fs := {}
	for q in Banco.tomate.forca: fs[q] = o.critica + _sorte(o.id + q) * 16.0
	d.consenso = _consenso(m, o.id, o.titulo, o.genero, d, fs)
	return d


static func _real(m: Mundo, o: Dictionary) -> Dictionary:
	var v: Array = Banco.notas.get(String(o.id).substr(1), [0, 0, 0])
	if v[0] <= 0 and v[2] <= 0: return {}
	var muda: float = m.alterados.get(o.id, {}).get("critica", 0.0)
	var d := {"real": true, "pct": clampi(roundi(v[0] + muda), 1, 100) if v[0] > 0 else -1, "n": 0, "meta": int(v[1]), "imdb": v[2] / 10.0, "consenso": ""}
	d.pip = _gosto(v[2] + muda * 0.5) if v[2] > 0 else -1
	d.estado = "" if d.pct < 0 else ("cert" if d.pct >= CERTO and v[1] >= 61 else ("fresco" if d.pct >= FRESCO else "podre"))
	return d


## Quantas críticas saíram até aqui e quantas recomendam. Metade chega na estreia, o resto nas semanas seguintes.
static func _soma(id: String, nota: float, ano: int, tam: float, k: int, chefes := 0, frescas := 0) -> Dictionary:
	var total := Banco.entre(POR_EPOCA, ano) * clampf(0.42 + log(1.0 + maxf(0.0, tam)) / 5.6, 0.32, 1.65) * (1.0 + _sorte(id + "n") * 0.12)
	var n := maxi(chefes + 4, roundi(total * (1.0 - 0.42 * exp(-k / 2.2))))
	var p := _fatia((nota - 59.0) / (15.0 + _sorte(id + "s") * 2.0))
	var boas := mini(n, frescas + roundi((n - chefes) * p))
	var pct := roundi(100.0 * boas / n)
	var media := clampf(nota / 10.0 * 0.86 + 1.1, 1.2, 9.8)
	var cert: bool = pct >= CERTO and n >= Banco.entre(POR_EPOCA, ano) * 0.3
	return {"real": false, "pct": pct, "n": n, "boas": boas, "media": media, "estado": "cert" if cert else ("fresco" if pct >= FRESCO else "podre")}


static func _gosto(nota: float) -> int:
	return clampi(roundi(100.0 * _fatia((nota - 62.0) / 13.0)), 1, 99)


## Parte da curva normal abaixo de z.
static func _fatia(z: float) -> float:
	return 1.0 / (1.0 + exp(-1.65 * z - 0.05 * z * z * z))


## Número de -1 a 1 que depende só do texto.
static func _sorte(t: String) -> float:
	return (absi(hash(t)) % 2001) / 1000.0 - 1.0


static func pipoca(pct: int) -> String:
	return "" if pct < 0 else ("quente" if pct >= QUENTE else ("cheia" if pct >= FRESCO else "virada"))


static func nome(estado: String) -> String:
	return {"cert": "Certificado Fresco", "fresco": "Fresco", "podre": "Podre", "": "Sem nota", "quente": "Público em festa", "cheia": "O público gostou", "virada": "O público torceu o nariz"}[estado]


# ---------------------------------------------------------------- palavras

static func _forcas(f: Dictionary) -> Dictionary:
	var v := {}
	for k in Banco.tomate.forca: v[k] = float(f.partes.original) if k == "original" else float(f.comp.get(k, 50.0))
	if f.tecnica == "live" and float(Banco.generos[f.genero].orc) < 25.0: v.erase("efeitos")
	return v


static func _pega(v: Array, semente: String) -> String:
	return v[absi(hash(semente)) % v.size()]


static func _consenso(m: Mundo, id: String, titulo: String, genero: String, d: Dictionary, fs: Dictionary) -> String:
	var T: Dictionary = Banco.tomate
	var ks := fs.keys()
	ks.sort_custom(func(a, b): return fs[a] > fs[b])
	var b1 := _pega(T.forca[ks[0]], id + "1")
	var b2 := _pega(T.forca[ks[1]], id + "2")
	var w1 := _pega(T.fraqueza[ks[-1]], id + "3")
	var w2 := _pega(T.fraqueza[ks[-2]], id + "4")
	var faixa := "cert" if d.pct >= 78 else ("fresco" if d.pct >= FRESCO else ("misto" if d.pct >= 35 else "podre"))
	var F1 := b1 + " e " + b2
	var F2 := w1 + " e " + w2
	return _pega(T.molde[faixa], id + faixa).format({"f": titulo, "g": T.genero.get(genero, "um filme"), "b1": b1, "b2": b2, "w1": w1, "w2": w2, "F1": F1.left(1).to_upper() + F1.substr(1), "F2": F2.left(1).to_upper() + F2.substr(1)})


## Resenhas curtas de outros veículos, todos inventados, para completar o mural. Não usa o sorteio da partida.
static func trechos(m: Mundo, f: Dictionary, quantos := 12) -> Array:
	var d := de(m, f)
	if d.is_empty() or d.real: return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(f.id + "mural")
	var T: Dictionary = Banco.tomate
	var onde: Array = T.veiculos.duplicate()
	var R: Dictionary = Banco.publico.resenha
	var usados := {}
	var v := []
	for i in mini(quantos, onde.size()):
		var bom: bool = rng.randf() * 100.0 < d.pct
		var nota := clampi(roundi(clampf(rng.randfn(f.critica + (9.0 if bom else -9.0), 7.0), 60.0 if bom else 12.0, 100.0 if bom else 59.0)), 5, 100)
		var fontes: Array = T.olhar[f.genero][0 if bom else 1].duplicate()
		for q in ["roteiro", "visual", "espetaculo", "original", "emocao"]: fontes.append_array(R.bom[q] if bom else R.ruim[q])
		fontes.append_array(R.abre["80" if nota >= 80 else ("65" if nota >= 65 else ("48" if nota >= 48 else "0"))])
		var t: String = fontes[rng.randi() % fontes.size()]
		while usados.has(t): t = fontes[rng.randi() % fontes.size()]
		usados[t] = true
		var j := rng.randi() % onde.size()
		v.append({"veiculo": onde[j], "nota": nota, "bom": bom, "txt": t.format({"f": f.titulo})})
		onde.remove_at(j)
	return v


static func vozes(m: Mundo, f: Dictionary, quantos := 4) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(f.id + "vozes")
	var contas: Array = Banco.publico.contas[Critica.era(m.ano()).id].duplicate()
	var T: Dictionary = Banco.tomate.publico
	var v := []
	var usados := {}
	for i in quantos:
		var nota := clampf(rng.randfn(f.publico_nota, 15.0), 4, 100)
		var fs: Array = T.bom if nota >= 70 else (T.medio if nota >= 50 else T.ruim)
		var t: String = fs[rng.randi() % fs.size()]
		if usados.has(t): continue
		usados[t] = true
		v.append({"conta": contas[rng.randi() % contas.size()], "nota": nota, "txt": t})
	return v


# ---------------------------------------------------------------- listas e consequência

## O que está nas salas agora, ou o ano inteiro. Cada linha: {"o": obra, "t": números}
static func em_cartaz(m: Mundo, quantos := 24) -> Array:
	var v := []
	for x in Rivais.parada(m, m.semana, quantos):
		var t := de(m, x.obra)
		if t: v.append({"o": x.obra, "t": t, "semanas": x.semanas, "renda": x.renda})
	return v


static func do_ano(m: Mundo, ano: int, piores := false, quantos := 10) -> Array:
	var v := []
	for o in Rivais.calendario(m, ano):
		if o.semana_abs > m.semana: continue
		var t := de(m, o)
		if t and t.pct >= 0: v.append({"o": o, "t": t})
	for f in m.filmes.values():
		if f.lancado < 0 or m.ano0 + f.lancado / 52 != ano: continue
		var t := de(m, f)
		if t and not v.any(func(q): return q.o.id == f.id): v.append({"o": m.obra(f.id), "t": t})
	v.sort_custom(func(a, b):
		if a.t.pct != b.t.pct: return a.t.pct < b.t.pct if piores else a.t.pct > b.t.pct
		return a.o.critica < b.o.critica if piores else a.o.critica > b.o.critica)
	return v.slice(0, quantos)


## Uma vez por semana: quem do estúdio acabou de receber o certificado, e quem virou piada.
static func semana(m: Mundo) -> void:
	for f in m.meus("cartaz"):
		if f.get("tomate", "") == "cert" or f.lancado < 0: continue
		var t := de(m, f)
		if t.is_empty(): continue
		if t.estado == "cert" and m.semana > f.lancado:
			f.tomate = "cert"
			m.estudio.prestigio = clampf(m.estudio.prestigio + 0.6, 0, 100)
			m.noticia("critica", "%s recebe o Certificado Fresco, com %d%% de %d críticas a favor." % [f.titulo, t.pct, t.n], f.id)
		elif t.pct < 25 and f.get("tomate", "") == "":
			f.tomate = "podre"
			m.noticia("critica", "%s amarga %d%% no Tomatômetro." % [f.titulo, t.pct], f.id)


## Quanto o selo mexe na conversa de saída do cinema.
static func conversa(f: Dictionary) -> float:
	return {"cert": 0.02, "podre": -0.015}.get(f.get("tomate", ""), 0.0)
