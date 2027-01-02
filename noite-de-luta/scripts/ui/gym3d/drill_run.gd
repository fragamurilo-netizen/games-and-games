extends "res://scripts/ui/gym3d/drill.gd"
## Tiros na esteira: segurar acelera, soltar alivia. A faixa anda sozinha entre recuperação e tiro; o treino é ficar nela.
const M := ArenaBowl.METER

var pace := 0.25
var push := 0.0
var aim := 0.35
var wide := 0.20
var inside := 0.0
var spent := 0.0
var peak := 0.0
var sprints := 0
var won := 0
var _plan: Array = []
var _part := -1
var _part_t := 0.0
var _part_in := 0.0
var _breath := 0.0


func _setup() -> void:
	title = I18n.t("Tiros na esteira")
	length = 34.0
	left = length
	buttons = [["corre", I18n.t("Acelerar")]]
	var mill: Dictionary = view.place.props.get("esteira", {})
	if not mill.is_empty():
		var at: Vector3 = mill.at
		hero.place(Vector2(at.x, at.z) * M, -float(mill.turn))
		hero.root.position.y = at.y * M
	hero.perform("corre", {"rate": 1.0})
	hero.gaze = Vector3.INF
	var way: Vector2 = hero.facing()
	var side := way.orthogonal()
	var tall := size.y > size.x
	# De lado e um pouco à frente: o painel da esteira não tampa o rosto.
	var from := Vector3(hero.at.x, 1.30 * M, hero.at.y) + Vector3(way.x, 0, way.y) * 0.45 * M - Vector3(side.x, 0, side.y) * (3.0 if tall else 2.5) * M
	view.frame_shot(from, Vector3(hero.at.x, 1.16 * M, hero.at.y) + Vector3(way.x, 0, way.y) * 0.1 * M, 54.0 if tall else 44.0, [])
	# Aquece, quatro tiros com recuperação curta e o último no que sobrou.
	_plan = [[0.32, 4.0], [0.74, 4.2], [0.36, 3.2], [0.80, 4.2], [0.38, 3.0], [0.86, 4.2], [0.40, 2.8], [0.93, 8.4]]


func _run(delta: float) -> void:
	_part_t -= delta
	if _part_t <= 0.0:
		if _part >= 0 and float(_plan[_part][0]) > 0.6:
			sprints += 1
			if _part_in / float(_plan[_part][1]) > 0.55:
				won += 1
				flash(I18n.t("Tiro completo"), true)
			else:
				flash(I18n.t("Faltou perna"), false)
		_part = mini(_part + 1, _plan.size() - 1)
		_part_t = float(_plan[_part][1])
		_part_in = 0.0
		if _part > 0 and float(_plan[_part][0]) > 0.6:
			AudioManager.play("batida_10s", -12.0)
	aim = move_toward(aim, float(_plan[_part][0]), delta * 0.42)
	wide = lerpf(0.20, 0.135, 1.0 - left / length) * lerpf(0.9, 1.25, skill_k())
	push = lerpf(push, 1.0 if held != "" else -0.82, 1.0 - exp(-delta * 7.0))
	pace = clampf(pace + push * delta * 0.52, 0.0, 1.0)
	spent += delta
	if absf(pace - aim) <= wide * 0.5:
		inside += delta
		_part_in += delta
	peak = maxf(peak, pace)
	_breath -= delta
	if _breath <= 0.0:
		_breath = lerpf(1.25, 0.46, pace)
		AudioManager.play("sopro_f" if hero.rig.face.get("fem", 0) else "sopro_m", lerpf(-26.0, -14.0, pace), 0.08)
		AudioManager.play("passo", lerpf(-24.0, -15.0, pace), 0.06)
	hero.act_data["rate"] = lerpf(1.05, 2.25, pace)
	hero.tired = clampf(0.25 + spent / length * 0.8, 0.0, 1.0)


func _run_out(delta: float) -> void:
	pace = maxf(0.0, pace - delta * 0.7)
	hero.act_data["rate"] = lerpf(1.0, 2.25, pace)


func _parts() -> Array:
	return [[I18n.t("Ritmo"), clampf(inside / maxf(1.0, spent) * 1.35, 0.0, 1.0), 0.6], [I18n.t("Tiros"), float(won) / maxf(1.0, 4.0), 0.4]]


func _paint(s: float) -> void:
	var tall := size.y > size.x
	var w := minf(size.x - 60 * s, 520 * s)
	var x := (size.x - w) * 0.5
	var y := (112.0 if tall else 90.0) * s
	draw_rect(Rect2(x, y, w, 24 * s), INK)
	var good := absf(pace - aim) <= wide * 0.5
	draw_rect(Rect2(x + w * clampf(aim - wide * 0.5, 0.0, 1.0), y, w * wide, 24 * s), GREEN if good else Color(1, 1, 1, 0.42))
	var at := x + w * pace
	draw_rect(Rect2(at - 3 * s, y - 7 * s, 6 * s, 38 * s), Color.WHITE)
	draw_string(_bold, Vector2(at - 60 * s, y + 62 * s), "%s km/h" % Fmt.dec(lerpf(7.0, 21.0, pace), 1), HORIZONTAL_ALIGNMENT_CENTER, 120 * s, roundi(23 * s), Color.WHITE)
