extends Node

const Avatar = preload("res://scripts/reality/view/avatar.gd")
const Stage = preload("res://scripts/reality/view/soundstage.gd")
const Season = preload("res://scripts/reality/sim/season.gd")
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHA ", label)


func _ready() -> void:
	var s := Season.new()
	s.create({"participantes": 12, "dias": 21, "modo": "espectador"}, 5206)
	var live := {}
	for i in 2:
		var p: RefCounted = s.cast[i]
		var a := Avatar.new()
		add_child(a)
		a.setup(p.looks, hash(p.nome))
		live[i] = a
	for i in 2:
		while not live[i].ready_body():
			live[i].tick({"pos": Vector3(1, 0, 4 + i)}, 0.02, 0.02)
			await get_tree().process_frame
	var set3d := Stage.new()
	add_child(set3d)
	var t := Time.get_ticks_usec()
	set3d.setup("final", s.cast[0], s.cast[1], live)
	check(set3d.warm(), "sem remontagem")
	print("Estúdio com duas malhas em memória, ", (Time.get_ticks_usec() - t) / 1000.0, " ms até o primeiro plano, sem desenhar")
	for i in 2:
		var a: Node3D = set3d.lead if i == 0 else set3d.guest
		check(a._mesh.mesh == live[i]._mesh.mesh, "mesma geometria")
		check(a.body.get_node("esqueleto") != live[i].body.get_node("esqueleto"), "esqueleto próprio")
		check(a._uniforms == live[i]._uniforms, "mesmo material")
		check(a._job == null, "sem fila")
		check(not is_same(a.body.get_meta("j"), live[i].body.get_meta("j")), "metadados próprios")
	var base: Vector3 = live[0].head_pos()
	for i in 96: set3d.shoot(i / 12.0, 1.0 / 12.0)
	check(base.is_equal_approx(live[0].head_pos()), "cabeça na casa não se move")
	check(set3d.lead.head_pos().distance_to(base) > 1.0, "palco separado")
	print(checks, " verificações de estúdio, ", errors, " falhas")
	get_tree().quit(1 if errors else 0)
