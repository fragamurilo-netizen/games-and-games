class_name HumanLocks
extends RefCounted
## Cabelo comprido e preso da luta 3D: mechas soltas na nuca, rabo, tranças de três pernas e coque.
## As mechas são fitas com fios recortados no shader; a curva e a inércia vêm da mola do penteado.
const Fibers := preload("res://scripts/ui/fight2d/fibers_3d.gd")

const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
var _compact := false
var _ultra := false
var loose: MeshInstance3D
var knots: Array[MeshInstance3D] = []

var _hs := {}
var _pts := PackedVector3Array()
var _nrm := PackedVector3Array()
var _uv := PackedVector2Array()
var _kind := PackedVector2Array() # x: 0 fita, 1 trança ou coque; y: semente da mecha
var _col := PackedColorArray()
var _tri := PackedInt32Array()


static func _cut(r: Rig2D) -> String:
	return String(FaceGen.HAIR_STYLES[clampi(int(r.face.get("style", 1)), 0, FaceGen.HAIR_STYLES.size() - 1)]).to_lower()


## Forma do penteado no 3D. O desenho 2D trata a trança embutida como cabelo comprido atrás; aqui ela
## é presa, com a raiz rente em fileiras e uma ou duas tranças soltas.
static func shape(r: Rig2D) -> Dictionary:
	var hs := r.hair_shape
	if hs.is_empty() or int(hs.get("bun", 0)) != HairShape.BUN_NONE or bool(hs.get("strands", false)) or float(hs.get("back", 0.0)) < 0.2:
		return hs
	if not HairShape._has(_cut(r), ["trança", "boxeadora", "nagô"]):
		return hs
	var o := hs.duplicate()
	o.bun = HairShape.BUN_TAIL
	o.rows = maxi(6, int(hs.get("rows", 0)))
	return o


static func make(r: Rig2D, parent: Node3D) -> HumanLocks:
	var hs := shape(r)
	if r.bald or hs.is_empty():
		return null
	var bun := int(hs.get("bun", HairShape.BUN_NONE))
	var falls := bun == HairShape.BUN_TAIL or float(hs.get("back", 0.0)) >= 0.2
	if not falls and bun == HairShape.BUN_NONE:
		return null
	var h := HumanLocks.new()
	h._hs = hs
	h._compact = Quality.current() <= Quality.BALANCED
	h._ultra = Quality.current() == Quality.ULTRA
	if falls:
		h._fall(r, bun == HairShape.BUN_TAIL)
		h.loose = h._piece(r, parent, false)
		h.loose.extra_cull_margin = 1.45
	if bun in [HairShape.BUN_TOP, HairShape.BUN_LOW, HairShape.BUN_PUFFS]:
		for i in 2 if bun == HairShape.BUN_PUFFS else 1:
			h._coil(r)
			h.knots.append(h._piece(r, parent, true))
	return h


func pose(r: Rig2D, head: Vector3, fw: Vector3, up: Vector3, hr: float, neck: Vector3, waist: Vector3) -> void:
	if loose != null:
		Fibers.update(loose, r, hr, head, fw, up, neck, waist, int(_hs.bun) == HairShape.BUN_TAIL)
	var hs := _hs
	match int(hs.bun):
		HairShape.BUN_TOP:
			var puff := bool(hs.curly)
			Fibers.knot(knots[0], r, head, fw, up, hr, up * (0.60 if puff else 0.53) - fw * 0.20, 0.30 if puff else 0.20)
		HairShape.BUN_LOW:
			Fibers.knot(knots[0], r, head, fw, up, hr, -fw * 0.47 - up * 0.08, 0.20)
		HairShape.BUN_PUFFS:
			var side := fw.cross(up).normalized()
			for i in 2:
				Fibers.knot(knots[i], r, head, fw, up, hr, up * 0.46 - fw * 0.06 + side * (0.30 - 0.60 * i), 0.25, 1.0 - 2.0 * i)


