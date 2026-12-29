class_name Fisico
extends RefCounted
## A ficha física de uma pessoa: tudo o que o motor precisa para desenhar rosto, corpo e boneco em qualquer idade.
## É um dicionário simples. Ajustes de forma vão de -1 a 1 e 0 é a média.

const PELE := ["f9e1d1", "f3cfb3", "e9ba96", "dba57b", "c68b5f", "ab7048", "8a5636", "6b4029", "4f2e1f", "3a2118"]
const CABELO := {"preto": "1c1716", "castanho_escuro": "33231b", "castanho": "50352a", "castanho_claro": "7d5839", "loiro_escuro": "a07c4c", "loiro": "cda766",
	"loiro_claro": "e7cf9c", "platinado": "efe6d2", "ruivo_escuro": "6f2f1b", "ruivo": "9d4420", "ruivo_claro": "c9713a", "grisalho": "8f8c89", "branco": "e9e6e1",
	"azul": "2f5fb3", "rosa": "d9709a", "verde": "3b8a63", "roxo": "6b4a9e", "vermelho": "b3202c"}
const OLHOS := {"preto": "20130d", "castanho_escuro": "3b2314", "castanho": "633f20", "mel": "94652b", "verde": "5f7f4c", "azul": "4c7fa8", "azul_claro": "86b1c9", "cinza": "7f8f98"}
const FORMA := ["cab_larg", "testa_larg", "testa_alt", "zigoma", "bochecha", "mandibula", "queixo_larg", "queixo_alt", "orelha", "abano", "olho_tam", "olho_abre",
	"olho_giro", "olho_dist", "olho_fundo", "palpebra", "sob_alt", "sob_esp", "sob_arco", "sob_giro", "nariz_comp", "nariz_larg", "nariz_ponte", "nariz_ponta",
	"nariz_arreb", "boca_larg", "boca_alt", "labio_sup", "labio_inf", "labio_arco"]
const EXPRESSOES := {
	"neutro": {}, "sorriso": {"sorriso": 0.75}, "riso": {"sorriso": 1.0, "abre": 0.55, "pisca": 0.28, "sobr": 0.25}, "serio": {"cenho": 0.3, "sorriso": -0.12},
	"furia": {"cenho": 1.0, "abre": 0.4, "sorriso": -0.45, "pisca": 0.1}, "tristeza": {"cenho": -0.8, "sorriso": -0.6, "pisca": 0.22}, "medo": {"cenho": -0.7, "abre": 0.35, "sobr": 0.8, "arregala": 0.5},
	"surpresa": {"sobr": 1.0, "abre": 0.6, "arregala": 0.6}, "charme": {"sorriso": 0.45, "torto": 1.0, "sobr": 0.15, "pisca": 0.15}, "determinado": {"cenho": 0.65, "sorriso": -0.05, "pisca": 0.12},
	"grito": {"sobr": 0.7, "abre": 1.0, "arregala": 0.7, "cenho": -0.4}, "sono": {"pisca": 0.75}, "olhos_fechados": {"pisca": 1.0, "sorriso": 0.2}}

