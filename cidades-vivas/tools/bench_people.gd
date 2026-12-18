extends Node
## Banco de prova dos corpos: monta uma multidão andando (60 pessoas por padrão, as mesmas 10 do
## preview_people repetidas), com a câmera do jogo (isométrica, zoom 26) no meio dela, e mede o
## custo da animação por quadro com tudo cheio (todo quadro, rosto e dedos) e com o nível de
## detalhe do jogo (NpcBody.lod_for). Com tela também lê chamadas de desenho e tira foto:
##   godot --headless --path . -- --tool=bench_people [--n=60] [--quadros=300]
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan \\
##     --resolution 1600x900 -- --tool=bench_people --foto=/tmp/multidao.png

const PEOPLE_SRC := preload("res://tools/preview_people.gd")

var _n := 60
var _frames := 300
var _shot := ""
var _zoom := 26.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			_n = int(a.substr(4))
		elif a.begins_with("--quadros="):
			_frames = int(a.substr(10))
		elif a.begins_with("--foto="):
			_shot = a.substr(7)
		elif a.begins_with("--zoom="):
			_zoom = float(a.substr(7))
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = 15.0
	world.add_child(sky)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
	ground.mesh = pm
	ground.material_override = Mats.surface("calcada")
	world.add_child(ground)
	var looks: Array = PEOPLE_SRC.PEOPLE
	var protos: Array = []
	var t0 := Time.get_ticks_msec()
	for lk: Dictionary in looks:
		protos.append(HumanBuilder.instantiate(lk))
	print("%d corpos montados em %d ms" % [protos.size(), Time.get_ticks_msec() - t0])
	var cols := int(ceil(sqrt(_n * 1.6)))
	var bodies: Array = []   # [nó, animador, altura]
	for i in _n:
		var src: Node3D = protos[i % protos.size()]
		var n: Node3D = src.duplicate() if i >= protos.size() else src
		var gx := i % cols
		var gz := i / cols
		n.position = Vector3((gx - cols * 0.5) * 2.6, 0, (gz - _n / cols * 0.5) * 3.2)
		n.rotation.y = fposmod(i * 2.399, TAU)
		world.add_child(n)
		var an := HumanAnimator.new()
		an.setup(n.get_node("esqueleto"), src.get_meta("j"), i * 37)
		var pose: String = ["andar", "andar", "em_pe", "correr", "celular", "em_pe_falando"][i % 6]
		an.set_pose(pose, 0.01)
		an.speed = 1.4 if pose == "andar" else (4.5 if pose == "correr" else 0.0)
		bodies.append([n, an, float((looks[i % looks.size()] as Dictionary).get("altura", 1.7))])
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.focus = Vector3(0, 0.9, 0)
	rig.zoom = _zoom
	rig.yaw_deg = 45.0
	rig._apply(true)
	for k in 10:
		await get_tree().process_frame
	var res := {}
	for mode: String in ["cheio", "lod"]:
		var times: Array = []
		var anim_us: Array = []
		var levels := [0, 0, 0, 0, 0]
		var last := Time.get_ticks_usec()
		for f in _frames:
			var a0 := Time.get_ticks_usec()
			for b: Array in bodies:
				var an: HumanAnimator = b[1]
				if mode == "lod":
					an.lod = NpcBody.lod_for(an, (b[0] as Node3D).global_position, b[2], get_viewport())
					levels[an.lod] += 1
				else:
					an.lod = 0
				an.update(get_process_delta_time())
			anim_us.append(Time.get_ticks_usec() - a0)
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
		times.sort()
		anim_us.sort()
		var r := {
			"quadro_media_ms": snappedf(_mean(times), 0.01),
			"quadro_p95_ms": snappedf(times[int(times.size() * 0.95)], 0.01),
			"animacao_media_ms": snappedf(_mean(anim_us) / 1000.0, 0.001),
			"animacao_por_corpo_us": snappedf(_mean(anim_us) / bodies.size(), 0.1),
			"niveis": levels if mode == "lod" else [],
		}
		if DisplayServer.get_name() != "headless":
			var vp := get_viewport()
			r["chamadas"] = vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			r["chamadas_sombra"] = vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			r["triangulos"] = vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		res[mode] = r
		print("MULTIDAO %-6s %s" % [mode, JSON.stringify(r)])
	if _shot != "":
		get_viewport().get_texture().get_image().save_png(_shot)
		print("foto: ", _shot)
	print("BENCH ok")
	for p: Node in protos:
		if not p.is_inside_tree():
			p.free()
	get_tree().quit(0)


func _mean(a: Array) -> float:
	var s := 0.0
	for x: float in a:
		s += x
	return s / maxi(a.size(), 1)
