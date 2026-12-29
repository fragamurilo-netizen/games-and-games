extends Node3D
## bash tools/run.sh luz25_test
## Geometria, luz e reação de arquibancada. O tempo de GPU é medido em
## frame_profile, separado desta prova de consistência.

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Renderização 2.5 · " + label)


func _paint() -> void:
	var half := Vector2(34.0, 52.5)
	var extent := 2.0 * half + Vector2.ONE
	var mesh := CampoFutebol.paint_mesh(half)
	check(mesh == CampoFutebol.paint_mesh(half), "reaproveitar recorte do campo")
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(points.size() > 0 and points.size() % 6 == 0, "faixas trianguladas")
	var rows: Array[Rect2] = []
	var area := 0.0
	var separate := true
	for i in range(0, points.size(), 6):
		var a := points[i]
		var b := points[i + 2]
		var strip := Rect2(a.x, a.z, b.x - a.x, b.z - a.z)
		for other in rows:
			if strip.intersects(other):
				separate = false
		rows.append(strip)
		area += strip.get_area()
	check(separate, "duplicação da tinta nos cruzamentos")
	check(area / (extent.x * extent.y) < 0.45, "recorte dos trechos sem tinta")
	print("Pintura analítica · %.1f de %.1f m² em %d faixas" % [area, extent.x * extent.y, rows.size()])
	# Usar as linhas da partida como referência independente para os
	# cantos, arcos, áreas e círculo. Verificar também a margem subpixel.
	var game := TeamSport.new()
	game.kind = "futebol"
	game.HW = half.x
	game.HL = half.y
	game.C = {"gw": 3.66}
	game._marks()
	var marks := (game.get_child(0) as MeshInstance3D).mesh
	var vertices: PackedVector3Array = marks.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var misses := 0
	for p in vertices:
		for step: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]:
			var spot := Vector2(p.x, p.z) + 0.81 * step
			if absf(spot.x) >= half.x + 0.5 or absf(spot.y) >= half.y + 0.5:
				continue
			var covered := false
			for rect in rows:
				if rect.has_point(spot):
					covered = true
					break
			if not covered:
				misses += 1
	check(not vertices.is_empty() and misses == 0, "tinta cortada em %d amostras" % misses)
	game.free()


func _light() -> void:
	for index in Gfx.SHADOWS.size():
		Gfx.shadows = index
		var level := Gfx.shadow_level()
		check(level == [Gfx.ALTA,Gfx.BAIXA,Gfx.MEDIA,Gfx.ALTA,Gfx.CINEMA][index], "opção de sombra %d" % index)
		for hour: String in ["dia", "tarde", "noite", "interno"]:
			var court := Node3D.new()
			add_child(court)
			var scene := Stage.sky(court, hour)
			var sun: DirectionalLight3D = scene.sun
			var env: Environment = scene.env
			check(sun.shadow_enabled and env.ssao_enabled and env.ssil_enabled, "iluminação Alta em " + hour)
			check(sun.directional_shadow_blend_splits == (level >= Gfx.MEDIA), "transição de sombra em " + hour)
			check((sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS) == (level >= Gfx.ALTA), "cascatas em " + hour)
			if level >= Gfx.ALTA:
				check(sun.directional_shadow_split_1 < sun.directional_shadow_split_2 and sun.directional_shadow_split_2 < sun.directional_shadow_split_3 and sun.directional_shadow_split_3 < sun.directional_shadow_fade_start, "ordem das cascatas em " + hour)
			if hour != "interno":
				var lights := court.get_node("Luzes") as Lights
				var old_sky: Material = env.sky.sky_material
				lights._process(0.025)
				check(is_equal_approx(lights._sky_time, 0.025) and old_sky == env.sky.sky_material, "movimento separado da radiância")
			court.free()
	Gfx.shadows = 0
	var lens := Camera3D.new()
	add_child(lens)
	var planes := lens.get_frustum()
	check(Lights.contact_in_view(planes, Vector3(0,0,-5)), "contato central")
	check(Lights.contact_in_view(planes, Vector3(0,0,1.4)), "mergulho perto da lente")
	check(not Lights.contact_in_view(planes, Vector3(80,0,-5)), "contato fora da lateral")
	check(not Lights.contact_in_view(planes, Vector3(0,0,6)), "contato atrás da câmera")
	lens.free()


