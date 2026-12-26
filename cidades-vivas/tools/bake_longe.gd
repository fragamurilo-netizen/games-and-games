extends Node
## Desenha as árvores vistas de longe (assets/textures/natureza/longe.png) a partir das malhas de
## perto de Vegetation: 4 × 2 quadros de 256 px, com fundo transparente. Rodar de novo quando a
## vegetação mudar:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan -- --tool=bake_longe
## Cada quadro tem [largura em metros, [espécie, x, z, escala], ...]; a mesma ordem está em
## FarForest.FRAMES.

const SIDE := 256
const SCALE := 4             ## desenha maior e reduz: a folha vira tom, não serrilhado
const OUT := "res://assets/textures/natureza/longe.png"
const SCENES := [
	[21.0, [["mata_escura", -6.5, -5.0, 1.0], ["mata_alta", 0.8, -4.0, 1.0], ["mata_alta", 6.0, -5.0, 0.9], ["mata_media", -5.9, 0.0, 1.0], ["mata_escura", 5.4, 0.0, 0.85], ["mata_media", 0.0, 1.0, 0.92],
		["cipoal", -7.4, 4.0, 1.5], ["cipoal", -3.4, 4.5, 1.6], ["cipoal", 0.6, 4.0, 1.4], ["cipoal", 4.0, 4.6, 1.6], ["cipoal", 7.6, 4.0, 1.4]]],
	[21.0, [["mata_alta", -5.4, -5.0, 0.95], ["embauba", 0.2, -5.0, 1.05], ["mata_escura", 5.8, -4.0, 1.05], ["ipe_amarelo", -0.6, 0.0, 0.95], ["mata_media", 4.4, 1.0, 0.85], ["mata_media", -6.6, 1.0, 0.8],
		["cipoal", -7.0, 4.0, 1.4], ["cipoal", -3.6, 4.5, 1.6], ["cipoal", 1.4, 4.4, 1.6], ["cipoal", 5.0, 4.6, 1.5], ["cipoal", 7.8, 4.0, 1.4]]],
	[21.0, [["araucaria", -4.6, -4.0, 0.95], ["araucaria", 5.4, -3.0, 0.8], ["mata_escura", 0.4, -3.0, 1.0], ["mata_media", -7.0, 1.0, 0.9], ["mata_escura", 6.4, 1.0, 0.75], ["pinus", 2.4, -5.0, 0.95], ["mata_media", 1.2, 1.5, 0.8], ["mata_media", -2.8, 1.8, 0.8],
		["cipoal", -5.4, 4.0, 1.5], ["cipoal", -1.0, 4.4, 1.5], ["cipoal", 3.6, 4.4, 1.6], ["cipoal", 7.6, 4.0, 1.4]]],
	[21.0, [["eucalipto", -7.4, 0.0, 0.88], ["eucalipto", -5.0, -3.0, 0.94], ["eucalipto", -2.4, -1.0, 0.9], ["eucalipto", 0.2, 0.5, 0.95], ["eucalipto", 2.6, -3.0, 0.9], ["eucalipto", 5.0, -0.5, 0.94], ["eucalipto", 7.4, 0.4, 0.86]]],
	[14.0, [["mangue", -4.2, 0.0, 1.0], ["mangue", 0.2, -1.5, 1.1], ["mangue", 4.2, 0.4, 0.95], ["mangue", -1.8, 2.0, 0.85], ["mangue", 2.2, 2.4, 0.9]]],
	[11.0, [["mata_media", 0.0, 0.0, 1.0]]],
	[9.0, [["cerrado_torto", 0.0, 0.0, 1.0], ["arbusto_seco", 2.6, 1.2, 0.9], ["arbusto_seco", -2.8, 1.0, 0.7]]],
	[11.0, [["coqueiro", 0.0, 0.0, 0.95], ["arbusto", -2.0, 1.0, 0.8]]],
]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var veg := Vegetation.new()
	veg.load_defs()
	veg.build_meshes()
	var view := SubViewport.new()
	view.size = Vector2i(SIDE, SIDE) * SCALE
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.62
	view.add_child(env)
	# luz a pino: escurece o miolo e o pé da copa sem prender o quadro a uma hora do dia
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-78.0, 20.0, 0.0)
	sun.light_energy = 0.62
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	view.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(cam)
	var atlas := Image.create(SIDE * 4, SIDE * 2, false, Image.FORMAT_RGBA8)
	for i in SCENES.size():
		var wide: float = SCENES[i][0]
		var group := Node3D.new()
		view.add_child(group)
		for item: Array in SCENES[i][1]:
			var mi := MeshInstance3D.new()
			mi.mesh = veg.near.get(item[0], veg.meshes[item[0]])
			mi.position = Vector3(item[1], 0.0, item[2])
			mi.scale = Vector3.ONE * float(item[3])
			mi.rotation.y = i * 1.7 + float(item[1])
			group.add_child(mi)
		cam.size = wide
		cam.position = Vector3(0.0, wide * 0.5 - 0.3, 40.0)
		for f in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(_shrink(img), Rect2i(0, 0, SIDE, SIDE), Vector2i((i % 4) * SIDE, (i / 4) * SIDE))
		group.free()
	atlas.save_png(ProjectSettings.globalize_path(OUT))
	print("longe: ", OUT)
	get_tree().quit()


## Média ponderada pela cobertura; onde não há folha, a cor da folha vizinha (sem contorno escuro).
func _shrink(img: Image) -> Image:
	var src := img.get_data()
	var out := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var total := Vector3.ZERO
	var weight := 0.0
	var wide := SIDE * SCALE
	for y in SIDE:
		for x in SIDE:
			var c := Vector3.ZERO
			var a := 0.0
			for j in SCALE:
				for i in SCALE:
					var k := ((y * SCALE + j) * wide + x * SCALE + i) * 4
					var w := src[k + 3] / 255.0
					c += Vector3(src[k], src[k + 1], src[k + 2]) * w
					a += w
			total += c
			weight += a
			var n := c / maxf(a, 0.001) / 255.0
			out.set_pixel(x, y, Color(n.x, n.y, n.z, a / (SCALE * SCALE)))
	var mean := total / maxf(weight, 0.001) / 255.0
	for y in SIDE:
		for x in SIDE:
			var p := out.get_pixel(x, y)
			if p.a < 0.02:
				out.set_pixel(x, y, Color(mean.x, mean.y, mean.z, 0.0))
	return out
