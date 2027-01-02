class_name ArenaBowl
extends RefCounted
## A arena em volta da jaula, em tamanho real e em duas réguas.
##
## **Régua dos corpos** (`METER`): o boneco de 1,78 m mede 6,85 unidades da sola ao alto da cabeça, então um metro vale
## 3,85. Jaula, plataforma, passarela e escada seguem por ela (`apothem`, `walkway`, `ground`): octógono de 30 pés
## entre as faces, grade de 1,75 m, plataforma a 1,20 m do piso. É a régua de tudo que encosta nas pessoas.
##
## **Régua do prédio** (`BUILD`): piso, cadeiras, arquibancada, camarotes, treliça, mesas e plateia foram desenhados com
## 4,66 por metro e entram na cena pelo nó `_hall`, reduzidos por `HALL`. Dentro dele valem `floor_a`, `rig_y`,
## `ring_point`, `deck_y`, `edge()` e `base()`. Misturar as duas réguas deixava os atletas 17% menores que a jaula.
const VenueDesign := preload("res://scripts/ui/fight2d/venue_design.gd")
const Art := preload("res://scripts/ui/fight2d/canvas_art.gd")
const METER := 3.85
const BUILD := 4.66
const HALL := METER / BUILD
const FOOT := 0.3048
const APEX_FEET := 25.0
const UFC_FEET := 30.0
## Ringue de boxe entre as cordas. As regras pedem de 16 a 24 pés; disputa de título costuma ser em 20 ou 22.
const RING_FEET := 22.0
## Da lona ao alto da proteção da grade: 5 pés e 9 polegadas.
const FENCE_TOP := 1.753
## Gente da plateia e da imprensa nesta régua: a malha e a figura têm 1,80 m em escala 1.
const CROWD := Vector2(0.90, 1.03) / HALL

var house: VenueDesign
var view: FightView3D
## Apótema da jaula (centro até a face), altura do piso da arena em relação à lona e largura da passarela, na régua
## dos corpos: 1,20 m de plataforma e 1,22 m de passarela (o octógono tem 38 pés por fora).
var apothem := 17.6
var ground := -1.20 * METER
var walkway := 4.0 * FOOT * METER
## Meio-eixos do piso até a mureta da arquibancada, comprimento em x.
var floor_a := 140.0
var floor_b := 82.0
var lower := 22
var upper := 14
var roof := 125.0
var mats: Array[ShaderMaterial] = []
## Altura e meia largura da treliça de luz, e o material dos feixes.
var rig_y := 43.0
var rig_half := 39.0
var beam: ShaderMaterial

const ROW_D := 4.0
const LOWER_H := 2.0
const UPPER_H := 2.9


func _init(design: VenueDesign, ring: bool) -> void:
	house = design
	apothem = half_width(design, ring)
	if ring:
		# O avental do ringue é mais estreito que a passarela da jaula.
		walkway = 1.0 * METER
	var big := house.kind == VenueDesign.STADIUM
	var k := clampf(house.depth, 0.3, 1.7)
	if house.low_roof():
		# Estúdio e ginásio: poucas fileiras perto da jaula e teto baixo.
		floor_a = lerpf(62.0, 92.0, smoothstep(0.3, 0.66, k))
		floor_b = lerpf(54.0, 70.0, smoothstep(0.3, 0.66, k))
		lower = roundi(lerpf(7.0, 13.0, smoothstep(0.3, 0.66, k)))
		upper = 0
		roof = lerpf(46.0, 72.0, smoothstep(0.45, 0.70, house.rise))
	elif big:
		floor_a = 235.0
		floor_b = 175.0
		lower = 34
		upper = 20
		roof = 260.0
	else:
		floor_a = 118.0 + 22.0 * k
		floor_b = 66.0 + 16.0 * k
		lower = roundi(20.0 + 3.0 * house.rise)
		upper = roundi(13.0 * house.rise)
		roof = 104.0 + 24.0 * house.rise


## Meia largura da jaula por local: 25 pés no Apex, 30 pés no octógono grande, 22 pés no ringue de boxe.
static func half_width(design: VenueDesign, ring: bool) -> float:
	var feet := RING_FEET if ring else (APEX_FEET if design != null and design.key == "Meta APEX" else UFC_FEET)
	return feet * FOOT * 0.5 * METER


