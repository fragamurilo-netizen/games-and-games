extends SceneTree
## Passa o caminho gravado por `tools/laboratorio_luta.gd` só pelo corpo em pé (`stand_3d.gd`), sem luta nem malha. Serve para
## acertar a passada em segundos: lê caso.bin e escreve o mesmo arquivo com o corpo novo em outra pasta.
##
## godot --headless --path . --script res://tools/base_em_pe.gd -- --de=/tmp/lab/base --para=/tmp/lab/novo --casos=tras,lado [--a=mma --b=boxe]
const Stand := preload("res://scripts/ui/fight2d/stand_3d.gd")
const Flow := preload("res://scripts/ui/fight2d/strike_flow_3d.gd")
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const WIDE := 320
const DT := 1.0 / 60.0

## `--ver=0,90,170` escreve as contas do atleta 0 entre esses quadros.
var _show := PackedStringArray()


func _initialize() -> void:
	var from := "/tmp/lab/base"
	var to := "/tmp/lab/novo"
	var names := PackedStringArray()
	var school := ["mma", "mma"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--de="):
			from = a.get_slice("=", 1)
		elif a.begins_with("--para="):
			to = a.get_slice("=", 1)
		elif a.begins_with("--casos="):
			names = a.get_slice("=", 1).split(",")
		elif a.begins_with("--ver="):
			_show = a.get_slice("=", 1).split(",")
		elif a.begins_with("--a="):
			school[0] = a.get_slice("=", 1)
		elif a.begins_with("--b="):
			school[1] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(to)
	for name in names:
		_run(from, to, name, school)
	quit()


func _run(from: String, to: String, name: String, school: Array) -> void:
	var raw := FileAccess.get_file_as_bytes("%s/%s.bin" % [from, name]).to_float32_array()
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [from, name]))
	var n := raw.size() / WIDE
	var stand := Stand.new()
	var scenes: Array = []
	for i in 2:
		var s := Stand.Scene.new()
		s.manner = manner(school[i])
		s.lead = 0 if bool(info.canhoto[i]) else 1
		s.salt = 0.37 + i * 0.41
		s.build = _build(raw, i, info.ossos[i])
		s.u = s.build.u
		scenes.append(s)
	var mat := Vector2(raw[8], raw[9])
	var spent := 0
	for k in n:
		var at := k * WIDE
		var turned := Vector2(raw[at + 8], raw[at + 9])
		if turned != mat:
			stand.follow_mat(mat, turned)
			mat = turned
		var roots: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		for i in 2:
			var e := at + 10 + i * 155 + 147
			roots[i] = Vector3(raw[e + 1], 0.0, raw[e + 2] + raw[e + 5])
		for i in 2:
			var s: Stand.Scene = scenes[i]
			s.root = roots[i]
			s.foe = stand.seat(1 - i) if stand.live(1 - i) else roots[1 - i]
			s.eyes = s.foe + Vector3.UP * 6.3
			s.far = smoothstep(8.0, 11.0, roots[0].distance_to(roots[1]))
		for i in 2:
			var t0 := Time.get_ticks_usec()
			var pose := stand.drive(i, scenes[i], DT)
			spent += Time.get_ticks_usec() - t0
			if _show.size() == 3 and i == int(_show[0]) and k >= int(_show[1]) and k < int(_show[2]):
				var b: Stand.Body = stand._now[i]
				print("%4d raiz %.2f alvo %.2f v %.2f a %.1f | peso %.2f v %.2f base %.2f | pes %.2f%s %.2f%s %s" % [k, s_root(scenes[i]), b.aim.x, b.aim_v.x, b.aim_a.x, b.com.x, b.vel.x, b.home.x, b.feet[0].ball.x, "^" if b.feet[0].air else " ", b.feet[1].ball.x, "^" if b.feet[1].air else " ", ("para " if b.resting else "") + ("prep%d" % b.ready if b.ready >= 0 else "")])
			_store(raw, at + 10 + i * 155, pose)
	var file := FileAccess.open("%s/%s.bin" % [to, name], FileAccess.WRITE)
	file.store_buffer(raw.to_byte_array())
	file.close()
	DirAccess.copy_absolute("%s/%s.json" % [from, name], "%s/%s.json" % [to, name])
	print("%s: %d quadros, %.3f ms por atleta" % [name, n, spent / 2000.0 / n])


static func s_root(s: Stand.Scene) -> float:
	return s.root.x


static func manner(school: String) -> Stand.Manner:
	var out := Stand.Manner.new()
	for key: String in Stand.SCHOOLS[school]:
		out.set(key, Stand.SCHOOLS[school][key])
	return out


## Os ossos do atleta medidos no primeiro quadro em que ele está em pé.
func _build(raw: PackedFloat32Array, i: int, bones: Array) -> Flow.Build:
	var m := Flow.Build.new()
	m.u = float(bones[5])
	m.upper = float(bones[1]) * m.u
	m.fore = float(bones[2]) * m.u
	m.thigh = float(bones[3]) * m.u
	m.shin = float(bones[4]) * m.u
	m.leg = m.thigh + m.shin
	m.foot = Flow.FOOT * m.u
	var at := 30 * WIDE + 10 + i * 155
	var p := PackedVector3Array()
	for k in LooseBody.COUNT:
		p.append(Vector3(raw[at + k * 3], raw[at + k * 3 + 1], raw[at + k * 3 + 2]))
	m.trunk = p[LooseBody.HIP].distance_to(p[LooseBody.NECK])
	m.stalk = p[LooseBody.NECK].distance_to(p[LooseBody.HEAD])
	m.half = p[LooseBody.HP].distance_to(p[LooseBody.HP + 1]) * 0.5
	var fx := Vector3(raw[at + 105], raw[at + 106], raw[at + 107])
	var fz := Vector3(raw[at + 114], raw[at + 115], raw[at + 116])
	var chest := Basis(fx, fz.cross(fx), fz)
	for k in 2:
		m.shoulder[k] = chest.transposed() * (p[LooseBody.SH + k] - p[LooseBody.NECK])
	return m


func _store(raw: PackedFloat32Array, at: int, pose: Stand.Pose) -> void:
	for set in 2:
		for k in LooseBody.COUNT:
			for axis in 3:
				raw[at + set * 51 + k * 3 + axis] = pose.at[k][axis]
	var pelvis := LooseBody._basis(pose.pel, pose.at[LooseBody.HP] - pose.at[LooseBody.HP + 1])
	var chest := LooseBody._basis(pose.che, pose.at[LooseBody.SH] - pose.at[LooseBody.SH + 1])
	var n := at + 102
	for v: Vector3 in [pelvis.x, chest.x, pose.gaze, pelvis.z, chest.z]:
		for axis in 3:
			raw[n] = v[axis]
			n += 1
