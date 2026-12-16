class_name GoreFx
extends Node3D
## Sangue que respinga de verdade (GDD cap. 4.3): cada impacto lança gotas com a velocidade e a
## direção do tiro ou do golpe (a maior parte sai pelo lado de saída, um pouco volta na direção
## de quem atirou). Cada gota voa com gravidade e, onde bate, vira um decalque que fica: no chão
## empoça, na parede escorre, no teto pinga. O sangue seca e escurece com as horas do jogo e só
## some quando alguém limpa (`clean_around`) ou quando passa do limite do menu "Violência".
##
## Também cuida do resto do tiroteio que fica no mundo: furo de bala por material (com faísca no
## metal e poeira no reboco), cápsulas no chão (a perícia recolhe), ferimento preso ao osso de
## quem levou o tiro, rastro de quem foge sangrando, poça embaixo de quem caiu e o jato do toco.
## Todas as texturas são geradas aqui, sem arquivo de fora.

static var current: GoreFx

const BLOOD_FRESH := Color(0.42, 0.015, 0.02)
const BLOOD_DRY := Color(0.17, 0.035, 0.03)
const MASK_WORLD := 1 | 4 | 32 | 64          # chão, prédios, objetos e veículos (não as pessoas)
const MAX_DROPS := 700
const MAX_CASINGS := 400

var _drops: Array = []                       # {p, v, life, kind, s}
var _mm: MultiMeshInstance3D
var _mm_cas: MultiMeshInstance3D
var _casings: Array = []                     # Transform3D das cápsulas paradas no chão
var _decals: Array = []                      # {node, born, kind, grow, len, top}
var _jets: Array = []
var _tex: Dictionary = {}
var _dry_t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	current = self
	name = "Sangue"
	_rng.seed = 7171
	_make_textures()
	_mm = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.2
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	sm.material = m
	mm.mesh = sm
	mm.instance_count = MAX_DROPS
	mm.visible_instance_count = 0
	_mm.multimesh = mm
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mm)
	_mm_cas = MultiMeshInstance3D.new()
	var mc := MultiMesh.new()
	mc.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0048
	cm.bottom_radius = 0.0048
	cm.height = 0.02
	cm.radial_segments = 8
	cm.rings = 1
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.78, 0.6, 0.28)
	brass.metallic = 0.9
	brass.roughness = 0.3
	cm.material = brass
	mc.mesh = cm
	mc.instance_count = MAX_CASINGS
	mc.visible_instance_count = 0
	_mm_cas.multimesh = mc
	add_child(_mm_cas)


func _exit_tree() -> void:
	if current == self:
		current = null


# ------------------------------------------------------------------ texturas

func _make_textures() -> void:
	for i in 5:
		_tex["respingo%d" % i] = _splat_tex(i, 256, 0.55, 14)
	_tex["gota"] = _splat_tex(9, 64, 0.8, 0)
	_tex["poca"] = _splat_tex(21, 256, 0.85, 4)
	_tex["escorrido"] = _drip_tex(33)
	_tex["ferida"] = _wound_tex()
	_tex["furo_alvenaria"] = _hole_tex(Color(0.08, 0.07, 0.06), Color(0.55, 0.52, 0.48), 0.28)
	_tex["furo_metal"] = _hole_tex(Color(0.04, 0.04, 0.05), Color(0.75, 0.74, 0.72), 0.18)
	_tex["furo_madeira"] = _hole_tex(Color(0.1, 0.06, 0.03), Color(0.75, 0.6, 0.4), 0.24)
	_tex["orm_molhado"] = _flat_tex(Color(1.0, 0.12, 0.0))
	_tex["orm_seco"] = _flat_tex(Color(1.0, 0.75, 0.0))


func _flat_tex(c: Color) -> ImageTexture:
	var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	im.fill(c)
	return ImageTexture.create_from_image(im)


