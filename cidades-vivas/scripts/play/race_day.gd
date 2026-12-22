class_name RaceDay
extends Node3D
## Corridas de monoposto no autódromo: inscrição, grid, luzes de largada, adversários, contagem de
## voltas, classificação, prêmio e recorde. Aos domingos à tarde a prova acontece sozinha, com os
## pilotos das equipes, e o jogador pode assistir.
##
## Perto do jogador o adversário dirige de verdade (Vehicle.drive, com pneu, batida e vácuo); longe,
## onde o chão nem está carregado, ele segue a mesma linha e a mesma velocidade sobre o traçado.

enum {IDLE, GRID, LIGHTS, RACING, DONE}

const NEAR := 150.0            ## dentro disto o adversário usa a física completa
const FAR := 190.0
const SIGN_REACH := 4.0
const SHOW_RANGE := 900.0      ## prova de domingo só monta com o jogador por perto
const CLEAR := 420.0


class Racer:
	var v: Vehicle
	var person: Person
	var name := ""
	var number := 0
	var team := 0
	var me := false
	var s := 0.0               ## posição na volta (m)
	var lat := 0.0
	var dist := 0.0            ## metros desde a largada (negativo no grid)
	var laps := 0
	var lap_t := 0.0
	var last := 0.0
	var best := 0.0
	var finish := 0.0          ## tempo total; 0 = ainda correndo
	var penalty := 0.0
	var out := false           ## abandonou
	var skill := 0.95
	var side := 0.0            ## desvio da linha para ultrapassar
	var real := false          ## física completa
	var stuck := 0.0
	var react := 0.0
	var wobble := 0.0


var game: Node
var track: RaceTrack
var conf: Dictionary = {}
var state := IDLE
var cars: Array[Racer] = []
var mine: Racer
var laps := 3
var clock := 0.0               ## tempo de prova (s)
var lamps := 0                 ## luzes vermelhas acesas
var window: CanvasLayer
var hud: CanvasLayer
var record := {"volta": 0.0, "piloto": "", "corridas": 0, "vitorias": 0, "podios": 0, "minha": 0.0}
var show_day := -1             ## último domingo em que a prova das equipes já correu
var _wait := 0.0
var _hold := 0.0
var _t := 0.0
var _go_text := 0.0
var _foot := 0.0
var _rng := RandomNumberGenerator.new()


func setup(g: Node) -> void:
	game = g
	conf = RaceTrack.cfg()
	_rng.seed = hash("autodromo")
	if g.get("costa") and g.costa:
		track = RaceTrack.of(g.costa.data)
	_plan()
	window = preload("res://scripts/ui/race_window.gd").new()
	window.name = "Inscricao"
	add_child(window)
	window.setup(g, self)
	hud = preload("res://scripts/ui/race_hud.gd").new()
	hud.name = "PainelDaCorrida"
	add_child(hud)
	hud.setup(self)


## Outra pista (testes) no lugar da que vem do mapa.
func use_track(t: RaceTrack) -> void:
	track = t
	_plan()


func _plan() -> void:
	if track:
		track.plan(DB.vehicles[String(conf["carro"])], float(conf["pilotagem"]["curva"]), float(conf["pilotagem"]["freio"]))


# ------------------------------------------------------------------ inscrição

func desk() -> Vector3:
	var q: Array = conf["pista"]["inscricao"]
	var y := track.at(0.0).y
	return Vector3(q[0], y, q[1])


func open_now() -> bool:
	var h: Array = conf["prova"]["horario"]
	return Clock.hour_f() >= float(h[0]) and Clock.hour_f() < float(h[1])


func prompt() -> String:
	if track == null or window.visible or state != IDLE or game.player.mode != Player.FOOT:
		return ""
	var at: Vector3 = game.player.global_position
	if at.distance_to(desk()) > SIGN_REACH:
		return ""
	if not open_now():
		return "Autódromo fechado. A pista abre das %dh às %dh." % [int(conf["prova"]["horario"][0]), int(conf["prova"]["horario"][1])]
	return "E  Correr no autódromo"


func interact() -> void:
	if prompt().begins_with("E  "):
		window.enroll()


