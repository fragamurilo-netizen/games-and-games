extends Node
## Quadros do levantar do chão (de costas e de bruços), lado a lado, para conferir as poses.
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=getup_shots --out=/tmp/levantar

var _out := "/tmp/levantar"
const LOOKS := {"altura": 1.76, "sexo": "m", "idade": 34, "peso": 0.4, "musculo": 0.5, "pele": "#c68a63",
	"cabelo": "curto", "cabelo_cor": "#1b1410", "blusa": "camiseta", "cor_blusa": "#c0392b",
	"calca": "calca_jeans", "cor_calca": "#2c3e50", "cor_calcado": "#ecf0f1"}
const STEPS := 7


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = 15.0
	world.add_child(sky)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = Mats.surface("calcada")
	world.add_child(ground)
	var rows := {"levantar_costas": 0.0, "levantar_brucos": -2.6}
	var anims: Array = []
	for pose: String in rows:
		for i in STEPS:
			var n := HumanBuilder.instantiate(LOOKS)
			n.position = Vector3(float(i) * 1.6 - 4.8, 0, rows[pose])
			n.rotation.y = PI * 0.5
			world.add_child(n)
			var an := HumanAnimator.new()
			an.setup(n.get_node("esqueleto"), n.get_meta("j"), 7)
			an.set_pose(pose, 0.01)
			an.update(0.02)
			an.pose_t = HumanAnimator.GETUP_TIME * float(i) / float(STEPS - 1)
			an.update(0.0)
			anims.append(an)
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.focus = Vector3(0, 0.5, -1.3)
	rig.zoom = 8.0
	rig.yaw_deg = 0.0
	rig._apply(true)
	await _shot("%s/quadros.png" % _out)
	rig.yaw_deg = 60.0
	rig._apply(true)
	await _shot("%s/quadros_lado.png" % _out)
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	print("foto: ", path)
