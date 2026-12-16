extends Node
## Fotos das animações de multidão: dois passando de lado (ombro virado), encontrão de ombro e
## cambaleio de quem levou de alguém correndo.
## xvfb-run -a godot --path . --rendering-driver vulkan -- --tool=crowd_shots --out=/tmp/multidao

var _out := "/tmp/multidao"
const LOOK_A := {"altura": 1.78, "sexo": "m", "idade": 34, "peso": 0.35, "musculo": 0.6, "pele": "#c68a63", "cabelo": "curto", "cabelo_cor": "#1b1410", "blusa": "camiseta", "cor_blusa": "#c0392b", "calca": "calca_jeans", "cor_calca": "#2c3e50", "cor_calcado": "#ecf0f1"}
const LOOK_B := {"altura": 1.66, "sexo": "f", "idade": 33, "peso": 0.35, "musculo": 0.3, "pele": "#dcae8a", "cabelo": "chanel", "cabelo_cor": "#8a3b1f", "blusa": "camiseta", "cor_blusa": "#2980b9", "calca": "calca_jeans", "cor_calca": "#2c3e50", "cor_calcado": "#1c1c1c"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _person(world: Node3D, lk: Dictionary, pos: Vector3, yaw: float, seed_v: int) -> HumanAnimator:
	var n := HumanBuilder.instantiate(lk)
	n.position = pos
	n.rotation.y = yaw
	world.add_child(n)
	var an := HumanAnimator.new()
	an.setup(n.get_node("esqueleto"), n.get_meta("j"), seed_v)
	return an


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
	# 1) passando de lado: A vai para +X e desviou para a direita (+Z); B vai para -X e desviou
	#    para a direita dela (-Z). Cada um tem o outro à esquerda: dodge = +1.
	var a := _person(world, LOOK_A, Vector3(-3.0, 0, 0.33), PI * 0.5, 7)
	var b := _person(world, LOOK_B, Vector3(-3.0, 0, -0.33), -PI * 0.5, 11)
	for an: HumanAnimator in [a, b]:
		an.set_pose("andar", 0.01)
		an.speed = SimWorld.WALK
		an.dodge = 1.0
	# 2) encontrão de ombro: C (indo +X) levou de D pela esquerda (-Z do mundo); D recua o ombro
	#    direito (o outro estava à direita dela)
	var c := _person(world, LOOK_A, Vector3(0.0, 0, 0.0), PI * 0.5, 13)
	var d := _person(world, LOOK_B, Vector3(0.0, 0, -0.62), PI, 17)
	c.set_pose("andar", 0.01)
	d.set_pose("andar", 0.01)
	c.speed = SimWorld.WALK
	d.speed = SimWorld.WALK
	# 3) cambaleio de quem levou de alguém correndo pela direita
	var e := _person(world, LOOK_B, Vector3(3.0, 0, 0.0), PI * 0.5, 19)
	e.set_pose("em_pe", 0.01)
	var all: Array = [a, b, c, d, e]
	for k in 20:
		for an: HumanAnimator in all:
			an.update(1.0 / 30.0)
		await get_tree().process_frame
	c.play_action("esbarrao", 1.0)
	d.play_action("esbarrao", -1.0)
	e.play_action("cambalear", -1.0)
	for k in 8:          # ~0,25 s: o pico do golpe
		for an: HumanAnimator in all:
			an.update(1.0 / 30.0)
		await get_tree().process_frame
	c.speed = 0.0
	d.speed = 0.0
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.focus = Vector3(0, 0.9, 0)
	rig.zoom = 7.5
	rig.yaw_deg = 0.0
	rig._apply(true)
	await _shot("%s/todos.png" % _out)
	rig.yaw_deg = 90.0
	rig._apply(true)
	await _shot("%s/todos_lado.png" % _out)
	rig.zoom = 3.2
	rig.focus = Vector3(-3.0, 1.0, 0)
	rig.yaw_deg = 45.0
	rig._apply(true)
	await _shot("%s/desvio.png" % _out)
	rig.focus = Vector3(0.0, 1.0, -0.3)
	await _shot("%s/esbarrao.png" % _out)
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("foto: ", path)
