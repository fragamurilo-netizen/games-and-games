extends Node
## godot --headless --path . -- --tool=relva_test

const DT := 1.0 / 60.0
var bad := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		bad += 1
		push_error(message)


func _ready() -> void:
	Sport.draw_anim = true
	Stage.quality = 2
	Gfx.level = Gfx.ALTA
	var arena := Node3D.new()
	add_child(arena)
	var cam := Camera3D.new()
	arena.add_child(cam)
	cam.current = true
	var lights := Lights.make(arena, DirectionalLight3D.new(), Environment.new(), false)
	arena.add_child(lights.sun)
	var field := Stage.ground(arena, "grama", Vector2(80, 115))
	var turf := field.get_node_or_null("Relva") as Grass.Turf
	check(turf != null and lights.turf == turf, "A sola precisa atingir a relva ativa")
	if turf == null:
		get_tree().quit(1)
		return
	check(turf.multimesh.mesh.get_faces().size() > 10000, "Faltam lâminas de perto")
	cam.position = Vector3.UP * 10.0
	turf._process(DT)
	check(turf.multimesh.visible_instance_count == 0, "Câmera aérea manteve a malha")
	cam.position = Vector3.UP * 0.4
	turf._process(DT)
	check(turf.multimesh.visible_instance_count > 0, "Câmera baixa sem malha")
	turf.step(2, Vector3.ZERO, 0.0, DT, 1.0)
	turf.step(3, Vector3(3, 0, 0), 0.0, DT, 1.0)
	turf.step(3, Vector3(0, 0, 1), 0.08, DT, 1.0)
	check(turf._count == 0 and turf._pressure[0].z > 0.0, "Corte não pode lançar terra e apoio deve vincar o gramado")
	turf.step(2, Vector3(0.07, 0, 0), 0.066, DT, 1.0)
	turf.advance(DT)
	check(turf._count > 0 and turf._pos[0].y > 0.024, "Arranque sem partículas em ascensão")
	for i in 90:
		turf.advance(DT)
	check(turf._count == 0 and turf._pressure[0].z == 0.0, "Fragmentos ou vincos permanentes")
	var court := Stage.ground(arena, "quadra_azul", Vector2(5, 5), Vector3.UP * 0.01)
	Grass._bake()
	check(not court.has_node("Relva") and turf._material.get_shader_parameter("masc_r").z > 0.0, "Máscara do piso elevado")
	Stage.hole(arena, Rect2(2, 3, 5, 7))
	check(turf._material.get_shader_parameter("furo") == Vector4(2, 3, 7, 10), "Recorte na relva")
	for fps: float in [30.0, 60.0, 120.0]:
		var dt := 1.0 / fps
		for point: Vector3 in [Vector3.ZERO, Vector3(4, 0, 5), Vector3(-4, 0, -5)]:
			turf.step(2, point, 0.0, dt, 1.0)
			turf.step(2, point + Vector3.RIGHT * 5.0 * dt, 0.0, dt, 1.0)
			check((turf._count > 0) == (point.x < 0.0), "Derrapagem sobre pista, areia e grama a %d Hz" % fps)
			for i in int(fps):
				turf.advance(dt)
	Stage.quality = 1
	Gfx.level = Gfx.MEDIA
	var medium := Stage.ground(arena, "grama", Vector2(60, 90))
	check(not medium.has_node("Relva"), "Malha perto na qualidade média")
	lights._flat_stamp(Vector3.ZERO, Vector3.FORWARD, Vector3(0.2, 0.2, 0.3), 0.9)
	check(lights._used == 1 and lights._contact.get_instance_transform(0).is_finite(), "Sombra de apoio")
	print("Relva, arranque, recortes e contato: %d falhas" % bad)
	get_tree().quit(int(bad > 0))
