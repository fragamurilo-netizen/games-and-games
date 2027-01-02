extends SceneTree
## godot --headless --script res://tools/esquiva_boxe_probe.gd
## A cabeça solta da luta de boxe jogada: o soco acha o rosto ou o vazio pelo lugar onde a cabeça está quando a luva chega.
## Confere a física da cabeça, cada linha de soco, o tempo certo, o fôlego, os comandos e o que vai para a tela.
const Heads := preload("res://scripts/systems/boxing_slip.gd")
const Console := preload("res://scripts/ui/components/play_pad.gd")
const Panel2 := preload("res://scripts/ui/components/fight_pad.gd")
const DT := 1.0 / 30.0
const PAIRS := 60
var _errors := 0
var _checks := 0
var _cast: Array[Fighter] = []


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(label)


func _initialize() -> void:
	_run.call_deferred()


func _boxer(w: GameWorld, id: int) -> Fighter:
	var f := FighterGenerator.make(w, "M70", 74.0, 26, false, "BRA", "boxe")
	f.id = id
	f.base = "boxe"
	f.base2 = ""
	f.look.bx_style = "equilibrado"
	for key in ["maos", "defesa", "movimentacao", "velocidade", "cardio", "qi", "queixo", "potencia"]:
		f.attrs[key] = 74.0
	return f


func _ring(number: int, side: int, apart := 1.0) -> FightEngine:
	if _cast.is_empty():
		var w := GameWorld.new()
		w.rng.seed = 41
		_cast = [_boxer(w, 9001), _boxer(w, 9002)]
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(_cast[0], _cast[1], 4, false, rng, {"narrate": true, "rules": {"boxing": true, "cage": false, "elbows": false, "round_s": 180.0}})
	e.play_rules = true
	e.begin_round()
	e.set_control(side)
	e._pilot.distance = apart
	e.dist = roundi(apart)
	e._pilot._decide[1 - side] = 30.0
	return e


func _still(e: FightEngine, seconds: float, apart: float) -> void:
	for n in roundi(seconds / DT):
		_tick(e, apart)


## Um passo com a dupla parada na distância pedida: só a hora da cabeça muda de uma luta para a outra.
func _tick(e: FightEngine, apart: float) -> void:
	e._pilot._decide[1 - e.control_side] = 30.0
	e._pilot.distance = apart
	e.dist = roundi(apart)
	e.direct_step(DT, Vector2.ZERO)


# --- A cabeça -----------------------------------------------------------------------------

## Do meio ao lado leva perto de um quarto de segundo, sem salto, e ela para onde o polegar mandou.
func _travel() -> void:
	for stick: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]:
		var h := Heads.Head.new()
		h.led = true
		h.held = Heads.reach(stick)
		var arrived := 0.0
		var hop := 0.0
		var was := h.speed
		for n in 30:
			h.flow(n * DT, DT)
			hop = maxf(hop, (h.speed - was).length() / DT)
			was = h.speed
			if arrived == 0.0 and h.at.distance_to(h.held) < 0.03:
				arrived = (n + 1) * DT
		_expect(arrived >= 0.15 and arrived <= 0.34, "Chega em %.2f s para %s" % [arrived, stick])
		_expect(h.at.distance_to(h.held) < 0.03 and h.speed.length() < 0.15, "Para onde o polegar mandou: %s" % h.at)
		_expect(hop < 45.0, "Sem salto de velocidade: %.0f m/s²" % hop)
	# Ordens cruzadas, com o corpo obedecendo cada vez menos, nunca passam do alcance do tronco.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var h := Heads.Head.new()
	h.led = true
	var far := Vector3.ZERO
	for n in 1800:
		if n % 7 == 0:
			h.held = Heads.reach(Vector2.from_angle(rng.randf() * TAU))
			h.pace = rng.randf_range(0.25, 1.1)
		h.flow(n * DT, DT)
		far = far.max(h.at.abs())
	_expect(far.x <= 0.27 and far.y <= 0.29 and far.z <= 0.39, "Fica no alcance do corpo: %s" % far)


