extends RefCounted
## A briga na grade da luta jogada. Nada aqui é sorteio: quem está preso sai quando tirou o quadril do alinhamento, ganhou o
## braço por dentro ou pegou o outro cansado, e quem prende segura enquanto acompanha de lado e mantém o peito colado.
##
## `slide` é onde o quadril de quem está preso ficou em relação ao peito de quem prende, ao longo da tela (−1 a 1; 1 é fora).
## O sinal é o do eixo `lane` do motor, o mesmo para os dois. `press` é o peso em cima dele e `arms` a disputa dos braços:
## positivo para quem prende. Existe só com `play_rules`, no MMA e com as costas de alguém na tela.

const Level := preload("res://scripts/systems/fight_level.gd")
## Em quanto tempo o rival percebe para que lado você está saindo, por nível.
const FOLLOW := [0.72, 0.50, 0.41, 0.34, 0.28]
## Quadril fora da linha: dá para sair.
const OUT := 0.62
## O que falta para soltar e para inverter.
const LEAVE := 0.24
const TURN := 0.40
const SIDE_SPEED := 0.92

var on := false
var press := 0.0
var slide := 0.0
var arms := 0.0
## Quem prende agora.
var boss := -1
## Velocidade lateral de cada um no eixo da grade.
var _v := [0.0, 0.0]
var _seen := 0.0
var _plan := 0.0
var _plan_t := 0.0
var _fake := 0.0
var _told := false
var _sat := 0.0


func live(e: FightEngine) -> bool:
	return e.play_rules and e.boxe == null and not e.ring and e.pos == "clinch" and e.cage and e.tie_owner in [0, 1] and e._submission == null


func _begin(e: FightEngine) -> void:
	var fresh := not on
	on = true
	boss = e.tie_owner
	press = 0.46 + 0.22 * e._support(boss)
	slide = 0.0
	arms = clampf(e.tie_edge * 0.5, -0.4, 0.4) if fresh else 0.12
	_seen = 0.0
	_plan = 0.0
	_plan_t = 0.0
	_fake = 0.0
	_told = false
	_sat = 0.0
	_v = [0.0, 0.0]


func clear() -> void:
	on = false
	boss = -1
	_v = [0.0, 0.0]


## O lado direito de um é o esquerdo do outro: aqui os dois falam do mesmo eixo.
func _along(i: int, own: float) -> float:
	return own if i == 0 else -own


## `axis` é o analógico de quem joga: x na direção do outro, y para a direita dele.
func tick(e: FightEngine, side: int, axis: Vector2, dt: float) -> void:
	if not live(e):
		clear()
		return
	if not on or boss != e.tie_owner:
		_begin(e)
	var held := 1 - boss
	var mine := Vector2(clampf(axis.x, -1.0, 1.0), _along(side, clampf(axis.y, -1.0, 1.0)))
	var his := _rival(e, 1 - side, dt)
	var push := [0.0, 0.0]
	var way := [0.0, 0.0]
	for i in 2:
		push[i] = mine.x if i == side else his.x
		way[i] = mine.y if i == side else his.y
	var drive := [e._pilot._grapple.leg_drive(e, 0), e._pilot._grapple.leg_drive(e, 1)]
	# O peito só fica colado enquanto alguém empurra. Encostar e respirar também solta.
	var want := 0.28 + 0.66 * float(push[boss]) if push[boss] > 0.0 else 0.28 + 0.22 * float(push[boss])
	want += 0.10 * arms + _mass(e, boss)
	want -= 0.30 * maxf(0.0, float(push[held])) * float(drive[held])
	want *= 1.0 - 0.45 * absf(slide)
	press = move_toward(press, clampf(want, 0.0, 1.0), dt * (0.85 * float(drive[boss]) if want > press else 1.10))
	# De costas na tela ele anda de lado; de peito colado o passo encurta.
	var run := SIDE_SPEED * float(drive[held]) * (1.0 - 0.58 * press) * (1.0 - 0.28 * arms)
	var chase := SIDE_SPEED * float(drive[boss]) * (0.96 - 0.30 * press)
	_v[held] = move_toward(float(_v[held]), float(way[held]) * run, dt * 4.2)
	_v[boss] = move_toward(float(_v[boss]), float(way[boss]) * chase, dt * 4.2)
	slide = clampf(slide + (float(_v[held]) - float(_v[boss])) * dt, -1.15, 1.15)
	if absf(float(way[held])) < 0.2:
		slide = move_toward(slide, 0.0, dt * 0.34 * press)
	# A dupla anda junto com a tela.
	e.lane = clampf(e.lane + 0.13 * (float(_v[held]) + float(_v[boss])) * dt, -1.0, 1.0)
	arms = move_toward(arms, 0.0, dt * 0.035)
	# Prender cansa o braço, ficar embaixo do peso cansa mais, e andar custa aos dois.
	e._spend(boss, dt * (0.0060 * press + 0.0045 * absf(float(way[boss]))))
	e._spend(held, dt * (0.0095 * press + 0.0060 * absf(float(way[held]))))
	e.tie_edge = lerpf(e.tie_edge, clampf(0.85 * press + 0.45 * arms - 0.95 * absf(slide) - 0.18, -1.0, 1.0), minf(1.0, dt * 3.0))
	_speak(e, side, held)


