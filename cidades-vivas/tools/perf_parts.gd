extends Node
## Raio-x do desempenho com a partida montada. Conta o que existe na cena (corpos, veículos,
## malhas, vértices, ossos, partículas, nós) e mede quanto cada sistema custa por quadro: mede os
## quadros com tudo ligado e com cada parte desligada (process_mode), uma de cada vez, em rodadas
## intercaladas (liga/desliga) para o mundo que muda com o tempo não enganar a conta.
## Com tela (xvfb + Vulkan) também lê chamadas de desenho, objetos, triângulos e memória de vídeo:
##   godot --headless --path . -- --tool=perf_parts [--quadros=180] [--json=/tmp/raiox.json]
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan \
##     --resolution 1600x900 -- --tool=perf_parts --quadros=60 --foto=/tmp/raiox.png
## --sem-partes pula a medição por sistema (só o inventário e os números do desenho).

var g: Node
var _frames := 180
var _json := ""
var _shot := ""
var _parts := true
var _settle := 240
var _rounds := 3


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quadros="):
			_frames = int(a.substr(10))
		elif a.begins_with("--json="):
			_json = a.substr(7)
		elif a.begins_with("--foto="):
			_shot = a.substr(7)
		elif a == "--sem-partes":
			_parts = false
		elif a.begins_with("--rodadas="):
			_rounds = maxi(int(a.substr(10)), 1)
		elif a.begins_with("--assentar="):
			_settle = int(a.substr(11))
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	if not g.built:
		await g.ready_to_play
	var out := {"abertura_ms": Time.get_ticks_msec() - t0}
	print("ABERTURA %d ms" % out["abertura_ms"])
	for i in _settle:
		await get_tree().process_frame
	out["inventario"] = _inventory()
	_print_inventory(out["inventario"])
	var base: Dictionary = await _measure(_frames)
	out["base"] = base
	_report("tudo ligado", base, base)
	var headless := DisplayServer.get_name() == "headless"
	if not headless:
		out["desenho"] = _render_info()
		print("DESENHO %s" % JSON.stringify(out["desenho"]))
		if _shot != "":
			get_viewport().get_texture().get_image().save_png(_shot)
	if _parts:
		# A/B intercalado: liga, desliga, liga, desliga... O mundo muda com o tempo (gente
		# nascendo, trânsito enchendo), então medir "tudo ligado" uma vez só engana; o ganho de
		# cada parte é a diferença entre as medianas das metades ligadas e desligadas.
		var parts := {}
		var half := maxi(_frames / (2 * _rounds), 20)
		for grp: Array in _groups():
			var label: String = grp[0]
			var nodes: Array = grp[1]
			if nodes.is_empty():
				continue
			var on: Array = []
			var off: Array = []
			for rnd in _rounds:
				on.append_array(await _frame_times(half))
				var keep: Array = []
				for nv: Variant in nodes:
					if not is_instance_valid(nv):
						keep.append(0)
						continue
					var n := nv as Node
					keep.append(n.process_mode)
					n.process_mode = Node.PROCESS_MODE_DISABLED
				for i in 3:
					await get_tree().process_frame
				off.append_array(await _frame_times(half))
				for k in nodes.size():
					var nk: Variant = nodes[k]
					if is_instance_valid(nk):
						(nk as Node).process_mode = keep[k]
				for i in 3:
					await get_tree().process_frame
			var r := {"ligado_mediana": _median(on), "desligado_mediana": _median(off),
				"ligado_media": _mean(on), "desligado_media": _mean(off), "n": nodes.size()}
			r["ganho_ms"] = float(r["ligado_mediana"]) - float(r["desligado_mediana"])
			parts[label] = r
			print("PARTE %-30s ganho %+5.1f ms (mediana %5.1f -> %5.1f · média %5.1f -> %5.1f)" % [
				label, r["ganho_ms"], r["ligado_mediana"], r["desligado_mediana"], r["ligado_media"], r["desligado_media"]])
		out["partes"] = parts
	if _json != "":
		var f := FileAccess.open(_json, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "  "))
		f.close()
	print("RAIOX ok")
	get_tree().quit(0)


## Partes medidas uma a uma: os filhos diretos do jogo e do mundo, e os corpos e veículos.
func _groups() -> Array:
	var out: Array = []
	var bodies: Array = []
	var vehicles: Array = []
	_collect(g, bodies, vehicles)
	out.append(["corpos (NpcBody)", bodies])
	out.append(["veiculos (Vehicle)", vehicles])
	for parent: Node in [g, g.get("world")]:
		if parent == null:
			continue
		for c in parent.get_children():
			if c == g.get("world"):
				continue
			out.append([String(c.name), [c]])
	return out


func _collect(n: Node, bodies: Array, vehicles: Array) -> void:
	for c in n.get_children():
		if c is NpcBody:
			bodies.append(c)
		elif c is Vehicle:
			vehicles.append(c)
		_collect(c, bodies, vehicles)