## Motivo para não correr agora (vazio = pode).
func refusal(practice: bool) -> String:
	if state != IDLE:
		return "Há uma prova em andamento."
	if not open_now():
		return "A pista está fechada agora."
	if Game.wanted > 0:
		return "A direção de prova não aceita quem está sendo procurado."
	var fee := price(practice)
	if Game.money < fee:
		return "Faltam R$ %d para a inscrição." % (fee - Game.money)
	return ""


func price(practice: bool) -> int:
	return int(conf["prova"]["inscricao"]) / (4 if practice else 1)


## Começa a prova do jogador. `n_laps` 0 = treino livre, sozinho na pista.
func enter(n_laps: int, level: String, team: int) -> String:
	var no := refusal(n_laps == 0)
	if no != "":
		return no
	Game.add_money(-price(n_laps == 0))
	laps = n_laps
	var total := 1 if n_laps == 0 else int(conf["prova"]["grid"])
	_line_up(total, level, team, true)
	return ""


# ------------------------------------------------------------------ grid

func _line_up(total: int, level: String, team: int, with_player: bool) -> void:
	_sweep()
	var base := float(conf["pilotagem"]["niveis"][level])
	var teams: Array = conf["equipes"]
	# as melhores equipes largam na frente; o jogador sai do fim do grid
	var entries: Array = []
	for i in teams.size():
		for car in 2:
			if with_player and i == team and car == 1:
				continue
			entries.append([i, car, float(teams[i]["nivel"]) + _rng.randf_range(-0.05, 0.05)])
	entries.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	entries.resize(total - (1 if with_player else 0))
	if with_player:
		entries.append([team, 1, 1.0])
	var step := float(conf["prova"]["passo_grid"])
	var side := float(conf["prova"]["lado_grid"])
	for i in entries.size():
		var e: Array = entries[i]
		var r := Racer.new()
		r.team = e[0]
		r.number = 2 + int(e[0]) * 10 + int(e[1]) * 5 + int(e[0]) % 3
		r.me = with_player and i == entries.size() - 1
		var t: Dictionary = teams[r.team]
		var kind := String(conf["carro"])
		r.v = game.traffic.make_vehicle(kind, Color(String(t["cor"])), {"equipe": r.team})
		FormulaBuilder.set_number(r.v.parts.root, r.number)
		var xf := track.slot(i, step, side)
		r.v.global_transform = xf
		r.v.set_mode(Vehicle.PARKED)
		r.v.locked = false
		r.v.crashed.connect(_on_hit.bind(r))
		var q := track.locate(xf.origin)
		r.s = q.x
		r.lat = q.y
		r.dist = track.gap(q.x, 0.0)
		r.skill = base * (1.0 - (1.0 - float(t["nivel"])) * 0.22) * _rng.randf_range(0.992, 1.008)
		r.react = _rng.randf_range(0.12, 0.34)
		r.wobble = _rng.randf() * TAU
		cars.append(r)
		if r.me:
			mine = r
			r.name = String(game.profile.get("nome", "Você")) if "profile" in game and game.profile else "Você"
			_seat_player(r)
		else:
			_seat_driver(r)
	clock = 0.0
	lamps = 0
	_hold = 0.0
	state = GRID
	_wait = 2.5


func _seat_player(r: Racer) -> void:
	var p: Player = game.player
	p.release_for_teleport()
	game.place_at(r.v.global_position, p)
	p._take_vehicle(r.v)
	RiderHelmet.take_off(p.body)


## Piloto é gente da simulação, com macacão nas cores da equipe.
func _seat_driver(r: Racer) -> void:
	r.name = "Piloto %d" % r.number
	if not game.get("crew") or game.crew == null:
		return
	var p: Person = game.crew._get_visitor("piloto", 20, 39, "Porto Aurora")
	var team: Dictionary = conf["equipes"][r.team]
	if p.work_looks.is_empty():
		p.work_looks = p.looks.duplicate()
	p.work_looks["cor_blusa"] = String(team["cor"])
	p.work_looks["cor_calca"] = String(team["cor"])
	p.in_uniform = true
	p.looks_rev += 1
	p.set_meta("capacete", String(team["cor2"]))
	p.ride = {"v": r.v, "seat": 0}
	p.state = Person.RIDE
	p.bid = -1
	p.floor_i = 0
	p.pos = r.v.global_position
	p.yaw = r.v.rotation.y
	p.pose = "dirigir"
	p.label = "Correndo pela %s" % team["nome"]
	r.v.driver_id = p.id
	r.person = p
	r.name = "%s. %s" % [p.first.left(1), p.last.get_slice(" ", p.last.get_slice_count(" ") - 1)]


