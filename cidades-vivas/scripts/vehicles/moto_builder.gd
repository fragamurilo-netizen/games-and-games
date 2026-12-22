class_name MotoBuilder
## Motos peça por peça: quadro, motor com aletas, garfo telescópico, balança, corrente, freio a
## disco, escapamento, tanque e carenagem em superfície lisa, painel, comandos e retrovisores.
## O garfo, o guidão, o farol e o painel ficam em `Parts.bars` e viram juntos em volta do eixo
## inclinado da direção; a parte de baixo do garfo anda com a roda da frente (suspensão).
## Frente = +Z, esquerda = +X (corrente e pedal de câmbio à esquerda, escapamento à direita).

const VB := preload("res://scripts/vehicles/vehicle_builder.gd")

## Medidas de cada estilo (m). `zf`/`zr`: eixo das rodas; `rf`/`rr`: raio com pneu; `wf`/`wr`:
## largura do pneu; `rake`: inclinação do garfo; `grip`: meia largura e altura/recuo da manopla;
## `peg`: pedaleira (x, y, z); `seat`: assento do piloto (altura, z); `lean`: tronco do piloto.
const STYLES := {
	"rua": {"zf": 0.68, "zr": -0.63, "rf": 0.300, "rr": 0.305, "wf": 0.085, "wr": 0.105, "rake": 26.0, "grip": Vector3(0.35, 1.06, 0.30),
		"peg": Vector3(0.21, 0.30, -0.06), "seat": Vector2(0.79, -0.20), "pillion": Vector2(0.84, -0.50), "lean": 9.0, "rim": "liga", "cil": 1},
	"entrega": {"zf": 0.68, "zr": -0.63, "rf": 0.300, "rr": 0.305, "wf": 0.085, "wr": 0.105, "rake": 26.0, "grip": Vector3(0.35, 1.06, 0.30),
		"peg": Vector3(0.21, 0.30, -0.06), "seat": Vector2(0.79, -0.17), "pillion": Vector2(0.84, -0.50), "lean": 7.0, "rim": "raios", "cil": 1},
	"trail": {"zf": 0.74, "zr": -0.67, "rf": 0.345, "rr": 0.325, "wf": 0.090, "wr": 0.120, "rake": 27.5, "grip": Vector3(0.39, 1.20, 0.30),
		"peg": Vector3(0.22, 0.37, -0.10), "seat": Vector2(0.88, -0.20), "pillion": Vector2(0.91, -0.52), "lean": 4.0, "rim": "raios", "cil": 1},
	"scooter": {"zf": 0.64, "zr": -0.62, "rf": 0.255, "rr": 0.250, "wf": 0.110, "wr": 0.130, "rake": 26.0, "grip": Vector3(0.33, 1.03, 0.28),
		"peg": Vector3(0.13, 0.30, 0.22), "seat": Vector2(0.77, -0.26), "pillion": Vector2(0.82, -0.58), "lean": 2.0, "rim": "liga", "cil": 1},
	"policia": {"zf": 0.76, "zr": -0.70, "rf": 0.320, "rr": 0.325, "wf": 0.110, "wr": 0.150, "rake": 26.5, "grip": Vector3(0.40, 1.16, 0.26),
		"peg": Vector3(0.23, 0.34, -0.08), "seat": Vector2(0.82, -0.24), "pillion": Vector2(0.86, -0.58), "lean": 4.0, "rim": "liga", "cil": 2},
	"esportiva": {"zf": 0.71, "zr": -0.69, "rf": 0.300, "rr": 0.315, "wf": 0.120, "wr": 0.185, "rake": 24.0, "grip": Vector3(0.31, 0.89, 0.34),
		"peg": Vector3(0.21, 0.40, -0.30), "seat": Vector2(0.82, -0.26), "pillion": Vector2(0.95, -0.60), "lean": 34.0, "rim": "esporte", "cil": 4},
	"custom": {"zf": 0.92, "zr": -0.72, "rf": 0.330, "rr": 0.315, "wf": 0.110, "wr": 0.180, "rake": 33.0, "grip": Vector3(0.42, 1.10, 0.14),
		"peg": Vector3(0.27, 0.30, 0.42), "seat": Vector2(0.68, -0.30), "pillion": Vector2(0.76, -0.64), "lean": -4.0, "rim": "raios", "cil": 2},
}

## Carenagem da esportiva, metade esquerda: colunas da frente para trás, pontos de cima para baixo.
const SPORT_FAIRING := [
	[[0.0, 0.900, 0.660], [0.0, 0.840, 0.765], [0.0, 0.775, 0.825], [0.0, 0.705, 0.800], [0.0, 0.655, 0.720]],
	[[0.060, 0.900, 0.650], [0.075, 0.838, 0.742], [0.088, 0.772, 0.795], [0.082, 0.700, 0.770], [0.058, 0.650, 0.700]],
	[[0.118, 0.893, 0.615], [0.148, 0.832, 0.670], [0.163, 0.757, 0.698], [0.155, 0.660, 0.670], [0.128, 0.570, 0.600]],
	[[0.150, 0.876, 0.540], [0.190, 0.798, 0.550], [0.208, 0.695, 0.540], [0.202, 0.540, 0.480], [0.160, 0.370, 0.400]],
	[[0.160, 0.850, 0.440], [0.205, 0.765, 0.425], [0.220, 0.648, 0.400], [0.210, 0.450, 0.340], [0.145, 0.245, 0.280]],
	[[0.160, 0.795, 0.340], [0.200, 0.725, 0.285], [0.214, 0.600, 0.225], [0.200, 0.400, 0.150], [0.132, 0.205, 0.100]],
	[[0.165, 0.715, 0.260], [0.186, 0.655, 0.180], [0.190, 0.540, 0.100], [0.174, 0.370, 0.020], [0.118, 0.198, -0.060]],
	[[0.158, 0.620, 0.170], [0.168, 0.550, 0.095], [0.168, 0.460, 0.030], [0.150, 0.340, -0.060], [0.108, 0.205, -0.160]],
]

## Descanso recolhido (para trás, ao longo do quadro) e inclinação da moto apoiada nele.
const STAND_UP := Vector3(1.35, 0, 0)
const PARK_LEAN := -0.17

static var _wheels := SharedCache.new()


class Look:
	var paint: Material
	var paint2: Material
	var black: Material
	var rubber: Material
	var satin: Material
	var alu: Material
	var chrome: Material
	var steel: Material
	var engine: Material
	var seat: Material
	var glass: Material
	var gold: Material


static func _look(color: Color, estilo: String) -> Look:
	var k := Look.new()
	k.paint = Mats.painted(color, 0.22, 0.35, 0.9)
	k.paint2 = Mats.painted(color.darkened(0.55) if color.get_luminance() > 0.18 else Color(0.32, 0.33, 0.35), 0.32, 0.4, 0.6)
	k.black = Mats.painted(Color(0.045, 0.045, 0.05), 0.55)
	k.rubber = Mats.painted(Color(0.035, 0.035, 0.037), 0.92)
	k.satin = Mats.painted(Color(0.09, 0.09, 0.095), 0.38, 0.5)
	k.alu = Mats.painted(Color(0.62, 0.63, 0.65), 0.34, 0.85)
	k.chrome = Mats.painted(Color(0.80, 0.81, 0.83), 0.12, 0.95)
	k.steel = Mats.painted(Color(0.42, 0.42, 0.43), 0.4, 0.85)
	k.engine = Mats.painted(Color(0.30, 0.305, 0.315) if estilo != "esportiva" else Color(0.14, 0.14, 0.15), 0.46, 0.7)
	k.seat = Mats.painted(Color(0.06, 0.058, 0.058) if estilo != "custom" else Color(0.16, 0.09, 0.055), 0.82)
	k.glass = Mats.painted(Color(0.03, 0.035, 0.04), 0.06, 0.3)
	k.gold = Mats.painted(Color(0.62, 0.45, 0.17), 0.3, 0.85)
	return k


# ------------------------------------------------------------------ formas

## Seção em superelipse no plano x/altura, com a altura inclinada `pitch` graus para a frente.
static func _ring(c: Vector3, hw: float, up: float, dn: float, pitch := 0.0, n := 2.5, seg := 20) -> PackedVector3Array:
	var out := PackedVector3Array()
	var u := Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(pitch))
	for i in seg:
		var a := TAU * i / seg
		var ca := cos(a)
		var sa := sin(a)
		var x := signf(ca) * pow(absf(ca), 2.0 / n) * hw
		var y := signf(sa) * pow(absf(sa), 2.0 / n) * (up if sa > 0.0 else dn)
		out.append(c + Vector3(x, 0, 0) + u * y)
	return out


## Casca lisa por seções [z, y, meia largura, para cima, para baixo, inclinação, quadratura].
## Interpola entre as seções dadas (Catmull-Rom) para não aparecer quina.
static func _shell(b: MeshBatch, rows: Array, mat: Material, x := 0.0, seg := 20, sub := 3) -> void:
	var rings: Array = []
	var last := rows.size() - 1
	for i in last:
		for k in sub:
			rings.append(_shell_ring(rows, i, k / float(sub), x, seg))
	rings.append(_shell_ring(rows, last - 1, 1.0, x, seg))
	b.loft(rings, mat, true, true)


static func _shell_ring(rows: Array, i: int, t: float, x: float, seg: int) -> PackedVector3Array:
	var v: Array[float] = []
	var a: Array = rows[maxi(i - 1, 0)]
	var c: Array = rows[i]
	var d: Array = rows[i + 1]
	var e: Array = rows[mini(i + 2, rows.size() - 1)]
	for q in 7:
		var dv: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2.5]
		var f := func(r: Array) -> float: return float(r[q]) if q < r.size() else float(dv[q])
		var lo := minf(f.call(c), f.call(d))
		var hi := maxf(f.call(c), f.call(d))
		var w := cubic_interpolate(f.call(c), f.call(d), f.call(a), f.call(e), t)
		v.append(clampf(w, lo, hi) if q in [0, 2, 3, 4] else w)
	return _ring(Vector3(x, v[1], v[0]), v[2], v[3], v[4], v[5], v[6], seg)


## Curva suave por pontos de controle.
static func _curve(pts: Array, sub := 5) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in pts.size() - 1:
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var c: Vector3 = pts[i]
		var d: Vector3 = pts[i + 1]
		var e: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for k in sub:
			out.append(c.cubic_interpolate(d, a, e, k / float(sub)))
	out.append(pts[-1])
	return out


static func _pipe(b: MeshBatch, pts: Array, r: float, mat: Material, segs := 8, sub := 5) -> void:
	var c := _curve(pts, sub) if pts.size() > 2 else PackedVector3Array(pts)
	var rr := PackedFloat32Array()
	rr.resize(c.size())
	rr.fill(r)
	b.tube(c, rr, mat, Color.WHITE, segs)


static func _rod(b: MeshBatch, a: Vector3, c: Vector3, r: float, mat: Material, segs := 10) -> void:
	b.tube(PackedVector3Array([a, c]), PackedFloat32Array([r, r]), mat, Color.WHITE, segs)
	for e: Vector3 in [a, c]:
		var d := (a - c).normalized() if e == a else (c - a).normalized()
		_disc(b, e, d, r, mat, segs)


static func _disc(b: MeshBatch, c: Vector3, n: Vector3, r: float, mat: Material, segs := 12) -> void:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := n.cross(u)
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		b.tri(c, c + (u * cos(a0) + w * sin(a0)) * r, c + (u * cos(a1) + w * sin(a1)) * r, n, mat)


## Peça torneada no eixo X: perfil [x, raio] da esquerda (+X) para a direita.
static func _lathe(b: MeshBatch, prof: Array, c: Vector3, mat: Material, segs := 28) -> void:
	for k in prof.size() - 1:
		var p: Vector2 = prof[k]
		var q: Vector2 = prof[k + 1]
		if is_equal_approx(p.x, q.x):
			var out := signf(p.x) if p.x != 0.0 else 1.0
			_annulus(b, c + Vector3(p.x, 0, 0), minf(p.y, q.y), maxf(p.y, q.y), (1.0 if p.y < q.y else -1.0) * absf(out), mat, segs)
			continue
		VB._xcyl_at(b, c, p, q, mat, segs)


