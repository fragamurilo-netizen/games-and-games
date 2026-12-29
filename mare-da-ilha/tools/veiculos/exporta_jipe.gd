extends Node
## Tira o jipe do Cidades Vivas e grava uma malha só com os materiais já convertidos.
## Rode numa CÓPIA daquele jogo, para não mexer nele (veja tools/veiculos/exporta.sh):
##   godot --headless --path COPIA res://exporta_jipe.tscn -- --out=/caminho/assets/veiculos


func _ready() -> void:
	var out := "/tmp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
	var def: Dictionary = DB.vehicles["jipe_ilha"].duplicate(true)
	def["placa"] = ""
	# a pintura sai branca: a cor de cada jipe entra no jogo
	var p := VehicleBuilder.build(def, Color(1, 1, 1))
	var rodas := []
	for w: Node3D in p.wheels:
		rodas.append(_ate(w, p.root))
	print("rodas ", rodas, " raio ", p.wheel_r, " motorista ", p.seat_driver, " lugares ", p.seats)
	var corpo := _junta(p.root, p.wheels)
	var roda := _junta(p.wheels[0], [])
	print("corpo ", corpo.get_aabb(), " superfícies ", corpo.get_surface_count())
	for i in corpo.get_surface_count():
		print("  ", corpo.surface_get_name(i), " ", corpo.surface_get_array_len(i))
	ResourceSaver.save(corpo, out + "/jipe_corpo.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(roda, out + "/jipe_roda.res", ResourceSaver.FLAG_COMPRESS)
	get_tree().quit()


static func _ate(n: Node3D, raiz: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var x: Node = n
	while x != raiz and x is Node3D:
		t = (x as Node3D).transform * t
		x = x.get_parent()
	return t


func _junta(raiz: Node3D, pula: Array) -> ArrayMesh:
	var st := {}
	var fila: Array[Node] = [raiz]
	while not fila.is_empty():
		var n: Node = fila.pop_back()
		if n in pula:
			continue
		fila.append_array(n.get_children())
		if n is Label3D or not n is MeshInstance3D or not (n as MeshInstance3D).visible:
			continue
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			var k := _nome(m)
			if not st.has(k):
				st[k] = SurfaceTool.new()
			# a cor do material vai para o vértice, para juntar tudo o que tem o mesmo acabamento
			var ar := mi.mesh.surface_get_arrays(i)
			var nv: int = (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var co := PackedColorArray(); co.resize(nv)
			var velha: Variant = ar[Mesh.ARRAY_COLOR]
			var base := (m as StandardMaterial3D).albedo_color.srgb_to_linear() if m is StandardMaterial3D and not (m as StandardMaterial3D).vertex_color_use_as_albedo else Color.WHITE
			for j in nv:
				co[j] = base * ((velha as PackedColorArray)[j].srgb_to_linear() if velha != null and m is StandardMaterial3D and (m as StandardMaterial3D).vertex_color_use_as_albedo else Color.WHITE)
				co[j].a = 1.0
			ar[Mesh.ARRAY_COLOR] = co
			for q: int in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
				ar[q] = null
			var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
			(st[k] as SurfaceTool).append_from(am, 0, _ate(mi, raiz))
	var out := ArrayMesh.new()
	for k: String in st:
		(st[k] as SurfaceTool).index()
		(st[k] as SurfaceTool).commit(out)
		out.surface_set_name(out.get_surface_count() - 1, k)
	return out


func _nome(m: Material) -> String:
	if m == Mats.car_paint():
		return "pintura"
	if m is ShaderMaterial:
		return "vidro" if str((m as ShaderMaterial).shader.resource_path).contains("glass") else "fosco"
	if m is StandardMaterial3D:
		var s := m as StandardMaterial3D
		if s.emission_enabled:
			return "freio" if s.emission.r > s.emission.g * 3.0 else "farol"
		if s.metallic > 0.5:
			return "metal"
		return "brilho" if s.roughness < 0.45 else "fosco"
	return "fosco"
