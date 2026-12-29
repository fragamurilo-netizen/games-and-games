extends Node3D
## Teste isolado de instâncias e materiais. Com Vulkan, também compara
## o recorte antecipado da grama ao mesmo quadro com todas as camadas.

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA ", label)


func _arrivals() -> void:
	TvCam.mode = 0
	TvCam.steady = false
	Hud.calm = false
	for pool: bool in [true, false]:
		var event := "swim" if pool else "race_track"
		var race: Node = load("res://scripts/sports/" + event + ".gd").new()
		var lens := TvCam.new()
		race.phase = "play"
		race.state = "prova" if pool else "corrida"
		race.me = 0
		race.run = [{"lane": 3, "s": 98.0, "done": -1.0, "lz": 0.0}, {"lane": 4, "s": 90.0, "done": -1.0, "lz": 0.0}]
		for frame in 60:
			lens.finish_line(race, 1.0 / 60.0, pool)
		check(lens._race_span < 0.94 and lens._race_offset.is_zero_approx(), event + " atleta isolado")
		race.run[1].s = 98.0
		for frame in 60:
			lens.finish_line(race, 1.0 / 60.0, pool)
		check(lens._race_span > 1.0 and lens._race_offset.z > 0.25, event + " rival na raia ao lado")
		Hud.calm = true
		lens.finish_line(race, 1.0 / 60.0, pool)
		check(lens._race_span == 1.0 and lens._race_offset.is_zero_approx(), event + " movimento reduzido")
		Hud.calm = false
		lens.free()
		race.free()


## A troca da câmera lateral pelo plano da cesta passa pela lente
## longa de TvCam. Verificar a transformação final, não só o pedido.
func _baskets() -> void:
	var old_height := TvCam.alto_k
	for id: String in ["basq_m", "basq_f", "b3_m", "b3_f"]:
		var court := Basket.new()
		court.ev = Roster.event(id)
		court.kind = str(court.ev.p.tipo)
		court._rules()
		court.HW = float(court.C.HW)
		court.HL = float(court.C.HL)
		court.phase = "play"
		court.live = true
		court.st = "cesta"
		var lens := TvCam.new()
		court.cam = lens
		lens.tele = float(Sport.TELE.get("basket", 1.5))
		lens.mao = 0.0
		add_child(lens)
		for side in 2:
			court.st = "cesta"
			var hoop := court.goal_of(side)
			court.shot = {"s": side, "enterrada": true}
			court.bp = hoop + Vector3.UP * Basket.RIM
			lens.sideline = true
			court._cams()
			lens.broadcast(court, 1.0 / 60.0)
			lens.step(1.0 / 60.0)
			var p := lens.position
			var label := "%s, lado %d" % [id, side]
			check(p.x > 0.0 and p.x < court.HW and p.y > Basket.RIM, "lente sobre a quadra " + label)
			check(p.z * hoop.z > 0.0 and absf(p.z) < absf(hoop.z) - 2.0, "à frente da tabela " + label)
			for height: float in [0.12, Basket.RIM, 4.0]:
				var local := lens.to_local(hoop + Vector3.UP * height)
				var span := -local.z * tan(deg_to_rad(lens.fov * 0.5))
				check(maxf(absf(local.x), absf(local.y)) < 0.95 * span, "bola e cesta no quadro " + label)
			# A TV sai da cesta por corte para a reposição. A prova
			# seguinte exercita a mola enquanto a bola cruza a quadra.
			court.st = "parada"
			var touch := court.HW + 0.65
			var board := court.HW + (2.2 if court.half else 2.8)
			var front := court.HW + (3.4 if court.half else 4.0)
			for altitude: float in [0.76, 1.0, 1.30]:
				TvCam.alto_k = altitude
				var clear := true
				lens.sideline = false
				for frame in 30:
					court.bp = Vector3(touch, 0.12, lerpf(hoop.z, 0.0, frame / 29.0))
					lens.broadcast(court, 1.0 / 60.0)
					lens.step(1.0 / 60.0)
					var eye := lens.position
					var slope := eye.y / maxf(eye.x - touch, 0.001)
					clear = clear and eye.x > touch and absf(eye.z) < court.HL - 3.5
					clear = clear and slope * (board - touch) > (2.6 if court.half else 3.1)
					clear = clear and slope * (front - touch) > 4.0
				check(clear, "lateral livre em %s, altura %.2f" % [label, altitude])
		lens.free()
		court.free()
	TvCam.alto_k = old_height