static func _annulus(b: MeshBatch, c: Vector3, r0: float, r1: float, side: float, mat: Material, segs := 28) -> void:
	var n := Vector3(side, 0, 0)
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var d0 := Vector3(0, cos(a0), sin(a0))
		var d1 := Vector3(0, cos(a1), sin(a1))
		b.quad(c + d0 * r0, c + d1 * r0, c + d1 * r1, c + d0 * r1, n, mat)


# ------------------------------------------------------------------ rodas

## Pneu de moto: perfil redondo de ombro a ombro, com sulcos, sobre aro de liga ou raiado.
static func _wheel(r: float, w: float, rim: String, k: Look, rear: bool) -> Node3D:
	var n := Node3D.new()
	var key := "%.3f|%.3f|%s|%s|%d" % [r, w, rim, rear, k.gold.get_instance_id()]
	var mesh: ArrayMesh = _wheels.read(key)
	if mesh == null:
		mesh = _wheel_mesh(r, w, rim, k, rear)
		mesh = _wheels.store(key, mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	n.add_child(mi)
	return n


static func _wheel_mesh(r: float, w: float, rim: String, k: Look, rear: bool) -> ArrayMesh:
	var b := MeshBatch.new()
	var hw := w * 0.5
	var bead := r - w * (0.78 if rim != "esporte" else 0.56)
	var segs := 40
	# seção do pneu: talão, flanco, ombro e a banda abaulada
	var sec: Array = []
	for i in 13:
		var a := lerpf(-1.0, 1.0, i / 12.0)
		var x := sin(a * 1.62) * hw / sin(1.62) if absf(a) < 0.93 else signf(a) * hw * 0.80
		var y := r - (1.0 - cos(a * 1.42)) * (r - bead) * 1.16
		if absf(a) > 0.99:
			y = bead
		sec.append(Vector2(x, y))
	var rings: Array = []
	for s in segs + 1:
		var an := TAU * s / segs
		var ring := PackedVector3Array()
		for q: Vector2 in sec:
			ring.append(Vector3(q.x, cos(an) * q.y, sin(an) * q.y))
		rings.append(ring)
	var tire := k.rubber
	for s in segs:
		_tire_strip(b, rings[s], rings[s + 1], tire)
	# sulcos em V que acompanham a curva da banda
	var groove := Mats.painted(Color(0.012, 0.012, 0.013), 0.98)
	var cuts := 22 if rim != "trail" else 26
	for s in cuts:
		var a0 := TAU * s / cuts
		for side: float in [-1.0, 1.0]:
			var last := Vector3.ZERO
			for q in 4:
				var u := 0.10 + 0.22 * q
				var rad := r - (1.0 - cos(u * 1.42)) * (r - bead) * 1.16 + 0.0008
				var an := a0 + side * 0.07 + u * 0.16
				var pt := Vector3(side * sin(u * 1.62) * hw / sin(1.62), cos(an) * rad, sin(an) * rad)
				if q > 0:
					var tn := Vector3(0, -sin(an), cos(an)) * (0.0035 if q < 3 else 0.002)
					var nn := Vector3(side * sin(u * 1.4), cos(an) * cos(u * 1.4), sin(an) * cos(u * 1.4)).normalized()
					b.quad(last - tn, last + tn, pt + tn, pt - tn, nn, groove)
				last = pt
	var rx := hw * 0.80
	var metal := k.satin if rim in ["liga", "esporte"] else k.chrome
	# aro: abas dos dois lados e o canal
	_lathe(b, [Vector2(rx + 0.004, bead - 0.020), Vector2(rx + 0.004, bead + 0.006)], Vector3.ZERO, metal, 32)
	VB._xcyl_at(b, Vector3.ZERO, Vector2(rx + 0.004, bead - 0.020), Vector2(-rx - 0.004, bead - 0.020), metal, 32, true)
	_annulus(b, Vector3(-rx - 0.004, 0, 0), bead - 0.020, bead + 0.006, -1.0, metal, 32)
	var hub := 0.045 if not rear else 0.055
	VB._xcyl_at(b, Vector3.ZERO, Vector2(0.055, hub), Vector2(-0.055, hub), metal, 20)
	_annulus(b, Vector3(0.055, 0, 0), 0.0, hub, 1.0, metal, 20)
	_annulus(b, Vector3(-0.055, 0, 0), 0.0, hub, -1.0, metal, 20)
	var ri := bead - 0.018
	match rim:
		"raios":
			for q in 36:
				var a := TAU * q / 36.0
				var sd := 1.0 if q % 2 == 0 else -1.0
				var tw := (0.42 if (q / 2) % 2 == 0 else -0.42)
				var p0 := Vector3(sd * 0.045, cos(a + tw) * hub, sin(a + tw) * hub)
				var p1 := Vector3(sd * 0.006, cos(a) * ri, sin(a) * ri)
				b.tube(PackedVector3Array([p0, p1]), PackedFloat32Array([0.0019, 0.0019]), k.chrome, Color.WHITE, 4)
		"esporte":
			for q in 5:
				for d: float in [-0.16, 0.16]:
					var a := TAU * q / 5.0
					_arm_spoke(b, a + d * 0.55, a + d, hub * 0.9, ri, 0.013, 0.024, metal)
		_:
			for q in 6:
				var a := TAU * q / 6.0
				_arm_spoke(b, a, a + 0.10, hub * 0.9, ri, 0.020, 0.024, metal)
	# disco de freio (esquerda na frente, direita atrás) com furos e aranha; coroa na traseira
	var dx := 0.074
	var dr := 0.132 if not rear else 0.105
	var sides: Array = [1.0] if not rear else [-1.0]
	if rim == "esporte" and not rear:
		sides = [1.0, -1.0]
		dr = 0.155
	for sd: float in sides:
		_annulus(b, Vector3(sd * (dx + 0.0025), 0, 0), dr * 0.68, dr, sd, k.steel, 28)
		_annulus(b, Vector3(sd * (dx - 0.0025), 0, 0), dr * 0.68, dr, -sd, k.steel, 28)
		VB._xcyl_at(b, Vector3.ZERO, Vector2(sd * dx + 0.0025, dr), Vector2(sd * dx - 0.0025, dr), k.steel, 28)
		for q in 5:
			var a := TAU * q / 5.0
			var d := Vector3(0, cos(a), sin(a))
			_rod(b, Vector3(sd * 0.055, 0, 0) + d * hub * 0.8, Vector3(sd * dx, 0, 0) + d * dr * 0.72, 0.006, k.black, 6)
		for q in 20:
			var a := TAU * q / 20.0
			var rr := dr * (0.79 if q % 2 == 0 else 0.90)
			_disc(b, Vector3(sd * (dx + 0.0031), cos(a) * rr, sin(a) * rr), Vector3(sd, 0, 0), 0.0035, k.black, 6)
	if rear:
		_annulus(b, Vector3(0.078, 0, 0), hub * 0.8, 0.098, 1.0, k.steel, 32)
		_annulus(b, Vector3(0.073, 0, 0), hub * 0.8, 0.098, -1.0, k.steel, 32)
		for q in 40:
			var a := TAU * q / 40.0
			b.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(0.0755, cos(a) * 0.100, sin(a) * 0.100)), Vector3(0.005, 0.008, 0.008), k.steel)
	return b.commit(null, true)


static func _tire_strip(b: MeshBatch, r0: PackedVector3Array, r1: PackedVector3Array, mat: Material) -> void:
	# Um gomo do pneu com normal própria em cada vértice (perfil redondo e liso).
	b.loft([r0, r1], mat, false)


static func _arm_spoke(b: MeshBatch, a0: float, a1: float, r0: float, r1: float, w: float, d: float, mat: Material) -> void:
	var p0 := Vector3(0, cos(a0), sin(a0))
	var p1 := Vector3(0, cos(a1), sin(a1))
	var rings: Array = []
	for t: float in [0.0, 0.35, 0.8, 1.0]:
		var rr := lerpf(r0, r1, t)
		var dir := p0.lerp(p1, t).normalized()
		var tg := Vector3.RIGHT.cross(dir)
		var hw := w * (1.25 - 0.55 * sin(t * PI) + 0.25 * t)
		var hd := d * lerpf(1.25, 0.75, t)
		var ring := PackedVector3Array()
		for q in 10:
			var an := TAU * q / 10.0
			ring.append(dir * rr + tg * cos(an) * hw + Vector3.RIGHT * sin(an) * hd)
		rings.append(ring)
	b.loft(rings, mat, true, false)


# ------------------------------------------------------------------ montagem

static func build(p: VehicleBuilder.Parts, b: MeshBatch, def: Dictionary, color: Color) -> void:
	var estilo := String(def.get("estilo", "rua"))
	if not STYLES.has(estilo):
		estilo = "rua"
	var g: Dictionary = STYLES[estilo]
	var k := _look(color, estilo)
	var rf: float = g.rf
	var rr: float = g.rr
	var zf: float = g.zf
	var zr: float = g.zr
	var rake := deg_to_rad(float(g.rake))
	var axis := Vector3(0, cos(rake), -sin(rake))       # eixo da direção (para cima e para trás)
	var head := Vector3(0, rf, zf) + axis * _head_len(estilo)
	p.wheel_r = rr
	p.steer_axis = axis
	_front(p, k, g, estilo, head, axis)
	_rear(p, k, g, estilo)
	_frame(b, k, g, estilo, head, axis)
	if estilo == "scooter":
		_scooter_body(p, b, k, g)
	else:
		_engine(b, k, g, estilo)
		_exhaust(b, k, g, estilo)
		_body(p, b, k, g, estilo, head, def)
	_stand(p, k)
	_seats(p, g, estilo, def, head, axis)


static func _head_len(estilo: String) -> float:
	return {"trail": 0.70, "scooter": 0.60, "policia": 0.68, "esportiva": 0.58, "custom": 0.72}.get(estilo, 0.64)


