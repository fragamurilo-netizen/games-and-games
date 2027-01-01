extends "res://scripts/ui/gym3d/drill.gd"
## Manopla: o técnico mostra a mão e cobra resposta. Golpe certo na hora, e a cabeça fora da linha quando ele devolve.
const Moves := preload("res://scripts/ui/gym3d/walk_moves.gd")
const Leather := preload("res://scripts/ui/gym3d/place_set.gd")
const M := 4.08
const NAMES := {"jab": "Jab", "direto": "Direto", "gancho": "Gancho", "upper": "Upper", "chute": "Chute", "esquiva": "Esquiva"}
## Onde a manopla espera cada golpe, a partir do pescoço do técnico: [mão dele, ponto, para onde a palma olha].
const MARKS := {
	"jab": [0, Vector3(1.60, 0.00, 0.50), Vector3(-1, 0, 0)],
	"direto": [1, Vector3(1.62, -0.05, -0.42), Vector3(-1, 0, 0)],
	"gancho": [0, Vector3(1.42, -0.02, 0.80), Vector3(-0.35, 0, -0.9)],
	"upper": [1, Vector3(1.32, -0.62, -0.30), Vector3(-0.3, 0.95, 0)],
	"chute": [1, Vector3(1.15, -1.25, -0.95), Vector3(-0.5, 0, 0.85)],
}

var coach: RefCounted
var cue := ""
var cue_t := 0.0
var cue_len := 1.0
var gap := 0.5
var cues := 0
var hit := 0
var dodged := 0
var swings := 0
var quick := 0.0
var _queue: Array[String] = []
var _hits: Array = []
var _pads: Array[MeshInstance3D] = []
var _swing := -1.0
var _slipped := false


func _setup() -> void:
	title = I18n.t("Manopla")
	length = 28.0
	left = length
	for key: String in ["jab", "direto", "gancho", "upper", "chute", "esquiva"]:
		buttons.append([key, I18n.t(NAMES[key])])
	coach = ctx.coach
	var spot: Vector2 = ctx.get("spot", hero.at)
	var face: float = ctx.get("face", hero.yaw)
	var way := Vector2.from_angle(face)
	hero.place(spot - way * 0.58 * M, face)
	coach.place(spot + way * 0.58 * M, face + PI)
	hero.perform("guarda")
	coach.perform("manopla", {"marks": [null, null], "give": 0.0, "blind": true})
	hero.gaze = Vector3.INF
	coach.gaze = Vector3.INF
	var side := way.orthogonal()
	var tall := size.y > size.x
	var from := Vector3(spot.x, 1.66 * M, spot.y) - Vector3(way.x, 0, way.y) * (1.95 if tall else 1.6) * M + Vector3(side.x, 0, side.y) * 1.55 * M
	view.frame_shot(from, Vector3(spot.x, 1.18 * M, spot.y) + Vector3(way.x, 0, way.y) * 0.1 * M, 47.0 if tall else 37.0, [coach])
	for s in 2:
		var pad_mesh := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 20
		ball.rings = 10
		pad_mesh.mesh = ball
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#16171A")
		mat.roughness = 0.42
		mat.metallic_specular = 0.5
		pad_mesh.material_override = mat
		view.room.add_child(pad_mesh)
		var dot := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.26
		disc.bottom_radius = 0.26
		disc.height = 0.08
		disc.radial_segments = 24
		disc.rings = 0
		dot.mesh = disc
		var red := StandardMaterial3D.new()
		red.albedo_color = Color("#C8202A")
		red.roughness = 0.5
		dot.material_override = red
		dot.rotation.x = PI * 0.5
		dot.position.z = 0.47
		pad_mesh.add_child(dot)
		_pads.append(pad_mesh)
	_hold()


func _exit_tree() -> void:
	for p in _pads:
		if is_instance_valid(p):
			p.queue_free()


func _southpaw() -> bool:
	return hero.rig.lead() != "f"


## A mão do técnico que recebe este golpe. Contra canhoto o espelho troca os lados.
func _hand(key: String) -> int:
	var s := int((MARKS[key] as Array)[0])
	return 1 - s if _southpaw() else s


func _mark(key: String) -> Vector3:
	var v: Vector3 = (MARKS[key] as Array)[1]
	return Vector3(v.x, v.y, -v.z) if _southpaw() else v


func _palm(key: String) -> Vector3:
	var v: Vector3 = (MARKS[key] as Array)[2]
	return Vector3(v.x, v.y, -v.z) if _southpaw() else v


## As manoplas acompanham as mãos dele a cada quadro.
func _hold() -> void:
	var face: Basis = coach.root.global_transform.basis.orthonormalized()
	for s in 2:
		var palm := Vector3(1, 0, 0)
		if cue != "" and cue != "esquiva" and _hand(cue) == s:
			var v := _palm(cue)
			palm = Vector3(-v.x, v.y, v.z)
		var out := (face * palm).normalized()
		var up := Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT
		var b := Basis.looking_at(-out, up)
		_pads[s].global_transform = Transform3D(b.scaled_local(Vector3(0.20, 0.25, 0.075) * M), (coach.hands[s] as Vector3) + out * 0.10 * M)


