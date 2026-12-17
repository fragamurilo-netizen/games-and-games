class_name WaterBody
extends Node3D
## Água sem swell (cap. 12.5 e 22.4): piscina, lago e rio. Mesma interface do `Ocean` para o
## `Swimmer` e o `Floater` (ver `Water`): altura, fundo, corrente, respingo e rastro. Desenha com o
## `water.gdshader` em modo `still` (ondinhas, anéis de chuva, espuma só na beira e no rastro).
##   · piscina: retângulo, fundo plano (`depth`) ou com rampa (`depth_shallow` → `depth`);
##   · lago: contorno (polígono), fundo que desce da margem até `depth` em `margin_m` metros ou
##     o relevo (`bed_fn`, Callable(x, z) -> altura do terreno);
##   · rio: linha do centro [[x, z, nível, largura], ...]; fundo em calha (mais fundo no meio) e
##     correnteza ao longo do rio, mais forte no meio que na margem. Arrasta quem nada e o que boia.
## Montagem: `WaterBody.pool(...)`, `.lake(...)`, `.river(...)`; registra sozinho em `Water`.

enum { POOL, LAKE, RIVER }

const COLORS := {
	"piscina": [Color(0.42, 0.86, 0.88), Color(0.10, 0.48, 0.70)],
	"lago": [Color(0.30, 0.55, 0.45), Color(0.06, 0.20, 0.22)],
	"rio": [Color(0.42, 0.50, 0.36), Color(0.20, 0.24, 0.16)],
	"barrento": [Color(0.55, 0.46, 0.32), Color(0.30, 0.22, 0.13)],
}

var kind := POOL
var level := 0.0                 # altura da superfície (piscina, lago)
var depth := 1.6
var depth_shallow := -1.0        # piscina: lado raso (rampa ao longo do comprimento)
var margin_m := 6.0
var rect := Rect2()              # caixa (todos os tipos)
var poly := PackedVector2Array() # lago
var path: Array = []             # rio: [[x, z, nível, largura]]
var speed := 0.0                 # rio: correnteza no meio (m/s)
var bed_fn := Callable()
var mat: ShaderMaterial
var area_node: Area3D
var _wakes: Array = []
var _wake_i := 0
var _floaters := {}


# ------------------------------------------------------------------ montagem

static func pool(parent: Node, r: Rect2, water_y: float, deep := 1.8, shallow := 1.1) -> WaterBody:
	var b := WaterBody.new()
	b.name = "piscina"
	b.kind = POOL
	b.rect = r
	b.level = water_y
	b.depth = deep
	b.depth_shallow = shallow
	parent.add_child(b)
	b._finish("piscina")
	return b


static func lake(parent: Node, outline: PackedVector2Array, water_y: float, deep := 4.0, bed: Callable = Callable(), color := "lago") -> WaterBody:
	var b := WaterBody.new()
	b.name = "lago"
	b.kind = LAKE
	b.poly = outline
	b.level = water_y
	b.depth = deep
	b.bed_fn = bed
	var r := Rect2(outline[0], Vector2.ZERO)
	for q in outline:
		r = r.expand(q)
	b.rect = r
	parent.add_child(b)
	b._finish(color)
	return b


static func river(parent: Node, pts: Array, flow_speed := 1.2, deep := 2.4, color := "rio") -> WaterBody:
	## `pts`: [[x, z, nível, largura], ...] do começo (nascente) para o fim (foz).
	var b := WaterBody.new()
	b.name = "rio"
	b.kind = RIVER
	b.path = pts
	b.speed = flow_speed
	b.depth = deep
	var r := Rect2(float(pts[0][0]), float(pts[0][1]), 0, 0)
	for p: Array in pts:
		var hw := float(p[3]) * 0.5 + 1.0
		r = r.merge(Rect2(float(p[0]) - hw, float(p[1]) - hw, hw * 2.0, hw * 2.0))
	b.rect = r
	b.level = float(pts[0][2])
	parent.add_child(b)
	b._finish(color)
	return b


