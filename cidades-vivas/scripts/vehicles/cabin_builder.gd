class_name CabinBuilder
## O carro por dentro, visto da porta aberta, da rua ou dos olhos de quem dirige: assoalho,
## painel, instrumentos, console, bancos, portas forradas, pedais, teto e volante que gira.
## Cada modelo tem sua receita em data/cabines.json (painel, mostradores, tela, câmbio, bancos,
## acabamento); o que falta vem do estilo. As medidas vêm da carroceria (CarShape), então o
## painel encosta no para-brisa e as portas acompanham a lataria de cada carro.
##
## Fica em malhas próprias: "interior" (some a 30 m), "interior_longe" (só vultos, daí em diante)
## e um forro por porta da frente, que abre junto com ela (FrontDoors).

const NEAR := 30.0
const FACE := Vector3(0, 0, -1)     # quem dirige olha para +Z; as peças do painel olham para trás

static var _shared := SharedCache.new()


class Room:
	## Medidas da cabine em metros, no espaço do carro.
	var sh: VehicleBuilder.CarShape
	var floor_y := 0.2
	var belt := 0.85
	var z_cf := 0.8
	var z_cr := -1.2
	var z_back := -1.2        # onde a cabine acaba (parede atrás do último banco)
	var x_d := 0.38
	var z_d := 0.0
	var seat_y := 0.45
	var half := 0.72          # meia largura por dentro, na cintura
	var top := 0.88           # alto do painel
	var face_z := 0.49        # face do painel voltada para os bancos
	var door_z0 := -0.4       # porta da frente: coluna B e dobradiça
	var door_z1 := 0.8
	var rows: Array = []      # {z, xs, seat_y, count}

	func wall(z: float, y: float) -> float:
		return maxf(sh.side_x(z, clampf(y, sh.ybot(z) + 0.02, sh.ytop(z) - 0.03)) - 0.062, 0.3)

	func skin(z: float, y: float) -> float:
		## Face de dentro da lataria.
		return sh.side_x(z, clampf(y, sh.ybot(z) + 0.02, sh.ytop(z) - 0.03)) - 0.003

	func ground(z: float) -> float:
		## O assoalho sobe sobre a caixa de roda.
		return maxf(floor_y, sh.ybot(z) + 0.035)


class Trim:
	var dash: Material
	var soft: Material
	var fabric: Material
	var fabric2: Material
	var carpet: Material
	var gloss: Material
	var metal: Material
	var accent: Material      # filete do painel e das portas
	var stitch: Material
	var glow: Material
	var black: Material
	var lining: Material      # forro do teto


static func recipe(id: String) -> Dictionary:
	var book: Dictionary = _shared.fetch("cabines", func() -> Dictionary:
		return JSON.parse_string(FileAccess.get_file_as_string("res://data/cabines.json")))
	var own: Dictionary = (book["modelos"] as Dictionary).get(id, {})
	var out: Dictionary = (book["estilos"][own.get("estilo", "compacto")] as Dictionary).duplicate()
	out.merge(own, true)
	return out


static func _trim(def: Dictionary, r: Dictionary, color: Color) -> Trim:
	var t := Trim.new()
	var tone := DB.col(def.get("interior", "#2b2d31"))
	var dash_c := Color(String(r["painel_cor"])).lightened(0.07)
	t.dash = Mats.painted(dash_c, 0.74)
	t.soft = Mats.painted(dash_c.lerp(tone, 0.45).lightened(0.03), 0.82)
	var leather: bool = r["banco"] == "couro" or r["banco"] == "concha"
	t.fabric = Mats.painted(tone, 0.46 if leather else 0.93)
	t.fabric2 = Mats.painted(tone.lightened(0.09) if tone.get_luminance() < 0.3 else tone.darkened(0.14), 0.5 if leather else 0.95)
	t.carpet = Mats.painted(tone.darkened(0.55), 0.97)
	t.gloss = Mats.painted(Color(0.012, 0.014, 0.018), 0.07, 0.25)
	t.metal = Mats.painted(Color(0.63, 0.64, 0.66), 0.28, 0.88)
	t.black = Mats.painted(Color(0.035, 0.035, 0.04), 0.6)
	t.lining = Mats.painted(Color("#b9b5ac") if tone.get_luminance() > 0.12 else Color("#6b6c6e"), 0.96)
	t.stitch = Mats.painted(Color(String(r.get("costura", "#7d7a74"))), 0.8)
	t.glow = Mats.emissive(Color(String(r.get("luz", "#cfe2f2"))), 0.55)
	match String(r["filete"]):
		"madeira": t.accent = Mats.painted(Color("#5a3218"), 0.24, 0.05, 0.6)
		"aluminio": t.accent = Mats.painted(Color(0.55, 0.56, 0.58), 0.35, 0.8)
		"carbono": t.accent = Mats.painted(Color(0.05, 0.052, 0.056), 0.18, 0.4, 0.8)
		"pintura": t.accent = Mats.painted(color, 0.25, 0.2, 0.8)
		_: t.accent = Mats.painted(dash_c.lightened(0.12), 0.6)
	return t


static func build(p: VehicleBuilder.Parts, room: Room, def: Dictionary, color: Color) -> void:
	var r := recipe(String(def.get("id", "")))
	var t := _trim(def, r, color)
	var b := MeshBatch.new()
	_shell_in(b, room, t, def)
	_dashboard(p, b, room, r, t)
	_console(b, room, r, t)
	_pedals(b, room, r, t)
	_seats(b, room, r, t)
	_overhead(b, room, r, t, def.get("conversivel", false))
	_extras(p, b, room, r, t)
	var near := MeshInstance3D.new()
	near.name = "interior"
	near.mesh = b.commit(null, true)
	near.visibility_range_end = NEAR
	near.set_meta(&"cabine", true)
	p.root.add_child(near)
	for side: float in [1.0, -1.0]:
		var d := MeshBatch.new()
		_door_card(d, room, r, t, side, room.door_z0 + 0.012, room.door_z1 - 0.012, true)
		var mi := MeshInstance3D.new()
		mi.name = "forro_porta_e" if side > 0.0 else "forro_porta_d"
		mi.mesh = d.commit(null, true)
		mi.visibility_range_end = NEAR
		mi.set_meta(&"cabine", true)
		p.root.add_child(mi)
		p.door_cards.append(mi)
	_far(p, room, t)
	_steering(p, room, r, t)


# ------------------------------------------------------------------ formas de apoio

## Peça estofada ou moldada: seções [centro, meia largura, meia espessura, direção da espessura,
## quadratura] ao longo de uma espinha, com pontas arredondadas.
static func _sweep(b: MeshBatch, rows: Array, mat: Material, seg := 18, sub := 3) -> void:
	var rings: Array = []
	for i in rows.size() - 1:
		for k in sub:
			rings.append(_sweep_ring(rows, i, k / float(sub), seg))
	rings.append(_sweep_ring(rows, rows.size() - 2, 1.0, seg))
	b.loft(rings, mat, true, true)


static func _sweep_ring(rows: Array, i: int, f: float, seg: int) -> PackedVector3Array:
	var a: Array = rows[maxi(i - 1, 0)]
	var c: Array = rows[i]
	var d: Array = rows[i + 1]
	var e: Array = rows[mini(i + 2, rows.size() - 1)]
	var mid: Vector3 = (c[0] as Vector3).cubic_interpolate(d[0], a[0], e[0], f)
	var hw := lerpf(c[1], d[1], f)
	var hd := lerpf(c[2], d[2], f)
	var nd: Vector3 = (c[3] as Vector3).lerp(d[3], f).normalized()
	var n := lerpf(float(c[4]) if c.size() > 4 else 3.4, float(d[4]) if d.size() > 4 else 3.4, f)
	var out := PackedVector3Array()
	for q in seg:
		var an := TAU * q / seg
		var x := signf(cos(an)) * pow(absf(cos(an)), 2.0 / n) * hw
		var y := signf(sin(an)) * pow(absf(sin(an)), 2.0 / n) * hd
		out.append(mid + Vector3(x, 0, 0) + nd * y)
	return out


## Referência de uma peça do painel: x para a direita de quem olha, y para cima, z para o rosto.
static func _facing(at: Vector3, tilt: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -tilt), at)


static func _disc(b: MeshBatch, xf: Transform3D, r: float, z: float, mat: Material, segs := 24) -> void:
	var c := xf * Vector3(0, 0, z)
	var n := xf.basis.z.normalized()
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		b.tri(c, xf * Vector3(cos(a0) * r, sin(a0) * r, z), xf * Vector3(cos(a1) * r, sin(a1) * r, z), n, mat)


static func _ring(b: MeshBatch, xf: Transform3D, r: float, thick: float, z: float, mat: Material, segs := 28) -> void:
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	for i in segs + 1:
		var a := TAU * i / segs
		pts.append(xf * Vector3(cos(a) * r, sin(a) * r, z))
		rad.append(thick)
	b.tube(pts, rad, mat, Color.WHITE, 6)


# ------------------------------------------------------------------ casca por dentro

