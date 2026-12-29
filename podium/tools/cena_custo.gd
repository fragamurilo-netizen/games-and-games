extends Node
## Quem pesa na imagem: esconde um grupo de cada vez (por sombreador) e mede quantos triângulos, chamadas e tempo de placa
## de vídeo saem do quadro, separados entre o que se vê e as sombras. O tempo sem placa de vídeo só serve para comparar.
## --grupos=prop,athlete mede só os sombreadores com esses nomes; --grupos=, mede só o total.
## bash tools/run.sh --foto cena_custo --ev=fut_m --q=3 --t=6 --min=20000 --tempo
var vp: RID


func _ready() -> void:
	var o := {"ev": "fut_m", "q": "3", "t": "6", "min": "20000"}
	for x: String in OS.get_cmdline_user_args():
		o[x.get_slice("=", 0).trim_prefix("--")] = x.get_slice("=", 1) if "=" in x else "1"
	vp = get_viewport().get_viewport_rid()
	Gfx.apply(int(o["q"]), 0, int(o.get("aa", 0)))
	RenderingServer.viewport_set_measure_render_time(vp, true)
	RenderingServer.render_loop_enabled = false
	Sport.draw_anim = true
	seed(420)
	var ev := Roster.event(str(o["ev"]))
	var hud := Hud.new()
	var s: Sport = load("res://scripts/sports/%s.gd" % ev["script"]).new()
	add_child(s)
	s.setup(ev, Roster.make(ev, "BRA", 1), hud, 78)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.bot_on = true
	for i in roundi(float(o["t"]) * 60.0):
		Ctl.poll()
		s.step(1.0 / 60.0)
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	var base := await _mede(3)
	print("TOTAL  visível %s   sombra %s   %.0f ms" % [_k(base[0], base[1]), _k(base[2], base[3]), base[4]])
	var g := {}
	_junta(self, g)
	var linhas: Array = []
	for k: String in g:
		var tris := 0
		for n: GeometryInstance3D in g[k]:
			tris += _tris(n)
		if o.has("grupos") and not Array(str(o["grupos"]).split(",")).any(func(q: String) -> bool: return q != "" and q in k):
			continue
		if tris < int(o["min"]) and not o.has("tempo"):
			continue
		for n: GeometryInstance3D in g[k]:
			n.visible = false
		var m := await _mede(1)
		for n: GeometryInstance3D in g[k]:
			n.visible = true
		linhas.append([base[0] - m[0] + base[2] - m[2], k, (g[k] as Array).size(), base[0] - m[0], base[1] - m[1], base[2] - m[2], base[3] - m[3], base[4] - m[4]])
	linhas.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for l: Array in linhas:
		print("%-34s %4d nós  visível %s   sombra %s   %.0f ms" % [l[1], l[2], _k(l[3], l[4]), _k(l[5], l[6]), l[7]])
	for l: Light3D in find_children("*", "Light3D", true, false):
		if l.visible:
			print("LUZ %s sombra=%s energia=%.2f" % [l.get_class(), l.shadow_enabled, l.light_energy])
	OS.kill(OS.get_process_id())


func _k(t: float, c: float) -> String:
	return "%7.0f mil tri %4d ch" % [t / 1000.0, int(c)]


func _mede(quadros: int) -> Array:
	for i in quadros + 1:
		await RenderingServer.frame_post_draw
	var V := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var S := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var P := RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
	var C := RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	return [RenderingServer.viewport_get_render_info(vp, V, P), RenderingServer.viewport_get_render_info(vp, V, C),
		RenderingServer.viewport_get_render_info(vp, S, P), RenderingServer.viewport_get_render_info(vp, S, C),
		RenderingServer.viewport_get_measured_render_time_gpu(vp)]


func _junta(n: Node, g: Dictionary) -> void:
	for f in n.get_children():
		if f is GeometryInstance3D and (f as GeometryInstance3D).is_visible_in_tree():
			var k := _nome(f)
			if not g.has(k):
				g[k] = []
			g[k].append(f)
		_junta(f, g)


func _nome(n: GeometryInstance3D) -> String:
	var m: Material = n.material_override
	if m == null and n is MeshInstance3D:
		m = (n as MeshInstance3D).get_active_material(0)
	elif m == null and n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null and (n as MultiMeshInstance3D).multimesh.mesh != null:
		m = (n as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0)
	var t := "Multi " if n is MultiMeshInstance3D else ""
	if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
		return t + (m as ShaderMaterial).shader.resource_path.get_file()
	return t + (m.get_class() if m != null else n.get_class())


func _tris(n: GeometryInstance3D) -> int:
	var me: Mesh = null
	var k := 1
	if n is MeshInstance3D:
		me = (n as MeshInstance3D).mesh
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
		me = (n as MultiMeshInstance3D).multimesh.mesh
		k = (n as MultiMeshInstance3D).multimesh.instance_count
	var t := 0
	if me is ArrayMesh:
		for i in me.get_surface_count():
			var x := (me as ArrayMesh).surface_get_array_index_len(i)
			t += (x if x > 0 else (me as ArrayMesh).surface_get_array_len(i)) / 3
	elif me != null:
		t = 1000
	return t * k
