extends Node
## Mede o que pesa no jogo, com números que valem em qualquer máquina (triângulos, chamadas, memória) e tempos de processador.
## Sem placa de vídeo NÃO existe FPS que valha: o quadro do jogo se mede no PC, com F3 ou em Opções > Testar desempenho.
##   godot --headless --path . -- --tool=reality/medir_test --parte=montagem      casa, malhas e corpos (sem tela)
##   godot --headless --path . -- --tool=reality/medir_test --parte=texturas      imagens importadas: lado, formato, bytes
##   foto_rapida.sh ... medir_test SAIDA 900 --parte=cameras --part=20 --niveis=baixa,alta --cameras=8      chamadas e triângulos
const Leave = preload("res://scripts/reality/leave.gd")
const Plan = preload("res://scripts/reality/sim/plan.gd")
const House = preload("res://scripts/reality/view/house.gd")
const Avatar = preload("res://scripts/reality/view/avatar.gd")
const Season = preload("res://scripts/reality/sim/season.gd")
const LARGURA := 1920.0              # a escolha de malha simples depende da largura; imita 1080p numa tela pequena


func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func _ready() -> void:
	match arg("parte", "montagem"):
		"montagem": _montagem()
		"texturas": _texturas()
		"cameras": await _cameras()
	await Leave.close(get_tree())