func _grass() -> void:
	var pitch := TeamSport.new()
	pitch.kind = "futebol"
	pitch.pitch = "campo"
	pitch.ev = Roster.event("fut_m")
	pitch.rng.seed = 178
	var state := pitch.rng.state
	add_child(pitch)
	Stage.sky(pitch, "tarde")
	var turf := Stage.ground(pitch, "grama", Vector2(84,121))
	CampoFutebol.gramado(turf, 178)
	var materials := CampoFutebol._tintas(turf)
	check(materials.size() == 3, "piso, cascas e folhas")
	for m: ShaderMaterial in materials:
		check(m.get_shader_parameter("match_area") == Vector2(34,52.5), "área de jogo")
		check(m.get_shader_parameter("field_noise") == Grass.field_noise(), "textura comum aos três níveis")
	var noise := Grass.field_noise()
	check(noise.get_size() == Vector2(256,256), "dimensão do mapa de vigor")
	check(state == pitch.rng.state, "semente da partida alterada pelo cenário")
	pitch.free()


func _people(hour: String, calm: bool) -> Vector3i:
	Hud.calm = calm
	var game := TeamSport.new()
	game.ev = Roster.event("fut_m")
	game.kind = "futebol"
	game.pitch = "campo"
	game.me = 0
	game.foe = 1
	game.people = [{"pais":"BRA","eu":true},{"pais":"ESP"}]
	game.rng.seed = 388
	var state := game.rng.state
	add_child(game)
	Stage.sky(game, hour)
	var seats := []
	for i in 1440:
		var p := Vector3((i % 72) * 0.55, (i / 72) * 0.42, -62.0 - (i / 72) * 0.82)
		seats.append(Transform3D(Basis.IDENTITY,p))
	Stage.crowd(game, seats)
	var count := Vector3i()
	for child in game.get_children():
		if child is MultiMeshInstance3D and child.material_override is ShaderMaterial:
			var m := child.material_override as ShaderMaterial
			match m.shader.resource_path.get_file():
				"crowd.gdshader":
					count.x += child.multimesh.instance_count
					check(m.get_shader_parameter("calm") == calm, "preferência da arquibancada")
				"bandeirinha.gdshader":
					count.y += child.multimesh.instance_count
					check(m.get_shader_parameter("calm") == calm, "preferência das bandeiras")
				"torcida_luz.gdshader":
					count.z += child.multimesh.instance_count
	var staff := Node3D.new()
	game.add_child(staff)
	Stage.staff(staff, Vector3.ZERO, Vector3.RIGHT * 126.0, Vector3.FORWARD)
	var batches := 0
	var people := 0
	for item in staff.get_children():
		if item is MultiMeshInstance3D:
			people += item.multimesh.instance_count
			batches += 1
	check(people == 13 and batches <= 8, "13 funcionários em até oito lotes")
	check(game.rng.state == state, "semente da partida alterada pela torcida")
	game.free()
	return count


func _ready() -> void:
	Save.dry = true
	Sport.draw_anim = true
	Gfx.apply(Gfx.ALTA)
	Stage.publico = 1.0
	Gfx.bounce = 0
	_paint()
	_light()
	_grass()
	var day := _people("dia",false)
	var night := _people("noite",false)
	var quiet := _people("noite",true)
	check(day.x > 0 and day.x == night.x and quiet.x == day.x, "ocupação da arquibancada")
	check(day.y > 0 and day.y == night.y and quiet.y == day.y, "quantidade de bandeiras")
	check(day.z == 0 and night.z > quiet.z and quiet.z > 0, "celulares, flashes e movimento reduzido")
	check(Gfx.level == Gfx.ALTA and is_equal_approx(Gfx.scale,1.0) and Gfx.msaa_mode() == Viewport.MSAA_4X, "perfil Alto preservado")
	print("Luz e imagem 2.5 · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)
