extends RefCounted
## Os lugares da semana da luta: o palco da balança e da encarada (que vira tatame no treino aberto), a mesa da coletiva, o
## estúdio do cartaz e o banheiro do hotel. Medidas em metros, piso do palco em y = 0, plateia para +Z. `n` é o tamanho do
## evento, de 0 (ginásio do bairro) a 3 (luta principal da maior liga).
const Place := preload("res://scripts/ui/gym3d/place_set.gd")
const Crowd := preload("res://scripts/ui/fightweek/week_crowd.gd")
const M := ArenaBowl.METER
const LED := [Vector2(4.6, 2.3), Vector2(8.4, 3.2), Vector2(12.6, 4.1), Vector2(15.6, 5.0)]
## Piso da plateia abaixo do palco.
const LOW := [0.0, -0.55, -0.95, -1.05]
## Linha dos fotógrafos na beira do palco.
const PIT := 3.05
const BLACK := Color("#0C0D10")
const STEEL := Color("#3A3D44")

var crowd: Crowd
## Onde cada coisa acontece: nome -> Vector2 (metros). É o que a atuação usa.
var spots := {}
var screen: Label3D ## mostrador da balança
var wet: MeshInstance3D ## água da banheira
var steam: Array[MeshInstance3D] = []
var lamps: Array[MeshInstance3D] = [] ## caixas de luz que disparam no estúdio
var _clock := 0.0


func build(place: Place, kind: String, d: Dictionary) -> void:
	match kind:
		"estudio":
			_studio(place, d)
		"quarto":
			_hotel(place, d)
		"sala":
			_shell(place, d)
			_tables(place, d)
		"tatame":
			_shell(place, d)
			_mats(place, d)
		_:
			_shell(place, d)
			_scale(place, d)
	place.flush()
	if crowd != null:
		crowd.flush()


func step(delta: float) -> void:
	_clock += delta
	if crowd != null:
		crowd.step(delta)
	if wet != null and not AppSettings.reduce_motion:
		wet.position.y = (wet.get_meta(&"y") as float) + 0.010 * M * sin(_clock * 1.3)
	for i in steam.size():
		var q := steam[i]
		var t := fposmod(_clock * 0.10 + float(i) / steam.size(), 1.0)
		q.position = (q.get_meta(&"at") as Vector3) + Vector3(0.22 * sin(_clock * 0.5 + i * 2.1), 0.25 + 1.5 * t, 0.12 * cos(_clock * 0.4 + i)) * M
		q.scale = Vector3.ONE * lerpf(0.6, 2.1, t)
		(q.material_override as StandardMaterial3D).albedo_color.a = float(q.get_meta(&"a")) * sin(PI * t) * float(q.get_meta(&"k", 1.0))


# --- Palco -----------------------------------------------------------------------------------

