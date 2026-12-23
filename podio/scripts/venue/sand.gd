class_name Sand
extends Node3D
## Areia em 3D: malha com relevo e um mapa de marcas que muda durante o jogo (pegadas, mergulhos, quique da bola).

const Bn = preload("res://scripts/athlete/bones.gd")
var area: Rect2
var res := 0.035
var nx := 0
var nz := 0
var h := PackedFloat32Array()
var tex: ImageTexture
var mat: ShaderMaterial
var grains: Array = []
var _g := 0
var _dirty := false
var _wait := 0.0
var _feet := {}                    # atleta -> [pé e no chão, pé d no chão, posição e, posição d]


## big: tamanho do pano em volta (0 = só a caixa). wear: quantas pegadas antigas.
static func make(parent: Node3D, r: Rect2, y := 0.0, big := 0.0, wear := 260, o: Dictionary = {}) -> Sand:
	var s := Sand.new()
	s.area = r
	s.res = float(o.get("res", 0.035))
	parent.add_child(s)
	s.position.y = y
	s.nx = int(r.size.x / s.res)
	s.nz = int(r.size.y / s.res)
	s.h.resize(s.nx * s.nz)
	var rg := RandomNumberGenerator.new()
	rg.seed = 12
	for i in wear:
		var p := r.position + Vector2(rg.randf(), rg.randf()) * r.size
		var a := rg.randf() * TAU
		s.foot(Vector3(p.x, 0, p.y), a, rg.randf_range(0.35, 0.8))
	# caixa de salto (sem pano em volta): nivelada, rastelada e molhada; praia: montinhos, marolas e passada de rodo
	var d := {"rastelo": 1.0, "montes": 0.12, "umido": 0.35, "marolas": 0.0} if big <= 0.0 else {"rastelo": 0.3, "montes": 0.45, "umido": 0.0, "marolas": 1.0}
	d["dir_r"] = Vector2(1, 0) if r.size.x >= r.size.y else Vector2(0, 1)
	d.merge(o)
	o = d
	s.mat = s._material(o)
	s._plane(r, 0.04 if big <= 0.0 else (0.06 if Stage.quality >= 2 else 0.08), s.mat)
	if big > 0.0:
		var o2 := o.duplicate()
		o2["rastelo"] = 0.0
		var m2 := s._material(o2)
		var c := r.get_center()
		var hb := big * 0.5
		# quatro panos em volta da caixa deformável
		for q: Array in [[-hb, -hb, hb, r.position.y - c.y], [-hb, r.end.y - c.y, hb, hb], [-hb, r.position.y - c.y, r.position.x - c.x, r.end.y - c.y], [r.end.x - c.x, r.position.y - c.y, hb, r.end.y - c.y]]:
			s._plane(Rect2(c.x + float(q[0]), c.y + float(q[1]), float(q[2]) - float(q[0]), float(q[3]) - float(q[1])), 0.16, m2)
	for i in 5:
		s.grains.append(Fx.burst(s, "areia", 70))
	s._upload()
	return s


func _material(o: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/areia3d.gdshader")
	if tex == null:
		tex = ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RF, h.to_byte_array()))
	m.set_shader_parameter("marcas", tex)
	m.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	m.set_shader_parameter("relevo", Build.relief("areia"))
	for k: String in o:
		if k != "res":
			m.set_shader_parameter(k, o[k])
	return m


