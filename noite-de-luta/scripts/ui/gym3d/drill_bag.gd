extends "res://scripts/ui/gym3d/drill.gd"
## Saco de pancada: o técnico canta a combinação, o jogador solta golpe por golpe. Precisão é soltar o golpe certo; ritmo
## é encaixar o próximo enquanto o corpo ainda está girando; volume é quantas combinações couberam no round.
const Moves := preload("res://scripts/ui/gym3d/walk_moves.gd")
const M := 4.08
const NAMES := {"jab": "Jab", "direto": "Direto", "gancho": "Gancho", "upper": "Upper", "corpo": "No corpo", "chute": "Chute"}
const SOUND := {"jab": "golpe_jab", "direto": "golpe_forte", "gancho": "golpe_forte", "upper": "golpe_forte", "corpo": "golpe_corpo", "chute": "chute_corpo"}
## Da mais simples à mais longa.
const CALLS := [
	["jab", "direto"], ["jab", "jab", "direto"], ["direto", "gancho"], ["jab", "corpo"],
	["jab", "direto", "gancho"], ["jab", "direto", "chute"], ["direto", "gancho", "direto"], ["jab", "upper", "gancho"],
	["jab", "direto", "corpo", "gancho"], ["jab", "direto", "gancho", "chute"], ["direto", "corpo", "upper", "gancho"],
	["jab", "jab", "direto", "gancho", "chute"], ["jab", "corpo", "gancho", "direto", "chute"]]
## Intervalo entre dois golpes de quem emenda de verdade.
const BEAT := Vector2(0.22, 0.52)

var bag: Node3D
var combo: Array = []
var step_i := 0
var rest := 0.0
var since := 9.0
var right := 0
var wrong := 0
var flow := 0.0
var flow_n := 0
var combos := 0
var _hits: Array = []
var _last_call := -1
var _wind := 0.0


func _setup() -> void:
	title = I18n.t("Saco de pancada")
	length = 26.0
	left = length
	buttons = []
	for key: String in ["jab", "direto", "gancho", "upper", "corpo", "chute"]:
		buttons.append([key, I18n.t(NAMES[key])])
	bag = ctx.gym.bags[0]
	var c: Vector3 = bag.global_position
	var away := Vector2(hero.at.x - c.x, hero.at.y - c.z).normalized()
	hero.place(Vector2(c.x, c.z) + away * 0.86 * M, (-away).angle())
	hero.perform("guarda")
	hero.gaze = Vector3.INF
	var side := away.orthogonal()
	var tall := size.y > size.x
	# Por cima do ombro, um pouco aberto: aparecem o saco, a luva e o rosto de lado.
	var from := Vector3(hero.at.x, 1.72 * M, hero.at.y) + Vector3(away.x, 0, away.y) * (1.9 if tall else 1.55) * M + Vector3(side.x, 0, side.y) * 1.35 * M
	view.frame_shot(from, Vector3(c.x, 1.16 * M, c.z) - Vector3(away.x, 0, away.y) * -0.35 * M, 46.0 if tall else 36.0, [])
	_next()


func _next() -> void:
	var top := clampi(3 + int((length - left) / length * 7.0) + roundi(3.0 * skill_k()), 3, CALLS.size())
	var pick := rng.randi() % top
	if pick == _last_call:
		pick = (pick + 1) % top
	_last_call = pick
	combo = CALLS[pick]
	step_i = 0
	since = 9.0


func _target(name: String) -> Vector3:
	var st: Dictionary = Moves.STRIKES[name]
	var flip := 1.0 if hero.rig.lead() == "f" else -1.0
	var y: float = hero.head.y - 0.62 + float(st.y)
	return bag.skin_at(hero.root.global_position, y, -float(st.z) * 1.05 * flip)


func _pressed(id: String) -> void:
	if rest > 0.0 and step_i == 0 and combos > 0 and rest > 0.25:
		rest = 0.0
	var ok := step_i < combo.size() and String(combo[step_i]) == id
	var quality := 0.75
	if ok:
		if step_i > 0:
			quality = smoothstep(0.10, BEAT.x, since) * (1.0 - smoothstep(BEAT.y, 1.0, since))
			flow += quality
			flow_n += 1
		right += 1
	else:
		wrong += 1
		quality = 0.25
	_throw(id, quality)
	since = 0.0
	if not ok:
		flash(I18n.t("Era %s") % I18n.t(NAMES[combo[step_i]]).to_lower() if step_i < combo.size() else "", false)
		step_i = 0
		return
	step_i += 1
	if step_i >= combo.size():
		combos += 1
		var clean := flow / maxf(1.0, flow_n)
		flash(I18n.t("Limpo") if clean > 0.8 else (I18n.t("Boa") if clean > 0.5 else I18n.t("Emenda mais")), clean > 0.5)
		rest = 0.55
		step_i = 99