static func _node(p: VehicleBuilder.Parts, mb: MeshBatch, parent: Node3D, node_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	mi.mesh = mb.commit(null, true)
	parent.add_child(mi)
	return mi


static func _front(p: VehicleBuilder.Parts, k: Look, g: Dictionary, estilo: String, head: Vector3, axis: Vector3) -> void:
	var rf: float = g.rf
	var axle := Vector3(0, rf, float(g.zf))
	var inv := estilo in ["esportiva"]
	var fx := 0.098 if estilo != "scooter" else 0.092
	if estilo in ["esportiva", "policia", "custom"]:
		fx = 0.112
	var stan := k.gold if inv else k.chrome
	# --- anda com a roda: bengalas de baixo, para-lama, pinça
	var holder := Node3D.new()
	holder.position = axle
	var w := _wheel(rf, float(g.wf), String(g.rim), k, false)
	holder.add_child(w)
	var lb := MeshBatch.new()
	var low := axis * 0.34
	for s: float in [-1.0, 1.0]:
		var o := Vector3(s * fx, 0, 0)
		var slider := k.satin if estilo != "custom" else k.chrome
		if inv:
			_rod(lb, o + axis * 0.02, o + axis * 0.30, 0.018, k.chrome, 12)
			lb.rbox(Transform3D(Basis(Vector3.RIGHT, -acos(axis.y)), o + axis * 0.02), Vector3(0.045, 0.085, 0.055), 0.014, k.satin)
		else:
			lb.tube(PackedVector3Array([o - axis * 0.03, o, o + axis * 0.04, o + low]), PackedFloat32Array([0.018, 0.025, 0.023, 0.024]), slider, Color.WHITE, 14)
			_disc(lb, o - axis * 0.03, -axis, 0.018, slider, 12)
			_rod(lb, o + low, o + low + axis * 0.014, 0.027, k.black, 14)       # retentor
	_rod(lb, Vector3(fx + 0.022, 0, 0), Vector3(-fx - 0.022, 0, 0), 0.011, k.steel, 10)
	for s: float in [-1.0, 1.0]:
		_rod(lb, Vector3(s * (fx + 0.018), 0, 0), Vector3(s * (fx + 0.030), 0, 0), 0.016, k.steel, 6)
	# pinça de freio no disco, atrás da bengala
	for s: float in ([1.0, -1.0] if inv else [1.0]):
		var c := Vector3(s * 0.078, 0.085, -0.095) if estilo != "scooter" else Vector3(s * 0.076, 0.08, -0.08)
		lb.rbox(Transform3D(Basis(Vector3.RIGHT, 0.75), c), Vector3(0.050, 0.095, 0.052), 0.014, k.gold if inv else k.black)
		_pipe(lb, [c + Vector3(0, 0.04, 0), o_hose(s, fx) + axis * 0.22, o_hose(s, fx) + axis * 0.36], 0.0045, k.rubber, 6)
	_front_fender(lb, k, g, estilo, fx, axis)
	_node(p, lb, holder)
	p.root.add_child(holder)
	p.wheels.append(w)
	p.front_wheels.append(holder)
	# --- vira com o guidão: bengalas de cima, mesas, farol, painel, comandos
	var bars := Node3D.new()
	bars.name = "guidao"
	bars.position = head
	var gb := MeshBatch.new()
	var down := axle - head
	for s: float in [-1.0, 1.0]:
		var o := Vector3(s * fx, 0, 0)
		if inv:
			_rod(gb, o + axis * 0.03, o + down + axis * 0.24, 0.0265, stan, 14)
		else:
			_rod(gb, o + axis * 0.03, o + down + axis * 0.26, 0.0175, stan, 12)
	var tilt := Basis(Vector3.RIGHT, -acos(axis.y))
	for t: float in [0.0, -0.17]:
		gb.rbox(Transform3D(tilt, axis * t), Vector3(fx * 2.0 + 0.062, 0.030, 0.062), 0.013, k.satin if estilo != "custom" else k.chrome)
	_rod(gb, axis * 0.018, axis * 0.026, 0.017, k.chrome, 6)
	if estilo == "trail":
		for s: float in [-1.0, 1.0]:     # sanfona das bengalas
			for q in 7:
				var c := Vector3(s * fx, 0, 0) + down + axis * (0.35 + q * 0.018)
				gb.tube(PackedVector3Array([c, c + axis * 0.009, c + axis * 0.018]), PackedFloat32Array([0.023, 0.029, 0.023]), k.black, Color.WHITE, 12)
	_controls(p, gb, k, g, estilo, head)
	_headlight(p, gb, k, g, estilo, bars)
	_node(p, gb, bars)
	p.root.add_child(bars)
	p.bars = bars


static func o_hose(s: float, fx: float) -> Vector3:
	return Vector3(s * (fx + 0.004), 0, -0.034)


## Para-lama colado no pneu (ou alto, na trail).
static func _front_fender(lb: MeshBatch, k: Look, g: Dictionary, estilo: String, fx: float, axis: Vector3) -> void:
	var rf: float = g.rf
	var hw := float(g.wf) * 0.5 + 0.016
	var from := -0.42
	var to := 1.25
	var rad := rf + 0.018
	if estilo == "trail":
		return      # o para-lama alto vira com a mesa do garfo (ver _headlight)
	if estilo == "custom":
		from = -0.95
		to = 1.45
		rad = rf + 0.022
		hw += 0.012
	_fender(lb, Vector3.ZERO, rad, hw, from, to, k.paint)
	for s: float in [-1.0, 1.0]:
		for a: float in [0.18, 0.72]:
			var d := Vector3(0, cos(a), -sin(a))
			_rod(lb, Vector3(s * hw * 0.96, 0, 0) + d * (rad - 0.004), Vector3(s * fx, 0, 0) + axis * (0.20 if a > 0.4 else 0.26), 0.0055, k.satin, 6)


## Para-lama com aba dos lados: `from`/`to` em rad a partir do alto da roda, positivo para trás.
static func _fender(b: MeshBatch, c: Vector3, rad: float, hw: float, from: float, to: float, mat: Material, inner := true) -> void:
	var n := 18
	var outer: Array = []
	var under: Array = []
	for i in n + 1:
		var t := i / float(n)
		var a := lerpf(from, to, t)
		var d := Vector3(0, cos(a), -sin(a))
		var side := Vector3.RIGHT
		var edge := 0.35 + 0.65 * smoothstep(0.0, 0.16, t) * smoothstep(0.0, 0.12, 1.0 - t)
		var ro := PackedVector3Array()
		var ru := PackedVector3Array()
		for q in 11:
			var u := lerpf(-1.0, 1.0, q / 10.0)
			var x := sin(u * 1.45) / sin(1.45) * hw * (0.72 + 0.28 * edge)
			var h := rad + 0.012 * cos(u * 1.5) - pow(absf(u), 3.0) * 0.034 * edge
			ro.append(c + side * x + d * h)
			ru.append(c + side * x * 0.97 + d * (h - 0.004))
		outer.append(ro)
		under.append(ru)
	b.loft(outer, mat, false)
	for i in n:
		var a := lerpf(from, to, (i + 0.5) / n)
		var d := Vector3(0, cos(a), -sin(a))
		if inner:
			b.loft([under[i], under[i + 1]], Mats.painted(Color(0.03, 0.03, 0.033), 0.9), false, false, Color.WHITE, [], -d)


static func _controls(p: VehicleBuilder.Parts, gb: MeshBatch, k: Look, g: Dictionary, estilo: String, head: Vector3) -> void:
	var grip: Vector3 = g.grip
	var gy := grip.y - head.y
	var gz := grip.z - head.z
	var bar := k.satin if estilo in ["esportiva", "scooter", "policia"] else k.chrome
	var gx := grip.x
	for s: float in [-1.0, 1.0]:
		var inner := Vector3(s * (gx - 0.115), gy + 0.006, gz + 0.012)
		var outer := Vector3(s * gx + s * 0.06, gy - 0.008, gz - 0.030)
		match estilo:
			"esportiva":
				var clamp_p := Vector3(s * 0.112, -0.035, 0.0)
				_rod(gb, clamp_p + Vector3(0, -0.02, 0), clamp_p + Vector3(0, 0.022, 0), 0.033, k.satin, 14)
				_rod(gb, clamp_p, inner, 0.012, k.satin, 10)
			"custom":
				_pipe(gb, [Vector3(s * 0.045, 0.02, -0.01), Vector3(s * 0.055, gy * 0.62, gz * 0.35), Vector3(s * 0.16, gy + 0.01, gz * 0.55), inner], 0.0125, bar, 10)
			"trail":
				_pipe(gb, [Vector3(0, 0.055, 0.0), Vector3(s * 0.075, 0.056, 0.0), Vector3(s * 0.17, gy * 0.80, gz * 0.35), inner], 0.013, bar, 10)
			"scooter":
				_pipe(gb, [Vector3(0, gy * 0.75, gz + 0.03), Vector3(s * 0.10, gy * 0.92, gz + 0.03), inner], 0.012, bar, 10)
			_:
				_pipe(gb, [Vector3(0, 0.050, -0.005), Vector3(s * 0.06, 0.052, -0.006), Vector3(s * 0.145, gy * 0.86, gz * 0.45), inner], 0.0115, bar, 10)
		_rod(gb, inner, outer, 0.011, bar, 8)
		# manopla com estrias, contrapeso, caixa de comandos
		var dir := (outer - inner).normalized()
		var g0 := inner + dir * 0.045
		for q in 9:
			var c0 := g0 + dir * (q * 0.0135)
			gb.tube(PackedVector3Array([c0, c0 + dir * 0.003, c0 + dir * 0.0105, c0 + dir * 0.0135]), PackedFloat32Array([0.0150, 0.0172, 0.0172, 0.0150]), k.rubber, Color.WHITE, 10)
		_rod(gb, g0 - dir * 0.006, g0, 0.024, k.rubber, 12)
		_rod(gb, outer, outer + dir * 0.022, 0.0165, k.alu if estilo != "entrega" else k.black, 12)
		gb.rbox(Transform3D(Basis(Vector3.UP, s * -0.2), inner + dir * 0.018 + Vector3(0, 0.002, 0.004)), Vector3(0.045, 0.044, 0.050), 0.012, k.black)
		gb.rbox(Transform3D(Basis.IDENTITY, inner + dir * 0.018 + Vector3(0, 0.012, -0.024)), Vector3(0.020, 0.010, 0.008), 0.003, Mats.painted(Color(0.6, 0.1, 0.08) if s < 0.0 else Color(0.55, 0.55, 0.57), 0.5))
		# manete (embreagem ou freio) e reservatório do freio à direita
		var piv := inner + dir * 0.008 + Vector3(0, -0.004, 0.034)
		_rod(gb, inner + dir * 0.005 + Vector3(0, 0, 0.012), piv, 0.009, k.black, 8)
		gb.tube(_curve([piv, piv + dir * 0.05 + Vector3(0, -0.004, 0.030), piv + dir * 0.115 + Vector3(0, -0.006, 0.026), piv + dir * 0.165 + Vector3(0, -0.006, 0.016)], 4), _taper(13, 0.0085, 0.0055), k.alu if estilo != "esportiva" else k.black, Color.WHITE, 8)
		if s < 0.0 or estilo in ["scooter", "esportiva", "policia"]:
			gb.rbox(Transform3D(Basis(Vector3.RIGHT, -0.12), inner + Vector3(s * -0.012, 0.030, 0.030)), Vector3(0.056, 0.032, 0.040), 0.009, k.black)
			gb.box_at(inner + Vector3(s * -0.012, 0.0475, 0.030), Vector3(0.050, 0.003, 0.034), k.satin)
		# cabos até a mesa
		_pipe(gb, [piv + Vector3(0, 0, 0.006), piv + Vector3(-s * 0.06, 0.02, 0.055), Vector3(s * 0.07, 0.03, 0.10), Vector3(s * 0.05, -0.10, 0.06)], 0.0038, k.rubber, 6)
		_mirror(gb, k, estilo, s, inner + dir * 0.012 + Vector3(0, 0.018, 0.006))


static func _taper(n: int, a: float, c: float) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for i in n:
		o.append(lerpf(a, c, i / float(n - 1)))
	return o


static func _mirror(gb: MeshBatch, k: Look, estilo: String, s: float, at: Vector3) -> void:
	if estilo == "esportiva":
		return      # fica na carenagem
	var top := at + Vector3(s * 0.085, 0.165 if estilo != "custom" else 0.12, -0.015)
	_pipe(gb, [at, at + Vector3(s * 0.012, 0.06, 0.018), at + Vector3(s * 0.055, 0.125 if estilo != "custom" else 0.09, 0.006), top], 0.0048, k.black if estilo != "custom" else k.chrome, 8)
	var hw := 0.062 if estilo != "custom" else 0.052
	var hh := 0.040 if estilo in ["rua", "scooter", "policia"] else 0.048
	var shell := k.black if estilo != "custom" else k.chrome
	gb.sphere(Transform3D(Basis(Vector3.UP, s * 0.10), top), Vector3(hw, hh, 0.026), shell, Color.WHITE, 8, 18)
	var face := PackedVector3Array()
	var c := top + Vector3(0, 0, -0.0268)
	for i in 20:
		var a := TAU * i / 20.0
		var x := signf(cos(a)) * pow(absf(cos(a)), 0.8) * hw * 0.94
		var y := signf(sin(a)) * pow(absf(sin(a)), 0.8) * hh * 0.92
		face.append(c + Vector3(x, y, 0))
	var mir := Mats.painted(Color(0.55, 0.60, 0.66), 0.03, 0.95)
	var back: PackedVector3Array = []
	for q in face:
		back.append(top + (q - c) * 1.06 + Vector3(0, 0, -0.010))
	gb.loft([back, face], shell, true, false)
	for i in 20:
		gb.tri(c, face[i], face[(i + 1) % 20], Vector3(0, 0, -1), mir)


static func _blink_stalk(b: MeshBatch, k: Look, s: float, at: Vector3, front: bool) -> void:
	_rod(b, at, at + Vector3(s * 0.045, 0, 0), 0.007, k.rubber, 8)
	var c := at + Vector3(s * 0.070, 0, 0)
	b.sphere(Transform3D(Basis.IDENTITY, c), Vector3(0.030, 0.021, 0.024), k.black, Color.WHITE, 6, 12)
	b.sphere(Transform3D(Basis.IDENTITY, c + Vector3(0, 0, 0.007 if front else -0.007)), Vector3(0.028, 0.019, 0.022), VehicleBuilder.blinker(s), Color.WHITE, 6, 12)


static func _headlight(p: VehicleBuilder.Parts, gb: MeshBatch, k: Look, g: Dictionary, estilo: String, bars: Node3D) -> void:
	match estilo:
		"esportiva":
			_dash(gb, k, Vector3(0, 0.045, 0.115), 0.34, 0.13, 0.075)
		"scooter":
			# capa do guidão com painel
			_shell(gb, [[0.135, 0.105, 0.05, 0.02, 0.05], [0.115, 0.135, 0.13, 0.055, 0.09], [0.04, 0.175, 0.17, 0.055, 0.10], [-0.04, 0.200, 0.15, 0.040, 0.08], [-0.08, 0.200, 0.10, 0.025, 0.05]], k.paint)
			_dash(gb, k, Vector3(0, 0.232, 0.012), 0.45, 0.17, 0.085)
		"trail":
			# para-lama alto, placa de número com farol, painel digital
			var rows: Array = []
			for i in 9:
				var t := i / 8.0
				rows.append([lerpf(0.52, -0.02, t), -0.27 + 0.10 * sin(t * 2.4) - 0.02 * (1.0 - t), 0.03 + 0.055 * sin(clampf(t * 1.7 + 0.25, 0.0, 1.6)), 0.020, 0.004, 0.0, 2.2])
			_shell(gb, rows, k.paint)
			_shell(gb, [[0.205, -0.06, 0.055, 0.075, 0.06, -12.0], [0.19, -0.04, 0.095, 0.13, 0.10, -12.0, 3.2], [0.14, -0.03, 0.11, 0.15, 0.11, -12.0, 3.2], [0.08, -0.03, 0.10, 0.13, 0.10, -8.0]], k.paint)
			_lens(gb, k, Vector3(0, -0.055, 0.196), 0.068, 0.048, p.head_mat, -0.16)
			_dash(gb, k, Vector3(0, 0.085, 0.085), 0.42, 0.11, 0.075)
			for s: float in [-1.0, 1.0]:
				_blink_stalk(gb, k, s, Vector3(s * 0.085, -0.09, 0.10), true)
				# protetor de mão
				var gp: Vector3 = (g.grip as Vector3) - bars.position
				_shell(gb, [[gp.z + 0.088, gp.y, 0.030, 0.035, 0.03], [gp.z + 0.080, gp.y, 0.095, 0.050, 0.045, 0.0, 3.0], [gp.z + 0.060, gp.y, 0.105, 0.052, 0.045, 0.0, 3.0]], k.paint2, s * gp.x, 16)
				_rod(gb, Vector3(s * (gp.x + 0.075), gp.y, gp.z - 0.03), Vector3(s * (gp.x + 0.085), gp.y, gp.z + 0.066), 0.007, k.black, 8)
		"custom":
			# farol redondo cromado com aba
			var c := Vector3(0, -0.10, 0.20)
			gb.sphere(Transform3D(Basis.IDENTITY, c), Vector3(0.098, 0.098, 0.105), k.chrome, Color.WHITE, 12, 24)
			_lens(gb, k, c + Vector3(0, 0, 0.088), 0.084, 0.084, p.head_mat, 0.0)
			_rod(gb, Vector3(0, -0.02, 0.05), c + Vector3(0, 0.07, -0.02), 0.012, k.chrome)
			for s: float in [-1.0, 1.0]:
				_blink_stalk(gb, k, s, Vector3(s * 0.115, -0.13, 0.10), true)
		"policia":
			# carenagem alta com para-brisa e luzes vermelha e azul
			_shell(gb, [[0.34, -0.12, 0.06, 0.06, 0.07, 0.0, 2.6], [0.31, -0.10, 0.16, 0.12, 0.12, 0.0, 2.8], [0.22, -0.07, 0.24, 0.16, 0.14, 0.0, 2.8], [0.10, -0.04, 0.27, 0.14, 0.13, 0.0, 2.8], [0.06, -0.03, 0.26, 0.12, 0.12, 0.0, 2.8]], k.paint)
			_lens(gb, k, Vector3(0, -0.105, 0.338), 0.105, 0.058, p.head_mat, 0.0)
			_windscreen(bars, 0.24, 0.40, Vector3(0, 0.055, 0.225), -0.42)
			_dash(gb, k, Vector3(0, 0.075, 0.075), 0.5, 0.24, 0.10)
			for s: float in [-1.0, 1.0]:
				_blink_stalk(gb, k, s, Vector3(s * 0.225, -0.10, 0.23), true)
		_:
			# farol facetado com carenagem pequena e painel digital
			_shell(gb, [[0.225, -0.085, 0.045, 0.045, 0.045, 0.0, 2.6], [0.205, -0.075, 0.095, 0.080, 0.070, 0.0, 3.0], [0.145, -0.060, 0.112, 0.100, 0.082, 0.0, 3.0], [0.060, -0.045, 0.090, 0.085, 0.070]], k.paint if estilo == "rua" else k.black)
			_lens(gb, k, Vector3(0, -0.080, 0.214), 0.078, 0.052, p.head_mat, -0.08)
			_shell(gb, [[0.185, 0.025, 0.045, 0.016, 0.01, -30.0], [0.135, 0.075, 0.075, 0.018, 0.01, -30.0], [0.085, 0.115, 0.062, 0.012, 0.01, -30.0]], k.satin)
			_dash(gb, k, Vector3(0, 0.075, 0.060), 0.5, 0.135, 0.070)
			for s: float in [-1.0, 1.0]:
				_blink_stalk(gb, k, s, Vector3(s * 0.095, -0.105, 0.115), true)


## Lente do farol: refletor claro, lente que acende e o contorno.
static func _lens(b: MeshBatch, k: Look, c: Vector3, hw: float, hh: float, mat: Material, pitch := 0.0) -> void:
	var xf := Transform3D(Basis(Vector3.RIGHT, pitch), c)
	b.sphere(xf, Vector3(hw * 1.10, hh * 1.14, 0.020), k.black, Color.WHITE, 8, 24)
	b.sphere(xf.translated_local(Vector3(0, 0, 0.007)), Vector3(hw, hh, 0.021), mat, Color.WHITE, 8, 24)


static func _dash(b: MeshBatch, k: Look, c: Vector3, tilt: float, w: float, h: float) -> void:
	# painel virado para o piloto: caixa, tela e luzes-espia
	var xf := Transform3D(Basis(Vector3.RIGHT, tilt), c)
	b.rbox(xf, Vector3(w, 0.030, h), 0.012, k.black)
	b.box(xf.translated_local(Vector3(0, 0.0158, 0)), Vector3(w * 0.80, 0.002, h * 0.72), k.glass)
	b.box(xf.translated_local(Vector3(0, 0.0172, 0.0)), Vector3(w * 0.42, 0.001, h * 0.40), Mats.emissive(Color(0.75, 0.86, 0.95), 0.5))
	for q in 3:
		b.box(xf.translated_local(Vector3((q - 1) * w * 0.10, 0.0172, h * 0.28)), Vector3(0.007, 0.001, 0.005), Mats.emissive([Color(0.2, 0.9, 0.3), Color(0.95, 0.6, 0.1), Color(0.2, 0.45, 1.0)][q], 0.6))


static func _windscreen(parent: Node3D, hw: float, h: float, at: Vector3, tilt: float) -> void:
	var gbx := MeshBatch.new()
	var glass := Mats.glass(Color(0.62, 0.70, 0.74), 0.24)
	var rows: Array = []
	for i in 9:
		var t := i / 8.0
		var row := PackedVector3Array()
		for q in 13:
			var u := lerpf(-1.0, 1.0, q / 12.0)
			var ww := hw * (1.0 - 0.45 * t * t)
			var y := h * t * (1.0 - 0.16 * u * u)
			row.append(at + Vector3(u * ww, y * cos(tilt), y * sin(tilt) - u * u * 0.09))
		rows.append(row)
	gbx.loft(rows, glass, false, false, Color.WHITE, [], Vector3(0, 0, 1))
	var mi := MeshInstance3D.new()
	mi.name = "para_brisa"
	mi.mesh = gbx.commit(null, true)
	parent.add_child(mi)


static func _rear(p: VehicleBuilder.Parts, k: Look, g: Dictionary, estilo: String) -> void:
	var rr: float = g.rr
	var zr: float = g.zr
	var holder := Node3D.new()
	holder.position = Vector3(0, rr, zr)
	var w := _wheel(rr, float(g.wr), String(g.rim), k, true)
	holder.add_child(w)
	var b := MeshBatch.new()
	var hw := float(g.wr) * 0.5
	var ax := maxf(hw + 0.036, 0.105)
	var arm := k.alu if estilo == "esportiva" else (k.satin if estilo != "custom" else k.chrome)
	var pivot := Vector3(0, 0.055, -zr - 0.12)
	_rod(b, Vector3(ax + 0.018, 0, 0), Vector3(-ax - 0.018, 0, 0), 0.010, k.steel, 10)
	if estilo == "scooter":
		# motor e câmbio CVT formam a balança do lado esquerdo
		_shell(b, [[0.42, 0.03, 0.045, 0.085, 0.075, 0.0, 3.0], [0.34, 0.03, 0.055, 0.105, 0.09, 0.0, 3.0], [0.10, 0.01, 0.052, 0.085, 0.08, 0.0, 3.0], [-0.04, 0.0, 0.050, 0.080, 0.075, 0.0, 3.0], [-0.09, 0.0, 0.035, 0.04, 0.04, 0.0, 3.0]], k.engine, ax + 0.025, 18)
		for q in 3:
			_lathe(b, [Vector2(ax + 0.079, 0.0), Vector2(ax + 0.079, 0.030 - q * 0.008), Vector2(ax + 0.074, 0.034 - q * 0.008)], Vector3(0, 0.03 - q * 0.004, 0.32 - q * 0.17), k.satin, 18)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0.36)), Vector3(ax * 2.0, 0.17, 0.16), 0.04, k.engine)
		# escapamento da direita
		_shell(b, [[0.22, -0.01, 0.022, 0.025, 0.025], [0.16, 0.0, 0.048, 0.055, 0.055, 0.0, 2.3], [-0.16, 0.055, 0.052, 0.062, 0.062, 0.0, 2.3], [-0.22, 0.066, 0.040, 0.048, 0.048]], k.satin, -ax - 0.045, 18)
		_shell(b, [[0.13, 0.012, 0.018, 0.040, 0.032, 0.0, 3.0], [-0.13, 0.058, 0.018, 0.044, 0.034, 0.0, 3.0]], k.alu, -ax - 0.088, 14)
		_disc(b, Vector3(-ax - 0.045, 0.066, -0.221), Vector3(0, 0, -1), 0.018, k.rubber)
	else:
		for s: float in [-1.0, 1.0]:
			var o := Vector3(s * ax, 0, 0)
			var rows: Array = [[-0.055, 0.0, 0.012, 0.020, 0.020, 0.0, 3.2], [0.03, 0.002, 0.014, 0.026, 0.026, 0.0, 3.2], [pivot.z * 0.6, 0.035, 0.016, 0.028, 0.030, 0.0, 3.2], [pivot.z, pivot.y, 0.018, 0.026, 0.026, 0.0, 3.2]]
			_shell(b, rows, arm, o.x, 14)
			b.box_at(o + Vector3(s * 0.014, 0, -0.012), Vector3(0.004, 0.018, 0.055), k.steel)       # esticador
			_rod(b, o + Vector3(s * 0.012, 0, 0), o + Vector3(s * 0.024, 0, 0), 0.015, k.steel, 6)
		_rod(b, Vector3(ax, 0.036, pivot.z * 0.62), Vector3(-ax, 0.036, pivot.z * 0.62), 0.017, arm, 10)
		# corrente (elos) da coroa até o pinhão e a capa por cima
		var cx := ax - 0.030
		var fs := Vector3(cx, 0.045, pivot.z + 0.07)
		var n := 34
		for run in 2:
			var up := 1.0 if run == 0 else -1.0
			for q in n:
				var t := (q + 0.5) / n
				var c := Vector3(cx, lerpf(0.100 * up, fs.y + 0.036 * up, t) - (0.012 * sin(t * PI) if run == 1 else 0.0), lerpf(0.0, fs.z, t))
				b.box(Transform3D(Basis(Vector3.RIGHT, -atan2(fs.y + 0.036 * up - 0.100 * up, fs.z)), c), Vector3(0.011 if q % 2 == 0 else 0.007, 0.0085, fs.z / n * 0.92), k.steel if q % 2 == 0 else k.black)
		_shell(b, [[-0.04, 0.105, 0.012, 0.018, 0.010, 0.0, 3.0], [0.08, 0.120, 0.014, 0.018, 0.016, 0.0, 3.0], [fs.z - 0.05, 0.100, 0.014, 0.014, 0.016, 0.0, 3.0]], k.black if estilo != "custom" else k.chrome, cx + 0.004, 12)
		# pinça traseira
		b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(-0.078, 0.075, 0.075)), Vector3(0.046, 0.075, 0.048), 0.012, k.black)
	_node(p, b, holder)
	p.root.add_child(holder)
	p.wheels.append(w)