static func _shell_in(b: MeshBatch, m: Room, t: Trim, def: Dictionary) -> void:
	var zs: Array[float] = []
	for i in 21:
		zs.append(lerpf(m.z_back, m.z_cf - 0.015, i / 20.0))
	var floor_rows: Array = []
	for z in zs:
		var y := m.ground(z)
		var hw := m.wall(z, maxf(y + 0.02, m.floor_y))
		var tunnel := 0.10 * smoothstep(m.z_back, m.z_back + 0.4, z)
		var row := PackedVector3Array()
		for q: Vector2 in [Vector2(-1, 0.05), Vector2(-0.93, 0), Vector2(-0.24, 0), Vector2(-0.15, 0.75), Vector2(-0.07, 1), Vector2(0.07, 1), Vector2(0.15, 0.75), Vector2(0.24, 0), Vector2(0.93, 0), Vector2(1, 0.05)]:
			var lift := q.y * tunnel if absf(q.x) < 0.9 else q.y
			row.append(Vector3(q.x * hw, y + lift, z))
		floor_rows.append(row)
	b.loft(floor_rows, t.carpet, false, false, Color.WHITE, [], Vector3.UP)
	# laterais atrás da porta da frente (a da frente é o forro da porta) e no vão dos pés
	for side: float in [1.0, -1.0]:
		var rear := m.door_z0 - 0.012
		if rear - m.z_back > 0.15:
			_door_card(b, m, {"vidros": "botao", "simples": true}, t, side, m.z_back, rear, false)
		var kick: Array = []
		for z: float in [m.z_cf - 0.05, m.z_cf - 0.005]:
			var line := PackedVector3Array()
			for k in 5:
				var y := lerpf(m.ground(z), m.belt - 0.02, k / 4.0)
				line.append(Vector3(side * m.wall(z, y), y, z))
			kick.append(line)
		b.loft(kick, t.dash, false, false, Color.WHITE, [], Vector3(-side, 0, 0))
		# batentes: fecham o vão entre a lataria e o forro na coluna B e na dobradiça
		_jamb(b, m, t.black, side, m.door_z0, 1.0)
		_jamb(b, m, t.black, side, m.door_z1, -1.0)
		# soleira da porta
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(side * (m.wall(m.z_d, m.floor_y + 0.05) - 0.005), m.floor_y + 0.012, (m.door_z0 + m.door_z1) * 0.5)), Vector3(0.10, 0.075, m.door_z1 - m.door_z0), 0.02, t.black)
	# parede do motor e parede de trás
	for ahead: bool in [true, false]:
		var z := m.z_cf - 0.02 if ahead else m.z_back
		var out := Vector3(0, 0, -1.0 if ahead else 1.0)
		var y0 := m.ground(z)
		var y1 := m.belt - 0.01 if ahead or not def.get("painel_traseiro", false) else m.sh.yroof(z) - 0.03
		var hw := m.wall(z, (y0 + m.belt) * 0.5)
		b.quad(Vector3(-hw, y0, z), Vector3(hw, y0, z), Vector3(hw, y1, z), Vector3(-hw, y1, z), out, t.carpet if ahead else t.soft)
	# tampão atrás do banco traseiro
	if m.z_back - m.z_cr > 0.08 and not def.get("painel_traseiro", false):
		var za := m.z_cr + 0.02
		var h0 := m.wall(m.z_back, m.belt)
		var h1 := m.wall(za, m.belt)
		b.quad(Vector3(-h0, m.belt - 0.015, m.z_back), Vector3(h0, m.belt - 0.015, m.z_back), Vector3(h1, m.belt - 0.005, za), Vector3(-h1, m.belt - 0.005, za), Vector3.UP, t.carpet)
	if def.get("conversivel", false):
		return
	# forro do teto e das colunas de trás
	var z_rf := float(m.sh.cab[1][0]) * m.sh.L
	var roof: Array = []
	for i in 11:
		var z := lerpf(maxf(m.z_back, float(m.sh.cab[2][0]) * m.sh.L), z_rf, i / 10.0)
		var row := PackedVector3Array()
		for k in 11:
			var a := PI - VehicleBuilder.ROOF_T * 0.9 - (PI - 1.8 * VehicleBuilder.ROOF_T) * k / 10.0
			var q := m.sh.glass_pt(z, a)
			row.append(Vector3(q.x * 0.985, q.y - 0.022, z))
		roof.append(row)
	b.loft(roof, t.lining, false, false, Color.WHITE, [], Vector3.DOWN)


## Forro de porta: casca, faixa de tecido, apoio de braço, puxador, alto-falante e vidro.
static func _door_card(b: MeshBatch, m: Room, r: Dictionary, t: Trim, side: float, z0: float, z1: float, front: bool) -> void:
	var length := z1 - z0
	if length < 0.12:
		return
	var n := maxi(int(length / 0.09), 3)
	var y1 := m.belt - 0.004
	# faixas de baixo para cima: bolso, tecido, borda macia
	var bands: Array = [[0.0, 0.46, t.dash], [0.46, 0.80, t.fabric2], [0.80, 1.0, t.soft]]
	for band: Array in bands:
		var rows: Array = []
		for i in n + 1:
			var z := lerpf(z0, z1, i / float(n))
			var y0 := m.ground(z) + 0.045
			var line := PackedVector3Array()
			for k in 4:
				var f := lerpf(band[0], band[1], k / 3.0)
				var y := lerpf(y0, y1, f)
				var puff := 0.012 * sin(PI * clampf(k / 3.0, 0.0, 1.0)) + 0.018 * smoothstep(0.75, 0.9, f)
				line.append(Vector3(side * (m.wall(z, y) - puff), y, z))
			rows.append(line)
		b.loft(rows, band[2], false, false, Color.WHITE, [], Vector3(-side, 0.1, 0))
	# borda de cima até o vidro
	var sill: Array = []
	for i in n + 1:
		var z := lerpf(z0, z1, i / float(n))
		sill.append(PackedVector3Array([Vector3(side * (m.wall(z, y1) - 0.018), y1, z), Vector3(side * (m.wall(z, y1) + 0.02), y1 + 0.006, z), Vector3(side * (m.wall(z, y1) + 0.05), y1 - 0.004, z)]))
	b.loft(sill, t.dash, false, false, Color.WHITE, [], Vector3.UP)
	if r.get("simples", false) and length < 0.5:
		return
	var zm := (z0 + z1) * 0.5 + (0.0 if front else 0.05)
	var arm_y := m.belt - 0.225
	var wall := m.wall(zm, arm_y)
	var reach := minf(length * 0.33, 0.27)
	_sweep(b, [[Vector3(side * (wall - 0.012), arm_y - 0.015, zm - reach), 0.022, 0.022, Vector3.UP], [Vector3(side * (wall - 0.026), arm_y, zm - reach * 0.7), 0.040, 0.030, Vector3.UP], [Vector3(side * (wall - 0.026), arm_y + 0.004, zm + reach * 0.5), 0.038, 0.028, Vector3.UP], [Vector3(side * (wall - 0.012), arm_y + 0.030, zm + reach), 0.022, 0.020, Vector3.UP]], t.soft, 14)
	# filete e maçaneta
	var line := PackedVector3Array()
	var rad := PackedFloat32Array()
	for i in 7:
		var z := lerpf(zm - reach * 1.1, zm + reach * 1.25, i / 6.0)
		line.append(Vector3(side * (m.wall(z, arm_y + 0.09) - 0.011), arm_y + 0.09 + 0.012 * sin(PI * i / 6.0), z))
		rad.append(0.0075)
	b.tube(line, rad, t.accent, Color.WHITE, 6)
	var hz := zm + reach * 0.72
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(side * (m.wall(hz, arm_y + 0.12) - 0.020), arm_y + 0.125, hz)), Vector3(0.014, 0.022, 0.095), 0.006, t.metal)
	if String(r["vidros"]) == "manivela":
		var hub := Vector3(side * (m.wall(zm + 0.02, arm_y - 0.09) - 0.022), arm_y - 0.09, zm + 0.02)
		b.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), hub), 0.020, 0.020, 0.022, t.black, Color.WHITE, 14)
		b.tube(PackedVector3Array([hub + Vector3(-side * 0.016, 0, 0), hub + Vector3(-side * 0.020, -0.045, 0.055), hub + Vector3(-side * 0.020, -0.062, 0.075)]), PackedFloat32Array([0.007, 0.006, 0.006]), t.metal, Color.WHITE, 6)
		b.sphere(Transform3D(Basis.IDENTITY, hub + Vector3(-side * 0.036, -0.062, 0.075)), Vector3(0.018, 0.012, 0.012), t.black, Color.WHITE, 6, 10)
	else:
		for k in (4 if front and side > 0.0 else 1):
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(side * (wall - 0.030), arm_y + 0.034, zm + reach * 0.30 - k * 0.030)), Vector3(0.022, 0.009, 0.020), 0.003, t.black)
	if front:
		_jamb(b, m, t.dash, side, z0, -1.0)
		_jamb(b, m, t.dash, side, z1, 1.0)
		for i in n:
			var za := lerpf(z0, z1, i / float(n))
			var zb := lerpf(z0, z1, (i + 1) / float(n))
			var ya := m.ground(za) + 0.045
			var yb := m.ground(zb) + 0.045
			b.quad(Vector3(side * m.wall(za, ya), ya, za), Vector3(side * m.wall(zb, yb), yb, zb), Vector3(side * m.skin(zb, yb), yb, zb), Vector3(side * m.skin(za, ya), ya, za), Vector3.DOWN, t.dash)
		# alto-falante e porta-objetos
		var sp := Vector3(side * (m.wall(z1 - 0.17, m.floor_y + 0.17) - 0.014), m.floor_y + 0.17, z1 - 0.17)
		var xf := Transform3D(Basis(Vector3.UP, -side * PI * 0.5), sp)
		_disc(b, xf, 0.068, 0.002, t.black, 20)
		_ring(b, xf, 0.070, 0.005, 0.003, t.dash, 20)
		for q in 3:
			_ring(b, xf, 0.018 + q * 0.017, 0.0018, 0.004, t.metal, 14)
		var py := m.floor_y + 0.125
		_sweep(b, [[Vector3(side * (m.wall(z0 + 0.1, py) - 0.016), py, z0 + 0.10), 0.020, 0.060, Vector3.UP], [Vector3(side * (m.wall(zm, py) - 0.026), py, zm), 0.026, 0.066, Vector3.UP], [Vector3(side * (m.wall(z1 - 0.29, py) - 0.016), py, z1 - 0.29), 0.020, 0.055, Vector3.UP]], t.dash, 12)


