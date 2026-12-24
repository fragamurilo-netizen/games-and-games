class_name FormulaBuilder
## Monoposto de corrida: célula de sobrevivência com cockpit aberto, halo, laterais com tomada de
## ar, assoalho com difusor, asas de vários elementos, braços de suspensão à mostra e pneus lisos.
## Frente = +Z, esquerda = +X. As asas ficam registradas como peças que soltam na batida.
## `extra`: {"equipe": índice em data/traffic/corrida.json}. O número vai num Label3D chamado
## "numero" (trocado por carro, sem molde novo).

const MB := preload("res://scripts/vehicles/moto_builder.gd")
const FRONT := 1.74
const REAR := -1.72
const RF := 0.355
const RR := 0.360
const WF := 0.30
const WR := 0.39
const TRACK_F := 0.84
const TRACK_R := 0.80
## bico: [z, y, meia largura, para cima, para baixo, inclinação, quadratura]
const NOSE := [[2.60, 0.265, 0.060, 0.032, 0.032, 0, 2.4], [2.52, 0.275, 0.088, 0.052, 0.050, 0, 2.6], [2.20, 0.325, 0.112, 0.072, 0.078, 0, 2.7],
	[1.80, 0.385, 0.150, 0.100, 0.125, 0, 2.8], [1.35, 0.425, 0.200, 0.135, 0.205, 0, 2.9], [0.98, 0.440, 0.250, 0.172, 0.285, 0, 3.0],
	[0.66, 0.445, 0.292, 0.200, 0.315, 0, 3.2]]

static var _teams: Array = []
static var _wheels := {}


class Look:
	var paint: Material
	var accent: Material
	var carbon: Material
	var matte: Material
	var metal: Material
	var pad: Material
	var glass: Material
	var ink := Color.WHITE


static func teams() -> Array:
	if _teams.is_empty():
		_teams = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic/corrida.json"))["equipes"]
	return _teams


static func build(p: VehicleBuilder.Parts, b: MeshBatch, color: Color, extra: Dictionary) -> void:
	var team: Dictionary = teams()[int(extra.get("equipe", 0)) % teams().size()]
	var k := Look.new()
	k.paint = Mats.painted(color, 0.25, 0.25, 0.85)
	k.accent = Mats.painted(Color(String(team["cor2"])), 0.28, 0.2, 0.8)
	k.carbon = Mats.painted(Color(0.04, 0.041, 0.044), 0.55, 0.1)
	k.matte = Mats.painted(Color(0.025, 0.025, 0.028), 0.9)
	k.metal = Mats.painted(Color(0.60, 0.61, 0.63), 0.32, 0.85)
	k.pad = Mats.painted(Color(0.07, 0.07, 0.075), 0.92)
	k.glass = Mats.painted(Color(0.55, 0.62, 0.66), 0.05, 0.9)
	k.ink = Color(String(team["letra"]))
	p.wheel_r = RR
	_tub(b, k)
	_cover(b, k)
	_pods(b, k)
	_floor(b, k)
	_halo(b, k)
	_suspension(b, k)
	_front_wing(p, k)
	_rear_wing(p, k)
	_tires(p)
	_cockpit(p, k)
	_marks(p, k, team)


# ------------------------------------------------------------------ carroceria

