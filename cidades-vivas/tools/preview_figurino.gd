extends Node3D
## Os mesmos moradores em diferentes situações do dia. --out grava as fotos.
## O gerador, as roupas, a pose e o esqueleto vêm da partida.

const JOBS := ["padeiro", "policial", "professor", "salva_vidas"]
const TIMES := {"trabalho": 10, "casual": 14, "chuva": 16, "noite": 21}
var output := ""
var errors := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			output = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _run() -> void:
	var wardrobe = load("res://scripts/life/wardrobe.gd")
	if wardrobe == null or not wardrobe.can_instantiate():
		get_tree().quit(1)
		return
	var sim := SimWorld.new()
	sim.rng.seed = 7924
	for i in JOBS.size():
		var p: Person = sim._make_person("m" if i % 2 == 0 else "f", [41, 32, 58, 27][i], "", null, null)
		p.money = 650 + 170 * i
		sim._give_job(p, JOBS[i], i)
	var sky := SkyRig.new()
	sky.fixed_hour = 15.0
	add_child(sky)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(50, 50)
	floor_mesh.mesh = plane
	floor_mesh.material_override = Mats.surface("calcada")
	add_child(floor_mesh)
	var rig := CameraRig.new()
	add_child(rig)
	rig.focus = Vector3(0, 0.92, 0)
	rig.zoom = 3.45
	rig.pitch_deg = -18.0
	rig.yaw_deg = 7.0
	rig._apply(true)
	for occasion: String in TIMES:
		var group := Node3D.new()
		add_child(group)
		for i in sim.people.size():
			var p: Person = sim.people[i]
			var attrs: Dictionary = wardrobe.outfit(p, {"ocasiao": occasion, "dia": 2, "hora": float(TIMES[occasion]), "cidade": "porto_aurora"})
			for key in ["rosto", "altura", "idade", "pele", "sexo"]:
				if attrs.get(key) != p.looks.get(key):
					printerr("Identidade alterada · ", key, " · ", i)
					errors += 1
			var actor := HumanBuilder.instantiate(attrs)
			actor.position = Vector3((i - 1.5) * 1.13, 0, 0)
			actor.rotation.y = [0.43, 0.14, -0.13, -0.32][i]
			group.add_child(actor)
			var anim := HumanAnimator.new()
			anim.setup(actor.get_node("esqueleto"), actor.get_meta("j"), 17 * i)
			anim.set_pose("em_pe", 0.0)
			for j in 12:
				anim.update(1.0 / 30.0)
		if output != "":
			for j in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			if get_viewport().get_texture().get_image().save_png(output.path_join(occasion + ".png")) != OK:
				errors += 1
		print("Figurino · ", occasion, " · ", group.get_child_count(), " adultos")
		group.free()
	sim.free()
	get_tree().quit(1 if errors else 0)