## Tira entre a lataria e o forro, na borda da porta ou do vão dela.
static func _jamb(b: MeshBatch, m: Room, mat: Material, side: float, z: float, out: float) -> void:
	for k in 6:
		var y0 := lerpf(m.ground(z) + 0.02, m.belt - 0.005, k / 6.0)
		var y1 := lerpf(m.ground(z) + 0.02, m.belt - 0.005, (k + 1) / 6.0)
		b.quad(Vector3(side * (m.wall(z, y0) - 0.01), y0, z), Vector3(side * m.skin(z, y0), y0, z), Vector3(side * m.skin(z, y1), y1, z), Vector3(side * (m.wall(z, y1) - 0.01), y1, z), Vector3(0, 0, out), mat)


# ------------------------------------------------------------------ painel

## Perfil do painel (recuo a partir da face, altura a partir do topo), do para-brisa aos joelhos.
const PROFILES := {
	"reto": [[0.0, -0.015], [-0.03, -0.045], [-0.028, -0.115], [0.012, -0.145], [0.020, -0.24], [0.075, -0.30]],
	"onda": [[0.045, 0.004], [0.0, -0.022], [0.010, -0.075], [0.030, -0.120], [-0.004, -0.165], [0.018, -0.25], [0.095, -0.32]],
	"duplo": [[0.030, 0.004], [-0.012, -0.018], [0.005, -0.050], [0.032, -0.070], [0.028, -0.130], [-0.010, -0.150], [0.010, -0.24], [0.090, -0.31]],
	"alto": [[0.020, 0.004], [-0.016, -0.018], [-0.022, -0.100], [-0.018, -0.200], [0.030, -0.275], [0.095, -0.33]],
	"minimo": [[0.035, 0.0], [-0.008, -0.014], [-0.012, -0.044], [0.030, -0.066], [0.075, -0.135], [0.110, -0.24]],
	"curvo": [[0.045, 0.004], [0.0, -0.022], [0.010, -0.075], [0.030, -0.120], [-0.004, -0.165], [0.018, -0.25], [0.095, -0.32]],
}


static func _dashboard(p: VehicleBuilder.Parts, b: MeshBatch, m: Room, r: Dictionary, t: Trim) -> void:
	var prof: Array = PROFILES[String(r["painel"])]
	var z0 := m.z_cf - 0.035
	while z0 > m.face_z + 0.12 and m.sh.yroof(z0) < m.top + 0.012:
		z0 -= 0.012
	var hw := m.wall(m.face_z, m.belt - 0.03) + 0.045
	# o painel arqueia: recua no meio e fecha nas portas
	var rows: Array = []
	var nx := 24
	for i in nx + 1:
		var u := lerpf(-1.0, 1.0, i / float(nx))
		var x := u * hw
		var bend := 0.045 * u * u if String(r["painel"]) != "alto" else 0.015 * u * u
		var line := PackedVector3Array()
		var drop := 0.018 * u * u
		var zf := minf(z0, m.z_cf - 0.035 - 0.05 * u * u)
		line.append(Vector3(x, minf(m.top - 0.012, m.sh.yroof(zf) - 0.014) - drop, zf))
		line.append(Vector3(x, minf(m.top + 0.006, m.sh.yroof(lerpf(zf, m.face_z, 0.5)) - 0.03) - drop, lerpf(zf, m.face_z, 0.5)))
		for q: Array in prof:
			line.append(Vector3(x, m.top + float(q[1]) - drop, m.face_z + float(q[0]) - bend))
		line.append(Vector3(x, m.top - 0.33, m.z_cf - 0.05))
		rows.append(line)
	# curva no perfil: refina entre os pontos dados
	var fine: Array = []
	for line: PackedVector3Array in rows:
		fine.append(MotoBuilder._curve(Array(line), 3))
	b.loft(fine, t.dash, false, false, Color.WHITE, [], Vector3(0, 0.5, -1))
	# faixa de acabamento de ponta a ponta
	var fy := {"reto": -0.080, "onda": -0.098, "duplo": -0.100, "alto": -0.150, "minimo": -0.030}.get(String(r["painel"]), -0.098) as float
	var fh := {"reto": 0.055, "minimo": 0.026, "alto": 0.030}.get(String(r["painel"]), 0.034) as float
	var strip: Array = []
	for i in nx + 1:
		var u := lerpf(-0.985, 0.985, i / float(nx))
		var bend := 0.045 * u * u if String(r["painel"]) != "alto" else 0.015 * u * u
		var line := PackedVector3Array()
		for k in 4:
			var y := fy + fh * (k / 3.0 - 0.5)
			line.append(Vector3(u * hw, m.top + y - 0.018 * u * u, m.face_z + _face_at(prof, y) - bend - 0.004 - 0.003 * sin(PI * k / 3.0)))
		strip.append(line)
	b.loft(strip, t.accent, false, false, Color.WHITE, [], FACE)
	if r.has("luz"):
		var gl := PackedVector3Array()
		var gr := PackedFloat32Array()
		for i in nx + 1:
			var q: PackedVector3Array = strip[i]
			gl.append(q[0] + Vector3(0, -0.005, -0.002))
			gr.append(0.0022)
		b.tube(gl, gr, t.glow, Color.WHITE, 5)
	# porta-luvas e saídas de ar
	var gx := -m.x_d
	var gy := m.top - 0.215
	b.rbox(_facing(Vector3(gx, gy, m.face_z + _face_at(prof, -0.215) - 0.020), 0.12), Vector3(0.38, 0.105, 0.014), 0.006, t.dash)
	b.rbox(_facing(Vector3(gx, gy + 0.035, m.face_z + _face_at(prof, -0.18) - 0.026), 0.12), Vector3(0.09, 0.016, 0.012), 0.005, t.metal)
	var ends := hw - 0.115
	for x: float in [ends, 0.085, -0.085, -ends]:
		if absf(x) < 0.1 and String(r["tela"]) == "vertical":
			continue
		var bend := 0.045 * pow(x / hw, 2.0)
		_vent(b, _facing(Vector3(x, m.top - 0.052 - (0.0 if absf(x) > 0.2 else 0.004), m.face_z + _face_at(prof, -0.052) - bend - 0.005), 0.16), t, String(r["instrumentos"]) in ["relogios3", "relogios5"])
	_cluster(p, b, m, r, t)
	_centre(p, b, m, r, t, prof)


## Recuo da face do painel numa altura do perfil.
static func _face_at(prof: Array, y: float) -> float:
	for i in prof.size() - 1:
		if y <= float(prof[i][1]) and y >= float(prof[i + 1][1]):
			return lerpf(prof[i][0], prof[i + 1][0], (y - float(prof[i][1])) / (float(prof[i + 1][1]) - float(prof[i][1])))
	return float(prof[-1][0])


static func _vent(b: MeshBatch, xf: Transform3D, t: Trim, round_shape: bool) -> void:
	if round_shape:
		_disc(b, xf, 0.036, 0.004, t.black, 20)
		_ring(b, xf, 0.037, 0.0055, 0.004, t.metal, 24)
		for k in 3:
			var a := PI * k / 3.0
			b.box(xf * Transform3D(Basis(Vector3.BACK, a), Vector3(0, 0, 0.007)), Vector3(0.068, 0.005, 0.004), t.dash)
		return
	b.rbox(xf, Vector3(0.132, 0.062, 0.016), 0.008, t.dash)
	b.box(xf.translated_local(Vector3(0, 0, 0.0085)), Vector3(0.116, 0.047, 0.002), t.black)
	for k in 4:
		b.box(xf.translated_local(Vector3(0, -0.0165 + k * 0.011, 0.011)) * Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3.ZERO), Vector3(0.112, 0.002, 0.009), t.dash)
	b.box(xf.translated_local(Vector3(0, 0, 0.015)), Vector3(0.010, 0.018, 0.006), t.metal)