## Balanço no mesmo compasso se lê. Quem muda a hora e o lado, não.
func _metronome() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for steady: bool in [true, false]:
		var h := Heads.Head.new()
		h.led = true
		var side := 1.0
		var left := 0.42
		for n in 90:
			left -= DT
			if left <= 0.0:
				side = -side if steady else [1.0, -1.0, 0.0][rng.randi_range(0, 2)]
				left = 0.42 if steady else rng.randf_range(0.2, 0.9)
			h.held = Heads.reach(Vector2(0.0, side))
			h.flow(n * DT, DT)
			h.remember()
		var lap := h.beat()
		if steady:
			_expect(lap.y > 0.5 and absf(lap.x * DT - 0.84) < 0.10, "Metrônomo lido: volta de %.2f s, %.2f" % [lap.x * DT, lap.y])
		else:
			_expect(lap.y < 0.45, "Sem compasso não há leitura: %.2f" % lap.y)


## Cada linha de soco pede uma saída, e a saída errada é pior que ficar parado.
func _lines() -> void:
	for side in 2:
		var e := _ring(300 + side, 1 - side)
		var heads: Heads = e._pilot._heads
		var right := Vector3(0.0, -Heads.SIDE, Heads.DIP)
		var low := Vector3(0.10, 0.0, Heads.DUCK)
		var back := Vector3(-Heads.BACK, 0.0, 0.0)
		# `side` bate com o gancho da mão esquerda quando a base é ortodoxa; a cabeça que vai com ele escapa da força.
		var hand := 1.0 if Heads.left_hand(e, side, "gancho") else -1.0
		var rows := [["jab", right, "slip"], ["direto", right, "slip"], ["direto", -right, "slip"], ["jab", low, "roll"], ["gancho", low, "roll"], ["gancho_tras", low, "roll"],
			["gancho", Vector3(0.0, -hand * Heads.SIDE, Heads.DIP), ""], ["uppercut", right, "slip"], ["uppercut", back, "lean"], ["uppercut", low, ""], ["direto", Vector3.ZERO, ""], ["gancho", Vector3.ZERO, ""]]
		for row: Array in rows:
			var h := Heads.Head.new()
			h.at = row[1]
			var met := heads.judge(e, side, row[0], "head", row[1], h)
			_expect(met.def == row[2], "%s contra a cabeça em %s: '%s' em vez de '%s'" % [row[0], row[1], met.def, row[2]])
			if row[0] == "uppercut" and row[1] == low:
				_expect(met.force > 1.1 and met.odds > 0.1 and met.why == "uppercut", "Baixar em cima do uppercut é pior")
			if row[0] == "gancho" and row[1].y != 0.0:
				_expect(met.force > 1.08 and met.why == "gancho", "Ir ao encontro do gancho é pior")
		# Parada fora do eixo, a luva já vai para lá: não sobra diferença entre a mira e o rosto.
		var held := Heads.Head.new()
		held.at = right
		_expect(heads.judge(e, side, "direto", "head", Vector3.ZERO, held).def == "", "Cabeça parada de lado é achada")


# --- O soco do rival ----------------------------------------------------------------------

## O rival solta o mesmo soco. Só muda a hora em que a cabeça sai: nunca, cedo demais, na hora e tarde.
func _timing(kind: String, stick: Vector2, apart: float) -> Dictionary:
	var out := {}
	for when: String in ["nunca", "cedo", "na hora", "tarde"]:
		var hits := 0
		var slips := 0
		for n in PAIRS:
			var side := n % 2
			var e := _ring(4000 + n, side, apart)
			var way := Vector2(stick.x, stick.y * (1.0 if e._stance(1 - side) == 0 else -1.0))
			if when == "cedo":
				e.direct_lean(way)
				_still(e, 0.9, apart)
			var p := e._pilot
			p._preparing = kind
			p._winds = 0.16 + FightEngine.Pilot.Striking.voyage(e, 1 - side, kind)
			p._travel = FightEngine.Pilot.Striking.voyage(e, 1 - side, kind)
			var left: float = p._winds
			for k in 24:
				if when == "na hora" and left < 0.25 or when == "tarde" and left < 0.10:
					e.direct_lean(way)
				_tick(e, apart)
				left -= DT
				if int(e.s[1 - side].total.sig_att) > 0:
					break
			hits += int(e.s[1 - side].total.sig_land)
			slips += int(e._last_defense in ["slip", "roll", "lean"] and int(e.s[1 - side].total.sig_land) == 0)
		out[when] = [hits, slips]
	print("%s · %d socos do rival · entraram: parado %d, cedo %d, na hora %d, tarde %d · no vazio %s" % [kind, PAIRS, out["nunca"][0], out["cedo"][0], out["na hora"][0], out["tarde"][0],
		[out["nunca"][1], out["cedo"][1], out["na hora"][1], out["tarde"][1]]])
	return out