## Beira da plataforma e piso da arena na régua do prédio.
func edge() -> float:
	return (apothem + walkway) / HALL


func base() -> float:
	return ground / HALL


## Ponto do anel a `d` da mureta. A planta é um retângulo de cantos redondos, como numa arena.
func ring_point(angle: float, d: float, y: float) -> Vector3:
	var c := cos(angle)
	var s := sin(angle)
	const N := 0.62
	return Vector3(signf(c) * pow(absf(c), N) * (floor_a + d), y, signf(s) * pow(absf(s), N) * (floor_b + d))


func _path(d: float, steps: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in steps + 1:
		out.append(ring_point(TAU * i / steps, d, 0.0))
	return out


func deck_y(level: int, row: int) -> float:
	if level == 0:
		return base() + 4.6 + row * LOWER_H
	return base() + 4.6 + lower * LOWER_H + 19.0 + row * UPPER_H


func build(host: FightView3D) -> void:
	view = host
	_floor()
	_platform()
	if Art.alone(view.brain._ads):
		return # Octógono de academia: o salão em volta é de quem chamou (`spar_hall.gd`).
	_tiers()
	_suites()
	_grid()


## Peça do prédio. Com `stage`, peça da plataforma, na régua dos corpos.
func _put(mesh: Mesh, mat: Material, at := Vector3.ZERO, turn := 0.0, stage := false) -> MeshInstance3D:
	var mi := view._add(mesh, mat, at, turn, null if stage else view._hall)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _floor() -> void:
	var disk := CylinderMesh.new()
	disk.top_radius = maxf(floor_a, floor_b) * 1.6
	disk.bottom_radius = disk.top_radius
	disk.height = 0.2
	disk.radial_segments = 40
	_put(disk, view._shell_material(Color("#14161C")), Vector3(0, base() - 0.1, 0))


## Saia da plataforma, passarela por fora da grade, portões e escadas de metal. Régua dos corpos.
func _platform() -> void:
	var sides: int = 4 if view.brain.ring else (24 if view.brain._circle else view.brain.cage_sides)
	var half := PI / sides
	var out := apothem + walkway
	var width := 2.0 * out * tan(half)
	var skirt := FightView3D._mat(Color("#0C0D11"), 0.7)
	var lip := FightView3D._mat(Color("#15161A").lerp(view._org, 0.10), 0.6)
	var glow := view._lit(Color.WHITE)
	glow.vertex_color_use_as_albedo = false
	glow.albedo_color = view._org.lightened(0.18)
	var show := ArenaSet.led_material(Vector2(width * 7.0 / HALL, 34.0), 0.95, view._org)
	mats.append(show)
	for k in sides:
		var a := 2.0 * half * k
		var dir := Vector3(sin(a), 0, cos(a))
		_put(ArenaSet._box(width, -ground, 0.25), skirt, dir * out + Vector3.UP * ground * 0.5, a, true)
		_put(ArenaSet._box(width, 0.28, 0.42), lip, dir * out + Vector3.UP * -0.115, a, true)
		if sides <= 8 and not Art.alone(view.brain._ads):
			var tall := -ground - 1.24
			var panel := QuadMesh.new()
			panel.size = Vector2(width * 0.96, tall)
			_put(panel, show, dir * (out + 0.15) + Vector3.UP * (ground * 0.5 - 0.08), a, true)
			var word := view._print(view._branding(k) if k % 2 == 1 else view._logo.to_upper(), dir * (out + 0.20) + Vector3.UP * (ground * 0.5 - 0.08), Color.WHITE, width * 0.6, tall * 0.63)
			word.rotation.y = a
	if sides <= 8 and not view.brain.ring and not Art.alone(view.brain._ads):
		_boards(sides, half, out)
	# Portões opostos: o do corredor da entrada e o do outro canto, com escada de cinco degraus. No ringue só
	# o lado do corredor tem escada: é por ela que o pugilista sobe para passar pelas cordas (`RingEntry`).
	var steel := FightView3D._mat(Color("#3A3E46"), 0.35)
	steel.metallic = 0.6
	var run := RingEntry.RUN
	var rise := RingEntry.RISE
	var lean := atan2(rise, run)
	var along := (RingEntry.TREADS + 0.35) * run / cos(lean)
	for sd: float in ([-1.0] if view.brain.ring else [-1.0, 1.0]):
		for n in RingEntry.TREADS:
			var tread := Vector3(sd * (out + RingEntry.STEP + n * run), -RingEntry.TOP - 0.09 - n * rise, 0)
			_put(ArenaSet._box(run + 0.05, 0.18, 5.3), steel, tread, 0.0, true)
			# Espelho fechado e filete aceso na quina: vazada e no escuro, a escada sumia e o pé parecia pisar no ar.
			_put(ArenaSet._box(0.10, rise - 0.16, 5.2), skirt, tread + Vector3(sd * (run * 0.5 - 0.06), -rise * 0.5, 0), 0.0, true)
			_put(ArenaSet._box(0.05, 0.06, 5.1), glow, tread + Vector3(sd * (run * 0.5 + 0.03), 0.04, 0), 0.0, true)
		# Corrimão a 90 cm do piso do degrau.
		for z: float in [-2.73, 2.73]:
			var middle := Vector3(sd * (out + RingEntry.STEP + run * (RingEntry.TREADS - 1) * 0.5), -RingEntry.TOP - rise * (RingEntry.TREADS - 1) * 0.5 + 0.90 * METER, z)
			var rail := _put(ArenaSet._box(along, 0.14, 0.14), steel, middle, 0.0, true)
			rail.rotation.z = -sd * lean
			var bars: Array = [rail]
			for n: float in [0.0, RingEntry.TREADS - 1.0]:
				bars.append(_put(ArenaSet._box(0.14, 0.90 * METER, 0.14), steel, Vector3(sd * (out + RingEntry.STEP + n * run), -RingEntry.TOP - n * rise + 0.45 * METER, z), 0.0, true))
			# Sai da frente da lente junto com a grade, quando o que se filma está lá dentro.
			view._fence.append([bars, Vector3(sd * (out - 0.16), 0, 0), true])


## Mureta de LED na beira da plataforma, virada para dentro: é a tarja preta de letras brancas que aparece atrás da grade
## em todo quadro de transmissão. Não existe nos dois lados com escada. Some junto com a grade na frente da lente.
func _boards(sides: int, half: float, out: float) -> void:
	const TALL := 0.27 * METER
	var names := Art.names(view.brain._ads)
	var event := view._logo.to_upper() if not view._logo.is_empty() else "CAGEPULSE MMA"
	var body := FightView3D._mat(Color("#08090B"), 0.45)
	var lamp := view._lit(Color.WHITE)
	lamp.vertex_color_is_srgb = true
	lamp.disable_fog = true
	var inner := out - 0.16
	var width := 2.0 * inner * tan(half)
	for k in sides:
		if k == sides / 4 or k == 3 * sides / 4:
			continue
		var a := 2.0 * half * k
		var dir := Vector3(sin(a), 0, cos(a))
		var board := _put(ArenaSet._box(width, TALL, 0.16), body, dir * inner + Vector3.UP * (TALL * 0.5 + 0.02), a, true)
		var face := Art.strip([String(names[(k * 2) % names.size()]), event, String(names[(k * 2 + 1) % names.size()])], Vector2(width * 0.995, TALL * 0.98), Color("#E6EAF2"), Color("#0D0E11"))
		var words := _put(face, lamp, dir * (inner - 0.085) + Vector3.UP * (TALL * 0.5 + 0.02), a + PI, true)
		view._fence.append([[board, words], dir * inner])


func _crowd_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/fight2d/bowl_3d.gdshader")
	m.set_shader_parameter("people", preload("res://assets/corpo3d/torcida.png"))
	m.set_shader_parameter("still", float(AppSettings.reduce_motion))
	m.set_shader_parameter("light", Color("#D6DBE6").lerp(house.light, 0.20))
	m.set_shader_parameter("wash", (1.0 if view._quality.level >= 2 else .69) if AppSettings.cinema else 0.0)
	m.set_shader_parameter("pairs", 0.0 if view._quality.pick("torcida") == 0 else 1.0)
	return m


## Todas as filas numa malha só: uma faixa por fila, com a cadeira na coordenada da textura.
func _tiers() -> void:
	var level: int = view._quality.pick("torcida")
	var steps: int = [36, 48, 64, 80][clampi(level, 0, 3)]
	var crowd := SurfaceTool.new()
	crowd.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := SurfaceTool.new()
	step.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skip := 1 if level > 0 else 2
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([house.key, "filas"])
	# Cadeiras no piso, do corredor de serviço até a mureta.
	var near := edge() + 22.0
	var row_id := 0
	# Setores retos dos quatro lados. Do lado da entrada fica o corredor do túnel até a jaula.
	for side in 4:
		var turn := PI * 0.5 * side
		var facing := Vector3(sin(turn), 0, cos(turn))
		var along := Vector3(facing.z, 0, -facing.x)
		var long := side % 2 == 1
		var reach := (floor_a if long else floor_b) - 7.0
		var d := near
		while d < reach:
			var k := (d - near) / maxf(1.0, floor_a - near)
			# Até onde a fila vai antes de encostar na mureta arredondada ou no setor vizinho.
			var wide := (floor_b if long else floor_a) * pow(1.0 - pow(d / (floor_a if long else floor_b), 3.2), 1.0 / 3.2) - 5.0
			if not long:
				wide = minf(wide, d + 4.0)
			else:
				wide = minf(wide, maxf(d - 6.0, near * 0.6)) if d < floor_b - 7.0 else wide
			for half: float in [-1.0, 1.0]:
				var from := facing * d + along * half * (6.4 if long else 1.6) + Vector3.UP * base()
				var to := facing * d + along * half * wide + Vector3.UP * base()
				if wide > 9.0:
					_line(crowd, from, to, row_id, 0.05 + 0.25 * k, lerpf(0.95, 0.62, k), rng.randf() * 90.0)
			row_id += 1
			d += 4.6 * skip
	for tier in 2:
		var count := lower if tier == 0 else upper
		var from := 1.5 if tier == 0 else lower * ROW_D - 3.0
		for r in range(0, count, skip):
			var y := deck_y(tier, r)
			var at := from + r * ROW_D
			var far := clampf((r + (0 if tier == 0 else lower)) / float(lower + upper + 1), 0.0, 1.0)
			var sections := _sections(at, steps)
			_strip(crowd, at, y, sections, row_id, 0.25 + 0.75 * far, lerpf(0.72, 0.26, pow(far, 0.7)), rng.randf() * 90.0)
			row_id += 1
			_tread(step, at, y, (LOWER_H if tier == 0 else UPPER_H) * skip, ROW_D * skip, sections, house.seats.darkened(lerpf(0.45, 0.72, far)))
		if count > 0:
			# Mureta da frente de cada anel.
			_wall(step, from - 1.6, deck_y(tier, 0) - (4.6 if tier == 0 else 5.0), deck_y(tier, 0) + 2.2, steps, Color("#101218"), _sections(from - 1.6, steps))
	var mat := _crowd_material()
	mats.append(mat)
	view._bowl_mats.append(mat)
	_put(crowd.commit(), mat)
	_put(step.commit(), view._shell_material(Color.WHITE))


## A distância acumulada acompanha as quinas da arena. O corredor liga
## os mesmos setores em todos os degraus, mesmo quando a fila cresce.
func _sections(d: float, steps: int) -> PackedFloat32Array:
	var path := _path(d, steps)
	var result := PackedFloat32Array([0.0])
	for i in steps:
		result.append(result[i] + path[i].distance_to(path[i+1]))
	var scale := float(house.bays) / result[steps]
	for i in steps + 1:
		result[i] *= scale
	return result


func _strip(b: SurfaceTool, d: float, y: float, sections: PackedFloat32Array, row: int, far: float, lum: float, offset: float) -> void:
	const TALL := 7.6
	const SEAT := 2.15
	var s := offset
	var steps := sections.size() - 1
	var prev := ring_point(0.0, d, y)
	for i in range(1, steps + 1):
		var next := ring_point(TAU * i / steps, d, y)
		var run := prev.distance_to(next) / SEAT
		for v: Array in [[prev, 0.0, s], [next, 0.0, s + run], [prev, 1.0, s], [next, 0.0, s + run], [next, 1.0, s + run], [prev, 1.0, s]]:
			b.set_color(Color(lum, lum, lum, far))
			b.set_uv(Vector2(v[2], v[1]))
			b.set_uv2(Vector2(row, sections[i - 1] if v[2] == s else sections[i]))
			b.add_vertex((v[0] as Vector3) + Vector3.UP * TALL * float(v[1]))
		s += run
		prev = next


func _line(b: SurfaceTool, from: Vector3, to: Vector3, row: int, far: float, lum: float, offset: float) -> void:
	const TALL := 7.2
	var s1 := offset + from.distance_to(to) / 2.4
	for v: Array in [[from, 0.0, offset], [to, 0.0, s1], [from, 1.0, offset], [to, 0.0, s1], [to, 1.0, s1], [from, 1.0, offset]]:
		b.set_color(Color(lum, lum, lum, far))
		b.set_uv(Vector2(v[2], v[1]))
		b.set_uv2(Vector2(row, -1.0))
		b.add_vertex((v[0] as Vector3) + Vector3.UP * TALL * float(v[1]))


func _tread(b: SurfaceTool, d: float, y: float, rise: float, deep: float, sections: PackedFloat32Array, tint: Color) -> void:
	var steps := sections.size() - 1
	for i in steps:
		var a := TAU * i / steps
		var c := TAU * (i + 1) / steps
		var p := [ring_point(a, d - 1.0, y - rise), ring_point(c, d - 1.0, y - rise), ring_point(a, d - 1.0, y), ring_point(c, d - 1.0, y),
			ring_point(a, d - 1.0 + deep, y), ring_point(c, d - 1.0 + deep, y)]
		for q: Array in [[0, 0.55], [1, 0.55], [2, 0.8], [1, 0.55], [3, 0.8], [2, 0.8], [2, 1.0], [3, 1.0], [4, 0.6], [3, 1.0], [5, 0.6], [4, 0.6]]:
			b.set_uv(Vector2(sections[i + q[0] % 2], float(int(q[0]) >> 1)))
			b.set_color(tint * float(q[1]))
			b.add_vertex(p[q[0]])


func _wall(b: SurfaceTool, d: float, low: float, high: float, steps: int, tint: Color, sections := PackedFloat32Array()) -> void:
	b.set_uv(Vector2.ZERO)
	for i in steps:
		var a := TAU * i / steps
		var c := TAU * (i + 1) / steps
		var p := [ring_point(a, d, low), ring_point(c, d, low), ring_point(a, d, high), ring_point(c, d, high)]
		for q: int in [0, 1, 2, 1, 3, 2]:
			if not sections.is_empty():
				b.set_uv(Vector2(sections[i + q % 2], -1.0 - float(q >> 1)))
			b.set_color(tint)
			b.add_vertex(p[q])


## A testeira e os canhões de luz ficam fixos no mesmo corredor.
func aisle_rail() -> Vector2:
	var aisle := clampi(roundi(lower * .35), 4, 9)
	return Vector2((aisle - 3) * ROW_D + .5, deck_y(0, aisle) + 2.36)


## Anel de camarotes com a arquitetura de cada sede e as faixas de LED que correm em volta.
func _suites() -> void:
	var steps := 72
	var y := deck_y(0, lower)
	var d := lower * ROW_D + 1.0
	house.build(view._hall, view._quality.level)
	var arch: Node3D = view._hall.get_node("Arquibancada")
	var r := 22.0 + house.depth * 12.8
	var tall := 5.4 if not house.low_roof() else 2.6
	arch.scale = Vector3((floor_a + d + 3.0) / r, tall, (floor_b + d + 3.0) / r)
	arch.position.y = y + 5.6 - 6.0 * house.rise * tall
	var glass := view._shell_material(Color.WHITE)
	# O sombreador dobra a planta já no mundo: as medidas dele vão na régua dos corpos.
	glass.set_shader_parameter("gallery", Vector2(floor_a + d + 3.0, floor_b + d + 3.0) * HALL)
	(arch as GeometryInstance3D).material_override = glass
	# A testeira fica à frente dos camarotes e acima das últimas cadeiras.
	var bands := [[d - 3.0, y + 2.75, 2.65]]
	if upper > 0:
		bands.append([d - 7.2, y + 13.8, 3.35])
	# Testeira do corredor entre as cadeiras inferiores e a galeria.
	# Segue a planta de cada sede. Fica atrás da primeira fila e da grade,
	# inclusive quando a câmera contorna o octógono. Um único lote.
	if AppSettings.cinema and view._quality.level >= 1:
		var balcony := aisle_rail()
		bands.append([balcony.x, balcony.y, 1.26])
	var signal_ink := view._lit(Color.WHITE)
	signal_ink.vertex_color_is_srgb = true
	signal_ink.disable_fog = true
	for item: Array in bands:
		var b := SurfaceTool.new()
		b.begin(Mesh.PRIMITIVE_TRIANGLES)
		var length := 0.0
		for i in steps:
			length += ring_point(TAU * i / steps, item[0], 0).distance_to(ring_point(TAU * (i + 1) / steps, item[0], 0))
		var s := 0.0
		for i in steps:
			var p0 := ring_point(TAU * i / steps, item[0], item[1])
			var p1 := ring_point(TAU * (i + 1) / steps, item[0], item[1])
			var s1 := s + p0.distance_to(p1) / length
			for q: Array in [[p0, s, 1.0], [p1, s1, 1.0], [p0, s, 0.0], [p1, s1, 1.0], [p1, s1, 0.0], [p0, s, 0.0]]:
				b.set_uv(Vector2(q[1], q[2]))
				b.add_vertex((q[0] as Vector3) + Vector3.UP * float(item[2]) * (1.0 - float(q[2])))
			s = s1
		var led := ArenaSet.led_material(Vector2(length * 1.6, float(item[2]) * 1.6), 0.85, view._org if item == bands[0] else Color("#E3A521"))
		led.set_shader_parameter("base", 0.34)
		var aisle_board := float(item[2]) < 2.0
		led.set_shader_parameter("balcony", 3.0 if aisle_board else (1.0 if item == bands[0] else 2.0))
		led.set_shader_parameter("accent", house.light)
		led.set_shader_parameter("still", float(AppSettings.reduce_motion))
		mats.append(led)
		_put(b.commit(), led)
		if aisle_board:
			continue
		# Nome do evento e patrocinadores, repetidos em volta da casa: uma palavra por vão, que a faixa é curva.
		var gold: bool = item != bands[0]
		var event := view._logo.to_upper() if not view._logo.is_empty() else "CAGEPULSE MMA"
		var marks := Art.names(view.brain._ads)
		var words: Array = [event, marks[0], event, marks[1]] if gold else [marks[2], event, marks[3], marks[0]]
		var signs := 28 if house.low_roof() else 44
		for turn in words.size():
			var spots: Array = []
			for n in range(turn, signs, words.size()):
				var a := TAU * (n + 0.5) / signs
				var at := ring_point(a, float(item[0]) - 0.35, float(item[1]) + float(item[2]) * 0.5)
				var ahead := ring_point(a + 0.02, float(item[0]) - 0.35, at.y)
				var along := (ahead - at).normalized()
				var facing := Basis(-along, Vector3.UP, (-along).cross(Vector3.UP)).orthonormalized()
				if facing.z.dot(at) > 0.0:
					facing = facing.rotated(Vector3.UP, PI)
				spots.append([at, Color.WHITE, atan2(facing.z.x, facing.z.z)])
			view._cluster(view._hall, Art.strip([words[turn]], Vector2(17.0, float(item[2]) * 1.15), Color("#15171B") if gold else Color("#E9EDF4"), Color.TRANSPARENT, not gold), signal_ink, spots)


## Treliça de luz sobre a jaula, feixes, telões pendurados e vigas do teto.
func _grid() -> void:
	var low := house.low_roof()
	var y := 30.0 if low else 43.0
	var half := apothem / HALL + (9.0 if low else 18.0)
	rig_y = y
	rig_half = half
	var truss := view._shell_material(Color("#6A707C"))
	for off: float in [0.0, 2.2]:
		for k in 4:
			var a := PI * 0.5 * k
			_put(ArenaSet._box(half * 2.0, 0.5, 0.5), truss, Vector3(sin(a) * half, y + off, cos(a) * half), a)
	for k in 4:
		var a := PI * 0.5 * k
		for n in 14:
			var brace := _put(ArenaSet._box(0.26, 2.9, 0.26), truss, Vector3(sin(a) * half, y + 1.1, cos(a) * half) + Vector3(cos(a), 0, -sin(a)) * half * (n / 6.5 - 1.0), a)
			brace.rotate_object_local(Vector3.BACK, 0.72 if n % 2 == 0 else -0.72)
	var lamp := StandardMaterial3D.new()
	lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.albedo_color = Color(1.0, 0.98, 0.92)
	var rays := view._quality.pick("luzes")
	var volume := rays >= 2 and AppSettings.cinema
	var spread := Vector2(.49, 6.5)
	beam = ArenaSet.beam_material(Color("#FFF1DA"), spread, volume)
	beam.set_shader_parameter(&"power", .055 if volume else .11)
	var cone := ArenaSet.beam_mesh(spread, volume)
	var bulbs := []
	for k in 32:
		var side := k / 8
		var a := PI * 0.5 * side
		var along := half * ((k % 8) / 3.5 - 1.0)
		var at := Vector3(sin(a) * half, y - 0.6, cos(a) * half) + Vector3(cos(a), 0, -sin(a)) * along
		bulbs.append([at, Color(1.0, 0.98, 0.92) * (1.0 if k % 3 else 0.6), a])
		if k % 4 == 1 and rays >= 1:
			var target := Vector3(at.x * 0.28, 0, at.z * 0.28)
			var ray := MeshInstance3D.new()
			ray.mesh = cone
			ray.material_override = beam
			ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ray.transform = ArenaSet.aim_beam(at, target)
			view._hall.add_child(ray)
	# Painéis largos virados para a jaula, dentro da carcaça preta, como os da transmissão.
	var cans := []
	for b: Array in bulbs:
		cans.append([(b[0] as Vector3) + Vector3.UP * 0.62, Color("#0B0C0F"), b[2]])
	view._cluster(view._hall, ArenaSet._box(3.3, 1.0, 2.3), view._lit(Color.WHITE), cans)
	view._cluster(view._hall, ArenaSet._box(2.9, 0.34, 1.9), view._lit(Color.WHITE), bulbs)
	if rays >= 1 and AppSettings.cinema:
		_stars(half, y)
	# Fundo do prédio: parede até o teto e o teto fechado, para o céu das luzes nunca aparecer.
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var back := (lower + upper) * ROW_D + 6.0
	_wall(shell, back, base(), roof + 6.0, 40, Color("#07080C"))
	for i in 40:
		for p: Vector3 in [ring_point(TAU * i / 40.0, back, roof + 6.0), ring_point(TAU * (i + 1) / 40.0, back, roof + 6.0), Vector3(0, roof + 6.0, 0)]:
			shell.set_color(Color("#05060A"))
			shell.add_vertex(p)
	_put(shell.commit(), view._shell_material(Color.WHITE))
	# Vigas do teto, quase no escuro.
	var beams := []
	var span := floor_a + lower * ROW_D
	for k in 9:
		beams.append([Vector3((k - 4) * span * 0.22, roof, 0), Color("#0C0E13"), 0.0])
	view._cluster(view._hall, ArenaSet._box(2.4, 5.0, (floor_b + (lower + upper) * ROW_D) * 2.0), view._lit(Color.WHITE), beams)


## Refletores coloridos da treliça vistos de longe, cada um com a estrela da lente (`star_flare.gdshader`).
func _stars(half: float, y: float) -> void:
	const INKS := ["#3D7BFF", "#FF9A30", "#FF4B38", "#FFEBDA", "#C95EFF", "#FFB04A", "#4CC3FF", "#FF6A3C"]
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ui/fight2d/star_flare.gdshader")
	mat.render_priority = 2
	var spots: Array = []
	var places: Array[float] = [-0.82, -0.30, 0.24, 0.78]
	var force: Array[float] = [1.0, 0.72, 0.88, 0.60]
	for k in 16:
		var side := k / 4
		var a := PI * 0.5 * side
		var along := half * places[k % 4]
		var at := Vector3(sin(a) * (half + 0.9), y - 1.5 + 2.6 * (k % 3) * 0.5, cos(a) * (half + 0.9)) + Vector3(cos(a), 0, -sin(a)) * along
		spots.append([at, Color(Color(String(INKS[(k * 3 + side) % INKS.size()])), force[(k + side) % 4]), a])
	var node := view._cluster(view._hall, quad, mat, spots)
	node.extra_cull_margin = 60.0


## Cor, pulso e reação do instante.
func tick(clock: float, cue: Vector2, soft := 1.0) -> void:
	for m in mats:
		if m.shader.resource_path.ends_with("bowl_3d.gdshader"):
			m.set_shader_parameter(&"reaction", cue)
			m.set_shader_parameter(&"soft", soft)
		else:
			m.set_shader_parameter(&"pulse", Vector2(clock * 0.35, 0.15 + 0.35 * cue.y))