func _next() -> void:
	if _queue.is_empty():
		var part := 1.0 - left / length
		var bank := [["jab", "direto"], ["jab", "jab", "direto"], ["jab", "direto", "gancho"], ["jab", "direto", "esquiva", "direto"], ["esquiva", "gancho", "direto"], ["jab", "upper", "gancho"], ["direto", "gancho", "esquiva", "chute"], ["jab", "direto", "chute"], ["jab", "esquiva", "esquiva", "direto", "gancho"]]
		var top := clampi(3 + int(part * 5.0) + roundi(2.0 * skill_k()), 3, bank.size())
		for key: String in bank[rng.randi() % top]:
			_queue.append(key)
	cue = _queue.pop_front()
	cue_len = lerpf(1.25, 0.74, 1.0 - left / length) * lerpf(0.94, 1.12, skill_k())
	cue_t = 0.0
	cues += 1
	if cue == "esquiva":
		swings += 1
		_swing = 0.0
		_slipped = false
		coach.act_data.marks = [null, null]
	else:
		var marks: Array = [null, null]
		marks[_hand(cue)] = _mark(cue)
		coach.act_data.marks = marks


func _pressed(id: String) -> void:
	if cue == "":
		return
	if id != cue:
		flash(I18n.t(NAMES[cue]) + "!", false)
		if id != "esquiva":
			_throw(id, true)
		cue_t += cue_len * 0.25
		return
	quick += clampf(1.15 - cue_t / cue_len, 0.0, 1.0)
	if id == "esquiva":
		_slipped = true
		dodged += 1
		hero.perform("esquiva", {"side": -1.0 if _southpaw() else 1.0})
		flash(I18n.t("Passou"), true)
	else:
		hit += 1
		_throw(id, false)
		if cue_t < cue_len * 0.32:
			flash(I18n.t("Afiado"), true)
	cue = ""
	gap = 0.30 if not _queue.is_empty() else 0.62


func _throw(id: String, off: bool) -> void:
	var s := _hand(id)
	var at: Vector3 = coach.hands[s]
	hero.perform("golpe", {"k": id, "pick": rng.randi() % 3, "target": at})
	hero._blend = maxf(hero._blend, 0.5)
	_hits.append([Moves.seconds_to_hit(id), id, off])


func _run(delta: float) -> void:
	_land(delta)
	hero.tired = lerpf(0.1, 0.85, 1.0 - left / length)
	if cue == "":
		gap -= delta
		if gap <= 0.0 and left > 0.8:
			_next()
		return
	cue_t += delta
	if cue_t >= cue_len:
		if cue == "esquiva":
			flash(I18n.t("Tomou"), false)
			AudioManager.play("contato_couro", -6.0, 0.06)
			view.kick_camera(0.35)
			AudioManager.vibrate(40)
		else:
			flash(I18n.t("Tarde"), false)
		_queue.clear()
		cue = ""
		gap = 0.55


func _run_out(delta: float) -> void:
	cue = ""
	_land(delta)


func _land(delta: float) -> void:
	for h: Array in _hits.duplicate():
		h[0] = float(h[0]) - delta
		if float(h[0]) > 0.0:
			continue
		_hits.erase(h)
		if bool(h[2]):
			AudioManager.play("resvala", -12.0, 0.1)
			continue
		var id := String(h[1])
		coach.act_data.give = 1.0
		AudioManager.play("contato_couro" if id != "chute" else "chute_corpo", -5.0, 0.08)
		AudioManager.play("golpe_jab" if id == "jab" else "golpe_forte", -11.0, 0.08)
		AudioManager.vibrate(14)
		view.kick_camera(0.13)
	coach.act_data.give = lerpf(float(coach.act_data.get("give", 0.0)), 0.0, 1.0 - exp(-delta * 11.0))
	if hero.act in ["golpe", "esquiva"] and hero.act_t > (Moves.seconds_to_hit(String(hero.act_data.k)) + 0.38 if hero.act == "golpe" else 0.5):
		hero.perform("guarda")
	# A volta do técnico: a manopla sai de fora e passa na altura da cabeça.
	if _swing >= 0.0:
		_swing += delta / maxf(0.3, cue_len)
		var s := 1 if _southpaw() else 0
		var flank := 1.0 if s == 0 else -1.0
		var w := smoothstep(0.45, 1.05, _swing)
		var out := smoothstep(0.0, 0.4, _swing)
		var marks: Array = [null, null]
		marks[s] = Vector3(lerpf(1.55, 0.75, out), 0.10, 0.62 * flank).lerp(Vector3(0.75, 0.15, 1.45 * flank), out).lerp(Vector3(2.05, 0.10, -0.75 * flank), w)
		coach.act_data.marks = marks
		if _swing > 1.25:
			_swing = -1.0
			coach.act_data.marks = [null, null]
	_hold()


func step(delta: float) -> void:
	super.step(delta)
	if not on and not over:
		_hold()


func _parts() -> Array:
	return [[I18n.t("Precisão"), float(hit) / maxf(1.0, cues - swings), 0.42], [I18n.t("Reflexo"), quick / maxf(1.0, hit + dodged) * minf(1.0, (hit + dodged) / 12.0), 0.30], [I18n.t("Defesa"), float(dodged) / maxf(1.0, swings) if swings > 0 else 0.6, 0.28]]


func _wanted(id: String) -> bool:
	return cues < 6 and id == cue


func _paint(s: float) -> void:
	if cue == "":
		return
	var text := I18n.t(NAMES[cue]).to_upper()
	var px := roundi(44 * s)
	var w := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 44 * s
	var r := Rect2((size.x - w) * 0.5, 92 * s, w, 66 * s)
	var danger := cue == "esquiva"
	draw_rect(r, RED if danger else Color(1, 1, 1, 0.96))
	draw_string(_bold, Vector2(r.position.x, r.position.y + 49 * s), text, HORIZONTAL_ALIGNMENT_CENTER, w, px, Color.WHITE if danger else Color("#111111"))
	var rest := clampf(1.0 - cue_t / cue_len, 0.0, 1.0)
	draw_rect(Rect2(r.position.x, r.end.y + 4 * s, w, 5 * s), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(r.position.x, r.end.y + 4 * s, w * rest, 5 * s), Color.WHITE if danger else RED)
