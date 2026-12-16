extends Node
## Fila de pessoas geradas (idades, corpos, roupas) e poses, para conferir o visual.
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=preview_people --out=/tmp/gente

var _out := "/tmp/gente"

const PEOPLE := [
	{"altura": 1.78, "sexo": "m", "idade": 34, "peso": 0.35, "musculo": 0.6, "pele": "#c68a63", "cabelo": "curto", "cabelo_cor": "#1b1410", "barba": "rala", "blusa": "camiseta", "cor_blusa": "#c0392b", "calca": "calca_jeans", "cor_calca": "#2c3e50", "cor_calcado": "#ecf0f1"},
	{"altura": 1.64, "sexo": "f", "idade": 28, "peso": 0.4, "musculo": 0.25, "pele": "#f3d3be", "cabelo": "longo", "cabelo_cor": "#7a5232", "blusa": "regata", "cor_blusa": "#16a085", "calca": "short", "cor_calca": "#2980b9", "cor_calcado": "#f39c12"},
	{"altura": 1.70, "sexo": "m", "idade": 58, "peso": 0.8, "musculo": 0.2, "pele": "#94603f", "cabelo": "careca", "cabelo_cor": "#b8b4ad", "barba": "bigode", "blusa": "camisa_polo", "cor_blusa": "#ecf0f1", "calca": "bermuda", "cor_calca": "#d5c4a1", "cor_calcado": "#784212"},
	{"altura": 1.68, "sexo": "f", "idade": 41, "peso": 0.6, "musculo": 0.3, "pele": "#603a25", "cabelo": "black", "cabelo_cor": "#1b1410", "blusa": "blusa_social", "cor_blusa": "#fdebd0", "calca": "saia_social", "cor_calca": "#1c2833", "cor_calcado": "#17202a"},
	{"altura": 1.82, "sexo": "m", "idade": 29, "peso": 0.4, "musculo": 0.75, "pele": "#d9a582", "cabelo": "militar", "cabelo_cor": "#2b1d15", "blusa": "farda", "cor_blusa": "#3c4a5c", "calca": "calca_social", "cor_calca": "#2a3442", "cor_calcado": "#0f0f0f", "chapeu": "boina", "cinto": true},
	{"altura": 1.30, "sexo": "f", "idade": 9, "peso": 0.4, "musculo": 0.2, "pele": "#e8bfa0", "cabelo": "rabo", "cabelo_cor": "#c49a5a", "blusa": "camiseta", "cor_blusa": "#ffffff", "calca": "bermuda", "cor_calca": "#1f3a5f", "cor_calcado": "#ecf0f1"},
	{"altura": 1.05, "sexo": "m", "idade": 5, "peso": 0.45, "musculo": 0.2, "pele": "#b0754f", "cabelo": "cacheado_curto", "cabelo_cor": "#1b1410", "blusa": "camiseta", "cor_blusa": "#f39c12", "calca": "short", "cor_calca": "#117864", "cor_calcado": "#e74c3c"},
	{"altura": 1.58, "sexo": "f", "idade": 74, "peso": 0.55, "musculo": 0.1, "pele": "#f0c9a8", "cabelo": "coque", "cabelo_cor": "#dcdad6", "blusa": "camisa", "cor_blusa": "#a9cce3", "calca": "calca_social", "cor_calca": "#4d5656", "cor_calcado": "#4a2c1d"},
	{"altura": 1.75, "sexo": "m", "idade": 23, "peso": 0.3, "musculo": 0.45, "pele": "#4a2c1d", "cabelo": "topete", "cabelo_cor": "#1b1410", "barba": "cavanhaque", "blusa": "nenhuma", "cor_blusa": "#ffffff", "calca": "short", "cor_calca": "#e74c3c", "cor_calcado": "#1abc9c", "chinelo": true},
	{"altura": 1.66, "sexo": "f", "idade": 33, "peso": 0.35, "musculo": 0.3, "pele": "#dcae8a", "cabelo": "chanel", "cabelo_cor": "#8a3b1f", "blusa": "camiseta", "cor_blusa": "#a93226", "calca": "calca_jeans", "cor_calca": "#2c3e50", "cor_calcado": "#1c1c1c", "chapeu": "touca_branca"},
]
const POSES := ["em_pe", "andar", "correr", "sentado", "sentado_mesa", "deitado", "em_pe_usando", "mirar", "binoculo", "banho"]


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
	var anims: Array = []
	var t0 := Time.get_ticks_msec()
	for i in PEOPLE.size():
		var n := HumanBuilder.instantiate(PEOPLE[i])
		n.position = Vector3(i * 1.0 - 4.5, 0, 0)
		world.add_child(n)
		var an := HumanAnimator.new()
		an.setup(n.get_node("esqueleto"), n.get_meta("j"), i * 37)
		anims.append(an)
	print("10 pessoas em %d ms" % (Time.get_ticks_msec() - t0))
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.focus = Vector3(0, 0.9, 0)
	rig.zoom = 6.5
	rig.yaw_deg = 20.0
	rig._apply(true)
	for k in 8:
		for an: HumanAnimator in anims:
			an.update(1.0 / 30.0)
		await get_tree().process_frame
	await _shot("%s/fila.png" % _out)
	rig.zoom = 3.0
	rig.focus = Vector3(-4.5 + 0.5, 1.2, 0)
	rig._apply(true)
	await _shot("%s/rostos.png" % _out)
	# poses: cada pessoa numa pose
	for i in anims.size():
		var an: HumanAnimator = anims[i]
		an.set_pose(POSES[i], 0.01)
		an.speed = 1.4 if POSES[i] == "andar" else (4.5 if POSES[i] == "correr" else 0.0)
	for k in 20:
		for an: HumanAnimator in anims:
			an.update(1.0 / 30.0)
		await get_tree().process_frame
	rig.zoom = 6.5
	rig.focus = Vector3(0, 0.8, 0)
	rig.yaw_deg = 45.0
	rig._apply(true)
	await _shot("%s/poses.png" % _out)
	rig.yaw_deg = 100.0
	rig._apply(true)
	await _shot("%s/poses_lado.png" % _out)
	# distância de jogo: confere se nada estoura em brilho quando a pessoa fica pequena na tela
	rig.zoom = 26.0
	rig.yaw_deg = 45.0
	rig._apply(true)
	await _shot("%s/longe.png" % _out)
	get_tree().quit()


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("foto: ", path)
