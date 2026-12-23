extends Node
## Tiras de quadros dos movimentos, para conferir o visual. Cada linha é um clipe (ou uma pose do
## HumanAnimator, com --poses) e cada coluna um instante dele.
## Pose: nome[:velocidade[:gesto, trabalho, carregando, senta, levanta ou acorda]].
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=preview_movimentos \
##   --clipes=walk,jog [--poses=em_pe,celular] [--giro=35] [--n=8] --out=/tmp/mov.png

const LOOKS := preload("res://tools/preview_people.gd").PEOPLE

var _args := {"out": "/tmp/mov.png", "giro": "35", "n": "8", "clipes": "", "poses": "", "passo": "0.4", "vel": "0"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			_args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.66, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.environment.ambient_light_energy = 0.6
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 40, 0)
	world.add_child(sun)
	var rows: Array = []
	for c in String(_args["clipes"]).split(",", false):
		rows.append(["clipe", c])
	for p in String(_args["poses"]).split(",", false):
		rows.append(["pose", p])
	var cols := int(_args["n"])
	var pieces: Array = []
	for r in rows.size():
		var look: Dictionary = LOOKS[[0, 1, 4, 9][r % 4]]
		var proto := HumanBuilder.instantiate(look)
		for c in cols:
			var body: Node3D = proto if c == cols - 1 else proto.duplicate()
			world.add_child(body)
			body.position = Vector3(c * 1.5, -r * 2.3, 0)
			body.rotation_degrees.y = float(_args["giro"])
			var an := HumanAnimator.new()
			an.setup(body.get_node("esqueleto"), proto.get_meta("j"), 37 * r)
			if rows[r][0] == "clipe":
				var clip := MotionClips.clip(rows[r][1])
				an.show_clip(clip, clip.length * c / cols)
			else:
				var spec: PackedStringArray = String(rows[r][1]).split(":")
				an.working = "trabalho" in spec
				an.carrying = "carregando" in spec
				if "senta" in spec:
					an.update(0.05)
				if "levanta" in spec or "acorda" in spec:
					an.set_pose("dormir" if "acorda" in spec else "sentado", 0.01)
					an.update(0.05)
				an.set_pose(spec[0], 0.2 if "senta" in spec else 0.01)
				if spec.size() > 1:
					an.speed = float(spec[1])
				if spec.size() > 2 and not spec[2] in ["trabalho", "carregando", "senta", "levanta", "acorda"]:
					an.update(0.1)
					an.play_action(spec[2])
				for k in int(c * float(_args["passo"]) * 30.0) + 2:
					an.update(1.0 / 30.0)
			var floor_m := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(1.4, 0.02, 1.0)
			floor_m.mesh = box
			floor_m.position = body.position + Vector3(0, -0.01, 0)
			world.add_child(floor_m)
		var tag := Label3D.new()
		tag.text = rows[r][1]
		tag.font_size = 40
		tag.position = Vector3(-0.4, -r * 2.3 + 1.95, 0.6)
		tag.modulate = Color.BLACK
		tag.outline_size = 0
		world.add_child(tag)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = rows.size() * 2.3 + 0.1
	cam.far = 60.0
	cam.position = Vector3((cols - 1) * 0.75, -(rows.size() - 1) * 1.15 + 0.95, 20)
	world.add_child(cam)
	cam.rotation_degrees.x = -4
	cam.position.y += 1.4
	cam.make_current()
	for i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(_args["out"])
	print("foto: ", _args["out"])
	get_tree().quit()
