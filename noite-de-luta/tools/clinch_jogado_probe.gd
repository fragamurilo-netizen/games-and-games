extends SceneTree
## godot --headless --script res://tools/clinch_jogado_probe.gd
## Mesma luta nos dois ensaios, mudando só a alavanca ou a hora de fechar a guarda.
const PAIRS := 80
const PlayPad := preload("res://scripts/ui/components/play_pad.gd")
const FightPanel := preload("res://scripts/ui/components/fight_pad.gd")
var _errors := 0
var _checks := 0
var _fighters: Array[Fighter] = []


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		if _errors <= 8:
			push_error(label)


func _state(number: int, owner: int, side: int) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(_fighters[0], _fighters[1], 1, false, rng, {"capture":true})
	e.begin_round()
	e.set_control(side)
	e.play_rules = true
	e.space = e._edge(owner, 0.92)
	e.cage = true
	# Começa já no clinch, sem um choque de cabeças na entrada.
	e.pos = "clinch"
	e._enter_clinch(owner)
	e._pilot._decide[1 - side] = 10.0
	return e


func _controls(side: int, owner: int) -> void:
	var e := _state(7000, owner, side)
	_check("nuca" in e.direct_actions(true) and "esgrima" in e.direct_actions(), "Painel completo")
	for gesture: String in ["cima", "menor"]:
		_check(PadMoves.grapple(e, gesture, false, true) == "nuca", "Puxada da nuca")
		_check(PadMoves.grapple(e, gesture, true, false) == "trip", "Calço")
	for gesture: String in ["baixo", "maior"]:
		_check(PadMoves.grapple(e, gesture, false, true) == "esgrima", "Entrar por dentro")
		_check(PadMoves.grapple(e, gesture, true, false) == "corpo", "Cinturada")
	for hand: int in [PadMoves.HAND_LEFT, PadMoves.HAND_RIGHT]:
		_check(PadMoves.button(e, hand, Vector2.ZERO, true, false, false) == "soco_curto", "Soco pela mão livre")
		_check(PadMoves.button(e, hand, Vector2.ZERO, false, true, false) == "gancho_costela", "Gancho por baixo")
	e._pilot._grapple.give(e, 1 - side, "nuca")
	_check(e._pilot._choose(e, 1 - side) == "joelhada_puxada", "Rival sabe usar a nuca")
	_check(e.direct_opening("esgrima") > 0.0 and e.direct_opening("corpo") > 0.0, "Esgrima e cintura respondem à pegada")
	e._pilot._grapple.give(e, side, "nuca")
	_check(e._pilot._grapple.choice(e, 1 - side, 0.01, 1.0) in ["esgrima", "corpo"], "Rival disputa a pegada")
	e.set_control(1 - side)
	_check(e._pilot._grapple.owner == -1, "Troca do controle limpa a vantagem")


## O quarto de volta começa em frente ao rival nos dois cantos. Conferir
## a primeira amostra impede uma queda acidental antes de completar o arco.
func _pad(side: int) -> void:
	var e := _state(2250, 1 - side, side)
	var p := PlayPad.new()
	p._e = e
	p._player = side
	var level := AppSettings.pad_level
	var hints := AppSettings.pad_hints
	AppSettings.pad_hints = true
	for pro in [false, true]:
		AppSettings.pad_level = "pro" if pro else "amador"
		for modifier: String in ["l2", "l1"]:
			p._press(modifier)
			for way: Vector2 in [Vector2.UP, Vector2.DOWN]:
				if pro:
					p._sticks[1] = Vector2.RIGHT if side == 0 else Vector2.LEFT
					p._read(0.06)
					_check(p.take_action().is_empty(), "Quarto de volta sem entrada involuntária")
				p._sticks[1] = way
				p._read(0.06)
				var expected := "nuca" if way.y < 0.0 else "esgrima"
				if modifier == "l1":
					expected = "trip" if way.y < 0.0 else "corpo"
				_check(p.take_action() == expected, "Gesto do clinch chega ao painel")
				p._sticks[1] = Vector2.ZERO
				p._read(0.06)
				_check(p.take_action().is_empty(), "Sem repetição ao soltar o analógico")
			p._release(modifier)
		e._pilot._grapple.give(e, side, "perna")
		p._read_links()
		_check(p._guide == ("l1,ld_gira" if pro else "l1,ld_cima"), "Controle indica o calço no tempo do joelho")
		e._pilot._grapple.give(e, side, "nuca")
		p._read_links()
		_check(p._guide == "l1,sul", "Controle indica a joelhada com puxada")
		p._press("l2")
		p._sticks[1] = Vector2.RIGHT if side == 0 else Vector2.LEFT
		p._read(0.06)
		p._sticks[1] = Vector2.ZERO
		p._read(0.06)
		_check(p.take_action() == "queda", "Toque seco mantém a queda")
		p._release("l2")
	p._device = PlayPad.Device.TOUCH
	e._pilot._grapple.give(e, side, "perna")
	p._read_links()
	_check(p._links.has("l1") and p._links.l1.action == "trip", "Toque indica o modificador do calço")
	p._press("l1")
	p._read_links()
	_check(p._links.has("ld_cima") and p._links.ld_cima.action == "trip", "Toque indica o caminho do calço")
	p._release("l1")
	e._pilot._grapple.give(e, 1 - side, "nuca")
	p._read_links()
	_check(p._links.has("l2") and p._links.l2.action == "esgrima", "Toque indica a saída da nuca")
	AppSettings.pad_level = level
	AppSettings.pad_hints = hints
	p.free()
	var panel := FightPanel.new()
	panel._engine = e
	panel._keys[KEY_Q] = true
	panel._keys[KEY_S] = true
	_check(panel.take_action() == "guarda_baixa", "Painel de ações fecha o tronco")
	panel._keys.erase(KEY_S)
	_check(panel.take_action() == "guarda", "Painel de ações volta à guarda")
	panel.free()


