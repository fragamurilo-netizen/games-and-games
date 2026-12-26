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
	_replay(world, cam, a)
	check(randi() == expected, "sorteio global")
	print("Olhar, impulso, pouso, chuva e replay. %d falhas" % failures)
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


func _replay(world: Node3D, cam: TvCam, a: Athlete) -> void:
	var rep := Replay.new(world)
	var face := a.face
	face.val.fill(0.0)
	for i in 20:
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
	var time := face._surface_time
	rep.begin(clip)
	rep.seek(clip, (float(frames[5]["t"]) + float(frames[6]["t"])) * 0.5, 0.5, false)
	check(absf(face._screen[FaceRig.BOCA] - 0.275) < 0.002, "boca em câmera lenta")
	var display: Variant = face._mesh.get_instance_shader_parameter("surface_time")
	check(display != null and is_equal_approx(float(display), time - 13.5 * DT), "gotas em câmera lenta")
	rep.seek(clip, float(frames[2]["t"]), 1.0, false)
	display = face._mesh.get_instance_shader_parameter("surface_time")
	check(display != null and is_equal_approx(float(display), time - 17.0 * DT), "retorno ao início do lance")
	rep.restore()
	display = face._mesh.get_instance_shader_parameter("surface_time")
	check(display != null and is_equal_approx(float(display), time) and face._surface_time == time, "relógio da pele ao vivo")
	check(not Replay.playing and face._out == live and face.val[FaceRig.BOCA] == live[FaceRig.BOCA], "volta ao vivo")
