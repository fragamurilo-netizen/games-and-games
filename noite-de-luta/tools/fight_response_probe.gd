extends SceneTree
## Testa transmissão e lesões com atletas gerados, independentemente da taxa de renderização.
## godot --headless --path . --script res://tools/fight_response_probe.gd

var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha em ", label)


func _injuries(e: FightEngine) -> void:
	var s: Dictionary = e.s[0]
	for site in 4:
		var total := FightDamage.clot(0.56, 0.49, site, 27.0)
		var sub := 0.56
		for i in 54:
			sub = FightDamage.clot(sub, 0.49, site, 0.5)
		check(is_equal_approx(total, sub), "coagulação em subpassos")
		FightDamage.contusion(s, site, 0.23 * (site + 1), 0.79)
		for other in range(site + 1, 4):
			check(s.marks[other] == 0.0, "contusão localizada")
	var packed := FightDamage.pack_marks(s.marks)
	var restored := FightDamage.unpack_marks(int(JSON.parse_string(str(packed))))
	for site in 4:
		check(absf(restored[site] - s.marks[site]) <= 0.00501, "compressão por região")
	s.winded = 0.83
	s.sting = 0.91
	s.flurry = 1.3
	s.flows = [0.46, 0.0, 0.31, 0.0]
	s.bleed = 0.77
	s.edema = 0.43
	var copy := s.duplicate(true)
	e._recover_contact(s, 22.0)
	for i in 22:
		e._recover_contact(copy, 1.0)
	for key in ["winded", "sting", "flurry", "bleed", "swell", "edema", "shock"]:
		check(is_equal_approx(s[key], copy[key]), "recuperação de " + key)
	check(s.flurry < 0.2 and s.winded < s.sting and s.sting < 0.3, "alívio entre trocas")
	check(s.swell > 0.0 and is_equal_approx(s.edema + s.swell, 0.43), "edema progressivo")
	check(FightDamage.pack_marks(s.marks) == packed, "marcas persistentes")


func _broadcast(stage: FightStage2D, e: FightEngine) -> void:
	var previous := 0.0
	var staged := 0
	var contacts := 0
	var sample := {}
	while e.round_live:
		var first := e.beats.size()
		var start := e.t
		e.step_round()
		for j in range(first, e.beats.size()):
			var beat: Dictionary = e.beats[j]
			var cue := float(beat.get("cue", beat.t))
			check(cue >= previous and cue >= start and cue <= beat.t, "ordem de preparação")
			previous = cue
			if beat.type in ["golpe", "gnp"]:
				check(cue < beat.t and beat.cadence >= 88 and beat.cadence <= 137, "gesto cronometrado")
				staged += 1
				if beat.hit and beat.get("z", "") == "head" and beat.has("marks"):
					contacts += 1
					if beat.type == "golpe" and beat.pos == "solto" and sample.is_empty():
						sample = beat
	check(staged > 0 and contacts > 0 and not sample.is_empty(), "amostra de contato")
	if sample.is_empty():
		return
	var victim: Rig2D = stage.rigs[1 - sample.side]
	var marks := FightDamage.unpack_marks(sample.marks[1 - sample.side])
	stage._start(sample)
	check(victim.face_marks.x < 0.0, "preparação sem marca adiantada")
	stage._settle_strike()
	check(victim.face_marks == marks, "impacto no instante do salto")
	var frame := stage._frame(1.0 / 30.0)
	victim.face_marks = Vector4.ZERO
	stage._restore_damage(frame)
	check(victim.face_marks == marks, "replay restaura contusão")
	var fresh := sample.duplicate()
	fresh.cadence = 90
	stage._start(fresh)
	var duration := float(stage._act.dur)
	fresh.cadence = 129
	stage._start(fresh)
	check(float(stage._act.dur) > duration * 1.4, "gesto sob cansaço")
	var drop := {"type": "queda", "side": 0, "pos": "chao", "g": "guarda", "top": 0, "dist": 1, "cage": false,
		"td": "quadril", "ok": true, "body": [0.0, 0.87]}
	var target: Rig2D = stage.rigs[1]
	target.body_dmg = 0.0
	stage._start(drop)
	check(target.body_dmg == 0.0, "projeção sem dano antes da queda")
	for i in 33:
		stage._process(1.0 / 30.0)
	check(is_equal_approx(target.body_dmg, 0.87), "dano na chegada à lona")
	var archive: Array = JSON.parse_string(JSON.stringify(e.reel.pack()))
	var restored := 0
	for clip: Array in archive:
		for beat: Dictionary in FightEngine.Reel.unpack(clip):
			if beat.has("marks") and beat.has("cadence"):
				restored += 1
	check(restored > 0, "a fita guarda marcas e andamento")
	print("Preparações ", staged, ", contatos de cabeça ", contacts, ", lances na fita com cadência e marcas ", restored)


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 116
	var a := FighterGenerator.make(world, "M70", 70)
	var b := FighterGenerator.make(world, "M70", 70)
	var stage := FightStage2D.new()
	stage.setup(world, a, b)
	stage.intro = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var e := FightEngine.new()
	e.setup(a, b, 3, false, rng, {"capture": true})
	e.begin_round()
	_broadcast(stage, e)
	var fresh := FightEngine.new()
	fresh.setup(a, b, 3, false, rng)
	fresh.begin_round()
	_injuries(fresh)
	stage.free()
	print("Sonda de reações e cronologia · falhas ", failures)
	quit(int(failures > 0))