func _fatigue(side: int) -> void:
	var e := _state(1750, 1 - side, side)
	var g := e._pilot._grapple
	g.give(e, side, "esgrima")
	e.direct_step(0.50, Vector2.UP)
	var fresh := absf(g.turn(e, side))
	e.s[side].legs = 0.84
	e.s[side].st = 0.15
	e.direct_step(0.50, Vector2.UP)
	_check(absf(g.turn(e, side)) < 0.55 * fresh, "Perna atingida e cansaço reduzem o impulso")
	e.direct_step(1.04, Vector2.UP)
	_check(g.turn(e, side) == 0.0 and e.direct_opening("dominar") == 0.0, "O passo perde força com a pegada")
	g.give(e, side, "nuca")
	g.after_short(e, 1 - side, "gancho_costela", false)
	_check(g.ready(e, side, "nuca"), "Gancho defendido preserva a nuca")
	g.after_short(e, 1 - side, "gancho_costela", true)
	_check(not g.ready(e, side, "nuca"), "Gancho nas costelas solta a nuca")


func _collar(number: int, framed: bool) -> int:
	var side := number % 2
	var owner := (number / 2) % 2
	var e := _state(number, owner, side)
	var g := e._pilot._grapple
	if framed:
		g.give(e, 1 - side, "esgrima")
	var start := e.beats.size()
	e.direct_step(0.1, Vector2.ZERO, "nuca")
	var clip: Dictionary = e.beats[start]
	_check(e.tie_owner == owner and clip.control == owner and e.s[side].total.td == 0, "A nuca não pontua queda nem troca a grade")
	if not g.ready(e, side, "nuca"):
		_check(not clip.ok and e.direct_opening("joelhada_puxada") == 0.0, "Pegada negada")
		return 0
	_check(clip.ok and clip.plum and clip.plum_side == side and clip.grip == "nuca", "Mão na nuca chega ao palco")
	e._pilot._decide[1 - side] = 10.0
	e.direct_step(0.83, Vector2.ZERO)
	_check(e.direct_opening("joelhada_puxada") > 0.0 and g.short_accuracy(e, side, "joelhada_puxada") > 0.0, "Puxada prepara o joelho")
	e.direct_step(0.08, Vector2.ZERO, "joelhada_puxada")
	_check(e.s[side].total.sig_att == 1 and not g.ready(e, side, "nuca"), "A tentativa gasta a pegada")
	return 1


func _turn(number: int, angle: float, action: String, fps: int = 30, glued: bool = false) -> int:
	var side := number % 2
	var e := _state(number, 1 - side, side)
	var g := e._pilot._grapple
	g.give(e, side, "esgrima")
	var way := Vector2(0.0, angle)
	for tick in fps / 2:
		e.direct_step(1.0 / fps, way)
		if tick == fps / 10:
			# O braço que entrou por dentro também conta na disputa da grade.
			e._pilot._wall.pummeled(side, true)
	var force := g.turn(e, side)
	_check(signf(force) == angle, "Pé do giro corresponde ao direcional")
	var start := e.beats.size()
	if glued:
		e._pilot._wall.press = 1.0
		e._pilot._wall.slide = 0.0
	e.direct_step(0.05, way, action)
	var switched := e.tie_owner == side if action == "dominar" else e.pos == "solto" and not e.cage
	if not switched:
		return 0
	var clip: Dictionary = e.beats[start]
	if action == "dominar":
		_check(clip.get("inside", false) and clip.get("switch", false) and e._edge(side, e.space) > 0.83, "Inversão com o braço por dentro")
		if angle != 0.0:
			_check(signf(clip.get("tie_turn", 0.0)) == angle, "O giro chega à animação")
	elif angle != 0.0 and clip.get("exit", "") == "giro":
		_check(signf(e._edge(side, e.lane)) == angle, "Saída pelo lado escolhido")
	return 1


