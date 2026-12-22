class_name Dealership
extends Node3D
## Uma concessionária de verdade num lote de avenida: salão de vidro com carros, mesas e recepção,
## pátio com a fileira de frente para a rua, cobertura de entrega, totem e saída com guia
## rebaixada. Origem no meio do lote, na altura do piso; +Z = avenida. `build_shell` monta o
## prédio; os carros, o vendedor e os visitantes entram quando o jogador chega perto (Dealerships).

const UI := preload("res://scripts/ui/aurora.gd")

const HALF := Vector2(15.0, 12.0)
const ROOM := Rect2(-13.0, -11.4, 20.5, 10.8)     ## salão em planta (x, z)
const CEIL := 4.4
const DOOR := Vector2(-0.4, 2.8)                  ## vão da porta em x, no vidro da frente
const GATE := Vector2(8.9, 14.7)                  ## saída dos carros, em x
const PICKUP: Array[Vector2] = [Vector2(11.7, -5.6), Vector2(11.7, 1.4)]
const INSIDE := [[-10.9, -4.1, 0.45], [-7.1, -4.1, 0.45], [-3.3, -4.1, 0.45], [5.0, -4.3, -0.45]]
const ROW_X := -13.3
const ROW_STEP := 2.95
const ROW_Z := 8.5
const ROW_FRONT := 11.2                            ## até onde vai o para-choque da frente
const SELLER := Vector3(1.2, 0.0, -7.2)
const VISITORS := [Vector3(-5.1, 0.0, -2.2), Vector3(-0.4, 0.0, 5.6)]

var lot: Dictionary
var store: Dictionary
var shown: Dictionary = {}       ## índice da vaga -> Vehicle
var staff: Array = []            ## Person atendendo ou visitando
var _panels: Array = []          ## folhas da porta de correr
var _door_body: StaticBody3D
var _open := 0.0
var _lamps: Array = []
var _closed: Label3D


static func frame(l: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(l["rot"])), Vector3(l["x"], l["y"], l["z"]))


## Pontos da saída no meio-fio, para poste e árvore não nascerem na frente.
static func gate_points(l: Dictionary) -> Array:
	var b := Basis(Vector3.UP, float(l["rot"]))
	var c := Vector3(l["x"], 0, l["z"])
	var out: Array = []
	for x: float in [GATE.x, (GATE.x + GATE.y) * 0.5, GATE.y]:
		out.append(c + b * Vector3(x, 0, HALF.y + 3.0))
	return out


## Vagas de exposição: [Transform3D no espaço da loja, modelo].
func slots() -> Array:
	var out: Array = []
	var win: Array = store["vitrine"]
	for i in mini(INSIDE.size(), win.size()):
		var q: Array = INSIDE[i]
		out.append([Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], 0.02, q[1])), String(win[i])])
	var yard: Array = store["patio"]
	for i in yard.size():
		# caminhão é mais comprido que a vaga: a frente alinha com os outros e a traseira recua
		var spec: Dictionary = DB.vehicles.get(yard[i], {})
		var z := minf(ROW_Z, ROW_FRONT - float(spec.get("comp", 4.3)) * 0.5)
		out.append([Transform3D(Basis.IDENTITY, Vector3(ROW_X + i * ROW_STEP, 0.02, z)), String(yard[i])])
	return out


func build_shell(l: Dictionary) -> void:
	lot = l
	store = CarCatalog.store(l["loja"])
	name = "Concessionaria_" + String(l["loja"])
	transform = frame(l)
	var tone := Color(String(store["cor"]))
	var b := MeshBatch.new()
	var g := MeshBatch.new()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_yard(b, body, tone)
	_room(b, g, body, tone)
	_desks(b, body, tone)
	_canopy(b, body, tone)
	_signs(b, body, tone)
	for pair: Array in [[b, "predio"], [g, "vidros"]]:
		var mi := MeshInstance3D.new()
		mi.name = pair[1]
		mi.mesh = (pair[0] as MeshBatch).commit()
		add_child(mi)
	_door(tone)
	_lights()


