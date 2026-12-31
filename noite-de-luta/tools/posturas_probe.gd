extends SceneTree
## godot --headless --path . --script res://tools/posturas_probe.gd -- [--pos=guarda] [--dupla=0] [--ordem=0,6,7] [--ver]
## Percorre todas as posturas do chão de `mat_positions.gd`, uma depois da outra, e mede na pele que está na tela quanto
## um corpo entra no outro, parado em cada postura e no meio de cada troca, quanto uma junta anda em um quadro, quanto o
## ombro passa do limite e quanto o pé entra na lona. Falha acima de `TETO`.
## `--bracos` mostra os quatro braços de cada postura parada: junta, quanto do braço está esticado, distância da palma à
## pele do outro, altura da mão e quanto ela ficou longe do lugar que a ficha pede.
const Corpos := preload("res://tools/corpos.gd")
const Biomech := preload("res://scripts/ui/fight2d/biomech_3d.gd")
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Positions := preload("res://scripts/ui/fight2d/mat_positions.gd")
const Bio := preload("res://tools/biomecanica_probe.gd")
const DT := 1.0 / 60.0
const DUPLAS := [["M77", 180, 180], ["M57", 165, 172], ["F57", 165, 168], ["M120", 193, 185]]
const STAY := 84 ## Quadros em cada postura: a troca e um pouco dela parada.
const SPAN := 0.75
## O mais que passa em cada medida. Só pode descer.
const TETO := {"parado": 9.0, "troca": 13.5, "salto": 37.0, "junta": 0.95, "junta_t": 1.75, "lona": 4.0}
const JOINT := ["cabeca", "ombro", "ombro", "cotovelo", "cotovelo", "punho", "punho", "quadril", "quadril", "joelho", "joelho", "tornozelo", "tornozelo", "ponta", "ponta"]


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AppSettings.fight_quality = 1
	var only := _arg("pos", "")
	var pick := int(_arg("dupla", "0"))
	var fails := 0
	print("%-22s %-34s %-24s %-14s %s" % ["POSTURA", "corpo no corpo (cm)", "maior salto (cm/quadro)", "junta (rad)", "pé na lona (cm)"])
	for g: String in Positions.V:
		if only == "" or g in only.split(","):
			fails += await _walk(g, DUPLAS[pick])
	print("posturas_probe: ", "%d falha(s)" % fails if fails else "ok")
	quit(mini(fails, 1))


func _walk(g: String, spec: Array) -> int:
	var w := GameWorld.new()
	w.rng.seed = 41
	var pair: Array[Fighter] = [FighterGenerator.make(w, spec[0], 74.0, 27, false, "BRA"), FighterGenerator.make(w, spec[0], 74.0, 28, false, "USA")]
	pair[0].height_cm = spec[1]
	pair[1].height_cm = spec[2]
	var st := FightStage2D.new()
	st.setup(w, pair[0], pair[1])
	st.size = Vector2(640, 360)
	st.intro = false
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	var view := FightView3D.new()
	view.setup(st)
	view.size = st.size
	root.add_child(view)
	st.set_process(false)
	view.set_process(false)
	await process_frame
	var order: Array[int] = []
	for n in (Positions.V[g] as Array).size():
		order.append(n)
	if _arg("ordem", "") != "":
		order.assign(Array(_arg("ordem", "").split(",")).map(func(n: String) -> int: return int(n)))
	view._floor.pinned = order[0]
	var skins := [Corpos.new(view._figs[0].body, pair[0].height_cm), Corpos.new(view._figs[1].body, pair[1].height_cm)]
	for i in 40:
		st._process(DT)
		view._process(DT)
	st.add_beat({"r": 1, "t": 5.0, "side": 0, "dist": 1, "cage": false, "type": "queda", "pos": "chao", "td": "duas_pernas", "ok": true, "top": 0, "g": g})
	for i in 150:
		st._process(DT)
		view._process(DT)
	var fails := 0
	var before := -1
	for n in order:
		if before >= 0:
			view._floor.pinned = n
			view._floor._go(n, SPAN, st)
		var worst := {"parado": [0.0, ""], "troca": [0.0, ""], "salto": [0.0, ""], "junta": [0.0, ""], "junta_t": [0.0, ""], "lona": [0.0, ""]}
		var was: Array = [null, null]
		for tick in STAY:
			st._process(DT)
			view._process(DT)
			view._floor._hold = 9.0
			var still: bool = tick > 66
			for i in 2:
				var p: PackedVector3Array = view._figs[i].spots[0]
				var u := float(view._figs[i].joints.U)
				var cm := float(skins[i].cm)
				if was[i] != null:
					for k in range(LooseBody.HEAD, p.size()):
						_top(worst, "salto", p[k].distance_to(was[i][k]) * cm, "%s %s q%d" % ["TB"[i], JOINT[k - LooseBody.HEAD], tick])
				was[i] = p.duplicate()
				var inv := LooseBody._basis(view._floor.spine[i][1], p[LooseBody.SH] - p[LooseBody.SH + 1]).transposed()
				for s in 2:
					_top(worst, "junta" if still else "junta_t", Biomech.strain(inv, p[LooseBody.SH + s], p[LooseBody.EL + s], p[LooseBody.WR + s], 1.0 if s == 0 else -1.0), "%s%d q%d" % ["TB"[i], s, tick])
					_top(worst, "lona", -minf(p[LooseBody.AN + s].y, p[LooseBody.TO + s].y) * cm, "%s%d q%d" % ["TB"[i], s, tick])
			if tick % 6 == 0 or tick == STAY - 1:
				for i in 2:
					skins[i].pose((view._figs[i].root as Node3D).transform)
				for i in 2:
					for hit: Array in skins[i].into(skins[1 - i]):
						_top(worst, "parado" if still else "troca", float(hit[0]), "%s %s>%s q%d" % ["TB"[i], hit[1], hit[2], tick])
						if "--ver" in OS.get_cmdline_user_args() and float(hit[0]) > 5.0:
							print("     %s%d q%d %s %s em %s %.1f" % [g, n, tick, "TB"[i], hit[1], hit[2], hit[0]])
		var bad := []
		for k: String in worst:
			if float(worst[k][0]) > float(TETO[k]):
				bad.append(k)
		fails += bad.size()
		print("%-10s %2s>%d %-8s %4.1f %-26s %4.1f %-28s %4.1f %-20s %.2f %-9s %.2f %-9s %4.1f %s  %s" % [g, "" if before < 0 else str(before), n, spec[0], worst.parado[0], worst.parado[1], worst.troca[0], worst.troca[1],
			worst.salto[0], worst.salto[1], worst.junta[0], worst.junta[1], worst.junta_t[0], worst.junta_t[1], worst.lona[0], worst.lona[1], "" if bad.is_empty() else "FALHA " + ",".join(bad)])
		if "--bracos" in OS.get_cmdline_user_args():
			_arms(view)
		before = n
	view.queue_free()
	await process_frame
	return fails