## Bico e célula até o painel; atrás disso a banheira aberta onde o piloto senta.
static func _tub(b: MeshBatch, k: Look) -> void:
	MB._shell(b, NOSE, k.paint, 0.0, 28, 4)
	# faixa da equipe em cima do bico
	var strip: Array = []
	for i in 6:
		for j in 6:
			if i == 5 and j > 0:
				break
			var ring := MB._shell_ring(NOSE, i, j / 6.0, 0.0, 96)
			var row := PackedVector3Array()
			for q in range(17, 32):        # em volta do topo da seção (24 = meio)
				row.append(ring[q] + Vector3(0, 0.0025, 0))
			strip.append(row)
	b.loft(strip, k.accent, false, false, Color.WHITE, [], Vector3.UP)
	# banheira: casco por fora, forro por dentro e borda acolchoada
	var outer: Array = []
	var rim: Array = []
	var inner := {1: [], -1: []}
	var bottom: Array = []
	for i in 9:
		var t := i / 8.0
		var z := lerpf(0.68, -0.42, t)
		var hw := lerpf(0.292, 0.372, smoothstep(0.0, 0.42, t))
		var y1 := lerpf(0.635, 0.700, smoothstep(0.0, 0.8, t))
		var ring := PackedVector3Array()
		for a_i in 21:
			var a := PI * a_i / 20.0
			var x := signf(cos(a)) * pow(absf(cos(a)), 2.0 / 3.4) * hw
			ring.append(Vector3(x, y1 - (y1 - 0.13) * pow(sin(a), 2.0 / 3.4), z))
		outer.append(ring)
		var w := 0.055
		if t > 0.12:
			rim.append([z, hw, y1, w])
			for s: int in [1, -1]:
				(inner[s] as Array).append(PackedVector3Array([Vector3(s * (hw - w), y1, z), Vector3(s * (hw - w - 0.012), 0.42, z), Vector3(s * (hw - w - 0.05), 0.17, z)]))
			bottom.append(PackedVector3Array([Vector3(-hw, 0.17, z), Vector3(0, 0.165, z), Vector3(hw, 0.17, z)]))
	b.loft(outer, k.paint, false)
	for s: int in [1, -1]:
		b.loft(inner[s], k.matte, false, false, Color.WHITE, [], Vector3(-s, 0.0, 0.0))
		var top: Array = []
		var pads := PackedVector3Array()
		for q: Array in rim:
			top.append(PackedVector3Array([Vector3(s * q[1], q[2], q[0]), Vector3(s * (q[1] - q[3] * 0.5), q[2] + 0.012, q[0]), Vector3(s * (q[1] - q[3]), q[2], q[0])]))
			if float(q[0]) < 0.12:
				pads.append(Vector3(s * (float(q[1]) - 0.075), float(q[2]) + 0.035, q[0]))
		b.loft(top, k.carbon, false, false, Color.WHITE, [], Vector3.UP)
		# proteção de espuma dos lados da cabeça
		var fat := PackedFloat32Array()
		for i in pads.size():
			fat.append(lerpf(0.030, 0.060, i / maxf(pads.size() - 1.0, 1.0)))
		b.tube(pads, fat, k.pad, Color.WHITE, 12)
	b.loft(bottom, k.matte, false, false, Color.WHITE, [], Vector3.UP)
	# frente da abertura: painel e defletor de ar
	b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 0.60, 0.565)), Vector3(0.44, 0.10, 0.10), 0.03, k.matte)
	b.box_at(Vector3(0, 0.38, 0.62), Vector3(0.54, 0.46, 0.012), k.matte)
	var lip: Array = []
	for i in 13:
		var a := lerpf(-1.15, 1.15, i / 12.0)
		var c := Vector3(sin(a) * 0.235, 0.638 - absf(a) * 0.006, 0.40 + cos(a) * 0.20)
		lip.append(PackedVector3Array([c, c + Vector3(0, 0.055, -0.045)]))
	b.loft(lip, k.carbon, false, false, Color.WHITE, [], Vector3(0, 0.6, 1.0))
	b.loft(lip, k.carbon, false, false, Color.WHITE, [], Vector3(0, -0.6, -1.0))
	# banco: encosto deitado atrás do piloto
	b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.52), Vector3(0, 0.46, -0.20)), Vector3(0.44, 0.60, 0.07), 0.03, k.pad)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.20), Vector3(0, 0.80, -0.395)), Vector3(0.36, 0.20, 0.08), 0.035, k.pad)


## Capô do motor com a tomada de ar acima da cabeça e a barbatana até a traseira.
static func _cover(b: MeshBatch, k: Look) -> void:
	MB._shell(b, [[-0.40, 0.42, 0.345, 0.27, 0.29, 0, 3.0], [-0.80, 0.41, 0.315, 0.25, 0.27, 0, 2.8], [-1.25, 0.38, 0.225, 0.20, 0.22, 0, 2.6],
		[-1.70, 0.35, 0.145, 0.15, 0.16, 0, 2.4], [-2.10, 0.335, 0.095, 0.10, 0.11, 0, 2.4], [-2.28, 0.33, 0.075, 0.075, 0.085, 0, 2.4]], k.paint, 0.0, 28, 4)
	MB._shell(b, [[-0.39, 0.835, 0.128, 0.215, 0.24, 0, 2.3], [-0.56, 0.830, 0.134, 0.215, 0.30, 0, 2.3], [-0.90, 0.760, 0.110, 0.215, 0.26, 0, 2.2],
		[-1.35, 0.640, 0.070, 0.190, 0.20, 0, 2.1], [-1.80, 0.530, 0.034, 0.150, 0.14, 0, 2.0], [-2.12, 0.450, 0.018, 0.100, 0.08, 0, 2.0]], k.paint, 0.0, 24, 4)
	# boca da tomada: garganta escura com borda na cor da equipe
	var ring := MB._ring(Vector3(0, 0.915, -0.383), 0.098, 0.105, 0.085, 0.0, 2.3, 24)
	var deep := MB._ring(Vector3(0, 0.900, -0.375), 0.082, 0.085, 0.070, 0.0, 2.3, 24)
	b.loft([ring, deep], k.matte, true, true)
	var lip := ring.duplicate()
	lip.append(ring[0])
	var rr := PackedFloat32Array()
	rr.resize(lip.size())
	rr.fill(0.013)
	b.tube(lip, rr, k.accent, Color.WHITE, 8)
	# barbatana, escape e caixa de câmbio
	_plate(b, 0.0, [[-0.98, 0.94], [-1.55, 0.92], [-2.02, 0.80], [-2.05, 0.50], [-1.30, 0.72]], 0.012, k.accent)
	MB._rod(b, Vector3(0, 0.43, -2.18), Vector3(0, 0.43, -2.40), 0.050, k.metal, 20)
	MB._disc(b, Vector3(0, 0.43, -2.402), Vector3.FORWARD, 0.042, k.matte, 20)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.30, -2.26)), Vector3(0.13, 0.16, 0.20), 0.03, k.carbon)
	# fendas de saída de calor em cima da tampa
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var z := -0.62 - i * 0.085
			b.box(Transform3D(Basis(Vector3.BACK, -s * 0.62) * Basis(Vector3.RIGHT, 0.35), Vector3(s * (0.235 - i * 0.012), 0.628 - i * 0.010, z)), Vector3(0.10, 0.006, 0.030), k.matte)