static func _solid(body: StaticBody3D, at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = Transform3D(basis, at)
	body.add_child(cs)


# ------------------------------------------------------------------ pátio

func _yard(b: MeshBatch, body: StaticBody3D, tone: Color) -> void:
	var paving := Mats.surface("intertravado_cinza")
	var concrete := Mats.surface("cimento_liso")
	var white := Mats.painted(Color(0.9, 0.9, 0.88), 0.6)
	var z1 := HALF.y + 1.4
	# piso (o terreno embaixo já é plano nesta cota) e a borda que desce até a calçada
	b.box_at(Vector3(0, -0.58, (z1 - HALF.y) * 0.5), Vector3(HALF.x * 2.0, 1.2, HALF.y + z1), concrete)
	b.quad(Vector3(-HALF.x + 0.15, 0.024, -HALF.y + 0.15), Vector3(HALF.x - 0.15, 0.024, -HALF.y + 0.15), Vector3(HALF.x - 0.15, 0.024, z1 - 0.15), Vector3(-HALF.x + 0.15, 0.024, z1 - 0.15), Vector3.UP, paving)
	_solid(body, Vector3(0, -0.58, (z1 - HALF.y) * 0.5), Vector3(HALF.x * 2.0, 1.2, HALF.y + z1))
	# guia rebaixada: rampa do pátio à calçada e da calçada ao asfalto
	var road := float(lot["y_rua"]) - float(lot["y"])
	var walk := road + 0.17
	var line: Array = [Vector2(z1 - 0.05, 0.022), Vector2(z1 + 0.9, walk), Vector2(HALF.y + 4.3, walk), Vector2(HALF.y + 5.3, road + 0.02)]
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var c: Vector2 = line[i + 1]
		b.quad(Vector3(GATE.x, a.y, a.x), Vector3(GATE.y, a.y, a.x), Vector3(GATE.y, c.y, c.x), Vector3(GATE.x, c.y, c.x), Vector3.UP, concrete)
		for x: float in [GATE.x, GATE.y]:
			b.quad(Vector3(x, a.y, a.x), Vector3(x, c.y, c.x), Vector3(x, c.y - 0.6, c.x), Vector3(x, a.y - 0.6, a.x), Vector3(signf(x - 11.8), 0, 0), concrete)
		var dir := Vector3(0, c.y - a.y, c.x - a.x)
		var basis := Basis(Vector3.RIGHT, -atan2(dir.y, dir.z))
		_solid(body, Vector3((GATE.x + GATE.y) * 0.5, (a.y + c.y) * 0.5, (a.x + c.x) * 0.5) - basis.y * 0.1, Vector3(GATE.y - GATE.x, 0.2, dir.length()), basis)
	# faixas das vagas
	for i in 9:
		var x := ROW_X - ROW_STEP * 0.5 + i * ROW_STEP
		b.box_at(Vector3(x, 0.026, ROW_Z - 0.1), Vector3(0.09, 0.006, 5.2), white)
	# canteiro baixo na frente, com a guarda de aço que protege os carros
	var steel := Mats.painted(Color(0.62, 0.63, 0.65), 0.35, 0.8)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3((GATE.x - HALF.x) * 0.5 - 0.2, 0.12, z1 - 0.32)), Vector3(GATE.x + HALF.x - 0.6, 0.26, 0.5), 0.04, concrete)
	b.box_at(Vector3((GATE.x - HALF.x) * 0.5 - 0.2, 0.245, z1 - 0.32), Vector3(GATE.x + HALF.x - 0.75, 0.03, 0.36), Mats.surface("grama"))
	_solid(body, Vector3((GATE.x - HALF.x) * 0.5 - 0.2, 0.15, z1 - 0.32), Vector3(GATE.x + HALF.x - 0.6, 0.3, 0.5))
	# muretas laterais
	for x: float in [-HALF.x + 0.09, HALF.x - 0.09]:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(x, 0.4, 0.4)), Vector3(0.18, 0.82, HALF.y * 2.0 - 1.0), 0.02, Mats.surface("reboco_branco"))
		b.box_at(Vector3(x, 0.83, 0.4), Vector3(0.22, 0.05, HALF.y * 2.0 - 0.96), Mats.painted(tone, 0.5))
		_solid(body, Vector3(x, 0.4, 0.4), Vector3(0.2, 0.85, HALF.y * 2.0 - 1.0))
	if store["id"] == "seminovos":
		_bunting(b, tone)
	for x: float in [-12.0, -4.0, 4.0]:
		b.cyl(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z1 - 0.32)), 0.05, 0.05, 0.75, steel, Color.WHITE, 10)