func _ready() -> void:
	_arrivals()
	_baskets()
	Sport.draw_anim = true
	Stage.publico = 1.0
	Gfx.apply(Gfx.ALTA)
	var team := TeamSport.new()
	team.people = [{"pais":"BRA","eu":true},{"pais":"FRA"},{"pais":"ESP"}]
	team.me = 0
	team.foe = 1
	team.kind = "futebol"
	team.pitch = "campo"
	add_child(team)
	Stage._dress(Stage.nations(team))
	var spans := {}
	for i in 40:
		var point := Vector3(2 * (i % 10) - 9, 1.5 + i / 10, -4)
		var width := 1.4 + i * 0.01
		spans[point] = width
		Stage._drapes.append([Transform3D(Basis.IDENTITY, point), width])
	Stage._flush_drapes(team, Stage.nations(team))
	check(team.get_child_count() == 2, "40 faixas em dois lotes")
	check(Stage._drapes.is_empty(), "fila consumida")
	var mats: Array = team.get_meta("visitor_flags", [])
	check(mats.size() == 1, "material visitante compartilhado")
	team.foe = 2
	Stage.football_stands(team)
	if mats.size() == 1:
		check(mats[0].get_shader_parameter("tex") == Stage.flag_tex("ESP"), "troca do adversário")
	var count := 0
	var draw := DisplayServer.get_name() != "headless"
	for child: Node in team.get_children():
		if child is MultiMeshInstance3D:
			var mm: MultiMesh = child.multimesh
			count += mm.instance_count
			if not draw:
				continue # O dispositivo nulo não armazena as transformações.
			for i in mm.instance_count:
				var t := mm.get_instance_transform(i)
				check(is_equal_approx(t.basis.x.length(), spans.get(t.origin, 0.0)), "largura preservada")
				spans.erase(t.origin)
	check(count == 40, "nenhuma faixa perdida")
	if draw:
		check(spans.is_empty(), "posições preservadas")
	var floor_mesh := Stage.ground(self, "grama", Vector2(240, 270), Vector3.ZERO, Grass.cut_options(0, {}))
	var shell := floor_mesh.get_child(0) as MultiMeshInstance3D
	var material := shell.material_override as ShaderMaterial
	check(material.get_shader_parameter("flat_patch") == true, "recorte só no plano")
	check(shell.extra_cull_margin >= 0.027, "margem para as folhas")
	material.set_shader_parameter("vento", 0.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 45
	cam.position = Vector3(0, 3, 9)
	cam.look_at(Vector3(0, 2, -4))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 2.8
	add_child(sun)
	var rain := Node3D.new()
	add_child(rain)
	FieldWeather._rain(rain, 1.0)
	check(rain.get_child_count() == 1, "chuva em lote único")
	if draw:
		RenderingServer.global_shader_parameter_set("stadium_rain", 1.0)
		for frame in 4:
			await RenderingServer.frame_post_draw
		RenderingServer.global_shader_parameter_set("stadium_rain", 0.0)
		rain.hide()
		team.hide()
		for height: float in [7.0, 26.0, 74.0]:
			cam.position = Vector3(0, height, height * 0.75)
			cam.look_at(Vector3.ZERO)
			material.set_shader_parameter("flat_patch", false)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var reference := get_viewport().get_texture().get_image()
			material.set_shader_parameter("flat_patch", true)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var result := get_viewport().get_texture().get_image()
			var metrics := reference.compute_image_metrics(result, false)
			print("Altura ", height, " m · ", metrics)
			check(metrics["mean"] < 0.001, "preserva as folhas visíveis")
	print("Visual 2.3 · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))
