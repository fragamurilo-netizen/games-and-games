extends SceneTree
## godot --resolution 1600x900 --script res://tools/morphology_sheet.gd -- /tmp/corpo
## Enquadramento e luz fixos. Mesmas quatro fichas do ensaio original de forma.
## --four --pele inclui os perfis em três quartos com e sem película de suor.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const CAST := ["M77","F57","M120","M61"]
# Divisão, altura, peso habitual, idade, músculo e gordura no editor, envergadura.
const SAMPLES := [
	["F52",156,54.0,24,.68,.15,157], ["F57",175,60.0,28,.58,.18,180],
	["F61",162,66.0,31,.94,.17,164], ["F66",169,72.0,36,.54,.31,170],
	["M61",173,65.0,26,.70,.083,178], ["M77",170,84.0,33,.80,.16,174],
	["M93",188,99.0,29,.94,.114,192], ["M120",184,118.0,38,.51,.32,190]
]
var _painted := false
var out: String
var cam: Camera3D
var world := GameWorld.new()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var opts := OS.get_cmdline_user_args()
	out = opts[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_2X
	AppSettings.fight_quality = 2
	OS.low_processor_usage_mode = false
	var we := WorldEnvironment.new()
	root.add_child(we)
	for source: Array in [[Vector3(-42,38,2),1.29,Color(1,.957,.889)], [Vector3(-21,-140,0),.84,Color(.781,.875,1.)], [Vector3(-16,-48,0),.285,Color(.914,.941,1.)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = source[0]
		sun.light_energy = source[1]
		sun.light_color = source[2]
		root.add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(cam)
	we.environment = ArenaLight.environment(2, Color("#23262E"), Color("#617C91"))
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("#1a202c")
	await process_frame
	world.rng.seed = 21
	if not "--gray" in opts:
		await _group(-1)
	if not "--four" in opts:
		world.rng.seed = 1031
		await _group(0)
		await _group(4)
		if "--color" in opts:
			_painted = true
			world.rng.seed = 1031
			await _group(0)
			await _group(4)
	quit()


## A sonda de proporções mede os mesmos adultos da prancha, na mesma ordem.
static func sample_fighter(w: GameWorld, offset: int, i: int) -> Fighter:
	var gray := offset >= 0
	var row: Array = SAMPLES[offset+i] if gray else []
	var f := FighterGenerator.make(w,row[0] if gray else CAST[i],72.0,row[3] if gray else 28,false,"BRA")
	if gray:
		f.height_cm = row[1]
		f.natural_kg = row[2]
		f.reach_cm = row[6]
		f.look.ms = row[4]
		f.look.bf = row[5]
		VisualIdentity.sync(f)
	assert(w.age_of(f) >= 18)
	return f


static func sample_rig(w: GameWorld, f: Fighter, gray: bool, i: int) -> Rig2D:
	var r := Rig2D.from_fighter(w, f, 1.)
	r.kit_cut = "vale" if gray else ["vale","sunga","curto","vale"][i]
	r.kit_fabric = 3
	r.shorts = Color("#172237")
	r.trim = Color("#bb3741")
	if not gray and i == 3:
		r.face.muscle = .92
		r.face.body_fat = .084
	return r


func _group(offset: int) -> void:
	var gray := offset >= 0
	var models := Node3D.new()
	root.add_child(models)
	cam.position = Vector3(0., 4.13 if gray else 3.66, 16.)
	cam.size = 8.80 if gray else 8.12
	var gap := cam.size * float(root.size.x) / float(root.size.y) / 4.0
	var bodies: Array[Human3D] = []
	for i in 4:
		var f := sample_fighter(world, offset, i)
		var r := sample_rig(world, f, gray, i)
		var real_height := r.height_k
		r.height_k = 1.
		var holder := Node3D.new()
		models.add_child(holder)
		holder.position.x = gap * (i - 1.5)
		if gray:
			holder.scale = Vector3.ONE * real_height
		var b := Human3D.make(r,holder)
		bodies.append(b)
		Studio._stand(b,r,null if gray and not _painted else HumanLocks.make(r,holder))
		if gray and not _painted:
			_clay(holder)
		var d := HumanData.get_one()
		var kg := HumanFit.kilos(d,b.shape_pos,float(r.face.body_fat), float(r.face.stature_cm))
		var widths := HumanFit.widths(d,b.shape_pos,b.shape_joints,1.0)
		print(f.division, " ", f.height_cm, " cm, ", r.face.weight_kg, " kg, musc=",r.face.muscle," gordura=",r.face.body_fat, " volume em kg=",snappedf(kg,.1), " larguras=",widths)
	for name: String in ["frente","perfil","costas"]:
		for node: Node3D in models.get_children():
			node.rotation_degrees.y = {"frente":-90.0, "perfil":0.0, "costas":90.0}[name]
		var prefix := ("cor%d-" if _painted else "cinza%d-") % offset if gray else ""
		await _capture(prefix + name)
	if not gray and "--pele" in OS.get_cmdline_user_args():
		await _skin(models,bodies)
	models.queue_free()
	await process_frame


func _capture(file: String) -> void:
	for tick in 3:
		await process_frame
	var path := out.path_join(file + ".png")
	if root.get_texture().get_image().save_png(path) != OK:
		push_error(path)
	print(path)


func _skin(models: Node3D, bodies: Array[Human3D]) -> void:
	cam.position = Vector3(0., 6.05, 16.)
	cam.size = 3.56
	var gap := cam.size * float(root.size.x) / float(root.size.y) / 2.0
	for pair in 2:
		for i in bodies.size():
			var holder := models.get_child(i) as Node3D
			holder.visible = (i >> 1) == pair
			holder.position.x = gap * (float(i % 2) - .5)
			holder.rotation_degrees.y = -63. if i % 2 == 0 else -110.
		for wet in [0., .82]:
			for b in bodies:
				b.surface.set_shader_parameter("wet",Vector4(wet,.81,0.,0.))
			await _capture(("suor" if wet > 0. else "seco") + str(pair))


# Usa o recorte da roupa e a deformação dos materiais originais. Substituir
# tudo por StandardMaterial exibiria a malha inteira da camisa de entrada.
var _variants := {}


func _clay(node: Node) -> void:
	if node is MeshInstance3D:
		var source := node.material_override as ShaderMaterial
		if source != null and source.shader == HumanDress.HAIR:
			node.visible = false
		elif source != null and source.shader in [HumanDress.SKIN, HumanDress.CLOTH, HumanDress.GLOVE]:
			if not _variants.has(source.shader):
				var shader := Shader.new()
				var code := source.shader.code
				for include: String in ["human_head","skin_flow","contact_light"]:
					var path := "res://scripts/ui/fight2d/" + include + ".gdshaderinc"
					code = code.replace('#include "' + include + '.gdshaderinc"', FileAccess.get_file_as_string(path))
				var end := code.find("\n}",code.find("void fragment()"))
				assert(end > 0)
				var value := ".21" if source.shader != HumanDress.SKIN else ".47"
				shader.code = code.left(end) + "\n ALBEDO = vec3(" + value + "); EMISSION = vec3(0.); NORMAL = normalize(NORMAL); SPECULAR = .15; ROUGHNESS = .94; AO = 1.;\n}"
				_variants[source.shader] = shader
			var plain := ShaderMaterial.new()
			plain.shader = _variants[source.shader]
			for param: Dictionary in source.shader.get_shader_uniform_list():
				var value: Variant = source.get_shader_parameter(param.name)
				if value != null:
					plain.set_shader_parameter(param.name, value)
			node.material_override = plain
		else:
			var material := StandardMaterial3D.new()
			material.albedo_color = Color("#b6b6b6")
			material.roughness = .95
			node.material_override = material
	for child in node.get_children():
		_clay(child)
