extends Node
## Joga com um controle de mentira e confere os comandos de futebol e de basquete: força do passe no tempo do botão, passe seco,
## em profundidade, finta no ombro, corpo protegendo, cavadinha, picado, drible na alavanca e a troca de botões com a posse.
## bash tools/run.sh comandos_test
const DEV := 0
var n := 0
var ruim := 0
var s: TeamSport


func _ready() -> void:
	Sport.draw_anim = false
	Cast.stub = true
	Save.dry = true
	Ctl.load_map({})
	seed(3)
	_monta("fut_m")
	var perto := _passe(JOY_BUTTON_A, 3)
	var longe := _passe(JOY_BUTTON_A, 36)
	_ve(perto.get("r") == s.all[2], "um toque passa para quem está perto")
	_ve(longe.get("r") == s.all[3], "botão segurado passa para quem está longe")
	var seco := _passe(JOY_BUTTON_A, 3, [JOY_BUTTON_RIGHT_SHOULDER])
	_ve(seco.get("r") == s.all[2] and float(seco.get("v", 0.0)) > float(perto.get("v", 99.0)) * 1.1, "RB com A é passe seco: %.1f contra %.1f m/s" % [seco.get("v", 0.0), perto.get("v", 0.0)])
	var antes := int(s.stats.get("profundidade", [0, 0])[0])
	_passe(JOY_BUTTON_Y, 3)
	_ve(int(s.stats.get("profundidade", [0, 0])[0]) == antes + 1, "Y passa em profundidade")
	var alto := _passe(JOY_BUTTON_X, 20)
	_ve(float(alto.get("vy", 0.0)) > 3.0, "X passa por cima")
	# finta no ombro, sozinha e junto com o chute
	_arruma()
	_aperta(JOY_BUTTON_LEFT_SHOULDER, true)
	_anda(4)
	_ve(not s.ctl.data.has("cut"), "LB espera soltar")
	_aperta(JOY_BUTTON_LEFT_SHOULDER, false)
	_anda(3)
	_ve(s.ctl.data.has("cut"), "LB solto finta")
	_arruma()
	_aperta(JOY_BUTTON_LEFT_SHOULDER, true)
	_aperta(JOY_BUTTON_B, true)
	_anda(6)
	_ve(s.charge > 0.0, "LB com B carrega o chute")
	_aperta(JOY_BUTTON_LEFT_SHOULDER, false)
	_anda(2)
	_ve(not s.ctl.data.has("cut") and s.charge > 0.0, "soltar LB no chute não finta")
	_aperta(JOY_BUTTON_B, false)
	_anda(2)
	# corpo protegendo a bola: mais devagar
	var solto := _corre(false)
	var preso := _corre(true)
	_ve(preso < solto * 0.8 and preso > 0.5, "LT protege andando: %.1f contra %.1f m/s" % [preso, solto])
	# perdeu a bola: os botões passam a ser os da defesa
	_arruma()
	_ve(s.comando() == "futebol", "com a bola valem os botões de ataque")
	s.own = s.all.filter(func(m: Mover) -> bool: return m.data["s"] == 1 and not m.data["gk"])[4]
	_ve(s.comando() == "futebol_def", "sem a bola valem os de defesa")
	s.own = null
	s.rcv = s.all[3]
	_ve(s.comando() == "futebol", "passe nosso no caminho ainda é ataque")
	_desmonta()

	_monta("basq_m")
	_arruma()
	_ve(Ctl.layout == "basquete", "basquete usa o perfil de basquete")
	var p1 := _passe(JOY_BUTTON_A, 3)
	var p2 := _passe(JOY_BUTTON_B, 3)
	_ve(not p1.is_empty() and not bool(p1.get("quica", false)), "A passa direto")
	_ve(not p2.is_empty() and bool(p2.get("quica", false)), "B faz o passe picado")
	_arruma()
	_alavanca(JOY_AXIS_RIGHT_X, 1.0)
	_anda(3)
	_alavanca(JOY_AXIS_RIGHT_X, 0.0)
	_ve(s.ctl.data.has("cut"), "alavanca direita dribla")
	_anda(2)
	_desmonta()
	Ctl.pad = false
	print("Comandos no controle: %d verificações, %d falhas" % [n, ruim])
	get_tree().quit(int(ruim > 0))


