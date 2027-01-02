extends "res://scripts/ui/gym3d/drill.gd"
## Agachamento com barra: segura para descer, solta no fundo para subir. Passar do ponto prende a repetição.
const M := ArenaBowl.METER
const REPS := 8
const ZONE := Vector2(0.86, 1.02)

var bar: Node3D
var rep := 0
var depth := 0.0
var fall := 0.0
var rising := false
var drive := 1.0
var grades: Array[float] = []
var _stuck := 0.0


func _setup() -> void:
	title = I18n.t("Barra")
	length = 40.0
	left = length
	buttons = [["desce", I18n.t("Descer")]]
	var rack: Dictionary = view.place.props.get("rack", {})
	var at: Vector3 = rack.get("at", Vector3(hero.at.x, 0, hero.at.y) / M)
	var face := -float(rack.get("turn", 0.0))
	hero.place(Vector2(at.x, at.z) * M, face)
	hero.perform("agacha", {"k": 0.0, "effort": 0.0})
	hero.gaze = Vector3.INF
	bar = _barbell(2 + int(skill_k() * 3.0))
	view.room.add_child(bar)
	var way := Vector2.from_angle(face)
	var side := way.orthogonal()
	var tall := size.y > size.x
	var from := Vector3(hero.at.x, 1.15 * M, hero.at.y) - Vector3(way.x, 0, way.y) * (1.9 if tall else 1.5) * M + Vector3(side.x, 0, side.y) * (2.3 if tall else 2.0) * M
	view.frame_shot(from, Vector3(hero.at.x, 0.98 * M, hero.at.y), 50.0 if tall else 42.0, [])


func _barbell(plates: int) -> Node3D:
	var root := Node3D.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#9AA0A8")
	steel.metallic = 0.85
	steel.roughness = 0.32
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#1A1B1E")
	iron.roughness = 0.55
	var tint := StandardMaterial3D.new()
	tint.albedo_color = Color("#A81B26")
	tint.roughness = 0.5
	var rod := CylinderMesh.new()
	rod.top_radius = 0.014 * M
	rod.bottom_radius = 0.014 * M
	rod.height = 2.15 * M
	rod.radial_segments = 12
	rod.rings = 0
	var shaft := MeshInstance3D.new()
	shaft.mesh = rod
	shaft.material_override = steel
	shaft.rotation.x = PI * 0.5
	root.add_child(shaft)
	for side: float in [-1.0, 1.0]:
		for i in plates:
			var disc := CylinderMesh.new()
			var r := (0.225 if i < 2 else 0.18) * M
			disc.top_radius = r
			disc.bottom_radius = r
			disc.height = 0.042 * M
			disc.radial_segments = 26
			disc.rings = 0
			var n := MeshInstance3D.new()
			n.mesh = disc
			n.material_override = tint if i == 0 else iron
			n.rotation.x = PI * 0.5
			n.position.z = side * (0.80 + 0.055 * i) * M
			root.add_child(n)
	return root


func _exit_tree() -> void:
	if is_instance_valid(bar):
		bar.queue_free()


func _pressed(_id: String) -> void:
	if not rising:
		fall = 0.01


func _released(_id: String) -> void:
	if rising or depth <= 0.02:
		return
	_grade()


func _grade() -> void:
	var miss := maxf(ZONE.x - depth, depth - ZONE.y)
	var g := 1.0 - clampf(maxf(0.0, miss) * 4.2, 0.0, 1.0)
	grades.append(g)
	rep += 1
	rising = true
	drive = lerpf(0.55, 1.35, g)
	if depth < ZONE.x - 0.12:
		flash(I18n.t("Faltou descer"), false)
	elif g > 0.9:
		flash(I18n.t("Cheia"), true)
		AudioManager.vibrate(18)
	else:
		flash(I18n.t("Foi"), true)
	AudioManager.play("sopro_f" if hero.rig.face.get("fem", 0) else "sopro_m", -10.0, 0.06)


func _run(delta: float) -> void:
	if rising:
		depth = maxf(0.0, depth - delta * drive * 1.25)
		if depth <= 0.0:
			rising = false
			fall = 0.0
			AudioManager.play("bate", -18.0, 0.1)
			if rep >= REPS:
				stop()
	elif held != "" and fall > 0.0:
		# Cada repetição cai um pouco mais rápido: as pernas vão embora.
		depth += delta * lerpf(0.78, 1.32, float(rep) / REPS) * lerpf(1.1, 0.92, skill_k())
		if depth >= 1.16:
			depth = 1.16
			grades.append(0.15)
			rep += 1
			rising = true
			drive = 0.42
			flash(I18n.t("Prendeu"), false)
			view.kick_camera(0.15)
	hero.tired = float(rep) / REPS * 0.8
	_dress()


func _run_out(delta: float) -> void:
	depth = maxf(0.0, depth - delta * 1.4)
	_dress()


func step(delta: float) -> void:
	super.step(delta)
	if not on and not over:
		_dress()


func _dress() -> void:
	hero.act_data["k"] = clampf(depth, 0.0, 1.06)
	hero.act_data["effort"] = clampf((0.9 if rising else 0.35) * smoothstep(0.1, 0.8, depth) + 0.05 * rep, 0.0, 1.0)
	if hero._last.has("bar"):
		bar.global_transform = Transform3D(hero.root.global_transform.basis.orthonormalized(), hero.root.global_transform * (hero._last.bar as Vector3))


func _parts() -> Array:
	var sum := 0.0
	for g in grades:
		sum += g
	return [[I18n.t("Técnica"), sum / maxf(1.0, grades.size()), 0.65], [I18n.t("Repetições"), float(rep) / REPS, 0.35]]


func _paint(s: float) -> void:
	# Régua da profundidade, do lado do atleta: a faixa clara é o fundo certo.
	var tall := size.y > size.x
	var h := size.y * (0.34 if tall else 0.46)
	var x := size.x * (0.10 if tall else 0.20)
	var y := size.y * (0.30 if tall else 0.22)
	var w := 18.0 * s
	draw_rect(Rect2(x, y, w, h), INK)
	draw_rect(Rect2(x, y + h * ZONE.x / 1.16, w, h * (ZONE.y - ZONE.x) / 1.16), GREEN)
	var at := y + h * clampf(depth / 1.16, 0.0, 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(x + w + 4 * s, at), Vector2(x + w + 20 * s, at - 10 * s), Vector2(x + w + 20 * s, at + 10 * s)]), Color.WHITE)
	draw_string(_bold, Vector2(x - 40 * s, y - 14 * s), "%d/%d" % [rep, REPS], HORIZONTAL_ALIGNMENT_CENTER, w + 80 * s, roundi(32 * s), Color.WHITE)