## Bandeirinhas de loja de usados, do salão até os mastros da frente.
func _bunting(b: MeshBatch, tone: Color) -> void:
	var steel := Mats.painted(Color(0.62, 0.63, 0.65), 0.35, 0.8)
	var cloth: Array = [Mats.painted(tone, 0.8), Mats.painted(Color(0.95, 0.78, 0.15), 0.8), Mats.painted(Color(0.93, 0.93, 0.9), 0.8)]
	for x: float in [-13.6, -6.0, 1.6, 8.2]:
		var a := Vector3(x * 0.86 - 0.8, CEIL + 0.9, ROOM.end.y)
		var c := Vector3(x, 4.6, HALF.y + 1.0)
		b.cyl(Transform3D(Basis.IDENTITY, Vector3(c.x, 0, c.z)), 0.045, 0.035, 4.65, steel, Color.WHITE, 8)
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		for k in 23:
			var f := k / 22.0
			var p := a.lerp(c, f) - Vector3(0, sin(PI * f) * 0.7, 0)
			pts.append(p)
			rad.append(0.006)
			if k > 0 and k < 22:
				var m: Material = cloth[k % 3]
				for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT]:
					b.tri(p + Vector3(0, 0, -0.13), p + Vector3(0, 0, 0.13), p + Vector3(0.03, -0.32, 0), n, m)
		b.tube(pts, rad, steel, Color.WHITE, 4)


# ------------------------------------------------------------------ salão

