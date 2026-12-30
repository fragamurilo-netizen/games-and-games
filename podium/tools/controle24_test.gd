extends Node
## bash tools/run.sh controle24_test
## Reproduz entradas entre quadros, janelas de luta e trajetórias sem exigir renderização.

const Fight := preload("res://scripts/sports/fight.gd")
const Fencing := preload("res://scripts/sports/fencing.gd")
const Grapple := preload("res://scripts/sports/grapple.gd")
const Boat := preload("res://scripts/sports/boat_race.gd")
const Pace := preload("res://scripts/sports/race_pace.gd")
const Edge := preload("res://scripts/sports/winter_edge.gd")
const Course := preload("res://scripts/sports/winter_line.gd")

var failures := 0
var checks := 0
var judged: Array = []


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA ", label)


func _ready() -> void:
	Ctl.bot_on = false
	Ctl.load_map({})
	Ctl.configure_aids({"ajuda": 1})
	Clips.load_all()
	_input_checks()
	_rhythm()
	_ring()
	_mat()
	_blade()
	_motion()
	_flight()
	Ctl.clear()
	print("CONTROLE 2.4 · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0 or checks < 60))


func _tap(keys: Array) -> void:
	for k: int in keys:
		var event := InputEventKey.new()
		event.pressed = true
		event.physical_keycode = k
		Ctl.feed(event)
	Ctl.poll()


func _input_checks() -> void:
	Ctl.clear()
	_tap([KEY_LEFT])
	_tap([])
	_check(Ctl.dir.is_zero_approx() and Ctl.intent_direction() == Vector2.LEFT, "soltar não anda, mantém o alvo")
	Ctl.poll(0.12)
	_check(Ctl.intent_direction().is_zero_approx(), "a direção expira")
	var q := Ctl.Command.new()
	q.put("a", Vector2.LEFT, 1.0)
	q.put("x", Vector2.RIGHT, 1.01)
	_check(q.active(1.1) and q.key == "x" and q.direction == Vector2.RIGHT, "um só comando recente")
	_check(not q.active(1.14), "comando antigo descartado")
	q.put("a", Vector2.ZERO, 1.3)
	Ctl.poll(0.01, true)
	_check(not q.active(1.31), "não vaza pela pausa")
	q.put("x", Vector2.RIGHT, 1.4)
	Ctl.clear()
	_check(not q.active(1.41), "reinício cancela")
	Ctl.bot_on = true
	q.put("a", Vector2.ZERO, 2.0)
	_check(q.active(2.0) and not q.active(2.01), "robô só no mesmo instante")
	Ctl.bot_on = false


func _rhythm() -> void:
	Ctl.clear()
	Save.d["opcoes"]["ritmo_unico"] = true
	var gen := func(i: int) -> Dictionary: return {"b": 1.0 + i, "k": "left" if i % 2 == 0 else "right"}
	var log_hit := func(n: Dictionary, _q: float, g: String) -> void: judged.append([n.k, g])
	var track := Rhythm.new(gen, log_hit, 2.0)
	_check(not track.single(), "trilhas não autorizadas ficam intactas")
	track.single_allowed = true
	_tap([KEY_C, KEY_RIGHT, KEY_LEFT])
	track.step(0.5)
	_check(judged == [["left", "perfeito"]], "um toque mesmo com três entradas")
	Ctl.continue_sample()
	track.step(0.01)
	_check(judged.size() == 1, "sustentar não repete")
	_tap([])
	_tap([KEY_C])
	track.step(0.49)
	_check(judged.size() == 2 and judged[1] == ["right", "perfeito"], "mesma tecla, outro lado")
	_tap([])
	track.step(0.72)
	_check(judged.size() == 3 and judged[2][1] == "perdeu", "a janela continua valendo")
	var fast := Rhythm.new(gen, log_hit, 5.0)
	fast.single_allowed = true
	fast.window = 0.18
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_RIGHT_SHOULDER
	pad.device = 7
	pad.pressed = true
	Ctl.feed(pad)
	Ctl.poll()
	fast.step(0.37)
	_check(judged.size() == 5 and judged[3][1] == "perdeu" and judged[4] == ["right", "perfeito"], "controle recupera a próxima nota em alta cadência")
	var obstacles := Obstacle.new()
	var bars := {"seg": 1, "t": 0.36, "tap": 0.0, "k": 7, "drive": 0.0}
	obstacles._bars(bars, null, 1.0 / 60.0, true)
	_check(bars.k == 8 and bars.seg == 2, "última barra do pentatlo com um toque")
	obstacles.free()
	Ctl.clear()
	Ctl.bot_on = true
	_check(not track.single(), "ajuda não interfere no robô")
	Ctl.bot_on = false
	var boat := Boat.new()
	boat.kay = true
	boat.run = [{"side": 1}]
	_tap([KEY_C])
	_check(boat._my_input().tap == -1, "caiaque troca o lado")
	_tap([])
	_tap([KEY_C, KEY_RIGHT])
	_check(boat._my_input().tap == 1, "caiaque aceita correção manual")
	boat.free()
	Save.d["opcoes"]["ritmo_unico"] = false
	_check(not track.single(), "opção desligada")


func _ring() -> void:
	Ctl.clear()
	var game := Fight.new()
	var player := {"st": "dor", "sta": 90.0, "pos": Vector3(2.65, 0, 2.65), "vel": Vector3(1, 0, 1), "plan": ""}
	var rival := {"pos": Vector3(2.69, 0, 2.69), "vel": Vector3.ZERO}
	game.F = [player, rival]
	_tap([KEY_C, KEY_DOWN])
	game._player()
	_check(player.st == "dor" and game.pending.key == "mergulho", "esquiva não interrompe dor")
	game.t += 0.08
	_tap([])
	player.st = "livre"
	game._player()
	_check(player.st == "esquiva" and player.dk == "mergulho" and game.pending.key == "", "esquiva na recuperação com a direção do toque")
	game._sep()
	_check(is_equal_approx(player.pos.distance_to(rival.pos), 0.72), "distância de contato")
	_check(maxf(rival.pos.x, rival.pos.z) <= game.lim + 0.00001, "ninguém ultrapassa o canto")
	_check((player.vel - rival.vel).length() < 0.0001, "absorve aproximação")
	player.merge({"st": "golpe", "k": "a", "hit": false, "t": 0.06, "sp": 1.0, "combo": 0, "buf": ""}, true)
	_tap([KEY_K, KEY_DOWN])
	game._player()
	_check(player.buf == "", "não emenda antes da abertura")
	_tap([])
	game.t += 0.08
	player.t = 0.14
	game._player()
	_check(player.buf == "b" and player.buf_low, "direto ao corpo em sequência")
	player.hit = true      # antes do contato a guarda vira finta
	_tap([KEY_Z])
	game._player()
	_check(player.buf == "", "guarda cancela a sequência")
	game.free()


func _mat() -> void:
	Ctl.clear()
	var mat := Grapple.new()
	mat.TH = {"left": [], "right": []}
	mat.previous_push = "left"
	_tap([KEY_LEFT])
	_check(mat._counter_side().is_empty(), "empurrão anterior não vira contra")
	_tap([KEY_RIGHT])
	_check(mat._counter_side() == "right", "mudança proposital vira contra")
	Ctl.clear()
	mat.bal = Vector2.LEFT * 0.65
	_check(mat._attack_side().is_empty(), "competitivo escolhe o golpe")
	Ctl.configure_aids({"ajuda": 0})
	_check(mat._attack_side() == "left", "acessível usa desequilíbrio")
	Ctl.configure_aids({"ajuda": 1})
	mat._center()
	mat._move_pair(Vector2.RIGHT, 0.3)
	var end := mat.ctr
	mat._center()
	for i in 18:
		mat._move_pair(Vector2.RIGHT, 1.0 / 60.0)
	_check(end.distance_to(mat.ctr) < 0.0001, "impulso do par independente do passo")
	mat._move_pair(Vector2.LEFT, 0.01)
	_check(mat.grip_velocity.x > 0.0, "inversão da força não inverte o corpo de imediato")
	mat.free()


func _blade() -> void:
	Ctl.clear()
	var bout := Fencing.new()
	var f := {"st": "afundo", "line": 0, "hit": false, "t": 0.09, "cool": 0.0}
	_check(not bout._simultaneous(f, 2.45, 0.0), "não dá duplo fora do alcance")
	f.t = 0.15
	_check(bout._simultaneous(f, 2.39, 0.0), "ponta chegando à distância")
	_check(not bout._simultaneous(f, 2.39, 2.0), "recuo evita duplo")
	bout.F = [f]
	_tap([KEY_SPACE, KEY_UP])
	bout._player()
	_tap([])
	f.st = "livre"
	bout.t += 0.07
	bout._player()
	_check(f.st == "finta" and f.line == 1, "toque curto preserva finta alta")
	bout.free()


func _motion() -> void:
	for mode: String in Pace.INFO:
		var a := Pace.lateral_step(mode, 0.8, -1.1, 0.2)
		var b := Pace.lateral_step(mode, 0.8, -1.1, 0.1)
		var c := Pace.lateral_step(mode, b.y, -1.1, 0.1)
		_check(absf(a.x - b.x - c.x) < 1e-5 and absf(a.y - c.y) < 1e-5, "passo lateral " + mode)
	for board in [false, true]:
		var path := Course.new(board, 1, 7)
		var edge := Edge.new(path, 0, 0, 0.7, 0.7, 0.7, 0.7, 0.6)
		edge.start(0.6)
		edge.x = path.limit - 0.00001
		edge.vx = 0.20
		edge.advance(1.0 / 120.0, 0, false, false)
		_check(edge.incidents == 1 and absf(edge.vx) < 0.20, "borda não injeta velocidade")
	var boat := Boat.new()
	for fps in [30, 60, 120]:
		var r := {"E": 1.0, "v": 0.0, "st": "drive", "ut": 0.0, "since": 0.0, "tm": 0.0, "k": 1.0, "pf": 1.0, "pw": false, "h": 0.0, "y": 0.0, "cool": 0.0, "s": 0.0, "sinc": 1.0, "cycm": 0.0, "call": 0, "lane": 0}
		for i in ceili(boat.td * fps):
			boat._phys(r, 1.0 / fps, {"hold": true, "steer": 0.0}, 0.0)
		_check(absf(1.0 - boat.D - r.E) < 1e-5 and absf(r.v - boat.td * boat.F0) < 0.002, "remada %d Hz" % fps)
	boat.free()


func _flight() -> void:
	var p := Vector3(1, 2, 0)
	var v := Vector3(18, 6, 3)
	var spin := Vector3(0, 70, 20)
	for kind: String in Bola.K:
		var flight := Voo.solto(kind, p, v, 0.5, spin)
		var q := [p, v, spin]
		for j in 60:
			q = Bola.passo(kind, q[0], q[1], q[2], Vector3.ZERO, 1.0 / 120.0)
		_check(flight.pos(0.5).distance_to(q[0]) < 0.0002 and flight.vel(0.5).distance_to(q[1]) < 0.0002, "previsão e voo " + kind)
		var vacuum := Bola.passo(kind, p, v, spin, Vector3.ZERO, 0.2, 0.0)
		_check(vacuum[2] == spin and is_equal_approx(vacuum[1].x, v.x), "sem arrasto no vácuo " + kind)
	for visc in [0.0, 0.28, 1.5]:
		var floor_ := {"rola": 0.67, "visc": visc}
		var once := Bola.rola(v, floor_, 0.6)
		var twice := Bola.rola(Bola.rola(v, floor_, 0.3), floor_, 0.3)
		_check(once.distance_to(twice) < 1e-5 and Bola.rola(v, floor_, 50.0).is_zero_approx(), "rolagem sem inversão")
