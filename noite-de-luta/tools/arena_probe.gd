extends SceneTree
## godot --headless --path . --script res://tools/arena_probe.gd
var failures := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error(msg)


func _initialize() -> void:
	call_deferred("_run")


func _mechanics() -> void:
	for damp: float in [0.48, 1.0]:
		var exact := FightStage2D._damped(0.82, -1.4, 14.0, damp, 0.5)
		for rate: int in [24, 30, 60, 120]:
			var state := Vector2(0.82, -1.4)
			for frame in int(rate * 0.5):
				state = FightStage2D._damped(state.x, state.y, 14.0, damp, 1.0 / rate)
			_check(state.distance_to(exact) < 0.0001, "Mola depende do FPS %d" % rate)
	var stop := FightStage2D._slide(2.0, 0.2, 1.0)
	_check(stop > 0.0 and is_equal_approx(stop, -FightStage2D._slide(-2.0, 3.0, 1.0)), "Atrito sem repouso ou assimétrico")
	_check(is_equal_approx(FightStage2D._slide(2.0, 0.2, 0.01), 0.01), "Deslize atravessou a grade")
	for k: String in FightEngine.SCHOOL_MOVE:
		var found := false
		for key: Array in FightStage2D.MOVES[k]:
			if is_equal_approx(float(key[0]), float(FightStage2D.CONTACT[k][1])):
				found = key[1] == FightStage2D.STRIKE[k]
		_check(found, "O contato não bate com a pose " + k)
	# Conferir a curva compilada contra a avaliação original nos dois lados.
	for base_id: String in Styles.bases():
		_check(FightStage2D.RECOVERY.has(base_id), "Escola sem saída de golpe " + base_id)
	var stage := FightStage2D.new()
	var rig := Rig2D.new()
	for family: String in ["boxe", "dutch", "thai", "karate", "wrestler"]:
		rig.guard = family
		for dir: float in [-1.0, 1.0]:
			for target: String in ["head", "body"]:
				var keys := stage._strike_keys("direto", rig, target, dir)
				# Entre os quadros cada junta tem a própria fase (`_strike_phases`). No contato e na volta à
				# guarda as duas contas têm de dar a mesma pose.
				var same := true
				for at: float in [FightStage2D._contact_time("direto"), 1.0]:
					var expected := {"torso": 3.0, "x": 0.25}
					var actual := expected.duplicate()
					stage._keyed(expected, rig, dir, stage._moves_for("direto", rig, target), at)
					stage._keyed(actual, rig, dir, keys, at, true)
					for joint: String in expected:
						same = same and actual.has(joint) and absf(float(expected[joint]) - float(actual[joint])) < 0.001
				_check(same, "Curva de golpe incorreta para " + family + " " + target)
	_check(stage._motion_cache.size() == 20, "Curvas diferentes dividiram a mesma chave")
	stage.free()
	var bout := FightEngine.new()
	bout.f = [Fighter.new(), Fighter.new()]
	bout.s = [{"legs":0.0, "shock":0.0}, {"legs":0.0, "shock":0.0}]
	bout.f[0].natural_kg = 78.0
	bout.f[1].natural_kg = 74.0
	var base := bout._transfer(0, "jab_encontro", false)
	_check(base > bout._transfer(1, "jab_encontro", false), "Massas ignoradas")
	bout.mover = 1
	bout.movement = "cortar"
	_check(bout._transfer(0, "jab_encontro", true) > base, "Encontro sem impulso relativo")
	bout.pos = "clinch"
	bout.s[0].legs = 0.8
	_check(bout._transfer(0, "jab_encontro", true) < base, "Apoio ou clinch ignorado")


