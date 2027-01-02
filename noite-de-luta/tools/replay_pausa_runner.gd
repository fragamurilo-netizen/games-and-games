extends "res://tools/pausa_runner.gd"
## O replay e os melhores momentos abertos pela pausa: a fita, os comandos, as câmeras e a volta à luta parada, que
## tem de sair igual à que entrou.
## Sem tela: godot --headless --path . --script res://tools/design_shots.gd -- --runner=replay_pausa_runner [--vista=octagon3d]
## `--boxe [--cheia]` faz o mesmo no ringue. Com tela (xvfb) e --out=DIR grava as imagens.

const DT := 1.0 / 30.0


func _deck() -> ReplayDeck:
	var top := UIManager.top_modal()
	return top.get_child(0) as ReplayDeck if top != null and top.get_child_count() > 0 else null


## A luta anda até ter lances na fita.
func _fight_on(fs: FightScreen, seconds: float) -> void:
	for i in roundi(seconds / DT):
		if fs._state != "round" or UIManager.has_modal():
			return
		fs._process(DT)
		fs._stage._process(DT)
		if fs._view3d != null:
			fs._view3d._process(DT)


func _mark(fs: FightScreen) -> Dictionary:
	var s := fs._stage
	var out := {"st": str(s.st), "act": str(s._act.get("type", "")), "p": s._act.get("p", -1.0), "queue": s._queue.size(), "clock": s._rec_clock, "t": fs._e.t, "poses": [], "bones": []}
	for r: Rig2D in s.rigs:
		out.poses.append([r.px, r.pose.duplicate(), r.feet.duplicate(), r.bruise, r.cut])
	if fs._view3d != null:
		for f: Dictionary in fs._view3d._figs:
			out.bones.append((f.shown as PackedVector3Array).duplicate() if f.has("shown") else PackedVector3Array())
			out.bones.append(PackedVector3Array([f.frame_head, f.frame_hip, f.na_glove, f.fa_glove]))
		out.bones.append(PackedVector3Array([fs._view3d._cam_pos, fs._view3d._cam_look]))
	return out


func _gap(a: Dictionary, b: Dictionary, lens := true) -> float:
	var most := 0.0
	# A última lista é a câmera.
	for i in a.bones.size() - int(not lens):
		for k in mini(a.bones[i].size(), b.bones[i].size()):
			most = maxf(most, (a.bones[i][k] as Vector3).distance_to(b.bones[i][k]))
	return most


## A luta deitada no celular em pé gira a pausa junto: o toque vai ao meio do botão já girado.
func _go(words: String) -> void:
	var b := _line(words)
	_check(b != null, "linha na pausa: " + words)
	if b != null:
		await _tap(b.get_global_transform() * (b.size * 0.5))


func _holds_object(v: Variant) -> bool:
	if v is Dictionary:
		return v.values().any(_holds_object)
	return v is Object or v is Array and v.any(_holds_object)


func _run_deck(d: ReplayDeck, seconds: float) -> void:
	for i in roundi(seconds / DT):
		d._process(DT)
		if d.view != null:
			d.view._process(DT)