## Mostradores na frente do volante. O que se mexe (ponteiros, números) o DashLive põe em cima,
## com as posições guardadas em `Parts.dash`.
static func _cluster(p: VehicleBuilder.Parts, b: MeshBatch, m: Room, r: Dictionary, t: Trim) -> void:
	var kind := String(r["instrumentos"])
	var y := m.top + 0.022
	var z := m.face_z + 0.030
	var room_up := m.sh.yroof(z + 0.09) - y
	y = minf(y, y + room_up - 0.085)
	var xf := _facing(Vector3(m.x_d, y, z), 0.30)
	var info := {"kind": kind, "gauges": [], "digits": [], "xf": xf}
	var wide := 0.155
	if kind in ["digital", "tela"]:
		wide = 0.150 if kind == "tela" else 0.125
		b.rbox(xf.translated_local(Vector3(0, 0, -0.012)), Vector3(wide * 2.0 + 0.016, 0.116, 0.020), 0.010, t.black)
		b.box(xf, Vector3(wide * 2.0, 0.100, 0.0022), t.gloss)
		info["screen"] = Vector2(wide * 2.0, 0.100)
		info["digits"] = [Vector3(0, 0.0, 0.0022)]
	elif kind == "fita":
		# velocímetro de fita: escala larga com ponteiro que corre de lado
		b.rbox(xf.translated_local(Vector3(0, 0, -0.014)), Vector3(0.36, 0.105, 0.026), 0.012, t.accent)
		b.box(xf.translated_local(Vector3(0, 0.008, 0)), Vector3(0.325, 0.056, 0.003), t.gloss)
		_ticks_line(b, xf.translated_local(Vector3(0, 0.022, 0.002)), 0.29, 12, t)
		for k in 3:
			b.box(xf.translated_local(Vector3(-0.10 + k * 0.10, -0.034, 0.001)), Vector3(0.06, 0.014, 0.003), t.gloss)
		info["band"] = {"y": 0.010, "half": 0.145, "max": 180.0}
	else:
		var list: Array = {"relogios1": [[0.0, 0.0, 0.064, "vel"]],
			"relogios2": [[-0.066, 0.0, 0.050, "giro"], [0.066, 0.0, 0.050, "vel"]],
			"relogios3": [[-0.108, -0.006, 0.036, "comb"], [0.0, 0.006, 0.055, "giro"], [0.108, -0.006, 0.046, "vel"]],
			"relogios5": [[-0.142, -0.012, 0.028, "comb"], [-0.078, 0.0, 0.040, "vel"], [0.0, 0.010, 0.050, "giro"], [0.076, 0.0, 0.034, "temp"], [0.138, -0.012, 0.028, "comb"]]}.get(kind, [[0.0, 0.0, 0.064, "vel"]])
		wide = 0.175 if list.size() > 2 else (0.135 if list.size() == 2 else 0.085)
		b.rbox(xf.translated_local(Vector3(0, -0.004, -0.018)), Vector3(wide * 2.0, 0.118, 0.022), 0.014, t.black)
		for q: Array in list:
			var gx := xf.translated_local(Vector3(q[0], q[1], -0.004))
			_gauge(b, gx, q[2], 9 if q[3] in ["vel", "giro"] else 5, t, q[3] == "giro")
			info["gauges"].append({"xf": gx, "r": q[2], "kind": q[3]})
	# capelo por cima dos mostradores
	var cap: Array = []
	for i in 13:
		var u := lerpf(-1.0, 1.0, i / 12.0)
		var arch := 0.066 + 0.018 * (1.0 - pow(absf(u), 2.4))
		if kind in ["digital", "tela"] and String(r["painel"]) == "minimo":
			arch = 0.058
		var edge := pow(absf(u), 6.0) * 0.055
		cap.append(PackedVector3Array([xf * Vector3(u * (wide + 0.026), arch - edge, 0.040), xf * Vector3(u * (wide + 0.026), arch + 0.007 - edge, 0.036), xf * Vector3(u * (wide + 0.030), arch + 0.004 - edge, -0.05), xf * Vector3(u * (wide + 0.034), arch - 0.050 - edge * 0.5, -0.15)]))
	b.loft(cap, t.dash, false, false, Color.WHITE, [], Vector3(0, 1, -0.1))
	var lip: Array = []
	for q: PackedVector3Array in cap:
		lip.append(PackedVector3Array([q[0], q[0] + (q[2] - q[0]) * 0.95 - xf.basis.y * 0.010]))
	b.loft(lip, t.black, false, false, Color.WHITE, [], Vector3(0, -1, -0.2))
	p.dash = info


static func _gauge(b: MeshBatch, xf: Transform3D, r: float, marks: int, t: Trim, red: bool) -> void:
	_disc(b, xf, r, 0.0, t.gloss, 28)
	_ring(b, xf, r, 0.0032, 0.003, t.metal, 32)
	var white := Mats.emissive(Color(0.86, 0.88, 0.90), 0.35)
	var hot := Mats.emissive(Color(0.90, 0.16, 0.10), 0.5)
	for k in marks * 2 - 1:
		var f := k / float(marks * 2 - 2)
		var a := lerpf(deg_to_rad(225), deg_to_rad(-45), f)
		var big := k % 2 == 0
		var len := r * (0.17 if big else 0.09)
		var c := Vector3(cos(a), sin(a), 0) * (r * 0.90 - len * 0.5)
		b.box(xf * Transform3D(Basis(Vector3.BACK, a), c + Vector3(0, 0, 0.0010)), Vector3(len, r * (0.034 if big else 0.018), 0.0008), hot if red and f > 0.80 else white)
	_disc(b, xf, r * 0.13, 0.0042, t.black, 14)


static func _ticks_line(b: MeshBatch, xf: Transform3D, w: float, n: int, _t: Trim) -> void:
	var white := Mats.emissive(Color(0.86, 0.88, 0.90), 0.35)
	for k in n + 1:
		b.box(xf.translated_local(Vector3(lerpf(-w * 0.5, w * 0.5, k / float(n)), 0, 0)), Vector3(0.0018, 0.012 if k % 2 == 0 else 0.007, 0.0008), white)


## Meio do painel: rádio ou tela, botões giratórios do ar.
static func _centre(p: VehicleBuilder.Parts, b: MeshBatch, m: Room, r: Dictionary, t: Trim, prof: Array) -> void:
	var lit := Mats.emissive(Color(0.30, 0.45, 0.60), 0.35)
	var kind := String(r["tela"])
	var y := -0.150
	match kind:
		"vertical":
			var xf := _facing(Vector3(0, m.top - 0.080, m.face_z - 0.060), 0.22)
			b.rbox(xf.translated_local(Vector3(0, 0, -0.008)), Vector3(0.215, 0.300, 0.014), 0.010, t.black)
			b.box(xf, Vector3(0.200, 0.285, 0.0025), t.gloss)
			_screen_art(b, xf, Vector2(0.200, 0.285), lit, t)
			p.dash["map"] = {"xf": xf, "size": Vector2(0.200, 0.285)}
			y = -0.30
		"larga", "flutuante":
			var size := Vector2(0.285, 0.105) if kind == "larga" else Vector2(0.215, 0.125)
			var up := minf(m.top + 0.045, m.sh.yroof(m.face_z + 0.04) - size.y * 0.5 - 0.05)
			var xf := _facing(Vector3(0, up, m.face_z + 0.008), 0.20)
			b.rbox(xf.translated_local(Vector3(0, 0, -0.007)), Vector3(size.x + 0.010, size.y + 0.010, 0.012), 0.006, t.black)
			b.box(xf, Vector3(size.x, size.y, 0.0022), t.gloss)
			_screen_art(b, xf, size, lit, t)
			p.dash["map"] = {"xf": xf, "size": size}
		"embutida":
			var xf := _facing(Vector3(0, m.top - 0.150, m.face_z + _face_at(prof, -0.150) - 0.014), 0.14)
			b.rbox(xf.translated_local(Vector3(0, 0, -0.006)), Vector3(0.215, 0.122, 0.018), 0.008, t.accent)
			b.box(xf.translated_local(Vector3(0, 0, 0.004)), Vector3(0.180, 0.100, 0.002), t.gloss)
			_screen_art(b, xf.translated_local(Vector3(0, 0, 0.004)), Vector2(0.180, 0.100), lit, t)
			p.dash["map"] = {"xf": xf.translated_local(Vector3(0, 0, 0.004)), "size": Vector2(0.180, 0.100)}
			y = -0.24
		_:
			# rádio de botões
			var xf := _facing(Vector3(0, m.top - 0.150, m.face_z + _face_at(prof, -0.150) - 0.012), 0.12)
			b.rbox(xf, Vector3(0.195, 0.062, 0.018), 0.006, t.black)
			b.box(xf.translated_local(Vector3(0, 0.010, 0.0098)), Vector3(0.105, 0.022, 0.001), Mats.emissive(Color(0.55, 0.36, 0.12), 0.5))
			for s: float in [-1.0, 1.0]:
				_knob(b, xf.translated_local(Vector3(s * 0.078, 0, 0.010)), 0.0145, t)
			for k in 6:
				b.rbox(xf.translated_local(Vector3(-0.044 + k * 0.0176, -0.017, 0.0105)), Vector3(0.014, 0.010, 0.004), 0.002, t.dash)
			y = -0.215
	# ar-condicionado
	if kind != "vertical":
		var ax := _facing(Vector3(0, m.top + y - 0.012, m.face_z + _face_at(prof, y - 0.012) - 0.012), 0.10)
		b.rbox(ax, Vector3(0.205, 0.052, 0.014), 0.006, t.black)
		for k in 3:
			_knob(b, ax.translated_local(Vector3(-0.066 + k * 0.066, 0, 0.007)), 0.0175, t)
		b.rbox(ax.translated_local(Vector3(0, -0.036, 0.002)), Vector3(0.030, 0.012, 0.010), 0.003, Mats.painted(Color(0.62, 0.08, 0.06), 0.4))      # pisca-alerta


