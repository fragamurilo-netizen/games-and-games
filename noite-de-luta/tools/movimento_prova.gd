extends SceneTree
## Mede na luta 3D o que cada régua de movimentação muda de verdade: o mesmo atleta, a mesma luta e o mesmo
## relógio, com a régua numa ponta e na outra. Régua que não muda a medida dela é régua de enfeite.
## godot --headless --path . --script res://tools/movimento_prova.gd -- [--so=campo,campo] [--quadros=150]

const MEASURES := ["cabeca", "quadril", "mao_f", "mao_t", "longe_f", "longe_t", "tronco", "comp", "larg", "abre", "quica", "passos", "andou", "roda", "fintas"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := PackedStringArray()
	var frames := 150
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = a.substr(5).split(",")
		elif a.begins_with("--quadros="):
			frames = int(a.substr(10))
	AppSettings.sound = false
	AppSettings.music = false
	var base := await _measure({}, frames)
	print("campo            ponta   " + "  ".join(PackedStringArray(MEASURES)))
	print("%-16s %-7s %s" % ["padrao", "", _line(base)])
	for f: Dictionary in MovesDesign.fields():
		if not only.is_empty() and not f.k in only:
			continue
		var ends := [f.min, f.max] if f.tipo == "num" else (f.ops as Array).map(func(op: Array) -> Variant: return op[0]).filter(func(v: Variant) -> bool: return v != "")
		for v: Variant in ends:
			var got := await _measure({f.k: v}, frames)
			print("%-16s %-7s %s" % [f.k, str(v), _line(got)])
	quit()


static func _line(m: Dictionary) -> String:
	return "  ".join(PackedStringArray(MEASURES.map(func(k: String) -> String: return ("%.2f" % m[k]).lpad(maxi(4, k.length())))))


func _measure(d: Dictionary, frames: int) -> Dictionary:
	var b := FightBench.new()
	b.size = Vector2(600, 400)
	root.add_child(b)
	b.look = {}
	b.dressing = func(f: Fighter, side: int) -> void:
		if side == 0:
			MovesDesign.put_on(f, d)
	b.mount("trocacao")
	b._beats = []
	b._plot = {"lead": 0.0, "beats": []}
	var out := {}
	for k: String in MEASURES:
		out[k] = 0.0
	var feet := [[], []]
	var hips := []
	var turn := 0.0
	var doing := 0
	var n := 0
	var last := Vector3.INF
	for i in frames:
		# Quem dá a volta é quem não está apertando: assim a régua do atleta medido aparece.
		b.stage.st["mover"] = 1
		b.advance()
		if i < 30:
			continue
		var fig: Dictionary = b.view._figs[0]
		var r: Rig2D = fig.rig
		var head: Vector3 = fig.frame_head
		var hip: Vector3 = fig.frame_hip
		var ld := r.lead()
		var rr := r.rear()
		var front := Vector3(r.dir, 0, 0)
		var foe: Vector3 = b.view._figs[1].frame_hip
		front = ((foe - hip) * Vector3(1, 0, 1)).normalized()
		var side := front.cross(Vector3.UP)
		out.cabeca += head.y
		out.quadril += hip.y
		out.mao_f += (fig[ld + "a_glove"] as Vector3).y - head.y
		out.mao_t += (fig[rr + "a_glove"] as Vector3).y - head.y
		out.longe_f += ((fig[ld + "a_glove"] as Vector3) - head).dot(front)
		out.longe_t += ((fig[rr + "a_glove"] as Vector3) - head).dot(front)
		out.tronco += (head - hip).dot(front)
		out.abre += absf(((fig[ld + "a_glove"] as Vector3) - (fig[rr + "a_glove"] as Vector3)).dot(side))
		hips.append(hip.y)
		if i > 30:
			out.roda += absf(angle_difference(turn, b.stage.mat_turn.x)) * 10.0
		turn = b.stage.mat_turn.x
		var step: Vector3 = (fig[ld + "l_foot"] as Vector3) - (fig[rr + "l_foot"] as Vector3)
		out.comp += absf(step.dot(front))
		out.larg += absf(step.dot(side))
		for s in 2:
			feet[s].append((fig[["nl_foot", "fl_foot"][s]] as Vector3).y)
		var now := int(b.view._capture._gesture[0][0]) if not (b.view._capture._gesture[0] as Array).is_empty() else 0
		if now != doing and now in [1, 2, 3, 4, 5, 6]:
			out.fintas += 1.0
		doing = now
		if last.is_finite():
			out.andou += absf((hip - last).dot(front))
		last = hip
		n += 1
	for m in range(1, hips.size()):
		out.quica += absf(float(hips[m]) - float(hips[m - 1])) * 10.0
	for s in 2:
		var floor_: float = feet[s].min()
		var up := false
		for y: float in feet[s]:
			if y > floor_ + 0.14 and not up:
				out.passos += 1.0
			up = y > floor_ + 0.14
	for k: String in MEASURES:
		if not k in ["quica", "passos", "andou", "roda", "fintas"]:
			out[k] /= n
	b.queue_free()
	await process_frame
	return out