static func _frame(b: MeshBatch, k: Look, g: Dictionary, estilo: String, head: Vector3, axis: Vector3) -> void:
	var zr: float = g.zr
	var rr: float = g.rr
	var piv := Vector3(0, rr + 0.055, -0.12)
	var fm := k.satin if estilo != "esportiva" else k.alu
	_rod(b, head - axis * 0.150, head - axis * 0.022, 0.034, fm, 16)
	var seat: Vector2 = g.seat
	if estilo == "scooter":
		_pipe(b, [head - axis * 0.12, Vector3(0, 0.42, head.z + 0.04), Vector3(0, 0.27, 0.24), Vector3(0, 0.27, -0.05), Vector3(0, 0.50, -0.30)], 0.028, k.black, 10)
		return
	var low := Vector3(0, 0.20, 0.14)
	if estilo == "esportiva":
		# duas longarinas de alumínio
		for s: float in [-1.0, 1.0]:
			_shell(b, [[head.z - 0.04, head.y - 0.10, 0.020, 0.050, 0.055, 0.0, 3.4], [0.22, 0.70, 0.022, 0.060, 0.065, 0.0, 3.4], [0.0, 0.58, 0.022, 0.055, 0.070, 0.0, 3.4], [-0.14, 0.42, 0.022, 0.045, 0.075, 0.0, 3.4]], fm, s * 0.115, 16)
	else:
		_pipe(b, [head - axis * 0.05, head + Vector3(0, -0.07, -0.20), Vector3(0, seat.x - 0.13, seat.y + 0.14), piv + Vector3(0, 0.03, 0)], 0.021, fm, 10)
		for s: float in [-1.0, 1.0]:
			_pipe(b, [head - axis * 0.13, Vector3(s * 0.055, 0.52, head.z - 0.10), low + Vector3(s * 0.085, 0.0, 0.06), low + Vector3(s * 0.090, 0.0, -0.16), piv + Vector3(s * 0.085, -0.02, 0.0)], 0.0145, fm, 8)
	# rabeta: trilhos do banco e tirantes; amortecedores
	for s: float in [-1.0, 1.0]:
		var tail := Vector3(s * 0.085, seat.x - 0.075, zr + 0.02)
		_pipe(b, [Vector3(s * 0.03, seat.x - 0.12, 0.05), Vector3(s * 0.085, seat.x - 0.115, -0.15), tail], 0.011, k.satin, 8)
		_rod(b, piv + Vector3(s * 0.085, 0.06, -0.01), Vector3(s * 0.085, seat.x - 0.105, zr * 0.62), 0.010, k.satin, 8)
		if estilo in ["rua", "entrega", "custom"]:
			_shock(b, k, Vector3(s * maxf(float(g.wr) * 0.5 + 0.052, 0.120), rr + 0.015, zr + 0.045), Vector3(s * 0.112, seat.x - 0.120, zr + 0.21), k.black if estilo != "custom" else k.chrome)
	if not estilo in ["rua", "entrega", "custom"]:
		_shock(b, k, piv + Vector3(0, 0.0, -0.05), Vector3(0, seat.x - 0.14, -0.05), k.gold)
	# pedaleiras do piloto e do garupa, pedais de câmbio e freio
	var peg: Vector3 = g.peg
	for s: float in [-1.0, 1.0]:
		var o := Vector3(s * (peg.x - 0.095), peg.y, peg.z)
		_rod(b, o, Vector3(s * (peg.x + 0.045), peg.y, peg.z), 0.012, k.rubber if estilo != "trail" else k.steel, 10)
		b.rbox(Transform3D(Basis.IDENTITY, o + Vector3(-s * 0.008, 0.02, 0)), Vector3(0.018, 0.085, 0.050), 0.008, k.satin if estilo != "esportiva" else k.alu)
		_rod(b, o + Vector3(-s * 0.01, 0.03, 0), Vector3(s * 0.085, clampf(peg.y + 0.03, 0.26, 0.42), clampf(peg.z, -0.14, 0.30)), 0.011, fm, 8)
		var tip := Vector3(s * (peg.x - 0.02), peg.y - 0.012, peg.z + 0.155)
		_pipe(b, [Vector3(s * (peg.x - 0.085), peg.y - 0.018, peg.z + 0.02), Vector3(s * (peg.x - 0.07), peg.y - 0.03, peg.z + 0.10), tip + Vector3(-s * 0.03, 0, 0)], 0.006, k.steel, 6)
		_rod(b, tip + Vector3(-s * 0.03, 0, 0), tip + Vector3(s * 0.022, 0, 0), 0.0095 if s > 0.0 else 0.012, k.rubber, 8)
		if g.pillion != null and estilo != "entrega":
			var q := Vector3(s * 0.115, rr + 0.10 if estilo != "custom" else rr + 0.02, zr + 0.24)
			if estilo == "esportiva":
				q = Vector3(s * 0.115, 0.52, zr + 0.22)
			b.rbox(Transform3D(Basis.IDENTITY, q + Vector3(-s * 0.012, 0.05, 0.03)), Vector3(0.012, 0.13, 0.035), 0.005, k.satin)
			_rod(b, q, q + Vector3(s * 0.085, 0.0, 0), 0.010, k.rubber, 8)