## Laterais com boca larga na frente e cintura fina na traseira.
static func _pods(b: MeshBatch, k: Look) -> void:
	var rows := [[0.30, 0.475, 0.225, 0.125, 0.150, 0, 3.6], [0.22, 0.465, 0.245, 0.150, 0.215, 0, 3.6], [-0.15, 0.435, 0.262, 0.170, 0.265, 0, 3.3],
		[-0.65, 0.375, 0.235, 0.165, 0.235, 0, 3.0], [-1.10, 0.305, 0.165, 0.125, 0.180, 0, 2.7], [-1.50, 0.240, 0.090, 0.080, 0.125, 0, 2.5], [-1.72, 0.215, 0.045, 0.050, 0.095, 0, 2.4]]
	var xs := [0.600, 0.602, 0.590, 0.515, 0.385, 0.265, 0.205]
	for s: float in [-1.0, 1.0]:
		var rings: Array = []
		for i in rows.size() - 1:
			for j in 4:
				rings.append(MB._shell_ring(rows, i, j / 4.0, s * lerpf(xs[i], xs[i + 1], j / 4.0), 26))
		rings.append(MB._shell_ring(rows, rows.size() - 2, 1.0, s * float(xs[-1]), 26))
		b.loft(rings, k.paint, true, true)
		var mouth := MB._ring(Vector3(s * 0.605, 0.485, 0.304), 0.200, 0.100, 0.118, 0.0, 3.8, 26)
		var deep := MB._ring(Vector3(s * 0.605, 0.485, 0.309), 0.185, 0.086, 0.104, 0.0, 3.8, 26)
		b.loft([mouth, deep], k.matte, true, true)
		mouth.append(mouth[0])
		var rr := PackedFloat32Array()
		rr.resize(mouth.size())
		rr.fill(0.012)
		b.tube(mouth, rr, k.carbon, Color.WHITE, 8)
		# defletores ao lado da boca e arco lateral
		_plate(b, s * 0.845, [[0.62, 0.10], [0.62, 0.30], [0.30, 0.40], [0.12, 0.34], [0.12, 0.10]], 0.010, k.carbon)
		MB._rod(b, Vector3(s * 0.842, 0.37, 0.28), Vector3(s * 0.60, 0.60, 0.20), 0.010, k.carbon, 8)
		# retrovisor na haste
		MB._pipe(b, [Vector3(s * 0.300, 0.640, 0.38), Vector3(s * 0.42, 0.715, 0.41), Vector3(s * 0.50, 0.735, 0.42)], 0.009, k.carbon, 8, 4)
		b.rbox(Transform3D(Basis(Vector3.UP, s * 0.10), Vector3(s * 0.565, 0.745, 0.42)), Vector3(0.165, 0.062, 0.055), 0.020, k.accent)
		b.rbox(Transform3D(Basis(Vector3.UP, s * 0.10), Vector3(s * 0.563, 0.745, 0.390)), Vector3(0.145, 0.046, 0.008), 0.003, k.glass)


