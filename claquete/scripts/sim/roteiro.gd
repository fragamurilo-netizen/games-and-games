class_name Roteiro
extends RefCounted
## Gera roteiros: título, enredo, papéis e uma qualidade escondida que o jogador só conhece por leitura.


static func criar(m, genero := "", qualidade_base := -1.0, extra := {}) -> Dictionary:
	var d: Dictionary = Banco.roteiros
	if genero == "":
		genero = m.sortear(Banco.generos.keys())
	var g2: String = extra.get("genero2", "")
	if g2 == "" and m.rng.randf() < 0.6:
		g2 = m.sortear(Banco.generos.keys())
	if g2 == genero:
		g2 = ""
	var tema: String = extra.get("tema", "")
	if tema == "":
		tema = m.sortear(d.temas.keys())
	var sexo: String = "M" if m.rng.randf() < 0.5 else "F"
	var prot: Array = m.sortear(d.protagonistas[genero])
	var alvo: float = qualidade_base if qualidade_base >= 0.0 else m.rng.randfn(55.0, 14.0)
	var q: float = clampf(alvo + afinidade(tema, genero) * 4.0, 12.0, 98.0)
	var frase: String = prot[0 if sexo == "M" else 1]
	var r := {
		"id": m.novo_id("s"), "titulo": extra.get("titulo", ""), "genero": genero, "genero2": g2, "tema": tema,
		"q": q, "original": clampf(m.rng.randfn(55.0, 18.0), 5.0, 99.0),
		"comercial": clampf(m.rng.randfn(52.0, 14.0) + (6.0 if genero in ["acao", "aventura", "fantasia", "comedia"] else 0.0), 8.0, 98.0),
		"autor": m.sortear(d.roteiristas), "reescritas": 0, "franquia": extra.get("franquia", ""), "parte": extra.get("parte", 1),
		"enredo": "%s%s %s %s, mas %s." % [frase.left(1).to_upper(), frase.substr(1), m.sortear(d.cenarios), m.sortear(d.situacoes), m.sortear(d.viradas)],
		"papeis": _papeis(m, genero, sexo),
	}
	if r.titulo == "":
		r.titulo = titulo(m, genero)
	r.preco = snappedf(0.12 + pow(q / 100.0, 3.0) * 4.2 * m.rng.randf_range(0.7, 1.3), 0.01)
	r.leitura = ler(m, r)
	return r


static func titulo(m, genero: String) -> String:
	for i in 30:
		var t: String = m.sortear(Banco.roteiros.titulos[genero])
		if m.rng.randf() < 0.85:
			t += " " + m.sortear(Banco.roteiros.titulos.comum.complementos)
		if not m.titulos.has(t):
			m.titulos[t] = true
			return t
	var reserva := "%s %d" % [m.sortear(Banco.roteiros.titulos[genero]), m.rng.randi_range(2, 99)]
	return reserva


static func afinidade(tema: String, genero: String) -> int:
	var t: Dictionary = Banco.roteiros.temas[tema]
	return 1 if genero in t.bom else (-1 if genero in t.ruim else 0)


## Nota estimada pelo departamento de roteiro. Erra menos conforme o nível sobe.
static func ler(m, r: Dictionary) -> int:
	var erro: float = 15.0 - 2.6 * m.nivel("roteiro")
	return int(clampf(r.q + m.rng.randfn(0.0, erro), 5, 99))


static func _papeis(m, genero: String, sexo: String) -> Array:
	var fora := []
	var nomes: Dictionary = Banco.roteiros.personagens
	var usados := {}
	var tipos := [["protagonista", 1.0], ["coprotagonista", 0.7], ["antagonista" if genero != "romance" and genero != "comedia" else "coadjuvante", 0.4], ["coadjuvante", 0.3]]
	if m.rng.randf() < 0.4:
		tipos.append(["participação", 0.12])
	for i in tipos.size():
		var s: String = sexo if i == 0 else ("F" if m.rng.randf() < 0.5 else "M")
		if i == 1 and m.rng.randf() < 0.75:
			s = "F" if sexo == "M" else "M"
		var n: String = m.sortear(nomes[s])
		while usados.has(n):
			n = m.sortear(nomes[s])
		usados[n] = true
		var centro: int = m.sortear([24, 30, 34, 38, 42, 48, 56, 66])
		fora.append({"nome": n, "tipo": tipos[i][0], "peso": tipos[i][1], "sexo": s,
			"idade_min": maxi(18, centro - 8), "idade_max": centro + 10, "ator": "", "cache": 0.0, "pct": 0.0})
	return fora
