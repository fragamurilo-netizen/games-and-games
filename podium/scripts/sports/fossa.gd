class_name Fossa
extends RefCounted
## Fossa olímpica: cinco postos em linha, 15 m atrás do fosso, e três máquinas escondidas na frente de cada um. O prato sai na hora do
## chamado, para longe, a mais de 100 km/h, em ângulo e altura que ninguém sabe antes. Dois cartuchos por prato.

const PASSO := 3.2                 # entre os postos
const RECUO := 15.0                # do fosso à linha de tiro


static func posto(i: int) -> Vector3:
	return Vector3((clampi(i, 1, 5) - 3) * PASSO, 0, RECUO)


## Sorteia a máquina e o voo: [saída, velocidade]. lado -1, 0, 1 é a máquina da esquerda, do meio ou da direita.
static func prato(i: int, lado: int, rng: RandomNumberGenerator) -> Array:
	var de := Vector3((clampi(i, 1, 5) - 3) * PASSO + lado * 1.05, -0.45, 0.2)
	# a máquina da esquerda joga para a direita e a da direita para a esquerda
	var ang := deg_to_rad(rng.randf_range(12.0, 42.0) * -lado if lado != 0 else rng.randf_range(-14.0, 14.0))
	var alto := rng.randf_range(1.6, 3.4)                # altura a 10 m do fosso, pela regra
	var sobe := atan((alto + 0.45 + 0.6) / 10.0)
	var v := lerpf(30.5, 27.5, clampf((alto - 1.6) / 1.8, 0.0, 1.0)) * rng.randf_range(0.98, 1.03)
	return [de, Vector3(sin(ang) * cos(sobe), sin(sobe), -cos(ang) * cos(sobe)) * v]


