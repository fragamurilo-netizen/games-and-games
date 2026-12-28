extends Node
## Fotografa uma árvore escaneada (glTF fora do projeto) de 8 lados e 2 alturas, para virar a planta de longe de Arvores.
## bash tools/run.sh --foto impostor_bake --gltf=/pasta/arvore.gltf --alfa=/pasta/folhas_alpha.jpg --malha=0 --lado=1536 --out=/tmp/imp
## Saem OUT_c_LADO_ALTURA.png (cor com sombra interna e recorte), OUT_n_... (normal da câmera) e OUT_d_... (profundidade), e OUT.txt com
## a altura e o tamanho do quadro. tools/content/pack_impostor.py junta tudo em assets/plantas.
const COD := "shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D alfa : filter_linear_mipmap;
uniform int modo = 0;
uniform vec3 meio;
uniform vec3 raio;
uniform float quadro = 1.0;
uniform float corte = 0.0;
varying vec3 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 t = texture(tex, UV);
	if (corte > 0.0 && texture(alfa, UV).r < corte) { discard; }
	if (modo == 0) {
		float r = length((p - meio) / raio);
		ALBEDO = t.rgb * mix(0.34, 1.0, smoothstep(0.25, 1.0, r));
	} else if (modo == 1) {
		vec3 n = normalize(NORMAL);
		ALBEDO = n * 0.5 + 0.5;
	} else {
		vec3 c = (VIEW_MATRIX * vec4(0.0, quadro * 0.5, 0.0, 1.0)).xyz;
		ALBEDO = vec3(clamp((VERTEX.z - c.z) / quadro + 0.5, 0.0, 1.0));
	}
}"


func _ready() -> void:
	var a := {"malha": "0", "lado": "1536", "out": "/tmp/imp"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(str(a["gltf"]), st) != OK:
		print("FALHOU ", a["gltf"])
		get_tree().quit(1)
		return
	var cena := doc.generate_scene(st)
	var ms: Array = cena.find_children("*", "MeshInstance3D", true, false)
	var mi: MeshInstance3D = ms[int(a["malha"])]
	var malha := mi.mesh
	var cx := mi.get_aabb()
	var lado := int(a["lado"])
	var sv := SubViewport.new()
	sv.size = Vector2i(lado, lado)
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sv.mesh_lod_threshold = 0.0
	add_child(sv)
	var m := MeshInstance3D.new()
	m.mesh = malha
	# o pé da árvore fica na origem; o tronco, no eixo
	m.position = Vector3(0, 0, 0)
	sv.add_child(m)
	var alt := cx.end.y
	var rx := maxf(maxf(absf(cx.position.x), absf(cx.end.x)), maxf(absf(cx.position.z), absf(cx.end.z)))
	var quadro := maxf(alt, rx * 2.0) * 1.03
	# as folhas do Poly Haven vêm com o recorte em arquivo separado: --alfa=/pasta/alpha.jpg
	var rec: Texture2D = null
	if a.has("alfa"):
		var im := Image.load_from_file(str(a["alfa"]))
		im.convert(Image.FORMAT_L8)
		im.generate_mipmaps()
		rec = ImageTexture.create_from_image(im)
	var mats: Array = []
	var sh := Shader.new()
	sh.code = COD
	for i in malha.get_surface_count():
		var o := malha.surface_get_material(i) as BaseMaterial3D
		var k := ShaderMaterial.new()
		k.shader = sh
		k.set_shader_parameter("tex", o.albedo_texture)
		if rec != null and o.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			k.set_shader_parameter("alfa", rec)
			k.set_shader_parameter("corte", 0.4)
		k.set_shader_parameter("meio", Vector3(cx.get_center().x, alt * 0.60, cx.get_center().z))
		k.set_shader_parameter("raio", Vector3(cx.size.x * 0.5, alt * 0.42, cx.size.z * 0.5))
		k.set_shader_parameter("quadro", quadro)
		m.set_surface_override_material(i, k)
		mats.append(k)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_CLEAR_COLOR
	sv.add_child(we)
	var c := Camera3D.new()
	sv.add_child(c)
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = quadro
	c.near = 0.05
	c.far = quadro * 6.0
	c.make_current()
	var foco := Vector3(0, quadro * 0.5, 0)
	for e in 2:
		var el := deg_to_rad([6.0, 38.0][e])
		for i in 8:
			var az := TAU * i / 8.0
			var d := Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))
			c.position = foco + d * quadro * 3.0
			c.look_at(foco)
			for q in 3:
				for k: ShaderMaterial in mats:
					k.set_shader_parameter("modo", q)
				sv.render_target_update_mode = SubViewport.UPDATE_ONCE
				await RenderingServer.frame_post_draw
				await get_tree().process_frame
				sv.get_texture().get_image().save_png("%s_%s_%d_%d.png" % [a["out"], ["c", "n", "d"][q], i, e])
	var f := FileAccess.open(str(a["out"]) + ".txt", FileAccess.WRITE)
	f.store_string("%f %f" % [alt, quadro])
	f.close()
	print("OK ", a["out"], " altura %.2f quadro %.2f" % [alt, quadro])
	OS.kill(OS.get_process_id())