## Mancha de sangue: forma irregular (ruído + queda radial), borda mais escura (o sangue seca
## primeiro na borda) e gotas-satélite em volta.
func _splat_tex(seed_v: int, n: int, core: float, satellites: int) -> ImageTexture:
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = seed_v
	fn.frequency = 3.2 / float(n)
	fn.fractal_octaves = 4
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var sats: Array = []
	for k in satellites:
		var ang := r.randf() * TAU
		var dist := r.randf_range(0.32, 0.48)
		sats.append([Vector2(0.5, 0.5) + Vector2(cos(ang), sin(ang)) * dist, r.randf_range(0.008, 0.035)])
	for y in n:
		for x in n:
			var uv := Vector2(float(x) / n, float(y) / n)
			var d := uv.distance_to(Vector2(0.5, 0.5)) * 2.0
			var v := fn.get_noise_2d(x, y) * 0.55 + (core - d)
			var a := smoothstep(0.0, 0.06, v)
			for s: Array in sats:
				var ds := uv.distance_to(s[0]) / float(s[1])
				a = maxf(a, smoothstep(1.0, 0.7, ds))
			var edge := 1.0 - smoothstep(0.0, 0.18, v)
			var shade := 0.85 + 0.15 * fn.get_noise_2d(x * 3.0, y * 3.0) - edge * 0.35
			im.set_pixel(x, y, Color(shade, shade, shade, a))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


## Escorrido de parede: filete que desce e engrossa na ponta (a gota acumulada).
func _drip_tex(seed_v: int) -> ImageTexture:
	var w := 64
	var h := 256
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = seed_v
	fn.frequency = 0.04
	for y in h:
		var t := float(y) / h
		var cx := 0.5 + fn.get_noise_1d(y) * 0.06
		var wid := lerpf(0.22, 0.07, t) + (0.1 * smoothstep(0.88, 1.0, t))
		for x in w:
			var u := float(x) / w
			var a := smoothstep(wid, wid * 0.6, absf(u - cx))
			a *= smoothstep(1.0, 0.97, t) if t > 0.97 else 1.0
			var shade := 0.8 + 0.2 * (1.0 - absf(u - cx) / maxf(wid, 0.01))
			im.set_pixel(x, y, Color(shade, shade, shade, a))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


## Ferida de entrada: furo escuro, anel de pele machucada e sangue em volta.
func _wound_tex() -> ImageTexture:
	var n := 128
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = 4
	fn.frequency = 0.05
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(Vector2(n * 0.5, n * 0.5)) / (n * 0.5)
			var nz := fn.get_noise_2d(x, y) * 0.25
			var c := Color(0.55, 0.05, 0.05)
			var a := smoothstep(0.95, 0.55, d + nz)
			if d < 0.16:
				c = Color(0.06, 0.0, 0.0)
			elif d < 0.28:
				c = Color(0.28, 0.02, 0.02)
			# escorre para baixo (v cresce para baixo na textura)
			if y > n * 0.5 and absf(x - n * 0.5) < n * 0.1 * (1.0 - float(y) / n) + 2.0:
				a = maxf(a, 0.85 * (1.0 - float(y - n * 0.5) / (n * 0.5)))
			im.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


func _hole_tex(inner: Color, chip: Color, chip_r: float) -> ImageTexture:
	var n := 64
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = 12
	fn.frequency = 0.12
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(Vector2(n * 0.5, n * 0.5)) / (n * 0.5)
			var nz := fn.get_noise_2d(x, y) * 0.3
			var c := chip
			var a := smoothstep(chip_r * 3.2, chip_r * 2.0, d + nz) * 0.75
			if d < chip_r:
				c = inner
				a = 1.0
			elif d < chip_r * 1.35:
				c = inner.lerp(chip, 0.4)
				a = 0.95
			im.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


# ------------------------------------------------------------------ respingos

## Respingo de um impacto. `amount` ~ dano aplicado; `dir` = direção do tiro ou do golpe.
func spray(at: Vector3, dir: Vector3, amount: float, kind := "perfuracao") -> void:
	var n := clampi(int(amount * 0.7), 3, 60)
	if kind == "contusao" or kind == "hematoma":
		n = mini(n, 4)
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	for i in n:
		var back := _rng.randf() < 0.3
		var base := -d if back else d
		var cone := 0.9 if kind == "corte" else 0.45
		var v := (base + Vector3(_rng.randf_range(-cone, cone), _rng.randf_range(-0.25, cone), _rng.randf_range(-cone, cone))).normalized()
		var spd := _rng.randf_range(1.0, 3.0) if back else _rng.randf_range(2.0, 7.5)
		if kind == "corte":
			# golpe de lâmina joga sangue em leque, no sentido do arco
			spd *= 0.7
		_add_drop(at, v * spd, "sangue", _rng.randf_range(0.006, 0.02) * (1.0 + amount / 80.0))


