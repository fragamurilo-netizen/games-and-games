extends SceneTree
## godot --headless --script res://tools/direct_play_probe.gd -- --n=4 --seed=19 [--log]
## Cada caso repete a mesma dupla, planos, canto e sorteio inicial em quatro
## estratégias. --n=250 gera mil lutas de um round. É um ensaio de entradas
## automatizadas, sem renderização. Não mede FPS nem a habilidade de pessoas.

const POLICIES := ["jab", "variado", "agarrar", "guarda"]
const SCHOOLS := ["boxe", "wrestling", "muay_thai", "bjj", "kickboxing", "judo", "mma"]
const MIX := ["jab", "direto", "chute_baixo", "finta", "gancho", "chute_corpo", "clinch", "queda"]
const STEP := 0.2


func _action(e: FightEngine, style: String, input: RandomNumberGenerator) -> String:
	if style == "guarda":
		return "guarda"
	if e.direct_ready() > 0.0:
		return ""
	if e.direct_attacker >= 0:
		return "apertar" if e.control_side == e.direct_attacker else "escapar"
	match e.pos:
		"solto":
			if style == "jab":
				return "jab"
			if style == "agarrar":
				return "clinch" if input.randf() < 0.45 else "queda"
			return MIX[input.randi_range(0, MIX.size() - 1)]
		"clinch":
			if style == "jab":
				return "soltar"
			if style == "agarrar":
				return "dominar" if e.tie_owner != e.control_side else "trip"
	var legal := e.direct_actions() + e.direct_actions(true)
	if style == "jab":
		return "levantar" if "levantar" in legal else "repor"
	if style == "agarrar":
		for a: String in ["finalizar", "passar", "raspar", "repor"]:
			if a in legal:
				return a
	return legal[input.randi_range(0, legal.size() - 1)]


func _problem(e: FightEngine, before: float) -> String:
	if not is_finite(e.t) or e.t <= before or e.t > FightEngine.ROUND_S:
		return "relógio"
	if not is_finite(e.space) or not is_finite(e.lane) or absf(e.space) > 1.0 or absf(e.lane) > 1.0 or (e.ring and e.cage):
		return "limites da arena"
	if not is_finite(e.direct_range) or e.direct_range < 0.0 or e.direct_range > 2.0:
		return "distância"
	if e.pos == "chao" and (e.top not in [0, 1] or not FightEngine.GPOS_NAME.has(e.gpos)):
		return "posição de solo"
	if e.pos == "clinch" and e.tie_owner not in [0, 1]:
		return "controle de clinch"
	for state: Dictionary in e.s:
		var st := float(state.st)
		if not is_finite(st) or st < 0.0 or st > 1.0:
			return "fôlego"
	return ""


func _play(e: FightEngine, style: String, side: int, seed_v: int, row: Dictionary) -> String:
	var input := RandomNumberGenerator.new()
	input.seed = seed_v
	e.begin_round()
	e.set_control(side)
	for i in ceili(FightEngine.ROUND_S / STEP):
		var before := e.t
		var x := 1.0 if style == "agarrar" else clampf(1.0 - e.direct_range, -1.0, 1.0)
		var axis := Vector2(x, 0.5 if i % 32 < 16 else -0.5).limit_length()
		e.direct_step(STEP, axis, _action(e, style, input))
		var issue := _problem(e, before)
		if not issue.is_empty():
			return issue
		if not e.round_live:
			break
	var phases: Array = e.timeline[0]
	if e.round_live or phases[0] + phases[1] + phases[2] != roundi(e.t):
		return "fim do round ou duração das fases"
	var result := e.finalize()
	if result.winner not in [-1, 0, 1] or result.method.is_empty():
		return "resultado"
	for stat: Dictionary in result.stats:
		if stat.sig_land > stat.sig_att or stat.td > stat.td_att or stat.sub_lock > stat.sub_att:
			return "acertos acima das tentativas"
	var mine: Dictionary = result.stats[side]
	if style == "guarda" and mine.sig_att + mine.td_att + mine.sub_att > 0:
		return "ataque sem comando"
	row.v += int(result.winner == side)
	row.d += int(result.winner == 1 - side)
	row.s += e.t
	row.st += float(e.s[side].st)
	row.golpes += mine.sig_att
	row.quedas += mine.td_att
	row.chaves += mine.sub_att
	row.solo += phases[2]
	return ""


func _initialize() -> void:
	var n := 4
	var seed_v := 19
	var log_each := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--n="):
			n = int(arg.substr(4))
		elif arg.begins_with("--seed="):
			seed_v = int(arg.substr(7))
		elif arg == "--log":
			log_each = true
	if n <= 0:
		push_error("Informe --n positivo (duplas por estratégia).")
		quit(1)
		return
	var summary := {}
	for style: String in POLICIES:
		summary[style] = {"v": 0, "d": 0, "s": 0.0, "st": 0.0, "golpes": 0, "quedas": 0, "chaves": 0, "solo": 0}
	var start := Time.get_ticks_msec()
	var divisions := DataDB.divisions()
	for i in n:
		var w := GameWorld.new()
		w.rng.seed = seed_v + i
		var div: Dictionary = divisions[(8 + i * 7) % divisions.size()]
		var level := w.rng.randf_range(50.0, 84.0)
		var a := FighterGenerator.make(w, div.id, level, 0, false, "", SCHOOLS[i % SCHOOLS.size()])
		var b := FighterGenerator.make(w, div.id, level, 0, false, "", SCHOOLS[(i + 3) % SCHOOLS.size()])
		var side := i % 2
		var initial := w.rng.state
		for style: String in POLICIES:
			w.rng.state = initial
			var e := FightEngine.new()
			e.setup(a, b, 1, false, w.rng, {"ko": div.ko, "narrate": false, "timeline": true, "adjustments": true, "rules": {"cage": i % 4 in [0, 3]}})
			var plan: Dictionary = e.plans[1 - side].duplicate()
			plan.jogo = i % 3
			plan.distancia = (i / 3) % 3
			e.set_plan(1 - side, plan)
			var issue := _play(e, style, side, seed_v + i, summary[style])
			var tag := "semente %d, caso %d, %s, %s x %s, canto %d, %s, %.2f s" % [seed_v, i, div.id, a.base, b.base, side, style, e.t]
			if not issue.is_empty():
				push_error("%s · %s" % [tag, issue])
				quit(1)
				return
			if log_each:
				print("%s · %s, vencedor %d" % [tag, e.result.method, e.result.winner])
	print("Por estratégia · vitórias/derrotas/demais · médias por luta do atleta controlado")
	for style: String in POLICIES:
		var r: Dictionary = summary[style]
		print("%-8s %d/%d/%d · %.1f s · fôlego %.1f%% · tentativas de golpes %.1f, quedas %.1f, finalizações %.1f · solo %.1f%%" % [
			style, r.v, r.d, n - r.v - r.d, r.s / n, r.st * 100.0 / n, float(r.golpes) / n, float(r.quedas) / n, float(r.chaves) / n, r.solo * 100.0 / r.s])
	print("%d lutas · semente %d · %d ms · sem falhas de integridade" % [n * POLICIES.size(), seed_v, Time.get_ticks_msec() - start])
	quit()