func _room(b: MeshBatch, g: MeshBatch, body: StaticBody3D, tone: Color) -> void:
	var x0 := ROOM.position.x
	var x1 := ROOM.end.x
	var z0 := ROOM.position.y
	var z1 := ROOM.end.y
	var xm := (x0 + x1) * 0.5
	var zm := (z0 + z1) * 0.5
	var wall := Mats.surface("reboco_branco")
	var inner := Mats.surface("tinta_off_white")
	var alum := Mats.painted(Color(0.16, 0.17, 0.18), 0.4, 0.6)
	var glass := Mats.glass(Color(0.62, 0.74, 0.78), 0.20)
	# piso polido um dedo acima do pátio
	b.quad(Vector3(x0, 0.032, z0), Vector3(x1, 0.032, z0), Vector3(x1, 0.032, z1), Vector3(x0, 0.032, z1), Vector3.UP, Mats.surface("porcelanato_grande"))
	# paredes: fundo e esquerda fechadas, direita meio a meio
	var walls: Array = [[Vector3(xm, 0, z0), Vector3(x1 - x0 + 0.24, 0, 0.24)], [Vector3(x0, 0, zm), Vector3(0.24, 0, z1 - z0)], [Vector3(x1, 0, z0 + 2.2), Vector3(0.24, 0, 4.4)]]
	for w: Array in walls:
		var at: Vector3 = w[0] + Vector3(0, CEIL * 0.5, 0)
		var sz: Vector3 = w[1] + Vector3(0, CEIL, 0)
		b.box_at(at, sz, wall)
		_solid(body, at, sz)
	b.quad(Vector3(x0 + 0.125, 0.03, z0 + 0.125), Vector3(x1 - 0.125, 0.03, z0 + 0.125), Vector3(x1 - 0.125, CEIL, z0 + 0.125), Vector3(x0 + 0.125, CEIL, z0 + 0.125), Vector3(0, 0, 1), inner)
	b.quad(Vector3(x0 + 0.125, 0.03, z0), Vector3(x0 + 0.125, 0.03, z1), Vector3(x0 + 0.125, CEIL, z1), Vector3(x0 + 0.125, CEIL, z0), Vector3(1, 0, 0), inner)
	# painel da marca no fundo, com ripas
	b.box_at(Vector3(-2.7, 1.9, z0 + 0.16), Vector3(8.6, 3.2, 0.06), Mats.painted(tone, 0.55))
	for k in 18:
		b.box_at(Vector3(2.0 + k * 0.28, 1.9, z0 + 0.165), Vector3(0.12, 3.2, 0.07), Mats.surface("madeira_clara"))
	# laje, forro e platibanda na cor da loja, com beiral na frente
	b.box_at(Vector3(xm, CEIL + 0.14, zm + 0.5), Vector3(x1 - x0 + 0.5, 0.28, z1 - z0 + 1.3), Mats.surface("cimento_liso"))
	b.quad(Vector3(x0, CEIL - 0.004, z0), Vector3(x1, CEIL - 0.004, z0), Vector3(x1, CEIL - 0.004, z1 + 1.1), Vector3(x0, CEIL - 0.004, z1 + 1.1), Vector3.DOWN, inner)
	_solid(body, Vector3(xm, CEIL + 0.14, zm + 0.5), Vector3(x1 - x0 + 0.5, 0.28, z1 - z0 + 1.3))
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(xm, CEIL + 0.62, z1 + 1.12)), Vector3(x1 - x0 + 0.62, 1.25, 0.18), 0.03, Mats.painted(tone, 0.4, 0.1, 0.4))
	b.box_at(Vector3(xm, CEIL + 0.02, z1 + 1.215), Vector3(x1 - x0 + 0.62, 0.05, 0.012), Mats.emissive(Color(0.95, 0.97, 1.0), 1.4))
	for x: float in [x0 - 0.22, x1 + 0.22]:
		b.box_at(Vector3(x, CEIL + 0.62, zm + 0.5), Vector3(0.14, 1.25, z1 - z0 + 1.2), Mats.painted(tone, 0.4, 0.1, 0.4))
	b.box_at(Vector3(xm, CEIL + 0.62, z0 - 0.08), Vector3(x1 - x0 + 0.5, 1.25, 0.14), wall)
	for q: Array in [[-9.0, -8.5], [2.5, -7.0]]:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(q[0], CEIL + 0.62, q[1])), Vector3(1.5, 0.75, 0.9), 0.04, Mats.painted(Color(0.78, 0.79, 0.78), 0.5, 0.3))     # ar-condicionado
	# vidro da frente (menos a porta) e da direita, com montantes
	var spans: Array = [[x0, DOOR.x], [DOOR.y, x1]]
	for s: Array in spans:
		var w: float = s[1] - s[0]
		var at := Vector3((s[0] + s[1]) * 0.5, CEIL * 0.5, z1)
		g.box_at(at, Vector3(w, CEIL - 0.1, 0.03), glass)
		_solid(body, at, Vector3(w, CEIL, 0.1))
		var n := maxi(1, roundi(w / 2.2))
		for k in n + 1:
			b.box_at(Vector3(lerpf(s[0], s[1], k / float(n)), CEIL * 0.5, z1), Vector3(0.07, CEIL, 0.12), alum)
		b.box_at(Vector3(at.x, 0.09, z1), Vector3(w, 0.14, 0.13), alum)
	g.box_at(Vector3((DOOR.x + DOOR.y) * 0.5, (CEIL + 2.6) * 0.5, z1), Vector3(DOOR.y - DOOR.x, CEIL - 2.6, 0.03), glass)
	b.box_at(Vector3((DOOR.x + DOOR.y) * 0.5, 2.62, z1), Vector3(DOOR.y - DOOR.x + 0.1, 0.16, 0.2), alum)
	var side_z := z0 + 4.4
	g.box_at(Vector3(x1, CEIL * 0.5, (side_z + z1) * 0.5), Vector3(0.03, CEIL - 0.1, z1 - side_z), glass)
	_solid(body, Vector3(x1, CEIL * 0.5, (side_z + z1) * 0.5), Vector3(0.1, CEIL, z1 - side_z))
	for k in 4:
		b.box_at(Vector3(x1, CEIL * 0.5, lerpf(side_z, z1, k / 3.0)), Vector3(0.12, CEIL, 0.07), alum)
	# pilares redondos do beiral
	for x: float in [x0 + 0.1, xm - 2.0, x1 - 0.1]:
		b.cyl(Transform3D(Basis.IDENTITY, Vector3(x, 0, z1 + 0.85)), 0.11, 0.11, CEIL, alum, Color.WHITE, 16)
		_solid(body, Vector3(x, CEIL * 0.5, z1 + 0.85), Vector3(0.2, CEIL, 0.2))
	# trilhos de luz no forro
	var lit := Mats.emissive(Color(1.0, 0.97, 0.91), 2.2)
	for x: float in [-11.0, -7.2, -3.4, 0.6, 5.0]:
		b.box_at(Vector3(x, CEIL - 0.05, zm + 0.6), Vector3(0.12, 0.07, z1 - z0 - 3.0), alum)
		b.box_at(Vector3(x, CEIL - 0.09, zm + 0.6), Vector3(0.08, 0.012, z1 - z0 - 3.2), lit)
	# tapetes escuros sob os carros da vitrine
	for q: Array in INSIDE:
		var turn := Basis(Vector3.UP, q[2])
		var c := Vector3(q[0], 0.035, q[1])
		var hx := 1.35
		var hz := 2.75
		b.quad(c + turn * Vector3(-hx, 0, -hz), c + turn * Vector3(hx, 0, -hz), c + turn * Vector3(hx, 0, hz), c + turn * Vector3(-hx, 0, hz), Vector3.UP, Mats.surface("carpete_cinza"))


