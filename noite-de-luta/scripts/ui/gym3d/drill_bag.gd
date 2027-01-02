extends "res://scripts/ui/gym3d/drill_strike.gd"
## Saco de pancada com os botões da luta. O saco é um pêndulo de verdade: o golpe forte o joga longe e bater nele na
## volta estala. Emendar golpes diferentes sobe o embalo; parar derruba. O técnico pede combinações, cada sessão traz três
## desafios e nos últimos dez segundos alguém segura o saco para o jogador despejar tudo.
## Da mais simples à mais longa. Os nomes são golpes do treino; cada um sai do mesmo comando da luta.
const CALLS := [
	["jab", "direto"], ["jab", "jab", "direto"], ["jab", "direto", "gancho"], ["jab", "chute"], ["direto", "gancho", "direto"],
	["jab", "direto", "corpo"], ["jab", "direto", "chute"], ["jab", "upper", "gancho"], ["jab_corpo", "overhand"], ["direto", "corpo", "gancho"],
	["jab", "direto", "gancho", "chute_baixo"], ["jab", "direto", "corpo", "gancho"], ["gancho", "direto", "chute"], ["jab", "cotovelo", "joelho"],
	["jab", "jab", "direto", "gancho", "chute"], ["direto_corpo", "gancho", "direto", "chute"], ["jab", "direto", "upper", "gancho", "chute_alto"], ["corpo", "gancho", "direto", "chute_baixo"]]
## Com um golpe em treino, metade dos pedidos passa por ele.
const LESSONS := [["arma"], ["jab", "arma"], ["arma", "direto"], ["jab", "direto", "arma"], ["jab", "arma", "jab", "arma"], ["direto", "gancho", "arma"]]
## Pontos de uma sessão excelente de quem tem nível médio. Acerta a nota.
const REF := 22000.0

var bag: Node3D
var rush := false
var crisp := 0
var calls_done := 0
var combo_gap := 1.2
var helper: RefCounted
var _last_call := -1
var _tally := 0


func _setup() -> void:
	title = I18n.t("Saco de pancada")
	length = 42.0
	left = length
	bag = ctx.gym.bags[0]
	bag.held = 0.0
	bag.set_process(false)
	var c: Vector3 = bag.global_position
	var away := Vector2(hero.at.x - c.x, hero.at.y - c.z).normalized()
	hero.place(Vector2(c.x, c.z) + away * 0.84 * M, (-away).angle())
	_way = -away
	_arm()
	_look(true)


func _look(cut := false) -> void:
	var c := Vector2(bag.global_position.x, bag.global_position.z)
	for other: Node3D in ctx.gym.bags:
		other.visible = true
	_profile(c, [helper] if helper != null else [], cut)
	# O saco do lado não entra na frente da lente.
	var eye := Vector2(_eye.x, _eye.z)
	var line := c - eye
	for other: Node3D in ctx.gym.bags:
		if other != bag:
			var o := Vector2(other.global_position.x, other.global_position.z) - eye
			var deep := o.dot(line.normalized())
			other.visible = deep < 0.0 or deep > line.length() + 0.55 * M or absf(o.cross(line.normalized())) > deep * (0.34 if size.y > size.x else 0.72) + 0.3 * M


func _exit_tree() -> void:
	super._exit_tree()
	if is_instance_valid(bag):
		bag.held = 0.0
		bag.set_process(true)
		for other: Node3D in ctx.gym.bags:
			other.visible = true


func _bank() -> Array:
	return [
		{"k": "volta", "n": 14, "t": I18n.t("14 golpes na volta do saco")},
		{"k": "calls", "n": 5, "t": I18n.t("5 combinações do técnico")},
		{"k": "chain", "n": 42, "t": I18n.t("Embalo de 42 golpes")},
		{"k": "corpo", "n": 14, "t": I18n.t("14 golpes no corpo")},
		{"k": "chutes", "n": 10, "t": I18n.t("10 chutes")},
		{"k": "tipos", "n": 10, "t": I18n.t("10 golpes diferentes")},
		{"k": "bomba", "n": 8, "t": I18n.t("8 bombas na volta")},
	]