func _knee(number: int, timed: bool) -> int:
	var side := number % 2
	var e := _state(number, 1 - side, side)
	var p := e._pilot
	p._preparing = "joelhada_puxada"
	p._winds = 0.60
	e.direct_step(0.4, Vector2.ZERO, "" if timed else "guarda_baixa")
	e.direct_step(0.26, Vector2.ZERO, "guarda_baixa")
	_check(e.s[1 - side].total.sig_att == 1, "Joelhada anunciada sai")
	var caught := e.direct_opening("trip") > 0.0
	_check(caught == (timed and e._last_defense == "cover" and e._impact_kind == "block"), "Antebraço fecha no instante da joelhada")
	if not caught:
		return 0
	_check(e.direct_can_buffer("trip") and e.s[side].total.td_att == 0, "Calço é uma oportunidade")
	e.direct_step(0.46, Vector2.ZERO, "trip")
	_check(e.s[side].total.td_att == 1 and not p._grapple.ready(e, side, "perna"), "Calço exige comando e gasta a vantagem")
	return 1


func _boxing(number: int, strike: String) -> int:
	var side := number % 2
	var e := _state(number, 1 - side, side)
	var g := e._pilot._grapple
	g.give(e, side, "esgrima")
	var start := e.beats.size()
	e.direct_step(0.10, Vector2.ZERO, strike)
	var clip: Dictionary = e.beats[start]
	_check(clip.type == "golpe" and clip.get("inside", false), "Golpe curto pela mão livre")
	var follow := "gancho_costela" if strike == "soco_curto" else "uppercut_curto"
	_check((e.direct_opening(follow) > 0.0) == (clip.hit and e.pos == "clinch"), "Alternar o alvo só depois de acertar")
	if e.direct_opening(follow) == 0.0:
		return 0
	e._pilot._decide[1 - side] = 10.0
	e.direct_step(0.62, Vector2.ZERO)
	e.direct_step(0.1, Vector2.ZERO, follow)
	_check(e.s[side].total.sig_att == 2 and g.owner < 0, "Série curta usa a brecha uma única vez")
	return 1


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 157
	_fighters.append(FighterGenerator.make(w, "M77", 72.0, 28, false, "BRA", "muay_thai"))
	_fighters.append(FighterGenerator.make(w, "M77", 72.0, 28, false, "USA", "wrestling"))
	for side in 2:
		_pad(side)
		_fatigue(side)
		for owner in 2:
			_controls(side, owner)
	var collar := 0
	var frame := 0
	var catch := 0
	var held := 0
	var series := 0
	for i in PAIRS:
		collar += _collar(i + 410, false)
		frame += _collar(i + 410, true)
		catch += _knee(i + 882, true)
		held += _knee(i + 882, false)
		series += _boxing(i + 174, "soco_curto" if i % 4 < 2 else "gancho_costela")
	_check(collar > frame and frame > 0, "Braço por dentro pode negar a nuca")
	_check(catch > 0 and held == 0, "Só a reação no tempo abre o calço")
	_check(series > 0 and series < PAIRS, "Golpe curto pode acertar ou parar na guarda")
	print("Nuca livre / com resistência %d / %d · joelho preso no tempo / guarda mantida %d / %d · séries curtas %d" % [collar, frame, catch, held, series])
	for action: String in ["dominar", "soltar"]:
		var angled := 0
		var neutral := 0
		for i in PAIRS:
			var angle := -1.0 if i % 4 < 2 else 1.0
			var moved := _turn(i + 1200, angle, action)
			angled += moved
			neutral += _turn(i + 1200, 0.0, action)
			if i < 12:
				_check(moved == _turn(i + 1200, angle, action, 120), "Mesmo giro a 30 e 120 fps")
		var glued := 0
		for i in PAIRS:
			glued += _turn(i + 1200, -1.0 if i % 4 < 2 else 1.0, action, 30, true)
		# Na grade não há sorteio: o mesmo giro vale contra o peito solto e não vale contra o peito colado.
		_check(angled > neutral and glued == 0, "Apoiar o pé no giro melhora %s, e o peito colado segura (%d)" % [action, glued])
		print("%s em %d pares · giro %d, sem passo %d" % [action, PAIRS, angled, neutral])
	print("Clinch jogado · %d verificações, %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