func _desks(b: MeshBatch, body: StaticBody3D, tone: Color) -> void:
	var wood := Mats.surface("madeira_clara")
	var white := Mats.painted(Color(0.92, 0.92, 0.9), 0.35)
	var black := Mats.painted(Color(0.05, 0.05, 0.06), 0.55)
	var metal := Mats.painted(Color(0.6, 0.61, 0.63), 0.3, 0.8)
	var cloth := Mats.painted(tone.lerp(Color(0.2, 0.2, 0.22), 0.45), 0.9)
	# recepção: balcão com testeira na cor da loja
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(1.2, 0.54, -8.55)), Vector3(3.0, 1.02, 0.55), 0.05, white)
	b.box_at(Vector3(1.2, 0.60, -8.27), Vector3(2.7, 0.7, 0.03), Mats.painted(tone, 0.45))
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(1.2, 1.08, -8.52)), Vector3(3.15, 0.05, 0.68), 0.02, wood)
	_solid(body, Vector3(1.2, 0.55, -8.55), Vector3(3.0, 1.1, 0.6))
	b.box_at(Vector3(0.3, 1.25, -8.62), Vector3(0.5, 0.32, 0.03), black)
	b.box_at(Vector3(0.3, 1.12, -8.62), Vector3(0.06, 0.1, 0.06), black)
	# mesas de venda, cada uma com computador, telefone e três cadeiras
	for x: float in [-10.2, -5.6]:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(x, 0.74, -9.3)), Vector3(1.7, 0.045, 0.8), 0.015, wood)
		for s: float in [-0.78, 0.78]:
			b.box_at(Vector3(x + s, 0.37, -9.3), Vector3(0.05, 0.7, 0.7), metal)
		b.box_at(Vector3(x, 0.45, -9.62), Vector3(1.5, 0.4, 0.02), white)
		_solid(body, Vector3(x, 0.4, -9.3), Vector3(1.7, 0.8, 0.8))
		b.box(Transform3D(Basis(Vector3.UP, 0.35), Vector3(x + 0.45, 0.97, -9.42)), Vector3(0.52, 0.31, 0.02), black)
		b.box_at(Vector3(x + 0.45, 0.79, -9.42), Vector3(0.18, 0.03, 0.14), black)
		b.box_at(Vector3(x - 0.2, 0.772, -9.2), Vector3(0.21, 0.012, 0.30), white)
		for c: Array in [[x, -10.25, PI], [x - 0.42, -8.45, 0.0], [x + 0.42, -8.45, 0.0]]:
			_chair(b, Transform3D(Basis(Vector3.UP, c[2] + PI), Vector3(c[0], 0.03, c[1])), cloth, metal)
	# espera: sofá, mesa de centro e planta
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(5.6, 0.25, -10.65)), Vector3(2.3, 0.4, 0.85), 0.08, cloth)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(5.6, 0.62, -11.0)), Vector3(2.3, 0.62, 0.22), 0.09, cloth)
	_solid(body, Vector3(5.6, 0.4, -10.75), Vector3(2.3, 0.8, 0.95))
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(5.6, 0.36, -9.35)), Vector3(1.0, 0.04, 0.55), 0.015, wood)
	for s: Vector2 in [Vector2(-0.42, -0.2), Vector2(0.42, -0.2), Vector2(-0.42, 0.2), Vector2(0.42, 0.2)]:
		b.box_at(Vector3(5.6 + s.x, 0.19, -9.35 + s.y), Vector3(0.03, 0.32, 0.03), metal)
	for at: Vector3 in [Vector3(-12.3, 0.03, -10.7), Vector3(3.9, 0.03, -10.8), Vector3(6.9, 0.03, -1.3)]:
		b.cyl(Transform3D(Basis.IDENTITY, at), 0.17, 0.22, 0.45, white, Color.WHITE, 16)
		for k in 14:
			var a := k * 2.4
			var lean := 0.35 + 0.35 * fposmod(k * 0.37, 1.0)
			var tip := at + Vector3(cos(a) * lean * 0.55, 0.95 + 0.55 * fposmod(k * 0.61, 1.0), sin(a) * lean * 0.55)
			var base := at + Vector3(cos(a) * 0.06, 0.44, sin(a) * 0.06)
			var side := Vector3(-sin(a), 0, cos(a)) * 0.075
			var mid := base.lerp(tip, 0.55) + Vector3(0, 0.10, 0)
			var leaf := Mats.painted(Color(0.13, 0.30, 0.12).lightened(0.12 * fposmod(k * 0.23, 1.0)), 0.6)
			for n: Vector3 in [Vector3.UP, Vector3.DOWN]:
				b.tri(base, mid - side, mid + side, n, leaf)
				b.tri(mid - side, tip, mid + side, n, leaf)