static func _knob(b: MeshBatch, xf: Transform3D, r: float, t: Trim) -> void:
	b.cyl(xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.0)), r, r * 0.88, 0.016, t.black, Color.WHITE, 18)
	_ring(b, xf, r * 0.96, 0.0013, 0.0145, t.metal, 18)
	b.box(xf.translated_local(Vector3(0, r * 0.5, 0.0165)), Vector3(0.0022, r * 0.7, 0.0012), t.metal)


## Desenho da tela parada: mapa de ruas, barra e botões.
static func _screen_art(b: MeshBatch, xf: Transform3D, size: Vector2, lit: Material, t: Trim) -> void:
	var road := Mats.emissive(Color(0.42, 0.47, 0.52), 0.30)
	var route := Mats.emissive(Color(0.20, 0.55, 0.95), 0.55)
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	b.box(xf.translated_local(Vector3(0, hh - 0.008, 0.0016)), Vector3(size.x * 0.94, 0.0045, 0.0006), lit)
	for k in 4:
		b.box(xf.translated_local(Vector3(0, lerpf(-hh * 0.62, hh * 0.66, k / 3.0), 0.0014)) * Transform3D(Basis(Vector3.BACK, 0.10 - k * 0.05), Vector3.ZERO), Vector3(size.x * 0.88, 0.0016, 0.0005), road)
	for k in 5:
		b.box(xf.translated_local(Vector3(lerpf(-hw * 0.74, hw * 0.74, k / 4.0), 0.002, 0.0014)) * Transform3D(Basis(Vector3.BACK, 0.12), Vector3.ZERO), Vector3(0.0016, size.y * 0.70, 0.0005), road)
	b.box(xf.translated_local(Vector3(-hw * 0.18, -hh * 0.10, 0.0018)), Vector3(0.0032, size.y * 0.44, 0.0005), route)
	b.box(xf.translated_local(Vector3(hw * 0.08, hh * 0.12, 0.0018)), Vector3(size.x * 0.26, 0.0032, 0.0005), route)
	for k in 5:
		b.box(xf.translated_local(Vector3(lerpf(-hw * 0.7, hw * 0.7, k / 4.0), -hh + 0.008, 0.0016)), Vector3(0.010, 0.0065, 0.0006), lit if k != 2 else t.glow)


# ------------------------------------------------------------------ console e pedais

static func _console(b: MeshBatch, m: Room, r: Dictionary, t: Trim) -> void:
	var front: Dictionary = m.rows[0]
	if int(front["count"]) >= 3 or String(r["banco"]) == "corrido" or String(r["cambio"]) == "coluna":
		if String(r["cambio"]) == "coluna":
			var base := Vector3(m.x_d - 0.06, m.top - 0.10, m.face_z - 0.03)
			b.tube(PackedVector3Array([base, base + Vector3(-0.11, 0.03, -0.045), base + Vector3(-0.17, 0.055, -0.055)]), PackedFloat32Array([0.007, 0.006, 0.006]), t.metal, Color.WHITE, 8)
			b.sphere(Transform3D(Basis.IDENTITY, base + Vector3(-0.182, 0.058, -0.056)), Vector3(0.016, 0.014, 0.014), t.black, Color.WHITE, 8, 12)
		elif String(r["cambio"]) != "nenhum":
			_stick(b, Vector3(0.0, m.floor_y + 0.10, m.z_d + 0.40), 0.33, r, t)
		return
	var y := m.floor_y + 0.215
	var za := m.z_d - 0.22
	var zb := m.face_z + 0.06
	var hw := clampf(m.x_d - 0.255, 0.06, 0.115)
	if String(r["cambio"]) == "nenhum":
		# elétrico: assoalho livre na frente, só o apoio de braço com porta-copos
		zb = m.z_d + 0.26
	var up := 0.125 if String(r["cambio"]) == "alto" else 0.0
	_sweep(b, [[Vector3(0, y - 0.10, zb), hw * 0.95, 0.10, Vector3.UP, 5.0], [Vector3(0, y - 0.09 + up * 0.5, zb - 0.10), hw, 0.115 + up * 0.5, Vector3.UP, 5.0], [Vector3(0, y - 0.10, m.z_d + 0.08), hw, 0.105, Vector3.UP, 5.0], [Vector3(0, y - 0.10, za), hw * 0.95, 0.10, Vector3.UP, 5.0]], t.dash, 20)
	# apoio de braço acolchoado
	_sweep(b, [[Vector3(0, y + 0.045, m.z_d + 0.07), hw * 0.80, 0.030, Vector3.UP], [Vector3(0, y + 0.055, m.z_d - 0.05), hw * 0.92, 0.042, Vector3.UP], [Vector3(0, y + 0.050, za - 0.02), hw * 0.86, 0.040, Vector3.UP]], t.fabric, 16)
	for s: float in [-1.0, 1.0]:
		b.tube(PackedVector3Array([Vector3(s * hw * 0.62, y + 0.094, m.z_d + 0.04), Vector3(s * hw * 0.70, y + 0.098, m.z_d - 0.06), Vector3(s * hw * 0.64, y + 0.091, za)]), PackedFloat32Array([0.0014, 0.0014, 0.0014]), t.stitch, Color.WHITE, 4)
	var plate_z := (zb + m.z_d + 0.10) * 0.5 + 0.02
	var top := y + 0.008
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, top, plate_z)), Vector3(hw * 1.75, 0.010, maxf(zb - m.z_d - 0.16, 0.12)), 0.004, t.accent)
	for k in 2:
		var cz := m.z_d + 0.145 + k * 0.078
		_ring(b, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-hw * 0.34, top + 0.006, cz)), 0.034, 0.003, 0.0, t.metal, 20)
		_disc(b, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-hw * 0.34, top + 0.0055, cz)), 0.033, 0.0, t.black, 20)
	if String(r["cambio"]) != "nenhum":
		_stick(b, Vector3(hw * 0.10, top + up * 0.6, minf(m.z_d + 0.345, zb - 0.08)), 0.10 if String(r["cambio"]) != "alto" else 0.19, r, t)
	if String(r["freio"]) == "alavanca":
		var h := Vector3(hw * 0.55, top + 0.004, m.z_d + 0.115)
		b.tube(PackedVector3Array([h + Vector3(0, 0, 0.09), h + Vector3(0, 0.026, 0.0), h + Vector3(0, 0.050, -0.085)]), PackedFloat32Array([0.010, 0.012, 0.014]), t.black, Color.WHITE, 10)
		b.sphere(Transform3D(Basis.IDENTITY, h + Vector3(0, 0.054, -0.098)), Vector3(0.008, 0.008, 0.010), t.metal, Color.WHITE, 6, 10)
	else:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(hw * 0.5, top + 0.007, m.z_d + 0.16)), Vector3(0.022, 0.008, 0.032), 0.003, t.metal)


static func _stick(b: MeshBatch, at: Vector3, h: float, r: Dictionary, t: Trim) -> void:
	match String(r["cambio"]):
		"seletor":
			b.cyl(Transform3D(Basis.IDENTITY, at), 0.031, 0.029, 0.020, t.metal, Color.WHITE, 26)
			b.cyl(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.0195, 0)), 0.026, 0.026, 0.003, t.black, Color.WHITE, 24)
		"automatico":
			b.rbox(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.004, 0)), Vector3(0.062, 0.010, 0.125), 0.004, t.black)
			b.tube(PackedVector3Array([at, at + Vector3(0, h * 0.75, -0.012)]), PackedFloat32Array([0.010, 0.009]), t.metal, Color.WHITE, 10)
			_sweep(b, [[at + Vector3(0, h * 0.62, -0.010), 0.016, 0.018, Vector3(0, 0, 1)], [at + Vector3(0, h * 0.85, -0.013), 0.022, 0.026, Vector3(0, 0, 1)], [at + Vector3(0, h * 1.08, -0.014), 0.020, 0.024, Vector3(0, 0, 1)]], t.black, 16)
			b.box_at(at + Vector3(0.0, h * 0.88, -0.041), Vector3(0.020, 0.012, 0.002), t.metal)
		_:
			# coifa de couro, haste e bola
			_sweep(b, [[at + Vector3(0, -0.004, 0), 0.046, 0.050, Vector3(0, 0, 1), 3.2], [at + Vector3(0, 0.022, 0), 0.034, 0.036, Vector3(0, 0, 1), 2.6], [at + Vector3(0, 0.052, -0.003), 0.014, 0.014, Vector3(0, 0, 1), 2.0]], t.fabric, 16)
			b.tube(PackedVector3Array([at + Vector3(0, 0.03, 0), at + Vector3(0, h, -0.012)]), PackedFloat32Array([0.0065, 0.0055]), t.metal, Color.WHITE, 8)
			b.sphere(Transform3D(Basis.IDENTITY, at + Vector3(0, h + 0.012, -0.013)), Vector3(0.023, 0.025, 0.023), t.black if String(r["filete"]) != "madeira" else t.accent, Color.WHITE, 10, 16)