static func _floor(b: MeshBatch, k: Look) -> void:
	var half := [[0.0, 1.02], [0.26, 1.00], [0.42, 0.72], [0.80, 0.52], [0.84, -0.20], [0.82, -1.05], [0.56, -1.36], [0.52, -1.62], [0.0, -1.62]]
	var poly := PackedVector2Array()
	for q: Array in half:
		poly.append(Vector2(q[0], q[1]))
	for i in range(half.size() - 2, 0, -1):
		poly.append(Vector2(-float(half[i][0]), half[i][1]))
	# x do desenho -> X, y do desenho -> Z
	var xf := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(0, 0.075, 0))
	b.extrude(xf, poly, 0.022, k.carbon)
	b.box_at(Vector3(0, 0.050, -0.30), Vector3(0.30, 0.020, 2.5), Mats.painted(Color(0.33, 0.25, 0.17), 0.7))
	for s: float in [-1.0, 1.0]:
		_plate(b, s * 0.835, [[0.40, 0.065], [0.36, 0.120], [-0.95, 0.120], [-1.02, 0.065]], 0.008, k.carbon)
	# difusor subindo atrás do eixo, com aletas
	var y0 := 0.070
	var y1 := 0.265
	var zb := -2.20
	for up: float in [1.0, -1.0]:
		b.quad(Vector3(-0.52, y0 + up * 0.006, -1.60), Vector3(0.52, y0 + up * 0.006, -1.60), Vector3(0.52, y1 + up * 0.006, zb), Vector3(-0.52, y1 + up * 0.006, zb), Vector3(0, up, 0.3 * up), k.carbon)
	for x: float in [-0.52, -0.30, -0.12, 0.12, 0.30, 0.52]:
		_plate(b, x, [[-1.60, y0], [zb, y1], [zb, 0.085 if absf(x) > 0.4 else 0.13], [-1.62, 0.055]], 0.008, k.carbon)


## Arco de proteção da cabeça: um tubo que contorna a abertura e o pilar do meio.
static func _halo(b: MeshBatch, k: Look) -> void:
	var pts := [Vector3(0.300, 0.715, -0.43), Vector3(0.300, 0.862, -0.28), Vector3(0.292, 0.965, 0.00), Vector3(0.225, 1.022, 0.30), Vector3(0.105, 1.036, 0.455), Vector3(0, 1.038, 0.485)]
	for i in range(pts.size() - 2, -1, -1):
		pts.append(Vector3(-pts[i].x, pts[i].y, pts[i].z))
	MB._pipe(b, pts, 0.026, k.carbon, 12, 5)
	var pillar := PackedVector3Array([Vector3(0, 1.030, 0.480), Vector3(0, 0.84, 0.600), Vector3(0, 0.635, 0.720)])
	b.tube(pillar, PackedFloat32Array([0.022, 0.019, 0.027]), k.carbon, Color.WHITE, 12)
	# carenagem fina por cima do arco, na cor da equipe
	var top: Array = []
	for q: Vector3 in MB._curve(pts.slice(2, 9), 5):
		var out := Vector3(q.x, 0, q.z - 0.05).normalized()
		top.append(PackedVector3Array([q - out * 0.020 + Vector3(0, 0.022, 0), q + Vector3(0, 0.031, 0), q + out * 0.030 + Vector3(0, 0.012, 0)]))
	b.loft(top, k.accent, false, false, Color.WHITE, [], Vector3.UP)


static func _suspension(b: MeshBatch, k: Look) -> void:
	for s: float in [-1.0, 1.0]:
		var xf := s * (TRACK_F - WF * 0.5 - 0.02)
		var hub := Vector3(xf, RF, FRONT)
		for q: Array in [[Vector3(s * 0.13, 0.285, FRONT + 0.30), Vector3(xf, RF - 0.115, FRONT), 0.013], [Vector3(s * 0.17, 0.275, FRONT - 0.34), Vector3(xf, RF - 0.115, FRONT), 0.013],
				[Vector3(s * 0.13, 0.450, FRONT + 0.24), Vector3(xf, RF + 0.110, FRONT - 0.02), 0.011], [Vector3(s * 0.18, 0.490, FRONT - 0.36), Vector3(xf, RF + 0.110, FRONT - 0.02), 0.011],
				[Vector3(s * 0.155, 0.485, FRONT - 0.04), Vector3(xf, RF - 0.090, FRONT), 0.012], [Vector3(s * 0.145, 0.400, FRONT + 0.14), Vector3(xf, RF + 0.02, FRONT + 0.12), 0.009]]:
			_arm(b, q[0], q[1], q[2], k.carbon)
		MB._lathe(b, [Vector2(s * 0.045, 0.0), Vector2(s * 0.045, 0.150), Vector2(-s * 0.045, 0.130), Vector2(-s * 0.045, 0.0)] if s > 0 else [Vector2(0.045, 0.0), Vector2(0.045, 0.130), Vector2(-0.045, 0.150), Vector2(-0.045, 0.0)], hub, k.carbon, 20)
		b.rbox(Transform3D(Basis.IDENTITY, hub + Vector3(-s * 0.03, 0.0, 0.135)), Vector3(0.075, 0.20, 0.10), 0.02, k.carbon)
		var xr := s * (TRACK_R - WR * 0.5 - 0.02)
		var hub2 := Vector3(xr, RR, REAR)
		for q: Array in [[Vector3(s * 0.12, 0.225, REAR + 0.42), Vector3(xr, RR - 0.120, REAR), 0.014], [Vector3(s * 0.08, 0.225, REAR - 0.34), Vector3(xr, RR - 0.120, REAR), 0.014],
				[Vector3(s * 0.14, 0.440, REAR + 0.38), Vector3(xr, RR + 0.120, REAR), 0.012], [Vector3(s * 0.08, 0.420, REAR - 0.32), Vector3(xr, RR + 0.120, REAR), 0.012],
				[Vector3(s * 0.12, 0.460, REAR + 0.10), Vector3(xr, RR - 0.08, REAR + 0.02), 0.012]]:
			_arm(b, q[0], q[1], q[2], k.carbon)
		MB._rod(b, Vector3(s * 0.08, 0.335, REAR), hub2, 0.022, k.metal, 12)
		MB._lathe(b, [Vector2(0.05, 0.0), Vector2(0.05, 0.155), Vector2(-0.05, 0.155), Vector2(-0.05, 0.0)], hub2, k.carbon, 20)
		b.rbox(Transform3D(Basis.IDENTITY, hub2 + Vector3(-s * 0.03, 0.02, 0.15)), Vector3(0.085, 0.24, 0.10), 0.02, k.carbon)