func _throw(id: String, quality: float) -> void:
	hero.perform("golpe", {"k": id, "pick": rng.randi() % 3, "target": _target(id)})
	hero._blend = maxf(hero._blend, 0.45)
	_hits.append([Moves.seconds_to_hit(id), id, quality])
	if rng.randf() < 0.5:
		AudioManager.play("sopro_f" if hero.rig.face.get("fem", 0) else "sopro_m", -18.0, 0.08)


func _run(delta: float) -> void:
	since += delta
	_land(delta)
	if rest > 0.0:
		rest -= delta
		if rest <= 0.0:
			_next()
	elif step_i > 0 and step_i < combo.size() and since > 1.35:
		# Parou no meio: a combinação recomeça.
		step_i = 0
		flash(I18n.t("Não para no meio"), false)
	hero.tired = lerpf(0.1, 0.9, 1.0 - left / length)


func _run_out(delta: float) -> void:
	_land(delta)


func _land(delta: float) -> void:
	for h: Array in _hits.duplicate():
		h[0] = float(h[0]) - delta
		if float(h[0]) > 0.0:
			continue
		_hits.erase(h)
		var id := String(h[1])
		var st: Dictionary = Moves.STRIKES[id]
		var power := float(st.power) * lerpf(0.55, 1.15, float(h[2])) * lerpf(0.85, 1.2, skill_k())
		var c: Vector3 = bag.middle()
		var way := Vector2(c.x - hero.at.x, c.z - hero.at.y).normalized()
		var flip := 1.0 if hero.rig.lead() == "f" else -1.0
		bag.hit(way.rotated(float(st.z) * 0.9 * flip), power, hero.head.y - 0.62 + float(st.y))
		AudioManager.play(String(SOUND[id]), lerpf(-12.0, -4.0, clampf(power, 0.0, 1.2)), 0.07)
		AudioManager.play("contato_couro", -16.0, 0.1)
		AudioManager.vibrate(12 + int(power * 16.0))
		view.kick_camera(0.16 * power)
	if hero.act == "golpe" and hero.act_t > Moves.seconds_to_hit(String(hero.act_data.k)) + 0.40:
		hero.perform("guarda")


func _parts() -> Array:
	var acc := float(right) / maxf(1.0, right + wrong)
	return [[I18n.t("Precisão"), acc * acc, 0.36], [I18n.t("Ritmo"), flow / maxf(1.0, flow_n), 0.32], [I18n.t("Volume"), clampf(combos / 11.0, 0.0, 1.0), 0.32]]


func _wanted(id: String) -> bool:
	return combos < 2 and step_i < combo.size() and String(combo[step_i]) == id


func _paint(s: float) -> void:
	if combo.is_empty():
		return
	var tall := size.y > size.x
	var px := roundi((25 if tall else 27) * s)
	var gap := 8.0 * s
	var widths: Array[float] = []
	var total := 0.0
	for key: String in combo:
		var w := _bold.get_string_size(I18n.t(NAMES[key]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 26 * s
		widths.append(w)
		total += w + gap
	total -= gap
	var squeeze := minf(1.0, (size.x - 30 * s) / total)
	var x := (size.x - total * squeeze) * 0.5
	var y := 92.0 * s
	for i in combo.size():
		var w := widths[i] * squeeze
		var done := i < step_i
		var now := i == step_i
		var r := Rect2(x, y, w, 46 * s)
		draw_rect(r, RED if now else (Color(1, 1, 1, 0.95) if done else INK))
		var tint := Color("#111111") if done else Color(1, 1, 1, 1.0 if now else 0.72)
		draw_string(_bold, Vector2(x, y + 33 * s), I18n.t(NAMES[combo[i]]).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, roundi(px * squeeze), tint)
		x += w + gap * squeeze
