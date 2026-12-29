class_name Aparencia
extends RefCounted
## Retrato de quem não tem ficha na curadoria. Junta o que é conhecido (sexo, idade, altura, peso, país) com os traços que os
## registros públicos trazem (Banco.tracos: tom, textura, prega, cabelo, olhos) e completa o resto com o comum do país.
## O mesmo desenho sai sempre para a mesma pessoa. A ficha leva `aprox`, e a tela diz que o retrato é aproximado.

## Tom médio, desvio, textura (liso..crespo) e prega das pálpebras por região. Cabelo e olhos vêm de Fisico.REGIOES.
const COMUM := {"norte_europa": [0.09, 0.03, [5, 3, 1, 0], 0.25], "america_norte": [0.1, 0.03, [4, 4, 1, 0], 0.25], "sul_europa": [0.14, 0.04, [3, 4, 2, 0], 0.25], "leste_asia": [0.15, 0.03, [9, 1, 0, 0], -0.65],
	"sudeste_asia": [0.3, 0.06, [7, 2, 0, 0], -0.25], "sul_asia": [0.42, 0.09, [5, 4, 1, 0], 0.3], "oriente_medio": [0.22, 0.05, [3, 4, 2, 0], 0.3], "africa": [0.8, 0.07, [0, 0, 1, 9], 0.2], "america_latina": [0.2, 0.06, [3, 4, 2, 0], 0.25]}
const BRANCO_NORTE := {"castanho_escuro": 4, "castanho": 5, "castanho_claro": 2, "loiro_escuro": 1, "loiro": 1, "preto": 1}
const PENTEADOS_M := ["social", "social", "social", "lado", "lado", "tras", "tras", "topete", "cacheado_curto", "medio_m"]
const PENTEADOS_F := ["longo_ondas", "longo_ondas", "longo_liso", "longo_lado", "medio", "medio", "chanel", "longo_cachos"]


static func ficha(p: Dictionary, ano: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p.id, "retrato"])
	var fem := 1.0 if p.sexo == "F" else 0.0
	var reg := Figurino.regiao(p.pais)
	var c: Array = COMUM[reg]
	var r: Array = Fisico.REGIOES[reg]
	var f := Fisico.nova(fem)
	var tex := int(Fisico.pesado(rng, {"0": c[2][0], "1": c[2][1], "2": c[2][2], "3": c[2][3]}))
	f.merge({"altura": float(p.altura), "peso": float(p.peso), "semente": hash(p.id) & 0x7fffffff, "pele": clampf(rng.randfn(c[0], c[1]), 0.02, 0.95), "subtom": rng.randf_range(-0.5, 0.5),
		"cor": Fisico.pesado(rng, BRANCO_NORTE if reg == "america_norte" else r[1]), "olhos": Fisico.pesado(rng, r[2]), "gris_ini": rng.randf_range(40, 54), "gris_vel": rng.randf_range(0.8, 1.3),
		"batom": 0.32 * fem, "sombra": 0.25 * fem, "aprox": true}, true)
	for k in Fisico.FORMA: f[k] = clampf(rng.randfn(0.0, 0.42), -1.0, 1.0)
	f.palpebra = clampf(rng.randfn(c[3], 0.12), -1.0, 1.0)
	if fem < 0.5:
		f.barba = ["", "", "", "", "rala", "rala", "bigode" if ano < 1990 else "curta", "cavanhaque"][rng.randi() % 8]
		if rng.randf() < 0.3: f.merge({"calv_ini": rng.randf_range(28, 50), "calv_vel": rng.randf_range(0.5, 1.4)}, true)
	var t: Array = Banco.tracos.get(String(p.id).substr(1), [])
	if t:
		if int(t[0]) >= 0: f.pele = clampf(int(t[0]) / 100.0 + rng.randf_range(-0.04, 0.04), 0.02, 0.95)
		if int(t[1]) >= 0: tex = int(t[1])
		if int(t[2]) < 9: f.palpebra = int(t[2]) / 10.0
		if t[3] != "": f.cor = t[3]
		if t[4] != "": f.olhos = t[4]
		if int(t[0]) > 45: # a pele escura não anda com cabelo e olhos do norte da Europa
			if t[3] == "": f.cor = "preto"
			if t[4] == "": f.olhos = "castanho_escuro"
			f.labio_sup = clampf(f.labio_sup + 0.35, -1, 1)
			f.labio_inf = clampf(f.labio_inf + 0.35, -1, 1)
		elif int(t[2]) < 0:
			if t[3] == "": f.cor = "preto"
			if t[4] == "": f.olhos = "castanho_escuro"
	if reg == "africa" and not t: f.nariz_larg = clampf(f.nariz_larg + 0.35, -1, 1)
	f.textura = tex
	# Penteado discreto quando a época deixa; senão, um da década.
	var l: Array = PENTEADOS_F if fem > 0.5 else PENTEADOS_M
	var e: String = l[rng.randi() % l.size()]
	var q: Dictionary = Cabelo.ESTILOS.get(e, {})
	if tex == 3 or q.is_empty() or ano < int(q.e[0]) or ano > int(q.e[1]):
		rng.seed = hash([p.id, ano / 10])
		e = Cabelo.sortear(rng, fem, tex, ano)
	f.cabelo = e
	return f
