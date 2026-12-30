extends RefCounted
## Variações anatômicas contínuas para o desenho de gente fictícia.
## O vetor de cada família move vários ossos juntos e se mistura com outro perfil.
## Largura, testa, maçã do rosto, bochecha, mandíbula, largura e altura do queixo.
const EIXOS := ["cab_larg", "testa_larg", "zigoma", "bochecha", "mandibula", "queixo_larg", "queixo_alt"]
const OSSOS := [
	[-0.82, 0.27, 0.18, -0.34, -0.25, -0.08, 0.77],
	[0.55, 0.12, 0.3, 0.64, 0.26, -0.23, -0.68],
	[0.28, 0.26, 0.16, -0.22, 0.88, 0.66, -0.17],
	[-0.18, 0.86, 0.48, 0.05, -0.81, -0.51, -0.07],
	[-0.2, -0.35, 0.91, -0.58, -0.27, -0.34, 0.31],
	[0.08, -0.45, -0.12, 0.18, 0.47, 0.58, 0.46]]
const FUNDOS := [["172532", "498089", "ffdbb6"], ["201b2a", "80454b", "e4aa7c"],
	["172126", "596d61", "f0cd9d"], ["1e1924", "806553", "e7d5ab"],
	["101927", "415676", "85d7ec"], ["171826", "665276", "edc3a2"]]

## Fundos que só aparecem quando a pessoa escolhe: entram depois da lista sorteada para não mudar o retrato de ninguém.
const EXTRAS := [["2a0f16", "9c2c37", "ffd9a0"], ["2c2010", "b98a3a", "fff0c4"], ["4d5a66", "b7c3cb", "ffffff"], ["2a1712", "a65a3a", "ffcf9e"], ["0d2a2e", "2f9a98", "c8fff0"], ["14161a", "50555e", "d8dde4"], ["2b1030", "c04a94", "ffc6ea"], ["0f1f16", "3f7d4a", "e6f5b8"]]
const NOMES := ["Azul de palco", "Vinho", "Verde de estúdio", "Âmbar", "Noite de estreia", "Ameixa", "Tapete vermelho", "Dourado", "Névoa clara", "Cobre", "Turquesa", "Grafite", "Néon rosa", "Mata"]


## Mistura duas famílias de rosto: os ossos mudam juntos, como nas pessoas.
static func _familia(f: Dictionary, rng: RandomNumberGenerator, forca: float) -> void:
	var a: Array = OSSOS[rng.randi() % OSSOS.size()]
	var b: Array = OSSOS[rng.randi() % OSSOS.size()]
	var mistura := rng.randf_range(0.05, 0.49)
	for i in EIXOS.size():
		var k: String = EIXOS[i]
		f[k] = clampf(f[k] * 0.76 + lerpf(a[i], b[i], mistura) * forca, -1.18, 1.18)


static func ossos(f: Dictionary, forca: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(f.semente), "ossos"])
	_familia(f, rng, forca)


## O que faz um rosto ser de alguém: queixo, curva do nariz, pálpebra, covinha, bico do cabelo, um lado que não é igual ao outro.
## Cada pessoa ganha poucos e sempre os mesmos. O que a ficha já descreve não muda.
const RARO := {"queixo_ponta": 0.3, "nariz_curva": 0.38, "nariz_fenda": 0.12, "nariz_asa": 0.35, "olho_caido": 0.24, "olheira": 0.24, "bolsa": 0.26, "sulco": 0.35, "boca_canto": 0.5, "lobulo": 0.4, "bico": 0.26, "furo": 0.14, "covinha": 0.2, "sob_dist": 0.35}
const DOIS_LADOS := ["nariz_curva", "nariz_asa", "sulco", "boca_canto", "lobulo", "sob_dist"]
const SO_ESCRITO := ["covinha", "furo", "olheira", "bolsa", "nariz_fenda", "bico"]      ## em gente descrita à mão, estes só entram quando a descrição pede
static func detalhes(f: Dictionary, descrita := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(f.semente), "detalhes"])
	for k in RARO:
		var sim := rng.randf() < float(RARO[k])
		var v := rng.randf_range(0.3, 0.95)
		if rng.randf() < 0.5 and k in DOIS_LADOS: v = -v
		if sim and not f.has(k) and not (descrita and k in SO_ESCRITO): f[k] = v * (0.6 if descrita else 1.0)
	var resto := {"assimetria": rng.randf_range(-0.9, 0.9), "sorriso_lado": rng.randf_range(-0.012, 0.012), "iris": rng.randf_range(0.94, 1.08),
		"compleicao": Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)), "desgaste": rng.randf_range(0.88, 1.14), "brilho": rng.randf_range(0.66, 1.02)}
	if float(f.fem) > 0.5: resto.batom_cor = ["a64d4c", "983743", "803c40", "b54c45", "a8323c", "b8605a"][rng.randi() % 6]
	f.merge(resto)
	if f.has("aprox") and rng.randf() < 0.14 and int(f.get("pinta", 0)) == 0: f.pinta = rng.randi_range(1, 8)


