extends SceneTree
## godot --headless --path . --script res://tools/direct_school_test.gd
## Usa cada botão da página de escola contra a mesma dupla de teste.

var _red: Fighter
var _blue: Fighter
var _checks := 0
var _errors := 0
var _seen := {}


func _expect(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(description)


func _bout(elbows: bool) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = 801
	var e := FightEngine.new()
	e.setup(_red, _blue, 1, false, rng, {"rules": {"elbows": elbows}})
	e.begin_round()
	e.set_control(0)
	return e


func _check_school(id: String, elbows: bool) -> void:
	_red.base = id
	_red.sig = ""
	var e := _bout(elbows)
	var before := e.rng.state
	var school := e.direct_school_actions()
	var common := e.direct_actions() + e.direct_actions(true)
	_expect(not school.is_empty() and school.size() <= 8, "Página de " + id)
	_expect(e.rng.state == before and e.direct_school_actions() == school, "Abrir a página conserva o sorteio de " + id)
	if e.STRIKES.has(_red.sig) and _red.sig not in common and (elbows or _red.sig not in e.ELBOWS):
		_expect(school[0] == _red.sig, "Assinatura de " + id)
	for k: String in school:
		var tag := "%s / %s" % [id, k]
		var label := e.direct_school_label(k)
		_expect(label.length() <= 15 and not label.is_empty() and "_" not in label, "Nome curto " + tag)
		_expect(k not in common and school.count(k) == 1, "Ação única " + tag)
		_expect(elbows or k not in e.ELBOWS, "Respeita veto a cotoveladas " + tag)
		_seen[k] = true
		var probe := _bout(elbows)
		probe.direct_step(0.1, Vector2.ZERO, k)
		var found := false
		for beat: Dictionary in probe.beats:
			if beat.get("k", "") == k and beat.get("direct", false):
				found = true
				break
		_expect(found and probe.s[0].total.sig_att == 1 and probe.s[0].st < 1.0, "Contato e custo do motor " + tag)


func _contexts() -> void:
	_red.base = "boxe"
	_red.sig = "gancho"
	_blue.base = "sumo"
	_blue.base2 = ""
	_blue.gift = ""
	_blue.sig = "palmada"
	var e := _bout(true)
	var boxing := e.direct_school_actions()
	_expect("gancho_figado" in boxing and "palmada" not in boxing, "Repertório de boxe")
	e.direct_step(0.10, Vector2.ZERO, "palmada")
	_expect(e.s[0].total.sig_att == 0, "Rejeita golpe fora do repertório")
	e.set_control(1)
	_expect(e.direct_school_actions()[0] == "palmada" and e.direct_school_label("palmada").to_lower() == "tsuppari", "Mudança de canto carrega a escola do rival")
	e.direct_step(0.10, Vector2.ZERO, "palmada")
	_expect(e.s[1].total.sig_att == 1, "Golpe da escola no azul")
	e.set_control(0)
	_expect(e.direct_school_actions() == boxing, "Volta ao boxe")
	e._enter_clinch(1)
	_expect(e.direct_school_actions().is_empty(), "Esconde a página no clinch")
	e.set_control(-1)
	_expect(e.direct_school_actions().is_empty(), "Esconde a página na simulação")
	_red.base2 = "sumo"
	e = _bout(true)
	_expect("palmada" in e.direct_school_actions(), "A segunda arte contribui para a seleção")
	_red.base = "muay_thai"
	_red.base2 = ""
	_red.sig = "cotovelada_descendente"
	e = _bout(true)
	_expect(e.direct_school_actions()[0] == _red.sig, "Assinatura específica da escola")
	e._pilot.distance = 0.0
	e.direct_step(0.1, Vector2.ZERO, _red.sig)
	_expect(e.s[0].total.sig_att == 0 and not e.direct_feedback.is_empty(), "Cotovelo de longe pede aproximação")
	e = _bout(false)
	_expect(_red.sig not in e.direct_school_actions(), "Regulamento tem prioridade sobre assinatura")
	e.direct_step(0.1, Vector2.ZERO, _red.sig)
	_expect(e.s[0].total.sig_att == 0, "Golpe proibido não dispara ação alternativa")


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 77
	_red = FighterGenerator.make(w, "M77", 72.0)
	_blue = FighterGenerator.make(w, "M77", 72.0)
	_red.base2 = ""
	_red.gift = ""
	for id: String in Styles.bases():
		for elbows: bool in [true, false]:
			_check_school(id, elbows)
	_contexts()
	print("Escolas no controle direto · %d bases, %d golpes, %d verificações, %d falhas" % [Styles.bases().size(), _seen.size(), _checks, _errors])
	quit(int(_errors > 0))