func _piece(r: Rig2D, parent: Node3D, rigid: bool) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _pts
	arrays[Mesh.ARRAY_NORMAL] = _nrm
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _kind
	arrays[Mesh.ARRAY_COLOR] = _col
	arrays[Mesh.ARRAY_INDEX] = _tri
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_pts = PackedVector3Array()
	_nrm = PackedVector3Array()
	_uv = PackedVector2Array()
	_kind = PackedVector2Array()
	_col = PackedColorArray()
	_tri = PackedInt32Array()
	var mat := ShaderMaterial.new()
	mat.shader = Fibers.SHADER
	mat.set_shader_parameter("rigid", rigid)
	mat.set_shader_parameter("detail", not _compact)
	var highlight := Color(String(r._hair_style.get("tone", "#D4A472")))
	mat.set_shader_parameter("streak", Color(highlight, clampf(float(_hs.get("streak", 0.0)), 0.0, 1.0)))
	if int(_hs.get("dz", 0)) > 0:
		mat.set_shader_parameter("tips", Color(_hs.get("dc", r.hair), 0.95))
	mat.set_shader_parameter("curly", float(bool(r.hair_shape.get("curly", false))))
	mat.set_shader_parameter("tint", HumanDress.fiber_tone(HumanDress.hair_tone(r.hair)))
	mat.set_shader_parameter("damp_k", clampf(r.sheen, 0.0, 1.0) * 0.8)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = 2
	parent.add_child(mi)
	return mi


func _fall(r: Rig2D, tied: bool) -> void:
	var hs := _hs
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.face.get("hair_seed", 0))
	var cut := _cut(r)
	var ropes := bool(hs.get("strands", false))
	if not tied:
		if ropes:
			_dreads(hs, rng, cut)
		else:
			_mane(hs, rng)
	elif HairShape._has(cut, ["duas tranças", "boxeadora", "tranças duplas"]):
		for s: float in [-1.0, 1.0]:
			_plait([Vector3(0.10, -0.06, 0.15 * s), Vector3(-0.02, -0.20, 0.19 * s), Vector3(-0.03, -0.45, 0.20 * s), Vector3(0.0, -0.80, 0.21 * s)], 0.052, rng.randf())
	elif HairShape._has(cut, ["trança única", "trança no meio", "três tranças"]) or (HairShape._has(cut, ["trança"]) and not ropes):
		_plait([Vector3(0.06, 0.0, 0.0), Vector3(-0.09, -0.08, 0.0), Vector3(-0.12, -0.42, 0.0), Vector3(-0.08, -0.84, 0.0)], 0.075, rng.randf())
	elif ropes or int(hs.get("rows", 0)) > 0 or HairShape._has(cut, ["nagô", "dread", "locs", "trança"]):
		_band(0.07)
		for i in 15:
			var a := TAU * i / 15.0 + rng.randf() * 0.3
			var w := 0.045 + 0.055 * float(i % 3) / 2.0
			var out := Vector3(cos(a), 0.0, sin(a))
			var end := rng.randf_range(0.62, 0.82)
			_rope([Vector3(0.02, 0.01, 0.0) + out * 0.03, Vector3(-0.10, 0.0, 0.0) + out * 0.045, Vector3(-0.20, -0.16, 0.0) + out * w,
				Vector3(-0.21, -0.42, 0.0) + out * w * 1.2, Vector3(-0.18, -end, 0.0) + out * w * 1.3], 0.021, 7, 5, rng.randf())
	else:
		_pony(hs, rng)