func _reads() -> void:
	for row: Array in [["direto", Vector2(0, 1), 1.0], ["gancho", Vector2(1, 0), 1.4], ["uppercut", Vector2(-1, 0), 1.6]]:
		var t := _timing(row[0], row[1], row[2])
		_expect(t["nunca"][1] == 0, "Parado ninguém esquiva: %s" % row[0])
		_expect(t["na hora"][1] >= PAIRS * 0.55, "Na hora a maioria passa no vazio: %s %d" % [row[0], t["na hora"][1]])
		_expect(t["na hora"][0] * 2 < t["nunca"][0], "Na hora entram menos da metade: %s" % row[0])
		_expect(t["cedo"][1] <= PAIRS * 0.25, "Cedo demais o rival corrige: %s %d" % [row[0], t["cedo"][1]])
		_expect(t["cedo"][0] >= t["nunca"][0] * 0.75, "Cabeça parada fora da guarda não protege: %s" % row[0])
		_expect(t["tarde"][1] <= PAIRS * 0.25, "Tarde não dá tempo: %s %d" % [row[0], t["tarde"][1]])


## O soco que não acha nada tomba quem bateu e abre a resposta de quem saiu.
func _reply() -> void:
	var open := 0
	var tipped := 0
	var found := 0
	for n in PAIRS:
		var side := n % 2
		var e := _ring(5200 + n, side)
		var p := e._pilot
		p._preparing = "direto"
		p._travel = FightEngine.Pilot.Striking.voyage(e, 1 - side, "direto")
		p._winds = 0.16 + p._travel
		var left: float = p._winds
		var way := Vector2(0, 1.0 if e._stance(1 - side) == 0 else -1.0)
		for k in 24:
			if left < 0.25:
				e.direct_lean(way)
			_tick(e, 1.0)
			left -= DT
			if int(e.s[1 - side].total.sig_att) > 0:
				break
		if e._last_defense != "slip":
			continue
		found += 1
		open += int(e.direct_opening("gancho") > 0.0)
		var most := 0.0
		for k in 6:
			most = maxf(most, p._heads.over[1 - side])
			_tick(e, 1.0)
		tipped += int(most > 0.3)
		# Quem saiu para a direita carregou a direita.
		var rear := "direto" if e._stance(side) == 0 else "gancho"
		_expect(p._heads.power(e, side, rear) > p._heads.power(e, side, "gancho" if rear == "direto" else "direto"), "A mão do lado da saída leva o quadril")
	_expect(found > PAIRS / 2 and open > found * 0.9 and tipped > found * 0.9, "Saída abre resposta: %d, aberta %d, tombado %d" % [found, open, tipped])


## O rival erra e acerta com a mesma física, aprende a sequência que a pessoa repete e cai na finta.
func _rival_reads() -> void:
	var e := _ring(610, 0)
	var heads: Heads = e._pilot._heads
	heads._learn(e, 1, Heads.Line.JAB)
	var before: Array = heads._guess(e, 1)
	for n in 6:
		heads._clock += 2.0
		heads._learn(e, 1, Heads.Line.JAB)
		heads._clock += 0.3
		heads._learn(e, 1, Heads.Line.UPPER)
	heads._clock += 2.0
	heads._learn(e, 1, Heads.Line.JAB)
	var after: Array = heads._guess(e, 1)
	_expect(after[0] == Heads.Line.UPPER and after[1] > before[1] and after[1] > 0.3, "Aprende a sequência: %s → %s" % [before, after])
	heads.sell(e, 1)
	heads.heads[1].led = false
	_expect(not heads.heads[1].way.is_empty() and heads._sold[1] > heads._clock, "A finta tira a cabeça dele do lugar")