static func _shock(b: MeshBatch, k: Look, lo: Vector3, hi: Vector3, spring: Material) -> void:
	_rod(b, lo, hi, 0.010, k.chrome, 8)
	_rod(b, lo, lo.lerp(hi, 0.30), 0.017, k.satin, 10)
	_rod(b, lo.lerp(hi, 0.92), hi, 0.022, k.satin, 10)
	var ax := (hi - lo).normalized()
	var u := ax.cross(Vector3.RIGHT).normalized()
	var w := ax.cross(u)
	var pts := PackedVector3Array()
	var rr := PackedFloat32Array()
	var turns := 9
	for i in turns * 8 + 1:
		var a := TAU * i / 8.0
		pts.append(lo.lerp(hi, lerpf(0.26, 0.92, i / float(turns * 8))) + (u * cos(a) + w * sin(a)) * 0.0255)
		rr.append(0.0045)
	b.tube(pts, rr, spring, Color.WHITE, 6)


static func _engine(b: MeshBatch, k: Look, g: Dictionary, estilo: String) -> void:
	var e := k.engine
	var c := Vector3(0, 0.345, 0.075)
	var big := estilo in ["policia", "esportiva", "custom"]
	var hw := 0.105 if not big else (0.145 if estilo != "esportiva" else 0.118)
	if estilo == "trail":
		c.y = 0.43
	elif estilo == "custom":
		c = Vector3(0, 0.36, 0.05)
	# cárter e tampas laterais redondas (embreagem à direita, magneto à esquerda)
	_shell(b, [[c.z + 0.20, c.y + 0.03, hw * 0.62, 0.050, 0.060, 0.0, 3.2], [c.z + 0.15, c.y, hw * 0.92, 0.095, 0.115, 0.0, 3.4], [c.z, c.y, hw, 0.110, 0.130, 0.0, 3.6], [c.z - 0.14, c.y + 0.01, hw * 0.94, 0.100, 0.115, 0.0, 3.4], [c.z - 0.21, c.y + 0.02, hw * 0.6, 0.06, 0.07, 0.0, 3.2]], e, 0.0, 24)
	for s: float in [-1.0, 1.0]:
		var o := c + Vector3(0, -0.012, 0.075 if s > 0.0 else 0.035)
		var rad := 0.082 if s > 0.0 else 0.095
		var cov := k.satin if not estilo in ["custom"] else k.chrome
		VB._xcyl_at(b, o, Vector2(s * hw + 0.022 if s > 0.0 else s * hw + 0.02, rad if s < 0.0 else rad * 0.90), Vector2(s * hw - 0.02 if s > 0.0 else s * hw - 0.022, rad if s > 0.0 else rad * 0.90), cov, 28)
		_annulus(b, o + Vector3(s * (hw + 0.022), 0, 0), 0.0, rad * 0.90, s, cov, 28)
		VB._xcyl_at(b, o, Vector2(s * hw + (0.030 if s > 0.0 else -0.018), rad * 0.42), Vector2(s * hw + (0.018 if s > 0.0 else -0.030), rad * 0.42), cov, 20)
		_annulus(b, o + Vector3(s * (hw + 0.030), 0, 0), 0.0, rad * 0.42, s, cov, 20)
		for q in 7:
			var a := TAU * q / 7.0
			_rod(b, o + Vector3(s * (hw + 0.018), cos(a) * rad * 0.80, sin(a) * rad * 0.80), o + Vector3(s * (hw + 0.027), cos(a) * rad * 0.80, sin(a) * rad * 0.80), 0.0055, k.steel, 6)
	# tampa do pinhão
	b.rbox(Transform3D(Basis.IDENTITY, c + Vector3(hw - 0.005, 0.02, -0.105)), Vector3(0.050, 0.110, 0.120), 0.022, k.satin)
	# cilindros com aletas
	var bores: Array = []
	match estilo:
		"custom":
			bores = [[c + Vector3(0, 0.09, 0.055), 0.42, 0.185, 0.060], [c + Vector3(0, 0.09, -0.055), -0.42, 0.185, 0.060]]
		"policia":
			bores = [[c + Vector3(0.05, 0.07, 0.08), 0.30, 0.20, 0.056], [c + Vector3(-0.05, 0.07, 0.08), 0.30, 0.20, 0.056]]
		"esportiva":
			for q in 4:
				bores.append([c + Vector3(-0.105 + q * 0.07, 0.07, 0.07), 0.32, 0.19, 0.036])
		_:
			bores = [[c + Vector3(0, 0.07, 0.085), 0.26, 0.205, 0.066]]
	for bo: Array in bores:
		_cylinder(b, k, bo[0], bo[1], bo[2], bo[3], estilo)
	# carburador/injeção e filtro de ar
	if estilo != "custom":
		var top: Vector3 = (bores[0] as Array)[0] + Vector3(0, 0.14, -0.06)
		_rod(b, top + Vector3(0, 0.02, 0.06), top + Vector3(0, 0.03, -0.05), 0.024, k.black, 12)
		if estilo != "esportiva":
			b.rbox(Transform3D(Basis.IDENTITY, top + Vector3(0, 0.025, -0.13)), Vector3(0.13, 0.15, 0.13), 0.03, k.black)
	else:
		var side := c + Vector3(-hw - 0.02, 0.20, 0.0)
		VB._xcyl_at(b, side, Vector2(0.03, 0.075), Vector2(-0.035, 0.080), k.chrome, 28)
		_annulus(b, side + Vector3(-0.035, 0, 0), 0.0, 0.080, -1.0, k.chrome, 28)
	if big and estilo != "custom":
		# radiador
		var rc := Vector3(0, 0.56, 0.36) if estilo == "esportiva" else Vector3(0, 0.58, 0.37)
		b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.25), rc), Vector3(0.30, 0.24, 0.035), 0.010, k.black)
		for q in 14:
			b.box(Transform3D(Basis(Vector3.RIGHT, -0.25), rc).translated_local(Vector3(0, -0.10 + q * 0.0155, 0.0185)), Vector3(0.27, 0.004, 0.003), k.steel)


static func _cylinder(b: MeshBatch, k: Look, at: Vector3, lean: float, h: float, r: float, estilo: String) -> void:
	var bs := Basis(Vector3.RIGHT, lean)
	var up := bs * Vector3.UP
	var fins := 9
	b.cyl(Transform3D(bs, at), r * 0.80, r * 0.80, h * 0.62, k.engine, Color.WHITE, 16)
	for q in fins:
		var c := at + up * (h * 0.06 + q * h * 0.56 / fins)
		b.rbox(Transform3D(bs, c), Vector3(r * 2.15, 0.0065, r * 2.15), 0.003, k.engine, Color.WHITE, 1)
	var hd := at + up * h * 0.74
	b.rbox(Transform3D(bs, hd), Vector3(r * 2.0, h * 0.24, r * 2.15), 0.014, k.engine)
	b.rbox(Transform3D(bs, at + up * h * 0.93), Vector3(r * 1.75, h * 0.16, r * 1.9), 0.018, k.chrome if estilo == "custom" else k.satin)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_rod(b, at + bs * Vector3(s * r * 0.7, h * 0.98, z * r * 0.75), at + bs * Vector3(s * r * 0.7, h * 1.03, z * r * 0.75), 0.006, k.steel, 6)
	# vela e cabo
	_pipe(b, [hd + bs * Vector3(r * 1.0, 0, r * 0.2), hd + bs * Vector3(r * 1.4, 0.02, 0.0), hd + bs * Vector3(r * 0.9, 0.12, -r)], 0.0045, k.rubber, 6)


