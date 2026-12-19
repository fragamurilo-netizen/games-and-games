extends Node
## Reproduz saída antecipada em uma jornada. Não grava dados nem usa um NPC fake no total.

var _failures := 0
var _rows: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, name_: String) -> void:
	_rows.append({"ok": ok, "test": name_})
	if not ok:
		_failures += 1
		push_error("JOURNEY_FAIL: " + name_)


func _check_speed(company: String, speed: float) -> void:
	seed(1058)
	var sim := OfficeSim.new()
	sim.setup(company, "m")
	sim.rng.seed = 1058
	var e: Employee = sim.staff[0]
	for candidate: Employee in sim.staff:
		if candidate.apelido.to_lower() == "luana":
			e = candidate
			break
	e.chegada_h = 9.0
	e.saida_h = 18.0
	sim.hour = 14.0
	e.pos = sim.layout.entrance_in
	e.sai_cedo = true
	sim._go_home(e)
	var w := Worker.new()
	add_child(w)
	w.setup_employee(e, sim)
	w.position = e.pos
	var last_status := e.status
	var last_vis := false
	var last_pos := w.position
	var seam_seen := false
	var reentries := 0
	var visual_reentries := 0
	var max_step := 0.0
	const FRAME := 1.0 / 60.0
	var dm := FRAME * speed * (1.0 / 1.5)
	for i in range(ceili(8.0 / dm)):
		if sim.pending_event.is_empty():
			sim.tick(dm)
		else:
			sim.choose(0)
		w.tick(FRAME * speed, FRAME)
		if e.status == "casa":
			seam_seen = true
			if last_status == "saindo":
				_check(e.pos.distance_to(sim.layout.entrance) < 0.05, "%sx saída termina na soleira" % speed)
		elif seam_seen:
			if last_status == "casa":
				reentries += 1
			if w.visible and not last_vis:
				visual_reentries += 1
		if w.visible and last_vis:
			max_step = maxf(max_step, w.position.distance_to(last_pos))
		last_vis = w.visible
		last_status = e.status
		last_pos = w.position
	_check(seam_seen, "%sx completou a saída de teste" % speed)
	_check(reentries == 0, "%sx não volta da saída antecipada; reentradas=%d" % [speed, reentries])
	_check(visual_reentries == 0, "%sx corpo não reaparece sozinho; reentradas=%d" % [speed, visual_reentries])
	_check(not w.visible and e.status == "casa", "%sx estado e corpo escondido concordam" % speed)
	_check(max_step < 0.90, "%sx deslocamento contínuo quando visível; max=%.4f" % [speed, max_step])
	# No dia seguinte, o mesmo funcionário pode entrar de novo.
	sim.next_day()
	sim.hour = e.chegada_h + 0.03
	sim._update(e, dm)
	w.tick(FRAME * speed, FRAME)
	_check(e.status == "presente" and w.visible, "%sx reaparece normalmente em novo expediente" % speed)
	# Uma pausa externa não deve bloquear para o resto do dia.
	e.sai_cedo = false
	e.status = "fora"
	e.act_left = 0.0
	e.saida_h = 18.0
	sim.hour = 14.0
	sim._update(e, dm)
	w.tick(FRAME * speed, FRAME)
	_check(e.status == "presente" and w.visible, "%sx volta de atividade externa temporária" % speed)
	w.queue_free()
	await get_tree().process_frame


func _run() -> void:
	var c := "agencia"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):
			c = a.substr(10)
	for speed: float in [1.0, 20.0]:
		await _check_speed(c, speed)
	print("JOURNEY_REPORT ", JSON.stringify({"company": c, "failed": _failures, "checks": _rows}))
	get_tree().quit(1 if _failures else 0)