# --- Fôlego, pés e comando ----------------------------------------------------------------

func _breath() -> void:
	var gone := []
	for moving: bool in [false, true]:
		var e := _ring(640, 0, -1.6)
		for n in 1800:
			if moving:
				e.direct_lean(Vector2(0.0, 1.0 if fmod(n * DT, 0.9) < 0.45 else -1.0))
			e._pilot._decide[1] = 30.0
			e._pilot.distance = -1.6
			e.direct_step(DT, Vector2.ZERO)
		gone.append(1.0 - float(e.s[0].st))
	var cost: float = gone[1] - gone[0]
	_expect(cost > 0.015 and cost < 0.09, "Um minuto balançando sem parar cobra fôlego: %.3f" % cost)
	print("balançar sem parar por um minuto · fôlego %.3f" % cost)


func _console(e: FightEngine) -> Console:
	var pad := Console.new()
	root.add_child(pad)
	pad.set_process(false)
	pad.setup(e, true)
	pad.sync(e, "2:59", true, false, 0.0)
	return pad


func _play(e: FightEngine, pad: Control, seconds: float, each := Callable()) -> void:
	for n in roundi(seconds / DT):
		if each.is_valid():
			each.call(n)
		if pad.has_method(&"_read"):
			pad._read(DT)
		e._pilot._decide[1 - e.control_side] = 30.0
		e.direct_lean(pad.lean())
		e.direct_step(DT, pad.direction(), pad.take_action())


func _commands() -> void:
	for side in 2:
		# L2 e o analógico: a cabeça vai para onde o polegar aponta na tela, com os pés plantados.
		var mirror := 1.0 if side == 0 else -1.0
		for way: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(-mirror, 0), Vector2(mirror, 0)]:
			var e := _ring(700, side)
			var pad := _console(e)
			pad._down = {"l2": true}
			_play(e, pad, 0.1)
			pad._sticks[0] = way
			var from: Vector2 = e._pilot._step.athlete[side]
			_play(e, pad, 0.6)
			var at: Vector3 = e.direct_state().heads[side]
			var on := Vector2(way.x * mirror, way.y * mirror)
			_expect((on.x == 0.0 or signf(at.x) == signf(on.x)) and (on.y == 0.0 or signf(at.y) == -signf(on.y)) and at.length() > 0.18, "Canto %d, %s: cabeça em %s" % [side, way, at])
			_expect(pad.direction() == Vector2.ZERO and e._pilot._step.athlete[side].distance_to(from) < 0.06, "Pés plantados: %.2f" % e._pilot._step.athlete[side].distance_to(from))
			_expect(e.direct_guard == "esquiva", "Fora do eixo as mãos desceram com o tronco")
			pad._sticks[0] = Vector2.ZERO
			_play(e, pad, 0.5)
			_expect((e.direct_state().heads[side] as Vector3).length() < 0.03 and e.direct_guard == "", "Soltar devolve a guarda")
			pad.free()
		# O alvo depende de onde a cabeça está: no meio e embaixo, costela; fora da linha, rosto.
		var e := _ring(701, side)
		var pad := _console(e)
		pad._down = {"l2": true}
		for row: Array in [[Vector2.ZERO, "body"], [Vector2(mirror, 0), "body"], [Vector2(0, 1), "head"], [Vector2(0, -1), "head"], [Vector2(-mirror, 0), "head"]]:
			pad._sticks[0] = row[0]
			pad._hand_time = 0.0
			pad._flick(Vector2.UP.rotated(0.5))
			var kind: String = pad.take_action()
			_expect(e.STRIKES[FightEngine.Pilot.Striking.family(kind)].zone == row[1], "Cabeça em %s: %s" % [row[0], kind])
		pad._sticks[0] = Vector2(-mirror, 0)
		_expect(FightEngine.Pilot.Footwork.rising(pad._limb("leste")), "Puxado para trás, a curva sobe: " + pad._limb("leste"))
		pad.free()
		# R1 e um empurrão: sai, fica um instante e volta sozinha, com a guarda no alto.
		e = _ring(702, side)
		pad = _console(e)
		pad._down = {"r1": true}
		var most := [0.0]
		_play(e, pad, 0.9, func(n: int) -> void:
			pad._sticks[0] = Vector2(0, 1) if n < 3 else Vector2.ZERO
			most[0] = maxf(most[0], absf((e.direct_state().heads[side] as Vector3).y)))
		_expect(most[0] > 0.15 and (e.direct_state().heads[side] as Vector3).length() < 0.04, "Saída curta vai e volta: %.2f" % most[0])
		# Girar antes de soltar prende a cabeça ao polegar.
		_play(e, pad, 0.8, func(n: int) -> void: pad._sticks[0] = Vector2.DOWN.rotated(minf(n, 9) * 0.17))
		_expect(pad.lean() != Vector2.ZERO and (e.direct_state().heads[side] as Vector3).length() > 0.15, "Girar com a guarda leva a cabeça junto")
		pad.free()
		# No vidro o polegar direito segura a guarda e o esquerdo leva a cabeça.
		e = _ring(703, side)
		pad = _console(e)
		pad._device = pad.Device.TOUCH
		pad._down = {"r1": true}
		pad._sticks[0] = Vector2(0, -1)
		_play(e, pad, 0.5)
		_expect(absf((e.direct_state().heads[side] as Vector3).y) > 0.15, "Guarda e analógico movem a cabeça no toque")
		pad.free()
		# O botão do painel de ações é a mesma saída curta.
		e = _ring(704, side)
		var panel := Panel2.new()
		root.add_child(panel)
		panel.set_process(false)
		panel.setup(e, true)
		panel._queued = "esquiva"
		most[0] = 0.0
		_play(e, panel, 0.3, func(_n: int) -> void: most[0] = maxf(most[0], (e.direct_state().heads[side] as Vector3).length()))
		_expect(most[0] > 0.12, "Botão do painel tira a cabeça: %.2f" % most[0])
		panel.free()


