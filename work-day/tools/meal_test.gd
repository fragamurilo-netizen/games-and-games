extends Node
## --headless -- --tool=meal_test
## Compara a ponta física do garfo com o esqueleto, não só o alvo do IK.
const B = preload("res://scripts/actors/body/bones.gd")
const Motion = preload("res://scripts/actors/meal_motion.gd")
const Props = preload("res://scripts/actors/meal_props.gd")
var checks := 0
var failed := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _worker(h: float, seed_value: int) -> Worker:
	var w := Worker.new()
	add_child(w)
	w._common()
	w.body = HumanBuilder.instantiate({"idade":35, "sexo":"m" if h > 1.65 else "f", "altura": h})
	w.add_child(w.body)
	w.anim = HumanAnimator.new()
	w.anim.setup(w.body.get_node("esqueleto"), w.body.get_meta("j"), seed_value)
	w.head_h = h
	return w


func _gesture(w: Worker) -> void:
	var a := w.anim
	var p := w._meal_props
	var sk := a.sk
	a.snap_pose("comer")
	var near := INF
	var finger_height := INF
	var low := INF
	var max_jaw := 0.0
	var bite_height := 0.0
	var chew := false
	var previous := Vector3.INF
	var jump := 0.0
	for frame in 335:
		a.update(1.0 / 60.0)
		p.sync(w, a)
		var tip := p.fork.transform * (Vector3.BACK * Motion.FORK_LENGTH)
		var mouth: Vector3 = sk.get_bone_global_pose(B.CABECA) * a.j.mouth_anchor
		near = minf(near, tip.distance_to(mouth))
		var finger := sk.get_bone_global_pose(B.finger(1, 1, 2)).origin
		finger_height = minf(finger_height, finger.y - p.plate.position.y)
		low = minf(low, tip.distance_to(p.plate.position))
		if previous.is_finite():
			jump = maxf(jump, previous.distance_to(tip))
		previous = tip
		if p.bite.visible:
			bite_height = maxf(bite_height, tip.y - p.plate.position.y)
		var opening := sk.get_bone_pose_rotation(B.MANDIBULA).get_angle()
		max_jaw = maxf(max_jaw, opening)
		if a.meal.chew > 0.5 and opening > 0.04 and not p.bite.visible:
			chew = true
	print("Refeição %.2f m   lábios %.2f mm   prato %.2f mm   passo %.2f mm" % [a.H, near*1000, low*1000, jump*1000])
	_check(finger_height > 0 and finger_height < 0.073, "mão livre sobre o tampo %.3f" % finger_height)
	_check(near < 0.018 and low < 0.085, "garfo entre comida e boca")
	_check(max_jaw > 0.19 and chew and bite_height > 0.23, "garfada e mastigação")
	_check(jump < 0.034, "trajetória contínua")
	for recipe: String in Props.DISHES:
		a.meal.dish = recipe
		p.sync(w, a)
		_check(p.food.mesh.get_surface_count() > 0 and p.bite.mesh.get_surface_count() > 0, recipe)
	var size := p.food.scale.x
	a.meal.progress = 0.76
	a.update(0)
	p.sync(w, a)
	_check(p.food.scale.x < size and p.food.visible, "porção reduzida")
	var frozen := p.fork.transform
	a.update(0)
	p.sync(w,a)
	_check(frozen.is_equal_approx(p.fork.transform), "pausa mantém talher")
	a.meal.progress = 1.0
	a.update(0)
	p.sync(w,a)
	_check(not p.food.visible and not p.bite.visible, "prato vazio")
	for kind: String in ["beber", "brew"]:
		a.snap_pose(kind)
		p.sync(w,a)
		var gap := INF
		for frame in 240:
			a.update(1.0/60)
			w._update_prop()
			if w._prop_node == null:
				continue
			var lip: Vector3 = sk.get_bone_global_pose(B.CABECA) * a.j.mouth_anchor
			var rim := w._prop_node.transform * Vector3(0,0.045,-0.035 if kind == "brew" else -0.032)
			gap = minf(gap, rim.distance_to(lip))
		_check(gap < 0.026, "borda do copo nos lábios %s %.3f" % [kind, gap])
	_check(not p.plate.visible and not p.fork.visible, "limpa refeição ao sair")


func _office(cid: String, w: Worker) -> void:
	var s := OfficeSim.new()
	s.setup(cid, "f", 777)
	s._next_check = INF
	s.hour = 10.2
	var e := s.staff[0]
	s._release(e)
	e.estado.fome = 100.0
	s._start(e, DB.activities.almocar)
	_check(not e.slot.is_empty() and e.slot.tag == "comer", cid + " cadeira")
	for step in 150:
		s.tick(0.25)
		if not e.moving:
			break
	w.sim = s
	w.emp = e
	w.is_boss = false
	w._display_ready = false
	w.tick(0.0,0.0)
	var meal := w._meal_props
	_check(w._pose == "comer" and meal.plate.visible, cid + " almoçar")
	var start := meal.plate.global_position
	_check(absf(start.y-0.756) < 0.002, cid + " altura do tampo")
	var former := e.v("fome")
	for step in 32:
		s.tick(0.25)
		w.tick(0.375,0.1)
	_check(e.v("fome") < former and w.anim.meal.portion < 0.9, cid + " fome e porção")
	_check(start.distance_to(meal.plate.global_position) < 0.005, cid + " prato imóvel")
	var objects := OfficeObjects.new()
	objects.setup(s.layout)
	var error := objects.use(s, e.slot.furn)
	_check(error == "", cid + " pausa da chefia " + error)
	for step in 140:
		s.tick(0.25)
		if not s.boss.moving:
			break
	w._meal_left = -1.0
	s.boss.coffee = {"tipo":"cafe"}
	w.is_boss = true
	w.emp = null
	w._display_ready = false
	w.tick(0.001,0.001)
	_check(w._pose == "comer" and meal.plate.visible and s.boss.sentado, cid + " chefia à mesa")
	_check(not w.anim.office_cup and not s.boss.coffee.is_empty(), cid + " caneca guardada")
	s.tick(2.0)
	w.tick(3.0,0.1)
	_check(is_equal_approx(w.anim.meal.portion, 0.5), cid + " metade do almoço")
	s.tick(2.1)
	w.tick(3.15,0.1)
	_check(not meal.plate.visible and not meal.fork.visible, cid + " louça retirada")


func _ready() -> void:
	HumanBuilder.warm_up()
	var profiles := [1.55, 1.70, 1.95]
	for i in profiles.size():
		var w := _worker(profiles[i], 176 + i)
		_gesture(w)
		_office(["agencia", "advocacia", "atendimento"][i], w)
		w.queue_free()
		await get_tree().process_frame
	print("MEAL_REPORT ", JSON.stringify({"checks":checks, "failed":failed}))
	get_tree().quit(1 if failed else 0)
