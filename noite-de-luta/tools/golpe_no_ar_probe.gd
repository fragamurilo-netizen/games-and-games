extends SceneTree
## godot --headless --script res://tools/golpe_no_ar_probe.gd
## O golpe do rival é decidido quando a luva chega. A defesa feita com a mão já no ar tem de contar,
## e o gesto na tela não pode saltar quando ela muda o lance. `-- --parte=motor` ou `palco` roda metade.
const RoundTV := preload("res://scripts/ui/fight2d/round_broadcast.gd")
const Striking := preload("res://scripts/systems/direct_striking.gd")
const DT := 1.0 / 60.0
const PAIRS := 96
var _a: Fighter
var _b: Fighter
var _world: GameWorld
var _errors := 0
var _checks := 0
## Golpes sem defesa nenhuma: quantos a previsão acertou.
var _still := Vector2i.ZERO


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(label)


func _initialize() -> void:
	_run.call_deferred()


func _fight(number: int, side: int, kind: String) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(_a, _b, 1, false, rng)
	e.begin_round()
	e.set_control(side)
	e.play_rules = true
	for p: Dictionary in e.plans:
		p.jogo = 0
		p.distancia = 1
		p.alvo = 0
		p.contra = 1
	e.dist = 1
	var p := e._pilot
	p.distance = 1.05
	p._preparing = kind
	p._travel = Striking.flight(kind)
	p._winds = p._travel + 0.07
	p._decide[1 - side] = 6.0
	return e


## Mesma semente, mesmo golpe. Só muda o instante em que a pessoa aperta a defesa, contado a partir
## da chegada da luva. Devolve quantos golpes entraram.
func _late(kind: String, answer: String, before: float) -> int:
	var landed := 0
	for n in PAIRS:
		var side := n % 2
		var e := _fight(7100 + n, side, kind)
		var told := {}
		var pressed := false
		for f in 90:
			var inc: Dictionary = e.direct_state().incoming
			if not inc.is_empty():
				told = {"hit": inc.b.hit, "def": inc.b.def, "left": inc.left}
			elif not told.is_empty():
				break
			var act := ""
			if not inc.is_empty() and float(inc.left) <= before and (not pressed or answer == "guarda"):
				act = answer
				pressed = true
			e.direct_step(DT, Vector2.ZERO, act)
		var card: Dictionary = e.s[1 - side].total
		_expect(card.sig_att == 1, "Um golpe só: " + kind)
		_expect(not told.is_empty(), "A tela soube do golpe antes: " + kind)
		_expect(e._cast.is_empty() and e._pilot._flight.is_empty(), "Nada sobra no ar")
		for b: Dictionary in e.beats:
			if b.type == "golpe" and b.side != side and not told.is_empty():
				_expect(b.has("flown"), "O lance diz de qual gesto veio")
				if not pressed:
					_still += Vector2i(int(b.hit == told.hit and b.get("def", "") == told.def), 1)
		landed += int(card.sig_land)
	return landed


func _defenses() -> void:
	for row: Array in [["direto", "guarda", 0.16], ["gancho", "guarda", 0.15], ["chute_alto", "guarda", 0.20], ["chute_baixo", "checar", 0.14],
			["direto", "esquiva", 0.16], ["chute_corpo", "guarda", 0.20]]:
		var open := _late(row[0], row[1], -1.0)
		var shut := _late(row[0], row[1], row[2])
		print("%-12s %-8s com a mão no ar, %.0f ms antes · entraram %d → %d de %d" % [row[0], row[1], row[2] * 1000.0, open, shut, PAIRS])
		_expect(shut < open, "%s ainda defende %s no ar" % [row[1], row[0]])
	# Os pés ainda andam no último passo, então um golpe no limite do alcance pode virar.
	print("Previsão do gesto sem defesa: %d de %d" % [_still.x, _still.y])
	_expect(_still.x >= 0.98 * _still.y, "O gesto na tela anuncia o que vai acontecer")


## Quem chega primeiro pega o outro no meio do gesto. Quem chega depois espera.
func _first() -> void:
	var clean := 0
	for n in PAIRS:
		var side := n % 2
		var e := _fight(9100 + n, side, "chute_alto")
		while e.direct_state().incoming.is_empty() or float(e.direct_state().incoming.left) > 0.22:
			e.direct_step(DT, Vector2.ZERO)
		var id := int(e.direct_state().incoming.id)
		_expect(e.direct_chain("chute_alto") == 0.0 and e._pilot._waits(e, "chute_alto"), "O chute não passa na frente do chute")
		e.direct_step(1.0 / 30.0, Vector2.ZERO, "jab")
		_expect(e.s[side].total.sig_att == 1, "O jab sai antes do chute alto")
		var now: Dictionary = e.direct_state().incoming
		_expect(now.is_empty() or int(now.id) != id, "O gesto interrompido não chega")
		if e._pilot._preparing.is_empty():
			clean += 1
			for f in 30:
				e.direct_step(DT, Vector2.ZERO)
			_expect(e.s[1 - side].total.sig_att == 0, "O golpe cortado não entra na conta")
		e = _fight(9100 + n, side, "jab")
		while e.direct_state().incoming.is_empty():
			e.direct_step(DT, Vector2.ZERO)
		e.direct_step(1.0 / 30.0, Vector2.ZERO, "chute_alto")
		_expect(e.s[side].total.sig_att == 0 and e.direct_buffered() == "chute_alto", "O chute espera o jab que já vinha")
	_expect(clean > 8, "O jab em cheio corta o chute")
	print("Jab contra chute alto no ar · cortou %d de %d" % [clean, PAIRS])