## Braço achatado como lâmina, para o ar passar.
static func _arm(b: MeshBatch, a: Vector3, c: Vector3, r: float, mat: Material) -> void:
	var rings: Array = []
	for t: float in [0.0, 1.0]:
		var at := a.lerp(c, t)
		var o := PackedVector3Array()
		for i in 10:
			var an := TAU * i / 10.0
			o.append(at + Vector3(0, sin(an) * r * 0.62, cos(an) * r * 2.0))
		rings.append(o)
	b.loft(rings, mat, true, true)


# ------------------------------------------------------------------ asas

## Aerofólio ao longo de X. Estações [x, z do bordo de ataque, y, corda, ângulo em graus].
static func _wing(b: MeshBatch, st: Array, mat: Material, thick := 0.09) -> void:
	var faces := {1.0: [], -1.0: []}
	for q: Array in st:
		var ang := deg_to_rad(float(q[4]))
		for side: float in faces:
			var o := PackedVector3Array()
			for i in 10:
				var u := 0.5 - 0.5 * cos(PI * i / 9.0)       # 0 na frente, 1 no bordo de fuga
				var h := side * thick * 0.5 * pow(sin(PI * i / 9.0), 0.8) * (1.0 - u * 0.72) - 0.10 * sin(PI * u) * (1.0 - u * 0.3)
				var z := -u * float(q[3])
				var y := h * float(q[3])
				o.append(Vector3(q[0], float(q[2]) + y * cos(ang) - z * sin(ang), float(q[1]) + z * cos(ang) + y * sin(ang)))
			(faces[side] as Array).append(o)
	# a curvatura é maior que a espessura: cada face diz para onde aponta, sem depender do centro
	for side: float in faces:
		b.loft(faces[side], mat, false, false, Color.WHITE, [], Vector3(0, side, 0))
	for e: int in [0, st.size() - 1]:
		var up: PackedVector3Array = faces[1.0][e]
		var lo: PackedVector3Array = faces[-1.0][e]
		for i in 9:
			b.quad(up[i], up[i + 1], lo[i + 1], lo[i], Vector3(signf(float(st[e][0]) - float(st[st.size() / 2][0])), 0, 0), mat)


## Chapa de pé no plano ZY, com pontos [z, y].
static func _plate(b: MeshBatch, x: float, pts: Array, thick: float, mat: Material) -> void:
	var poly := PackedVector2Array()
	for q: Array in pts:
		poly.append(Vector2(q[0], q[1]))
	b.extrude(Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x, 0, 0)), poly, thick, mat)


static func _piece(p: VehicleBuilder.Parts, region: String, nm: String, b: MeshBatch) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = b.commit(null, true)
	p.root.add_child(mi)
	VehicleBuilder._loose_add(p, region, mi)
	return mi