func _ve(ok: bool, o: String) -> void:
	n += 1
	if not ok:
		ruim += 1
		print("FALHA ", o)


func _monta(id: String) -> void:
	var ev := Roster.event(id)
	var hud := Hud.new()
	s = TeamSport.new() if id.begins_with("fut") else Basket.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 3), hud, 80)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	while s.st != "jogo" and s.t < 60.0:
		Ctl.poll()
		s.step(1.0 / 60.0)
	Ctl.bot_on = false
	Ctl.clear()


func _desmonta() -> void:
	s.hud.queue_free()
	s.queue_free()


## Portador nosso com um companheiro perto e outro longe na mesma direção, e os rivais fora do caminho.
func _arruma() -> void:
	for b: int in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_aperta(b, false)
	_alavanca(JOY_AXIS_TRIGGER_LEFT, 0.0)
	Ctl.pad = true
	Ctl.dev = DEV
	s.st = "jogo"
	s.pend = {}
	s.kick = {}
	s.fixo = 0.0
	s.shot = {}
	s.rcv = null
	s.imp = {}
	s.charge = -1.0
	var k := s.HL / 52.5
	var i := 0
	for m: Mover in s.all:
		m.release()
		m.y = 0.0
		m.v = Vector3.ZERO
		m.data.erase("cut")
		m.data["cool"] = 0.0
		m.data["wait"] = 0.0
		var z := s.dz(0)
		var nosso: bool = m.data["s"] == 0
		m.p = Vector3(s.HW * 0.9 * (1.0 if i % 2 == 0 else -1.0), 0, -z * s.HL * (0.55 if nosso else 0.8) + float(i) * 0.4)
		if m == s.all[1]:
			m.p = Vector3(0, 0, -z * 8.0 * k)
		elif m == s.all[2]:
			m.p = Vector3(0.4 * k, 0, z * (2.0 if s.kind == "futebol" else 8.0) * k)
		elif m == s.all[3]:
			m.p = Vector3(-3.0 * k, 0, z * 23.0 * k)
		m.yaw = 0.0 if z > 0.0 else PI
		i += 1
	var c: Mover = s.all[1]
	s.gain(c)
	s.own = c
	s.ctl = c
	s.bp = c.p + Vector3(0, float(s.C["R"]), s.dz(0) * 0.5)
	s.bv = Vector3.ZERO
	c.data["cool"] = 0.0
	Ctl.set_layout(s.comando())
	_anda(3)


## Aperta o botão por tantos quadros e devolve para quem saiu a bola e como.
func _passe(b: int, quadros: int, junto: Array = []) -> Dictionary:
	_arruma()
	var de: Mover = s.ctl
	for j: int in junto:
		_aperta(j, true)
	_anda(1)
	_aperta(b, true)
	_anda(quadros)
	_aperta(b, false)
	for i in 90:
		_anda(1)
		if s.own == null and s.rcv != null and s.bv.length() > 2.0:
			var out := {"r": s.rcv, "v": Vector2(s.bv.x, s.bv.z).length(), "vy": s.bv.y, "quica": false}
			for q in 24:
				_anda(1)
				if s.bp.y < 0.3 and s.kind != "futebol":
					out["quica"] = true
			for j: int in junto:
				_aperta(j, false)
			return out
		if s.own != de and s.own != null:
			break
	return {}


func _corre(gatilho: bool) -> float:
	_arruma()
	_alavanca(JOY_AXIS_LEFT_Y, -1.0)
	_alavanca(JOY_AXIS_TRIGGER_LEFT, 1.0 if gatilho else 0.0)
	_anda(80)
	var v: float = s.all[1].v.length()
	_alavanca(JOY_AXIS_LEFT_Y, 0.0)
	_alavanca(JOY_AXIS_TRIGGER_LEFT, 0.0)
	return v


func _anda(q: int) -> void:
	for i in q:
		Input.flush_buffered_events()
		Ctl.set_layout(s.comando())
		Ctl.poll(1.0 / 60.0)
		s.step(1.0 / 60.0)


func _aperta(b: int, on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = DEV
	e.button_index = b
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _alavanca(a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = DEV
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	Ctl.feed(e)
