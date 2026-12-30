extends SceneTree
## godot --headless --script res://tools/limb_shape_probe.gd
## Inspeciona os dados enviados à GPU, inclusive nas costuras UV.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _measure(body: Human3D, div: String) -> void:
	var d := HumanData.get_one()
	var src := HumanShape.flexion()
	var skin := body.mesh_i.mesh.surface_get_arrays(0)
	var packed: PackedFloat32Array = skin[Mesh.ARRAY_CUSTOM0]
	var offset := int(d.info.parts.body[0])
	var consistent := true
	var stable := true
	var peaks := [Vector4.ZERO, Vector4.ZERO]
	var cap := Vector2.ZERO
	var shin := Vector2.ZERO
	for i in packed.size() / 4:
		var id := d.rpos[offset + i]
		var t := d.pos[id]
		var u := packed[4 * i + 3]
		var s := 0 if t.z > 0.0 else 1
		var z := absf(t.z)
		consistent = consistent and is_finite(u) and src[id] == u and absf(u) < 0.12
		if t.y < -7.2 or z > 4.7:
			stable = stable and absf(u) < 0.00001
		var peak: Vector4 = peaks[s]
		if absf(t.y + 3.69) < 0.225 and absf(z - 1.58) < 0.24:
			cap[s] = maxf(cap[s], body.shape_pos[id].x)
		elif absf(t.y + 4.49) < 0.225 and absf(z - 1.71) < 0.24:
			shin[s] = maxf(shin[s], body.shape_pos[id].x)
		if t.y > 3.7 and z > 2.0:
			peak.x = maxf(peak.x, u)
		elif t.y > 3.7 and t.x > 0.8 and z < 1.18:
			peak.y = maxf(peak.y, u)
		elif absf(t.y + 3.69) < 0.25 and t.x > 0.45:
			peak.z = maxf(peak.z, u)
		elif t.y < -4.3 and t.x < -0.1:
			peak.w = maxf(peak.w, u)
		peaks[s] = peak
	_check(consistent, "Sinal de deformação na costura " + div)
	_check(stable, "Deslocamento em mão ou pé " + div)
	# Projeção da patela em dm em relação ao perfil da tíbia.
	var projection := (cap - shin) / body.unit
	_check(absf(projection.x - projection.y) < 0.01, "Assimetria de joelho " + div)
	for s in 2:
		_check(shin[s] > 0.0 and projection[s] > 0.21 and projection[s] < 0.52, "Perfil da patela " + div)
		var peak: Vector4 = peaks[s]
		_check(peak.x > 0.05 and peak.y > 0.03, "Bíceps e peitoral " + div)
		_check(peak.z > 0.03 and peak.w > 0.018, "Patela e panturrilha " + div)


func _run(w: GameWorld, div: String, boxing: bool) -> void:
	var f := FighterGenerator.make(w, div, 74.0, 28, false, "BRA")
	if boxing:
		f.look.bx_div = 2
	var rig := Rig2D.from_fighter(w, f, 1.0)
	var holder := Node3D.new()
	var body := Human3D.make(rig, holder)
	Studio._stand(body, rig)
	_check(rig.boxing == boxing, "Modalidade " + div)
	_measure(body, div)
	for s in 2:
		var arm := Body3D.side_bone(s, Body3D.P_UARM)
		var start: Vector3 = body._limb[arm][0]
		var before: Vector2 = body.surface.get_shader_parameter("press")
		var elbow := start + Vector3.RIGHT * rig.upper_arm
		body.pose_limb(arm, start, elbow, Vector3.UP)
		body.pose_limb(arm + 1, elbow, elbow + Vector3.UP * rig.forearm, Vector3.RIGHT)
		body.settle(Vector3.INF, Vector3(25, 6, 0))
		var after: Vector2 = body.surface.get_shader_parameter("press")
		_check(after[s] > 0.86 and after[s] > before[s], "Projeção do ombro " + div)
		_check(is_equal_approx(before[1 - s], after[1 - s]), "Outro lado do peitoral " + div)
		body.settle(Vector3.INF, Vector3(25, 6, 0))
		_check(after == body.surface.get_shader_parameter("press"), "Repetição da pose " + div)
	holder.free()


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 52
	for div: String in ["M77", "F57", "M120"]:
		for boxing: bool in [false, true]:
			_run(world, div, boxing)
	print("Forma muscular · %d verificações · %d falhas" % [checks, failures])
	quit(int(failures > 0))