static func _pedals(b: MeshBatch, m: Room, r: Dictionary, t: Trim) -> void:
	var z := m.z_d + 0.72
	z = minf(z, m.z_cf - 0.09)
	var sport := String(r["banco"]) == "concha"
	var face := t.metal if sport else t.black
	var xs: Array = [m.x_d]
	if r.get("pedais_duplos", false):
		xs.append(-m.x_d)
	for x0: float in xs:
		var list: Array = [[-0.105, 0.045, 0.135], [-0.005, 0.072, 0.060]]
		if String(r["cambio"]) in ["manual", "coluna", "alto"]:
			list.append([0.090, 0.060, 0.060])
		for q: Array in list:
			var c := Vector3(x0 + float(q[0]), m.floor_y + 0.125, z)
			b.tube(PackedVector3Array([c + Vector3(0, 0.015, 0.012), c + Vector3(0, 0.13, 0.055), c + Vector3(0, 0.25, 0.05)]), PackedFloat32Array([0.007, 0.007, 0.007]), t.black, Color.WHITE, 6)
			b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.55), c), Vector3(q[1], q[2], 0.014), 0.005, face)
			for k in 3:
				b.box(Transform3D(Basis(Vector3.RIGHT, 0.55), c).translated_local(Vector3(0, (k - 1) * float(q[2]) * 0.27, -0.0085)), Vector3(float(q[1]) * 0.76, 0.006, 0.003), t.black if sport else t.dash)
		b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(x0 + 0.185, m.floor_y + 0.095, z + 0.01)), Vector3(0.060, 0.15, 0.016), 0.006, t.black)      # descanso do pé
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(x0, m.floor_y + 0.010, m.z_d + 0.42)), Vector3(0.36, 0.010, 0.44), 0.005, t.black)       # tapete


# ------------------------------------------------------------------ bancos

static func _seats(b: MeshBatch, m: Room, r: Dictionary, t: Trim) -> void:
	for i in m.rows.size():
		var row: Dictionary = m.rows[i]
		var z: float = row["z"]
		var y: float = row["seat_y"]
		var xs: Array = row["xs"]
		var roof := m.sh.yroof(z - 0.33) - 0.075
		if i == 0 and String(r["banco"]) != "corrido":
			for x: float in xs:
				_bucket(b, Vector3(x, y, z), m, String(r["banco"]), t, roof)
		else:
			_bench(b, m, z, y, xs, String(r["banco"]), t, roof)


static func _bucket(b: MeshBatch, at: Vector3, m: Room, kind: String, t: Trim, roof: float) -> void:
	var up := Vector3.UP
	var bolster := {"concha": 0.055, "couro": 0.030, "gomos": 0.026}.get(kind, 0.018) as float
	var fy := m.floor_y
	var hw := 0.165
	# trilhos e base
	for s: float in [-1.0, 1.0]:
		b.box_at(Vector3(at.x + s * 0.17, fy + 0.018, at.z + 0.02), Vector3(0.030, 0.026, 0.50), t.black)
	var base_h := maxf(at.y - fy - 0.10, 0.04)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(at.x, fy + 0.03 + base_h * 0.5, at.z + 0.01)), Vector3(0.40, base_h, 0.42), 0.03, t.black)
	# assento: miolo e abas
	var c := at + Vector3(0, -0.052, 0)
	_sweep(b, [[c + Vector3(0, -0.018, 0.320), hw * 0.94, 0.028, up], [c + Vector3(0, 0.004, 0.265), hw, 0.052, up], [c + Vector3(0, -0.002, 0.08), hw, 0.054, up], [c + Vector3(0, -0.008, -0.14), hw, 0.052, up], [c + Vector3(0, -0.006, -0.19), hw * 0.96, 0.035, up]], t.fabric2, 18)
	for s: float in [-1.0, 1.0]:
		var x := s * (hw + 0.040)
		_sweep(b, [[c + Vector3(x, -0.018, 0.315), 0.036, 0.034, up, 2.6], [c + Vector3(x, 0.006 + bolster * 0.5, 0.24), 0.046, 0.056, up, 2.6], [c + Vector3(x, 0.004 + bolster * 0.6, 0.02), 0.046, 0.058, up, 2.6], [c + Vector3(x, -0.002, -0.18), 0.040, 0.050, up, 2.6]], t.fabric, 14)
	# encosto inclinado
	var lean := Vector3(0, cos(0.33), -sin(0.33))
	var nd := Vector3(0, sin(0.33), cos(0.33))
	var foot := at + Vector3(0, -0.005, -0.215)
	var tall := clampf((roof - foot.y) / lean.y - 0.20, 0.42, 0.60)
	_sweep(b, [[foot, hw * 0.98, 0.050, nd], [foot + lean * tall * 0.25, hw, 0.056, nd], [foot + lean * tall * 0.70, hw * 1.02, 0.052, nd], [foot + lean * tall * 0.95, hw * 0.92, 0.042, nd], [foot + lean * tall, hw * 0.80, 0.024, nd]], t.fabric2, 18)
	for s: float in [-1.0, 1.0]:
		var x := s * (hw + 0.036)
		var push := nd * bolster
		_sweep(b, [[foot + Vector3(x, 0, 0), 0.040, 0.050, nd, 2.6], [foot + Vector3(x, 0, 0) + lean * tall * 0.30 + push, 0.046, 0.058, nd, 2.6], [foot + Vector3(x * 1.02, 0, 0) + lean * tall * 0.62 + push * 0.9, 0.044, 0.054, nd, 2.6], [foot + Vector3(x * 0.92, 0, 0) + lean * tall * 0.95, 0.034, 0.036, nd, 2.6]], t.fabric, 14)
	# costas do banco, porta-revistas
	b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.33), foot + lean * tall * 0.45 - nd * 0.055), Vector3(hw * 1.9, tall * 0.78, 0.020), 0.009, t.dash)
	_pattern(b, kind, foot, lean, nd, tall, hw, c, t)
	# encosto de cabeça
	var hb := foot + lean * (tall + 0.045)
	var hr := foot + lean * minf(tall + 0.135, (roof - foot.y) / lean.y - 0.06) + nd * 0.012
	if kind == "concha":
		_sweep(b, [[foot + lean * (tall * 0.93), hw * 0.80, 0.036, nd], [hb, 0.115, 0.040, nd], [hr, 0.105, 0.036, nd], [hr + lean * 0.055, 0.075, 0.020, nd]], t.fabric, 16)
	else:
		for s: float in [-1.0, 1.0]:
			b.tube(PackedVector3Array([foot + lean * (tall - 0.02) + Vector3(s * 0.055, 0, 0), hr + Vector3(s * 0.055, 0, 0)]), PackedFloat32Array([0.006, 0.006]), t.metal, Color.WHITE, 6)
		_sweep(b, [[hr - lean * 0.060, 0.095, 0.026, nd], [hr - lean * 0.030, 0.122, 0.044, nd], [hr + lean * 0.030, 0.118, 0.042, nd], [hr + lean * 0.060, 0.090, 0.022, nd]], t.fabric, 16)
	# cinto: da coluna ao fecho
	var s := signf(at.x)
	b.tube(PackedVector3Array([Vector3(at.x + s * 0.235, at.y - 0.10, at.z - 0.20), Vector3(at.x + s * 0.24, at.y + 0.30, at.z - 0.33), Vector3(at.x + s * 0.235, minf(at.y + 0.70, roof - 0.04), at.z - 0.40)]), PackedFloat32Array([0.012, 0.012, 0.012]), t.black, Color.WHITE, 4)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(at.x - s * 0.225, at.y - 0.015, at.z - 0.14)), Vector3(0.020, 0.070, 0.030), 0.006, t.black)


## Costuras e gomos: o que distingue um banco do outro de perto.
static func _pattern(b: MeshBatch, kind: String, foot: Vector3, lean: Vector3, nd: Vector3, tall: float, hw: float, c: Vector3, t: Trim) -> void:
	# altura do estofado (superelipse da seção) no afastamento x, com a costura meio enterrada
	var swell := func(x: float, h: float) -> float:
		return h * pow(maxf(1.0 - pow(minf(absf(x) / hw, 1.0), 3.4), 0.0), 1.0 / 3.4)
	var cross := func(o: Vector3, n: Vector3, h: float) -> Array:
		var out: Array = []
		for q in 9:
			var x := lerpf(-hw * 0.96, hw * 0.96, q / 8.0)
			out.append(o + Vector3(x, 0, 0) + n * float(swell.call(x, h)))
		return out
	var seam := func(pts: Array, r: float, mat: Material) -> void:
		var rr := PackedFloat32Array()
		rr.resize(pts.size())
		rr.fill(r)
		b.tube(PackedVector3Array(pts), rr, mat, Color.WHITE, 4)
	match kind:
		"gomos", "corrido":
			for k in 5:
				var f := lerpf(0.16, 0.86, k / 4.0)
				seam.call(cross.call(foot + lean * tall * f, nd, 0.0535), 0.0034, t.fabric)
			for k in 4:
				var z := lerpf(-0.10, 0.24, k / 3.0)
				seam.call(cross.call(c + Vector3(0, 0, z), Vector3.UP, 0.0515), 0.0034, t.fabric)
		"couro", "concha":
			for k in 5:
				var x := lerpf(-hw * 0.62, hw * 0.62, k / 4.0)
				seam.call([foot + lean * tall * 0.10 + nd * 0.053 + Vector3(x, 0, 0), foot + lean * tall * 0.45 + nd * 0.056 + Vector3(x, 0, 0), foot + lean * tall * 0.82 + nd * 0.052 + Vector3(x, 0, 0)], 0.0022, t.stitch)
				seam.call([c + Vector3(x, 0.050, 0.27), c + Vector3(x, 0.053, 0.08), c + Vector3(x, 0.046, -0.12)], 0.0022, t.stitch)
		"xadrez":
			for k in 4:
				var x := lerpf(-hw * 0.72, hw * 0.72, k / 3.0)
				var f := lerpf(0.18, 0.80, k / 3.0)
				seam.call([foot + lean * tall * 0.10 + nd * 0.050 + Vector3(x, 0, 0), foot + lean * tall * 0.45 + nd * 0.053 + Vector3(x, 0, 0), foot + lean * tall * 0.85 + nd * 0.049 + Vector3(x, 0, 0)], 0.0042, t.stitch)
				seam.call(cross.call(foot + lean * tall * f, nd, 0.0525), 0.0042, t.stitch)
				seam.call([c + Vector3(x, 0.048, 0.25), c + Vector3(x, 0.050, -0.12)], 0.0042, t.stitch)
				seam.call(cross.call(c + Vector3(0, 0, lerpf(-0.10, 0.22, k / 3.0)), Vector3.UP, 0.0505), 0.0042, t.stitch)