func _inventory() -> Dictionary:
	var inv := {"nos": 0, "malhas": 0, "superficies": 0, "vertices": 0, "esqueletos": 0, "ossos": 0,
		"particulas": 0, "colisores": 0, "corpos": 0, "veiculos": 0}
	var per_body := {"n": 0, "malhas": 0, "superficies": 0, "vertices": 0, "ossos": 0, "nos": 0}
	var per_car := {"n": 0, "malhas": 0, "superficies": 0, "vertices": 0, "nos": 0, "gente_dentro": 0}
	_walk(g, inv, per_body, per_car, "")
	inv["por_corpo"] = _avg(per_body)
	inv["por_veiculo"] = _avg(per_car)
	inv["memoria_estatica_mb"] = snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1)
	inv["objetos"] = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	inv["recursos"] = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	return inv


func _avg(d: Dictionary) -> Dictionary:
	var n := maxi(int(d["n"]), 1)
	var o := {"n": d["n"]}
	for k in d:
		if k != "n":
			o[k] = snappedf(float(d[k]) / n, 0.1)
	return o


func _walk(n: Node, inv: Dictionary, pb: Dictionary, pc: Dictionary, owner_kind: String) -> void:
	inv["nos"] += 1
	var kind := owner_kind
	if n is NpcBody:
		kind = "corpo"
		inv["corpos"] += 1
		pb["n"] += 1
	elif n is Vehicle:
		kind = "veiculo"
		inv["veiculos"] += 1
		pc["n"] += 1
	var acc: Dictionary = pb if kind == "corpo" else (pc if kind == "veiculo" else {})
	if not acc.is_empty():
		acc["nos"] += 1
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var m := (n as MeshInstance3D).mesh
		var vv := 0
		if m is ArrayMesh:
			for si in m.get_surface_count():
				vv += (m as ArrayMesh).surface_get_array_len(si)
		inv["malhas"] += 1
		inv["superficies"] += m.get_surface_count()
		inv["vertices"] += vv
		if not acc.is_empty():
			acc["malhas"] += 1
			acc["superficies"] += m.get_surface_count()
			acc["vertices"] += vv
	elif n is Skeleton3D:
		inv["esqueletos"] += 1
		inv["ossos"] += (n as Skeleton3D).get_bone_count()
		if kind == "corpo":
			pb["ossos"] += (n as Skeleton3D).get_bone_count()
	elif n is GPUParticles3D or n is CPUParticles3D:
		inv["particulas"] += 1
	elif n is CollisionShape3D:
		inv["colisores"] += 1
	if kind == "veiculo" and n is NpcBody:
		pc["gente_dentro"] += 1
	for c in n.get_children():
		_walk(c, inv, pb, pc, kind if kind != "" else owner_kind)


func _print_inventory(inv: Dictionary) -> void:
	print("CENA %d nós · %d malhas · %d superfícies · %d vértices · %d esqueletos (%d ossos) · %d partículas · %d colisores" % [
		inv["nos"], inv["malhas"], inv["superficies"], inv["vertices"], inv["esqueletos"], inv["ossos"], inv["particulas"], inv["colisores"]])
	print("  corpos: %s" % JSON.stringify(inv["por_corpo"]))
	print("  veículos: %s" % JSON.stringify(inv["por_veiculo"]))
	print("  memória %.1f MB · %d objetos · %d recursos" % [inv["memoria_estatica_mb"], inv["objetos"], inv["recursos"]])


func _render_info() -> Dictionary:
	var vp := get_viewport()
	var d := {
		"chamadas": vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"objetos": vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		"triangulos": vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"chamadas_sombra": vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"objetos_sombra": vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		"triangulos_sombra": vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"memoria_video_mb": snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"memoria_texturas_mb": snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, 0.1),
		"memoria_buffers_mb": snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0, 0.1),
	}
	return d


func _measure(n: int) -> Dictionary:
	var times: Array = []
	var proc: Array = []
	var phys: Array = []
	var last := Time.get_ticks_usec()
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		last = now
	times.sort()
	return {"media": _mean(times), "p95": times[int(times.size() * 0.95)], "pior": times[-1],
		"process": _mean(proc), "fisica": _mean(phys), "n": times.size()}


func _frame_times(n: int) -> Array:
	var out: Array = []
	var last := Time.get_ticks_usec()
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		out.append((now - last) / 1000.0)
		last = now
	return out


func _median(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return b[b.size() / 2]


func _mean(a: Array) -> float:
	var s := 0.0
	for x: float in a:
		s += x
	return s / maxi(a.size(), 1)


func _report(label: String, r: Dictionary, base: Dictionary) -> void:
	var gain := float(base["media"]) - float(r["media"])
	print("QUADROS %-34s média %5.1f ms · p95 %5.1f · process %5.1f · física %5.1f%s" % [
		label, r["media"], r["p95"], r["process"], r["fisica"],
		"" if r == base else "   (ganho %+.1f ms)" % gain])