## A raiz acompanha a elipse da cabeça. A camada de baixo cobre a nuca,
## a de fora abre em pequenas ondas e termina em comprimentos diferentes.
func _mane(hs: Dictionary, rng: RandomNumberGenerator) -> void:
	var length := clampf(float(hs.get("back", 0.2)), 0.2, 1.0)
	var width := clampf(float(hs.get("side", 0.08)), 0.02, 0.21)
	var curls := bool(hs.get("curly", false))
	var rows := (12 if curls else 10) if _compact else (17 if curls else 14)
	if _ultra:
		rows = 27 if curls else 21
	var phase := rng.randf_range(-PI, PI)
	for layer in 3:
		var n := int([14, 11, 8][layer] if _compact else [21, 19, 16][layer])
		for i in n:
			var u := (float(i) + rng.randf_range(-0.23, 0.23)) * 2.0 / (n - 1) - 1.0
			var edge := smoothstep(0.54, 1.0, absf(u))
			var angle := u * (1.45 + width * 0.94) + 0.048 * sin(phase + u * 4.0)
			var out := Vector3(-cos(angle), 0.0, sin(angle))
			var across := Vector3(sin(angle), 0.0, cos(angle))
			var wave := phase + u * 8.0 + rng.randf_range(-0.62, 0.62)
			var top := 0.442 + 0.017 * layer + rng.randf_range(-0.016, 0.009)
			var low := (0.184 + length * 0.784) * rng.randf_range(0.88, 1.13)
			low *= 1.0 - edge * (0.142 + 0.184 * cos(wave)) - 0.055 * layer
			var spread := rng.randf_range(-0.043, 0.043) + 0.041 * sin(phase + u * 6.0)
			var path := []
			for j in rows:
				var v := float(j) / (rows - 1)
				# A raiz sai tangente ao crânio. Mais amostras na curva
				# da coroa evitam uma linha reta entre a raiz e a orelha.
				var y := lerpf(top, -low, v * (0.43 + v * 0.57))
				# A mecha emerge perto da coroa, desce atrás da orelha
				# e volta para o pescoço, sem duas abas retas de cada lado.
				var drop := smoothstep(0.11, -0.46, y)
				var crown := sqrt(maxf(0.06, 1.0 - pow(maxf(0.0, y) / 0.49, 2.0)))
				var d := 0.429 + width * 0.148 + layer * 0.023 - 0.104 * u * u
				var turn := smoothstep(0.57, 1.0, v)
				d = d * crown - (0.036 + edge * 0.011) * turn
				d += 0.016 * smoothstep(0.165, 0.38, y)
				d += 0.051 * (1.0 - edge) * smoothstep(0.38, 0.205, y) * (1.0 - drop)
				var swing := wave + v * (13.8 if curls else 7.25)
				var ripple := (0.046 if curls else 0.023) * sin(swing)
				var arc := spread * drop + 0.024 * cos(swing) + edge * u * (0.08 - 0.069 * drop) * crown
				# De frente os fios passam ao lado das maçãs. À medida
				# que descem, uma parte cai perto da clavícula.
				var sweep := 0.092 * edge - 0.036 + 0.053 * smoothstep(0.29, 0.46, y)
				var fall := -0.103 + edge * (0.12 + 0.144 * cos(wave))
				var center := Vector3(lerpf(sweep, fall, drop), y, 0.0)
				var point := center + out * (d + ripple * (0.33 + 0.67 * v)) + across * arc
				# A implantação lateral começa sob o cabelo da testa.
				# Afastar só depois da curva evita pontas soltas na raiz.
				var scalp := edge * smoothstep(0.235, 0.475, y)
				point.x = lerpf(point.x, 0.051, scalp * 0.61)
				point.y -= 0.041 * scalp
				point.z *= 0.89 + 0.082 * drop - 0.091 * scalp
				path.append(point)
			var half := lerpf(0.071, 0.032, layer * 0.5) * (1.38 if _compact else 1.0)
			var strand_seed := rng.randf()
			_ribbon(path, across, out, half * rng.randf_range(0.83, 1.10), strand_seed, 0.44 + 0.225 * layer)
			# Mechas externas finas quebram a borda contínua de perfil.
			if layer == 2 and (not _compact or i % 2 == 0):
				for j in rows:
					var v := float(j) / (rows - 1)
					path[j] += out * sin(PI*v) * (0.009 + strand_seed * 0.022)
					path[j] += across * (0.041 * sin(5.2 * v + wave) + 0.007)
				_ribbon(path, across, out, 0.006 + 0.005 * strand_seed, strand_seed + 0.7, 0.93)
				if _ultra:
					_flyaway(path, across, out, strand_seed)