## Aparência média por região, só para gente inventada. Cada linha: tons de pele, cabelos, olhos, textura (liso..crespo), prega das pálpebras.
const REGIOES := {
	"norte_europa": [[0.0, 0.22], {"loiro": 3, "loiro_escuro": 3, "castanho_claro": 3, "castanho": 2, "ruivo": 1, "ruivo_claro": 1}, {"azul": 4, "azul_claro": 2, "verde": 2, "cinza": 2, "castanho": 2}, [5, 3, 1, 0], 0.3],
	"sul_europa": [[0.12, 0.42], {"castanho_escuro": 4, "castanho": 4, "preto": 2, "castanho_claro": 1}, {"castanho": 4, "castanho_escuro": 3, "mel": 2, "verde": 1, "azul": 1}, [3, 4, 2, 0], 0.3],
	"leste_asia": [[0.06, 0.36], {"preto": 7, "castanho_escuro": 2}, {"castanho_escuro": 6, "preto": 3, "castanho": 1}, [8, 1, 0, 0], -0.75],
	"sudeste_asia": [[0.28, 0.6], {"preto": 8, "castanho_escuro": 1}, {"castanho_escuro": 6, "preto": 3}, [6, 3, 1, 0], -0.3],
	"sul_asia": [[0.32, 0.78], {"preto": 8, "castanho_escuro": 2}, {"castanho_escuro": 6, "preto": 2, "castanho": 2}, [4, 4, 2, 0], 0.35],
	"oriente_medio": [[0.18, 0.5], {"preto": 5, "castanho_escuro": 4, "castanho": 1}, {"castanho_escuro": 5, "castanho": 3, "mel": 1, "verde": 1}, [3, 4, 2, 0], 0.35],
	"africa": [[0.68, 1.0], {"preto": 9, "castanho_escuro": 1}, {"castanho_escuro": 6, "preto": 4}, [0, 0, 2, 7], 0.2],
	"america_latina": [[0.12, 0.8], {"preto": 4, "castanho_escuro": 5, "castanho": 3, "castanho_claro": 1, "loiro_escuro": 1}, {"castanho_escuro": 5, "castanho": 4, "mel": 2, "verde": 1, "azul": 1}, [3, 4, 3, 2], 0.25],
	"america_norte": [[0.02, 0.9], {"preto": 3, "castanho_escuro": 3, "castanho": 3, "castanho_claro": 2, "loiro": 2, "loiro_escuro": 1, "ruivo": 1}, {"castanho_escuro": 4, "castanho": 3, "azul": 2, "verde": 1, "mel": 1}, [4, 3, 1, 2], 0.25]}


static func nova(fem := 0.5) -> Dictionary:
	var f := {"fem": fem, "altura": lerpf(177.0, 164.0, fem), "peso": lerpf(77.0, 61.0, fem), "musculo": lerpf(0.4, 0.1, fem), "pele": 0.25, "subtom": 0.0,
		"olhos": "castanho", "cabelo": "lado", "cor": "castanho_escuro", "textura": 0, "barba": "", "sardas": 0.0, "pinta": 0, "batom": 0.0, "sombra": 0.0, "oculos": "",
		"brinco": 0, "chapeu": "", "gris_ini": 42.0, "gris_vel": 1.0, "calv_ini": 99.0, "calv_vel": 0.0, "semente": 1}
	for k in FORMA:
		f[k] = 0.0
	return f


static func pesado(rng: RandomNumberGenerator, d: Dictionary) -> String:
	var tot := 0.0
	for k in d:
		tot += d[k]
	var x := rng.randf() * tot
	for k in d:
		x -= d[k]
		if x <= 0.0:
			return k
	return d.keys()[0]


