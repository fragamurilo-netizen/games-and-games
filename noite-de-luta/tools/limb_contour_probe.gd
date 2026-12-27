extends SceneTree
## godot --headless --script res://tools/limb_contour_probe.gd
## Isola a escultura da pele das medidas da ficha e da pose dos ossos.
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _surface(p: PackedVector3Array, a: int, b: int, c: int) -> Vector3:
	return (p[b] - p[a]).cross(p[c] - p[a])


func _run(w: GameWorld, div: String) -> void:
	var f := FighterGenerator.make(w, div, 72.0, 26, false, "BRA")
	var r := Rig2D.from_fighter(w, f, 1.0)
	var d := HumanData.get_one()
	var p := d.pos.duplicate()
	HumanShape.sculpt(r, d, p)
	var wrist := d.joints[d.joint_id["l-hand"]]
	var axis := wrist.direction_to(d.joints[d.joint_id["l-finger-3-1"]])
	var ankle := d.joints[d.joint_id["l-ankle"]]
	var knee := d.joints[d.joint_id["l-knee"]]
	var stable := true
	var inverted := 0
	var peaks := [Vector4.ZERO, Vector4.ZERO]
	var tris: PackedInt32Array = d.tris.body
	for j in range(0, tris.size(), 3):
		var a := d.rpos[tris[j]]
		var q := d.pos[a]
		var s := 0 if q.z > 0.0 else 1
		q.z = absf(q.z)
		var height := d.pos[a].distance_to(p[a])
		var peak: Vector4 = peaks[s]
		if q.y < -7.11:
			var u := q - ankle
			if u.y <= -0.59 or u.x >= 1.51:
				stable = stable and height < 0.00001
			if u.x > 0.45 and u.x < 1.24:
				peak.x = maxf(peak.x, p[a].y - d.pos[a].y)
			elif absf(u.x) < 0.25:
				peak.y = maxf(peak.y, absf(p[a].z - d.pos[a].z))
		elif q.z > 4.0 and q.y > 0.5:
			var reach := (q - wrist).dot(axis)
			if reach > 1.13:
				stable = stable and height < 0.00001
			elif reach > 0.21:
				peak.z = maxf(peak.z, height)
		elif absf(q.y - knee.y) < 0.23 and q.x > knee.x + 0.38:
			peak.w = maxf(peak.w, p[a].x - d.pos[a].x)
		else:
			continue
		peaks[s] = peak
		var b := d.rpos[tris[j + 1]]
		var c := d.rpos[tris[j + 2]]
		if _surface(d.pos, a, b, c).dot(_surface(p, a, b, c)) < 0.0:
			inverted += 1
	print(div, " picos ", peaks, " invertidos ", inverted)
	_check(stable, div + " deslocou a sola ou a ponta de um dedo")
	_check(inverted == 0, div + " inverteu uma face da pele")
	for v: Vector4 in peaks:
		_check(v.x > 0.027 and v.x < 0.095, div + " arco e peito do pé")
		_check(v.y > 0.031 and v.y < 0.10, div + " perfil do tornozelo")
		_check(v.z > 0.026 and v.z < 0.095, div + " arco da mão")
		_check(v.w > 0.08 and v.w < 0.30, div + " projeção da patela")


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 124
	for div: String in ["M61", "M77", "F57", "M120"]:
		_run(w, div)
	print("Contornos das extremidades · %d verificações · %d falhas" % [checks, failures])
	quit(int(failures > 0))
