extends Node
## Quanto o programa (sem a placa de vídeo) gasta por quadro com a casa cheia, parte por parte. Roda sem tela:
##   bash tools/reality/nuvem.sh quadro cego 110 quadro_test --fixed-fps 60 -- --part=20
## Limite: 60 quadros por segundo dão 16,7 ms; o programa não pode passar de um terço disso numa máquina comum.
const Game = preload("res://scripts/reality/game.gd")
const Leave = preload("res://scripts/reality/leave.gd")
var g: Node


func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func measure(name_: String, frames: int, prepare: Callable) -> float:
	prepare.call()
	for i in 20:
		await get_tree().process_frame
	var all := PackedFloat32Array()
	for i in frames:
		var a := Time.get_ticks_usec()
		await get_tree().process_frame
		all.append(float(Time.get_ticks_usec() - a) / 1000.0)
	all.sort()
	print("%-28s meio %6.2f ms   pior de cada 20 %6.2f ms" % [name_, all[all.size() / 2], all[all.size() * 19 / 20]])
	return all[all.size() / 2]


func _ready() -> void:
	print("programa vazio: %.0f MB" % (OS.get_static_memory_usage() / 1048576.0))
	g = Game.new()
	add_child(g)
	print("com a casa: %.0f MB" % (OS.get_static_memory_usage() / 1048576.0))
	g.skip_budget = 400000
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 1        # sem tela o Godot dorme entre quadros
	g.begin({"modo": "espectador", "seed": int(arg("seed", "7")), "regras": {"participantes": int(arg("part", "20")), "dias": 90}, "jogador": -1})
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
		if g.avatars.values().all(func(a: Node3D) -> bool: return a.ready_body()):
			break
	print("corpos prontos em %d ms; memória do programa agora %.0f MB, pico %.0f MB" % [Time.get_ticks_msec() - t0, OS.get_static_memory_usage() / 1048576.0, OS.get_static_memory_peak_usage() / 1048576.0])
	g.skip_to = float(arg("hora", "2.55")) * 1440.0
	while g.skip_to > 0.0 or not g.s.prompt.is_empty() or g.hud.cer.visible:
		if g.hud.cer.visible:
			g.hud.cer._end()
		await get_tree().process_frame
	g.speed = 1
	print("dia %d, %d na casa, %d conversas" % [g.s.day(), g.s.inside.size(), g.s.convs.size()])
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 1        # sem tela o Godot dorme entre quadros
	var n := int(arg("quadros", "240"))
	var full := await measure("tudo", n, func() -> void: pass)
	await measure("sem a interface", n, func() -> void: g.hud.process_mode = Node.PROCESS_MODE_DISABLED)
	await measure("sem a casa", n, func() -> void: g.house.process_mode = Node.PROCESS_MODE_DISABLED)
	await measure("sem a câmera", n, func() -> void: g.cam.process_mode = Node.PROCESS_MODE_DISABLED)
	await measure("sem a simulação", n, func() -> void: g.speed = 0)
	await measure("sem as pessoas", n, func() -> void: g.set_process(false))
	parts()
	print("OK" if full < float(arg("limite", "12")) else "LENTO")
	await Leave.close(get_tree())


func parts() -> void:
	## Cada peça do corpo, sozinha: microssegundos por pessoa e por quadro, com a animação em cheio.
	var sum := {}
	var clock := func(k: String, f: Callable) -> void:
		var a := Time.get_ticks_usec()
		f.call()
		var dt := Time.get_ticks_usec() - a
		if not sum.has(k):
			sum[k] = PackedInt32Array()
		sum[k].append(dt)
	var n := 0
	for i in 60:
		for p: RefCounted in g.s.cast:
			var a: Node3D = g.avatars[p.id]
			if not p.in_house() or not a.visible or a.anim == null:
				continue
			n += 1
			var st := {}
			clock.call("stage.state", func() -> void: st.merge(g.stage.state(p, g.avatars, false), true))
			clock.call("reactions.gaze", func() -> void: g.reactions.gaze(p, 0.016))
			var l: int = a.anim.lod
			a.selected = true
			clock.call("tick inteiro, perto", func() -> void: a.tick(st, 0.016, 0.016))
			a.selected = false
			a.anim.lod = 0
			clock.call("  _emo.update", func() -> void: a._emo.update("alegria", 0.5, 0.5, 0.0, 0.016, false))
			clock.call("  DEFAULTS + merge", func() -> void:
				var d: Dictionary = a.DEFAULTS.duplicate()
				d.merge(st, true))
			a.anim.lod = 3
			a.anim._lod_n = -1
			clock.call("  _drive sem animação", func() -> void:
				a._drive(st_full(st, a), a.anim.pose, false, 0.016, 0.016, null))
			a.anim.lod = 0
			clock.call("  anim.update", func() -> void: a.anim.update(0.016))
			clock.call("    _compute (pose)", func() -> void: a.anim._compute(a.anim.pose))
			clock.call("    _face_layer", func() -> void: a.anim._face_layer(0.016))
			clock.call("  hair_step", func() -> void: a.anim.hair_step(0.016))
			clock.call("  muscle_step", func() -> void: a.anim.muscle_step(0.016))
			clock.call("  props.sync", func() -> void: a._props.sync(a.anim))
			clock.call("  head_pos", func() -> void: a.head_pos())
			a.anim.lod = l
	print("por pessoa, em microssegundos (meio das %d medidas):" % n)
	for k: String in sum:
		var l: PackedInt32Array = sum[k]
		l.sort()
		print("  %-24s %5d" % [k, l[l.size() / 2]])


func st_full(st: Dictionary, a: Node3D) -> Dictionary:
	var d: Dictionary = a.DEFAULTS.duplicate()
	d.merge(st, true)
	return d
