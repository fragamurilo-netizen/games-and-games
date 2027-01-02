extends Node
## Bancada da academia 3D: monta o lugar com o atleta e fotografa o jogo como ele aparece. Não entra no jogo.
## godot --script res://tools/design_shots.gd -- --runner=place_lab --out=DIR [--tier=1] [--shot=anda|volta|poses|luz]
const View := preload("res://scripts/ui/gym3d/place_view.gd")
const Pad := preload("res://scripts/ui/gym3d/walk_pad.gd")
const Gym := preload("res://scripts/ui/gym3d/place_gym.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const M := ArenaBowl.METER
const DRILLS := {"saco": ["saco", "res://scripts/ui/gym3d/drill_bag.gd"], "manopla": ["tatame", "res://scripts/ui/gym3d/drill_mitts.gd"], "forca": ["forca", "res://scripts/ui/gym3d/drill_lift.gd"],
	"corrida": ["corrida", "res://scripts/ui/gym3d/drill_run.gd"], "sprawl": ["tatame", "res://scripts/ui/gym3d/drill_sprawl.gd"], "video": ["video", "res://scripts/ui/gym3d/drill_tape.gd"]}
var out_dir := "user://lab"
var _snaps := 0
var _taken := 0


func arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
	return fallback


func snap(label: String) -> void:
	var start := Time.get_ticks_msec()
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(label + ".png"))
	RenderingServer.render_loop_enabled = false
	_snaps += Time.get_ticks_msec() - start
	_taken += 1


func _ready() -> void:
	var tier := int(arg("tier", "1"))
	AppSettings.fight_quality = int(arg("quality", "2"))
	var view := View.new()
	add_child(view)
	var gym := Gym.new()
	var start := Time.get_ticks_msec()
	view.build(func(place): gym.build(place, {"tier": tier, "name": "Atelier Combat", "short": "ATC", "c1": Color("#8C1D2B"), "c2": Color("#F1F0EC"), "seed": 7, "wins": 4,
		"flags": ["BRA", "USA", "MEX", "ARG", "GEO", "RUS"], "clock": "18:42",
		"posters": [{"a": "Nogueira", "b": "Van Dijk", "when": "14 MAR 2026"}, {"a": "Sakamoto", "b": "Duarte", "when": "02 AGO 2026"}, {"a": "Petrov", "b": "Lins", "when": "21 NOV 2026"}, {"a": "Amaral", "b": "Ruiz", "when": "09 MAI 2025"}, {"a": "Costa", "b": "Keane", "when": "30 JAN 2025"}]}))
	print("salao em ms ", Time.get_ticks_msec() - start)
	var w := GameWorld.new()
	var f := FighterGenerator.make(w, "M70", 62.0, 24, false, "BRA")
	var hero := Body.new()
	hero.athlete(view.room, f, "treino", Color("#1D1F25"), Color("#8C1D2B"), "ATC")
	view.put_hero(hero, arg_spot(view, arg("at", "saida")), -PI * 0.5)
	var pad := Pad.new()
	add_child(pad)
	match arg("shot", "anda"):
		"anda":
			for i in 3:
				await get_tree().process_frame
			await snap("t%d-chegada" % tier)
			view.drive = Vector2(0.0, -1.0)
			for i in 26:
				view._process(0.034)
				await get_tree().physics_frame
			await snap("t%d-andando" % tier)
			view.drive = Vector2(0.8, -0.5)
			for i in 26:
				view._process(0.034)
				await get_tree().physics_frame
			await snap("t%d-virando" % tier)
			view.drive = Vector2.ZERO
			for i in 30:
				view._process(0.034)
				await get_tree().physics_frame
			await snap("t%d-parado" % tier)
		"teste":
			for i in 3:
				await get_tree().process_frame
			print("cam ", view.cam.global_transform, " fov ", view.cam.fov, " vista ", view._view.size, " tela ", view.size)
			await snap("teste-tudo")
			view._env.glow_enabled = false
			view._elapsed = 1.0
			await snap("teste-semglow")
			view._surface.material = null
			view._elapsed = 1.0
			await snap("teste-semcurva")
			hero.root.visible = false
			view._elapsed = 1.0
			await snap("teste-sematleta")
			view._sun.shadow_enabled = false
			view._elapsed = 1.0
			await snap("teste-semsombra")
		"treino":
			pad.visible = false
			for key in arg("drill", "saco,manopla").split(","):
				await _drill(view, gym, w, f, hero, key)
		"volta":
			for s: Dictionary in view.place.spots:
				view.go_to(s.at, s)
				for i in 420:
					view._process(0.034)
					if not view.walking():
						break
				view.yaw = ((s.mark as Vector2) - (s.at as Vector2)).angle() + 0.35
				for i in 20:
					view._process(0.034)
				print(s.id, " em ", hero.at / M, " pedido ", s.at, " perto ", view.near.get("id", ""))
				await snap("t%d-%s" % [tier, s.id])
	get_tree().quit()