func _mass(e: FightEngine, i: int) -> float:
	return clampf((float(e.night_mass[i]) - float(e.night_mass[1 - i])) / 90.0, -0.12, 0.12)


## O que já dá para fazer, dito uma vez quando abre.
func _speak(e: FightEngine, side: int, held: int) -> void:
	if side == held:
		var ok := margin(e, held) > LEAVE
		if ok and not _told:
			e._pilot._note(I18n.t("Quadril livre: saia ou inverta"))
		_told = ok
	else:
		var loose := absf(slide) > OUT - 0.14
		if loose and not _told:
			e._pilot._note(I18n.t("Ele está saindo de lado"))
		_told = loose


## Quanto falta ou sobra para `i` se livrar, sem sorteio.
func margin(e: FightEngine, i: int) -> float:
	var g: RefCounted = e._pilot._grapple
	var legs: float = g.leg_drive(e, i) - g.leg_drive(e, 1 - i)
	var out := 0.95 * absf(slide) - 0.46 * arms - 0.62 * press + 0.30 * legs + 0.24
	# A mão que acabou de entrar por dentro vale na hora, e o pé firmado no giro empurra junto.
	if g.ready(e, i, "esgrima"):
		out += 0.10 + 1.15 * absf(g.turn(e, i)) * (1.0 - 0.84 * press)
	if g.ready(e, 1 - i, "esgrima"):
		out -= 0.15
	if g.ready(e, 1 - i, "testa"):
		out -= 0.22 * float(g.leg_drive(e, 1 - i))
	# Ele acabou de errar a queda ou está balançado.
	out += 0.18 * minf(1.0, float(e._stuffed[1 - i])) + 0.5 * float(e.s[1 - i].rock)
	return out


## Quanto da saída já está aberta para quem está preso: acende o botão na tela.
func exit(e: FightEngine, i: int, a: String) -> float:
	return clampf((margin(e, i) - (LEAVE if a == "soltar" else TURN)) * 4.0, 0.0, 1.0)


## Base para a queda de `i`: quadril na frente do quadril, peso em cima e braço por dentro.
func shot(i: int) -> float:
	if not on:
		return 0.0
	if i == boss:
		# A mão que acabou de entrar já conta na preparação da queda (`direct_grapple.bonus`): aqui fica a disputa.
		# A tela também segura quem está de costas nela: sem peso em cima, derrubar ali é mais difícil que no meio.
		return 0.28 * (press - 0.92) + 0.11 * arms - 0.24 * absf(slide)
	# Quem está preso usa o peso do outro: quanto mais ele empurra, mais a alavanca vira.
	return 0.15 * (press - 0.45) - 0.20 * arms


## Soltar e dominar com as costas de alguém na tela. Devolve falso quando a grade não manda.
func act(e: FightEngine, side: int, i: int, a: String) -> bool:
	if not on or boss != e.tie_owner or a not in ["soltar", "dominar"]:
		return false
	var g: RefCounted = e._pilot._grapple
	var drive: float = g.leg_drive(e, i)
	var inside: bool = g.ready(e, i, "esgrima")
	var planted: float = g.turn(e, i)
	var spare := margin(e, i) - (LEAVE if a == "soltar" else TURN)
	g.reset()
	if i == boss:
		if a == "soltar":
			e._spend(i, 0.004)
			e._break_tie(i, e._grip(i), 0.30)
			return true
		# Recoloca o quadril na frente e a cabeça embaixo do queixo.
		e._spend(i, 0.010)
		slide *= 1.0 - 0.72 * drive
		press = minf(1.0, press + 0.26 * drive)
		var head := (inside or arms > 0.25) and drive > 0.36
		if head:
			g.give(e, i, "testa")
			e._beat("clinch", i, {"grip": "grade", "head_inside": true})
		else:
			e._beat("clinch", i)
		if i == side:
			e._pilot._note(I18n.t("Cabeça por dentro") if head else I18n.t("Peito colado"))
		return true
	e._spend(i, 0.009)
	if spare > 0.0 and (a == "soltar" or arms < 0.35):
		var turn := signf(slide) if absf(slide) > 0.24 else 0.0
		turn = _along(i, turn)
		if absf(planted) > 0.08:
			turn = planted
		if a == "dominar":
			e._switch_clinch(i, inside or arms < -0.2, turn)
			_begin(e)
			if inside and drive > 0.36:
				g.give(e, i, "testa")
			if i == side:
				e._pilot._note(I18n.t("Inversão na grade"))
		else:
			# De lado ele volta para o meio. Só na força, abre espaço e continua perto da tela.
			var freed := absf(slide) > OUT * 0.8 or absf(planted) > 0.32
			e._break_tie(i, e._grip(boss), 0.52 if freed else 0.12, turn)
			if i == side:
				e._pilot._note(I18n.t("Saiu pelo lado") if freed else I18n.t("Abriu espaço"))
		return true
	# Forçar antes da hora entrega o corpo: ele cola de novo.
	press = minf(1.0, press + 0.10)
	slide *= 0.72
	e._beat("clinch", boss)
	if i == side:
		e._pilot._note(_lacks())
	return true