func _dreads(hs: Dictionary, rng: RandomNumberGenerator, cut: String) -> void:
	var length := clampf(float(hs.get("back", 0.2)), 0.2, 1.0)
	var width := clampf(float(hs.get("side", 0.08)), 0.02, 0.21)
	var fine := 0.026 if HairShape._has(cut, ["trança", "braids", "twist"]) else 0.036
	for layer in 2:
		var n := (12 if layer == 0 else 10) if _compact else (17 if layer == 0 else 15)
		for i in n:
			var u := 2.0 * (i + 0.5 * layer) / (n - 1) - 1.0
			var a := u * (1.10 + width * 1.6)
			var out := Vector3(-cos(a), 0.0, sin(a))
			var across := Vector3(sin(a), 0.0, cos(a))
			var low := (0.15 + length * 0.80) * rng.randf_range(0.82, 1.07) * (1.0 - 0.2 * u * u)
			var d := 0.38 + width * 0.5 + 0.045 * layer - 0.07 * u * u
			var stray := rng.randf_range(-0.05, 0.05)
			_rope([Vector3(-0.045, 0.26, 0) + out * (d - 0.10), Vector3(-0.045, 0.10, 0) + out * d,
				Vector3(-0.045, lerpf(0.1, -low, 0.45), 0) + out * (d + 0.03) + across * stray * 0.4,
				Vector3(-0.045, -low, 0) + out * (d - 0.02) + across * stray], fine * rng.randf_range(0.86, 1.15), 7 if _compact else 9, 5 if _compact else 6, rng.randf())


## Rabo de cavalo: elástico, miolo fechado e fitas em volta que abrem no meio e afinam na ponta.
func _pony(hs: Dictionary, rng: RandomNumberGenerator) -> void:
	var width := clampf(0.085 + float(hs.get("side", 0.0)) * 0.15, 0.08, 0.13)
	var curls := bool(hs.get("curly", false))
	_band(width * 0.72)
	var spine := [Vector3(0.05, 0.0, 0.0), Vector3(-0.09, 0.015, 0.0), Vector3(-0.19, -0.06, 0.0), Vector3(-0.235, -0.22, 0.0),
		Vector3(-0.235, -0.42, 0.0), Vector3(-0.215, -0.60, 0.0), Vector3(-0.205, -0.76, 0.0)]
	var girth := [1.1, 0.62, 0.95, 1.12, 1.0, 0.72, 0.34]
	for ring in 3:
		var n := int([6, 8, 10][ring] if _compact else [9, 13, 15][ring])
		for i in n:
			var a := TAU * (i + 0.5 * ring) / n
			var out := Vector3(cos(a), 0.0, sin(a))
			var across := Vector3(-sin(a), 0.0, cos(a))
			var cutoff := rng.randf_range(0.79, 1.065)
			var wave := rng.randf_range(-PI, PI)
			var path := []
			for j in spine.size():
				var v := float(j) / (spine.size() - 1)
				var at: Vector3 = spine[j]
				at.y = at.y * lerpf(1.0, cutoff, v)
				# Perto do elástico o rabo corre para trás: o volume abre para cima e para os lados.
				var face := Vector3(out.x * smoothstep(0.1, 0.4, v), out.x * (1.0 - smoothstep(0.1, 0.4, v)), out.z)
				var ripple := sin(wave + v * (14.0 if curls else 5.0)) * (0.031 if curls else 0.017) * v
				path.append(at + face * (width * float(girth[j]) * (0.42 + 0.27 * ring) + ripple) + across * ripple)
			# Um ponto entre controles arredonda a dobra acima do elástico.
			var curve := _curve(path)
			var total := curve.get_baked_length()
			path.clear()
			var segments := 9 if _compact else (21 if _ultra else 13)
			for j in segments + 1:
				path.append(curve.sample_baked(total * float(j) / segments))
			var strand_seed := rng.randf()
			_ribbon(path, across, out, width * (0.63 if _compact else 0.49), strand_seed, 0.5 + 0.25 * ring)
			if _ultra and ring == 2:
				_flyaway(path, across, out, strand_seed)


