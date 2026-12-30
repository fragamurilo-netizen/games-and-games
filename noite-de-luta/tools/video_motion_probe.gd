extends SceneTree
## godot --headless --script res://tools/video_motion_probe.gd [-- --file=/pasta/Gancho.cpm.json]
## Só usa sua pasta temporária, sem escrever nas capturas do jogador.
const Video := preload("res://scripts/ui/fight2d/video_motion.gd")
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)


func _fixture() -> Dictionary:
	var d := {"format":"CPM1", "technique":"gancho", "side":"L", "duration":0.5, "contact":0.4, "measured":15, "frames":[]}
	for n in 16:
		var a := sin(PI * n / 15.0)
		var row := []
		for v: Vector3 in [Vector3.UP, Vector3.BACK, Vector3.DOWN, Vector3.UP,
			Vector3(a, -0.6, -0.4), Vector3(1, 1.0 - a, 0.12), Vector3(0.3 + a, -1.0 + a, 0.4),
			Vector3.DOWN, Vector3.RIGHT, Vector3.DOWN, Vector3.DOWN, Vector3.RIGHT]:
			var unit := v.normalized()
			row.append_array([unit.x, unit.y, unit.z])
		d.frames.append(row)
	return d


func _reject(d: Dictionary) -> void:
	for pair: Array in [["format", 1], ["technique", "../via"], ["side", 1], ["side", "X"], ["contact", 0.98],
		["duration", 0], ["measured", 12], ["measured", 14.5], ["duration", INF], ["frames", []], ["imagem", {}]]:
		var bad := d.duplicate(true)
		bad[pair[0]] = pair[1]
		_check(not Video.valid(bad), "Estrutura inválida aceita em " + str(pair[0]))
	for x: Variant in [null, "4", false, 1.3, 0.3, NAN, -INF, {}, []]:
		var bad := d.duplicate(true)
		bad.frames[0][0] = x
		_check(not Video.valid(bad), "Coordenada inválida aceita")
	var huge := Video._folder + "grande.json"
	var f := FileAccess.open(huge, FileAccess.WRITE)
	f.store_string(JSON.stringify(d) + " ".repeat(Video.MAX_BYTES))
	f.close()
	_check(Video.read(huge).is_empty(), "Arquivo grande demais")
	DirAccess.remove_absolute(huge)


func _motion(d: Dictionary) -> void:
	var key := String(d.technique)
	_check(Video.install(d) and Video.install(d), "Instalar e substituir " + key)
	Video._loaded = false
	_check(Video.library().has(key), "Reler " + key)
	var imported := Video.sample(key, 0.42, 0.42)
	if imported.size() != 12:
		_check(false, "Faltam segmentos")
		return
	_check(imported == Video.sample(key, 0.65, 0.65), "Contato fora de fase")
	var kick := key in Video.KICKS
	var c := Capture.clip(key)
	var pose := Capture.read(c, float(c.hit), false, 20 if kick else 12)
	var moved := Video.spatial(pose.duplicate(), key, 0.21, 0.42)
	_check(moved != pose and moved[Capture.HIP] == pose[Capture.HIP], "Transferência 3D " + key)
	for t: float in [0.0, 0.42, 1.0]:
		_check(Video.spatial(pose.duplicate(), key, t, 0.42) == pose, "Apoio e contato " + key)
	var angles := {"torso":12.0, "na_s":39.0, "na_e":120.0, "nl_h":22.0, "nl_k":27.0, "fl_k":20.0}
	var shifted := angles.duplicate()
	Video.planar(shifted, key, "n", 0.31, 0.42)
	_check(angles != shifted and angles.fl_k == shifted.fl_k, "Transferência 2D " + key)
	_check(Video.toggle(false) and Video.sample(key, 0.2, 0.42).is_empty(), "Pausa")
	Video._loaded = false
	_check(not Video.enabled() and Video.toggle(true), "Preferência após reinício")
	_check(Video.remove(key) and Video.sample(key, 0.3, 0.42).is_empty(), "Remover " + key)


func _run() -> void:
	Video._folder = "user://sonda_video_%d_%d/" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(Video._folder)
	var d := _fixture()
	_check(Video.valid(d), "Exemplo sintético")
	_reject(d)
	for key: String in Video.NAMES:
		d.technique = key
		_motion(d)
	d.technique = "gancho"
	d.side = "R"
	var mirrored: PackedVector3Array = Video._decode(d).poses[0]
	_check(mirrored[4] == Vector3.DOWN and mirrored[2].z > 0.0 and mirrored[1] == Vector3.BACK, "Espelho da mão dominante")
	var w := GameWorld.new()
	w.rng.seed = 12
	var f := FighterGenerator.make(w, "M77", 74.0, 27, false, "BRA")
	_check(Rig2D.from_fighter(w,f,1.0).video_motion, "Adulto fictício")
	f.vida["chave_ligas"] = "origem"
	_check(not Rig2D.from_fighter(w,f,1.0).video_motion, "Ficha importada de outra liga")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--file="):
			var recorded := Video.read(arg.trim_prefix("--file="))
			_check(not recorded.is_empty(), "Leitura do arquivo do estúdio")
			if not recorded.is_empty():
				print("Vídeo · %s · %d/%d poses" % [recorded.technique, recorded.measured, recorded.frames.size()])
				_motion(recorded)
	DirAccess.remove_absolute(Video._folder)
	print("Capturas verificadas em 2D e 3D · %d verificações · %d falhas" % [checks, failures])
	quit(1 if failures else 0)