static func pesar(m: Mesh) -> Dictionary:
	## Triângulos cheios, triângulos do nível mais simples, superfícies e memória aproximada da malha.
	var r := {"tri": 0, "min": 0, "sup": 0, "kb": 0.0}
	for i in m.get_surface_count():
		var d: Dictionary = RenderingServer.mesh_get_surface(m.get_rid(), i) if m is ArrayMesh else {}
		var t := 0
		var menor := 0
		if d.is_empty():
			t = (m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			menor = t
		else:
			t = int(d.get("index_count", 0)) / 3 if int(d.get("index_count", 0)) > 0 else int(d["vertex_count"]) / 3
			menor = t
			var larga := 2 if int(d["vertex_count"]) <= 65536 else 4
			for l: Dictionary in d.get("lods", []):
				menor = mini(menor, (l["index_data"] as PackedByteArray).size() / larga / 3)
				r["kb"] += (l["index_data"] as PackedByteArray).size() / 1024.0
			for k: String in ["vertex_data", "attribute_data", "skin_data", "index_data"]:
				r["kb"] += (d.get(k, PackedByteArray()) as PackedByteArray).size() / 1024.0
		r["tri"] += t
		r["min"] += menor
		r["sup"] += 1
	return r


## Memória do programa e o que dela é do jogo: imagens e malhas no motor. O resto, sem placa de vídeo, é o desenho por processador.
static func memoria(rotulo: String) -> void:
	var saida: Array = []
	OS.execute("grep", ["VmRSS", "/proc/%d/status" % OS.get_process_id()], saida)
	var prog := 0.0
	for s: String in saida:
		prog = float(s.replace("VmRSS:", "").strip_edges().get_slice(" ", 0)) / 1024.0
	var programas := 0
	for k: int in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		programas += int(Performance.get_monitor(k as Performance.Monitor))
	print("%-42s programa %6.0f MB | vídeo %5.0f MB, texturas %5.0f MB, malhas %5.0f MB | %d programas de desenho" % [rotulo, prog, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, programas])


func _montagem() -> void:
	var t0 := Time.get_ticks_msec()
	var h := House.new()
	add_child(h)
	h.build(Plan.load_layout())
	print("casa montada em %d ms" % (Time.get_ticks_msec() - t0))
	var linhas: Array = []
	var soma := {"tri": 0, "min": 0, "sup": 0, "kb": 0.0}
	var vistas := {}
	var mats := {}
	var nos := 0
	for n: Node in h.find_children("*", "GeometryInstance3D", true, false):
		var m: Mesh = null
		var copias := 1
		if n is MeshInstance3D:
			m = (n as MeshInstance3D).mesh
		elif n is MultiMeshInstance3D:
			m = (n as MultiMeshInstance3D).multimesh.mesh
			copias = (n as MultiMeshInstance3D).multimesh.instance_count
		if m == null:
			continue
		nos += 1
		var p := pesar(m)
		for i in m.get_surface_count():
			mats[m.surface_get_material(i)] = 1
		soma["tri"] += p["tri"] * copias
		soma["min"] += p["min"] * copias
		soma["sup"] += p["sup"]
		if not vistas.has(m.get_rid()):
			vistas[m.get_rid()] = 1
			soma["kb"] += p["kb"]
		linhas.append([p["tri"] * copias, str(n.name), copias, p])
	linhas.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("casa: %d malhas, %d superfícies, %d materiais, %d triângulos (%d no nível mais simples), %.1f MB" % [nos, soma["sup"], mats.size(), soma["tri"], soma["min"], soma["kb"] / 1024.0])
	for l: Array in linhas.slice(0, 22):
		print("  %8d tri  mín %8d  %3d sup  %7.0f KB  x%-6d %s" % [l[0], int(l[3]["min"]) * int(l[2]), l[3]["sup"], l[3]["kb"], l[2], l[1]])
	var s := Season.new()
	s.create({"participantes": int(arg("part", "20"))}, int(arg("seed", "7")))
	var m0 := OS.get_static_memory_usage()
	HumanBuilder.warm_up()
	Avatar.Body.available()
	print("dados de corpo carregados: %.0f MB" % ((OS.get_static_memory_usage() - m0) / 1048576.0))
	m0 = OS.get_static_memory_usage()
	var tb: Array = []
	var tf: Array = []
	var tris: Array = []
	var kbs := 0.0
	var ex := ""
	for p: RefCounted in s.cast:
		var a := Time.get_ticks_usec()
		var j := Avatar.Job.new()
		j.looks = Avatar.Wardrobe.outfit(p.looks, hash(p.nome), "casual")
		j._run()
		var b := Time.get_ticks_usec()
		var no := HumanBuilder.assemble(j.take())
		add_child(no)
		var c := Time.get_ticks_usec()
		tb.append((b - a) / 1000.0)
		tf.append((c - b) / 1000.0)
		var m: Mesh = (no.get_node("esqueleto/malha") as MeshInstance3D).mesh
		var x := pesar(m)
		tris.append(x["tri"])
		kbs += x["kb"]
		if tris.size() <= 3:
			for i in m.get_surface_count():
				var um: Dictionary = RenderingServer.mesh_get_surface(m.get_rid(), i)
				ex += "  %s sup %d: %d vért, %d tri, níveis %s\n" % [p.apelido, i, um["vertex_count"], int(um["index_count"]) / 3, (um.get("lods", []) as Array).map(func(l: Dictionary) -> String: return "%d@%.4f" % [(l["index_data"] as PackedByteArray).size() / (2 if int(um["vertex_count"]) <= 65536 else 4) / 3, l["edge_length"]])]
	print("%d corpos na memória do programa (sem tela, conta também as malhas): %.0f MB" % [tris.size(), (OS.get_static_memory_usage() - m0) / 1048576.0])
	tb.sort()
	tf.sort()
	tris.sort()
	print("corpo (linha de fundo): meio %.0f ms, pior %.0f ms; troca na linha principal: meio %.1f ms, pior %.1f ms" % [tb[tb.size() / 2], tb[-1], tf[tf.size() / 2], tf[-1]])
	print("corpo: %d a %d triângulos, meio %d; %d pessoas somam %.1f MB de malha" % [tris[0], tris[-1], tris[tris.size() / 2], tris.size(), kbs / 1024.0])
	print(ex)


func _texturas() -> void:
	var l: Array = []
	var total := 0
	var fila: Array = ["res://assets"]
	while not fila.is_empty():
		var d: String = fila.pop_back()
		for x in DirAccess.get_directories_at(d):
			fila.append(d + "/" + x)
		for f in DirAccess.get_files_at(d):
			f = f.trim_suffix(".import").trim_suffix(".remap")
			if f.get_extension() not in ["png", "jpg", "jpeg", "webp", "svg", "hdr", "exr"]:
				continue
			var t := load(d + "/" + f) as Texture2D
			if t == null:
				continue
			var i := t.get_image()
			if i == null:
				continue
			var linha := [i.get_data_size(), "%s/%s" % [d.trim_prefix("res://assets/"), f], "%dx%d" % [i.get_width(), i.get_height()], str(ClassDB.class_get_enum_constants("Image", "Format")[i.get_format()]).trim_prefix("FORMAT_"), i.has_mipmaps()]
			if not l.has(linha):
				l.append(linha)
				total += i.get_data_size()
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var formatos := {}
	for x: Array in l:
		var k := "%s%s" % [x[3], "" if x[4] else " sem mipmap"]
		formatos[k] = [int(formatos.get(k, [0, 0])[0]) + 1, int(formatos.get(k, [0, 0])[1]) + int(x[0]) / 1024]
	print("%d imagens, %.1f MB se tudo carregar. Por formato [quantas, KB]: %s" % [l.size(), total / 1048576.0, formatos])
	for x: Array in l.slice(0, int(arg("top", "30"))):
		print("  %7.0f KB  %-10s %-8s %s %s" % [int(x[0]) / 1024.0, x[2], x[3], "mip" if x[4] else "SEM MIPMAP", x[1]])


func _cameras() -> void:
	memoria("janela aberta")
	# --efeitos=0 mede chamadas e triângulos sem os efeitos de tela: cada efeito pede programas de desenho a mais, e
	# sem placa de vídeo cada programa ocupa uns 20 MB (com 20 pessoas, o nível Alto inteiro passa de 13 GB aqui).
	var crus := arg("efeitos", "1") == "0"
	GraphicsQuality.set_level("baixa" if crus else arg("niveis", "alta").get_slice(",", 0))
	var g: Node = load("res://scripts/reality/game.gd").new()
	add_child(g)
	memoria("casa montada")
	g.skip_budget = 400000
	var part := int(arg("part", "20"))
	var vp := get_viewport()
	RenderingServer.render_loop_enabled = false        # nada de desenhar enquanto a casa se arruma
	if part > 0:
		g.begin({"modo": "espectador", "seed": int(arg("seed", "7")), "regras": {"participantes": part, "dias": 90}, "jogador": -1})
		while not g.avatars.values().all(func(a: Node3D) -> bool: return a.ready_body()):
			await get_tree().process_frame
		g.skip_to = float(arg("hora", "2.55")) * 1440.0
		while g.skip_to > 0.0 or not g.s.prompt.is_empty() or g.hud.cer.visible:
			if g.hud.cer.visible:
				g.hud.cer._end()
			await get_tree().process_frame
		g.speed = 1
		for i in 20:
			await get_tree().process_frame
		g.set_process(false)
		g.hud.visible = false
		g.cam.process_mode = Node.PROCESS_MODE_DISABLED
	g.house.set_cutaway(false)
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 900.0
	add_child(cam)
	cam.make_current()
	RenderingServer.render_loop_enabled = true
	memoria("cena pronta, antes do primeiro desenho")
	for i in 3:
		await RenderingServer.frame_post_draw
		memoria("desenho %d no nível de abertura" % (i + 1))
	var pts: Array = g.house.camera_points()
	var quer := arg("cameras", "8")
	if quer.is_valid_int():
		var passo := maxf(1.0, float(pts.size()) / int(quer))
		pts = range(mini(int(quer), pts.size())).map(func(i: int) -> Dictionary: return pts[int(i * passo)])
	else:
		pts = pts.filter(func(c: Dictionary) -> bool: return str(c.id) in quer.split(","))
	var r := vp.get_viewport_rid()
	print("nível       câmera              objetos  chamadas  triângulos | sombra: chamadas  triângulos")
	for q: String in arg("niveis", "alta").split(","):
		var nivel: Dictionary = (GraphicsQuality.levels()[q] as Dictionary).duplicate()
		if crus:
			nivel.merge({"aa": "fxaa", "escala": 0.67, "ssao": false, "ssil": false, "ssr": false, "glow": false, "volumetrico": false, "luz_global": false, "reflexo_salao": false}, true)
		GraphicsQuality.apply(vp, g.house, nivel)
		Avatar.lod_m = nivel["npc_lod_m"]
		vp.mesh_lod_threshold *= vp.get_visible_rect().size.x / LARGURA if vp.get_window().content_scale_mode == Window.CONTENT_SCALE_MODE_DISABLED else float(vp.get_window().size.x) / LARGURA
		var med := [0, 0, 0, 0]
		for c: Dictionary in pts:
			cam.fov = c.fov
			cam.position = c.pos
			cam.look_at(c.look)
			g.house.set_focus(c.look)
			for i in int(arg("quadros", "4")):
				await RenderingServer.frame_post_draw
			var v := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
			var w := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
			var n := [RenderingServer.viewport_get_render_info(r, v, 2), RenderingServer.viewport_get_render_info(r, v, 1), RenderingServer.viewport_get_render_info(r, w, 2), RenderingServer.viewport_get_render_info(r, w, 1)]
			print("%-11s %-20s %6d  %8d  %10d | %8d  %10d" % [q, c.id, RenderingServer.viewport_get_render_info(r, v, 0), n[0], n[1], n[2], n[3]])
			for i in 4:
				med[i] += n[i]
			if arg("partes", "0") == "1":
				await _partes(g, r, n)
		print("%-11s MÉDIA                        %8d  %10d | %8d  %10d   vídeo %.0f MB, texturas %.0f MB, malhas %.0f MB" % [q, med[0] / pts.size(), med[1] / pts.size(), med[2] / pts.size(), med[3] / pts.size(),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0])


## Quem pesa no quadro: esconde um grupo de cada vez e mostra quanto caiu.
func _partes(g: Node, r: RID, cheio: Array) -> void:
	var grupos := {"pessoas": g.avatars.values()}
	for n: Node in g.house.get_children():
		if n is GeometryInstance3D and n.visible:
			var k := str(n.name).get_slice("_", 0).trim_prefix("@").get_slice("@", 0)
			if not grupos.has(k):
				grupos[k] = []
			grupos[k].append(n)
	var linhas: Array = []
	for k: String in grupos:
		var vis: Array = (grupos[k] as Array).filter(func(x: Node3D) -> bool: return x.visible)
		for x: Node3D in vis:
			x.visible = false
		for i in 2:
			await RenderingServer.frame_post_draw
		var l := [k, vis.size()]
		var j := 0
		for t: int in [0, 1]:
			for q: int in [2, 1]:
				l.append(int(cheio[j]) - RenderingServer.viewport_get_render_info(r, t as RenderingServer.ViewportRenderInfoType, q as RenderingServer.ViewportRenderInfo))
				j += 1
		linhas.append(l)
		for x: Node3D in vis:
			x.visible = true
	linhas.sort_custom(func(a: Array, b: Array) -> bool: return a[3] + a[5] > b[3] + b[5])
	for l: Array in linhas.slice(0, 16):
		print("    %-22s x%-4d %5d %9d | %5d %9d" % l)