func _league_belt() -> void:
	var screen := load("res://scripts/ui/screens/fight_screen.gd") as GDScript
	var w := GameWorld.new()
	var b := Bout.new()
	b.division = "M77"
	w.champions[b.division] = 24
	Leagues.state(w, "vfl").champ[b.division] = 47
	Leagues.state(w, "zen").champ[b.division] = 32
	var holders := {"vfl:qf": -1, "vfl:sf": -1, "vfl:f": 47, "zen:t": 32, "": -1}
	for code: String in holders:
		b.lg = code
		_check(screen._holder(w, b) == holders[code], "Premiação fora de sua liga")
	b.belt = "SAM"
	w.cont_belts[Promotions.cont_key(b.belt, b.division)] = 52
	_check(screen._holder(w, b) == 52, "Cinturão continental")
	b.belt = ""
	b.title = true
	_check(screen._holder(w, b) == 24, "Cinturão principal")


func _league_venues() -> void:
	var old := RealWorld._active
	var w := GameWorld.new()
	w.event_counters._real = 1
	RealWorld.sync(w)
	var stage := FightStage2D.new()
	var ev := FightEvent.new()
	ev.tier = 1
	var state := w.rng.state
	for item in [["vfl","Las Vegas","pfl",false,false], ["zen","Singapura","one",false,true],
			["zen","Bangcoc","one",true,false], ["zen","Tóquio","one",true,false]]:
		ev.kind = item[0]
		ev.city = item[1]
		var identity := Promotions.identity(w,ev)
		var look := OrgLook.of(identity)
		var code := OrgMarks.league(identity)
		var rules := Promotions.rules(w,ev)
		stage.set_event(w,ev)
		_check(code == item[2] and look.belt.plate == code and not stage._ufc(), "Identidade de " + ev.city)
		_check(stage.ring == item[3] and stage._circle == item[4] and stage.ring != rules.cage, "Arena de " + ev.city)
		if ev.kind == "zen":
			_check(rules.weigh == "hidratacao" and rules.judging == "luta" and rules.ground_knees, "Regras do ONE em " + ev.city)
		for tex: Texture2D in [stage._brand, stage._brand_w, BeltArt.league_plate(code), OrgMarks.league_texture(code,false,true)]:
			_check(tex != null and tex.get_width() > 0, "Textura da liga em " + ev.city)
	w.event_counters.erase("_real")
	RealWorld.sync(w)
	ev.city = "Singapura"
	stage.set_event(w,ev)
	_check(stage._league_art == "" and stage.ring and not stage._circle, "Arena da Zenith fictícia")
	_check(state == w.rng.state, "O desenho de arena afetou o sorteio")
	stage.free()
	RealWorld.activate(old)