func _plane(r: Rect2, step: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = r.size
	pm.subdivide_width = clampi(int(r.size.x / step), 1, 420)
	pm.subdivide_depth = clampi(int(r.size.y / step), 1, 420)
	mi.mesh = pm
	mi.material_override = m
	mi.position = Vector3(r.get_center().x, 0, r.get_center().y)
	mi.custom_aabb = AABB(Vector3(-r.size.x * 0.5, -0.3, -r.size.y * 0.5), Vector3(r.size.x, 0.6, r.size.y))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Afunda uma elipse (meia largura a, meio comprimento b) virada para yaw; a areia deslocada vira borda.
func dent(p: Vector3, yaw: float, a: float, b: float, deep: float, rim := 0.35) -> void:
	var q := to_local(p) if is_inside_tree() else p
	var cx := (q.x - area.position.x) / res
	var cz := (q.z - area.position.y) / res
	var R := maxf(a, b) * 1.7 / res
	var ca := cos(yaw)
	var sa := sin(yaw)
	for j in range(maxi(0, int(cz - R)), mini(nz, int(cz + R) + 2)):
		for i in range(maxi(0, int(cx - R)), mini(nx, int(cx + R) + 2)):
			var dx := (i + 0.5 - cx) * res
			var dz := (j + 0.5 - cz) * res
			var u := Vector2((dx * ca - dz * sa) / a, (dx * sa + dz * ca) / b).length()
			if u > 1.65:
				continue
			var k := j * nx + i
			var v := h[k]
			if u < 1.0:
				h[k] = lerpf(v, minf(v, 0.0) * 0.35 - deep, (1.0 - u * u) * 0.92 + 0.08)
			else:
				h[k] = minf(v + deep * rim * sin(PI * (u - 1.0) / 0.65), 0.05)
	_dirty = true


func foot(p: Vector3, yaw: float, k := 1.0) -> void:
	var f := Vector3(sin(yaw), 0, cos(yaw))
	dent(p - f * 0.07, yaw, 0.052, 0.075, 0.034 * k)
	dent(p + f * 0.06, yaw, 0.062, 0.095, 0.040 * k)


func puff(p: Vector3, dir := Vector3.UP) -> void:
	if not Sport.draw_anim:
		return
	_g = (_g + 1) % grains.size()
	Fx.at(grains[_g], Vector3(p.x, global_position.y + 0.04, p.z), dir)


## Marca os pés de quem está em cima e devolve a poeira de quem corre ou cai.
func track(list: Array, dt: float) -> void:
	if not Sport.draw_anim:
		return
	for a: Athlete in list:
		if not is_instance_valid(a) or not a.visible:
			continue
		var st: Array = _feet.get(a, [false, false, Vector3.ZERO, Vector3.ZERO])
		for s in 2:
			var b := Bn.PE_E if s == 0 else Bn.PE_D
			var p := a.sk.global_transform * a.sk.get_bone_global_pose(b).origin
			var v := ((p - (st[2 + s] as Vector3)) / maxf(dt, 0.001)).length()
			var low := p.y - global_position.y < 0.135
			if low and not st[s]:
				var f := a.sk.global_transform.basis * (a.sk.get_bone_global_pose(b).basis * Vector3(0, 0, 1))
				if area.has_point(Vector2(p.x, p.z)):
					foot(p + Vector3(f.x, 0, f.z) * 0.05, atan2(f.x, f.z), clampf(0.7 + v * 0.06, 0.7, 1.35))
				if v > 3.0:
					puff(p, (Vector3.UP * 0.9 - Vector3(f.x, 0, f.z) * 0.6).normalized())
			st[s] = p.y - global_position.y < 0.155
			st[2 + s] = p
		var hp := a.sk.global_transform * a.sk.get_bone_global_pose(0).origin
		if hp.y - global_position.y < 0.42 and area.has_point(Vector2(hp.x, hp.z)):
			# corpo no chão: mergulho ou queda
			if _wait <= 0.0:
				var z := a.sk.global_transform.basis.z
				dent(hp, atan2(z.x, z.z), 0.17, 0.30, 0.05, 0.5)
				if (hp - (st[2] as Vector3)).length() > 0.0 and not bool(st[4] if st.size() > 4 else false):
					puff(hp)
			if st.size() > 4:
				st[4] = true
			else:
				st.append(true)
		elif st.size() > 4:
			st[4] = false
		_feet[a] = st
	_wait -= dt
	if _dirty and _wait <= 0.0:
		_wait = 0.06
		_upload()


func _upload() -> void:
	_dirty = false
	if tex != null and Sport.draw_anim:
		tex.update(Image.create_from_data(nx, nz, false, Image.FORMAT_RF, h.to_byte_array()))