static func _front_wing(p: VehicleBuilder.Parts, k: Look) -> void:
	var b := MeshBatch.new()
	for e: Array in [[2.72, 0.118, 0.27, 3.0, k.carbon], [2.50, 0.150, 0.20, 13.0, k.paint], [2.345, 0.205, 0.17, 22.0, k.paint], [2.215, 0.275, 0.14, 30.0, k.accent]]:
		var st: Array = []
		for x: float in [-0.965, -0.80, -0.55, -0.30, -0.12, 0.12, 0.30, 0.55, 0.80, 0.965]:
			var o := absf(x)
			var sweep := smoothstep(0.15, 1.0, o) * 0.24
			var mid := 1.0 - smoothstep(0.10, 0.45, o)
			# no meio só passa o plano principal, por baixo do bico
			if e[4] != k.carbon and o < 0.2:
				continue
			st.append([x, float(e[0]) - sweep, float(e[1]) + mid * 0.025 - smoothstep(0.6, 0.97, o) * 0.018 * (float(e[3]) / 12.0), float(e[2]), float(e[3])])
		if e[4] == k.carbon:
			_wing(b, st, e[4])
		else:
			_wing(b, st.filter(func(q: Array) -> bool: return q[0] < 0.0), e[4])
			_wing(b, st.filter(func(q: Array) -> bool: return q[0] > 0.0), e[4])
	for s: float in [-1.0, 1.0]:
		_plate(b, s * 0.972, [[2.56, 0.065], [2.53, 0.150], [2.30, 0.285], [2.05, 0.315], [1.99, 0.240], [1.98, 0.065]], 0.012, k.accent)
		b.box_at(Vector3(s * 0.945, 0.068, 2.26), Vector3(0.10, 0.010, 0.56), k.carbon)
		_plate(b, s * 0.065, [[2.66, 0.120], [2.60, 0.265], [2.42, 0.265], [2.44, 0.120]], 0.014, k.carbon)      # suporte do bico
		_plate(b, s * 0.205, [[2.50, 0.120], [2.36, 0.250], [2.10, 0.340], [2.08, 0.300], [2.22, 0.160]], 0.008, k.carbon)
	_piece(p, "frente", "asa_dianteira", b)


static func _rear_wing(p: VehicleBuilder.Parts, k: Look) -> void:
	var b := MeshBatch.new()
	var span := [-0.50, -0.25, 0.0, 0.25, 0.50]
	_wing(b, span.map(func(x: float) -> Array: return [x, -2.20, 0.800 + (1.0 - absf(x) * 2.0) * -0.018, 0.27, 9.0]), k.carbon, 0.11)
	_wing(b, span.map(func(x: float) -> Array: return [x, -2.445, 0.880, 0.17, 34.0]), k.paint, 0.10)
	_wing(b, span.map(func(x: float) -> Array: return [x, -2.18, 0.420, 0.18, 14.0]), k.carbon, 0.11)
	for s: float in [-1.0, 1.0]:
		_plate(b, s * 0.508, [[-2.10, 0.800], [-2.13, 0.930], [-2.26, 1.000], [-2.60, 1.000], [-2.64, 0.860], [-2.58, 0.560], [-2.44, 0.300], [-2.24, 0.280], [-2.18, 0.460]], 0.014, k.accent)
		for i in 3:
			b.box_at(Vector3(s * 0.517, 0.90 - i * 0.028, -2.24), Vector3(0.003, 0.010, 0.16), k.matte)
	# haste em pescoço de cisne
	MB._pipe(b, [Vector3(0, 0.36, -2.16), Vector3(0, 0.60, -2.12), Vector3(0, 0.845, -2.17), Vector3(0, 0.845, -2.30)], 0.016, k.carbon, 10, 6)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.325, -2.375)), Vector3(0.085, 0.115, 0.030), 0.010, k.matte)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.325, -2.391)), Vector3(0.065, 0.095, 0.010), 0.004, p.brake_mat)
	for s: float in [-1.0, 1.0]:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * 0.508, 0.72, -2.622)), Vector3(0.012, 0.17, 0.012), 0.003, p.brake_mat)
	_piece(p, "tras", "asa_traseira", b)


# ------------------------------------------------------------------ pneus

static func _tires(p: VehicleBuilder.Parts) -> void:
	for z: float in [FRONT, REAR]:
		for s: float in [1.0, -1.0]:
			var front := z > 0.0
			var w := _tire(RF if front else RR, WF if front else WR)
			if s < 0.0:
				w.rotation.y = PI
			var holder := Node3D.new()
			holder.position = Vector3(s * (TRACK_F if front else TRACK_R), RF if front else RR, z)
			holder.add_child(w)
			p.root.add_child(holder)
			p.wheels.append(w)
			if front:
				p.front_wheels.append(holder)