func _run() -> void:
	_league_venues()
	_league_belt()
	_mechanics()
	for song: String in Walkout.BPM:
		_check(ResourceLoader.exists("res://assets/audio/musica/" + song + ".ogg"), "Música ausente " + song)
	_check(Walkout.song("metal") != Walkout.song("hip-hop"), "Identidade de entrada")
	_check(is_equal_approx(Walkout.stride_time(Walkout.STOP_AT), Walkout.stride_time(Walkout.WALK_S)), "Deslize no fim da entrada")
	var w := GameWorld.new()
	w.rng.seed = 2027
	var seen := {}
	for i in 56:
		var athlete := FighterGenerator.make(w, "M77", 70.0, 0, false, "BRA")
		var before := w.rng.state
		var kit := Wardrobe.fight_kit(w, athlete)
		_check(kit == Wardrobe.fight_kit(w, athlete) and w.rng.state == before, "Roupa instável ou sorteio do mundo consumido")
		seen[[kit.cut, kit.pattern, kit.fabric]] = true
	_check(seen.size() >= 12, "Pouca variedade no elenco")
	var scene := load("res://scripts/ui/fight2d/fight_stage_2d.gd") as GDScript
	for div: String in ["M77", "F57"]:
		var champ := FighterGenerator.make(w, div, 70.0, 0, false, "BRA")
		var rival := FighterGenerator.make(w, div, 70.0, 0, false, "USA")
		champ.look.merge({"sh_print":5, "sh_fabric":2, "sh_title":1, "sh_walk":3, "kit_cut":1, "sh_c":3, "sh_t":9}, true)
		rival.look["sh_c"] = 1
		var original := Wardrobe.fight_kit(w, champ)
		w.champions[div] = champ.id
		var dressed := Wardrobe.fight_kit(w, champ)
		_check(dressed.title and dressed.color != original.color and dressed.pattern == 5, "Conjunto de título")
		var row := {}
		RosterLook.write(row, champ)
		var copy := Fighter.from_dict(champ.to_dict())
		_check(Wardrobe.fight_kit(w, copy) == dressed, "Save do uniforme")
		copy.look = {}
		RosterLook.apply(row, copy)
		_check(Wardrobe.fight_kit(w, copy) == dressed and copy.look.get("sh_walk") == 3, "Elenco com uniforme")
		for side in 2:
			var stage: Control = scene.new()
			stage.setup(w, champ if side == 0 else rival, champ if side == 1 else rival)
			var r: Rig2D = stage.rigs[side]
			_check(r.kit_title and r.shorts == dressed.color and stage.rigs[1 - side].shorts != r.shorts, "Conflito de cores no corner %d" % side)
			var walk_scene := load("res://scripts/ui/fight2d/walkout.gd") as GDScript
			var walk: RefCounted = walk_scene.new(stage)
			walk.order = [side, 1 - side]
			for tick in 12:
				walk.tick(1.0 / 30.0)
			_check(r.walk_top == 3 and r.shirt == dressed.color, "Entrada do campeão")
			_check(walk.cast[side].drape.pose.has("hem_nl"), "Roupa sem movimento na entrada")
			var walker: Dictionary = walk.cast[side].walker
			var ph := float(walker.ph0) + PI * float(walker.f) * Walkout.stride_time(Walkout.WALK_S)
			var settle := Walkout.pose_at(ph, walker.sty, "festa", Walkout.WALK_S)
			_check(settle.nl_k < 6.1 and settle.fl_k < 6.1 and is_zero_approx(settle.y), "Último apoio da caminhada")
			walk.finish()
			_check(r.outfit.is_empty() and r.trim == dressed.trim, "Troca de roupa após a entrada")
			_arena_cast(stage, w, side, div == "M77")
			_fall(stage, side)
			_flex(r, 30 if side == 0 else 60)
			stage.free()
		w.champions.erase(div)
		_check(Wardrobe.fight_kit(w, champ) == original, "Uniforme original perdido")
	print("Arena: %d combinações automáticas em 56 atletas, dois corners, duas divisões, 30 e 60 Hz, falhas=%d" % [seen.size(), failures])
	quit(1 if failures else 0)