func _finish(color: String) -> void:
	for i in 32:
		_wakes.append(Vector4(0, 0, 99.0, 0.0))
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/water.gdshader")
	var cc: Array = COLORS.get(color, COLORS["lago"])
	mat.set_shader_parameter("shallow", cc[0])
	mat.set_shader_parameter("deep", cc[1])
	mat.set_shader_parameter("still", 1.0)
	mat.set_shader_parameter("depth_scale", 0.28 if kind == POOL else 0.7)
	mat.set_shader_parameter("turbidity", 0.12 if kind == POOL else (0.9 if color == "barrento" else 0.5))
	mat.set_shader_parameter("absorb", Vector3(0.30, 0.06, 0.04) if kind == POOL else Vector3(0.5, 0.16, 0.2))
	mat.set_shader_parameter("wind", 1.5 if kind == POOL else 4.0)
	mat.set_shader_parameter("wakes", PackedVector4Array(_wakes))
	if kind == RIVER:
		var a: Array = path[0]
		var z: Array = path[path.size() - 1]
		var d := Vector2(float(z[0]) - float(a[0]), float(z[1]) - float(a[1]))
		mat.set_shader_parameter("flow", d.normalized() * speed * 0.6 if d.length() > 0.1 else Vector2.ZERO)
	_build_mesh()
	_build_area()
	Water.register(self)


func _exit_tree() -> void:
	Water.unregister(self)


func _build_mesh() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "superficie"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mat
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == RIVER:
		for i in path.size() - 1:
			var a: Array = path[i]
			var c: Array = path[i + 1]
			var ta := _tangent(i)
			var tc := _tangent(i + 1)
			var na := Vector3(-ta.y, 0, ta.x) * float(a[3]) * 0.5
			var nc := Vector3(-tc.y, 0, tc.x) * float(c[3]) * 0.5
			var pa := Vector3(float(a[0]), float(a[2]), float(a[1]))
			var pc := Vector3(float(c[0]), float(c[2]), float(c[1]))
			_quad(st, pa - na, pa + na, pc + nc, pc - nc)
	else:
		# grade de 1 m dentro da caixa; no lago, só as células dentro do contorno
		var nx := maxi(int(ceil(rect.size.x)), 1)
		var nz := maxi(int(ceil(rect.size.y)), 1)
		var sx := rect.size.x / nx
		var sz := rect.size.y / nz
		for iz in nz:
			for ix in nx:
				var x0 := rect.position.x + ix * sx
				var z0 := rect.position.y + iz * sz
				if kind == LAKE and not Geometry2D.is_point_in_polygon(Vector2(x0 + sx * 0.5, z0 + sz * 0.5), poly):
					continue
				_quad(st, Vector3(x0, level, z0), Vector3(x0 + sx, level, z0), Vector3(x0 + sx, level, z0 + sz), Vector3(x0, level, z0 + sz))
	st.generate_normals()
	mi.mesh = st.commit()
	add_child(mi)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# UV.y = passo da malha (o shader usa para filtrar ondinhas)
	for v in [a, b, c, a, c, d]:
		st.set_uv(Vector2(0, 1.0))
		st.add_vertex(v)


func _build_area() -> void:
	## Camada 16 (água), como o mar: quem cai dentro ganha empuxo.
	area_node = Area3D.new()
	area_node.name = "agua"
	area_node.collision_layer = 16
	area_node.collision_mask = 1 | 4 | 8 | 32 | 64 | 128
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var top := _max_level()
	var h := depth + 1.0
	bs.size = Vector3(rect.size.x, h, rect.size.y)
	cs.shape = bs
	cs.position = Vector3(rect.get_center().x, top - h * 0.5 + 0.3, rect.get_center().y)
	area_node.add_child(cs)
	add_child(area_node)
	area_node.body_entered.connect(_on_body_entered)


func _max_level() -> float:
	if kind != RIVER:
		return level
	var m := -INF
	for p: Array in path:
		m = maxf(m, float(p[2]))
	return m


func _on_body_entered(b: Node3D) -> void:
	if b is RigidBody3D and not b.has_node("empuxo"):
		var f := Floater.new()
		f.name = "empuxo"
		b.add_child(f)


# ------------------------------------------------------------------ geometria do rio

func _tangent(i: int) -> Vector2:
	var a: Array = path[maxi(i - 1, 0)]
	var b: Array = path[mini(i + 1, path.size() - 1)]
	var d := Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1]))
	return d.normalized() if d.length() > 1e-4 else Vector2(1, 0)