## Pneu liso com faixa do composto, aro de dezoito polegadas e calota de carbono. Fora = +X.
static func _tire(r: float, w: float) -> Node3D:
	var key := "%.3f|%.3f" % [r, w]
	if not _wheels.has(key):
		var b := MeshBatch.new()
		var tread := Mats.painted(Color(0.045, 0.045, 0.047), 0.72)
		var wall := Mats.painted(Color(0.065, 0.065, 0.068), 0.85)
		var rim := Mats.painted(Color(0.10, 0.10, 0.11), 0.30, 0.7)
		var alu := Mats.painted(Color(0.55, 0.56, 0.58), 0.3, 0.85)
		var dark := Mats.painted(Color(0.02, 0.02, 0.022), 0.9)
		var band := Mats.painted(Color(0.92, 0.74, 0.10), 0.6)
		var hw := w * 0.5
		var rr := r * 0.665
		MB._lathe(b, [Vector2(hw - 0.004, rr), Vector2(hw + 0.004, rr * 1.10), Vector2(hw + 0.002, r * 0.90), Vector2(hw - 0.012, r * 0.965), Vector2(hw - 0.040, r * 0.996)], Vector3.ZERO, wall, 40)
		MB._lathe(b, [Vector2(hw - 0.040, r * 0.996), Vector2(hw * 0.4, r), Vector2(-hw * 0.4, r), Vector2(-hw + 0.040, r * 0.996)], Vector3.ZERO, tread, 40)
		MB._lathe(b, [Vector2(-hw + 0.040, r * 0.996), Vector2(-hw + 0.012, r * 0.965), Vector2(-hw, r * 0.90), Vector2(-hw, rr)], Vector3.ZERO, wall, 40)
		MB._annulus(b, Vector3(-hw + 0.03, 0, 0), 0.0, rr * 1.02, -1.0, dark, 28)
		# faixa colorada do composto, interrompida em dois trechos
		for i in 40:
			if i % 20 >= 15:
				continue
			var a0 := TAU * i / 40.0
			var a1 := TAU * (i + 1) / 40.0
			var d0 := Vector3(0, cos(a0), sin(a0))
			var d1 := Vector3(0, cos(a1), sin(a1))
			var x := Vector3(hw + 0.0055, 0, 0)
			b.quad(x + d0 * r * 0.820, x + d1 * r * 0.820, x + d1 * r * 0.868, x + d0 * r * 0.868, Vector3.RIGHT, band)
		# aro, calota côncava com rasgos e porca central
		MB._lathe(b, [Vector2(hw - 0.050, 0.055), Vector2(hw - 0.052, rr * 0.45), Vector2(hw - 0.036, rr * 0.88), Vector2(hw - 0.006, rr * 0.985), Vector2(hw - 0.003, rr * 1.01)], Vector3.ZERO, rim, 40)
		for i in 10:
			var turn := Basis(Vector3.RIGHT, TAU * i / 10.0)
			b.box(Transform3D(turn * Basis(Vector3.BACK, -0.10), turn * Vector3(hw - 0.042, rr * 0.62, 0)), Vector3(0.010, rr * 0.50, 0.020), alu)
			b.box(Transform3D(turn.rotated(Vector3.RIGHT, 0.31), turn.rotated(Vector3.RIGHT, 0.31) * Vector3(hw - 0.043, rr * 0.66, 0)), Vector3(0.008, rr * 0.34, 0.034), dark)
		MB._lathe(b, [Vector2(hw - 0.022, 0.0), Vector2(hw - 0.022, 0.030), Vector2(hw - 0.030, 0.046), Vector2(hw - 0.055, 0.050)], Vector3.ZERO, Mats.painted(Color(0.75, 0.12, 0.10), 0.35, 0.6), 18)
		var tire: ArrayMesh = b.commit(null, true)
		# de longe: mesmo diâmetro, sem os rasgos da calota nem a faixa do composto
		var far := MeshBatch.new()
		MB._lathe(far, [Vector2(hw + 0.002, rr), Vector2(hw - 0.040, r), Vector2(-hw + 0.040, r), Vector2(-hw, rr)], Vector3.ZERO, tread, 16)
		MB._annulus(far, Vector3(-hw + 0.03, 0, 0), 0.0, rr * 1.02, -1.0, dark, 12)
		MB._lathe(far, [Vector2(hw - 0.050, 0.0), Vector2(hw - 0.036, rr * 0.88), Vector2(hw - 0.003, rr * 1.01)], Vector3.ZERO, rim, 12)
		tire.set_meta(VehicleFold.WHEEL_LOD, far.commit(null, true))
		_wheels[key] = tire
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _wheels[key]
	n.add_child(mi)
	return n


# ------------------------------------------------------------------ piloto e pintura