func _add_drop(p: Vector3, v: Vector3, kind: String, s: float, life := 3.0) -> void:
	if _drops.size() >= MAX_DROPS:
		_drops.pop_front()
	_drops.append({"p": p, "v": v, "kind": kind, "s": s, "life": life})


func _physics_process(delta: float) -> void:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var keep: Array = []
	for dr: Dictionary in _drops:
		var p: Vector3 = dr["p"]
		var v: Vector3 = dr["v"]
		var g := 9.8 if dr["kind"] != "poeira" else 1.2
		v.y -= g * delta
		if dr["kind"] == "poeira":
			v *= 1.0 - minf(delta * 3.0, 0.9)
		var np := p + v * delta
		dr["life"] = float(dr["life"]) - delta
		var hit := {}
		if space and dr["kind"] != "poeira":
			var q := PhysicsRayQueryParameters3D.create(p, np, MASK_WORLD)
			q.hit_from_inside = false
			hit = space.intersect_ray(q)
		if hit:
			match String(dr["kind"]):
				"sangue":
					_stain(hit["position"], hit["normal"], float(dr["s"]) * _rng.randf_range(5.0, 11.0), hit.get("collider"))
					continue
				"capsula":
					if v.length() > 1.2:
						v = v.bounce(hit["normal"]) * 0.35
						np = hit["position"] + hit["normal"] * 0.01
					else:
						_settle_casing(hit["position"], hit["normal"])
						continue
				_:
					continue
		if float(dr["life"]) <= 0.0 or np.y < -50.0:
			continue
		dr["p"] = np
		dr["v"] = v
		keep.append(dr)
	_drops = keep
	_draw_drops()
	_tick_jets(delta)
	_tick_decals(delta)


func _draw_drops() -> void:
	var mm := _mm.multimesh
	var n := mini(_drops.size(), MAX_DROPS)
	for i in n:
		var dr: Dictionary = _drops[i]
		var s: float = dr["s"]
		var v: Vector3 = dr["v"]
		var b := Basis.IDENTITY.scaled(Vector3(s, s, s))
		if v.length() > 0.5 and dr["kind"] == "sangue":
			# gota alongada no sentido do voo
			var z := v.normalized()
			var x := z.cross(Vector3.UP)
			if x.length() < 0.01:
				x = Vector3.RIGHT
			x = x.normalized()
			b = Basis(x, z.cross(x).normalized(), z).scaled(Vector3(s, s, s * (1.0 + minf(v.length() * 0.35, 2.5))))
		mm.set_instance_transform(i, Transform3D(b, dr["p"]))
		var c := BLOOD_FRESH
		match String(dr["kind"]):
			"faisca":
				c = Color(1.0, 0.75, 0.3)
			"poeira":
				c = Color(0.62, 0.58, 0.52, 0.6)
			"capsula":
				c = Color(0.78, 0.6, 0.28)
		mm.set_instance_color(i, c)
	mm.visible_instance_count = n


# ------------------------------------------------------------------ decalques

func _decal(at: Vector3, normal: Vector3, size: float, tex: Texture2D, color: Color, cull: int, depth := 0.25) -> Decal:
	var d := Decal.new()
	d.texture_albedo = tex
	d.texture_orm = _tex["orm_molhado"]
	d.modulate = color
	d.albedo_mix = 1.0
	d.cull_mask = cull
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.normal_fade = 0.35
	d.size = Vector3(size, depth, size)
	var y := normal.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	var b := Basis(x, y, z).rotated(y, _rng.randf() * TAU)
	add_child(d)
	d.global_transform = Transform3D(b, at)
	return d


func _limit() -> int:
	return int(Wounds.violence().get("decalques", 400))


func _push_decal(rec: Dictionary) -> void:
	_decals.append(rec)
	var lim := _limit()
	while _decals.size() > lim:
		var old: Dictionary = _decals.pop_front()
		if is_instance_valid(old["node"]):
			(old["node"] as Node).queue_free()