func _shell(p: Place, d: Dictionary) -> void:
	var n := int(d.n)
	var led: Vector2 = LED[n]
	var low: float = LOW[n]
	var half := led.x * 0.5
	var left: Color = d.left
	var right: Color = d.right
	p.size = [Vector3(12, 4.0, 13), Vector3(17, 6.0, 20), Vector3(25, 8.5, 28), Vector3(31, 10.5, 34)][n]
	var w := p.size.x
	var back := -3.5
	var front := 2.3
	crowd = Crowd.new()
	crowd.rng.seed = int(d.get("seed", 5))
	p.add_child(crowd)
	if n == 0:
		_hall(p, d, back)
		return
	p.tone = Color(0.9, 0.95, 1.0)
	p.ambience = Color(0.16, 0.17, 0.20)
	p.lamp(Vector3(0, 5.2, 1.6), Color(1.0, 0.96, 0.90), 1.25, 6.5)
	p.lamp(Vector3(-half * 0.8, 4.6, -1.2), left.lerp(Color.WHITE, 0.45), 0.75, 5.0)
	p.lamp(Vector3(half * 0.8, 4.6, -1.2), right.lerp(Color.WHITE, 0.45), 0.75, 5.0)
	# Praticável preto, com a saia da frente e o fio de luz na beira.
	var deck := w * 0.5 if n >= 2 else half + 1.6
	p.plane(Vector3(-deck, 0, back), Vector3(deck * 2.0, 0, 0), Vector3(0, 0, front - back), Color("#15161B"), Place.VINYL, Color("#0B0C0F"), 0.5)
	p.plane(Vector3(-deck, low, front), Vector3(0, -low, 0), Vector3(deck * 2.0, 0, 0), Color("#08090B"), Place.CLOTH)
	p.box(Vector3(-deck * 0.5, 0.015, front - 0.03), Vector3(deck, 0.03, 0.05), left.lightened(0.15), Place.GLOW)
	p.box(Vector3(deck * 0.5, 0.015, front - 0.03), Vector3(deck, 0.03, 0.05), right.lightened(0.15), Place.GLOW)
	p.plane(Vector3(-w * 0.5, low, front), Vector3(w, 0, 0), Vector3(0, 0, p.size.z * 0.5 + 4.0), Color("#1A1B1F"), Place.CONCRETE, Color("#101114"), 1.2)
	# Painel de LED e as alas viradas para dentro.
	p.picture(Vector3(0, led.y * 0.5 + 0.30, back + 0.06), led, d.led, 0.0, Color(0.86, 0.86, 0.88))
	p.box(Vector3(0, led.y * 0.5 + 0.30, back - 0.04), Vector3(led.x + 0.16, led.y + 0.16, 0.10), BLACK, Place.METAL)
	for s: float in [-1.0, 1.0]:
		var ink := left if s < 0.0 else right
		p.box(Vector3(s * (half + 0.55), led.y * 0.5 + 0.3, back + 0.30), Vector3(0.10, led.y, 0.10), ink.lightened(0.10), Place.GLOW)
		p.box(Vector3(s * (half + 1.10), led.y * 0.5 + 0.3, back + 0.46), Vector3(0.10, led.y * 0.86, 0.10), ink.darkened(0.05), Place.GLOW)
		p.plane(Vector3(-half - 9.5 if s < 0.0 else half + 1.5, 0, back - 0.1), Vector3(0, p.size.y, 0), Vector3(8.0, 0, 0), Color("#0A0B0E"), Place.CLOTH)
		# Caixas de som.
		for i in (2 if n == 1 else 4):
			p.box(Vector3(s * (half + 2.3), 0.38 + i * 0.66, 0.6), Vector3(0.9, 0.60, 0.8), Color("#0B0C0E"), Place.PAINT, -0.25 * s)
	p.plane(Vector3(-half - 1.5, led.y + 0.5, back - 0.12), Vector3(0, p.size.y - led.y, 0), Vector3(led.x + 3.0, 0, 0), Color("#06070A"), Place.CLOTH)
	_truss(p, n, led, left, right)
	# Imprensa na beira do palco, grade e torcida.
	var pit := PIT
	for i in [4, 7, 9][n - 1]:
		var span := led.x * 0.9
		crowd.put(Vector3((i + 0.5) / float([4, 7, 9][n - 1]) * span - span * 0.5 + crowd.rng.randf_range(-0.2, 0.2), low + 0.02, pit + crowd.rng.randf_range(-0.1, 0.25)), -PI * 0.5, 2, 0.95)
	if n >= 2:
		p.box(Vector3(0, low + 1.02, pit + 0.95), Vector3(led.x + 4.0, 0.05, 0.05), STEEL, Place.METAL)
		for i in 13:
			p.box(Vector3((i - 6) * (led.x + 4.0) / 12.0, low + 0.52, pit + 0.95), Vector3(0.05, 1.0, 0.05), STEEL, Place.METAL)
	var seated := String(d.get("kind", "")) == "sala"
	var rows: int = [5, 9, 15][n - 1]
	if AppSettings.fight_quality <= 0:
		rows = roundi(rows * 0.6)
	# No Apex não entra público: ficam os fotógrafos e duas fileiras de equipe.
	if bool(d.get("closed", false)):
		rows = 2
	crowd.block(pit + 1.55, minf(w - 1.0, led.x + [1.0, 5.0, 8.0][n - 1]), rows, low, 1 if seated else 0, 0.72 if seated else 0.60, 0.98 if seated else 0.74, 0.9, 0.7 if seated else 0.0)
	crowd.light(Color(0.72, 0.70, 0.72) if not seated else Color(0.95, 0.92, 0.88), left.lerp(right, 0.5).lerp(Color("#9FB8E8"), 0.6))


