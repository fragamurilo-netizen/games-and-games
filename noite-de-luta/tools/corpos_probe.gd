extends SceneTree
## godot --headless --path . --script res://tools/corpos_probe.gd -- [--so=golpes|clinch|quedas|chao] [--golpe=chute_corpo] [--hz=30 para golpes] [--ver] [--dupla=0]
## Nenhum corpo atravessa o outro: mede, na pele que está na tela, quanto um atleta entra no outro em pé, no clinch, na
## queda e no chão. A pele cede um pouco no contato de verdade, então cada par de partes tem uma folga em centímetros.
const Corpos := preload("res://tools/corpos.gd")
const Solid := preload("res://scripts/ui/fight2d/solid_bodies_3d.gd")
const GOLPES := ["jab:head", "direto:head", "direto:body", "gancho:head", "gancho:body", "uppercut:head", "overhand:head", "cotovelada:head",
	"joelhada:body", "chute_frontal:body", "chute_frontal:head", "chute_lateral:body", "chute_corpo:body", "chute_alto:head", "chute_baixo:leg", "chute_panturrilha:leg", "chute_giratorio:body"]
const PEGADAS := ["cintura", "nuca", "grade"]
const QUEDAS := ["duas_pernas", "single", "corpo", "quadril", "trip", "suplex"]
const DUPLAS := [["M77", 180, 180], ["M57", 165, 172], ["F57", 165, 168], ["M120", 193, 185]]
## Contato macio: a carne cede. Acima disto o corpo está atravessando.
const FOLGA := 3.0
const FOLGA_CLINCH := 5.0
## Trava: o pior quadro medido hoje, com folga. Sem a separação passa de 13 cm. Só pode descer.
const TETO := {"golpe": 5.0, "clinch": 6.5, "queda": 10.0, "chao": 10.0}
## Finalização, por cima ou por baixo, e a posição de onde ela sai.
const CHAO := ["mata_leao:t:costas", "chave_joelho:t:guarda", "triangulo:b:guarda", "kimura:t:lateral", "guilhotina:b:guarda"]

## Para ver o "antes" com `--sem`: o chão sem a separação.
class Loose extends Solid:
	func part(_a: Array, _b: PackedFloat32Array, _c: Array[Vector3], _s: Array, _d: Array[Vector2], _e: float, _q := Vector2i(-1, -1)) -> void:
		pass


var worst := {}
var fails := 0
var verbose := false


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	verbose = "--ver" in OS.get_cmdline_user_args()
	_run.call_deferred()


func _run() -> void:
	AppSettings.fight_quality = 1
	var only := _arg("so", "")
	var one := _arg("golpe", "")
	var pick := _arg("dupla", "")
	for n in DUPLAS.size():
		if pick != "" and n != int(pick):
			continue
		if only in ["", "golpes"]:
			await _pair(n, GOLPES if one == "" else Array(one.split(",")), "golpe")
		if only in ["", "clinch"]:
			await _pair(n, PEGADAS if one == "" else Array(one.split(",")), "clinch")
		if only in ["", "quedas"]:
			await _pair(n, QUEDAS if one == "" else Array(one.split(",")), "queda")
		if only in ["", "chao"]:
			await _pair(n, CHAO if one == "" else Array(one.split(",")), "chao")
	var keys := worst.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return worst[x][0] > worst[y][0])
	print("PIOR DE CADA LANCE (cm dentro do outro corpo; à direita, a maior mudança de passada de uma junta em um quadro)")
	for k: String in keys:
		var q: Array = worst[k]
		print("  %-34s %5.1f  %-58s %-5s  %4.1f %s q%d" % [k, q[0], q[1], "FALHA" if q[2] else "ok", q[3][0], q[3][1], q[3][2]] + ("" if q[4][0] == INF else "  no contato: canela a %.1f, pé a %.1f" % q[4]))
	print("corpos_probe: ", "%d falha(s)" % fails if fails else "ok")
	quit(mini(fails, 1))