## A luta inteira pelo palco, com alguém apertando botões e mudando a guarda no meio dos golpes.
func _on_stage() -> void:
	var late: Array[float] = []
	# Maior passo da cabeça num golpe comum e logo depois de a defesa mudar o lance no caminho.
	var calm := 0.0
	var turned := 0.0
	var flights := 0
	var flips := 0
	for n in 3:
		_world.rng.seed = 300 + n
		var side := n % 2
		var e := FightEngine.new()
		e.setup(_a, _b, 1, false, _world.rng, {"narrate": true})
		for plan: Dictionary in e.plans:
			plan.jogo = 0
		var stage = RoundTV.new()
		stage.setup(_world, _a, _b)
		stage.size = Vector2(1280, 720)
		root.add_child(stage)
		await process_frame
		stage.set_process(false)
		stage.set_spatial_view(true)
		e.begin_round()
		e.set_control(side)
		e.play_rules = true
		stage.intro = false
		var input := RandomNumberGenerator.new()
		input.seed = n
		var press := 0.4
		var now := 0.0
		var fed := 0
		var born := {}
		var seen := 0
		var last := Vector3.INF
		var before := {}
		var fresh := 0
		for f in int(50.0 / DT):
			if not e.round_live:
				break
			var act := ""
			var inc: Dictionary = e.direct_state().get("incoming", {})
			if not inc.is_empty() and float(inc.left) < 0.16 and int(inc.id) % 3 > 0:
				act = ["", "guarda", "esquiva"][int(inc.id) % 3]
			elif now >= press and not stage.holding():
				act = ["jab", "direto", "gancho", "chute_baixo", "jab"][input.randi_range(0, 4)]
				press = now + input.randf_range(0.5, 1.3)
			if not stage.holding():
				e.direct_step(DT, Vector2(clampf(1.15 - e.direct_range, -1.0, 1.0), 0.0), act)
			while fed < e.beats.size():
				var b: Dictionary = e.beats[fed]
				fed += 1
				if b.type == "golpe" and b.has("flown"):
					born[int(b.flown)] = {"b": b, "t": now}
				stage.add_beat(b)
			stage.set_direct_state(e.direct_state())
			var old: Dictionary = stage._act
			stage._process(DT)
			now += DT
			var air: Dictionary = stage._act
			if air.has("flight"):
				if int(air.flight) != seen:
					seen = int(air.flight)
					flights += 1
					before = {}
					fresh = 0
				_expect(not air.hit, "A tela não resolve um golpe que o motor ainda não decidiu")
				var told := "%s%s" % [air.b.hit, air.b.def]
				fresh -= 1
				if before.get("told", told) != told:
					flips += 1
					fresh = 3
				before["told"] = told
			if air.get("type", "") == "golpe" and air.hit and air.b.has("flown") and born.has(int(air.b.flown)):
				late.append(now - DT - float(born[int(air.b.flown)].t))
				born.erase(int(air.b.flown))
			# O corpo de quem defende não salta quando a guarda sobe no meio do golpe.
			var body: Rig2D = stage.rigs[side]
			var marks := body.joints(0.0, 0.0, 1.0)
			var head: Vector2 = marks.head if marks.has("head") else Vector2.ZERO
			var here := Vector3(head.x, head.y, float(body.pose.get("orbit", 0.0)))
			if air.has("flight") and is_same(old, air) and last != Vector3.INF and stage.st.pos == "solto":
				var step := here.distance_to(last) / body.height_k
				if fresh > 0:
					turned = maxf(turned, step)
				else:
					calm = maxf(calm, step)
			last = here
		stage.queue_free()
		await process_frame
	late.sort()
	var middle: float = late[late.size() / 2] * 1000.0
	var tail: float = late[int(late.size() * 0.95)] * 1000.0
	print("Na tela · %d golpes do rival em voo · %d mudaram de resultado no caminho · decisão ao contato: mediana %.0f ms, p95 %.0f ms · maior passo da cabeça por quadro: %.3f U num golpe comum, %.3f U quando a defesa muda o lance" % [flights, flips, middle, tail, calm, turned])
	_expect(flights > 30 and flips > 5, "A luta jogada passou pelos golpes em voo")
	_expect(middle <= 34.0, "O contato aparece no quadro em que o motor decide")
	_expect(turned < calm + 0.06, "A cabeça não salta quando a defesa entra no meio do golpe")


func _run() -> void:
	AppSettings.reduce_motion = false
	_world = GameWorld.new()
	_world.rng.seed = 810
	_a = FighterGenerator.make(_world, "M70", 74.0, 26, false, "BRA", "boxe")
	_b = FighterGenerator.make(_world, "M70", 74.0, 26, false, "NLD", "dutch_kb")
	var part := ""
	for a in OS.get_cmdline_user_args():
		part = a.trim_prefix("--parte=")
	if part != "palco":
		_defenses()
		_first()
	if part != "motor":
		await _on_stage()
	print("Golpe no ar · %d verificações · %d falhas" % [_checks, _errors])
	quit(int(_errors > 0))