func _arena_cast(stage: Control, w: GameWorld, side: int, title: bool) -> void:
	var before := w.rng.state
	_check(stage.ref.duty == "arbitro" and stage.doctor.duty == "medico" and stage.ref.shirt != stage.doctor.shirt, "Equipe médica sem identificação")
	_check(stage.coaches[side].duty == "tecnico" and stage.announcer.duty == "locutor", "Funções da transmissão")
	stage.production = 2
	stage._U = 40.0
	stage._ground = 420.0
	stage._bake_arena(800.0, 480.0, false)
	var rows: Array = stage._crowd_layers
	_check(rows.size() == 7, "Lotação da arena")
	var first: ArrayMesh = rows[0].mesh
	for row in rows:
		_check(row.mesh.get_surface_count() == 1 and row.count >= 4 and row.count <= 40, "Malha da arquibancada")
	stage._bake_arena(800.0, 480.0, false)
	_check(first == stage._crowd_layers[0].mesh, "Torcida reconstruída a cada quadro")
	stage._bake_arena(800.0, 480.0, true)
	_check(stage._crowd_layers.size() == 2 and stage._crowd_layers[0].mesh != first, "Arquibancada do APEX")
	# A tela pode enfileirar o anúncio antes de o motor declarar quem venceu.
	var staff := {}
	for n in range(2, 6):
		stage._present_round(n)
		staff[n] = stage.girl.face
		for prior in range(2, n):
			_check(staff[prior] != staff[n], "Equipe repetida em rounds distintos")
	stage._present_round(2)
	_check(staff[2] == stage.girl.face, "Equipe não se manteve no mesmo evento")
	stage.announce(title)
	stage.decision(side)
	stage._tick_announce(0.01)
	stage._animate_promoter(0.01)
	_check((stage.promoter != null) == title, "Presença indevida ou ausência do promotor")
	if title and stage.promoter != null:
		var host: Rig2D = stage.promoter
		_check(host.duty == "promotor" and host.face == stage._promoter().face, "Dirigente da organização instável")
		var champ: Rig2D = stage.rigs[side]
		var sign_side := -1.0 if side == 0 else 1.0
		champ.px = stage._ann_c + sign_side * 1.9
		stage._tick_announce(3.43)
		stage._animate_promoter(1.0 / 60.0)
		var hip: Vector2 = champ.joints(0, 0, 1).hip
		var joints := host.joints(0, 0, 1)
		for key in ["na_wr", "fa_wr"]:
			_check(hip.distance_to(joints[key]) < 0.85, "Mão fora do cinturão no canto %d" % side)
		_check(champ.belt == 1.0 and host.px * sign_side > champ.px * sign_side, "Entrega do cinturão")
	_check(before == w.rng.state, "Elenco da arena consumiu o sorteio da carreira")


func _fall(stage: Control, side: int) -> void:
	stage.rigs[side].px = 0.0
	stage._ko_kind = 3
	stage._fall_begin(side)
	var slow := float(stage._fall["end"])
	stage._impact_momentum[side] = 1.6
	stage._fall_begin(side)
	var fast := float(stage._fall["end"])
	_check(fast < slow and fast > 0.0, "Impulso não altera o tempo de queda")
	stage._fall["land"] = fast
	stage._fall["bounce"] = 0.13
	var peak := 0.0
	for i in 31:
		stage._end_t = fast + float(i) / 60.0
		var y := float(stage._fall_pose({}).y)
		_check(y >= 0.0 and y <= 0.1301, "Colisão fora do limite da lona")
		if i == 30:
			_check(is_zero_approx(y), "Corpo não assentou")
		peak = maxf(peak, y)
	_check(peak > 0.12, "Repique do contato ausente")


func _flex(r: Rig2D, rate: int) -> void:
	var dt := 1.0 / float(rate)
	r.pose = {}
	r.secondary(dt)
	var start := r.pose.duplicate()
	r.pose.merge({"nl_h":72.0, "head":43.0, "torso":34.0}, true)
	for i in int(rate / 8):
		r.secondary(dt)
	_check(absf(r.pose.tail_root - r.pose.tail_tip) > 0.01, "Inércia da ponta do cabelo")
	_check(r.pose.hem_nl > r.pose.hem_fl and r.pose.hem_nl <= 0.14, "Barras das pernas independentes")
	var mirrored := Rig2D.swap_sides(r.pose)
	_check(mirrored.hem_fl == r.pose.hem_nl and mirrored.fold_fl == r.pose.fold_nl, "Barra no replay espelhado")
	var replay := Rig2D.blend(start, r.pose, 0.5)
	for key in Rig2D.SOFT:
		_check(is_equal_approx(float(replay[key]), float(r.pose[key]) * 0.5), "Replay de " + key)
	r.pose = {}
	for i in rate * 2:
		r.secondary(dt)
	for key in Rig2D.SOFT:
		_check(absf(float(r.pose[key])) < 0.001, "Mola sem repouso em " + key)
	r.dir *= -1.0
	r.px += 8.0
	r.secondary(dt)
	_check(is_zero_approx(r.pose.tail_tip), "Arrasto após o corte da câmera")