## Joga um treino sozinho e fotografa: preparo, primeiro golpe no contato, meio e fim.
func _drill(view: Control, gym: RefCounted, w: GameWorld, f: Fighter, hero: RefCounted, key: String) -> void:
	var spot := {}
	for s: Dictionary in view.place.spots:
		if s.id == DRILLS[key][0]:
			spot = s
	if spot.is_empty():
		spot = view.place.spots[0]
	if view.people.is_empty():
		var coach := Body.new()
		coach.person(view.room, {"seed": 411, "ethnic": FaceGen.E_LAT, "age": 52, "name": "Mestre Toledo"}, "tecnico", Color("#8C1D2B"), Color("#F1F0EC"))
		coach.role = "tecnico"
		view.add_person(coach, (spot.at as Vector2) + Vector2(1.2, 0.0), PI)
		for i in 2:
			var m := FighterGenerator.make(w, "M70", 58.0, 23 + i, false, "BRA")
			var b := Body.new()
			Human3D.reduce = true
			b.athlete(view.room, m, "treino", Color("#1D1F25"), Color("#8C1D2B"), "ATC")
			Human3D.reduce = false
			b.role = "parceiro"
			view.add_person(b, (spot.at as Vector2) + Vector2(-1.4, 1.4 - 2.8 * i), 0.0)
	view.put_hero(hero, spot.at, ((spot.mark as Vector2) - (spot.at as Vector2)).angle())
	view.busy = true
	var d: Control = (load(DRILLS[key][1]) as GDScript).new()
	d.ctx = {"gym": gym, "coach": view.people[0], "mates": view.people.slice(1), "w": w, "f": f, "opp": FighterGenerator.make(w, "M70", 64.0, 27, false, "USA"), "spot": (spot.at as Vector2) * M, "face": ((spot.mark as Vector2) - (spot.at as Vector2)).angle()}
	d.touch = size_is_tall()
	add_child(d)
	d.begin(view, hero, 60.0, 5)
	d.finished.connect(func(score: float, parts: Array): print(key, " nota ", snappedf(score, 0.01), " ", parts))
	var shots := 0
	var steps := 0
	var spent := 0
	var clock := 0.0
	var hit_at := -1.0
	var press := 0.0
	var most := int(arg("fotos", "3"))
	while is_instance_valid(d) and clock < 60.0 and (d.on or not d.over):
		clock += 0.034
		press -= 0.034
		if d.on and not d.over:
			match key:
				"saco":
					if press <= 0.0 and d.rest <= 0.0 and d.step_i < d.combo.size():
						d._down(String(d.combo[d.step_i]))
						press = 0.34
						hit_at = clock + 0.16
				"manopla":
					if d.cue != "" and d.cue_t > 0.22:
						d._down(d.cue)
						hit_at = clock + 0.16
				"forca":
					if d.held == "" and not d.rising:
						d._down("desce")
					elif d.held != "" and d.depth >= 0.92:
						d._up("desce")
						hit_at = clock
				"corrida":
					if d.pace < d.aim - 0.01 and d.held == "":
						d._down("corre")
					elif d.pace > d.aim + 0.02 and d.held != "":
						d._up("corre")
				"sprawl":
					if d.live > 0.24:
						d._down("sprawl")
						hit_at = clock + 0.45
				"video":
					if not d.showing and d._hold <= 0.0 and d.t < 6.4 and d.n < d.asks.size():
						d._down(str(int(d.asks[d.n][2])))
		var t0 := Time.get_ticks_usec()
		d.step(0.034)
		view._elapsed = 1.0
		view._process(0.034)
		spent += Time.get_ticks_usec() - t0
		steps += 1
		if shots == 0 and clock > 1.0:
			shots = 1
			await snap("%s-0" % key)
		elif hit_at > 0.0 and clock >= hit_at and shots < most:
			hit_at = -1.0
			shots += 1
			await snap("%s-%d" % [key, shots])
		elif key in ["corrida", "video"] and shots < most and clock > 2.0 + shots * 4.2:
			shots += 1
			await snap("%s-%d" % [key, shots])
		if d.over and not d.on:
			break
	print(key, " ms por quadro ", snappedf(spent / 1000.0 / maxi(1, steps), 0.01), " quadros ", steps, " foto ms ", _snaps / maxi(1, _taken))
	d.queue_free()
	view.release_shot()
	view.busy = false
	await get_tree().process_frame


func size_is_tall() -> bool:
	var s := get_viewport().get_visible_rect().size
	return s.y > s.x


func arg_spot(view: Control, id: String) -> Vector2:
	for s: Dictionary in view.place.spots:
		if s.id == id:
			return s.at
	return Vector2.ZERO