static func _exhaust(b: MeshBatch, k: Look, g: Dictionary, estilo: String) -> void:
	var zr: float = g.zr
	var hot := Mats.painted(Color(0.50, 0.44, 0.38), 0.28, 0.9)
	match estilo:
		"trail":
			_pipe(b, [Vector3(0, 0.66, 0.25), Vector3(-0.05, 0.64, 0.34), Vector3(-0.11, 0.55, 0.33), Vector3(-0.150, 0.56, 0.12), Vector3(-0.145, 0.66, -0.16), Vector3(-0.150, 0.72, -0.32)], 0.019, hot, 12)
			_muffler(b, k, Vector3(-0.155, 0.715, -0.30), Vector3(-0.160, 0.80, -0.78), 0.050, k.satin, k.alu)
		"custom":
			for q in 2:
				var y := 0.235 + q * 0.085
				_pipe(b, [Vector3(0, 0.62, 0.21 if q == 0 else -0.10), Vector3(-0.14, 0.60, 0.25 if q == 0 else -0.10), Vector3(-0.185, 0.42, 0.20 if q == 0 else -0.10), Vector3(-0.190, y + 0.02, 0.02 if q == 0 else -0.24), Vector3(-0.190, y, -0.26 if q == 0 else -0.36)], 0.021, k.chrome, 12)
				_muffler(b, k, Vector3(-0.190, y, -0.24), Vector3(-0.190, y + 0.02, -1.02 + q * 0.10), 0.039, k.chrome, null)
		"esportiva":
			for q in 4:
				var x := -0.105 + q * 0.07
				_pipe(b, [Vector3(x, 0.52, 0.25), Vector3(x, 0.46, 0.33), Vector3(x * 0.8, 0.30, 0.30), Vector3(x * 0.4 - 0.02, 0.185, 0.16), Vector3(-0.05, 0.180, 0.00)], 0.017, hot, 10)
			_pipe(b, [Vector3(-0.05, 0.180, 0.02), Vector3(-0.09, 0.185, -0.12), Vector3(-0.145, 0.26, -0.26)], 0.030, hot, 12)
			_muffler(b, k, Vector3(-0.150, 0.265, -0.25), Vector3(-0.185, 0.44, -0.62), 0.058, k.satin, k.alu)
		"policia":
			for s: float in [-1.0, 1.0]:
				_pipe(b, [Vector3(s * 0.05, 0.50, 0.24), Vector3(s * 0.06, 0.42, 0.33), Vector3(s * 0.09, 0.24, 0.28), Vector3(-0.09, 0.185, 0.02), Vector3(-0.150, 0.22, -0.26)], 0.021, hot, 12)
			_muffler(b, k, Vector3(-0.150, 0.215, -0.24), Vector3(-0.190, 0.34, -0.86), 0.060, k.satin, k.alu)
		_:
			_pipe(b, [Vector3(0, 0.56, 0.22), Vector3(-0.02, 0.52, 0.32), Vector3(-0.07, 0.34, 0.31), Vector3(-0.115, 0.205, 0.16), Vector3(-0.135, 0.195, -0.12), Vector3(-0.150, 0.225, -0.30)], 0.0175, k.chrome if estilo == "entrega" else hot, 12)
			_muffler(b, k, Vector3(-0.152, 0.220, -0.28), Vector3(-0.172, 0.345, zr - 0.12), 0.048, k.satin, k.chrome)


static func _muffler(b: MeshBatch, k: Look, a: Vector3, c: Vector3, r: float, mat: Material, shield: Material) -> void:
	var d := c - a
	var pts := PackedVector3Array()
	var rr := PackedFloat32Array()
	for q: Vector2 in [Vector2(-0.10, 0.38), Vector2(0.0, 0.55), Vector2(0.08, 0.95), Vector2(0.16, 1.0), Vector2(0.86, 1.0), Vector2(0.93, 0.97), Vector2(0.98, 0.72), Vector2(1.0, 0.52)]:
		pts.append(a + d * q.x)
		rr.append(r * q.y)
	b.tube(pts, rr, mat, Color.WHITE, 20)
	var n := d.normalized()
	_disc(b, c, n, r * 0.52, mat, 20)
	b.tube(PackedVector3Array([c - n * 0.02, c + n * 0.028]), PackedFloat32Array([r * 0.36, r * 0.36]), k.steel, Color.WHITE, 14)
	_disc(b, c + n * 0.0275, n, r * 0.34, k.rubber, 14)
	for t: float in [0.14, 0.88]:
		b.tube(PackedVector3Array([a + d * t, a + d * (t + 0.02)]), PackedFloat32Array([r * 1.03, r * 1.03]), k.steel, Color.WHITE, 20)
	if shield:
		# protetor de calor por fora, com aletas
		var bs := Basis.looking_at(-n, Vector3.UP)
		for q in 5:
			var ang := lerpf(-0.75, 0.75, q / 4.0)
			var out := (Vector3(-cos(ang), sin(ang), 0)).slide(n).normalized()
			b.box(Transform3D(bs, a + d * 0.50 + out * (r + 0.007)), Vector3(0.012, 0.012, d.length() * 0.50), shield)


# ------------------------------------------------------------------ carroceria

static func _seat_shell(b: MeshBatch, k: Look, rows: Array) -> void:
	_shell(b, rows, k.seat, 0.0, 22, 4)


static func _tail_light(p: VehicleBuilder.Parts, b: MeshBatch, k: Look, at: Vector3, hw := 0.055) -> void:
	b.sphere(Transform3D(Basis.IDENTITY, at), Vector3(hw * 1.12, 0.026, 0.026), k.black, Color.WHITE, 6, 16)
	b.sphere(Transform3D(Basis.IDENTITY, at + Vector3(0, 0, -0.008)), Vector3(hw, 0.021, 0.024), p.brake_mat, Color.WHITE, 6, 16)


## Suporte da placa com setas traseiras e para-lama de trás.
static func _plate_holder(b: MeshBatch, k: Look, at: Vector3, len_v := 0.17) -> void:
	b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.45), at + Vector3(0, -len_v * 0.5, -len_v * 0.22)), Vector3(0.10, len_v, 0.012), 0.005, k.black)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.22), at + Vector3(0, -len_v - 0.055, -len_v * 0.48)), Vector3(0.205, 0.150, 0.008), 0.004, Mats.painted(Color(0.92, 0.93, 0.93), 0.45))
	b.box(Transform3D(Basis(Vector3.RIGHT, 0.22), at + Vector3(0, -len_v + 0.006, -len_v * 0.48 - 0.0175)), Vector3(0.195, 0.022, 0.003), Mats.painted(Color(0.05, 0.16, 0.45), 0.5))
	for s: float in [-1.0, 1.0]:
		_blink_stalk(b, k, s, at + Vector3(s * 0.045, -len_v * 0.45, -len_v * 0.20), false)