## Ginásio do bairro: paredes claras, lona com a marca, cadeiras de plástico.
func _hall(p: Place, d: Dictionary, back: float) -> void:
	var w := p.size.x
	var h := p.size.y
	var far := p.size.z * 0.5 + 1.5
	p.tone = Color(1.0, 0.97, 0.90)
	p.ambience = Color(0.34, 0.35, 0.37)
	for x: float in [-3.2, 0.0, 3.2]:
		for z: float in [-1.6, 2.4, 5.6]:
			p.lamp(Vector3(x, h - 0.15, z), Color(1.0, 0.98, 0.93), 0.62, 4.2)
			p.box(Vector3(x, h - 0.06, z), Vector3(1.3, 0.05, 0.22), Color(1.0, 0.98, 0.94), Place.GLOW)
	p.plane(Vector3(-w * 0.5, 0, back - 0.6), Vector3(w, 0, 0), Vector3(0, 0, far - back + 0.6), Color("#8C6B45"), Place.WOOD, Color("#6E5233"), 0.5)
	p.plane(Vector3(-w * 0.5, 0, back - 0.6), Vector3(0, h, 0), Vector3(w, 0, 0), Color("#C9C6BC"), Place.WALL, Color("#4C6076"))
	p.plane(Vector3(-w * 0.5, 0, back - 0.6), Vector3(0, 0, far - back + 0.6), Vector3(0, h, 0), Color("#C4C1B7"), Place.WALL, Color("#4C6076"))
	p.plane(Vector3(w * 0.5, 0, back - 0.6), Vector3(0, h, 0), Vector3(0, 0, far - back + 0.6), Color("#C4C1B7"), Place.WALL, Color("#4C6076"))
	p.plane(Vector3(-w * 0.5, 0, far), Vector3(w, 0, 0), Vector3(0, h, 0), Color("#BEBBB1"), Place.WALL, Color("#4C6076"))
	p.plane(Vector3(-w * 0.5, h, back - 0.6), Vector3(0, 0, far - back + 0.6), Vector3(w, 0, 0), Color("#B9B6AC"), Place.PAINT)
	var led: Vector2 = LED[0]
	p.picture(Vector3(0, led.y * 0.5 + 0.55, back + 0.02), led, d.led, 0.0, Color(0.78, 0.78, 0.76))
	for s: float in [-1.0, 1.0]:
		p.tube(Vector3(s * (led.x * 0.5 + 0.06), 0, back), Vector3(s * (led.x * 0.5 + 0.06), led.y + 0.75, back), 0.03, Color("#8D9097"))
		p.tube(Vector3(s * (led.x * 0.5 + 0.06), 0.05, back - 0.35), Vector3(s * (led.x * 0.5 + 0.06), 0.05, back + 0.45), 0.025, Color("#8D9097"))
	p.tube(Vector3(-led.x * 0.5 - 0.06, led.y + 0.7, back), Vector3(led.x * 0.5 + 0.06, led.y + 0.7, back), 0.025, Color("#8D9097"))
	p.box(Vector3(0, 0.012, -0.4), Vector3(7.4, 0.024, 5.0), Color("#23262D"), Place.MAT)
	for i in 3:
		crowd.put(Vector3((i - 1) * 1.5 + crowd.rng.randf_range(-0.3, 0.3), 0.0, 3.1), -PI * 0.5, 2, 1.0)
	for r in 3:
		for i in 9:
			var at := Vector3((i - 4) * 0.82 + (0.3 if r % 2 == 1 else 0.0), 0, 4.1 + r * 0.95)
			if crowd.rng.randf() < 0.82:
				crowd.put(at, -PI * 0.5, 1, 1.05)
			p.box(at + Vector3(0, 0.44, 0.0), Vector3(0.42, 0.03, 0.40), Color("#1D1F24"), Place.LEATHER)
			p.box(at + Vector3(0, 0.70, 0.20), Vector3(0.42, 0.22, 0.03), Color("#1D1F24"), Place.LEATHER)
			for leg: float in [-0.19, 0.19]:
				p.tube(at + Vector3(leg, 0.0, 0.18), at + Vector3(leg, 0.82, 0.20), 0.011, Color("#8D9097"))
	crowd.light(Color(1.02, 0.99, 0.94), Color(0.55, 0.57, 0.60))


