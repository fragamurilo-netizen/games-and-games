class_name Aparencia
extends RefCounted
## Retrato de quem não tem ficha na curadoria. Junta o que é conhecido (sexo, idade, altura, peso, país) com os traços que os
## registros públicos trazem (Banco.tracos: tom, textura, prega, cabelo, olhos) e completa o resto com o comum do país.
## O mesmo desenho sai sempre para a mesma pessoa. A ficha leva `aprox`, e a tela diz que o retrato é aproximado.

## Tom médio, desvio, textura (liso..crespo) e prega das pálpebras por região. Cabelo e olhos vêm de Fisico.REGIOES.
const COMUM := {"norte_europa": [0.09, 0.03, [5, 3, 1, 0], 0.25], "america_norte": [0.1, 0.03, [4, 4, 1, 0], 0.25], "sul_europa": [0.14, 0.04, [3, 4, 2, 0], 0.25], "leste_asia": [0.15, 0.03, [9, 1, 0, 0], -0.65],
	"sudeste_asia": [0.3, 0.06, [7, 2, 0, 0], -0.25], "sul_asia": [0.42, 0.09, [5, 4, 1, 0], 0.3], "oriente_medio": [0.22, 0.05, [3, 4, 2, 0], 0.3], "africa": [0.8, 0.07, [0, 0, 1, 9], 0.2], "america_latina": [0.2, 0.06, [3, 4, 2, 0], 0.25]}
const BRANCO_NORTE := {"castanho_escuro": 4, "castanho": 5, "castanho_claro": 2, "loiro_escuro": 1, "loiro": 1, "preto": 1}
## Cortes de cada época, do comum ao raro: [até que ano, lista]. Repetido na lista aparece mais.
const CORTES_M := [[1936, ["lambido", "lambido", "lambido", "repartido", "repartido", "lado", "lado", "tras", "tras", "cacheado_curto"]],
	[1957, ["lambido", "lambido", "lado", "lado", "lado", "tras", "tras", "social", "social", "cacheado_curto"]],
	[1966, ["social", "social", "social", "lado", "lado", "lado", "tras", "pompadour", "cacheado_curto"]],
	[1983, ["lado", "lado", "social", "social", "medio_m", "medio_m", "cacheado_curto", "tras", "longo_m"]],
	[3000, ["social", "social", "social", "social", "social", "lado", "lado", "lado", "tras", "tras", "topete", "cacheado_curto", "cacheado_curto", "cesar", "militar", "raspado", "medio_m"]]]
const CORTES_F := [[1924, ["coque", "coque", "coque", "ondas_20", "ondas_20", "longo_cachos", "cachos_curtos"]],
	[1935, ["ondas_20", "ondas_20", "ondas_20", "melindrosa", "coque"]],
	[1957, ["diva_40", "diva_40", "ondas_50", "ondas_50", "ondas_50", "coque", "rolinhos"]],
	[1967, ["capacete_60", "ondas_50", "chanel", "chanel", "medio", "coque", "chanel"]],
	[1980, ["longo_70", "longo_70", "longo_liso", "farrah", "medio", "medio", "chanel", "longo_ondas"]],
	[1993, ["permanente", "farrah", "medio", "medio", "chanel", "chanel", "longo_ondas", "longo_liso"]],
	[3000, ["longo_ondas", "longo_ondas", "longo_liso", "longo_lado", "longo_lado", "medio", "medio", "chanel", "chanel", "longo_cachos", "longo_ondas", "rabo", "coque", "franja_veu", "chanel_franja"]]]
const CORTES_SENHORA := ["chanel", "chanel", "chanel", "medio", "medio", "ondas_50", "cachos_curtos", "coque"]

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
		"batom": 0.5 * fem, "sombra": 0.38 * fem, "brinco": absi(hash([p.id, "brinco"])) % 3 if fem > 0.5 else 0, "aprox": true}, true)
	for k in Fisico.FORMA: f[k] = clampf(rng.randfn(0.0, 0.42), -1.0, 1.0)
	Figurino.Identidade.ossos(f, 0.8)
	f.palpebra = clampf(rng.randfn(c[3], 0.12), -1.0, 1.0)
	if fem > 0.5:      # sem medida do rosto, os sinais que se leem de longe ficam do lado feminino: maxilar fino, sobrancelha leve, boca cheia
		f.mandibula = minf(f.mandibula, 0.1) - 0.3
		f.queixo_larg = minf(f.queixo_larg, 0.1) - 0.25
		f.sob_esp = minf(f.sob_esp, 0.0) - 0.2
		f.sob_arco = maxf(f.sob_arco, 0.0) + 0.2
		f.labio_sup = clampf(f.labio_sup + 0.25, -0.2, 1.0)
		f.labio_inf = clampf(f.labio_inf + 0.25, -0.2, 1.0)
		f.orelha = minf(f.orelha, 0.0) - 0.4
	else:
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
	Figurino.Identidade.detalhes(f)
	# Quem trabalha atrás das câmeras usa óculos com mais frequência do que quem vive na frente delas.
	rng.seed = hash([p.id, "oculos"])
	var idade := (mini(ano, int(p.morte)) if int(p.morte) > 0 else ano) - int(p.nasc)
	var tela: bool = int(p.get("bits", 0)) & 1 == 1
	if rng.randf() < (0.04 if tela else 0.2) + (0.1 if idade > 50 else 0.0): f.oculos = ["redondo", "quadrado", "quadrado", "fino", "fino"][rng.randi() % 5]
	f.cabelo = _corte(p, fem, tex, mini(ano, int(p.morte)) if int(p.morte) > 0 else ano, idade)
	return f


## O corte da década em que a pessoa aparece. Quem já morreu fica com o da própria época.
static func _corte(p: Dictionary, fem: float, tex: int, ano: int, idade: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p.id, ano / 10])
	if tex == 3: return Cabelo.sortear(rng, fem, tex, ano)
	var l: Array = []
	for c in (CORTES_F if fem > 0.5 else CORTES_M):
		if ano <= int(c[0]):
			l = c[1]
			break
	if fem > 0.5 and idade > 62 and ano > 1967: l = CORTES_SENHORA
	return l[rng.randi() % l.size()]