## O boxe: a mesma tela, aberta pela pausa do ringue. `--cheia` abre a luta em tela cheia (deitada, no celular em pé).
func _boxing() -> void:
	AppSettings.fight_theater = OS.get_cmdline_user_args().has("--cheia")
	UIManager.goto("boxing", {"path": "user://replay-boxe-%d.cpb" % Time.get_ticks_usec(), "seed": 78})
	var home: Variant = UIManager.current()
	home._start(home.league.ladder[2][10])
	home._navigate("camp")
	home._training()
	home._book()
	home._live(home.league.pending, "career")
	var ring: Variant = UIManager.current()
	await _frames(6)
	ring._start_round()
	ring._stage.intro = false
	await _frames(2)
	ring._stage.skip()
	ring.set_process(false)
	var view := ring._display as FightView3D
	for i in roundi(float(_arg("segundos", "40")) / DT):
		if ring._state != "live" or is_instance_valid(ring._moment_card):
			break
		ring._process(DT)
		ring._stage._process(DT)
		if view != null:
			view._process(DT)
	var tape: FightTape = ring._stage.tape
	print("boxe, fita: %.1f s, %d lances, %d KB" % [tape.length(), tape.plays.size(), tape.weight() / 1000])
	_check(tape.length() > 8.0, "a fita guarda o round de boxe")
	if is_instance_valid(ring._moment_card):
		ring._moment_card.pick_index(0)
		await _frames(3)
	ring._pause_menu()
	await _shot("39_boxe_pausa")
	var home_node: Node = ring._display.get_parent()
	var box: Rect2 = ring._display.get_global_rect()
	var st := str(ring._stage.st)
	var t: float = ring._clock
	await _go("Replay")
	var d := _deck()
	_check(d != null and d.mode == "replay", "o replay abre no boxe")
	if d == null:
		return
	_run_deck(d, 1.0)
	await _shot("40_boxe_tv")
	d.playing = false
	for i in (ReplayDeck.CAMERAS.size() if d.view != null else ReplayDeck.FLAT.size()):
		d.set_camera(i)
		_run_deck(d, 0.1)
		if i in [1, 2, 6]:
			await _shot("41_boxe_camera_%d" % i)
	d.set_camera(0)
	if not tape.plays.is_empty():
		d.swap_mode()
		for i in 1800:
			_run_deck(d, DT)
			if i == 40:
				await _shot("42_boxe_lances")
			if not d.playing:
				break
		_check(not d.playing and d.play == tape.plays.size() - 1, "os lances do boxe passam todos")
	UIManager.handle_back()
	await _frames(3)
	_check(_deck() == null and _menu() != null, "o voltar devolve a pausa do boxe")
	_check(ring._display.get_parent() == home_node and ring._display.get_global_rect().is_equal_approx(box), "a imagem volta ao lugar e ao tamanho dela")
	_check(str(ring._stage.st) == st and ring._clock == t, "o round fica onde estava")
	await _shot("43_boxe_pausa")
	UIManager.handle_back()
	await _frames(12)
	_check(not UIManager.has_modal() and not ring._paused, "o round continua")
	# --- O round seguinte, no controle: a fita é a mesma e os lances do primeiro continuam lá. ---
	var kept := tape.plays.size()
	ring._skip()
	await _frames(4)
	if ring._state != "corner" or kept == 0:
		return
	ring._fight_round()
	await _frames(4)
	var live: Variant = ring._live
	ring._stage.skip()
	for i in roundi(8.0 / DT):
		live._process(DT)
		ring._stage._process(DT)
		if view != null and is_instance_valid(ring._display):
			(ring._display as FightView3D)._process(DT)
	_check(is_same(ring._stage.tape, tape) and tape.plays.size() >= kept, "a fita atravessa o intervalo: %d lances" % tape.plays.size())
	live.pause_menu()
	await _frames(16)
	_check(_line("Replay") != null, "a pausa do round no controle também tem o replay")
	await _go("Melhores momentos")
	d = _deck()
	_check(d != null and d.mode == "lances", "os melhores momentos abrem no round no controle")
	if d != null:
		_run_deck(d, 1.0)
		await _shot("44_boxe_controle")
		_check(int(d._bell[0]) == 1, "o primeiro lance é do round 1: %s" % [d._bell])
		UIManager.handle_back()
		await _frames(16)
	UIManager.handle_back()
	await _frames(12)
	_check(not live._held, "o round no controle continua")