func _stain(at: Vector3, normal: Vector3, size: float, _collider: Object) -> void:
	var tex: Texture2D = _tex["respingo%d" % _rng.randi_range(0, 4)] if size > 0.07 else _tex["gota"]
	var d := _decal(at, normal, clampf(size, 0.03, 0.45), tex, BLOOD_FRESH, ~HumanBuilder.BODY_LAYER & 0xFFFFF)
	var rec := {"node": d, "born": Clock.minutes, "kind": "respingo"}
	_push_decal(rec)
	# na parede, o sangue escorre (se tiver bastante)
	if absf(normal.y) < 0.45 and size > 0.08 and _rng.randf() < 0.7:
		var dd := _decal(at, normal, 0.05, _tex["escorrido"], BLOOD_FRESH, ~HumanBuilder.BODY_LAYER & 0xFFFFF, 0.2)
		var up := Vector3.UP
		var side := normal.cross(up).normalized()
		dd.global_transform = Transform3D(Basis(side, normal.normalized(), up.cross(side).normalized() * -1.0).orthonormalized(), at)
		dd.size = Vector3(clampf(size * 0.22, 0.015, 0.05), 0.2, 0.01)
		_push_decal({"node": dd, "born": Clock.minutes, "kind": "escorrido", "len": _rng.randf_range(0.15, 0.9) * size / 0.2, "top": at, "grow": 0.0})


## Gota pingando no chão (rastro de quem foge ferido).
func drip(at: Vector3, amount: float) -> void:
	var hit := _down(at)
	if hit.is_empty():
		return
	_push_decal({"node": _decal(hit["position"], hit["normal"], _rng.randf_range(0.04, 0.09) * (0.8 + amount * 0.3), _tex["gota"], BLOOD_FRESH, ~HumanBuilder.BODY_LAYER & 0xFFFFF), "born": Clock.minutes, "kind": "gota"})


func _down(at: Vector3) -> Dictionary:
	if not is_inside_tree():
		return {}
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 2.0, MASK_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q)


## Poça embaixo de quem caiu; cresce com `grow_pool`.
func pool(at: Vector3) -> Decal:
	var hit := _down(at)
	var p: Vector3 = hit["position"] if hit else at
	var n: Vector3 = hit["normal"] if hit else Vector3.UP
	var d := _decal(p, n, 0.15, _tex["poca"], BLOOD_FRESH.darkened(0.15), ~HumanBuilder.BODY_LAYER & 0xFFFFF, 0.3)
	_push_decal({"node": d, "born": Clock.minutes, "kind": "poca"})
	return d


func grow_pool(d: Node3D, amount: float) -> void:
	if d == null or not is_instance_valid(d):
		return
	var dec := d as Decal
	var s := minf(dec.size.x + amount * 0.012, 1.9)
	dec.size = Vector3(s, dec.size.y, s)


## Ferimento preso ao osso: acompanha o corpo andando, caindo e no ragdoll.
func wound(nb: Node3D, bone: int, at: Vector3, dir: Vector3, kind: String) -> void:
	var body: Node3D = nb.get("body")
	if body == null:
		return
	var sk: Skeleton3D = body.get_node_or_null("esqueleto")
	if sk == null:
		return
	var att_name := "ferida_%d" % bone
	var att: BoneAttachment3D = sk.get_node_or_null(att_name)
	if att == null:
		att = BoneAttachment3D.new()
		att.name = att_name
		att.bone_idx = bone
		sk.add_child(att)
		att.global_transform = sk.global_transform * sk.get_bone_global_pose(bone)
	if att.get_child_count() > 14:
		att.get_child(0).queue_free()
	var d := Decal.new()
	d.texture_albedo = _tex["ferida"]
	d.texture_orm = _tex["orm_molhado"]
	d.modulate = Color(1, 1, 1)
	d.cull_mask = HumanBuilder.BODY_LAYER
	var s := 0.09 if kind == "perfuracao" else 0.16
	d.size = Vector3(s, 0.16, s * (1.6 if kind == "corte" else 1.25))
	att.add_child(d)
	var y := -dir.normalized()
	var x := y.cross(Vector3.UP)
	if x.length() < 0.05:
		x = Vector3.RIGHT
	x = x.normalized()
	# o "v" da textura (escorrido) aponta para baixo no mundo
	var z := x.cross(y).normalized()
	if z.dot(Vector3.DOWN) < 0.0:
		x = -x
		z = -z
	d.global_transform = Transform3D(Basis(x, y, z), at)
	# a roupa em volta fica encharcada
	var soak := Decal.new()
	soak.texture_albedo = _tex["respingo%d" % _rng.randi_range(0, 4)]
	soak.modulate = BLOOD_FRESH.darkened(0.1)
	soak.cull_mask = HumanBuilder.BODY_LAYER
	soak.size = Vector3(s * 2.6, 0.2, s * 3.4)
	att.add_child(soak)
	soak.global_transform = Transform3D(Basis(x, y, z), at + z * s * 0.8)