func _toll() -> float:
	return 0.016 if rush else 0.026


func _target(name: String) -> Vector3:
	var st: Dictionary = Moves.STRIKES[name]
	var flip := -1.0 if southpaw() else 1.0
	return bag.skin_at(hero.root.global_position, hero.head.y - 0.62 + float(st.y), -float(st.z) * 1.05 * flip)


func _run(delta: float) -> void:
	_strikes(delta)
	if chain > 0 and idle > pause and not rush:
		_drop(I18n.t("Parou"))
	if not rush and left <= 10.0:
		_last_ten()
	# O técnico pede a próxima.
	if not rush:
		if combo.is_empty():
			combo_gap -= delta
			if combo_gap <= 0.0:
				_next_call()
		else:
			combo_t -= delta
			if combo_t <= 0.0:
				combo = []
				combo_gap = 1.6
	hands.ask = String(combo[combo_i]) if not combo.is_empty() and combo_i < combo.size() and (calls_done < 3 or String(combo[combo_i]) == ARM) else ""
	_tick_view(delta)


func _tick_view(delta: float) -> void:
	super._tick_view(delta)
	bag.held = move_toward(bag.held, 1.0 if helper != null and not over else 0.0, delta * 2.4)
	bag.tick(delta)
	_breathe(delta, 0.10 * smoothstep(10.0, 7.0, left) if on else 0.0)


func stop() -> void:
	super.stop()
	if helper != null:
		helper.perform("fala", {})


func _next_call() -> void:
	if not study.is_empty() and _last_call != -2:
		_last_call = -2
		var list: Array = LESSONS[rng.randi() % clampi(2 + int((length - left) / length * 7.0), 2, LESSONS.size())]
		_order(list, 4.2 + 0.7 * list.size())
		return
	var span := clampi(4 + int((length - left) / length * 9.0) + roundi(3.0 * skill_k()), 4, CALLS.size())
	var pick := rng.randi() % span
	if pick == _last_call:
		pick = (pick + 1) % span
	_last_call = pick
	_order(CALLS[pick], 3.6 + 0.55 * (CALLS[pick] as Array).size())


## O golpe chegou: o que o saco está fazendo agora decide se estala, empurra ou passa no vazio.
func _contact(move: String) -> void:
	var st: Dictionary = Moves.STRIKES[move]
	var kick := int(st.hand) < 0
	var drive: Vector2 = bag.drive(_way)
	var over_bag: Vector3 = bag.middle() + Vector3(0, 0.62 * M, 0)
	idle = 0.0
	if drive.x > (0.62 if kick else 0.36):
		AudioManager.play("sopro_m", -10.0, 0.1)
		_pop(I18n.t("No ar"), false, over_bag)
		chain = chain / 2
		return
	landed += 1
	_studied(over_bag)
	_same = _same + 1 if move == _last else 0
	_last = move
	used[move] = int(used.get(move, 0)) + 1
	var back := clampf((-drive.y - 0.14) / 0.9, 0.0, 1.0)
	var fleeing := clampf((drive.y - 0.30) / 0.8, 0.0, 1.0)
	var fresh := lerpf(0.58, 1.0, smoothstep(0.0, 0.3, gas))
	var q := fresh if rush else (0.85 + 0.75 * back - 0.45 * fleeing) * fresh
	var dull: float = [1.0, 0.85, 0.55, 0.3][mini(_same, 3)]
	var power := float(st.power) * lerpf(0.86, 1.18, skill_k())
	var sharp := back > 0.15 and not rush
	_gain(62.0 * power * q * dull * mult() * (1.35 if rush else 1.0))
	_grow(2 if sharp else (1 if _same < 3 else 0))
	if sharp:
		crisp += 1
		_pop(I18n.t("Na volta"), true, over_bag)
		_score_goal("volta", 1)
		if float(st.power) >= 0.95:
			_score_goal("bomba", 1)
	elif _same >= 3:
		_pop(I18n.t("Varie"), false, over_bag)
	if move in BODY:
		_score_goal("corpo", 1)
	if move in KICKS:
		_score_goal("chutes", 1)
	_score_goal("tipos", used.size(), false)
	if rush:
		_tally += 1
	# Impacto: som, couro, corrente e câmera.
	var c: Vector3 = bag.middle()
	var flip := -1.0 if southpaw() else 1.0
	var dir := Vector2(c.x - hero.at.x, c.z - hero.at.y).normalized().rotated(float(st.z) * 0.9 * flip * (-1.0 if st.get("flip", false) else 1.0))
	bag.hit(dir, power * q, hero.head.y - 0.62 + float(st.y))
	_smack(move, clampf(power * q, 0.2, 1.6), sharp)
	if sharp:
		bag.puff(_target(move), dir, clampf(power * q, 0.6, 1.5))
	if _follow(move):
		calls_done += 1
		_gain(130.0 * combo.size() * mult())
		gas = minf(1.0, gas + 0.10)
		flash([I18n.t("Limpo"), I18n.t("Boa"), I18n.t("Isso!")][rng.randi() % 3], true)
		AudioManager.play("notify_good", -11.0)
		_score_goal("calls", 1)
		combo = []
		combo_gap = 1.3