static func _chair(b: MeshBatch, xf: Transform3D, cloth: Material, metal: Material) -> void:
	b.rbox(xf.translated_local(Vector3(0, 0.46, 0)), Vector3(0.46, 0.07, 0.45), 0.03, cloth)
	b.rbox(xf * Transform3D(Basis(Vector3.RIGHT, -0.14), Vector3(0, 0.76, -0.23)), Vector3(0.44, 0.46, 0.05), 0.022, cloth)
	for s: Vector2 in [Vector2(-0.19, -0.18), Vector2(0.19, -0.18), Vector2(-0.19, 0.18), Vector2(0.19, 0.18)]:
		b.box(xf.translated_local(Vector3(s.x, 0.215, s.y)), Vector3(0.028, 0.43, 0.028), metal)


## Cobertura onde o carro vendido espera o dono.
func _canopy(b: MeshBatch, body: StaticBody3D, tone: Color) -> void:
	var metal := Mats.painted(Color(0.2, 0.21, 0.22), 0.4, 0.6)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(11.4, 3.25, -5.6)), Vector3(6.4, 0.16, 6.6), 0.03, Mats.painted(Color(0.88, 0.88, 0.86), 0.5))
	b.box_at(Vector3(11.4, 3.25, -2.28), Vector3(6.44, 0.30, 0.06), Mats.painted(tone, 0.4))
	for q: Vector2 in [Vector2(14.3, -2.6), Vector2(14.3, -8.6)]:
		b.box_at(Vector3(q.x, 1.6, q.y), Vector3(0.14, 3.2, 0.14), metal)
		_solid(body, Vector3(q.x, 1.6, q.y), Vector3(0.16, 3.2, 0.16))
	b.box_at(Vector3(11.7, 0.028, -5.6), Vector3(2.9, 0.006, 5.6), Mats.painted(tone, 0.7))
	b.box_at(Vector3(11.7, 0.032, -5.6), Vector3(2.7, 0.006, 5.4), Mats.surface("cimento_liso"))
	b.box_at(Vector3(11.4, 3.16, -5.6), Vector3(3.6, 0.02, 0.14), Mats.emissive(Color(1.0, 0.97, 0.91), 1.8))