## Ficha sorteada. opc aceita regiao, fem, e qualquer campo da ficha (que manda no sorteio).
static func sortear(rng: RandomNumberGenerator, opc := {}) -> Dictionary:
	var fem: float = opc.get("fem", 1.0 if rng.randf() < 0.5 else 0.0)
	var f := nova(fem)
	var r: Array = REGIOES[opc.get("regiao", REGIOES.keys()[rng.randi() % REGIOES.size()])]
	f.semente = rng.randi() & 0x7fffffff
	f.altura = clampf(rng.randfn(lerpf(178.0, 165.0, fem), 6.5), 146, 206)
	var imc := clampf(rng.randfn(lerpf(24.0, 21.8, fem), 2.9), 17.0, 38.0)
	f.peso = imc * pow(f.altura / 100.0, 2)
	f.musculo = clampf(rng.randfn(lerpf(0.4, 0.15, fem), 0.22), 0.0, 1.0)
	f.pele = clampf(rng.randf_range(r[0][0], r[0][1]), 0.0, 1.0)
	f.subtom = rng.randf_range(-1, 1)
	f.cor = pesado(rng, r[1])
	f.olhos = pesado(rng, r[2])
	f.textura = int(pesado(rng, {"0": r[3][0], "1": r[3][1], "2": r[3][2], "3": r[3][3]}))
	for k in FORMA:
		f[k] = clampf(rng.randfn(0.0, 0.42), -1.0, 1.0)
	f.palpebra = clampf(rng.randfn(r[4], 0.25), -1.0, 1.0)
	f.sardas = maxf(0.0, rng.randfn(-0.4, 0.5)) if f.pele < 0.25 else 0.0
	f.pinta = rng.randi() % 9 if rng.randf() < 0.3 else 0
	f.gris_ini = rng.randf_range(32, 58)
	f.gris_vel = rng.randf_range(0.6, 1.5)
	if fem < 0.5:
		if rng.randf() < 0.55:
			f.calv_ini = rng.randf_range(24, 60)
			f.calv_vel = rng.randf_range(0.3, 1.6)
		f.barba = pesado(rng, {"": 5, "rala": 3, "curta": 2, "cheia": 1, "cavanhaque": 1, "bigode": 1})
	else:
		f.batom = maxf(0.0, rng.randfn(0.35, 0.35))
		f.sombra = maxf(0.0, rng.randfn(0.3, 0.3))
		f.brinco = 1 if rng.randf() < 0.4 else 0
	f.cabelo = Cabelo.sortear(rng, fem, f.textura, int(opc.get("ano", 2027)))
	f.merge(opc, true)
	f.erase("regiao")
	f.erase("ano")
	return f


## A mesma pessoa em outra idade: cabelo que embranquece e cai, pele que perde firmeza, peso que muda, altura que encolhe.
static func em(f: Dictionary, idade: float) -> Dictionary:
	var g := f.duplicate()
	g.idade = idade
	var velho := clampf((idade - 28.0) / 52.0, 0.0, 1.25)
	g.velho = minf(1.25, velho * float(f.get("desgaste", 1.0)))
	g.idoso = smoothstep(54.0, 90.0, idade) * clampf(float(f.get("desgaste", 1.0)), 0.6, 1.2)     # a velhice de verdade: pele fina, osso à mostra, coluna que curva
	g.meia_idade = smoothstep(34.0, 56.0, idade) * (1.0 - 0.6 * smoothstep(66.0, 88.0, idade))      # cintura que engrossa
	g.jovem = clampf((26.0 - idade) / 8.0, 0.0, 1.0)
	g.gris = clampf((idade - float(f.gris_ini)) / 26.0 * float(f.gris_vel), 0.0, 1.0)
	g.calv = clampf((idade - float(f.calv_ini)) / 30.0 * float(f.calv_vel), 0.0, 1.0)
	if not f.get("peso_fixo", false):
		g.peso = float(f.peso) * (1.0 + 0.09 * smoothstep(28.0, 55.0, idade) - 0.1 * smoothstep(66.0, 88.0, idade) - 0.05 * g.jovem)
	g.altura = float(f.altura) - 4.5 * smoothstep(55.0, 90.0, idade)
	g.musculo = float(f.musculo) * (1.0 - 0.5 * smoothstep(45.0, 80.0, idade))
	if idade < 18.0: _crescendo(g, f, idade)
	return g


## Fração da altura adulta em cada idade: [idade, menina, menino].
const CRESCE := [[4.0, 0.62, 0.58], [6.0, 0.7, 0.65], [8.0, 0.78, 0.725], [10.0, 0.85, 0.785], [12.0, 0.925, 0.845], [14.0, 0.98, 0.93], [16.0, 0.997, 0.985], [18.0, 1.0, 1.0]]

const INFANCIA := {"olho_tam": 0.95, "olho_abre": 0.55, "nariz_comp": -1.15, "nariz_larg": -0.5, "nariz_ponte": -0.8, "nariz_arreb": 0.7, "mandibula": -0.95, "queixo_larg": -0.7, "queixo_alt": -1.5, "bochecha": 0.95, "zigoma": -0.5,
	"sob_esp": -0.55, "boca_larg": -0.7, "boca_alt": -0.6, "olho_fundo": -0.8, "orelha": 0.25, "cab_larg": 0.45}