func _pair(n: int, list: Array, type: String) -> void:
	var hz := 30 if type == "golpe" and _arg("hz", "60") == "30" else 60
	var dt := 1.0 / hz
	var spec: Array = DUPLAS[n]
	var w := GameWorld.new()
	w.rng.seed = 41 + n
	var a := FighterGenerator.make(w, spec[0], 74.0, 27, false, "BRA")
	var b := FighterGenerator.make(w, spec[0], 74.0, 28, false, "USA")
	a.height_cm = spec[1]
	b.height_cm = spec[2]
	a.base = "muay_thai"
	b.base = "boxe"
	for item: String in list:
		var st := FightStage2D.new()
		st.setup(w, a, b)
		st.size = Vector2(640, 360)
		st.intro = false
		st.time_scale = AppSettings.FIGHT_MOTION[0]
		var view := FightView3D.new()
		view.setup(st)
		view.size = st.size
		view.apart = "--sem" not in OS.get_cmdline_user_args()
		if not view.apart:
			view._floor._solid = Loose.new()
		root.add_child(view)
		st.set_process(false)
		view.set_process(false)
		await process_frame
		for i in hz:
			st._process(dt)
			view._process(dt)
		var skins := [Corpos.new(view._figs[0].body, a.height_cm), Corpos.new(view._figs[1].body, b.height_cm)]
		var beat := {"r": 1, "t": 5.0, "side": 0, "dist": 1, "cage": false, "g": "", "top": -1, "pos": "solto"}
		var ticks := int(hz * 1.5)
		match type:
			"golpe":
				beat.merge({"type": "golpe", "k": item.get_slice(":", 0), "z": item.get_slice(":", 1), "hit": true, "def": "", "quality": 0.85, "dmg": 0.45, "impulse": 0.7, "cadence": 100}, true)
			"clinch":
				beat.merge({"type": "clinch", "pos": "clinch", "control": 0, "grip": item, "cage": item == "grade", "plum": item == "nuca"}, true)
				ticks = 210
			"queda":
				beat.merge({"type": "queda", "pos": "chao", "td": item, "ok": true, "top": 0, "g": "guarda"}, true)
				ticks = 150
			"chao":
				beat.merge({"type": "queda", "pos": "chao", "td": "duas_pernas", "ok": true, "top": 0, "g": item.get_slice(":", 2)}, true)
				ticks = 330
		st.add_beat(beat)
		var top := 0.0
		var what := ""
		var bad := false
		var pairs := {}
		var was := {}
		var step := {}
		var shake := [0.0, "", 0]
		var touch := [INF, INF]
		for tick in ticks:
			st._process(dt)
			view._process(dt)
			if type == "chao" and tick == 150:
				st.add_beat({"r": 1, "t": 6.0, "type": "fin", "side": 0 if item.get_slice(":", 1) == "t" else 1, "pos": "chao", "g": item.get_slice(":", 2), "top": 0, "cage": false, "dist": 1, "sub": item.get_slice(":", 0), "lock": true})
			for i in 2:
				var limbs: Dictionary = view._figs[i].body._limb
				var tr: Transform3D = view._figs[i].root.transform
				for bone: int in limbs:
					if bone > 12:
						continue
					var key := i * 100 + bone
					var now: Vector3 = tr * (limbs[bone][1] as Vector3)
					if was.has(key):
						var walk: Vector3 = now - (was[key] as Vector3)
						if step.has(key):
							var jerk: float = walk.distance_to(step[key]) * skins[i].cm
							if jerk > shake[0]:
								shake = [jerk, "AB"[i] + str(bone), tick]
						step[key] = walk
					was[key] = now
			var cue := st.motion_cue()
			if type == "golpe" and item.begins_with("chute") and String(cue.get("type", "")) == "golpe" and absf(float(cue.p) - float(cue.at)) < 0.035:
				for i in 2:
					skins[i].pose((view._figs[i].root as Node3D).transform)
				touch[0] = minf(touch[0], skins[0].gap(skins[1], ["canela"]))
				touch[1] = minf(touch[1], skins[0].gap(skins[1], ["pe"]))
			if (hz == 60 and tick % 2) or type == "chao" and (tick < 130 or tick % 6):
				continue
			# Depois que os dois estão na lona a pose é do chão, que tem a própria prova.
			if type == "queda" and (st._act.is_empty() or String(st._act.get("type", "")) != "queda"):
				if tick > 20:
					break
			for i in 2:
				skins[i].pose((view._figs[i].root as Node3D).transform)
			for i in 2:
				for hit: Array in skins[i].into(skins[1 - i]):
					var room := FOLGA if type == "golpe" else FOLGA_CLINCH
					var over := float(hit[0]) > room
					var duo := "%s %s>%s" % ["A" if i == 0 else "B", hit[1], hit[2]]
					if over and float(hit[0]) > float(pairs.get(duo, [0.0])[0]):
						pairs[duo] = [hit[0], tick, float(st._act.get("p", 0.0))]
					if verbose and over and tick == int(_arg("quadro", str(tick))):
						for k in 2:
							var limbs: Dictionary = view._figs[k].body._limb
							var tr: Transform3D = view._figs[k].root.transform
							for bone in [5, 6, 7, 10, 11, 12]:
								print("      ", "AB"[k], bone, " ", tr * (limbs[bone][0] as Vector3), " ", tr * (limbs[bone][1] as Vector3))
						print("      ponto ", hit[3], " chao ", view._floor.weight, " tipo ", st._act.get("type"))
						for k in 2:
							var bl: Transform3D = view._figs[k].root.transform * view._figs[k].body._world[Body3D.B_CHEST]
							print("      peito ", "AB"[k], " ", bl.origin, " ", bl.basis.x, " ", bl.basis.y)
						print("    %-18s q%03d p=%.2f %s %s em %s %.1f" % [item, tick, float(st._act.get("p", 0.0)), "A" if i == 0 else "B", hit[1], hit[2], hit[0]])
					if float(hit[0]) > top:
						top = hit[0]
						what = "%s %s em %s, q%d fase %.2f" % ["quem ataca:" if i == 0 else "quem recebe:", hit[1], hit[2], tick, float(st._act.get("p", 0.0))]
						bad = top > float(TETO[type])
		if not pairs.is_empty():
			var names := pairs.keys()
			names.sort_custom(func(x: String, y: String) -> bool: return pairs[x][0] > pairs[y][0])
			print("%s %s: %s" % [spec[0], item, ", ".join(names.slice(0, 9).map(func(x: String) -> String: return "%s %.1f (q%d p%.2f)" % [x, pairs[x][0], pairs[x][1], pairs[x][2]]))])
		# Um chute que termina no ar também pode passar no limite de
		# sobreposição. Conferir o calcanhar na janela nominal. A 30 Hz a
		# amostragem é mais esparsa e a folga é de até 4,5 cm.
		if view.apart and item == "chute_giratorio:body" and float(touch[1]) > (4.5 if hz == 30 else FOLGA):
			printerr("%s giratório sem contato do pé na janela (%.2f cm)" % [spec[0], touch[1]])
			bad = true
		worst["%s %s %s" % [spec[0], type, item]] = [top, what, bad, shake, touch]
		fails += int(bad)
		view.queue_free()
		await process_frame
