extends Node
## Reações a um duelo, à aceleração e ao pouso. Exercita o replay com
## leitura entre dois quadros. bash tools/run.sh face_motion_test
const DT := 1.0 / 60.0
var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		print("FALHOU ", what)
		failures += 1


func _ready() -> void:
	Cast.stub = true
	AthleteBody.warm_up()
	var world := Node3D.new()
	add_child(world)
	var cam := TvCam.new()
	world.add_child(cam)
	var p := Roster.person(Roster.event("100m_f"), "BRA", 1)
	var a := Cast.make(p, "atletismo", false, 222)
	var b := Cast.make(p, "atletismo", false, 333)
	for actor in [a, b]:
		world.add_child(actor)
		actor.set_process(false)
		actor.set_rig({}, 0.0)
	b.position = Vector3(1.6, 0, 2.1)
	b.advance(DT)
	a.advance(DT)
	seed(958)
	var expected := randi()
	seed(958)
	var duel := Duel.new()
	var target := Vector3(-1.5, 1.7, 2.0)
	a.look = target
	duel._acknowledge([a], [b], true)
	duel._acknowledge([b], [a], false)
	for i in 6:
		a.advance(DT)
	check(a.face._eye.x > 10.0 and a.look == target, "olhar breve antes de a cabeça virar")
	check(a.face._feel == "feliz" and b.face._feel == "frustrado", "reação ao confronto")
	duel.free()
	b.free()
	a.advance(DT)
	check(a._glance_left <= 0.0 and a.look == target, "adversário saiu da cena")
	a.look = null
	for i in 90:
		a.advance(DT)
	for i in 18:
		a.position.z += DT * (i + 1) * 0.5
		a.advance(DT)
	check(a.face._drive > 0.5 and a.face._contact < 0.01, "aceleração sem impacto")
	for i in 22:
		a.position.y -= DT * 5.6
		a.advance(DT)
	for i in 5:
		a.advance(DT)
	check(a.face._contact > 0.2 and a.face.val[FaceRig.PISCAR_E] > 0.08, "pouso após a queda")
	a.position = Vector3(-4, 0, 0)
	a.advance(DT)
	check(a.face._drive == 0.0 and a.face._contact == 0.0, "corte sem impacto falso")
	_water(a)
	_speech(a)
	_distance(a)
	_gaze(a)
	_replay(world, cam, a)
	check(randi() == expected, "sorteio global")
	print("Olhar, fala, impulso, pouso, chuva e replay. %d falhas" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _water(a: Athlete) -> void:
	var face := a.face
	face._blink = 5.0
	a.set_wetness(0.9)
	a.advance(DT)
	check(face._spray > 0.8 and face.val[FaceRig.PISCAR_D] > 0.25, "reflexo de respingo")
	var frozen := face._surface_time
	a.paused = true
	a.advance(0.2)
	check(is_equal_approx(frozen, face._surface_time), "gotas durante pausa")
	a.paused = false
	for i in 54:
		a.advance(DT)
	check(face._spray < 0.01 and face._water > 0.8, "água contínua sem novos respingos")
	a.set_wetness(0.0)
	a.advance(DT)
	check(face._water == 0.0 and face._spray < 0.01, "retirada da água")


func _speech(a: Athlete) -> void:
	var face := FaceRig.new(13)
	face.say("Chegou!")
	face._speech(DT, a)
	check(face._talk == "egou!" and face._want[FaceRig.BICO] > 0.2, "dígrafo ch")
	face.say("Quem?")
	face._speech(DT, a)
	check(face._talk == "em?", "u mudo em qu")
	face.say("Bola")
	face._speech(0.067, a)
	check(face._want[FaceRig.APERTADOS] > 0.85 and face._want[FaceRig.BICO] > 0.24, "preparação do o antes de abrir os lábios")
	face.say("É!")
	face._speech(DT, a)
	check(face._want[FaceRig.TESTA_FORA] > 0.17, "ênfase ao falar")
	var elapsed := 0.0
	for fps: int in [30, 60, 120]:
		var f := FaceRig.new(95)
		var time := 0.0
		f.say("Acabou! Que jogo difícil. Vamos pra final?")
		while f.talking() and time < 10.0:
			f._speech(1.0 / fps, a)
			time += 1.0 / fps
		check(not f.talking() and time > 1.0, "fim da fala")
		if elapsed > 0.0:
			check(absf(time - elapsed) <= 1.0 / 30.0 + 0.0001, "ritmo em %d quadros/s" % fps)
		elapsed = time


func _distance(a: Athlete) -> void:
	var face := FaceRig.new(22)
	face.feel("frustrado", 0.8, 0.5)
	face.say("Passa!")
	face.distant(0.2)
	check(face.reacting() and face.talking(), "perdeu reação ou fala em plano aberto")
	var mark := face._reaction_age
	face.distant(0.0)
	check(mark == face._reaction_age, "idade da reação em pausa")
	for i in 90:
		face.distant(DT)
	check(not face.talking() and not face.reacting() and face._feel_w == 0.0, "reação ou fala congelada pela distância")
	face.val[FaceRig.PISCAR_D] = 1.0
	face.step(a, DT, null)
	check(face._contact == 0.0 and face.val[FaceRig.PISCAR_D] < 0.2, "corte reaproveitou impacto ou piscada antiga")


func _gaze(a: Athlete) -> void:
	var face := a.face
	face._eye = Vector2(20.0, 8.0)
	face._vergence = 3.0
	face.apply(a.sk)
	var axis: Vector4 = face._mesh.get_instance_shader_parameter("eye_axis")
	check(axis.x < axis.z and axis.y > 0.11 and is_equal_approx(axis.y, axis.w), "menisco ancorado no referencial da cabeça")
	for i in 12:
		face._eyes(a, DT, a.global_position + Vector3(i * 0.012, 1.7, 2.0))
	check(face._tracking_velocity.length() > 2.0, "perseguição ocular")
	face._eyes(a, DT, null)
	face._eyes(a, DT, a.global_position + Vector3(4.0, 0.0, 1.0))
	check(face._tracking_velocity == Vector2.ZERO, "troca de alvo sem ultrapassagem")


func _replay(world: Node3D, cam: TvCam, a: Athlete) -> void:
	var rep := Replay.new(world)
	var face := a.face
	face.val.fill(0.0)
	for i in 20:
		face._eye = Vector2(i * 1.5 - 14.0, 0.0)
		face.val[FaceRig.BOCA] = i / 20.0
		face.apply(a.sk)
		rep.record(DT, cam)
	var clip := rep.cut(0.0, rep.clock)
	var frames: Array = clip["f"]
	check(Replay.usable(clip), "recorte válido")
	check(frames[0]["faces"].size() == 16, "16 bytes por esqueleto")
	face.val[FaceRig.BOCA] = 0.81231
	face.apply(a.sk)
	var live := face._out.duplicate()
	var eye_live: Vector4 = face._mesh.get_instance_shader_parameter("eye_axis")
	var time := face._surface_time
	rep.begin(clip)
	rep.seek(clip, (float(frames[5]["t"]) + float(frames[6]["t"])) * 0.5, 0.5, false)
	check(absf(face._screen[FaceRig.BOCA] - 0.275) < 0.002, "boca em câmera lenta")
	var eye_replay: Vector4 = face._mesh.get_instance_shader_parameter("eye_axis")
	check(eye_live.x > 0.0 and eye_replay.x < 0.0, "pálpebra acompanha o olho no retorno do replay")
	var display: Variant = face._mesh.get_instance_shader_parameter("surface_time")
	check(display != null and is_equal_approx(float(display), time - 13.5 * DT), "gotas em câmera lenta")
	rep.seek(clip, float(frames[2]["t"]), 1.0, false)
	display = face._mesh.get_instance_shader_parameter("surface_time")
	check(display != null and is_equal_approx(float(display), time - 17.0 * DT), "retorno ao início do lance")
	rep.restore()
	display = face._mesh.get_instance_shader_parameter("surface_time")
	check(display != null and is_equal_approx(float(display), time) and face._surface_time == time, "relógio da pele ao vivo")
	var eye_restored: Vector4 = face._mesh.get_instance_shader_parameter("eye_axis")
	check(eye_live.is_equal_approx(eye_restored), "órbita restaurada")
	check(not Replay.playing and face._out == live and face.val[FaceRig.BOCA] == live[FaceRig.BOCA], "volta ao vivo")