static func _body(p: VehicleBuilder.Parts, b: MeshBatch, k: Look, g: Dictionary, estilo: String, head: Vector3, def: Dictionary) -> void:
	var seat: Vector2 = g.seat
	var zr: float = g.zr
	var rr: float = g.rr
	var hy := seat.x
	match estilo:
		"trail":
			_shell(b, [[0.30, 0.955, 0.055, 0.035, 0.09, 10.0], [0.22, 0.965, 0.110, 0.060, 0.13, 10.0], [0.10, 0.950, 0.125, 0.065, 0.14, 6.0], [-0.02, 0.905, 0.090, 0.045, 0.09, 0.0], [-0.08, 0.880, 0.060, 0.02, 0.05]], k.paint, 0.0, 24, 4)
			# aletas laterais do radiador
			for s: float in [-1.0, 1.0]:
				_shell(b, [[0.40, 0.80, 0.012, 0.06, 0.09, 0.0, 3.0], [0.28, 0.83, 0.016, 0.10, 0.15, 0.0, 3.0], [0.12, 0.86, 0.014, 0.08, 0.10, 0.0, 3.0], [0.02, 0.87, 0.008, 0.03, 0.04, 0.0, 3.0]], k.paint, s * 0.135, 16)
				_shell(b, [[-0.14, 0.78, 0.010, 0.06, 0.10, 0.0, 3.2], [-0.30, 0.79, 0.014, 0.07, 0.10, 0.0, 3.2], [-0.52, 0.86, 0.010, 0.04, 0.05, 0.0, 3.2]], k.paint2, s * 0.105, 16)
			_seat_shell(b, k, [[0.05, 0.900, 0.050, 0.020, 0.03], [-0.02, 0.875, 0.085, 0.030, 0.045], [-0.20, 0.850, 0.115, 0.032, 0.050], [-0.45, 0.870, 0.120, 0.036, 0.045], [-0.72, 0.890, 0.090, 0.030, 0.035], [-0.78, 0.892, 0.050, 0.015, 0.02]])
			_shell(b, [[-0.60, 0.845, 0.075, 0.022, 0.03, 0.0, 3.0], [-0.80, 0.870, 0.075, 0.018, 0.02, 0.0, 3.0], [-0.98, 0.890, 0.050, 0.010, 0.01, 0.0, 3.0]], k.paint)
			_tail_light(p, b, k, Vector3(0, 0.845, -0.865), 0.05)
			_plate_holder(b, k, Vector3(0, 0.835, -0.90), 0.15)
			_grab_rail(b, k, 0.105, 0.875, -0.56, -0.92)
			b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.30), Vector3(0, 0.275, 0.17)), Vector3(0.20, 0.010, 0.26), 0.004, k.alu)      # protetor de cárter
			_fuel_cap(b, k, Vector3(0, 1.018, 0.14))
		"custom":
			_shell(b, [[0.36, 0.850, 0.045, 0.040, 0.05, 18.0], [0.28, 0.850, 0.125, 0.085, 0.10, 14.0, 2.3], [0.14, 0.810, 0.160, 0.100, 0.11, 10.0, 2.3], [-0.02, 0.755, 0.115, 0.070, 0.07, 6.0], [-0.12, 0.720, 0.055, 0.025, 0.03]], k.paint, 0.0, 28, 5)
			for s: float in [-1.0, 1.0]:
				_fuel_cap(b, k, Vector3(s * 0.062, 0.900, 0.15), 0.026)
				_shell(b, [[-0.10, 0.52, 0.012, 0.075, 0.10, 0.0, 3.0], [-0.24, 0.52, 0.018, 0.085, 0.12, 0.0, 3.0], [-0.34, 0.50, 0.010, 0.05, 0.07, 0.0, 3.0]], k.paint, s * 0.135, 18)
			_seat_shell(b, k, [[-0.06, 0.715, 0.055, 0.020, 0.03], [-0.16, 0.660, 0.120, 0.030, 0.05], [-0.32, 0.640, 0.170, 0.036, 0.055], [-0.44, 0.690, 0.150, 0.045, 0.06], [-0.50, 0.725, 0.110, 0.035, 0.05], [-0.66, 0.735, 0.105, 0.030, 0.04], [-0.84, 0.725, 0.070, 0.022, 0.03]])
			_fender(b, Vector3(0, rr, zr), rr + 0.040, float(g.wr) * 0.5 + 0.030, -0.55, 1.75, k.paint)
			_tail_light(p, b, k, Vector3(0, rr + 0.20, zr - 0.318), 0.05)
			_plate_holder(b, k, Vector3(0, rr + 0.13, zr - 0.345), 0.05)
			_sissy(b, k, zr, rr)
			for s: float in [-1.0, 1.0]:       # alforjes de couro
				_shell(b, [[-0.54, 0.505, 0.055, 0.11, 0.13, 0.0, 4.0], [-0.60, 0.505, 0.070, 0.13, 0.15, 0.0, 4.0], [-0.88, 0.505, 0.070, 0.13, 0.15, 0.0, 4.0], [-0.95, 0.505, 0.050, 0.10, 0.12, 0.0, 4.0]], k.seat, s * 0.245, 18)
				for z: float in [-0.67, -0.82]:
					b.box_at(Vector3(s * 0.318, 0.53, z), Vector3(0.004, 0.13, 0.018), k.black)
					b.box_at(Vector3(s * 0.321, 0.495, z), Vector3(0.004, 0.022, 0.026), k.chrome)
		"esportiva":
			_sport_body(p, b, k, g)
		"policia":
			_shell(b, [[0.34, 0.920, 0.090, 0.050, 0.11, 10.0], [0.24, 0.940, 0.155, 0.070, 0.17, 8.0], [0.08, 0.915, 0.160, 0.075, 0.16, 6.0], [-0.06, 0.850, 0.110, 0.045, 0.09], [-0.12, 0.825, 0.070, 0.02, 0.05]], k.paint, 0.0, 26, 4)
			_fuel_cap(b, k, Vector3(0, 1.000, 0.10))
			for s: float in [-1.0, 1.0]:
				_shell(b, [[0.44, 0.60, 0.012, 0.12, 0.12, 0.0, 3.0], [0.30, 0.62, 0.030, 0.17, 0.20, 0.0, 3.0], [0.12, 0.64, 0.025, 0.13, 0.12, 0.0, 3.0], [0.0, 0.66, 0.010, 0.05, 0.05, 0.0, 3.0]], k.paint, s * 0.165, 18)
				_shell(b, [[-0.10, 0.66, 0.014, 0.08, 0.10, 0.0, 3.0], [-0.26, 0.66, 0.018, 0.09, 0.11, 0.0, 3.0], [-0.42, 0.72, 0.010, 0.05, 0.06, 0.0, 3.0]], k.paint2, s * 0.130, 18)
				# malas laterais e protetor de motor
				_shell(b, [[-0.44, 0.60, 0.075, 0.12, 0.13, 0.0, 4.5], [-0.48, 0.60, 0.095, 0.15, 0.17, 0.0, 4.5], [-0.86, 0.61, 0.095, 0.15, 0.16, 0.0, 4.5], [-0.92, 0.61, 0.070, 0.12, 0.12, 0.0, 4.5]], k.paint, s * 0.265, 22)
				b.box_at(Vector3(s * 0.360, 0.61, -0.68), Vector3(0.004, 0.012, 0.40), k.black)
				_pipe(b, [Vector3(s * 0.09, 0.60, 0.36), Vector3(s * 0.27, 0.56, 0.38), Vector3(s * 0.29, 0.38, 0.32), Vector3(s * 0.10, 0.24, 0.24)], 0.013, k.chrome, 10)
			_seat_shell(b, k, [[0.0, 0.850, 0.060, 0.020, 0.03], [-0.10, 0.815, 0.120, 0.028, 0.05], [-0.26, 0.790, 0.160, 0.034, 0.055], [-0.44, 0.820, 0.150, 0.040, 0.06], [-0.52, 0.845, 0.125, 0.035, 0.05], [-0.62, 0.845, 0.10, 0.025, 0.04]])
			_shell(b, [[-0.50, 0.775, 0.100, 0.035, 0.05, 0.0, 3.0], [-0.72, 0.800, 0.095, 0.035, 0.05, 0.0, 3.0], [-0.92, 0.820, 0.060, 0.025, 0.03, 0.0, 3.0]], k.paint)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.985, -0.78)), Vector3(0.40, 0.25, 0.36), 0.05, k.paint)      # baú
			b.box_at(Vector3(0, 0.975, -0.963), Vector3(0.28, 0.07, 0.004), Mats.painted(Color(0.05, 0.10, 0.30), 0.45))
			_fender(b, Vector3(0, rr, zr), rr + 0.030, float(g.wr) * 0.5 + 0.018, -0.35, 1.25, k.black)
			_tail_light(p, b, k, Vector3(0, 0.800, -0.925), 0.07)
			_plate_holder(b, k, Vector3(0, 0.775, -0.93), 0.13)
			_police_lights(p)
		_:
			# street: tanque marcado, aletas, tampa lateral, banco em dois níveis, rabeta curta
			var pa := k.paint
			_shell(b, [[0.34, 0.880, 0.075, 0.035, 0.08, 12.0], [0.27, 0.900, 0.130, 0.060, 0.115, 10.0, 2.7], [0.14, 0.885, 0.142, 0.070, 0.115, 8.0, 2.6], [0.00, 0.830, 0.095, 0.050, 0.075, 4.0], [-0.07, 0.800, 0.055, 0.02, 0.04]], pa, 0.0, 26, 4)
			_fuel_cap(b, k, Vector3(0, 0.957, 0.155))
			for s: float in [-1.0, 1.0]:
				_shell(b, [[0.42, 0.735, 0.008, 0.035, 0.045, 0.0, 3.0], [0.31, 0.765, 0.018, 0.080, 0.105, 0.0, 3.0], [0.16, 0.795, 0.016, 0.060, 0.070, 0.0, 3.0], [0.04, 0.805, 0.008, 0.02, 0.03, 0.0, 3.0]], k.paint2 if estilo == "rua" else pa, s * 0.137, 18)
				_shell(b, [[-0.04, 0.665, 0.008, 0.045, 0.065, 0.0, 3.0], [-0.16, 0.655, 0.016, 0.065, 0.090, 0.0, 3.0], [-0.30, 0.690, 0.010, 0.045, 0.050, 0.0, 3.0]], pa, s * 0.112, 18)
				_shell(b, [[-0.26, 0.735, 0.012, 0.035, 0.040, 0.0, 3.0], [-0.48, 0.760, 0.016, 0.040, 0.045, 0.0, 3.0], [-0.74, 0.810, 0.010, 0.020, 0.022, 0.0, 3.0]], pa, s * 0.100, 16)
			_seat_shell(b, k, [[0.01, 0.815, 0.050, 0.018, 0.03], [-0.07, 0.785, 0.095, 0.028, 0.045], [-0.22, 0.765, 0.135, 0.030, 0.050], [-0.36, 0.785, 0.130, 0.034, 0.045], [-0.44, 0.812, 0.118, 0.034, 0.042], [-0.62, 0.822, 0.095, 0.030, 0.035], [-0.71, 0.824, 0.055, 0.015, 0.02]])
			_shell(b, [[-0.55, 0.770, 0.080, 0.025, 0.035, 0.0, 3.0], [-0.72, 0.795, 0.065, 0.022, 0.028, 0.0, 3.0], [-0.80, 0.808, 0.035, 0.012, 0.015, 0.0, 3.0]], pa)
			_tail_light(p, b, k, Vector3(0, 0.790, -0.790), 0.055)
			_plate_holder(b, k, Vector3(0, 0.765, -0.77), 0.15)
			_fender(b, Vector3(0, rr, zr), rr + 0.030, float(g.wr) * 0.5 + 0.014, -0.55, 0.42, k.black)
			if estilo == "entrega":
				_delivery_box(b, k, def)
			else:
				_grab_rail(b, k, 0.112, 0.800, -0.46, -0.80)
	if estilo != "esportiva" and estilo != "policia":
		# buzina e chicote na frente do quadro
		VB._xcyl_at(b, Vector3(0.0, head.y - 0.23, head.z + 0.015), Vector2(0.018, 0.036), Vector2(-0.018, 0.036), k.black, 16)


static func _fuel_cap(b: MeshBatch, k: Look, at: Vector3, r := 0.034) -> void:
	b.cyl(Transform3D(Basis(Vector3.RIGHT, -0.10), at), r * 1.25, r * 1.2, 0.007, k.satin, Color.WHITE, 20)
	b.cyl(Transform3D(Basis(Vector3.RIGHT, -0.10), at + Vector3(0, 0.006, 0)), r, r * 0.92, 0.008, k.chrome, Color.WHITE, 20)


static func _grab_rail(b: MeshBatch, k: Look, hw: float, y: float, z0: float, z1: float) -> void:
	_pipe(b, [Vector3(hw, y - 0.045, z0), Vector3(hw + 0.012, y + 0.010, lerpf(z0, z1, 0.45)), Vector3(hw * 0.75, y + 0.045, z1 + 0.03), Vector3(0, y + 0.050, z1), Vector3(-hw * 0.75, y + 0.045, z1 + 0.03), Vector3(-hw - 0.012, y + 0.010, lerpf(z0, z1, 0.45)), Vector3(-hw, y - 0.045, z0)], 0.0105, k.satin, 10)


static func _sissy(b: MeshBatch, k: Look, zr: float, rr: float) -> void:
	var z := zr - 0.17
	_pipe(b, [Vector3(0.105, rr + 0.28, z + 0.08), Vector3(0.105, rr + 0.60, z - 0.01), Vector3(0.06, rr + 0.70, z - 0.04), Vector3(-0.06, rr + 0.70, z - 0.04), Vector3(-0.105, rr + 0.60, z - 0.01), Vector3(-0.105, rr + 0.28, z + 0.08)], 0.009, k.chrome, 10)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, rr + 0.58, z + 0.02)), Vector3(0.20, 0.16, 0.05), 0.022, k.seat)


static func _delivery_box(b: MeshBatch, k: Look, def: Dictionary) -> void:
	var c := DB.col(def.get("cor_bau", "#c0392b"))
	var m := Mats.painted(c, 0.5)
	for s: float in [-1.0, 1.0]:
		_pipe(b, [Vector3(s * 0.10, 0.73, -0.36), Vector3(s * 0.15, 0.86, -0.42), Vector3(s * 0.15, 0.865, -0.80)], 0.009, k.black, 8)
	for z: float in [-0.46, -0.60, -0.74]:
		_rod(b, Vector3(0.15, 0.866, z), Vector3(-0.15, 0.866, z), 0.007, k.black, 8)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 1.070, -0.615)), Vector3(0.44, 0.38, 0.42), 0.035, m)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 1.268, -0.615)), Vector3(0.455, 0.045, 0.435), 0.018, Mats.painted(c.darkened(0.35), 0.5))
	for s: float in [-1.0, 1.0]:
		b.box_at(Vector3(s * 0.12, 1.235, -0.832), Vector3(0.035, 0.055, 0.014), k.black)
		b.box_at(Vector3(s * 0.2215, 1.08, -0.615), Vector3(0.002, 0.045, 0.36), Mats.painted(Color(0.85, 0.86, 0.84), 0.2, 0.3))
	b.box_at(Vector3(0, 1.075, -0.8265), Vector3(0.36, 0.045, 0.002), Mats.painted(Color(0.85, 0.86, 0.84), 0.2, 0.3))


static func _police_lights(p: VehicleBuilder.Parts) -> void:
	for q in 2:
		var smi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.034
		sm.height = 0.068
		sm.radial_segments = 16
		sm.rings = 8
		smi.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.6, 0.05, 0.05) if q == 0 else Color(0.05, 0.1, 0.6)
		mat.roughness = 0.15
		mat.emission_enabled = true
		mat.emission = Color(1, 0.1, 0.1) if q == 0 else Color(0.15, 0.3, 1.0)
		mat.emission_energy_multiplier = 0.0
		smi.material_override = mat
		smi.position = Vector3((-1 if q == 0 else 1) * 0.17, 1.150, -0.78)
		p.root.add_child(smi)
		p.siren.append(smi)