static func _bench(b: MeshBatch, m: Room, z: float, y: float, xs: Array, kind: String, t: Trim, roof: float) -> void:
	var up := Vector3.UP
	var hw := minf(m.wall(z, y) - 0.03, absf(float(xs[0])) + 0.25)
	var cx := 0.0
	if xs.size() == 1:
		cx = xs[0]
		hw = 0.22
	var c := Vector3(cx, y - 0.055, z)
	_sweep(b, [[c + Vector3(0, -0.015, 0.300), hw * 0.98, 0.030, up, 5.0], [c + Vector3(0, 0.004, 0.245), hw, 0.054, up, 5.0], [c + Vector3(0, -0.002, 0.05), hw, 0.056, up, 5.0], [c + Vector3(0, -0.006, -0.19), hw, 0.050, up, 5.0]], t.fabric, 20)
	var under := maxf(y - 0.11 - m.ground(z), 0.03)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(cx, m.ground(z) + under * 0.5, z + 0.02)), Vector3(hw * 1.92, under, 0.44), 0.02, t.carpet)
	var ang := 0.26
	var lean := Vector3(0, cos(ang), -sin(ang))
	var nd := Vector3(0, sin(ang), cos(ang))
	var foot := Vector3(cx, y - 0.005, z - 0.205)
	var tall := clampf((roof - foot.y) / lean.y - 0.18, 0.36, 0.56)
	_sweep(b, [[foot, hw * 0.99, 0.052, nd, 5.0], [foot + lean * tall * 0.4, hw, 0.056, nd, 5.0], [foot + lean * tall * 0.93, hw * 0.98, 0.044, nd, 5.0], [foot + lean * tall, hw * 0.95, 0.024, nd, 5.0]], t.fabric, 20)
	for x: float in xs:
		var o := Vector3(x - cx, 0, 0)
		_pattern(b, kind, foot + o, lean, nd, tall, 0.17, c + o, t)
		_sweep(b, [[c + o + Vector3(0, 0.018, 0.22), 0.165, 0.040, up], [c + o + Vector3(0, 0.014, -0.12), 0.165, 0.042, up]], t.fabric2, 14, 2)
		_sweep(b, [[foot + o + lean * tall * 0.10 + nd * 0.012, 0.165, 0.044, nd], [foot + o + lean * tall * 0.88 + nd * 0.008, 0.160, 0.044, nd]], t.fabric2, 14, 2)
		var hr := foot + o + lean * minf(tall + 0.085, (roof - foot.y) / lean.y - 0.05)
		_sweep(b, [[hr - lean * 0.050, 0.095, 0.024, nd], [hr - lean * 0.020, 0.115, 0.040, nd], [hr + lean * 0.030, 0.110, 0.036, nd], [hr + lean * 0.050, 0.090, 0.020, nd]], t.fabric, 14)
		b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.4), c + o + Vector3(0.10, 0.056, -0.12)), Vector3(0.028, 0.050, 0.016), 0.005, t.black)      # fecho do cinto


# ------------------------------------------------------------------ teto e detalhes

static func _overhead(b: MeshBatch, m: Room, r: Dictionary, t: Trim, open_top: bool) -> void:
	var z_rf := float(m.sh.cab[1][0]) * m.sh.L
	var y := m.sh.yroof(z_rf) - 0.045
	for x: float in [m.x_d, -m.x_d]:
		# quebra-sol recolhido
		b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(x, y - 0.004, z_rf - 0.075)), Vector3(0.34, 0.016, 0.145), 0.007, t.lining)
		# alça de teto do lado do passageiro e atrás
	for q: Vector2 in [Vector2(-1, m.z_d - 0.05), Vector2(1, m.z_d - 0.85), Vector2(-1, m.z_d - 0.85)]:
		if open_top or q.y < m.z_back + 0.1:
			continue
		var g := m.sh.glass_pt(q.y, VehicleBuilder.ROOF_T if q.x > 0.0 else PI - VehicleBuilder.ROOF_T)
		var o := Vector3(g.x * 0.93, g.y - 0.035, q.y)
		b.tube(PackedVector3Array([o + Vector3(0, 0.02, 0.09), o + Vector3(0, -0.018, 0.075), o + Vector3(0, -0.022, 0), o + Vector3(0, -0.018, -0.075), o + Vector3(0, 0.02, -0.09)]), PackedFloat32Array([0.008, 0.009, 0.009, 0.009, 0.008]), t.lining, Color.WHITE, 8)
	# luz de teto
	if not open_top:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, y - 0.002, z_rf - 0.10)), Vector3(0.13, 0.022, 0.09), 0.008, t.lining)
		b.box_at(Vector3(0, y - 0.0145, z_rf - 0.10), Vector3(0.07, 0.003, 0.045), Mats.painted(Color(0.92, 0.91, 0.86), 0.3))
	# retrovisor preso no alto do para-brisa
	var zm := z_rf + 0.055
	var ym := m.sh.yroof(zm) - 0.075
	b.tube(PackedVector3Array([Vector3(0, m.sh.yroof(zm + 0.02) - 0.008, zm + 0.02), Vector3(0, ym + 0.01, zm - 0.02)]), PackedFloat32Array([0.007, 0.006]), t.black, Color.WHITE, 6)
	var mx := Transform3D(Basis(Vector3.UP, PI - 0.20) * Basis(Vector3.RIGHT, 0.12), Vector3(0, ym, zm - 0.04))
	b.rbox(mx, Vector3(0.235, 0.066, 0.024), 0.011, t.black)
	b.box(mx.translated_local(Vector3(0, 0, 0.0125)), Vector3(0.215, 0.050, 0.0015), Mats.painted(Color(0.50, 0.56, 0.62), 0.03, 0.95))
	if r.get("alca", false):
		b.tube(PackedVector3Array([Vector3(-m.x_d + 0.13, m.top - 0.055, m.face_z - 0.02), Vector3(-m.x_d + 0.11, m.top - 0.050, m.face_z - 0.060), Vector3(-m.x_d - 0.11, m.top - 0.050, m.face_z - 0.060), Vector3(-m.x_d - 0.13, m.top - 0.055, m.face_z - 0.02)]), PackedFloat32Array([0.011, 0.012, 0.012, 0.011]), t.black, Color.WHITE, 8)