## O que o desenho e a reprise recebem em cada soco, em tipos simples.
func _screen() -> void:
	var mine := 0
	var his := 0
	for n in 6:
		var e := _ring(880 + n, n % 2)
		e._pilot._decide[1 - n % 2] = 0.1
		for k in 900:
			if k % 20 == 0:
				e.direct_step(DT, Vector2(0.4, 0.0), ["jab", "direto", "gancho"][k / 20 % 3])
			else:
				e.direct_step(DT, Vector2(0.3 if e.direct_range < 0.6 else 0.0, 0.0))
			if e.boxe.counting() or not e.round_live:
				break
		for b: Dictionary in e.beats:
			if b.type != "golpe" or b.pos != "solto":
				continue
			_expect(b.has("duck") and (b.duck as Array).size() == 3 and b.duck[0] is float and b.gap is float, "Lugar da cabeça no lance")
			if int(b.side) == n % 2:
				mine += 1
				_expect(float(b.due) > 0.14 and float(b.due) < 0.50, "Segundos até a luva chegar: %s" % b.due)
			else:
				his += 1
				_expect(not b.has("due"), "O soco do rival já chegou")
			_expect(b.hit or b.get("def", "") in ["slip", "roll", "lean", "back", "block", "parry", "cover"], "Defesa conhecida: %s" % b.get("def", ""))
	_expect(mine > 30 and his > 15, "Socos dos dois lados: %d e %d" % [mine, his])


## Fora do ringue nada muda: no MMA a esquiva continua sendo passo e pêndulo.
func _outside() -> void:
	var e := FightEngine.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	e.setup(_cast[0], _cast[1], 3, false, rng)
	e.play_rules = true
	e.begin_round()
	e.set_control(0)
	e._pilot.distance = 1.0
	var pad := _console(e)
	pad._down = {"l2": true}
	pad._sticks[0] = Vector2(0, 1)
	_expect(not e.ducking() and not e.direct_state().has("heads") and pad.lean() == Vector2.ZERO, "Cabeça solta só no ringue")
	pad.free()


func _run() -> void:
	AppSettings.pad_hints = false
	_travel()
	_metronome()
	_lines()
	_reads()
	_reply()
	_rival_reads()
	_breath()
	_commands()
	_screen()
	_outside()
	print("esquiva no boxe: %d verificações, %d falhas" % [_checks, _errors])
	quit(mini(_errors, 1))