## Criança e adolescente: cabeça grande para o corpo, rosto curto e cheio, traços miúdos, ombro estreito. Sem barba e sem maquiagem.
static func _crescendo(g: Dictionary, f: Dictionary, idade: float) -> void:
	var fem := float(f.fem)
	idade = maxf(idade, 4.0)
	for i in CRESCE.size() - 1:
		if idade <= CRESCE[i + 1][0]:
			var t: float = (idade - CRESCE[i][0]) / (CRESCE[i + 1][0] - CRESCE[i][0])
			g.altura = float(f.altura) * lerpf(lerpf(CRESCE[i][2], CRESCE[i][1], fem), lerpf(CRESCE[i + 1][2], CRESCE[i + 1][1], fem), t)
			break
	var c := 1.0 - smoothstep(5.0, 17.5, idade)      # 1 criança pequena, 0 quase adulto
	g.crianca = c
	var imc := float(f.peso) / pow(float(f.altura) / 100.0, 2)
	g.peso = lerpf(15.4, clampf(imc, 17.0, 25.0) * 0.94, smoothstep(5.0, 18.0, idade)) * pow(float(g.altura) / 100.0, 2)
	g.imc_mais = lerpf(0.6, 5.6, c)
	g.musculo = float(f.musculo) * smoothstep(12.0, 19.0, idade) * 0.8
	g.fem = lerpf(minf(fem, 0.49), 0.4, c)
	g.fem_rosto = lerpf(fem, 0.62, c)
	for k in INFANCIA:
		var v: float = INFANCIA[k]
		g[k] = float(g.get(k, 0.0)) * (1.0 - 0.45 * c) + v * c
	g.merge({"batom": 0.0, "sombra": 0.0, "barba": "", "calv": 0.0, "gris": 0.0, "velho": 0.0}, true)
	g.erase("busto")


static func gordura(f: Dictionary) -> float:
	var imc: float = float(f.peso) / pow(float(f.altura) / 100.0, 2) + float(f.get("imc_mais", 0.0))
	return clampf((imc - 21.6 - 6.5 * float(f.musculo)) / 11.0, -0.55, 1.6)


static func cor_pele(f: Dictionary) -> Color:
	var x := clampf(float(f.pele), 0.0, 1.0) * (PELE.size() - 1)
	var c := Color(PELE[int(x)]).lerp(Color(PELE[mini(int(x) + 1, PELE.size() - 1)]), x - int(x))
	if f.has("pele_cor"):
		c = Color(f.pele_cor)
	var st := float(f.subtom)
	var ido: float = f.get("idoso", 0.0)
	if ido > 0.0:   # pele mais fina e menos corada
		var l := c.get_luminance()
		c = c.lerp(Color(l * 1.04, l * 0.99, l * 0.93), 0.2 * ido)
	return c.lerp(Color("d08a78") if st < 0.0 else Color("d2a85a"), absf(st) * 0.09)


static func cor_cabelo(f: Dictionary) -> Color:
	var base := Color(CABELO.get(f.cor, f.cor))
	var g := float(f.get("gris", 0.0))
	return base.lerp(Color(CABELO.grisalho).lerp(Color(CABELO.branco), smoothstep(0.5, 1.0, g)), smoothstep(0.08, 0.95, g))


## Sombra e luz com cara de pele: escurecem puxando para o vermelho e clareiam puxando para o quente.
static func sombra(c: Color, k: float) -> Color:
	return Color(c.r * (1.0 - 0.44 * k), c.g * (1.0 - 0.58 * k), c.b * (1.0 - 0.56 * k))


static func luz(c: Color, k: float) -> Color:
	return c.lerp(Color(1.0, 0.95, 0.86), k)