## Jato de sangue do toco (pulsa com o coração) por `seconds` segundos.
func stump_jet(node: Node3D, local: Vector3, seconds: float, sk: Skeleton3D = null, parent_bone := -1, cut_bone := -1) -> void:
	_jets.append({"node": node, "local": local, "t": seconds, "sk": sk, "pb": parent_bone, "cb": cut_bone, "beat": 0.0})


func _tick_jets(delta: float) -> void:
	var keep: Array = []
	for j: Dictionary in _jets:
		j["t"] = float(j["t"]) - delta
		if float(j["t"]) <= 0.0 or not is_instance_valid(j["node"]):
			continue
		var node: Node3D = j["node"]
		j["beat"] = float(j["beat"]) + delta
		var pulse := fmod(float(j["beat"]), 0.75) < 0.16
		if pulse:
			var at: Vector3
			var dir: Vector3
			var sk: Skeleton3D = j["sk"] if j["sk"] != null and is_instance_valid(j["sk"]) else null
			if sk:
				var a := (sk.global_transform * sk.get_bone_global_pose(int(j["pb"]))).origin
				var b := (sk.global_transform * sk.get_bone_global_pose(int(j["cb"]))).origin
				at = b
				dir = (b - a).normalized()
			else:
				at = node.global_transform * (j["local"] as Vector3)
				dir = (at - node.global_position).normalized()
			var strength := clampf(float(j["t"]) / 4.0, 0.25, 1.0)
			for k in 2:
				var v := (dir + Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(0.0, 0.3), _rng.randf_range(-0.2, 0.2))).normalized()
				_add_drop(at, v * _rng.randf_range(1.5, 3.8) * strength, "sangue", _rng.randf_range(0.008, 0.016))
		keep.append(j)
	_jets = keep


## O sangue escorre na parede, seca e escurece com as horas do jogo.
func _tick_decals(delta: float) -> void:
	for rec: Dictionary in _decals:
		if rec.get("kind", "") == "escorrido" and float(rec["grow"]) < 1.0:
			var dd: Decal = rec["node"]
			if not is_instance_valid(dd):
				continue
			rec["grow"] = minf(float(rec["grow"]) + delta / 6.0, 1.0)
			var L := float(rec["len"]) * sqrt(float(rec["grow"]))
			dd.size = Vector3(dd.size.x, dd.size.y, maxf(L, 0.01))
			dd.global_position = (rec["top"] as Vector3) + Vector3.DOWN * L * 0.5
	_dry_t += delta
	if _dry_t < 2.0:
		return
	_dry_t = 0.0
	for rec: Dictionary in _decals:
		var d: Decal = rec["node"]
		if not is_instance_valid(d):
			continue
		var age := Clock.minutes - float(rec["born"])
		var k := clampf(age / 240.0, 0.0, 1.0)
		var base := BLOOD_FRESH.darkened(0.15) if rec.get("kind", "") == "poca" else BLOOD_FRESH
		d.modulate = base.lerp(BLOOD_DRY, k)
		if age > 30.0 and d.texture_orm != _tex["orm_seco"]:
			d.texture_orm = _tex["orm_seco"]


## Limpa o sangue num raio (faxina, perícia, o jogador com balde, chuva forte).
func clean_around(at: Vector3, radius: float) -> int:
	var keep: Array = []
	var n := 0
	for rec: Dictionary in _decals:
		var d: Node3D = rec["node"]
		if is_instance_valid(d) and d.global_position.distance_to(at) <= radius:
			d.queue_free()
			n += 1
		elif is_instance_valid(d):
			keep.append(rec)
	_decals = keep
	return n


func decal_count() -> int:
	return _decals.size()


# ------------------------------------------------------------------ tiro no mundo