static func formar(f: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(f.semente), "anatomia"])
	_familia(f, rng, 1.0)
	var ponte := rng.randf_range(-0.45, 0.45)
	var volume := rng.randf_range(-0.45, 0.48)
	for k in ["olho_tam", "olho_giro", "olho_dist", "olho_fundo", "olho_abre", "sob_arco", "sob_esp", "sob_alt", "boca_larg", "nariz_comp", "nariz_larg", "nariz_ponta"]:
		f[k] = clampf(f[k] * 1.36, -1.1, 1.1)
	f.nariz_comp = clampf(f.nariz_comp + ponte + 0.25 * f.queixo_alt, -1.12, 1.12)
	f.nariz_ponte = clampf(f.nariz_ponte + ponte, -1.0, 1.0)
	f.labio_sup = clampf(f.labio_sup + volume, -0.85, 1.0)
	f.labio_inf = clampf(f.labio_inf + volume, -0.85, 1.0)
	f.assimetria = rng.randf_range(-1.0, 1.0)
	f.sorriso_lado = rng.randf_range(-0.013, 0.013)
	f.iris = rng.randf_range(0.94, 1.09)
	f.compleicao = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
	f.desgaste = rng.randf_range(0.84, 1.19)
	f.brilho = rng.randf_range(0.62, 1.04)
	f.sardas = maxf(f.sardas, rng.randf_range(0.1, 0.45) if rng.randf() < 0.16 else 0.0)
	if rng.randf() < 0.125: f.oculos = "redondo" if rng.randf() < 0.48 else "quadrado"
	if f.fem > 0.5 and f.brinco: f.brinco = rng.randi_range(1, 3)
	if f.fem > 0.5: f.batom_cor = ["a64d4c", "983743", "803c40", "b54c45", "843749"][rng.randi() % 5]
	detalhes(f)


## A iluminação e a linha de ombros são da sessão de retratos. Nos sets valem as escolhas da direção.
static func posar(f: Dictionary, op: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([f.semente, "camarim"])
	var ang := rng.randf_range(5.0, 21.0) * (-1.0 if rng.randf() < 0.5 else 1.0)
	ang = float(op.get("giro_teste", ang))
	op.vira = ang
	op.ergue = rng.randf_range(-3.0, 3.0)
	op.pende = rng.randf_range(-4.8, 4.8)
	op.ombros = -ang * 0.21 + rng.randf_range(-1.0, 1.0)
	op.luz = signf(ang) if rng.randf() < 0.68 else -signf(ang)
	if op.luz == 0.0: op.luz = -1.0
	op.cena = op.get("luz_teste", "retrato")
	op.fundo = rng.randi() % FUNDOS.size()
	var pose: Dictionary = f.get("retrato", {})   # o que quem fundou o estúdio escolheu para a própria foto
	if not op.has("giro_teste") and pose.has("vira"):
		op.vira = float(pose.vira)
		op.ombros = -op.vira * 0.21
		op.luz = -1.0 if op.vira < 0.0 else 1.0
	op.merge({"cena": pose.get("cena", op.cena), "fundo": int(pose.get("fundo", op.fundo)), "ergue": float(pose.get("ergue", op.ergue)), "pende": float(pose.get("pende", op.pende))}, true)
	if op.expr is String:
		var e: Dictionary = Fisico.EXPRESSOES.get(op.expr, {}).duplicate()
		e.olhar = Vector2(-float(op.vira) / 39.0 + rng.randf_range(-0.07, 0.07), rng.randf_range(-0.12, 0.2))
		op.expr = e
	elif not op.expr.has("olhar"): op.expr = op.expr.merged({"olhar": Vector2(-float(op.vira) / 39.0, 0.03)})


static func fundo(s: Svg, op: Dictionary, vb: Rect2) -> void:
	var pal: Array = (FUNDOS + EXTRAS)[int(op.fundo) % (FUNDOS.size() + EXTRAS.size())]
	var l: float = op.luz
	var caixa := Svg.ret(vb.position.x - 0.2, vb.position.y - 0.2, vb.size.x + 0.4, vb.size.y + 0.4)
	var centro := Vector2(-l * 0.84, 0.17)
	s.forma(caixa, s.radial(centro, 2.6, [[0, Color(pal[1]).lightened(0.09)], [0.36, Color(pal[1])], [1, Color(pal[0])]]))
	s.borrao(Vector2(1.05 * l, -0.92), 1.15, 1.47, Color(Color(pal[2]), 0.23))
	s.borrao(Vector2(-l * 0.79, -0.23), 0.7, 1.6, Color(Color(pal[2]), 0.36))
	s.borrao(Vector2(0.04, 1.28), 1.28, 1.86, Color(0.02, 0.03, 0.07, 0.59))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([op.fundo, "janela"])
	for i in 12:
		var xy := Vector2(rng.randf_range(0.77, 1.54) * -l, rng.randf_range(-1.6, 1.42))
		var raio := rng.randf_range(0.03, 0.21)
		s.borrao(xy, raio, raio, Color(Color(pal[2]), rng.randf_range(0.08, 0.33)))