func _arms(view: FightView3D) -> void:
	var line := ""
	for i in 2:
		var p: PackedVector3Array = view._figs[i].spots[0]
		var q: PackedVector3Array = view._figs[1 - i].spots[0]
		var u := float(view._figs[i].joints.U)
		var inv := LooseBody._basis(view._floor.spine[i][1], p[LooseBody.SH] - p[LooseBody.SH + 1]).transposed()
		var raw: PackedVector3Array = view._floor._solid._asked[i]
		for s in 2:
			var arm: PackedFloat32Array = view._floor._build[i].arm
			line += "   %s%d junta %.2f braço %3.0f%% palma %5.1f altura %4.1f desvio %4.1f" % ["TB"[i], s, Biomech.strain(inv, p[LooseBody.SH + s], p[LooseBody.EL + s], p[LooseBody.WR + s], 1.0 if s == 0 else -1.0),
				100.0 * p[LooseBody.SH + s].distance_to(p[LooseBody.WR + s]) / (arm[0] + arm[1]), Bio.skin(p, s, q, u, float(view._figs[1 - i].joints.U), view._floor._solid.girth[1 - i]) * 21.5, p[LooseBody.WR + s].y / u * 21.5, p[LooseBody.WR + s].distance_to(raw[LooseBody.WR + s]) / u * 21.5]
		line += "\n" if i == 0 else ""
	print(line)
	# Onde a junta passa do limite, o que cada volta do cotovelo custaria: junta e quanto o braço entraria no outro.
	for i in 2:
		var p: PackedVector3Array = view._figs[i].spots[0]
		var u := float(view._figs[i].joints.U)
		var inv := LooseBody._basis(view._floor.spine[i][1], p[LooseBody.SH] - p[LooseBody.SH + 1]).transposed()
		var full: PackedVector3Array = view._floor.Solid._full(view._figs[1 - i].spots[0], float(view._figs[1 - i].joints.U), view._floor.gaze[1 - i], view._floor.spine[1 - i])
		for s in 2:
			var side := 1.0 if s == 0 else -1.0
			var sh := p[LooseBody.SH + s]
			var el := p[LooseBody.EL + s]
			var wr := p[LooseBody.WR + s]
			if Biomech.strain(inv, sh, el, wr, side) < 0.3:
				continue
			var ax := sh.direction_to(wr)
			var way := (el - sh).slide(ax)
			var out := "      %s%d braço %s antebraço %s |" % ["TB"[i], s, inv * (el - sh) / u, inv * (wr - el) / u]
			for n in range(-6, 6):
				var e2 := el - way + way.rotated(ax, n * PI / 6.0)
				out += " %d:%.1f/%.0f" % [n * 30, Biomech.strain(inv, sh, e2, wr, side), view._floor._sunk(sh, e2, wr, full, u, float(view._figs[1 - i].joints.U), view._floor._solid.girth[1 - i]) / u * 21.5]
			print(out)


static func _top(worst: Dictionary, k: String, v: float, what: String) -> void:
	if v > float(worst[k][0]):
		worst[k] = [v, what]