## Furo de bala numa superfície, com faísca (metal) ou poeira (reboco, concreto, madeira).
func bullet_hole(at: Vector3, normal: Vector3, material: String) -> void:
	var tex: Texture2D = _tex["furo_alvenaria"]
	var spark := false
	match material:
		"lataria", "porta_carro", "motor", "metal":
			tex = _tex["furo_metal"]
			spark = true
		"madeira", "drywall":
			tex = _tex["furo_madeira"]
		"vidro", "carne", "agua", "tecido":
			return
	var d := _decal(at, normal, _rng.randf_range(0.05, 0.08), tex, Color.WHITE, ~HumanBuilder.BODY_LAYER & 0xFFFFF, 0.08)
	d.texture_orm = null
	_push_decal({"node": d, "born": Clock.minutes - 1000.0, "kind": "furo"})
	var n := normal.normalized()
	for i in (6 if spark else 5):
		var v := (n + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.3, 0.7), _rng.randf_range(-0.6, 0.6))).normalized()
		if spark:
			_add_drop(at + n * 0.02, v * _rng.randf_range(3.0, 7.0), "faisca", 0.006, 0.25)
		else:
			_add_drop(at + n * 0.02, v * _rng.randf_range(0.6, 2.2), "poeira", _rng.randf_range(0.02, 0.05), 0.9)


## Cápsula ejetada pela janela da arma (cai, quica e fica no chão).
func eject_casing(at: Vector3, right: Vector3) -> void:
	var v := (right * _rng.randf_range(1.6, 2.6) + Vector3.UP * _rng.randf_range(1.2, 2.2))
	_add_drop(at, v, "capsula", 0.008, 4.0)


func _settle_casing(at: Vector3, normal: Vector3) -> void:
	var mm := _mm_cas.multimesh
	var y := normal.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	# deitada no chão: o eixo do cilindro fica paralelo ao piso
	var b := Basis(y, -x, z).rotated(y, _rng.randf() * TAU)
	_casings.append(Transform3D(b, at + y * 0.005))
	if _casings.size() > MAX_CASINGS:
		_casings.pop_front()
	for i in _casings.size():
		mm.set_instance_transform(i, _casings[i])
	mm.visible_instance_count = _casings.size()


func casings_near(at: Vector3, radius: float) -> int:
	var n := 0
	for t: Transform3D in _casings:
		if t.origin.distance_to(at) <= radius:
			n += 1
	return n


## Clarão, bola de fogo, fumaça, estilhaço e marca preta no chão.
func explosion(at: Vector3, radius: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = 16.0
	l.omni_range = radius * 3.0
	add_child(l)
	l.global_position = at + Vector3.UP * 0.6
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.55, 0.15)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.5, 0.1)
	m.emission_energy_multiplier = 6.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = m
	ball.mesh = sm
	add_child(ball)
	ball.global_position = at + Vector3.UP * 0.4
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * radius * 0.9, 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.45)
	tw.tween_property(l, "light_energy", 0.0, 0.5)
	tw.chain().tween_callback(func() -> void:
		ball.queue_free()
		l.queue_free())
	for i in 40:
		var v := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.2, 1.2), _rng.randf_range(-1, 1)).normalized()
		_add_drop(at + Vector3.UP * 0.3, v * _rng.randf_range(4.0, 14.0), "faisca", 0.012, 0.6)
	for i in 24:
		var v2 := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.4, 1.5), _rng.randf_range(-1, 1)).normalized()
		_add_drop(at + Vector3.UP * 0.5, v2 * _rng.randf_range(1.0, 4.0), "poeira", _rng.randf_range(0.25, 0.6), 2.5)
	var hit := _down(at)
	if hit:
		var d := _decal(hit["position"], hit["normal"], radius * 0.8, _tex["poca"], Color(0.05, 0.045, 0.04, 0.85), ~HumanBuilder.BODY_LAYER & 0xFFFFF, 0.6)
		d.texture_orm = _tex["orm_seco"]
		_push_decal({"node": d, "born": Clock.minutes - 1000.0, "kind": "queimado"})


## Nuvem de fumaça (ou de gás lacrimogêneo, um pouco amarelada).
func smoke(at: Vector3, radius: float, gas: bool) -> void:
	for i in 60:
		var v := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.05, 0.5), _rng.randf_range(-1, 1)) * radius * 0.35
		_add_drop(at + Vector3.UP * 0.3, v, "poeira", _rng.randf_range(0.5, 1.1) * radius / 6.0, _rng.randf_range(6.0, 12.0))
