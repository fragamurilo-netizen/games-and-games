extends Node
## Fotos da casa: --tool=reality/house_shot --out=DIR [--so=id1,id2] [--hora=12] [--q=alta] [--festa=1] [--evento=eliminacao] [--fps=1] [--viva=0.8]
## ids: "cima_dia", "cima_noite", "cima_tarde", "cima_x_z_dist" ou qualquer câmera fixa de casa.json. Sufixo "@21" muda a hora.

const Leave = preload("res://scripts/reality/leave.gd")
const Plan := preload("res://scripts/reality/sim/plan.gd")
const House := preload("res://scripts/reality/view/house.gd")
const FESTAS := {"neon": ["#ff2f8f", "#29c8ff", "#8a3cff", "#ffb02e"], "tropical": ["#ff7a1f", "#1fd08a", "#ffd23f", "#ff3f6e"]}


func _ready() -> void:
	var a := {"out": "user://casa", "so": "cima_dia,cima_noite", "hora": "13", "q": "alta", "festa": "", "evento": "", "fps": "", "clima": "", "giro": "-28", "iris": "1"}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and s.contains("="):
			a[s.substr(2).get_slice("=", 0)] = s.substr(s.find("=") + 1)
	DirAccess.make_dir_recursive_absolute(a.out)
	var t0 := Time.get_ticks_msec()
	var l: OfficeLayout = Plan.load_layout()
	var h := House.new()
	add_child(h)
	h.build(l)
	print("montagem: %d ms" % (Time.get_ticks_msec() - t0))
	var q: Dictionary = GraphicsQuality.levels()[a.q]
	GraphicsQuality.apply(get_viewport(), h, q)
	h.set_screen("NOITE DE\nFORMAÇÃO DO PAREDÃO" if a.evento == "eliminacao" else "", [0, 1, 2] if a.evento == "eliminacao" else [])
	for k in 3:
		h.set_face(k, ["Jussara", "Téo", "Marlene"][k])
	h.set_people(PackedVector3Array([Vector3(-90, 0, -90)]))   # ninguém perto: portas fechadas
	if a.festa != "":
		h.set_party({"nome": a.festa, "cores": FESTAS.get(a.festa, FESTAS.neon)}, true)
	if a.evento != "":
		h.set_event_light(a.evento)
	if a.has("viva"):      # --viva=0.8: casa em uso com esse nível de sujeira, como house_marks.gd desenha na temporada
		var mk := preload("res://scripts/reality/view/house_marks.gd").new()
		add_child(mk)
		var quer := {}
		for i in l.slots.size():
			var tg := str(l.slots[i].tag)
			var k: String = {"dormir": "cama", "dormir_lider": "cama", "comer": "prato", "bar": "copo"}.get(tg, "")
			if k != "" and i % 2 == 0:
				quer["%s%d" % [k, i]] = [k, mk._lugar(k, l.slots[i]), i]
		mk.mostrar(quer, l.furniture, float(a.viva), 0.7)
	if a.get("decor", "") != "":      # --decor=Orla: cenário da pasta Estudio (VIGIADOS_ESTUDIO)
		h.finishes.select(a.decor)
		h.finishes.focus("S", 512)
		while h.finishes.wanted.keys().any(func(k: String) -> bool: return not h.finishes.loaded.has(k) and not h.finishes.failed.has(k)):
			h.finishes.pump()
			OS.delay_msec(5)
		print("cenário %s: %d materiais, %d falhas" % [h.finishes.style, h.finishes.loaded.size(), h.finishes.failed.size()])
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 900.0
	if a.iris != "0":
		var at := CameraAttributesPractical.new()
		preload("res://scripts/reality/view/tv_camera.gd").iris(at)
		cam.attributes = at
	add_child(cam)
	cam.make_current()
	var pts := {}
	for c: Dictionary in h.camera_points():
		pts[c.id] = c
	var lista: Array = Array((a.so as String).split(",")) if a.so != "todas" else pts.keys()
	for id: String in lista:
		var nome := id
		var hora := float(a.hora)
		if id.contains("@"):
			hora = float(id.get_slice("@", 1))
			id = id.get_slice("@", 0)
		if id.begins_with("cima"):
			var p := id.split("_")
			var alvo := Vector3(22, 0, 18)
			var dist := 47.0
			if p.size() >= 4:
				alvo = Vector3(float(p[1]), 0, float(p[2]))
				dist = float(p[3])
			elif p.size() > 1:
				hora = {"dia": 11.0, "noite": 21.5, "tarde": 17.7}.get(p[1], hora)
			h.set_cutaway(true)
			cam.fov = 42
			var yaw := deg_to_rad(float(a.giro))
			var pit := deg_to_rad(-52.0)
			cam.position = alvo + Vector3(sin(yaw) * cos(pit), -sin(pit), cos(yaw) * cos(pit)) * dist
			cam.look_at(alvo)
			h.set_focus(alvo)
		elif id.begins_with("olho_"):      # olho_x_y_z_ax_ay_az_fov
			var o := id.split("_")
			h.set_cutaway(false)
			cam.fov = float(o[7])
			cam.position = Vector3(float(o[1]), float(o[2]), float(o[3]))
			cam.look_at(Vector3(float(o[4]), float(o[5]), float(o[6])))
			h.set_focus(cam.position)
		elif pts.has(id):
			var c: Dictionary = pts[id]
			h.set_cutaway(false)
			cam.fov = c.fov
			cam.position = c.pos
			cam.look_at(c.look)
			h.set_focus(c.look)
		else:
			print("câmera desconhecida: ", id)
			continue
		h.set_daylight(hora)
		if a.clima != "":
			var w: Dictionary = {"chuva": {"tipo": "chuva", "chuva": 0.8, "nuvem": 0.95, "nevoa": 0.0}, "neblina": {"tipo": "neblina", "chuva": 0.0, "nuvem": 0.6, "nevoa": 1.0}, "nublado": {"tipo": "nublado", "chuva": 0.0, "nuvem": 0.85, "nevoa": 0.0}}[a.clima]
			for i in 5:
				h.set_weather(w, 10.0)
		h.set_swimmers([Vector4(20.0, 28.3, 1.0, 0.0), Vector4(25.0, 30.5, 0.4, 2.0)])
		for i in (int(a.get("quadros", "32")) if a.evento == "" else 90):
			await get_tree().process_frame
		if a.fps != "":
			RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
			for i in int(a.fps) + 1:   # --fps=40 para medir tempo; 1 basta para contar chamadas
				await get_tree().process_frame
			var r := get_viewport().get_viewport_rid()
			print("%s: gpu %.2f ms, cpu %.2f ms, chamadas %d, primitivas %d" % [nome, RenderingServer.viewport_get_measured_render_time_gpu(r), RenderingServer.viewport_get_measured_render_time_cpu(r),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		var img := get_viewport().get_texture().get_image()
		img.save_jpg("%s/%s%s.jpg" % [a.out, nome.replace("@", "_h"), ("_" + a.festa if a.festa != "" else "") + ("_" + a.evento if a.evento != "" else "") + ("_" + a.clima if a.clima != "" else "")], 0.92)
		print("foto ", nome)
	Leave.close(get_tree())