# ------------------------------------------------------------------ letreiros

func _signs(b: MeshBatch, body: StaticBody3D, tone: Color) -> void:
	var title := String(store["nome"])
	_label(title.to_upper(), Vector3((ROOM.position.x + ROOM.end.x) * 0.5, CEIL + 0.62, ROOM.end.y + 1.225), 0.0, 190, 0.0052, Color.WHITE)
	_label(title, Vector3(-2.7, 2.25, ROOM.position.y + 0.2), 0.0, 150, 0.0045, Color.WHITE)
	_label(String(store["linha"]), Vector3(-2.7, 1.55, ROOM.position.y + 0.2), 0.0, 84, 0.0045, Color(1, 1, 1, 0.85))
	_label("ENTREGA", Vector3(11.4, 3.25, -2.24), 0.0, 60, 0.0045, Color.WHITE)
	# totem na divisa
	var t := Vector3(-HALF.x + 1.1, 0, HALF.y + 0.75)
	b.rbox(Transform3D(Basis.IDENTITY, t + Vector3(0, 2.9, 0)), Vector3(1.7, 5.8, 0.34), 0.05, Mats.painted(tone, 0.35, 0.15, 0.5))
	b.box_at(t + Vector3(0, 5.55, 0), Vector3(1.72, 0.05, 0.36), Mats.emissive(Color(0.95, 0.97, 1.0), 1.4))
	b.box_at(t + Vector3(0, 0.25, 0), Vector3(1.9, 0.5, 0.5), Mats.surface("cimento_liso"))
	_solid(body, t + Vector3(0, 2.9, 0), Vector3(1.9, 5.8, 0.5))
	var words := title.split(" ")
	for back: bool in [false, true]:
		var z := -0.18 if back else 0.18
		for i in words.size():
			var fit := mini(96, int(1450.0 / maxf(words[i].length(), 4.0) / 2.2))
			_label(words[i], t + Vector3(0, 4.7 - i * 0.48, z), PI if back else 0.0, fit, 0.0052, Color.WHITE)
		_label("0 km" if store["id"] != "seminovos" else "compra e venda", t + Vector3(0, 2.6, z), PI if back else 0.0, 48, 0.0045, Color(1, 1, 1, 0.9))
	_closed = _label("ABERTO", Vector3(DOOR.x - 0.75, 1.65, ROOM.end.y + 0.03), 0.0, 40, 0.004, Color.WHITE)


