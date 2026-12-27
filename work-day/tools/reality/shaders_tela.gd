extends SceneTree

## Desenha cada material num quadro pequeno: erro que só a placa de vídeo acusa não aparece nos testes sem tela.
## Uso (na pasta work-day): xvfb-run -a godot --path . --rendering-driver vulkan --script tools/reality/shaders_tela.gd
func _init() -> void:
	run.call_deferred()
func run() -> void:
	var cam := Camera3D.new(); root.add_child(cam); cam.position.z = 3
	for f in DirAccess.get_files_at("res://assets/shaders"):
		if not f.ends_with(".gdshader"): continue
		var s: Shader = load("res://assets/shaders/" + f)
		if s == null or s.get_mode() != Shader.MODE_SPATIAL: continue
		printerr("## ", f)
		var m := MeshInstance3D.new(); m.mesh = QuadMesh.new()
		var mat := ShaderMaterial.new(); mat.shader = s; m.material_override = mat
		root.add_child(m)
		for i in 3: await process_frame
		m.queue_free()
	quit()
