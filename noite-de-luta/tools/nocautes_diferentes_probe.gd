extends SceneTree
## godot --headless --path . --script res://tools/nocautes_diferentes_probe.gd
## Dez nocautes seguidos, com o mesmo golpe repetido de propósito. Duas perguntas: o corpo cai para o lado para onde a mão (ou a
## canela) ia, e alguma queda é igual à anterior? Cada queda é lida em oito instantes, do golpe a 1,6 s, no eixo de quem cai.
## `-- --so=gancho:cara:0 --vezes=8` repete um golpe só.
const Loose := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const LIST := [["direto", "costas", 0], ["direto", "costas", 0], ["direto", "costas", 0], ["gancho", "cara", 0], ["gancho", "cara", 0], ["gancho", "cara", 1],
	["chute_alto", "apaga", 0], ["chute_alto", "apaga", 0], ["uppercut", "desaba", 0], ["uppercut", "desaba", 0]]
const TIMES := [0.15, 0.3, 0.45, 0.6, 0.8, 1.0, 1.3, 1.6]
## Distância média por junta, em unidades do jogo (1 U = 21,5 cm), abaixo da qual duas quedas parecem a mesma.
const SAME := 0.75
var bad := 0
var list: Array = LIST


func _ok(cond: bool, text: String) -> void:
	if not cond:
		print("FALHA ", text)
		bad += 1


func _initialize() -> void:
	AppSettings.fight_quality = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			var one := a.get_slice("=", 1).split(":")
			list = [[one[0], one[1], int(one[2])]]
		elif a.begins_with("--vezes="):
			var again: Array = list[0]
			list = []
			for n in int(a.get_slice("=", 1)):
				list.append(again)
	RenderingServer.render_loop_enabled = false
	await process_frame
	var before: Array[PackedVector3Array] = []
	var least := INF
	var sides := 0
	for n in list.size():
		var got: Dictionary = await _fall(list[n][0], list[n][1], list[n][2], 3 + n * 17)
		var who := "%d %s %s" % [n + 1, list[n][0], list[n][1]]
		_ok(got.shots.size() == TIMES.size(), who + ": a queda não foi lida inteira")
		if absf(got.across) > 0.5:
			sides += 1
			_ok(signf(got.side) == signf(got.across) and absf(got.side) > 0.8, who + ": o golpe ia %.2f para o lado e a cabeça foi %.2f U" % [got.across, got.side])
		var apart := INF
		if not before.is_empty() and got.shots.size() == before.size():
			apart = 0.0
			for t in TIMES.size():
				for k in Loose.COUNT:
					apart += (got.shots[t] as PackedVector3Array)[k].distance_to(before[t][k])
			apart /= TIMES.size() * Loose.COUNT
			least = minf(least, apart)
			_ok(apart > SAME, who + ": quase igual à anterior (%.2f U por junta, mínimo %.2f)" % [apart, SAME])
		print("%-22s golpe de lado %5.2f | cabeça %5.1f U de lado, %5.1f U para trás | diferença da anterior %s" % [who, got.across, got.side, got.back, "-" if is_inf(apart) else "%.2f U" % apart])
		before.assign(got.shots)
	_ok(sides >= 4 or list != LIST, "só %d golpes vieram de lado" % sides)
	print("Nocautes seguidos | %d quedas | menor diferença %.2f U por junta | falhas %d" % [list.size(), least, bad])
	quit(1 if bad else 0)


func _fall(k: String, style: String, who: int, act: int) -> Dictionary:
	var w := GameWorld.new()
	w.rng.seed = 5
	var a := FighterGenerator.make(w, "M77", 74.0, 27, false, "BRA")
	var b := FighterGenerator.make(w, "M77", 74.0, 28, false, "USA")
	a.base = "muay_thai"
	b.base = "boxe"
	var st := FightStage2D.new()
	st.setup(w, a, b)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(900, 600)
	st.intro = false
	st._act_n = act
	var view := FightView3D.new()
	view.setup(st)
	view.size = st.size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	for n in 60:
		st._process(1.0 / 60.0)
		view._process(1.0 / 60.0)
	var base := {"r": 1, "t": 12.3, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1}
	st.add_beat({"type": "golpe", "side": who, "k": k, "z": "head", "hit": true, "dmg": 1.6, "quality": 0.9, "rock": [0.8 * who, 0.8 * (1 - who)], "shock": 1.2}.merged(base))
	st.add_beat({"type": "fim", "side": who, "m": "KO", "ko": style, "shock": 1.2}.merged(base))
	var fell := 1 - who
	var front := Vector3((st.rigs[fell] as Rig2D).dir, 0, 0)
	var right := front.cross(Vector3.UP)
	var t := -INF
	var out := {"shots": [], "across": 0.0, "side": 0.0, "back": 0.0}
	var start := PackedVector3Array()
	var way := Vector3.ZERO
	for n in 700:
		st._process(1.0 / 60.0)
		view._process(1.0 / 60.0)
		var p: PackedVector3Array = view._figs[fell].spots[0]
		if is_inf(t):
			if st._act.get("type", "") == "golpe" and float(st._act.p) >= FightStage2D._contact_time(k):
				t = 0.0
				start = p.duplicate()
			continue
		t += 1.0 / 60.0
		if way == Vector3.ZERO:
			way = view._reel._now[fell].spin
		if out.shots.size() < TIMES.size() and t >= TIMES[out.shots.size()]:
			var seen := PackedVector3Array()
			for q in p:
				var off := q - start[Loose.HIP] * Vector3(1, 0, 1)
				seen.append(Vector3(off.dot(front), off.y, off.dot(right)))
			out.shots.append(seen)
		if out.shots.size() == TIMES.size():
			out.side = (p[Loose.HEAD] - start[Loose.HEAD]).dot(right)
			out.back = -(p[Loose.HEAD] - start[Loose.HEAD]).dot(front)
			break
	out.across = way.dot(right)
	view.queue_free()
	await process_frame
	return out