## Os dez segundos finais: um colega abraça o saco e tudo vale mais.
func _last_ten() -> void:
	rush = true
	combo = []
	_queue = ""
	hands.ask = ""
	AudioManager.play("batida_10s", -6.0)
	flash(I18n.t("Últimos dez! Solta tudo!"), true)
	var pick: RefCounted = null
	for m: RefCounted in ctx.get("mates", []):
		if pick == null or (m.at as Vector2).distance_to(hero.at) < (pick.at as Vector2).distance_to(hero.at):
			pick = m
	if pick != null:
		helper = pick
		(ctx.borrow as Callable).call(pick)
		var c := Vector2(bag.global_position.x, bag.global_position.z)
		# Um passo para o lado da câmera: a cabeça dele aparece do lado do saco.
		var flank := _way.orthogonal()
		flank *= signf(flank.dot(Vector2(_eye.x, _eye.z) - c))
		pick.place(c + _way * 0.37 * M + flank * 0.17 * M, (-_way).angle())
		pick.perform("segura", {"bag": bag})


## Joga sozinho, para os testes: combina golpes, espera o saco voltar e despeja no fim.
func bot(_at: float) -> void:
	if _clock < _free_at + 0.02 or _queue != "":
		return
	if rush:
		_want(["jab", "direto", "gancho", "direto"][landed % 4])
		return
	var drive: Vector2 = bag.drive(_way)
	if not combo.is_empty():
		if combo_i == 0 and idle < 1.2 and drive.y > -0.1 and landed > 0:
			return
		_want(String(combo[combo_i]))
	elif idle > 0.5 and (drive.y < -0.2 or idle > 1.2):
		_want(["jab", "gancho", "direto", "chute", "corpo"][rng.randi() % 5])


func _parts() -> Array:
	var par := REF * lerpf(0.82, 1.15, skill_k())
	return [[I18n.t("Volume"), clampf(points / par, 0.0, 1.0), 0.56], [I18n.t("Tempo do saco"), clampf(float(crisp) / maxf(1.0, landed - _tally) * 2.4, 0.0, 1.0), 0.24], [I18n.t("Variação"), clampf(used.size() / 9.0, 0.0, 1.0), 0.20]]


func _paint(s: float) -> void:
	var tall := size.y > size.x
	_board(s)
	_call_row(s, tall)
	if rush:
		var n := str(maxi(1, ceili(left)))
		var big := roundi((120 if tall else 128) * s * (1.0 + 0.22 * (left - floorf(left))))
		var w := _bold.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
		var base := (190 if tall else 130) * s
		_print(n, Vector2(size.x - w - 28 * s, base + big * 0.30), big, Color(1, 1, 1, 0.94))
		var count := Fmt.plural(_tally, "golpe", "golpes")
		var fs := roundi(21 * s)
		_print(count, Vector2(size.x - 28 * s - _mid.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, base + 74 * s), fs, Color.WHITE, _mid)
	_floaters(s)