func _truss(p: Place, n: int, led: Vector2, left: Color, right: Color) -> void:
	var y := led.y + 1.25
	var z := 1.35
	var half := led.x * 0.5 + 0.8
	for off: Array in [[0.0, 0.0], [0.34, 0.0], [0.0, 0.34], [0.34, 0.34]]:
		p.tube(Vector3(-half, y + float(off[0]), z + float(off[1])), Vector3(half, y + float(off[0]), z + float(off[1])), 0.025, STEEL)
	var bays := 10 + n * 4
	for i in bays:
		var x := lerpf(-half, half, float(i) / bays)
		var x2 := lerpf(-half, half, float(i + 1) / bays)
		p.tube(Vector3(x, y, z), Vector3(x2, y + 0.34, z), 0.014, STEEL)
		p.tube(Vector3(x, y, z + 0.34), Vector3(x2, y + 0.34, z + 0.34), 0.014, STEEL)
	var cans := 4 + n * 2
	for i in cans:
		var x := lerpf(-half + 0.5, half - 0.5, (i + 0.5) / cans)
		var ink := left if x < 0.0 else right
		var aim := Vector3(x * 0.35, 0.0, -0.6)
		var from := Vector3(x, y - 0.16, z + 0.1)
		p.tube(from, from + (aim - from).normalized() * 0.34, 0.11, Color("#111216"))
		p.halo(from + (aim - from).normalized() * 0.37, Vector2(0.85, 0.85), Color(ink.lerp(Color.WHITE, 0.55), 0.85))
		if n >= 2 and i % 2 == 0:
			p.shaft(from, aim, ink.lerp(Color.WHITE, 0.5), 0.10, 0.95, 0.16)


## Balança com mostrador, as marcas da encarada e o púlpito do locutor.
func _scale(p: Place, d: Dictionary) -> void:
	var z := -0.75
	if not bool(d.get("bare", false)):
		p.box(Vector3(0, 0.045, z), Vector3(0.66, 0.09, 0.66), Color("#1B1D22"), Place.METAL)
		p.box(Vector3(0, 0.093, z), Vector3(0.56, 0.012, 0.56), Color("#0C0D0F"), Place.RUBBER)
		p.tube(Vector3(0.50, 0.0, z - 0.12), Vector3(0.50, 1.18, z - 0.12), 0.032, Color("#A9ACB3"))
		p.box(Vector3(0.50, 1.26, z - 0.10), Vector3(0.44, 0.24, 0.07), Color("#131418"), Place.PAINT)
		p.box(Vector3(0.50, 1.26, z - 0.060), Vector3(0.38, 0.17, 0.012), Color("#1A0506"), Place.PAINT)
		screen = p.words(Vector3(0.50, 1.258, z - 0.048), "0,0", 0.13, Color("#FF4A3C"), 0.0, true, Fonts.cut(800.0, 90.0))
		screen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for s: float in [-1.0, 1.0]:
		p.box(Vector3(s * 0.34, 0.013, 1.0), Vector3(0.34, 0.004, 0.05), Color("#E9E6DD"), Place.PAINT)
		p.box(Vector3(s * 0.34, 0.013, 1.0), Vector3(0.05, 0.004, 0.34), Color("#E9E6DD"), Place.PAINT)
	spots = {"balanca": Vector2(0, z), "encarada_a": Vector2(-0.36, 1.0), "encarada_b": Vector2(0.36, 1.0), "dirigente": Vector2(0.0, 0.28),
		"oficial": Vector2(1.55, z - 0.45), "entrada_a": Vector2(-5.2, -1.6), "entrada_b": Vector2(5.2, -1.6), "fica_a": Vector2(-2.1, -0.35), "fica_b": Vector2(2.1, -0.35), "foto": Vector2(0, 0.9)}


