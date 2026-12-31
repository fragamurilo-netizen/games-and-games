extends Node
## Noite de boxe na tela de verdade (4.39.0): a luta abre com a entrada, o botão de pular leva ao gongo sem perder
## os lances, e o fim passa pelo anúncio do vencedor, pelo cinturão e pela entrevista antes do resultado.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=boxe_cerimonia_runner

var out_dir := "user://boxe-cerimonia"
var prefix := ""
var checks := 0
var failures := 0
var path := "user://boxe-cerimonia-%d.cpb" % Time.get_ticks_usec()


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)


func _step(ring, frames: int, until: Callable) -> int:
	for i in frames:
		if until.call():
			return i
		if is_instance_valid(ring._moment_card):
			ring._moment_card.pick_index(0)
		if is_instance_valid(ring._stage):
			ring._stage._process(1.0 / 30.0)
		ring._process(1.0 / 30.0)
	return frames


func _night(home, title: bool) -> void:
	var l = home.league
	var d := 2
	var fa: Fighter = l.w.fighter(l.ladder[d][0 if title else 6])
	var fb: Fighter = l.w.fighter(l.ladder[d][1 if title else 8])
	var row: Dictionary = l.quote(fa.id, fb.id)
	row.seed = 78
	if not title:
		# Quatro rounds entre dois do meio do ranking: procura uma semente que vá aos cartões.
		row.rounds = 4
		row.title = false
		row.stage = "ranked"
		for seed_v in range(1, 60):
			row.seed = seed_v
			row.red = fa.to_dict()
			row.blue = fb.to_dict()
			if not l.open_match(row).run_all().method in ["KO", "TKO"]:
				break
	row.red = fa.to_dict()
	row.blue = fb.to_dict()
	row.plans = []
	row.week = l.w.week
	if title:
		_check(bool(row.title) and int(row.rounds) == 12, "campeão contra o primeiro do ranking vale o cinturão em 12 rounds")
	home._live(row, "friendly")
	var ring = UIManager.current()
	_check(ring.screen_name == "boxing_fight", "a luta abre")
	ring.set_process(false)
	ring._start_round()
	await get_tree().process_frame
	ring._stage.set_process(false)
	var st: FightStage2D = ring._stage
	_check(st.walkout and st.holding() and st._walk_on(), "o round 1 abre com a entrada")
	_check(int(st.bout_info.get("rounds", 0)) == int(row.rounds) and bool(st.bout_info.get("title", false)) == title, "o locutor recebe os rounds e o título da luta")
	_check(st.style_name(0) != "" and bool(st._info[0].get("champ", false)) == title, "placa com o estilo de boxe e o campeão marcado")
	_step(ring, 150, func() -> bool: return false)
	_check(st._walk_on() and ring._clock <= 0.001, "o relógio espera a entrada")
	var queued: int = st._queue.size()
	ring._skip()
	_check(not st._walk_on() and not st.holding() and ring._state == "live", "pular a entrada leva ao gongo")
	_check(st._queue.size() == queued, "pular a entrada não perde os lances do round")
	# Segue a luta até o fim, round a round, na velocidade máxima.
	var guard := 0
	while ring._state != "done" and ring._state != "ceremony" and guard < 40:
		guard += 1
		if ring._state == "corner":
			ring._start_round()
			await get_tree().process_frame
			ring._stage.set_process(false)
			ring._stage.intro = false
		ring._set_speed(2)
		var took := _step(ring, 20000, func() -> bool: return ring._state != "live")
		if "--mostra" in OS.get_cmdline_user_args():
			print("round ", ring._engine.round_no, " estado ", ring._state, " em ", took, " quadros")
	_check(ring._state == "ceremony", "a luta termina na cerimônia, não direto nos números")
	st = ring._stage
	var result: Dictionary = ring._engine.result
	_check(not st.result_info.is_empty() and String(st.result_info.method) != "", "o locutor tem o resultado para ler")
	if int(result.winner) >= 0:
		_check(String(st._ann_caption).contains("CAMPE") == title, "só a disputa de título anuncia o campeão")
	var early: bool = result.method in ["KO", "TKO"]
	_check((st.result_info.cards as Array).is_empty() == early, "cartões dos juízes só na decisão")
	var spent := _step(ring, 30 * 80, func() -> bool: return ring._state == "done")
	_check(ring._state == "done", "a cerimônia entrega a tela de resultado")
	if int(result.winner) >= 0:
		_check(spent < 30 * 70, "a cerimônia acaba com a entrevista, não no limite de tempo (%d quadros)" % spent)
	print("%s: %s no round %d, %d quadros de cerimônia" % ["título" if title else "quatro rounds", String(result.method), int(result.round), spent])


func _ready() -> void:
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	AppSettings.reduce_motion = false
	UIManager.goto("menu")
	UIManager.push("boxing", {"path": path, "seed": 78})
	var home = UIManager.current()
	await _night(home, true)
	UIManager.back()
	await get_tree().process_frame
	await _night(home, false)
	print("Cerimônia do boxe • %d verificações, %d falhas" % [checks, failures])
	UIManager.goto("menu")
	for frame in 12:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	get_tree().quit(1 if failures else 0)