func _label(text: String, at: Vector3, yaw: float, fs: int, px: float, tint: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UI.HEAD
	l.font_size = fs
	l.pixel_size = px
	l.outline_size = 0
	l.modulate = tint
	l.position = at
	l.rotation.y = yaw
	l.double_sided = false
	l.visibility_range_end = 160.0
	add_child(l)
	return l


# ------------------------------------------------------------------ porta e luz

func _door(_tone: Color) -> void:
	var glass := Mats.glass(Color(0.62, 0.74, 0.78), 0.24)
	var alum := Mats.painted(Color(0.16, 0.17, 0.18), 0.4, 0.6)
	var w := (DOOR.y - DOOR.x) * 0.5
	for s: float in [-1.0, 1.0]:
		var b := MeshBatch.new()
		b.box_at(Vector3(0, 1.28, 0), Vector3(w - 0.08, 2.42, 0.02), glass)
		for x: float in [-w * 0.5 + 0.03, w * 0.5 - 0.03]:
			b.box_at(Vector3(x, 1.28, 0), Vector3(0.05, 2.5, 0.05), alum)
		b.box_at(Vector3(0, 0.07, 0), Vector3(w, 0.08, 0.05), alum)
		var mi := MeshInstance3D.new()
		mi.mesh = b.commit()
		mi.position = Vector3((DOOR.x + DOOR.y) * 0.5 + s * w * 0.5, 0, ROOM.end.y - 0.08)
		mi.set_meta(&"casa", mi.position.x)
		mi.set_meta(&"lado", s)
		add_child(mi)
		_panels.append(mi)
	_door_body = StaticBody3D.new()
	_door_body.collision_layer = 1
	_door_body.collision_mask = 0
	_solid(_door_body, Vector3((DOOR.x + DOOR.y) * 0.5, 1.3, ROOM.end.y), Vector3(DOOR.y - DOOR.x, 2.6, 0.1))
	add_child(_door_body)


func _lights() -> void:
	for at: Vector3 in [Vector3(-7.5, 3.7, -5.0), Vector3(2.5, 3.7, -5.0)]:
		var o := OmniLight3D.new()
		o.position = at
		o.omni_range = 9.5
		o.light_color = Color(1.0, 0.95, 0.87)
		o.light_energy = 0.0
		o.shadow_enabled = false
		o.distance_fade_enabled = true
		o.distance_fade_begin = 45.0
		o.distance_fade_length = 15.0
		o.visible = false
		add_child(o)
		_lamps.append(o)


## Porta automática, placa de aberto e luzes. `who` = posição de quem pode abrir a porta.
func tick(delta: float, who: Array, night: bool) -> void:
	var open := CarCatalog.open_now()
	var mid := global_transform * Vector3((DOOR.x + DOOR.y) * 0.5, 0, ROOM.end.y)
	var inside := false
	var near := false
	for p: Vector3 in who:
		var q := global_transform.affine_inverse() * p
		inside = inside or ROOM.has_point(Vector2(q.x, q.z))
		near = near or p.distance_squared_to(mid) < 3.4 * 3.4
	# fechada, a porta só abre por dentro
	var want := 1.0 if near and (open or inside) else 0.0
	_open = move_toward(_open, want, delta * 1.9)
	for m: MeshInstance3D in _panels:
		m.position.x = float(m.get_meta(&"casa")) + float(m.get_meta(&"lado")) * smoothstep(0.0, 1.0, _open) * ((DOOR.y - DOOR.x) * 0.5 - 0.06)
	_door_body.collision_layer = 0 if _open > 0.55 else 1
	_closed.text = "ABERTO" if open else "FECHADO"
	for o: OmniLight3D in _lamps:
		# de dia a luz quente também fica acesa: sem ela o salão só recebe o azul do céu
		o.visible = night or open
		o.light_energy = (1.1 if night else 1.7) if open else 0.45