func _quick() -> void:
	if OS.get_cmdline_user_args().has("--boxe"):
		await _boxing()
		return
	var fs := await _open(int(_arg("lado", "-1")))
	fs.set_process(false)
	_fight_on(fs, float(_arg("segundos", "40")))
	var tape := fs._stage.tape
	print("fita: %.1f s, %d quadros, %d lances, %d marcas" % [tape.length(), tape.frames.size() + tape._rolls.size() * FightTape.ROLL, tape.plays.size(), tape.marks.size()])
	print("fita comprimida: %d KB em %d rolos" % [tape.weight() / 1000, tape._rolls.size()])
	_check(tape.length() > 15.0, "a fita guarda a luta")
	_check(tape.frames.all(func(f: Dictionary) -> bool: return f.has("reel") and f.has("st")), "todo quadro tem lugar no relógio da fita")
	_check(tape._rolls.size() > 2 and tape.weight() < 90000 * tape.length(), "o que passou foi comprimido")
	var one: Dictionary = tape.frames[2]
	_check(not _holds_object(one) and str(bytes_to_var(var_to_bytes(one))) == str(one), "o quadro comprimido volta igual")
	var joint := tape._rolls[1].first()
	var two := tape.pair(joint)
	_check(two[1].reel == joint and two[0].reel == tape._rolls[0].last(), "a leitura atravessa a emenda de dois rolos")
	two = tape.pair(float(tape.frames[0].reel))
	_check(is_same(two[1], tape.frames[0]) and two[0].reel < two[1].reel, "e a emenda do rolo com os quadros abertos")
	_check(not tape.plays.is_empty(), "a luta deixou lances")
	fs._pause_menu()
	await _frames(3)
	fs.set_process(false)
	var was := _mark(fs)
	var home := fs._fight_picture().get_parent()
	await _shot("30_pausa")
	# --- Replay ---
	var clicked := Time.get_ticks_usec()
	await _go("Replay")
	print("abrir: %.0f ms" % ((Time.get_ticks_usec() - clicked) / 1000.0))
	var d := _deck()
	_check(d != null and d.mode == "replay", "o replay abre pela pausa")
	if d == null:
		return
	_check(d.playing and d.clock < d._to - 4.0, "abre tocando, uns segundos antes da pausa")
	var at := d.clock
	_run_deck(d, 1.0)
	_check(absf(d.clock - at - 1.0) < 0.3, "em 1× anda no tempo da luta: %.2f" % (d.clock - at))
	await _shot("31_replay_tv")
	await _key(KEY_SPACE)
	_check(not d.playing, "espaço para a fita")
	at = d.clock
	await _key(KEY_PERIOD)
	_check(is_equal_approx(d.clock, at + ReplayDeck.FRAME), "ponto anda um quadro")
	await _key(KEY_COMMA)
	_check(absf(d.clock - at) < 0.001, "vírgula volta um quadro")
	d.wind(-ReplayDeck.WIND)
	_run_deck(d, 1.0)
	d.wind(0.0)
	_check(d.clock < at - 1.5, "voltar a fita anda para trás")
	await _joy(JOY_BUTTON_DPAD_DOWN)
	_check(d.rate == 2, "o direcional muda a velocidade")
	await _joy(JOY_BUTTON_LEFT_SHOULDER)
	var mark: float = d.clock + ReplayDeck.RUN_UP
	_check(d.clock == d._from or tape.marks.any(func(m: Array) -> bool: return absf(float(m[0]) - mark) < 0.01), "L1 vai ao lance anterior")
	d._seek(float(tape.plays.back().at) if float(tape.plays.back().at) > d._from else d._to - 3.0)
	d.playing = false
	for i in (ReplayDeck.CAMERAS.size() if d.view != null else ReplayDeck.FLAT.size()):
		d.set_camera(i)
		_run_deck(d, 0.1)
		await _shot("32_camera_%d" % i)
	if d.view != null:
		d.orbit(Vector2(0.5, 0.1))
		_check(d.camera == ReplayDeck.FREE, "girar larga a câmera pronta")
		d.zoom(0.7)
		d.set_target(0)
		_run_deck(d, 0.6)
		await _shot("33_livre")
		_check(d.view._cam_pos.is_finite() and d.view._cam_pos.distance_to(d.view._cam_look) > 1.0, "a câmera livre tem lugar")
	# --- Melhores momentos ---
	d.set_camera(0)
	d.set_rate(ReplayDeck.NORMAL)
	await _key(KEY_TAB)
	_check(d.mode == "lances" and d.play == 0 and d._directed, "Tab troca para os melhores momentos")
	var seen := {}
	for i in 1800:
		_run_deck(d, DT)
		seen[d.play] = true
		if i == 40:
			await _shot("34_lances")
		if not d.playing:
			break
	_check(seen.size() == tape.plays.size() and not d.playing, "os lances passam todos, na ordem, e param: %d de %d" % [seen.size(), tape.plays.size()])
	await _shot("35_lances_fim")
	d.toggle()
	_check(d.play == 0, "tocar de novo volta ao primeiro")
	d._bar._go(d._bar.size.x * 0.99)
	_check(d.play == tape.plays.size() - 1 and not d._directed, "a linha do tempo leva ao último lance")
	# --- Volta ---
	UIManager.handle_back()
	await _frames(3)
	_check(_deck() == null and _menu() != null, "o voltar devolve a pausa")
	_check(fs._fight_picture().get_parent() == home, "a imagem volta para o lugar dela")
	var now := _mark(fs)
	for key: String in ["st", "act", "p", "queue", "clock", "t"]:
		_check(now[key] == was[key], "a luta volta igual: %s (%s, %s)" % [key, was[key], now[key]])
	_check(str(now.poses) == str(was.poses), "os dois voltam à mesma pose")
	print("corpo e câmera depois da volta: %.4f U" % _gap(was, now))
	_check(_gap(was, now) < 0.05, "nenhum osso sai do lugar: %.3f" % _gap(was, now))
	await _shot("36_pausa_de_novo")
	UIManager.handle_back()
	await _frames(12)
	_check(not UIManager.has_modal() and not fs._desk_paused, "a luta continua")
	# A luta já andou sozinha enquanto a pausa fechava, e a câmera pode ter cortado: vale o corpo, no passo de uma mão rápida.
	now = _mark(fs)
	_check(_gap(was, now, false) < 2.0 + 45.0 * (now.clock - was.clock), "os primeiros quadros não saltam: %.2f em %.2f s" % [_gap(was, now, false), now.clock - was.clock])
	var t := fs._clock
	_fight_on(fs, 3.0)
	_check(fs._clock > t or fs._state != "round", "o relógio volta a andar")