static func campo(s: Node3D, titulo: String) -> Dictionary:
	Stage.sky(s, "dia", 200.0)
	Stage.ground(s, "mato", Vector2(170, 190), Vector3(0, 0, -30))
	var lawn := PackedVector2Array()
	for k in 48:
		var a := TAU * k / 48.0
		lawn.append(Vector2(cos(a) * 58.0, sin(a) * 58.0 - 28.0))
	Stage.patch(s, "grama", lawn, 0.012, {"col": Color("#5c9a4b"), "col2": Color("#538f44"), "corte": 2, "scale": 1.3})
	var piso := {"col": Color("#cfc8b4"), "col2": Color("#c2bba6")}
	var faixa := func(x0: float, z0: float, x1: float, z1: float, y: float) -> void:
		Stage.patch(s, "concreto", PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]), y, piso)
	faixa.call(-9.5, RECUO - 1.0, 9.5, RECUO + 1.0, 0.021)
	faixa.call(-9.5, RECUO + 3.6, 9.5, RECUO + 5.2, 0.021)         # caminho de volta, do posto 5 ao 1
	faixa.call(-9.5, RECUO + 1.0, -8.0, RECUO + 3.6, 0.020)
	faixa.call(8.0, RECUO + 1.0, 9.5, RECUO + 3.6, 0.020)
	Stage.hills(s, 330, 46)
	Entorno.campo(s, Rect2(-85, -125, 170, 190), {"r": 330, "sd": 12, "especie": "pinheiro", "outra": "arvore", "vila": Vector3(60, 0, 80)})
	var t: Array = []
	for i in 90:
		var a := lerpf(-1.3, 1.3, i / 90.0)
		t.append(Vector3(sin(a) * (112 + (i * 7) % 34), 0, -cos(a) * (112 + (i * 7) % 34)))
	Stage.trees(s, t, "pinheiro", 2)
	var t2: Array = []
	for i in 24:
		t2.append(Vector3(-64.0 - (i % 3) * 3.5, 0, 34.0 - i * 5.4))
		t2.append(Vector3(66.0 + (i % 4) * 4.0, 0, 38.0 - i * 5.6))
	Stage.trees(s, t2, "arvore", 5)
	Stage.stand(s, Vector3(-22, 0, 30), Vector3(22, 0, 30), 9)
	Stage.boards(s, Vector3(22, 0, 29.2), Vector3(-22, 0, 29.2), 1.0, 2)
	var b := Build.new()
	# o fosso: laje de cobertura rente ao chão, com a boca aberta para a frente e as marcas de cada posto
	b.color(Color("#d9d4c6"), 0.85).mat("concreto")
	b.box(Vector3(0, 0.05, 1.35), Vector3(20.4, 0.10, 2.0), Basis.IDENTITY, 0.01)
	b.color(Color("#a8a294"), 0.9)
	b.box(Vector3(0, 0.02, -0.55), Vector3(20.4, 0.12, 0.22), Basis.IDENTITY, 0.01)
	for d: float in [-1.0, 1.0]:
		b.box(Vector3(d * 10.2, 0.03, 0.4), Vector3(0.22, 0.14, 2.0), Basis.IDENTITY, 0.01)
	b.color(Color("#17191f"), 0.95).mat("tecido")
	b.box(Vector3(0, 0.016, -0.05), Vector3(20.0, 0.012, 0.8))
	for i in range(1, 6):
		var p := posto(i)
		b.color(Stage.GOLD, 0.6).mat("plastico")
		b.box(Vector3(p.x, 0.106, 1.35), Vector3(0.10, 0.012, 1.7))
		for lado in [-1, 0, 1]:
			b.color(Color("#e8562f"), 0.5).mat("metal_pintado")
			b.box(Vector3(p.x + lado * 1.05, 0.03, 0.18), Vector3(0.34, 0.05, 0.10), Basis.IDENTITY, 0.006)
		# posto: tapete de borracha de 1 m, microfone do chamado e cesto de cartuchos
		b.color(Color("#30343f"), 0.95).mat("borracha")
		b.box(p + Vector3(0, 0.035, 0), Vector3(1.0, 0.03, 1.0), Basis.IDENTITY, 0.004)
		b.color(Color("#1c1f27"), 0.5).mat("plastico")
		b.cyl(p + Vector3(0.34, 0.05, -0.62), p + Vector3(0.34, 0.62, -0.62), 0.012, 8)
		b.box(p + Vector3(0.34, 0.66, -0.60), Vector3(0.09, 0.11, 0.07), Basis(Vector3.RIGHT, 0.5), 0.01)
		PropsRaias.basket(b, Transform3D(Basis.IDENTITY, p + Vector3(0.95, 0, 0.15)), Color("#3a4058"))
		var l := Stage.label(s, str(i), p + Vector3(0, 0.056, 0.68), 0.42, Color("#fff4c8"), Vector3(-90, 0, 0))
		l.name = "posto%d" % i
	# marcos de 50 e 76 m
	for z: float in [-50.0, -76.0]:
		for x: float in [-30.0, 0.0, 30.0]:
			b.color(Color("#f2efe6"), 0.7).mat("madeira")
			b.beam(Vector3(x, 0, z), Vector3(x, 1.2, z), 0.07, 0.07, Vector3.BACK)
			b.color(Color("#ff7a2e") if z > -60.0 else Color("#f4f4f2"), 0.6).mat("metal_pintado")
			b.box(Vector3(x, 1.25, z + 0.05), Vector3(0.44, 0.3, 0.015), Basis.IDENTITY, 0.004)
	# talude gramado de contenção
	b.color(Color("#4f7f42"), 0.95).mat("tecido")
	var perfil := [[0.0, 0.0], [0.12, 0.45], [0.3, 0.86], [0.45, 1.0], [0.62, 0.9], [0.84, 0.4], [1.0, 0.0]]
	for k in 14:
		var a0 := lerpf(-1.1, 1.1, k / 14.0)
		var a1 := lerpf(-1.1, 1.1, (k + 1) / 14.0)
		var q0 := Vector3(sin(a0), 0, -cos(a0))
		var q1 := Vector3(sin(a1), 0, -cos(a1))
		for j in perfil.size() - 1:
			var A: Array = perfil[j]
			var B: Array = perfil[j + 1]
			b.quad(q0 * (92.0 + 9.0 * A[0]) + Vector3(0, 3.6 * A[1], 0), q1 * (92.0 + 9.0 * A[0]) + Vector3(0, 3.6 * A[1], 0),
				q1 * (92.0 + 9.0 * B[0]) + Vector3(0, 3.6 * B[1], 0), q0 * (92.0 + 9.0 * B[0]) + Vector3(0, 3.6 * B[1], 0))
	var seats := Props.bench(b, Props.xf(Vector3(-5.0, 0, 22.6), 180.0), 4.4, Stage.TEAL)
	seats.append_array(Props.bench(b, Props.xf(Vector3(5.0, 0, 22.6), 180.0), 4.4, Stage.CORAL))
	PropsCampo.umbrella(b, Vector3(-5.0, 0, 23.5), Color("#17c3b2"), 2.2)
	PropsCampo.umbrella(b, Vector3(5.0, 0, 23.5), Color("#ff5a4e"), 2.2)
	Props.cooler(b, Props.xf(Vector3(8.6, 0, 22.6), 180.0))
	PropsPrecisao.rail_fence(b, Vector3(-26, 0, 27.4), Vector3(26, 0, 27.4))
	PropsPrecisao.rail_fence(b, Vector3(-26, 0, 27.4), Vector3(-28.0, 0, 0.0))
	PropsPrecisao.rail_fence(b, Vector3(26, 0, 27.4), Vector3(28.0, 0, 0.0))
	PropsPrecisao.tent(b, Props.xf(Vector3(-15.5, 0, 21.5), 160.0), Color("#f4f4f0"), 3.6)
	PropsPrecisao.tent(b, Props.xf(Vector3(16.5, 0, 21.5), 200.0), Color("#2457c8"), 3.4)
	PropsPrecisao.speaker_pole(b, Vector3(-24.0, 0, 25.0), 2.4)
	PropsPrecisao.speaker_pole(b, Vector3(24.0, 0, 25.0), -2.4)
	Props.table(b, Props.xf(Vector3(16.5, 0, 21.5), 200.0), 2.0, {"mon": 0, "cad": 1, "col": Color("#30364f")})
	s.add_child(b.node())
	Props.people(s, seats, true, 13)
	PropsPrecisao.gun_rack(s, Props.xf(Vector3(0, 0, 22.8), 180.0), 6)
	Props.officials(s, Props.xf(Vector3(-15.5, 0, 21.4), 160.0), 3.0, {"txt": "JÚRI"})
	Props.camera_crew(s, Props.xf(Vector3(13.5, 0, 17.0), 215.0), 2.0)
	Props.camera_crew(s, Props.xf(Vector3(-20.0, 0, 8.0), 110.0))
	PropsPrecisao.shards(s, Rect2(-30, -70, 60, 46), 420, 4, [])
	PropsPrecisao.clubhouse(s, Props.xf(Vector3(50.0, 0, 14.0), -105.0), 18.0)
	return Props.scoreboard(s, Props.xf(Vector3(-19.0, 0, -6.0), 28.0), 5.2, 2.9, 1.5, titulo)