## Mesa dos dois lados e o dirigente no meio.
func _tables(p: Place, d: Dictionary) -> void:
	var n := int(d.n)
	var far := 2.35 if n > 0 else 1.75
	var long := 2.7 if n > 0 else 1.9
	for s: float in [-1.0, 1.0]:
		var x := s * far
		p.box(Vector3(x, 0.755, 0.30), Vector3(long, 0.045, 0.80), Color("#0E0F12"), Place.CLOTH)
		p.box(Vector3(x, 0.375, 0.69), Vector3(long, 0.73, 0.03), Color("#0A0B0D"), Place.CLOTH)
		p.shade(Vector3(x, 0.37, 0.3), Vector3(long, 0.74, 0.8))
		p.box(Vector3(x, 0.70, 0.712), Vector3(long, 0.03, 0.012), (d.left if s < 0.0 else d.right) as Color, Place.GLOW)
		for c in (3 if n > 0 else 2):
			var at := x + (c - (1.0 if n > 0 else 0.5)) * 0.86
			p.box(Vector3(at, 0.46, -0.42), Vector3(0.46, 0.06, 0.46), Color("#17181C"), Place.LEATHER)
			p.box(Vector3(at, 0.80, -0.66), Vector3(0.44, 0.62, 0.05), Color("#17181C"), Place.LEATHER)
			p.tube(Vector3(at + 0.43, 0.78, 0.02), Vector3(at + 0.43, 0.94, 0.02), 0.026, Color("#7E9BB0"), Place.VINYL)
			p.tube(Vector3(at + 0.43, 0.94, 0.02), Vector3(at + 0.43, 0.965, 0.02), 0.012, Color("#2C4F7C"), Place.PAINT)
		if d.get("logo") is Texture2D:
			p.picture(Vector3(x, 0.38, 0.712), Vector2(0.46, 0.46), d.logo, 0.0, Color(0.9, 0.9, 0.9), true)
	if n > 0:
		p.box(Vector3(0, 0.56, 0.42), Vector3(0.72, 1.12, 0.46), Color("#111216"), Place.PAINT)
		p.box(Vector3(0, 1.14, 0.38), Vector3(0.80, 0.05, 0.56), Color("#1B1D22"), Place.PAINT)
		if d.get("logo") is Texture2D:
			p.picture(Vector3(0, 0.66, 0.656), Vector2(0.50, 0.50), d.logo, 0.0, Color(0.95, 0.95, 0.95), true)
		p.tube(Vector3(0.10, 1.16, 0.40), Vector3(0.05, 1.42, 0.24), 0.009, Color("#22242A"))
		p.ball(Vector3(0.05, 1.43, 0.235), Vector3(0.05, 0.05, 0.05), Color("#0C0D0F"))
	spots = {"cadeira_a": Vector2(-far, -0.30), "cadeira_b": Vector2(far, -0.30), "apresentador": Vector2(0.0, -0.10), "encarada_a": Vector2(-0.34, 1.45),
		"encarada_b": Vector2(0.34, 1.45), "dirigente": Vector2(0.0, 0.95), "levanta_a": Vector2(-far + 0.1, 1.35), "levanta_b": Vector2(far - 0.1, 1.35)}


## Treino aberto: tatame no palco, manopla e corda num canto.
func _mats(p: Place, d: Dictionary) -> void:
	var n := int(d.n)
	var wide := minf(8.0, (LED[n] as Vector2).x - 0.6)
	for x in int(wide):
		for z in 5:
			var edge := x == 0 or x == int(wide) - 1 or z == 0 or z == 4
			var ink := Color("#7C0F15") if edge else (Color("#2B2E35") if (x + z) % 2 == 0 else Color("#23252B"))
			p.box(Vector3(x - wide * 0.5 + 0.5, 0.02, -2.6 + z), Vector3(0.985, 0.04, 0.985), ink, Place.MAT)
	p.tube(Vector3(wide * 0.5 - 0.3, 0.05, -2.3), Vector3(wide * 0.5 - 0.3, 1.9, -2.3), 0.17, Color("#8E1016"), Place.LEATHER)
	spots = {"meio": Vector2(-0.45, -0.35), "tecnico": Vector2(0.75, -0.35), "entrada_a": Vector2(-4.6, -1.8), "frente": Vector2(0, 1.0)}


