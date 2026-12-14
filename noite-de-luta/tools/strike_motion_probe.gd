extends SceneTree
## godot --headless --path . --script res://tools/strike_motion_probe.gd [-- --detalhe]
## Os golpes da 2.2 precisam chegar ao alvo no quadro marcado, tanto na guarda
## convencional quanto na canhota. Não compara uma foto a uma pose ideal.

const TECHNIQUES := [
	"jab_finta", "jab_vertical", "jab_ombro", "direto_esquiva", "direto_troca", "direto_plexo",
	"overhand_passo", "gancho_pivo", "gancho_ombro", "uppercut_intercepta", "uppercut_curto", "cruzado_finta",
	"chute_baixo_passo", "chute_baixo_externo", "chute_panturrilha_troca", "chute_frontal_passo",
	"chute_frontal_troca", "chute_lateral_tras", "chute_medio_troca", "chute_medio_pivo",
	"chute_alto_passo", "chute_pergunta_frente", "joelhada_entrada", "joelhada_tras",
	"joelhada_coxa_interna", "cotovelada_cruzada", "cotovelada_subida", "cotovelada_corte",
]

var errors := 0
var samples := 0
var worst := {}
var verbose := false


func _check(valid: bool, label: String) -> void:
	if not valid:
		errors += 1
		printerr(label)


func _catalog() -> bool:
	var distinct := {}
	for k: String in TECHNIQUES:
		var kind: Dictionary = FightEngine.STRIKES[k]
		var family: String = FightEngine.SCHOOL_MOVE[k]
		var moves: Array = FightStage2D.MOVES[k]
		var c: Array = FightStage2D.CONTACT[k]
		var code := String(c[0])
		var mark := float(c[1])
		_check(FightEngine.STRIKES.has(family) and FightEngine.STRIKE_NAMES.has(k), "Família ou nome ausente · " + k)
		_check(FightEngine.POOL.any(func(pool: Dictionary): return float(pool.get(k, 0.0)) > 0), "Sem distância · " + k)
		_check((k in FightEngine.ELBOWS) == code.ends_with("e"), "Regra de cotovelo · " + k)
		_check((k in FightStage2D.LEG_FREE) == (code.right(1) in ["l", "k"]), "Apoio incorreto · " + k)
		for next: String in FightEngine.FOLLOW[k]:
			_check(FightEngine.STRIKES.has(next), "Sequência desconhecida · " + next)
		_check(not distinct.has(hash(moves)), "Animação repetida · " + k)
		distinct[hash(moves)] = true
		_check(moves[0] == [0.0, {}] and moves[-1] == [1.0, {}], "Guarda incompleta · " + k)
		var marked := 0
		var prev := -1.0
		for frame: Array in moves:
			_check(float(frame[0]) > prev, "Ordem dos quadros · " + k)
			prev = float(frame[0])
			if is_equal_approx(prev, mark):
				marked += 1
				_check(frame[1] == FightStage2D.STRIKE[k], "Contato fora do quadro · " + k)
		_check(marked == 1 and kind.zone in ["head", "body", "legs"], "Alvo ou instante inválido · " + k)
	return distinct.size() == TECHNIQUES.size() and errors == 0


func _distance(d: Rig2D, tip: Vector2, k: String, zone: String, covered: bool) -> float:
	var j := d.joints(0, 0, 1)
	var lead := d.lead()
	if covered:
		if zone == "leg":
			return tip.distance_to(Geometry2D.get_closest_point_to_segment(tip, j[lead + "l_kn"], j[lead + "l_an"]))
		return tip.distance_to(Geometry2D.get_closest_point_to_segment(tip, j[lead + "a_el"], j[lead + "a_wr"]))
	if k == "jab_ombro":
		return tip.distance_to(j[lead + "a_sh"])
	if zone == "leg":
		var end: Vector2 = j[lead + "l_an"] if k == "chute_panturrilha_troca" else j.hip
		return tip.distance_to(Geometry2D.get_closest_point_to_segment(tip, j[lead + "l_kn"], end))
	return tip.distance_to(j.head if zone == "head" else (j.neck as Vector2).lerp(j.hip, 0.45))


func _case(w: GameWorld, a: Fighter, b: Fighter, k: String, side: int, rate: int, covered: bool) -> void:
	var stage := FightStage2D.new()
	stage.setup(w, a, b)
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	var dt := 1.0 / rate
	var zone: String = FightEngine.STRIKES[k].zone
	if zone == "legs":
		zone = "leg"
	var distance := 1 if FightEngine.POOL[1].has(k) else 2
	var beat := {"r": 1, "t": 12.3, "type": "golpe", "side": side, "pos": "solto", "g": "", "top": -1, "cage": false,
		"dist": distance, "k": k, "z": zone, "hit": not covered, "dmg": 0.0 if covered else 0.75}
	if covered:
		beat.def = "check" if zone == "leg" else "block"
	for i in roundi(rate * 0.42):
		stage._process(dt)
	stage.add_beat(beat)
	var label := "%s · %s · lado %d · %d Hz · %s" % [k, a.division, side, rate, "bloqueio" if covered else "limpo"]
	var marked := FightStage2D._contact_time(k)
	var gap := INF
	for i in rate * 2:
		stage._process(dt)
		if stage._act.is_empty():
			break
		if absf(float(stage._act.p) - marked) < 0.0001:
			var tip := stage._strike_tip(side, k)
			gap = _distance(stage.rigs[1 - side], tip, k, zone, covered)
			break
	stage.free()
	_check(is_finite(gap) and gap < 0.93, "Distante %.3f · %s" % [gap, label])
	if verbose:
		print("%.3f · %s" % [gap, label])
	var group := "guarda" if covered else zone
	worst[group] = maxf(float(worst.get(group, 0.0)), gap)
	samples += 1


func _initialize() -> void:
	verbose = "--detalhe" in OS.get_cmdline_user_args()
	if not _catalog():
		quit(1)
		return
	for div: String in ["M77", "F57"]:
		var w := GameWorld.new()
		w.rng.seed = 11
		var a := FighterGenerator.make(w, div, 74, 28, false, "BRA")
		var b := FighterGenerator.make(w, div, 74, 28, false, "USA")
		a.base = "boxe"
		b.base = "muay_thai"
		a.southpaw = div == "F57"
		b.southpaw = not a.southpaw
		for different in [false, true]:
			if different:
				# Cobrir as duas direções e o chute alto no limite do alcance.
				a.height_cm = 173 if div == "M77" else 155
				b.height_cm = a.height_cm + 19
				a.reach_cm = a.height_cm - 3
				b.reach_cm = b.height_cm + 12
			for k: String in TECHNIQUES:
				for side in 2:
					var hz := 60 if (side == 0) == (div == "M77") else 30
					_case(w, a, b, k, side, hz, false)
				_case(w, a, b, k, 1 if div == "M77" else 0, 60, true)
	_check(samples == TECHNIQUES.size() * 12, "Contatos incompletos")
	print("Técnicas %d · contatos %d · maior distância %s · falhas %d" % [TECHNIQUES.size(), samples, str(worst), errors])
	quit(1 if errors else 0)
