extends "res://scripts/ui/gym3d/drill.gd"
## Corda: um toque a cada passada. A corda acelera enquanto ninguém erra e trava no pé de quem perde o tempo. De
## agasalho, na manhã da pesagem, é ela que tira o peso que sobrou.
const M := ArenaBowl.METER
const SLACK := 0.155 ## segundos de tolerância para cada lado do chão
const CLEAN := 0.070

var turn := 0.45 ## voltas da corda; o inteiro é quando ela passa embaixo do pé
var rate := 1.5
var streak := 0
var best := 0
var hits := 0
var clean := 0
var trips := 0
var heat := 0.0
## Quilos que já saíram, para a tela de pesagem; negativo quando a corda é só treino.
var off := -1.0
var _done := 0 ## última passada respondida
var _trip := 0.0
var _bump := 0.0
var _rope: MeshInstance3D
var _mesh := ImmediateMesh.new()
var _sweat := 0.0


func _setup() -> void:
	title = I18n.t("Corda")
	length = float(ctx.get("seconds", 22.0))
	left = length
	flash_at = 0.30
	buttons = [["pula", I18n.t("Pular")]]
	if ctx.has("spot"):
		hero.place(ctx.spot, float(ctx.get("face", hero.yaw)))
	hero.perform("corda", {"turn": turn, "rest": 1.0})
	hero.gaze = Vector3.INF
	_rope = MeshInstance3D.new()
	_rope.mesh = _mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#D8281E")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rope.material_override = mat
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.room.add_child(_rope)
	tree_exiting.connect(func() -> void:
		if is_instance_valid(_rope):
			_rope.queue_free())
	var way: Vector2 = hero.facing()
	var side := way.orthogonal()
	var tall := size.y > size.x
	var mid := Vector3(hero.at.x, 0.0, hero.at.y)
	var eye := mid + (Vector3(way.x, 0, way.y) * (3.3 if tall else 2.9) + Vector3(side.x, 0, side.y) * 1.15 + Vector3(0, 1.05, 0)) * M
	view.frame_shot(eye, mid + Vector3(0, 0.98 if not tall else 0.80, 0) * M, 50.0 if tall else 42.0, [])


func _run(delta: float) -> void:
	heat = minf(1.0, heat + delta / length)
	hero.tired = clampf(0.15 + heat * 0.85, 0.0, 1.0)
	_bump = maxf(0.0, _bump - delta * 3.4)
	if _trip > 0.0:
		_trip -= delta
		if _trip <= 0.0:
			# Recomeça com a corda atrás do calcanhar.
			turn = floorf(turn) + 1.45
			_done = int(floorf(turn))
			hero.perform("corda", {"turn": turn, "rest": 0.0})
		_lay_rope()
		return
	var wish := lerpf(1.42, 2.45, clampf(streak / 30.0, 0.0, 1.0))
	rate = lerpf(rate, wish, 1.0 - exp(-delta * 1.6))
	var was := turn
	turn += rate * delta
	if floorf(turn) > floorf(was):
		AudioManager.play("passo", -13.0, 0.06)
		AudioManager.play("resvala", -23.0, 0.05)
	var beat := int(floorf(turn))
	if beat > _done and (turn - beat) / rate > _slack():
		_stumble(beat)
	hero.act_data["turn"] = turn
	hero.act_data["rest"] = 0.0
	_lay_rope()


func _slack() -> float:
	return SLACK * lerpf(0.94, 1.18, skill_k())


func _pressed(_id: String) -> void:
	if _trip > 0.0:
		return
	var beat := int(roundf(turn))
	var gap := (turn - beat) / rate
	if beat <= _done:
		return
	if absf(gap) > _slack():
		# Pulou fora do tempo: a corda pega na canela.
		if gap < 0.0 and absf(gap) < _slack() * 2.0:
			_stumble(beat)
		return
	_done = beat
	streak += 1
	best = maxi(best, streak)
	hits += 1
	_bump = 1.0
	if absf(gap) <= CLEAN:
		clean += 1
	AudioManager.play("tab", -15.0, 0.0)
	if streak in [10, 20, 30, 40]:
		flash(I18n.t("%d sem errar") % streak, true)
		AudioManager.react("aplauso", -14.0)


func _stumble(beat: int) -> void:
	_done = beat
	_trip = 0.62
	trips += 1
	if streak >= 8:
		flash(I18n.t("Pegou no pé"), false)
	streak = 0
	rate = 1.5
	hero.perform("cambaleia")
	AudioManager.play("resvala", -10.0)
	AudioManager.vibrate(25)