# --- Estúdio do cartaz -----------------------------------------------------------------------

func _studio(p: Place, d: Dictionary) -> void:
	p.size = Vector3(11, 4.6, 11)
	p.tone = Color.WHITE
	p.ambience = Color(0.10, 0.10, 0.115)
	p.lamp(Vector3(-1.9, 3.0, 0.9), Color(1.0, 0.98, 0.95), 1.35, 3.3)
	p.lamp(Vector3(2.2, 2.2, 0.2), Color(0.86, 0.92, 1.0), 0.45, 2.8)
	var paper: Color = d.get("paper", Color("#5A5C62"))
	# Fundo infinito: o papel desce da parede e vira piso numa curva.
	var r := 1.3
	var zb := -2.9
	var line := PackedVector3Array()
	for i in 10:
		line.append(Vector3(-4.2, lerpf(4.5, r, i / 10.0), zb))
	for i in 15:
		var turn_ := PI * 0.5 * i / 14.0
		line.append(Vector3(-4.2, r - r * sin(turn_), zb + r - r * cos(turn_)))
	for i in 14:
		line.append(Vector3(-4.2, 0, lerpf(zb + r, 3.0, (i + 1) / 14.0)))
	p.sweep(line, Vector3(8.4, 0, 0), paper, Place.PAINT)
	p.plane(Vector3(-5.5, -0.01, -5.5), Vector3(11, 0, 0), Vector3(0, 0, 11), Color("#2B2C30"), Place.CONCRETE, Color("#1E1F22"), 0.6)
	p.plane(Vector3(-5.5, 0, -3.3), Vector3(0, 4.6, 0), Vector3(11, 0, 0), Color("#17181B"), Place.PAINT)
	p.plane(Vector3(-5.5, 0, -5.5), Vector3(0, 0, 11), Vector3(0, 4.6, 0), Color("#1A1B1E"), Place.PAINT)
	p.plane(Vector3(5.5, 0, -5.5), Vector3(0, 4.6, 0), Vector3(0, 0, 11), Color("#1A1B1E"), Place.PAINT)
	p.plane(Vector3(-5.5, 0, 5.5), Vector3(11, 0, 0), Vector3(0, 4.6, 0), Color("#1A1B1E"), Place.PAINT)
	p.plane(Vector3(-5.5, 4.6, -5.5), Vector3(0, 0, 11), Vector3(11, 0, 0), Color("#0E0F11"), Place.PAINT)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * 2.5, 2.35, 1.0)
		var turn := atan2(-at.x, -at.z - 0.2)
		p.tube(Vector3(at.x, 0, at.z), at, 0.022, Color("#26282D"))
		for leg in 3:
			var a := TAU * leg / 3.0 + 0.4
			p.tube(Vector3(at.x, 0.45, at.z), Vector3(at.x + 0.45 * cos(a), 0.01, at.z + 0.45 * sin(a)), 0.014, Color("#26282D"))
		# A caixa de luz não faz sombra: é dela que a luz sai.
		var case := MeshInstance3D.new()
		var shell := BoxMesh.new()
		shell.size = Vector3(0.95, 1.30, 0.16) * M
		case.mesh = shell
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color("#0D0E10")
		cloth.roughness = 1.0
		case.material_override = cloth
		case.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		case.position = at * M
		case.rotation.y = turn
		p.add_child(case)
		var face := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.86, 1.20) * M
		face.mesh = quad
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(0.72, 0.74, 0.78)
		face.material_override = glow
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var out := Vector3(sin(turn), 0, cos(turn))
		face.position = (at + out * 0.085) * M
		face.rotation.y = turn
		p.add_child(face)
		lamps.append(face)
	p.box(Vector3(3.5, 0.45, 2.6), Vector3(0.9, 0.9, 0.6), Color("#26282D"), Place.PAINT, -0.5)
	p.box(Vector3(3.45, 1.16, 2.55), Vector3(0.62, 0.40, 0.03), Color("#3B5170"), Place.GLOW, PI - 0.5)
	spots = {"modelo": Vector2(0, -0.9), "fotografo": Vector2(-1.30, 1.30), "assistente": Vector2(-2.0, 1.7)}


