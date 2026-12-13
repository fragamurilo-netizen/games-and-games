extends SceneTree
## Dano por alvo, registro por round, corte tratado, volta aos treinos e compatibilidade.

var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha em ", what)


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 182
	var fa := FighterGenerator.make(w, "M77", 72.0)
	var fb := FighterGenerator.make(w, "M77", 72.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 182
	var e := FightEngine.new()
	e.setup(fa, fb, 3, false, rng)
	e.begin_round()
	var state: Dictionary = e.s[1]
	state["body"] = 0.65
	state["legs"] = 0.75
	var v := FightDamage.snapshot(state)
	check(int(v[FightDamage.BODY]) == 50 and int(v[FightDamage.LEGS]) == 50 and FightDamage.overall(v) > 50, "corpo e pernas sem dano na cabeça")
	e.s[0]["total"]["head"] = 1
	e._bleeding(1, 1.0, "cotovelada", 0.25)
	e._beat("golpe", 0, {"hit": true, "z": "head", "k": "cotovelada"})
	var before: Dictionary = e.beats.back()
	e._bleeding(1, 1.0, "direto")
	check(state["bleed"] == before["bleed"][1], "contato no nariz não reabre supercílio")
	e._bleeding(1, 1.0, "direto", 0.2)
	check(before["flows"][1][2] == 0.0 and state["flows"][2] > 0.0, "fluxo independente")
	check(before["sites"][1][2] == 0.0 and state["sites"][2] == 0.2, "instantâneo independente")
	check(before["sites"][1][0] == 0.25 and state["source"] == 2, "supercílio e nariz")
	var flow := float(state["bleed"])
	e.between_rounds()
	check(is_equal_approx(state["bleed"], flow * 0.35) and is_equal_approx(state["cut"], 0.45), "o corner reduz o fluxo e preserva o corte")
	e.begin_round()
	check(state["peak"] == state["bleed"], "pico reinicia no round seguinte")
	e._bleeding(1, 0.6, "cotovelada")
	check(int(state["source"]) == 0 and float(state["bleed"]) > flow * 0.35, "reabertura localizada")
	var stage := FightStage2D.new()
	stage.setup(w, fa, fb)
	stage._damage_state(before)
	var rig: Rig2D = stage.rigs[1]
	var frame := stage._frame(0.0)
	rig.wound = Vector2.ZERO
	rig.sites = []
	rig.flows = []
	stage._restore_damage(frame)
	check(rig.wound == FightDamage.SITES[0] and rig.sites[0] == 0.25, "replay guarda o local da marca")
	check(rig.flows == before["flows"][1] and rig.local_flow(0) > 0 and rig.local_flow(2) == 0, "replay preserva fluxos")
	stage.free()
	e._absorb(1, 0.64, 0.9, "direto")
	state.guard_load = 0.8
	var impact := float(state.shock)
	var eye := float(state.swell)
	var blood := float(state.bleed)
	var saved := state.duplicate(true)
	var fast := e._absorb(1, 0.6, 0.88, "direto")
	e.s[1] = saved
	e._recover_contact(saved, 22.0)
	check(saved.bleed < blood and saved.swell > eye, "coagulação e inchaço gradual")
	check(saved.shock < impact and saved.guard_load < 0.8, "recuperação da guarda e do impacto")
	check(e._absorb(1, 0.6, 0.88, "direto") < fast, "intervalo entre contatos")
	var totals := FightHud.sum([{"sig_att": 10, "sig_land": 6, "clean": 2}, {"sig_att": 6, "sig_land": 2, "clean": 1}])
	check(FightHud.text("accuracy", totals) == "50%" and FightHud.text("clean", totals) == "3", "precisão ponderada pelos golpes")
	check(FightHud.text("accuracy", {}) == "—", "sem tentativas")
	var cards := FightHud.LiveCard.new(["A", "B"], [[10, 9]], 5)
	cards.set_stats({}, {})
	check(cards.live_cells[0].text == "–" and cards.sums[1].text == "9", "sem antecipar o round")
	cards.set_stats({"sig_land": 2}, {"sig_land": 4})
	check(cards.sums[0].text == "19" and cards.sums[1].text == "19", "parcial por atleta")
	cards.free()
	var targets := FightHud.Targets.new()
	targets.set_hits({"body": 2}, {"head": 4, "legs": 1})
	check(targets._hits == [[0, 2, 0], [4, 0, 1]], "alvos por autor")
	targets.free()
	var b := Bout.new()
	b.status = "feita"
	b.result = {"damage": [e.damage_snapshot()], "stats": [totals, {"clean": 0, "glance": 4, "hurt": 2}], "medical": [0, 4]}
	var stored := Bout.from_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	check(stored.result.stats[0].clean == 3 and stored.result.stats[1].glance == 4 and stored.result.stats[1].hurt == 2, "contatos no save")
	var old := Bout._unpack_stats(Bout._pack_stats({"sig_land": 8})) as Dictionary
	check(not old.has("clean") and old.sig_land == 8, "luta antiga não ganha zeros de contato")
	check(stored.result["damage"][0][1][FightDamage.BROW] == 25 and stored.result["medical"][1] == 4, "carreira gravada")
	check(not Bout.from_dict(Bout.new().to_dict()).result.has("damage"), "luta antiga sem laudo")
	fa.id = 20
	fb.id = 21
	fa.team_id = 1
	fb.team_id = 1
	w.fighters[fa.id] = fa
	w.fighters[fb.id] = fb
	fa.training["intensity"] = 2
	fa.camp = {"partner": fb.id, "spar": true, "place": "casa"}
	fa.suspension = 3
	check(Camp.partner(w, fa) == null and Camp.weekly_cost(w, fa) == 0 and Camp.intensity_for(fa) == 0, "sem contato nem cobrança")
	check(Matchmaker.free_from(w, fa) >= w.week + 3, "suspensão respeitada na agenda")
	fa.suspension = 0
	check(Camp.weekly_cost(w, fa) > 0 and Camp.partner(w, fa) == fb and Camp.intensity_for(fa) == 2, "retomada das escolhas")
	fb.suspension = 2
	check(Camp.partner(w, fa) == null, "parceiro suspenso")
	print("Mapa de danos e suspensão médica · falhas ", failures)
	quit(0 if failures == 0 else 1)