## As pontas separam-se da curva principal sem alterar a semente das
## mechas seguintes. A primeira amostra continua presa à própria raiz.
func _flyaway(path: Array, across: Vector3, out: Vector3, phase: float) -> void:
	var strand := []
	for j in path.size():
		var v := float(j) / (path.size() - 1)
		var angle := phase * TAU + v * 9.6
		var radius := smoothstep(0.0, 0.37, v) * (0.022 + 0.015 * v)
		strand.append(path[j] + radius * (out * (0.72 + 0.43 * sin(angle)) + across * cos(angle)))
	_ribbon(strand, across, out, 0.0047, phase + 0.36, 0.99)


func _band(radius: float) -> void:
	_tube([Vector3(-0.055, 0.012, 0), Vector3(-0.085, 0.012, 0), Vector3(-0.115, 0.008, 0)], [radius * 0.96, radius * 1.10, radius * 0.96], 12, 2.0, 0.0, Color(0.05, 0.05, 0.06))


## Trança de três pernas: cada perna percorre um oito deitado, uma passando por cima da outra.
func _plait(knobs: Array, radius: float, seed_: float) -> void:
	var curve := _curve(knobs)
	var total := curve.get_baked_length()
	var turns := total / (radius * 4.4)
	var steps := int(ceil(turns * (8.0 if _compact else (18.0 if _ultra else 12.0))))
	for leg in 3:
		var path := []
		var sizes := []
		for i in steps + 1:
			var v := float(i) / steps
			var at := curve.sample_baked(v * total)
			var along := (curve.sample_baked(minf(total, v * total + 0.02)) - curve.sample_baked(maxf(0.0, v * total - 0.02))).normalized()
			var out := along.cross(Vector3.BACK).normalized()
			var ph := TAU * ((v + 0.16 * v * (v - 1.0)) * turns + leg / 3.0)
			var taper := lerpf(1.0, 0.55, v) * (1.0 - 0.75 * smoothstep(0.95, 1.0, v))
			path.append(at + (Vector3.BACK * sin(ph) * 0.80 + out * sin(ph * 2.0) * 0.36) * radius * taper)
			sizes.append(radius * (0.62 + 0.044 * sin(ph + seed_ * TAU)) * taper)
		_tube(path, sizes, 5 if _compact else (9 if _ultra else 7), 1.0, seed_ + leg * 0.31)
	# Elástico e o tufo que sobra embaixo.
	var tip := curve.sample_baked(total * 0.97)
	for i in 6:
		var a := TAU * i / 6.0
		var out := Vector3(cos(a), 0.0, sin(a))
		_ribbon([tip + out * radius * 0.15, tip + out * radius * 0.42 + Vector3.DOWN * 0.05, tip + out * radius * 0.3 + Vector3.DOWN * 0.12],
			Vector3(-sin(a), 0, cos(a)), out, radius * 0.4, seed_ + i * 0.17, 0.9)


func _rope(knobs: Array, radius: float, rows: int, sides: int, seed_: float) -> void:
	var curve := _curve(knobs)
	var total := curve.get_baked_length()
	var path := []
	var sizes := []
	if _ultra:
		rows += 5
		sides += 2
	for i in rows + 1:
		var v := float(i) / rows
		path.append(curve.sample_baked(v * total))
		sizes.append(radius * (1.0 - 0.75 * smoothstep(0.90, 1.0, v)))
	_tube(path, sizes, sides, 1.0, seed_)


func _curve(knobs: Array) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.01 if _ultra else 0.02
	for i in knobs.size():
		var pull: Vector3 = (knobs[mini(i + 1, knobs.size() - 1)] - knobs[maxi(i - 1, 0)]) * 0.17
		c.add_point(knobs[i], -pull, pull)
	return c


func _tube(path: Array, sizes: Array, sides: int, kind: float, seed_: float, tone := Color.WHITE) -> void:
	var base := _pts.size()
	var run := 0.0
	for i in path.size():
		var along: Vector3 = (path[mini(path.size() - 1, i + 1)] - path[maxi(0, i - 1)]).normalized()
		var x := along.cross(Vector3.BACK)
		x = x.normalized() if x.length() > 0.05 else along.cross(Vector3.RIGHT).normalized()
		var z := x.cross(along).normalized()
		if i > 0:
			run += (path[i] as Vector3).distance_to(path[i - 1])
		for k in sides + 1:
			var a := TAU * k / sides
			var n := x * cos(a) + z * sin(a)
			_put(path[i] + n * float(sizes[i]), n, Vector2(float(k) / sides, run / maxf(0.001, float(sizes[0]))), Vector2(kind, seed_), tone if kind > 1.5 else Color(0.89, 0.5 + 0.5 * along.x, 0.5 + 0.5 * along.z))
			if i > 0 and k > 0:
				var q := base + i * (sides + 1) + k
				_tri.append_array([q - sides - 2, q, q - sides - 1, q - sides - 2, q - 1, q])


