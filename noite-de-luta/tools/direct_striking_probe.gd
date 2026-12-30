extends SceneTree
## godot --headless --script res://tools/direct_striking_probe.gd
## Repete o mesmo ataque, mudando só o tempo da defesa ou o comando.
const Pad := preload("res://scripts/ui/components/fight_pad.gd")
const PAIRS := 96
var _a: Fighter
var _b: Fighter
var _errors := 0
var _checks := 0


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(label)


func _fight(number: int, side: int) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(_a, _b, 1, false, rng)
	e.begin_round()
	e.set_control(side)
	for p: Dictionary in e.plans:
		p.jogo = 0
		p.distancia = 1
		p.alvo = 0
		p.contra = 1
	return e


func _duels(kind: String, command: String, defense: String) -> void:
	var plain := 0
	var timed := 0
	var stops := 0
	var openings := 0
	for n in PAIRS:
		var side := n % 2
		for fresh: bool in [false, true]:
			var e := _fight(2800 + n, side)
			var p := e._pilot
			p._preparing = kind
			p._winds = 0.39 if kind == "chute_baixo" else 0.30
			var early := "guarda" if command == "guarda" else ""
			e.direct_step(0.20, Vector2.ZERO, "" if fresh else early)
			e.direct_step(0.24, Vector2.ZERO, command if fresh else early)
			var hits := int(e.s[1 - side].total.sig_land)
			_expect(e.s[1 - side].total.sig_att == 1, "Um ataque de " + kind)
			if fresh:
				timed += hits
				if e._last_defense == defense:
					stops += 1
					var reply := p._striking.answer(e, 1 - side, 0.10)
					var change := ["jab_passo", "direto", "uppercut"] if defense == "check" else ["gancho", "finta"]
					_expect(reply in change, "Rival muda a trajetória após " + defense)
					if e.direct_opening("direto") > 0.0:
						openings += 1
			else:
				plain += hits
	_expect(timed < plain and stops > 30 and openings > 30, "Janela útil de " + defense)
	print("%s · %d pares · golpes recebidos %d → %d · defesas %d · respostas %d" % [kind, PAIRS, plain, timed, stops, openings])


## Repete o mesmo um-dois. No segundo ensaio, só apaga a memória
## da combinação, mantendo o desgaste, o deslocamento e a sorte.
func _one_two(n: int, chain: bool) -> int:
	var e := _fight(6000 + n, 0)
	e._pilot._decide[1] = 4.0
	e._pilot.distance = 1.0
	e.dist = 1
	e.direct_step(0.72, Vector2.ZERO, "jab")
	if e.direct_chain("direto") <= 0.0:
		return -1
	var before := int(e.s[0].total.sig_land)
	if not chain:
		e._pilot._striking.break_series(0)
	e.direct_step(0.10, Vector2.ZERO, "direto")
	_expect(e.s[0].total.sig_att == 2, "Duas mãos sem ataque extra")
	return int(e.s[0].total.sig_land) - before


func _training() -> void:
	var paired := 0
	var hits := 0
	var baseline := 0
	for n in 256:
		var actual := _one_two(n, true)
		if actual < 0:
			continue
		var plain := _one_two(n, false)
		_expect(actual >= plain and plain >= 0, "Repetir a troca com a mesma defesa")
		paired += 1
		hits += actual
		baseline += plain
	_expect(paired > 60 and hits > baseline, "O contato prepara a reta da escola")
	print("Jab e direto · %d pares · diretos certos com e sem combinação %d / %d" % [paired, hits, baseline])
	for i in 2:
		var e := _fight(77, i)
		var memory := e._pilot._striking
		var chance := memory.adjust(e, i, "chute_baixo", "legs")
		for repeat in 3:
			memory.observe(e, i, "chute_baixo", false)
			memory.advance(0.92, false)
		_expect(memory.reads_low(e, 1 - i) > 0.0 and memory.adjust(e, i, "chute_baixo", "legs") < chance, "Rival começa a prever o chute")
		memory.advance(40.0, false)
		_expect(memory.reads_low(e, 1 - i) == 0.0, "O padrão se desfaz com o tempo")


