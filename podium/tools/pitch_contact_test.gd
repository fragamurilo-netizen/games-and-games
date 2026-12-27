extends Node
## Contato do uniforme e partículas no campo, sem depender de um placar.
const Pitch = preload("res://scripts/athlete/pitch_contact.gd")
const Bn = preload("res://scripts/athlete/bones.gd")
const DT := 1.0/60.0
var bad := 0
var checks := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		push_error(message)


func _ready() -> void:
	for id in ["fut_m","rug_f","flag_m","cricket_m","hoq_m","lax_f","beisebol","softbol"]:
		check(Pitch.applies(Roster.event(id)), "Campo sem contato " + id)
	for id in ["futsal_m","areia_m","b3_f","skate_rua_m","100m"]:
		check(not Pitch.applies(Roster.event(id)), "Terra fora do gramado " + id)
	var front := Basis(Vector3.RIGHT,PI/2.0)
	var side := Basis(Vector3.BACK,-PI/2.0)
	var a := Pitch.stain(Vector4.ZERO,front,0.5)
	check(a.x > 0.39 and a.y + a.z + a.w < 0.0001, "A queda de frente marcou outra face")
	var b := Pitch.stain(a,side,0.3)
	check(b.z > 0.25 and is_equal_approx(a.x,b.x), "O rolamento removeu a sujeira anterior")
	check(Pitch.stain(b,front,-1.0) == b, "O afastamento do chão deve preservar as manchas")
	for i in 100:
		b = Pitch.stain(b,front,0.2)
	check(b.x <= 1.0 and b.x > 0.99, "Acúmulo fora de escala")
	var prefix := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			prefix = arg.substr(6)
	if not prefix.is_empty():
		Sport.draw_anim = true
		Gfx.apply(Gfx.ALTA)
	var pitch := Pitch.new()
	var field := Sport.new()
	add_child(field)
	pitch.random.seed = 845
	for i in 30:
		pitch._burst(field,Vector3.ZERO,Vector3.FORWARD*4.0,1.0,1.0)
	pitch._integrate(DT)
	check(pitch.spray.visible_instance_count == Pitch.LIMIT, "O limite de respingos não foi respeitado")
	check(pitch.drops[0].y > 0.014, "O respingo não levantou")
	for i in 60:
		pitch._integrate(DT)
	check(pitch.spray.visible_instance_count == 0 and pitch.speeds.is_empty(), "Gotas suspensas")
	AthleteBody.warm_up()
	var p := Roster.person(Roster.event("fut_m"),"BRA",6)
	var player := Cast.make(p,"futebol",false,6)
	field.add_child(player)
	player.set_process(false)
	player.play("parado",{"blend":0.0})
	player.advance(DT)
	field.ath.append(player)
	field.rain = 0.85
	if not prefix.is_empty():
		Stage.sky(field,"dia",20.0)
		Stage.ground(field,"grama",Vector2(65,105))
		var cam := Camera3D.new()
		field.add_child(cam)
		cam.current = true
		cam.fov = 34
		cam.position = Vector3(0.35,0.96,2.12)
		cam.look_at(Vector3(0,1.04,0))
		field.add_child(Gfx.broadcast_grade())
		player.set_wetness(0.55)
		await _snap(prefix + "_limpo.jpg")
	# Queda de frente com o mesmo esqueleto e os materiais da partida.
	player.rotation.x = PI/2.0
	player.position.y += 0.43-player.bone_pos(Bn.RAIZ).y
	pitch.sample(field,DT)
	player.position.y -= 0.29
	pitch.sample(field,DT)
	var mat: ShaderMaterial = player.body["kits"][0]
	var amount: Vector4 = mat.get_shader_parameter("pitch_shorts")
	check(amount.x > 0.1, "O quadril atingiu o gramado sem sujar a frente do calção")
	player.position.x += 15
	pitch.sample(field,DT)
	check(mat.get_shader_parameter("pitch_shorts") == amount, "O corte de câmera arrastou o atleta")
	if not prefix.is_empty():
		player.transform = Transform3D.IDENTITY
		await _snap(prefix + "_terra.jpg")
	pitch.new_match(field)
	check(pitch.tracks.is_empty() and mat.get_shader_parameter("pitch_shorts") == Vector4.ZERO, "A equipe da casa voltou com o uniforme da partida anterior")
	field.free()
	print("Gramado e uniforme · %d verificações, %d falhas" % [checks,bad])
	get_tree().quit(int(bad > 0))


func _snap(path: String) -> void:
	for frame in 3:
		await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_jpg(path,0.96) == OK,"Gravação de " + path)
