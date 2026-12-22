extends SceneTree
## godot --headless --path . --script res://tools/strike_motion_probe.gd [-- --detalhe --space]
## Os golpes da 2.2 e da 3.2 precisam chegar ao alvo no quadro marcado, tanto na guarda
## convencional quanto na canhota. Não compara uma foto a uma pose ideal.

const TECHNIQUES := [
	"jab_corpo_passo", "direto_desvio", "gancho_gazela", "uppercut_circular", "overhand_curto",
	"chute_panturrilha_interno", "chute_baixo_resposta", "chute_frontal_salto", "chute_alto_chicote",
	"chute_medio_saida", "joelhada_puxada", "cotovelada_corpo",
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
var use_space := false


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
		var end: Vector2 = j[lead + "l_an"] if k.begins_with("chute_panturrilha") else j.hip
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
	var distance := 1 if FightEngine.POOL[1].has(k) else (2 if FightEngine.POOL[2].has(k) else 0)
	var beat := {"r": 1, "t": 12.3, "type": "golpe", "side": side, "pos": "solto", "g": "", "top": -1, "cage": false,
		"dist": distance, "k": k, "z": zone, "hit": not covered, "dmg": 0.0 if covered else 0.75}
	if use_space:
		# Um quarto de octógono entre a postura inicial e a posição
		# indicada pelo motor não deve tirar o pé de apoio da linha.
		beat.merge({"mover":side, "move":"cortar", "space":0.25, "lane":-0.45,
			"angle":0.2, "stamina":[0.6,0.8]})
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


## Na grade a mão de controle continua presa, mas a luva que sai
## precisa ser a dona da IK no contato. Uma rajada inteira no chão
## compartilha o mesmo tempo oficial e não deve repetir o mesmo braço.
func _inside(side: int, hz: int) -> void:
	var world := GameWorld.new()
	world.rng.seed = 721
	var a := FighterGenerator.make(world, "M77", 72)
	var b := FighterGenerator.make(world, "M77", 72)
	var stage := FightStage2D.new()
	stage.setup(world, a, b)
	stage.intro = false
	stage.archive_clip = true
	var beat := {"r":1, "t":14.0, "type":"clinch", "side":side, "pos":"clinch", "top":-1, "g":"",
		"control":side, "grip":"cintura", "tie":0.79, "cage":true, "dist":2}
	var dt := 1.0 / hz
	var punch := beat.merged({"type":"golpe", "k":"soco_curto", "hit":true, "dmg":0.44, "z":"head"}, true)
	stage.add_beat(beat)
	stage.add_beat(punch)
	var reached := false
	for tick in hz * 4:
		stage._process(dt)
		if stage.idle():
			break
		if not reached and stage._act.type == "golpe" and stage._act.hit:
			reached = true
			var r: Rig2D = stage.rigs[side]
			var key := "%d:%sa" % [side, r.rear()]
			_check(stage._ikw.get(key, {}).get("strike", false), "A pegada cancelou o soco curto")
			var other := "%d:%sa" % [side, r.lead()]
			_check(float(stage._ikw.get(other, {}).get("w", 0.0)) > 0.4, "Soltou a segunda mão")
	_check(reached and stage.idle(), "Clinch sem contato")
	var ground := {"r":1, "t":25.0, "type":"gnp", "pos":"chao", "g":"guarda", "top":side,
		"side":side, "dist":2, "cage":false, "gk":"soco", "hit":true, "z":"head", "dmg":0.55, "posture":0.73}
	var hands := []
	for kind: String in ["soco", "martelo", "cotovelada"]:
		var next := ground.merged({"gk":kind}, true)
		stage.add_beat(next)
		var hand := ""
		for tick in hz * 2:
			stage._process(dt)
			if stage.idle():
				break
			if hand == "":
				hand = stage._act.arm
			_check(hand == stage._act.arm, "Trocou a mão durante o movimento")
			if is_equal_approx(float(stage._act.p), 0.42):
				hands.append(hand)
		_check(not next.has("arm"), "O quadro alterou o lance salvo")
	_check(hands.size() == 3 and hands[0] != hands[1] and hands[2] == hands[0], "Rajada com braço repetido")
	stage.free()


func _choices() -> void:
	var world := GameWorld.new()
	world.rng.seed = 9031
	var a := FighterGenerator.make(world, "M70", 74)
	var b := FighterGenerator.make(world, "M70", 74)
	a.attrs.chutes = 90.0
	a.attrs.maos = 60.0
	var engine := FightEngine.new()
	engine.setup(a, b, 3, false, world.rng, {"rules":{"elbows":false}})
	engine.begin_round()
	engine.cage = false
	engine.movement = "circular"
	engine.s[0].st = 1.0
	_check(engine._window(0, "chute_baixo_resposta", false) == 0, "Resposta saiu sem ataque")
	_check(engine._window(0, "chute_baixo_resposta", true) > 0, "Perdeu janela de resposta")
	engine.s[0].sting = 0.6
	_check(engine._window(0, "chute_baixo_resposta", true) == 0, "Respondeu sem base")
	engine.s[0].sting = 0.0
	for move: String in ["gancho_gazela", "chute_frontal_salto"]:
		engine.s[0].st = 1.0
		_check(engine._window(0, move, false) > 0.0, "Sem salto em espaço livre")
		engine.s[0].st = 0.24
		_check(engine._window(0, move, false) == 0.0, "Salto sem fôlego")
	var table := engine._strike_table(0, 2, 0)
	var elbow: int = table[0].find("cotovelada_corpo")
	_check(elbow >= 0 and table[1][elbow] == 0.0, "Cotovelada entrou com a regra desligada")
	var state := world.rng.state
	engine._impact(0, "chute_frontal_salto", "body", 0.8, 0.9)
	var shift := engine._contact.z
	engine._impact(0, "cotovelada_corpo", "body", 0.8, 0.9)
	_check(engine._contact.z < shift and state == world.rng.state, "Deslocamento ou sorteio do impacto")


func _initialize() -> void:
	verbose = "--detalhe" in OS.get_cmdline_user_args()
	use_space = "--space" in OS.get_cmdline_user_args()
	if not _catalog():
		quit(1)
		return
	_inside(0, 30)
	_inside(1, 60)
	_choices()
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