static func _sport_body(p: VehicleBuilder.Parts, b: MeshBatch, k: Look, g: Dictionary) -> void:
	# tanque
	_shell(b, [[0.26, 0.860, 0.080, 0.030, 0.08, 10.0], [0.18, 0.885, 0.140, 0.065, 0.14, 8.0, 2.8], [0.04, 0.885, 0.150, 0.080, 0.14, 6.0, 2.6], [-0.08, 0.835, 0.095, 0.055, 0.08], [-0.15, 0.805, 0.060, 0.02, 0.04]], k.paint, 0.0, 26, 4)
	_fuel_cap(b, k, Vector3(0, 0.964, 0.075))
	# carenagem numa superfície só: do bico, entre os faróis, até a quilha na frente da roda
	var cols: Array = []
	for c: Array in SPORT_FAIRING:
		var col: Array = []
		for q: Array in c:
			col.append(Vector3(q[0], q[1], q[2]))
		cols.append(_curve(col, 3))
	var smooth: Array = []
	for row in (cols[0] as PackedVector3Array).size():
		var line: Array = []
		for c: PackedVector3Array in cols:
			line.append(c[row])
		smooth.append(_curve(line, 3))
	for s: float in [-1.0, 1.0]:
		var rings: Array = []
		var under: Array = []
		for line: PackedVector3Array in smooth:
			var out := PackedVector3Array()
			var ins := PackedVector3Array()
			for q in line:
				out.append(Vector3(q.x * s, q.y, q.z))
				ins.append(Vector3(q.x * s * 0.975, q.y, q.z - 0.006))
			rings.append(out)
			under.append(ins)
		b.loft(rings, k.paint, false, false, Color.WHITE, [], Vector3(s, 0.15, 0.35))
		b.loft(under, k.black, false, false, Color.WHITE, [], Vector3(-s, -0.15, -0.35))
		var eye := Transform3D(Basis(Vector3.UP, s * 0.62) * Basis(Vector3.RIGHT, -0.42) * Basis(Vector3.BACK, s * 0.28), Vector3(s * 0.088, 0.792, 0.776))
		b.sphere(eye, Vector3(0.062, 0.027, 0.020), k.black, Color.WHITE, 8, 20)
		b.sphere(eye.translated_local(Vector3(0, 0, 0.006)), Vector3(0.053, 0.019, 0.019), p.head_mat, Color.WHITE, 8, 20)
		# retrovisor na carenagem, com seta
		var m := Vector3(s * 0.275, 0.975, 0.540)
		_pipe(b, [Vector3(s * 0.125, 0.893, 0.600), Vector3(s * 0.19, 0.940, 0.570), m], 0.008, k.black, 8)
		b.sphere(Transform3D(Basis(Vector3.UP, s * 0.12), m), Vector3(0.066, 0.034, 0.030), k.paint, Color.WHITE, 8, 18)
		b.box(Transform3D(Basis(Vector3.UP, s * 0.12), m + Vector3(0, 0, -0.029)), Vector3(0.105, 0.046, 0.003), Mats.painted(Color(0.55, 0.60, 0.66), 0.03, 0.95))
		b.sphere(Transform3D(Basis.IDENTITY, m + Vector3(s * 0.030, 0, 0.016)), Vector3(0.034, 0.012, 0.018), VehicleBuilder.blinker(s), Color.WHITE, 6, 12)
		# saídas de ar
		for q in 3:
			b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(s * (0.2155 - q * 0.002), 0.640 - q * 0.052, 0.345 - q * 0.020)), Vector3(0.010, 0.016, 0.115), 0.004, k.black)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.712, 0.800)), Vector3(0.085, 0.030, 0.020), 0.009, k.black)
	var ws := MeshBatch.new()
	var glass := Mats.glass(Color(0.30, 0.33, 0.36), 0.45)
	var foot: Array = []
	var brim: Array = [Vector3(0, 1.030, 0.440), Vector3(0.05, 1.024, 0.432), Vector3(0.10, 0.998, 0.415), Vector3(0.138, 0.945, 0.405), Vector3(0.158, 0.872, 0.415)]
	for c in 5:
		foot.append((cols[c] as PackedVector3Array)[0])
	for s: float in [-1.0, 1.0]:
		var rows: Array = []
		var lo := _curve(foot, 4)
		var hi := _curve(brim, 4)
		for i in 7:
			var t := i / 6.0
			var row := PackedVector3Array()
			for q in lo.size():
				var pt := lo[q].lerp(hi[q], t) + Vector3(0, 0.022, 0.012) * sin(t * PI)
				row.append(Vector3(pt.x * s, pt.y, pt.z))
			rows.append(row)
		ws.loft(rows, glass, false, false, Color.WHITE, [], Vector3(s * 0.3, 0.6, 1))
	_node(p, ws, p.root, "bolha")
	# banco, rabeta alta com capa
	_seat_shell(b, k, [[-0.10, 0.815, 0.060, 0.018, 0.03], [-0.17, 0.795, 0.110, 0.026, 0.04], [-0.30, 0.800, 0.135, 0.028, 0.04], [-0.42, 0.835, 0.110, 0.026, 0.035], [-0.46, 0.850, 0.080, 0.015, 0.02]])
	_shell(b, [[-0.20, 0.735, 0.090, 0.040, 0.05, 0.0, 3.0], [-0.42, 0.800, 0.120, 0.045, 0.06, 0.0, 3.0], [-0.62, 0.875, 0.100, 0.045, 0.05, 0.0, 2.8], [-0.80, 0.935, 0.050, 0.025, 0.03], [-0.86, 0.950, 0.020, 0.010, 0.01]], k.paint, 0.0, 22, 4)
	_seat_shell(b, k, [[-0.50, 0.895, 0.060, 0.018, 0.02], [-0.60, 0.925, 0.085, 0.022, 0.02], [-0.72, 0.960, 0.055, 0.014, 0.02]])
	for s: float in [-1.0, 1.0]:
		_shell(b, [[-0.04, 0.690, 0.010, 0.050, 0.070, 0.0, 3.0], [-0.16, 0.665, 0.022, 0.075, 0.110, 0.0, 3.0], [-0.32, 0.700, 0.012, 0.045, 0.060, 0.0, 3.0]], k.satin, s * 0.092, 16)
	_tail_light(p, b, k, Vector3(0, 0.915, -0.800), 0.055)
	_plate_holder(b, k, Vector3(0, 0.860, -0.70), 0.20)
	_fender(b, Vector3(0, float(g.rr), float(g.zr)), float(g.rr) + 0.018, float(g.wr) * 0.5 + 0.008, -0.70, 0.55, k.satin)


static func _scooter_body(p: VehicleBuilder.Parts, b: MeshBatch, k: Look, g: Dictionary) -> void:
	var rr: float = g.rr
	var zr: float = g.zr
	# escudo da frente (curvo, da base do guidão ao assoalho) com porta-luvas por dentro
	_shell(b, [[0.60, 0.640, 0.050, 0.060, 0.080, -18.0, 2.4], [0.55, 0.660, 0.140, 0.130, 0.150, -18.0, 2.6], [0.47, 0.660, 0.205, 0.200, 0.230, -16.0, 2.8], [0.40, 0.640, 0.215, 0.215, 0.270, -14.0, 3.0], [0.35, 0.620, 0.200, 0.190, 0.260, -12.0, 3.0]], k.paint, 0.0, 26, 4)
	_shell(b, [[0.365, 0.625, 0.195, 0.180, 0.250, -12.0, 3.0], [0.320, 0.610, 0.180, 0.170, 0.230, -12.0, 3.2], [0.300, 0.600, 0.150, 0.140, 0.190, -12.0, 3.2]], k.black, 0.0, 24, 3)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, -0.21), Vector3(0.0, 0.680, 0.297)), Vector3(0.22, 0.13, 0.012), 0.006, k.satin)
	_rod(b, Vector3(0.0, 0.790, 0.305), Vector3(0, 0.790, 0.272), 0.007, k.black, 8)          # gancho de sacola
	for s: float in [-1.0, 1.0]:
		var at := Transform3D(Basis(Vector3.UP, s * 0.50) * Basis(Vector3.RIGHT, -0.30), Vector3(s * 0.105, 0.690, 0.556))
		b.sphere(at, Vector3(0.070, 0.036, 0.022), k.black, Color.WHITE, 8, 20)
		b.sphere(at.translated_local(Vector3(0, 0, 0.007)), Vector3(0.062, 0.028, 0.021), p.head_mat, Color.WHITE, 8, 20)
		b.sphere(Transform3D(Basis(Vector3.UP, s * 0.75), Vector3(s * 0.178, 0.735, 0.485)), Vector3(0.032, 0.015, 0.018), VehicleBuilder.blinker(s), Color.WHITE, 6, 12)
	# assoalho com borracha estriada
	_shell(b, [[0.40, 0.300, 0.165, 0.030, 0.06, 0.0, 4.0], [0.25, 0.270, 0.185, 0.030, 0.07, 0.0, 4.0], [0.00, 0.270, 0.185, 0.030, 0.07, 0.0, 4.0], [-0.10, 0.290, 0.165, 0.030, 0.07, 0.0, 4.0]], k.paint2, 0.0, 22, 3)
	for s: float in [-1.0, 1.0]:
		for q in 5:
			b.box_at(Vector3(s * (0.065 + q * 0.021), 0.3015, 0.13), Vector3(0.009, 0.006, 0.30), k.rubber)
	# corpo de trás com o baú sob o banco
	_shell(b, [[-0.02, 0.480, 0.120, 0.180, 0.170, 0.0, 3.0], [-0.10, 0.500, 0.165, 0.210, 0.180, 0.0, 3.0], [-0.34, 0.585, 0.190, 0.150, 0.150, 0.0, 2.8], [-0.62, 0.665, 0.165, 0.095, 0.100, 0.0, 2.6], [-0.84, 0.715, 0.090, 0.050, 0.055, 0.0, 2.4], [-0.90, 0.728, 0.040, 0.02, 0.025]], k.paint, 0.0, 26, 4)
	for s: float in [-1.0, 1.0]:
		_shell(b, [[-0.06, 0.440, 0.008, 0.06, 0.08, 0.0, 3.0], [-0.22, 0.480, 0.016, 0.07, 0.09, 0.0, 3.0], [-0.44, 0.560, 0.008, 0.035, 0.04, 0.0, 3.0]], k.paint2, s * 0.178, 16)
	_seat_shell(b, k, [[-0.02, 0.710, 0.080, 0.022, 0.03], [-0.10, 0.725, 0.135, 0.034, 0.05], [-0.28, 0.735, 0.160, 0.036, 0.055], [-0.44, 0.760, 0.150, 0.040, 0.05], [-0.54, 0.785, 0.135, 0.040, 0.05], [-0.72, 0.790, 0.100, 0.032, 0.04], [-0.82, 0.785, 0.055, 0.015, 0.02]])
	_grab_rail(b, k, 0.150, 0.755, -0.56, -0.92)
	_tail_light(p, b, k, Vector3(0, 0.700, -0.885), 0.075)
	_plate_holder(b, k, Vector3(0, 0.655, -0.86), 0.12)
	_fender(b, Vector3(0, rr, zr), rr + 0.028, float(g.wr) * 0.5 + 0.012, -0.30, 1.35, k.black)
	for s: float in [-1.0, 1.0]:
		_shock(b, k, Vector3(s * 0.115, rr + 0.03, zr - 0.03), Vector3(s * 0.115, 0.60, zr + 0.06), k.black)


## Descanso lateral: `Parts.stand` gira para baixo com a moto parada sem ninguém.
static func _stand(p: VehicleBuilder.Parts, k: Look) -> void:
	var n := Node3D.new()
	n.name = "descanso"
	n.position = Vector3(0.105, 0.235, -0.02)
	var b := MeshBatch.new()
	var foot := Vector3(0.115, -0.193, 0.02)
	_pipe(b, [Vector3.ZERO, Vector3(0.03, -0.09, 0.005), foot], 0.0085, k.satin, 8)
	b.box_at(foot + Vector3(0.008, -0.002, 0), Vector3(0.050, 0.007, 0.036), k.satin)
	_node(p, b, n)
	n.rotation = STAND_UP
	p.root.add_child(n)
	p.stand = n


static func _seats(p: VehicleBuilder.Parts, g: Dictionary, estilo: String, def: Dictionary, head: Vector3, axis: Vector3) -> void:
	var seat: Vector2 = g.seat
	var peg: Vector3 = g.peg
	var grip: Vector3 = g.grip
	p.seat_driver = Vector3(0, seat.x, seat.y)
	p.exit_left = Vector3(0.85, 0, 0)
	var at := Vector3(0, 0, seat.y)
	VehicleBuilder._seat(p, at, seat.x, "moto", "motorista")
	p.seats[-1]["moto"] = {"grip": grip - at, "peg": peg - at, "lean": g.lean, "head": head - at, "axis": axis, "estilo": estilo}
	if estilo != "entrega" and int(def.get("assentos", 2)) >= 2:
		var pil: Vector2 = g.pillion
		var at2 := Vector3(0, 0, pil.y)
		VehicleBuilder._seat(p, at2, pil.x, "garupa", "passageiro")
		var pp := Vector3(0.18, float(g.rr) + 0.10, float(g.zr) + 0.24)
		if estilo == "esportiva":
			pp.y = 0.52
		elif estilo == "custom":
			pp.y = float(g.rr) + 0.02
		p.seats[-1]["moto"] = {"grip": Vector3(0.17, seat.x + 0.20, seat.y + 0.02) - at2, "peg": pp - at2, "lean": maxf(float(g.lean) * 0.5, 6.0), "head": Vector3.ZERO, "axis": Vector3.UP, "estilo": estilo}