## Tira os carros da pista e devolve cada piloto à vida dele.
func _sweep() -> void:
	for r in cars:
		if r.person:
			r.person.ride = {}
			r.person.state = Person.AWAY
			r.person.in_uniform = false
			r.person.label = "Fora da cidade (mora em %s)" % r.person.origin
		if is_instance_valid(r.v):
			if game.player.vehicle == r.v:
				game.player.release_for_teleport()
			r.v.queue_free()
	cars.clear()
	mine = null
	state = IDLE


# ------------------------------------------------------------------ andamento

func _physics_process(delta: float) -> void:
	if track == null or game == null or game.player == null:
		return
	match state:
		IDLE:
			_t -= delta
			if _t <= 0.0:
				_t = 2.0
				_sunday()
			return
		GRID:
			_wait -= delta
			if _wait <= 0.0:
				state = LIGHTS
				_wait = float(conf["prova"]["intervalo_luz"])
		LIGHTS:
			_lights(delta)
		RACING, DONE:
			clock += delta
	var focus: Vector3 = game.player.global_position
	for r in cars:
		_track_progress(r, delta)
	for r in cars:
		if not r.me:
			_drive(r, delta, focus)
			if r.person:
				r.person.pos = r.v.global_position
				r.person.yaw = r.v.rotation.y
	_go_text = maxf(_go_text - delta, 0.0)
	if mine:
		_watch_player(delta)
	elif state >= RACING:
		_watch_show()