static func _cockpit(p: VehicleBuilder.Parts, k: Look) -> void:
	var seat := Vector3(0, 0.09, 0.27)
	VehicleBuilder._seat(p, seat, 0.11, "dirigir", "motorista")
	var d: Dictionary = p.seats[0]
	d["ceiling"] = 1.04
	d["foot_z"] = 0.80
	d["recline_min"] = 33.0
	d["recline_max"] = 48.0        # piloto corre deitado; o mais alto deita mais
	var wc := Vector3(0, 0.672, 0.465)
	d["wheel_center"] = wc - seat
	d["wheel_r"] = 0.125
	d["capacete"] = true
	p.seat_driver = seat + Vector3(0, 0.11, 0)
	p.exit_left = Vector3(1.35, 0, 0.1)
	p.eye = Vector3(0, 0.940, 0.07)
	p.cabin = Vector2(-0.40, 0.56)
	var hold := Node3D.new()
	hold.name = "volante"
	hold.transform = CabinBuilder._facing(wc, 0.30)
	var spin := Node3D.new()
	spin.name = "giro"
	hold.add_child(spin)
	var b := MeshBatch.new()
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.004, 0)), Vector3(0.20, 0.118, 0.022), 0.010, k.carbon)
	for s: float in [-1.0, 1.0]:
		MB._pipe(b, [Vector3(s * 0.095, 0.066, -0.002), Vector3(s * 0.128, 0.046, 0.002), Vector3(s * 0.134, 0.0, 0.004), Vector3(s * 0.124, -0.048, 0.002), Vector3(s * 0.092, -0.066, -0.002)], 0.0155, k.pad, 10, 4)
		for i in 3:
			b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 0.082, 0.040 - i * 0.034, 0.014)), 0.0075, 0.0065, 0.010, Mats.painted([Color(0.80, 0.13, 0.10), Color(0.14, 0.55, 0.26), Color(0.92, 0.75, 0.12)][i], 0.4), Color.WHITE, 10)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(s * 0.075, 0.018, -0.030)), Vector3(0.075, 0.030, 0.006), 0.002, k.metal)      # borboleta do câmbio
	for i in 3:
		b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3((i - 1) * 0.040, -0.040, 0.014)), 0.0125, 0.0105, 0.012, k.metal, Color.WHITE, 14)
	b.box_at(Vector3(0, 0.014, 0.0125), Vector3(0.108, 0.060, 0.003), Mats.emissive(Color(0.05, 0.17, 0.24), 0.9))
	b.box_at(Vector3(0, 0.022, 0.0145), Vector3(0.020, 0.030, 0.001), Mats.emissive(Color(0.95, 0.95, 0.9), 1.2))
	for i in 11:
		var c: Color = Color(0.1, 0.9, 0.25) if i < 4 else (Color(0.95, 0.12, 0.08) if i < 8 else Color(0.2, 0.35, 1.0))
		b.box_at(Vector3((i - 5) * 0.0108, 0.053, 0.0125), Vector3(0.007, 0.006, 0.003), Mats.emissive(c, 1.2))
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit(null, true)
	mi.visibility_range_end = CabinBuilder.NEAR
	spin.add_child(mi)
	hold.set_meta(&"cabine", true)
	p.root.add_child(hold)
	p.steering = spin


static func _text(p: VehicleBuilder.Parts, nm: String, text: String, px: float, col: Color, xf: Transform3D) -> Label3D:
	var t := Label3D.new()
	t.name = nm
	t.text = text
	t.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	t.font_size = 96
	t.outline_size = 0
	t.pixel_size = px
	t.modulate = col
	t.double_sided = false
	t.transform = xf
	p.root.add_child(t)
	return t


## Patrocínio da equipe e número do piloto.
static func _marks(p: VehicleBuilder.Parts, k: Look, team: Dictionary) -> void:
	var brand := String(team["marca"]).to_upper()
	for s: float in [-1.0, 1.0]:
		_text(p, "marca_%d" % int(s), brand, 0.0017, k.ink, Transform3D(Basis(Vector3.UP, s * (PI * 0.5 + 0.10)) * Basis(Vector3.RIGHT, -0.10), Vector3(s * 0.868, 0.44, -0.14)))
		_text(p, "numero_%d" % int(s), "0", 0.0021, k.ink, Transform3D(Basis(Vector3.UP, s * (PI * 0.5 + 0.12)) * Basis(Vector3.RIGHT, -0.05), Vector3(s * 0.148, 0.855, -0.66)))
	_text(p, "numero", "0", 0.0022, Color(0.05, 0.05, 0.06) if Color(String(team["cor2"])).get_luminance() > 0.35 else Color.WHITE, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.165), Vector3(0, 0.574, 1.34)))
	_text(p, "marca_asa", brand, 0.0013, k.ink, Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.62), Vector3(0, 0.915, -2.560)))


static func set_number(root: Node3D, n: int) -> void:
	for c in root.find_children("numero*", "Label3D", true, false):
		(c as Label3D).text = str(n)