func _run_out(_delta: float) -> void:
	_mesh.clear_surfaces()
	if hero.act == "corda":
		hero.perform("calmo")


func _parts() -> Array:
	var sum := maxf(1.0, hits + trips * 2.5)
	return [[I18n.t("Ritmo"), clampf(hits / sum, 0.0, 1.0) * clampf(hits / (length * 1.35), 0.0, 1.0), 0.6], [I18n.t("Sem errar"), clampf(best / 26.0, 0.0, 1.0), 0.4]]


## A corda: um arco entre as duas mãos girando em volta do corpo, da frente para trás por baixo do pé.
func _lay_rope() -> void:
	_mesh.clear_surfaces()
	var h0: Vector3 = hero.hands[0]
	var h1: Vector3 = hero.hands[1]
	if h0.distance_to(h1) < 0.2:
		return
	var way: Vector2 = hero.facing()
	var ahead := Vector3(way.x, 0, way.y)
	var a := TAU * (turn - floorf(turn))
	var out := Vector3.DOWN * cos(a) - ahead * sin(a)
	var deep := (h0.y + h1.y) * 0.5 - 0.02 * M
	if _trip > 0.0:
		out = (Vector3.DOWN + ahead * 0.25).normalized()
		deep *= 0.98
	var n := 22
	var rows: Array = []
	var apart := (h1 - h0).normalized()
	for i in n + 1:
		var t := float(i) / n
		var bulge := pow(sin(PI * t), 0.55)
		# A barriga da corda abre para fora das mãos antes de passar pelo corpo.
		var flare := apart * (t - 0.5) * 0.34 * M * sin(PI * t)
		rows.append(h0.lerp(h1, t) + out * deep * bulge + flare)
	var thick := 0.011 * M
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var p: Vector3 = rows[i]
		var q: Vector3 = rows[i + 1]
		var d := (q - p).normalized()
		for axis: Vector3 in [d.cross(ahead).normalized(), d.cross(out).normalized()]:
			if axis.length() < 0.5:
				continue
			var e := axis * thick
			for v: Vector3 in [p - e, q - e, q + e, p - e, q + e, p + e]:
				_mesh.surface_add_vertex(v)
	_mesh.surface_end()


func _paint(s: float) -> void:
	var tall := size.y > size.x
	# O anel fecha no botão: toque quando ele encostar.
	if _cells.has("pula") and on and not over and _trip <= 0.0:
		var c: Rect2 = _cells["pula"]
		var mid := c.get_center()
		var big := c.size.x * 0.5
		var next := float(_done + 1)
		if turn - next < _slack() * rate:
			var wait := (next - turn) / rate
			var r := big * (1.0 + maxf(0.0, wait) * 2.1)
			var near := absf(wait) <= _slack()
			draw_arc(mid, r + 3 * s, 0, TAU, 56, Color.WHITE if not near else GREEN, (7.0 if near else 4.0) * s, true)
	# Deitado, a conta fica ao lado do corpo; em pé, por cima da cabeça.
	var y := (118.0 if tall else 250.0) * s
	var mid2 := size.x * (0.5 if tall else 0.27)
	if streak >= 3:
		var px := roundi((58.0 if tall else 96.0) * s + 16.0 * _bump * s)
		var words := str(streak)
		draw_string(_bold, Vector2(mid2 - 200 * s, y + 52 * s + 2), words, HORIZONTAL_ALIGNMENT_CENTER, 400 * s, px, Color(0, 0, 0, 0.5))
		draw_string(_bold, Vector2(mid2 - 200 * s, y + 52 * s), words, HORIZONTAL_ALIGNMENT_CENTER, 400 * s, px, Color.WHITE)
	if off >= 0.0:
		var score := 0.0
		for p: Array in _parts():
			score += float(p[1]) * float(p[2])
		var kg := "−" + Fmt.kg(lerpf(0.3, 0.95, score) * (1.0 - left / length))
		var px := roundi(26 * s)
		var w := _bold.get_string_size(kg, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 24 * s
		var box := Rect2(mid2 - w * 0.5, y + 68 * s, w, 38 * s)
		draw_rect(box, INK)
		draw_string(_bold, box.position + Vector2(12 * s, 28 * s), kg, HORIZONTAL_ALIGNMENT_LEFT, -1, px, GREEN)


## Robô das provas: pula no tempo certo; `bad` erra uma a cada cinco.
func bot(_t: float, bad := false) -> void:
	var beat := int(roundf(turn))
	if on and not over and _trip <= 0.0 and beat > _done and absf(turn - beat) / rate < 0.03 and not (bad and beat % 5 == 0):
		_pressed("pula")