func _lights(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	var n := int(conf["prova"]["luzes"])
	if lamps < n:
		lamps += 1
		hud.beep(false)
		var pause: Array = conf["prova"]["espera"]
		_wait = float(conf["prova"]["intervalo_luz"]) if lamps < n else _rng.randf_range(pause[0], pause[1])
		return
	lamps = 0
	state = RACING
	clock = 0.0
	_go_text = 1.6
	hud.beep(true)
	if mine and mine.dist > track.gap(track.locate(_slot_of(mine)).x, 0.0) + 0.7:
		mine.penalty = 5.0
		game.hud.toast("Queimou a largada: 5 segundos de punição.", "crime")


func _slot_of(r: Racer) -> Vector3:
	return track.slot(cars.find(r), float(conf["prova"]["passo_grid"]), float(conf["prova"]["lado_grid"])).origin


func _track_progress(r: Racer, delta: float) -> void:
	if not is_instance_valid(r.v):
		r.out = true
		return
	if r.me or r.real:
		var q := track.locate(r.v.global_position, r.s)
		var ds := track.gap(q.x, r.s)
		# cortar caminho não conta: a distância só avança com quem anda pela pista
		if absf(ds) < maxf(12.0, absf(r.v.speed) * delta * 5.0) and absf(q.y) < track.half + 25.0:
			r.dist += ds
			r.s = q.x
		r.lat = q.y
	if state < RACING or r.finish > 0.0 or r.out:
		return
	r.lap_t += delta
	if r.dist >= (r.laps + 1) * track.total:
		r.laps += 1
		r.last = r.lap_t
		r.lap_t = 0.0
		if r.best == 0.0 or r.last < r.best:
			r.best = r.last
		_note_lap(r)
		if laps > 0 and (r.laps >= laps or _someone_done()):
			r.finish = clock + r.penalty
			if state == RACING and r == ranking()[0]:
				state = DONE
			if r.me:
				_finish_player()


func _someone_done() -> bool:
	for r in cars:
		if r.finish > 0.0:
			return true
	return false


func _note_lap(r: Racer) -> void:
	if float(record["volta"]) == 0.0 or r.last < float(record["volta"]):
		record["volta"] = r.last
		record["piloto"] = r.name
		if r.me:
			game.hud.toast("Novo recorde da pista: %s." % stamp(r.last), "info")
	if r.me and (float(record["minha"]) == 0.0 or r.last < float(record["minha"])):
		record["minha"] = r.last


static func stamp(t: float) -> String:
	return "%d:%06.3f" % [int(t) / 60, fmod(t, 60.0)]


## Quem está na frente: primeiro quem recebeu a bandeirada, depois a distância percorrida.
func ranking() -> Array[Racer]:
	var out := cars.duplicate()
	out.sort_custom(func(a: Racer, b: Racer) -> bool:
		if a.out != b.out:
			return b.out
		if (a.finish > 0.0) != (b.finish > 0.0):
			return a.finish > 0.0
		if a.finish > 0.0:
			return a.laps > b.laps if a.laps != b.laps else a.finish < b.finish
		return a.dist > b.dist)
	return out


func place(r: Racer) -> int:
	return ranking().find(r) + 1


# ------------------------------------------------------------------ adversários

func _drive(r: Racer, delta: float, focus: Vector3) -> void:
	if r.out:
		return
	if state == GRID or state == LIGHTS or (state >= RACING and clock < r.react):
		return
	var d := r.v.global_position.distance_to(focus)
	if r.real and d > FAR:
		r.real = false
	elif not r.real and d < NEAR and _ground(r.v):
		r.real = true
		r.v.set_mode(Vehicle.RACE)
		r.v.chassis.v_lat = 0.0
		r.v.chassis.yaw_rate = 0.0
	var top := _pace(r, delta)
	if r.finish > 0.0:
		top *= 0.55        # volta de desaceleração
	if r.real:
		_wheel(r, top, delta)
	else:
		_rail(r, top, delta)


## Velocidade desejada aqui e escolha de lado para passar quem está na frente.
func _pace(r: Racer, delta: float) -> float:
	var v := absf(r.v.speed)
	var want := track.speed_at(r.s + v * 0.08) * r.skill
	var goal := 0.0
	var my_line := track.line_at(r.s)
	var lim := track.half - RaceTrack.MARGIN
	var pil: Dictionary = conf["pilotagem"]
	for o in cars:
		if o == r or o.out or not is_instance_valid(o.v):
			continue
		var g := track.gap(o.s, r.s)
		var their := maxf(o.v.speed, 0.0)
		# espaço para baixar até a velocidade dele com folga
		var room := maxf(v * v - their * their, 0.0) / 36.0
		if g < -5.0 or g > float(pil["atras"]) + maxf(v * 0.35, room):
			continue
		var apart := o.lat - r.lat
		var beside := float(pil["lado"])
		if g < 5.5:
			# lado a lado: cada um segura a sua faixa
			if absf(apart) < beside + 0.3:
				goal = (o.lat - signf(apart if apart != 0.0 else 1.0) * (beside + 0.35)) - my_line
			continue
		if absf(o.lat - (my_line + r.side)) > beside:
			continue
		# escolhe o lado com mais pista livre
		var room_l := lim - o.lat
		var room_r := lim + o.lat
		var way := 1.0 if room_l > room_r else -1.0
		if maxf(room_l, room_r) > beside:
			goal = o.lat + way * (beside + 0.2) - my_line
		if absf(apart) < beside - 0.1:
			want = minf(want, sqrt(their * their + 36.0 * maxf(g - 6.8, 0.0)) if g > 6.8 else their - 2.0)
	r.side = move_toward(r.side, goal, delta * (3.4 if goal != 0.0 else 1.1))
	r.side = clampf(r.side, -lim - my_line, lim - my_line)
	if absf(r.side) > 0.8:
		want *= 0.975
	return want


func _wheel(r: Racer, top: float, delta: float) -> void:
	var v := r.v
	var sp := maxf(v.speed, 0.0)
	var pil: Dictionary = conf["pilotagem"]
	# acelera de lado o que a curva pede, mais a correção do que falta para a linha (mola com
	# amortecedor); o ângulo da roda sai dessa aceleração
	var soon := r.s + sp * 0.16
	var aim := track.line_at(soon) + r.side
	var h := track.heading(r.s)
	var drift := v.velocity.dot(Vector3(h.z, 0.0, -h.x)) - (track.line_at(r.s + 4.0) - track.line_at(r.s)) * 0.25 * sp
	var reach := 9.8 * v.chassis.grip * v.power.tire
	var push := clampf((track.line_at(r.s) + r.side - r.lat) * float(pil["mola"]), -reach * 0.45, reach * 0.45) - drift * float(pil["amortece"])
	var pull := clampf(sp * sp * track.bend_at(soon) + push, -reach, reach)
	var angle := atan(v.chassis.wheelbase() * pull / maxf(sp * sp, 60.0))
	# a traseira começou a girar mais do que a curva pede: volante contra
	angle += clampf(pull / maxf(sp, 8.0) - v.chassis.yaw_rate, -0.6, 0.6) * float(pil["contra"])
	if sp < 9.0:
		var q := v.to_local(track.at(r.s + 9.0, aim))
		angle = atan2(q.x, maxf(q.z, 0.1)) * 0.8
	var steer := clampf(angle / maxf(v.chassis.steer_limit(sp), 0.02), -1.0, 1.0)
	steer += sin(clock * 0.7 + r.wobble) * float(pil["erro"]) * (1.0 - r.skill)
	var over := sp - top
	var gas := clampf(0.35 - over * 0.45, 0.0, 1.0)
	var brake := clampf(over * 0.35, 0.0, 1.0) if over > 0.4 else 0.0
	if brake > 0.0:
		gas = 0.0
	# na curva, alivia o pé quando a traseira começa a soltar
	if v.chassis.sliding > 0.25:
		gas = minf(gas, 0.35)
		brake *= 0.45
	if r.stuck > 1.6:
		v.drive(delta, 0.0, 1.0, -steer, false)       # ré para sair de onde bateu
	else:
		v.drive(delta, gas, brake, steer, false)
	r.stuck = r.stuck + delta if absf(v.speed) < 1.5 and top > 8.0 else maxf(r.stuck - delta * 0.8, 0.0)
	if v.health <= 0.0 or r.stuck > 6.0 or absf(r.lat) > track.half + 22.0 or v.global_position.y < track.at(r.s).y - 6.0:
		if v.health <= 0.0:
			_retire(r)
		else:
			_put_back(r)


## Sem chão carregado: anda sobre a linha, com a aceleração e o freio do mesmo carro.
func _rail(r: Racer, top: float, delta: float) -> void:
	var v := r.v
	var sp := maxf(v.speed, 0.0)
	if sp > top:
		sp = maxf(sp - float(v.def["freio"]) * 0.8 * delta, top)
	else:
		sp = minf(v.power.push(sp, 1.0, float(v.def["acel"]), delta), top)
	r.s = fposmod(r.s + sp * delta, track.total)
	r.dist += sp * delta
	r.lat = lerpf(r.lat, track.line_at(r.s) + r.side, clampf(delta * 3.0, 0.0, 1.0))
	var here := track.at(r.s, r.lat)
	var ahead := track.at(r.s + 4.0, lerpf(r.lat, track.line_at(r.s + 4.0) + r.side, 0.25))
	v.global_position = here
	if ahead.distance_squared_to(here) > 0.01:
		v.look_at(here * 2.0 - ahead, Vector3.UP)
	v.speed = sp
	v.velocity = v.global_transform.basis.z * sp
	v.spin_wheels(sp * delta)


func _ground(v: Vehicle) -> bool:
	var q := PhysicsRayQueryParameters3D.create(v.global_position + Vector3.UP, v.global_position + Vector3.DOWN * 1.5, 1)
	return not v.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## O resgate põe o carro de volta no meio da pista, parado, num trecho sem ninguém em cima.
func _put_back(r: Racer) -> void:
	var s := r.s
	for k in 12:
		var clear := true
		for o in cars:
			if o != r and not o.out and absf(track.gap(o.s, s)) < 9.0:
				clear = false
		if clear:
			break
		s = fposmod(s - 8.0, track.total)
	var h := track.heading(s)
	r.v.global_transform = Transform3D(Basis.looking_at(-h, Vector3.UP), track.at(s) + Vector3.UP * 0.05)
	r.dist += track.gap(s, r.s)
	r.s = s
	r.side = 0.0
	r.stuck = 0.0
	r.v.speed = 0.0
	r.v.velocity = Vector3.ZERO
	r.v.chassis.v_lat = 0.0
	r.v.chassis.yaw_rate = 0.0
	r.v.health = maxf(r.v.health, 45.0)


func _retire(r: Racer) -> void:
	r.out = true
	r.v.set_brake(false)
	if not r.me:
		r.v.set_mode(Vehicle.PARKED)
		r.v.set_signal(Vehicle.HAZARD)
		# o fiscal leva o carro para fora da linha de corrida
		var lat := signf(r.lat if r.lat != 0.0 else 1.0) * (track.half + 4.0)
		var h := track.heading(r.s)
		r.v.global_transform = Transform3D(Basis.looking_at(-h, Vector3.UP), Vector3(track.at(r.s, lat).x, r.v.global_position.y, track.at(r.s, lat).z))


func _on_hit(_impact: float, _other: Object, r: Racer) -> void:
	if r.v.wrecked:
		_retire(r)


# ------------------------------------------------------------------ o jogador e o fim

func _watch_player(delta: float) -> void:
	var p: Player = game.player
	if p.vehicle != mine.v or p.mode != Player.DRIVE:
		# saiu do carro: uns segundos para voltar, depois é abandono
		_foot += delta
		if _foot > 6.0 or p.health <= 0.0 or p.global_position.distance_to(mine.v.global_position) > 60.0:
			_abandon()
		return
	_foot = 0.0
	if state < RACING or mine.finish > 0.0:
		return
	var lost := absf(mine.lat) > track.half + 1.5
	mine.stuck = mine.stuck + delta if absf(mine.v.speed) < 1.2 and (lost or mine.v.health <= 0.0) else 0.0
	if mine.stuck > 4.0:
		if mine.v.health <= 0.0:
			_abandon()
		else:
			_put_back(mine)
			game.hud.toast("O resgate devolveu o carro à pista.", "info")


func _finish_player() -> void:
	record["corridas"] = int(record["corridas"]) + 1
	var pos := place(mine)
	if pos == 1:
		record["vitorias"] = int(record["vitorias"]) + 1
	if pos <= 3:
		record["podios"] = int(record["podios"]) + 1
	get_tree().create_timer(2.5).timeout.connect(_results)


func _abandon() -> void:
	mine.out = laps > 0
	_results()


## Prêmio por posição e, para a melhor volta da prova, o extra.
func prize() -> int:
	if mine == null or laps == 0 or mine.out:
		return 0
	var table: Array = conf["prova"]["premios"]
	var pos := place(mine)
	var out := int(table[pos - 1]) if pos <= table.size() else 0
	var fast := true
	for r in cars:
		if r != mine and r.best > 0.0 and r.best < mine.best:
			fast = false
	return out + (int(conf["prova"]["volta_rapida"]) if fast else 0)


func _results() -> void:
	if mine == null or window.visible:
		return
	# quem ainda está na pista termina na ordem em que está
	var won := prize()
	if won > 0:
		Game.add_money(won)
	window.results(ranking(), won)


## Fecha a prova: o jogador volta a pé para a mesa de inscrição.
func leave() -> void:
	var back := desk()
	_sweep()
	game.teleport_player(Vector2(back.x, back.z))


# ------------------------------------------------------------------ prova das equipes

func _sunday() -> void:
	var day := Clock.day()
	if day == show_day or Clock.weekday() != 0:
		return
	var h := Clock.hour_f()
	if h < 14.75 or h > 16.0 or game.player.global_position.distance_to(track.at(0.0)) > SHOW_RANGE:
		return
	show_day = day
	laps = int(conf["prova"]["voltas"][-1])
	_line_up(int(conf["prova"]["grid"]), "dificil", 0, false)
	_wait = 25.0
	game.hud.toast("Domingo de corrida: a largada é daqui a pouco no autódromo.", "info")


func _watch_show() -> void:
	var far: bool = game.player.global_position.distance_to(track.at(0.0)) > SHOW_RANGE + CLEAR
	var over := true
	for r in cars:
		if not r.out and r.finish == 0.0:
			over = false
	if far or (over and clock > 30.0 and cars.all(func(r: Racer) -> bool: return r.out or clock > r.finish + 40.0)):
		var first := ranking()[0]
		if not far:
			game.hud.toast("%s, da %s, venceu a prova no autódromo." % [first.name, conf["equipes"][first.team]["nome"]], "info")
		_sweep()


func snapshot() -> Dictionary:
	return {"recorde": record.duplicate(), "domingo": show_day}


func restore(d: Dictionary) -> void:
	if state != IDLE:
		window.close()
		_sweep()
	for k: String in record:
		var v: Variant = (d.get("recorde", {}) as Dictionary).get(k, record[k])
		record[k] = int(v) if record[k] is int else v
	show_day = int(d.get("domingo", -1))