func _reach() -> void:
	for n in PAIRS:
		var side := n % 2
		var e := _fight(1900 + n, side)
		e._pilot.distance = 0.0
		e.dist = 0
		e._pilot._act(e, side, "direto")
		_expect(e._last_defense == "back" and e.s[side].total.sig_land == 0, "Direto sem alcance")
		_expect(e.direct_chain("gancho") == 0.0, "Soco no vazio encerra a sequência")
		_expect(not e._pilot._striking.short_of_target(e, side, "direto_passo"), "Direto com passo alcança")


func _panel() -> void:
	var pad := Pad.new()
	root.add_child(pad)
	pad.set_anchors_preset(Control.PRESET_TOP_LEFT)
	pad.size = Vector2(640, 1080)
	var e := _fight(174, 0)
	e._pilot._decide[1] = 20.0
	pad.setup(e, false)
	var press := InputEventKey.new()
	press.keycode = KEY_G
	press.pressed = true
	_expect(pad.handle(press) and pad.take_action() == "checar", "Tecla G")
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_LEFT_SHOULDER
	button.pressed = true
	pad.handle(button)
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 0.96
	_expect(pad.handle(rt) and pad.take_action() == "checar", "LB + RT")
	_expect(pad.handle(rt) and pad.take_action().is_empty(), "Sem repetição do gatilho")
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.position = pad._cells.checar.get_center()
	touch.pressed = true
	_expect(pad.handle(touch) and pad.take_action() == "checar", "Botão Checar")
	e.direct_step(0.13, Vector2.ZERO, "checar")
	_expect(e.direct_state().check_left > 0.0 and e.direct_guard == "checar", "Canela erguida")
	e.direct_step(0.5, Vector2.ZERO)
	_expect(e.direct_guard == "" and e.direct_check_ready() > 0.0, "Pé no chão antes de poder repetir")
	e.direct_step(0.1, Vector2.ZERO, "checar")
	_expect(e.direct_guard == "", "Bloqueia segundo toque precoce")
	e.direct_step(0.65, Vector2.ZERO)
	_expect(e.direct_check_ready() <= 0.0, "Apoio restaurado")
	var combo := e._pilot._striking
	e._pilot.distance = 1.0
	e.dist = 1
	combo.connect_strike(e, 0, "jab", true, 0.0)
	pad.sync(e, "4:59", false, false, 0.0)
	_expect(e.direct_chain("direto") > 0.0 and pad._chains.has("direto"), "Um-dois da escola no painel")
	e._last_defense = "parry"
	combo.connect_strike(e, 0, "direto", false, 0.0)
	_expect(e.direct_chain("direto") == 0.0 and e.direct_chain("gancho") == 0.0, "Aparo interrompe a sequência")
	e._last_defense = "block"
	combo.connect_strike(e, 0, "jab", false, 0.0)
	_expect(e.direct_chain("direto") > 0.0, "Jab na luva abre o direto")
	e.direct_step(0.6, Vector2.ZERO)
	_expect(e.direct_chain("direto") == 0.0, "Fim da vantagem")
	e._enter_clinch(1)
	pad.sync(e, "4:58", false, false, 0.0)
	_expect(not pad._cells.has("checar") and pad._chains.is_empty(), "Clinch fecha opções de chute")
	pad.free()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 810
	_a = FighterGenerator.make(w, "M70", 72.0, 26, false, "BRA", "boxe")
	_b = FighterGenerator.make(w, "M70", 72.0, 26, false, "NLD", "dutch_kb")
	_duels("chute_baixo", "checar", "check")
	_duels("jab", "guarda", "parry")
	_training()
	_reach()
	_panel()
	print("Trocação direta · %d verificações, %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