func _river_hit(x: float, z: float) -> Dictionary:
	## Ponto do rio mais perto: {"across": m do centro, "hw": meia largura, "y": nível, "dir": Vector2}.
	var p := Vector2(x, z)
	var best := {}
	var bd := INF
	for i in path.size() - 1:
		var a: Array = path[i]
		var c: Array = path[i + 1]
		var pa := Vector2(float(a[0]), float(a[1]))
		var pc := Vector2(float(c[0]), float(c[1]))
		var seg := pc - pa
		var l2 := seg.length_squared()
		var u := clampf((p - pa).dot(seg) / l2, 0.0, 1.0) if l2 > 1e-6 else 0.0
		var q := pa + seg * u
		var d := p.distance_to(q)
		if d < bd:
			bd = d
			best = {"across": d, "hw": lerpf(float(a[3]), float(c[3]), u) * 0.5, "y": lerpf(float(a[2]), float(c[2]), u),
				"dir": seg.normalized() if l2 > 1e-6 else Vector2(1, 0)}
	return best


# ------------------------------------------------------------------ interface da água

func contains(x: float, z: float) -> bool:
	if not rect.has_point(Vector2(x, z)):
		return false
	match kind:
		LAKE:
			return Geometry2D.is_point_in_polygon(Vector2(x, z), poly)
		RIVER:
			var h := _river_hit(x, z)
			return float(h["across"]) <= float(h["hw"])
	return true


func height_at(x: float, z: float) -> float:
	if kind == RIVER:
		return float(_river_hit(x, z)["y"])
	return level


func bed_at(x: float, z: float) -> float:
	match kind:
		POOL:
			if depth_shallow < 0.0:
				return level - depth
			# rampa: raso na ponta de menor x (ou z, no lado maior), fundo na outra
			var u := (x - rect.position.x) / maxf(rect.size.x, 0.01) if rect.size.x >= rect.size.y else (z - rect.position.y) / maxf(rect.size.y, 0.01)
			return level - lerpf(depth_shallow, depth, smoothstep(0.35, 0.75, u))
		LAKE:
			if bed_fn.is_valid():
				return float(bed_fn.call(x, z))
			var edge := INF
			for i in poly.size():
				var a := poly[i]
				var b := poly[(i + 1) % poly.size()]
				edge = minf(edge, Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b).distance_to(Vector2(x, z)))
			return level - depth * clampf(edge / margin_m, 0.08, 1.0)
		RIVER:
			var h := _river_hit(x, z)
			var k := clampf(float(h["across"]) / maxf(float(h["hw"]), 0.1), 0.0, 1.0)
			return float(h["y"]) - depth * maxf(1.0 - k * k, 0.1)
	return level - depth


func water_depth_at(x: float, z: float) -> float:
	if not contains(x, z):
		return -1.0
	return height_at(x, z) - bed_at(x, z)


func current_at(x: float, z: float) -> Vector3:
	if kind != RIVER or not contains(x, z):
		return Vector3.ZERO
	var h := _river_hit(x, z)
	var k := clampf(float(h["across"]) / maxf(float(h["hw"]), 0.1), 0.0, 1.0)
	var d: Vector2 = h["dir"]
	return Vector3(d.x, 0, d.y) * speed * (1.0 - k * k * 0.75)


func velocity_at(x: float, z: float) -> Vector3:
	return current_at(x, z)


func normal_at(_x: float, _z: float) -> Vector3:
	return Vector3.UP


func rip_mask(_p: Vector2) -> float:
	return 0.0


func is_wet(p: Vector3, margin := 0.0) -> bool:
	return contains(p.x, p.z) and p.y < height_at(p.x, p.z) + margin


func add_wake(p: Vector3, strength := 1.0) -> void:
	_wakes[_wake_i] = Vector4(p.x, p.z, 0.0, strength * 0.6)
	_wake_i = (_wake_i + 1) % _wakes.size()


func splash(p: Vector3, strength := 1.0) -> void:
	add_wake(p, clampf(strength, 0.3, 2.0))
	if Ocean.current and is_inside_tree() and DisplayServer.get_name() != "headless":
		Ocean.current.splash_fx(Vector3(p.x, height_at(p.x, p.z), p.z), strength)


func _process(delta: float) -> void:
	var any := false
	for i in _wakes.size():
		var w: Vector4 = _wakes[i]
		if w.z < 10.0:
			w.z += delta
			_wakes[i] = w
			any = true
	if any:
		mat.set_shader_parameter("wakes", PackedVector4Array(_wakes))