# --- Hotel -----------------------------------------------------------------------------------

func _hotel(p: Place, _d: Dictionary) -> void:
	p.size = Vector3(5.6, 2.9, 5.0)
	p.tone = Color(1.0, 0.95, 0.87)
	p.ambience = Color(0.17, 0.165, 0.17)
	p.lamp(Vector3(-0.9, 2.7, -1.0), Color(1.0, 0.94, 0.84), 0.62, 2.6)
	p.lamp(Vector3(1.9, 1.95, -2.1), Color(1.0, 0.86, 0.68), 1.05, 2.6)
	p.lamp(Vector3(2.5, 1.7, 1.2), Color(1.0, 0.80, 0.58), 0.35, 2.0)
	var hx := 2.8
	var hz := 2.5
	var tile := Color("#D3D8D5")
	p.plane(Vector3(-hx, 0, -hz), Vector3(hx * 2, 0, 0), Vector3(0, 0, hz * 2), Color("#4A4C50"), Place.TILE, Color("#2E3033"), 0.3)
	p.plane(Vector3(-hx, 0, -hz), Vector3(0, 2.9, 0), Vector3(hx * 2, 0, 0), tile, Place.TILE, Color("#AEB5B2"), 0.3)
	p.plane(Vector3(-hx, 0, -hz), Vector3(0, 0, hz * 2), Vector3(0, 2.9, 0), tile, Place.TILE, Color("#AEB5B2"), 0.3)
	p.plane(Vector3(hx, 0, -hz), Vector3(0, 2.9, 0), Vector3(0, 0, hz * 2), Color("#B9B5AA"), Place.PAINT)
	p.plane(Vector3(-hx, 0, hz), Vector3(hx * 2, 0, 0), Vector3(0, 2.9, 0), Color("#B9B5AA"), Place.PAINT)
	p.plane(Vector3(-hx, 2.9, -hz), Vector3(0, 0, hz * 2), Vector3(hx * 2, 0, 0), Color("#D6D3CA"), Place.PAINT)
	# Banheira: quatro bordas, fundo claro e a água por dentro. Pés para +X.
	var bx := -0.55
	var bz := -1.55
	var white := Color("#E9E8E4")
	var long := 1.85
	var deep := 0.60
	p.box(Vector3(bx, deep * 0.5, bz + 0.44), Vector3(long, deep, 0.09), white, Place.METAL)
	p.box(Vector3(bx, deep * 0.5, bz - 0.44), Vector3(long, deep, 0.09), white, Place.METAL)
	p.box(Vector3(bx - long * 0.5 + 0.05, deep * 0.5, bz), Vector3(0.10, deep, 0.88), white, Place.METAL)
	p.box(Vector3(bx + long * 0.5 - 0.05, deep * 0.5, bz), Vector3(0.10, deep, 0.88), white, Place.METAL)
	p.box(Vector3(bx, 0.06, bz), Vector3(long, 0.12, 0.88), white.darkened(0.15), Place.METAL)
	p.shade(Vector3(bx, 0.3, bz), Vector3(long, 0.6, 0.97))
	p.tube(Vector3(bx + long * 0.5 - 0.05, deep, bz), Vector3(bx + long * 0.5 - 0.05, deep + 0.16, bz), 0.022, Color("#C9CCD2"))
	p.tube(Vector3(bx + long * 0.5 - 0.05, deep + 0.16, bz), Vector3(bx + long * 0.5 - 0.20, deep + 0.13, bz), 0.018, Color("#C9CCD2"))
	wet = MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(long - 0.18, 0.80) * M
	wet.mesh = sheet
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.42, 0.62, 0.66, 0.58)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.08
	water.metallic_specular = 0.7
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	wet.material_override = water
	wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wet.position = Vector3(bx, 0.43, bz) * M
	wet.set_meta(&"y", wet.position.y)
	p.add_child(wet)
	# Pia, espelho com a luz em cima, toalhas, balança de chão e a porta do quarto.
	p.box(Vector3(2.05, 0.42, -2.15), Vector3(1.25, 0.84, 0.60), Color("#5B4632"), Place.WOOD)
	p.box(Vector3(2.05, 0.87, -2.15), Vector3(1.30, 0.06, 0.64), Color("#E3E0D8"), Place.VINYL)
	p.box(Vector3(2.05, 1.62, -2.47), Vector3(1.05, 1.05, 0.03), Color("#93A3AB"), Place.VINYL)
	p.box(Vector3(2.05, 2.24, -2.43), Vector3(0.9, 0.07, 0.07), Color(1.0, 0.95, 0.84), Place.GLOW)
	for i in 3:
		p.box(Vector3(-2.68, 1.62 - i * 0.03, -1.5 + i * 0.01), Vector3(0.06, 0.6, 0.42), Color("#F1EFE8"), Place.CLOTH)
	p.tube(Vector3(-2.70, 1.94, -1.85), Vector3(-2.70, 1.94, -1.15), 0.016, Color("#C9CCD2"))
	for i in 4:
		p.box(Vector3(1.62 + 0.02 * i, 0.94 + 0.055 * i, -2.15), Vector3(0.38, 0.05, 0.26), Color("#F1EFE8"), Place.CLOTH)
	p.box(Vector3(1.30, 0.035, -0.55), Vector3(0.40, 0.06, 0.40), Color("#1B1D22"), Place.VINYL)
	p.box(Vector3(0.48, 0.43, -0.62), Vector3(0.40, 0.05, 0.34), Color("#8A6B49"), Place.WOOD)
	for leg: Vector2 in [Vector2(-0.16, -0.12), Vector2(0.16, -0.12), Vector2(-0.16, 0.12), Vector2(0.16, 0.12)]:
		p.tube(Vector3(0.48 + leg.x, 0.0, -0.62 + leg.y), Vector3(0.48 + leg.x * 0.8, 0.42, -0.62 + leg.y * 0.8), 0.017, Color("#8A6B49"))
	screen = p.words(Vector3(1.30, 0.069, -0.40), "0,0", 0.085, Color("#9FF0B2"), 0.0, true, Fonts.cut(800.0, 90.0))
	screen.rotation.x = -PI * 0.5
	screen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.box(Vector3(2.28, 0.46, 0.05), Vector3(0.46, 0.05, 0.46), Color("#5B4632"), Place.WOOD)
	p.box(Vector3(2.52, 0.74, 0.05), Vector3(0.05, 0.58, 0.46), Color("#5B4632"), Place.WOOD)
	for leg: Vector2 in [Vector2(-0.2, -0.2), Vector2(0.2, -0.2), Vector2(-0.2, 0.2), Vector2(0.2, 0.2)]:
		p.tube(Vector3(2.28 + leg.x, 0.0, 0.05 + leg.y), Vector3(2.28 + leg.x, 0.45, 0.05 + leg.y), 0.02, Color("#5B4632"))
	p.box(Vector3(2.77, 1.05, 1.25), Vector3(0.05, 2.1, 0.92), Color("#4B3A2A"), Place.WOOD)
	for i in (4 if AppSettings.fight_quality <= 0 else 7):
		var q := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.1, 1.1) * M
		q.mesh = quad
		var fog := StandardMaterial3D.new()
		fog.albedo_texture = FightView3D._halo()
		fog.albedo_color = Color(0.86, 0.90, 0.92, 0.0)
		fog.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fog.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fog.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		fog.billboard_keep_scale = true
		q.material_override = fog
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.set_meta(&"at", Vector3(bx - 0.7 + 1.4 * fposmod(i * 0.618, 1.0), 0.45, bz + 0.1) * M)
		q.set_meta(&"a", 0.22)
		p.add_child(q)
		steam.append(q)
	spots = {"banho": Vector2(bx - 0.44, bz), "cadeira": Vector2(2.28, 0.05), "balanca": Vector2(1.30, -0.55), "tecnico": Vector2(0.55, -0.85), "banco": Vector2(0.48, -0.62), "porta": Vector2(2.2, 0.9)}