## O que é do serviço: taxímetro, rádio de polícia, divisória do preso.
static func _extras(p: VehicleBuilder.Parts, b: MeshBatch, m: Room, r: Dictionary, t: Trim) -> void:
	if r.get("taximetro", false):
		var xf := _facing(Vector3(-0.17, m.top + 0.045, m.face_z + 0.05), 0.15)
		b.rbox(xf, Vector3(0.145, 0.058, 0.055), 0.010, t.black)
		b.box(xf.translated_local(Vector3(0, 0.006, 0.0283)), Vector3(0.110, 0.028, 0.001), Mats.emissive(Color(0.85, 0.12, 0.06), 0.4))
		b.box_at(Vector3(-0.17, m.top + 0.010, m.face_z + 0.05), Vector3(0.05, 0.03, 0.03), t.metal)
	if r.get("radio_policia", false):
		var xf := _facing(Vector3(-0.04, m.top - 0.285, m.face_z - 0.035), 0.35)
		b.rbox(xf, Vector3(0.18, 0.055, 0.11), 0.006, t.black)
		b.box(xf.translated_local(Vector3(0.02, 0.008, 0.0555)), Vector3(0.07, 0.020, 0.001), Mats.emissive(Color(0.25, 0.75, 0.35), 0.5))
		_knob(b, xf.translated_local(Vector3(-0.055, 0, 0.055)), 0.012, t)
		var hook := xf * Vector3(0.105, 0, 0.03)
		b.rbox(Transform3D(Basis.IDENTITY, hook), Vector3(0.030, 0.055, 0.045), 0.008, t.black)
		b.tube(MotoBuilder._curve([hook, hook + Vector3(-0.02, -0.12, -0.03), hook + Vector3(0.05, -0.16, -0.01), xf * Vector3(0.07, -0.02, 0.05)], 6), PackedFloat32Array([0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004, 0.004]), t.black, Color.WHITE, 5)
	if r.get("prateleira", false) and m.sh.yroof(m.z_d) - m.floor_y > 1.62:
		# caminhão: prateleira sobre o para-brisa com rádio de estrada, microfone e papéis
		var hw := m.half - 0.04
		var y := m.sh.yroof(m.z_cf - 0.3) - 0.23
		var z1 := m.z_cf - 0.10
		var z0 := z1 - 0.36
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, y, (z0 + z1) * 0.5)), Vector3(hw * 2.0, 0.022, z1 - z0), 0.008, t.dash)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, y + 0.035, z0)), Vector3(hw * 2.0, 0.062, 0.018), 0.008, t.soft)
		for x: float in [-hw * 0.34, hw * 0.34]:
			b.box_at(Vector3(x, y + 0.11, (z0 + z1) * 0.5), Vector3(0.014, 0.20, z1 - z0), t.dash)
		var rx := _facing(Vector3(0, y + 0.115, z0 + 0.03), 0.0)
		b.rbox(rx, Vector3(0.21, 0.062, 0.05), 0.006, t.black)
		b.box(rx.translated_local(Vector3(0.03, 0.008, 0.0255)), Vector3(0.075, 0.024, 0.001), Mats.emissive(Color(0.95, 0.55, 0.12), 0.5))
		for k in 2:
			_knob(b, rx.translated_local(Vector3(-0.075 + k * 0.035, 0.004, 0.026)), 0.010, t)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0.17, y - 0.045, z0 + 0.01)), Vector3(0.045, 0.062, 0.028), 0.010, t.black)
		b.tube(PackedVector3Array([Vector3(0.17, y - 0.075, z0 + 0.01), Vector3(0.15, y - 0.17, z0), Vector3(0.10, y - 0.15, z0), Vector3(0.085, y + 0.08, z0 + 0.02)]), PackedFloat32Array([0.004, 0.004, 0.004, 0.004]), t.black, Color.WHITE, 5)
		b.box(Transform3D(Basis(Vector3.UP, 0.12), Vector3(-hw * 0.66, y + 0.03, (z0 + z1) * 0.5)), Vector3(0.23, 0.03, 0.30), Mats.painted(Color(0.86, 0.84, 0.77), 0.9))
	if r.get("grade_tras", false) and m.rows.size() > 1:
		var z := m.z_d - 0.46
		var hw := m.half - 0.08
		var y0 := m.floor_y + 0.45
		var y1 := m.sh.yroof(z) - 0.09
		for x: float in [-hw, 0.0, hw]:
			b.tube(PackedVector3Array([Vector3(x, y0, z), Vector3(x, y1, z)]), PackedFloat32Array([0.010, 0.010]), t.black, Color.WHITE, 6)
		for k in 9:
			var y := lerpf(y0, y1, k / 8.0)
			b.tube(PackedVector3Array([Vector3(-hw, y, z), Vector3(hw, y, z)]), PackedFloat32Array([0.0035, 0.0035]), t.metal, Color.WHITE, 4)

## Vulto do interior para quem vê de longe: assoalho escuro na cintura, bancos e volante.
static func _far(p: VehicleBuilder.Parts, m: Room, t: Trim) -> void:
	var b := MeshBatch.new()
	var y := m.belt - 0.09
	var h0 := m.wall(m.z_back, m.belt) + 0.03
	var h1 := m.wall(m.z_cf - 0.05, m.belt) + 0.03
	b.quad(Vector3(-h0, y, m.z_back - 0.02), Vector3(h0, y, m.z_back - 0.02), Vector3(h1, y, m.z_cf - 0.01), Vector3(-h1, y, m.z_cf - 0.01), Vector3.UP, t.carpet)
	if m.z_back - m.z_cr > 0.08:
		b.quad(Vector3(-h0, m.belt - 0.012, m.z_back), Vector3(h0, m.belt - 0.012, m.z_back), Vector3(h0 * 0.9, m.belt - 0.006, m.z_cr + 0.02), Vector3(-h0 * 0.9, m.belt - 0.006, m.z_cr + 0.02), Vector3.UP, t.carpet)
	b.box_at(Vector3(0, m.top - 0.06, (m.face_z + m.z_cf) * 0.5), Vector3(m.half * 1.9, 0.12, m.z_cf - m.face_z), t.dash)
	for row: Dictionary in m.rows:
		for x: float in row["xs"]:
			b.box(Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(x, float(row["seat_y"]) + 0.36, float(row["z"]) - 0.32)), Vector3(0.44, 0.60, 0.10), t.fabric)
	var mi := MeshInstance3D.new()
	mi.name = "interior_longe"
	mi.mesh = b.commit(null, true)
	mi.visibility_range_begin = NEAR
	mi.set_meta(&"cabine", true)
	p.root.add_child(mi)


# ------------------------------------------------------------------ volante

## O volante é um nó à parte: gira com a direção (Vehicle) e as mãos do motorista vão junto.
static func _steering(p: VehicleBuilder.Parts, m: Room, r: Dictionary, t: Trim) -> void:
	var cfg: Dictionary = r["volante"]
	var driver: Dictionary = p.seats[0]
	var wc: Vector3 = (driver["p"] as Vector3) + (driver["wheel_center"] as Vector3)
	var hold := Node3D.new()
	hold.name = "volante"
	# eixo do aro: +Z local aponta para o motorista
	hold.transform = _facing(wc, float(r.get("inclinacao", 0.52)))
	var spin := Node3D.new()
	spin.name = "giro"
	hold.add_child(spin)
	var b := MeshBatch.new()
	var rr := float(cfg["r"])
	var thick := float(cfg["aro"])
	var flat: bool = cfg.get("reto", false)
	var ring := PackedVector3Array()
	var rad := PackedFloat32Array()
	for k in 49:
		var a := TAU * k / 48.0
		var q := Vector3(cos(a), sin(a), 0) * rr
		if flat:
			q.y = maxf(q.y, -rr * 0.80)
		ring.append(q)
		rad.append(thick * (1.12 if absf(sin(a) - 0.28) < 0.16 else 1.0))
	var rim: Material = t.accent if String(r["filete"]) == "madeira" and String(r["instrumentos"]) in ["fita", "relogios3"] else t.black
	b.tube(ring, rad, rim, Color.WHITE, 10)
	# almofada do meio e raios
	var spokes: Array = {2: [0.0, PI], 3: [0.10, PI - 0.10, -PI * 0.5], 4: [0.32, PI - 0.32, -0.55, PI + 0.55]}[int(cfg["raios"])]
	for a: float in spokes:
		var tip := Vector3(cos(a), sin(a), 0) * rr * 0.97
		if flat and sin(a) < -0.9:
			tip.y = -rr * 0.80
		var side := Vector3(-sin(a), cos(a), 0)
		var rings: Array = []
		for f: float in [0.18, 0.45, 0.8, 1.0]:
			var c := tip * f + Vector3(0, 0, -0.022 * (1.0 - f) - 0.004)
			var w := lerpf(0.036, 0.015, f)
			var o := PackedVector3Array()
			for q in 10:
				var an := TAU * q / 10.0
				o.append(c + side * cos(an) * w + Vector3(0, 0, sin(an) * 0.0075))
			rings.append(o)
		b.loft(rings, t.black if absf(cos(a)) > 0.5 or thick < 0.013 else t.metal, true, false)
		if absf(cos(a)) > 0.9 and thick > 0.016:
			var pad := tip * 0.60 + Vector3(0, 0, 0.002)
			b.rbox(Transform3D(Basis.IDENTITY, pad), Vector3(0.034, 0.030, 0.012), 0.004, t.dash)
			for q: float in [-0.0075, 0.0075]:
				b.box_at(pad + Vector3(0, q, 0.0066), Vector3(0.020, 0.0055, 0.0012), t.metal)
	_sweep(b, [[Vector3(0, 0, -0.030), 0.050, 0.042, Vector3.UP, 2.6], [Vector3(0, 0, 0.004), 0.066, 0.055, Vector3.UP, 2.8], [Vector3(0, -0.002, 0.016), 0.058, 0.047, Vector3.UP, 2.8]], t.soft, 22)
	b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0165)), Vector3(0.017, 0.012, 0.0035), t.metal, Color.WHITE, 5, 16)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit(null, true)
	mi.visibility_range_end = NEAR
	spin.add_child(mi)
	# coluna, chave de seta e limpador (não giram)
	var cb := MeshBatch.new()
	_sweep(cb, [[Vector3(0, 0, -0.035), 0.042, 0.040, Vector3.UP, 2.8], [Vector3(0, -0.004, -0.09), 0.050, 0.050, Vector3.UP, 2.8], [Vector3(0, -0.012, -0.20), 0.055, 0.055, Vector3.UP, 2.8]], t.dash, 16)
	for s: float in [-1.0, 1.0]:
		cb.tube(PackedVector3Array([Vector3(s * 0.035, 0.004, -0.055), Vector3(s * 0.105, 0.022, -0.050), Vector3(s * 0.145, 0.032, -0.044)]), PackedFloat32Array([0.0065, 0.0055, 0.0075]), t.black, Color.WHITE, 8)
	if String(r["cambio"]) != "nenhum":
		cb.cyl(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.050, -0.012, -0.09)), 0.010, 0.010, 0.014, t.metal, Color.WHITE, 12)      # chave
	var cm := MeshInstance3D.new()
	cm.mesh = cb.commit(null, true)
	cm.visibility_range_end = NEAR
	hold.add_child(cm)
	hold.set_meta(&"cabine", true)
	p.root.add_child(hold)
	p.steering = spin