## Fita de três colunas levemente abaulada. `depth` clareia as camadas de fora.
func _ribbon(path: Array, across: Vector3, out: Vector3, half: float, seed_: float, depth: float) -> void:
	var base := _pts.size()
	for i in path.size():
		var v := float(i) / (path.size() - 1)
		var w := half * (0.71 + 0.29 * sin(v * PI)) * (1.0 - 0.96 * smoothstep(0.59, 1.0, v))
		var along: Vector3 = (path[mini(path.size() - 1, i + 1)] - path[maxi(0, i - 1)]).normalized()
		# Acompanhar a curva também na dobra do rabo perto do elástico.
		var axis := across - along * along.dot(across)
		if axis.length_squared() < 0.018:
			axis = along.cross(Vector3.BACK)
		var turn := 0.46 * sin(v * 5.0 + 18.0 * seed_) * v
		axis = axis.normalized().rotated(along, turn)
		var n := axis.cross(along)
		if n.dot(out) < 0.0:
			n = -n
		var data := Color(depth, 0.5 + 0.5 * along.x, 0.5 + 0.5 * along.z)
		for k in 3:
			var u := float(k) - 1.0
			_put(path[i] + axis * u * w - n * absf(u) * w * 0.31, (n + axis * u * 0.60).normalized(), Vector2(k * 0.5, v), Vector2(0.0, seed_), data)
			if i > 0 and k > 0:
				var q := base + i * 3 + k
				_tri.append_array([q - 4, q - 3, q, q - 4, q, q - 1])


## Coque: a massa dá a volta no elástico, com as mechas em espiral.
func _coil(r: Rig2D) -> void:
	var curly := bool(r.hair_shape.get("curly", false))
	var woven := String(r._hair_style.get("knot", "")) == "woven"
	var groups := 13.0 if curly else (9.0 if woven else 5.0)
	var phase := float(int(r.face.get("hair_seed", 5)) % 31) * 0.611
	var sides := 29 if _compact else (56 if _ultra else 40)
	var rows := 11 if _compact else (21 if _ultra else 15)
	for j in rows:
		var v := float(j) / (rows - 1)
		var arc := v * PI
		for i in sides + 1:
			var a := TAU * i / sides
			var spin := (a + v * 1.9 + 0.09 * sin(a * 3.0 + phase)) * groups
			var fold := sin(arc) * (0.95 + (0.09 if curly else 0.05) * sin(spin))
			if curly:
				fold += sin(arc) * 0.05 * sin(2.77 * arc + 11.0 * a + phase)
			var y := -0.80 * cos(arc) - smoothstep(0.81, 1.0, v) * 0.26 + 0.05 * fold * cos(spin)
			var p := Vector3(cos(a) * fold, y, sin(a) * fold * 0.94)
			var groove := 0.62 + 0.38 * (0.5 + 0.5 * sin(spin))
			_put(p, (p + Vector3(0, 0.1 * cos(arc), 0)).normalized() if p.length() > 0.01 else Vector3.UP, Vector2(spin / TAU, v * 2.0), Vector2(1.0, phase), Color(groove, groove, groove))
			if i > 0 and j > 0:
				var q := j * (sides + 1) + i
				_tri.append_array([q - sides - 2, q - sides - 1, q, q - sides - 2, q, q - 1])


func _put(p: Vector3, n: Vector3, uv: Vector2, kind: Vector2, tone: Color) -> void:
	_pts.append(p)
	_nrm.append(n)
	_uv.append(uv)
	_kind.append(kind)
	_col.append(tone)