func _lacks() -> String:
	if arms > 0.30:
		return I18n.t("Falta o braço por dentro")
	if absf(slide) < 0.35:
		return I18n.t("Ande de lado primeiro")
	return I18n.t("Ele está colado em você")


func pummeled(i: int, won: bool) -> void:
	if on:
		var gain := 0.42 if won else -0.14
		arms = clampf(arms + (gain if i == boss else -gain), -1.0, 1.0)


## Soltar a mão para bater tira o peito do lugar. Golpe que entra também move quem o levou.
func struck(i: int, kind: String, hit: bool) -> void:
	if not on:
		return
	var knee := kind.begins_with("joelhada")
	if i == boss:
		press = maxf(0.0, press - (0.09 if knee else 0.15))
	else:
		arms = minf(1.0, arms + 0.07)
		if hit:
			press = maxf(0.0, press - 0.17)


## A queda não saiu: quem tentou ficou com o quadril baixo e a cabeça de fora.
func stuffed(i: int) -> void:
	if on and i == boss:
		press = maxf(0.0, press - 0.34)
		arms = maxf(-1.0, arms - 0.20)


# --- O rival --------------------------------------------------------------------------------

## O analógico do rival neste instante, no eixo da grade. Ele vê o que já aconteceu, com o atraso do nível.
func _rival(e: FightEngine, i: int, dt: float) -> Vector2:
	var fresh := float(e.s[i].st)
	_seen = lerpf(_seen, slide, 1.0 - exp(-dt / float(FOLLOW[e.level])))
	if i == boss:
		# Acompanha de lado e respira em cima de você quando cansa.
		var lazy := 0.10 if e.level >= 2 else 0.18
		var side := clampf(_seen * 2.6, -1.0, 1.0) if absf(_seen) > lazy else 0.0
		var lean := 1.0 if fresh > 0.45 else (0.62 if fresh > 0.22 else 0.25)
		return Vector2(lean, side)
	_plan_t -= dt
	if _plan_t <= 0.0:
		if _plan == 0.0 or _sat > 2.4:
			_sat = 0.0
			_plan = 1.0 if e.rng.randf() < 0.5 else -1.0
			_plan_t = e.rng.randf_range(0.9, 1.7)
			# De nível alto ameaça um lado e sai pelo outro.
			_fake = e.rng.randf_range(0.30, 0.46) if e.level >= 2 and e.rng.randf() < 0.16 * e.level else 0.0
		else:
			_plan = 0.0
			_plan_t = e.rng.randf_range(0.5, 1.3) * (1.35 - 0.12 * e.level)
	_fake = maxf(0.0, _fake - dt)
	_sat += dt
	if fresh < 0.18:
		return Vector2(0.2, _plan * 0.4)
	return Vector2(0.55, -_plan if _fake > 0.0 else _plan)


## O que o rival faz agora na grade. Vazio devolve a escolha ao repertório de golpes curtos dele.
func choice(e: FightEngine, i: int, roll: float) -> String:
	if not on or boss != e.tie_owner:
		return ""
	var p: Dictionary = e.plans[i]
	var fresh := float(e.s[i].st) > 0.22 and float(e.s[i].rock) < 0.42
	var sharp := 0.55 + 0.11 * e.level
	if i != boss:
		var spare := margin(e, i)
		if spare > TURN + 0.05 and arms < 0.30 and roll < sharp and (int(p.jogo) > 0 or e._at(i, "clinch") > 70.0):
			return "dominar"
		if spare > LEAVE + 0.04 and roll < sharp:
			return "soltar"
		if arms > 0.05 and roll < 0.46 * sharp + 0.3 * arms:
			return "esgrima"
		if shot(i) > 0.06 and int(p.jogo) > 0 and fresh and roll > 0.90:
			return "trip"
		return ""
	if absf(_seen) > 0.46 and roll < sharp:
		return "dominar"
	if arms < -0.12 and roll < 0.40 * sharp:
		return "esgrima"
	if not fresh:
		return "dominar" if roll < 0.35 else ""
	var eager: float = [0.10, 0.34, 0.62][int(p.jogo)] * e._shot_window(i, false)
	if shot(i) > -0.07 and roll < eager:
		return "trip" if e._tr(i, "throws") >= 0.5 else ("corpo" if roll < eager * 0.6 else "queda")
	if arms < 0.25 and int(p.jogo) > 0 and roll > 0.84:
		return "esgrima"
	if press < 0.42 and roll > 0.66 and roll < 0.84:
		return "dominar"
	if int(p.distancia) < 2 and int(p.jogo) == 0 and roll > 0.93:
		return "soltar"
	return ""


## Para a tela e para a animação: os três números e quem prende.
func state() -> Dictionary:
	return {"press": press, "slide": slide, "arms": arms, "by": boss} if on else {}
