extends Node3D
## godot --headless --fixed-fps 60 --path . -- --tool=corrida_test
## Corrida de monoposto: linha de corrida e velocidades do traçado, um carro sozinho dando volta com
## a física completa, e a prova inteira no jogo (inscrição, grid, luzes, ultrapassagens, voltas,
## classificação, prêmio, partida salva e volta ao paddock). Usa uma pista de teste suspensa.
## --so=pista faz só a primeira parte e --so=mapa corre no autódromo do mapa, com o chão, os
## guard-rails e a mesa de inscrição de lá. Com Vulkan e --out=pasta
## salva fotos da largada e do painel.

const HIGH := 400.0
const SHAPE := [[0, 0], [260, 0], [420, 12], [492, 80], [470, 170], [360, 200], [300, 262], [360, 340], [330, 430], [200, 452], [60, 420],
	[-20, 340], [-130, 330], [-190, 400], [-300, 420], [-392, 340], [-380, 200], [-300, 150], [-330, 60], [-260, 0]]

var g: Node
var race: RaceDay
var checks := 0
var failures := 0
var only := ""
var output := ""


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for o in OS.get_cmdline_user_args():
		if o.begins_with("--so="):
			only = o.trim_prefix("--so=")
		if o.begins_with("--out=") and DisplayServer.get_name() != "headless":
			output = o.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FALHA  ", label)


func _track() -> RaceTrack:
	var p := PackedVector3Array()
	var n := SHAPE.size()
	for i in n:
		var c := [SHAPE[posmod(i - 1, n)], SHAPE[i], SHAPE[(i + 1) % n], SHAPE[(i + 2) % n]].map(func(q: Array) -> Vector3: return Vector3(q[0], HIGH, q[1]) * Vector3(1.25, 1, 1.25))
		var steps := int((c[1] as Vector3).distance_to(c[2]) / 8.0)
		for k in steps:
			p.append((c[1] as Vector3).cubic_interpolate(c[2], c[0], c[3], k / float(steps)))
	p.append(p[0])
	var t := RaceTrack.new()
	t.build(p, Vector2(30, 0), Vector2(1, 0), 7.0)
	return t


func _floor() -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3000, 2, 3000)
	cs.shape = box
	body.add_child(cs)
	body.position = Vector3(0, HIGH - 1.0, 0)
	add_child(body)


## Asfalto, faixas e grama só para as fotos.
func _paint(t: RaceTrack) -> void:
	var b := MeshBatch.new()
	var road := Mats.surface("asfalto")
	var white := Mats.painted(Color(0.9, 0.9, 0.88), 0.6)
	b.quad(Vector3(-1100, HIGH - 0.06, -900), Vector3(1100, HIGH - 0.06, -900), Vector3(1100, HIGH - 0.06, 1400), Vector3(-1100, HIGH - 0.06, 1400), Vector3.UP, Mats.surface("grama"))
	var m := t.pts.size()
	for i in m:
		var j := (i + 1) % m
		b.quad(t.pts[i] - t.left[i] * 7.2, t.pts[j] - t.left[j] * 7.2, t.pts[j] + t.left[j] * 7.2, t.pts[i] + t.left[i] * 7.2, Vector3.UP, road)
		for s: float in [-6.9, 6.9]:
			var up := Vector3.UP * 0.01
			b.quad(t.pts[i] + t.left[i] * (s - 0.1) + up, t.pts[j] + t.left[j] * (s - 0.1) + up, t.pts[j] + t.left[j] * (s + 0.1) + up, t.pts[i] + t.left[i] * (s + 0.1) + up, Vector3.UP, white)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	add_child(mi)


func _paved(v: Vehicle) -> void:
	v.chassis.fixed_ground = {"tipo": "pavimento", "atrito": 1.0}


func _run() -> void:
	if output != "":
		get_viewport().disable_3d = true
	if only == "mapa":
		await _event(null)
	else:
		var t := _track()
		_shape(t)
		_floor()
		if output != "":
			_paint(t)
		await get_tree().physics_frame
		await _solo(t)
		# o traçado do autódromo do mapa, sobre o mesmo chão liso
		var data := WorldData.new()
		data.load_all()
		var real := RaceTrack.of(data)
		if real:
			for i in real.pts.size():
				real.pts[i] += Vector3(-4950, HIGH - real.pts[i].y, 0)
			real.plan(DB.vehicles["formula"], RaceTrack.cfg()["pilotagem"]["curva"], RaceTrack.cfg()["pilotagem"]["freio"])
			await _solo(real)
		if only != "pista":
			await _event(t)
	print("CORRIDA · %d verificações · %d falhas" % [checks, failures])
	if output != "":
		OS.kill(OS.get_process_id())
	get_tree().quit(1 if failures else 0)


func _shape(t: RaceTrack) -> void:
	var conf := RaceTrack.cfg()
	t.plan(DB.vehicles["formula"], conf["pilotagem"]["curva"], conf["pilotagem"]["freio"])
	var slow := INF
	var fast := 0.0
	var secs := 0.0
	var jump := 0.0
	var out := 0.0
	for i in t.pts.size():
		slow = minf(slow, t.speed[i])
		fast = maxf(fast, t.speed[i])
		secs += t.total / t.pts.size() / t.speed[i]
		out = maxf(out, absf(t.line[i]))
		jump = maxf(jump, absf(t.line[i] - t.line[i - 1]))
	print("Pista %.0f m, linha até %.1f m do centro, de %.0f a %.0f km/h, volta teórica %.1f s" % [t.total, out, slow * 3.6, fast * 3.6, secs])
	_check(out <= t.half - RaceTrack.MARGIN + 0.01 and out > 2.0, "Linha de corrida dentro da pista")
	_check(jump < 0.9, "Linha de corrida sem degrau (%.2f)" % jump)
	_check(slow * 3.6 > 45.0 and fast * 3.6 > 250.0, "Curva lenta e reta rápida")
	var q := t.locate(t.at(500.0, 3.0))
	_check(absf(q.x - 500.0) < 0.6 and absf(q.y - 3.0) < 0.3, "Posição na pista: %s" % q)
	_check((t.at(20.0) - t.at(0.0)).x > 15.0, "Sentido da prova")
	_check(t.at(0.0).distance_to(Vector3(30, HIGH, 0)) < 1.0, "Linha de largada no lugar")
	_check(t.slot(0, 8, 3).basis.z.dot(t.heading(0.0)) > 0.98, "Carro do grid virado para a frente")


func _solo(t: RaceTrack) -> void:
	race = RaceDay.new()
	race.conf = RaceTrack.cfg()
	race.track = t
	race.set_physics_process(false)
	add_child(race)
	var r := RaceDay.Racer.new()
	r.skill = 0.985
	r.v = Vehicle.new()
	r.v.setup(DB.vehicles["formula"], Color.RED, {"equipe": 0})
	add_child(r.v)
	r.v.global_transform = t.slot(0, 8, 3)
	_paved(r.v)
	r.v.set_mode(Vehicle.RACE)
	r.real = true
	r.s = t.locate(r.v.global_position).x
	r.dist = t.gap(r.s, 0.0)
	race.cars.append(r)
	race.state = RaceDay.RACING
	race.laps = 9
	var top := 0.0
	var wide := 0.0
	var wide_at := 0.0
	var off := {}                      # trecho de 50 m -> maior distância do centro acima do limite
	var t100 := 0.0
	var secs := 0.0
	while r.laps < 2 and secs < 260.0:
		await get_tree().physics_frame
		var d := get_physics_process_delta_time()
		secs += d
		race.clock += d
		race._track_progress(r, d)
		race._wheel(r, race._pace(r, d), d)
		top = maxf(top, r.v.speed)
		if t100 == 0.0 and r.v.speed > 27.8:
			t100 = secs
		if absf(r.lat) > wide:
			wide = absf(r.lat)
			wide_at = r.s
		if absf(r.lat) > t.half - 1.0:
			var part := int(r.s / 50.0) * 50
			off[part] = maxf(off.get(part, 0.0), absf(r.lat))
	print("Sozinho: 0 a 100 em %.1f s, máxima %.0f km/h, voltas %.1f e %.1f s, até %.1f m do centro (em %.0f m)" % [t100, top * 3.6, r.best, r.last, wide, wide_at])
	if not off.is_empty():
		print("  roda fora do asfalto em ", off)
	_check(r.laps == 2, "Completa duas voltas")
	_check(t100 > 1.6 and t100 < 3.6, "0 a 100 de carro de fórmula")
	_check(wide < t.half + 0.6, "Fica na pista")
	r.v.queue_free()
	race.cars.clear()
	race.queue_free()
	await get_tree().physics_frame


func _event(t: RaceTrack) -> void:
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	if not g.built:
		await g.ready_to_play
	race = g.race
	_check(race != null, "Corridas no jogo")
	if race.track:
		print("Pista do mapa: %.0f m" % race.track.total)
		_check(race.track.total > 3000.0, "Autódromo do mapa com tamanho de verdade")
		_shape_map(race.track)
	if t:
		race.use_track(t)
		race.conf["pista"]["inscricao"] = [30, 20]
	elif race.track == null:
		_check(false, "O mapa não tem autódromo")
		return
	Clock.advance(fposmod(600.0 - Clock.minute_of_day(), 1440.0))
	var pl: Player = g.player
	pl.global_position = race.desk() + Vector3.UP * 0.2
	if t == null:
		g.teleport_player(Vector2(race.desk().x, race.desk().z))
		for i in 60:
			await get_tree().physics_frame
		print("Mesa de inscrição em %s, chão %.2f" % [pl.global_position, g.costa.ground_height(pl.global_position.x, pl.global_position.z)])
	await get_tree().physics_frame
	_check(race.prompt() == "E  Correr no autódromo", "Mesa de inscrição: " + race.prompt())
	race.interact()
	_check(race.window.visible and get_tree().paused, "Janela de inscrição")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(get_viewport().get_visible_rect().encloses(race.window._screen.find_child("Quadro", true, false).get_global_rect()), "Inscrição cabe na tela")
	await _shot("inscricao")
	Game.add_money(-Game.money)
	race.window._start()
	_check(race.state == RaceDay.IDLE and race.window._feedback.text.begins_with("Faltam"), "Sem dinheiro não corre")
	Game.add_money(100000)
	race.window.n_laps = 3
	race.window._start()
	_check(Game.money == 100000 - race.price(false) and race.cars.size() == 12, "Doze carros no grid")
	_check(pl.mode == Player.DRIVE and pl.vehicle == race.mine.v, "Jogador no carro")
	var names := {}
	for r in race.cars:
		if t:
			_paved(r.v)
		names[r.number] = true
		r.v.crashed.connect(func(dv: float, o: Object) -> void: print("  %.1f s carro %d (%s) bate %.1f em %s, s %.0f lat %.1f v %.0f saúde %.0f" % [race.clock, r.number, "eu" if r.me else ("real" if r.real else "trilho"), dv, _label(o), r.s, r.lat, r.v.speed * 3.6, r.v.health]))
		if not r.me:
			_check(r.person != null and r.person.is_adult() and r.person.ride.get("v") == r.v, "Piloto de verdade no carro %d" % r.number)
	_check(names.size() == 12, "Números diferentes")
	race.laps = 2
	var lit := false
	var secs := 0.0
	while race.state < RaceDay.RACING and secs < 20.0:
		await get_tree().physics_frame
		secs += 1.0 / 60.0
		if race.lamps == 4 and output != "" and not lit:
			lit = true
			await _shot("largada")
	_check(race.state == RaceDay.RACING and secs > 7.0, "Cinco luzes e largada (%.1f s)" % secs)
	# o jogador corre pelo mesmo piloto automático dos adversários, um pouco mais rápido
	var me := race.mine
	me.skill = 1.0
	pl.set_physics_process(false)
	var passes := 0
	var first := race.place(me)
	var was := first
	var worst := 0.0
	var real := 0
	var frames := 0
	var paved := 0
	var top := 0.0
	while me.finish == 0.0 and not me.out and secs < 400.0:
		await get_tree().physics_frame
		var d := 1.0 / 60.0
		secs += d
		race._wheel(me, race._pace(me, d), d)
		pl.global_position = me.v.global_position
		var now := race.place(me)
		if now < was:
			passes += 1
		was = now
		worst = maxf(worst, absf(me.lat))
		frames += 1
		top = maxf(top, me.v.speed)
		if me.v.chassis._paved >= 0.5:
			paved += 1
		real += race.cars.filter(func(r: RaceDay.Racer) -> bool: return r.real).size()
		if output != "" and frames in [240, 1500]:
			await _shot("corrida_%d" % frames)
	var hurt := race.cars.filter(func(r: RaceDay.Racer) -> bool: return r.out).size()
	print("Prova: largou em %dº, chegou em %dº, %d posições ganhas, melhor volta %.1f s, %d abandonos, %.1f adversários com física completa por quadro, até %.1f m do centro" % [first, race.place(me), passes, me.best, hurt, real / float(maxi(frames, 1)), worst])
	_check(me.finish > 0.0 and me.laps == 2, "Jogador completa a prova")
	_check(passes > 0, "Há ultrapassagem")
	if t == null:
		print("Asfalto sob o carro em %.1f%% da prova, velocidade máxima %.0f km/h" % [100.0 * paved / maxi(frames, 1), top * 3.6])
		_check(paved > frames * 0.9, "O autódromo conta como asfalto")
	_check(hurt <= 3, "Poucos abandonos")
	var rank := race.ranking()
	for i in rank.size() - 1:
		_check(rank[i].out or rank[i + 1].out or rank[i].finish > 0.0 or rank[i + 1].finish == 0.0, "Classificação em ordem")
	var due := race.prize()
	var before := Game.money
	for i in 260:
		await get_tree().physics_frame
		if race.window.visible:
			break
	_check(race.window.visible, "Quadro de resultado")
	_check(Game.money >= before and due >= 0, "Prêmio pago")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(get_viewport().get_visible_rect().encloses(race.window._screen.find_child("Quadro", true, false).get_global_rect()), "Resultado cabe na tela")
	await _shot("resultado")
	_check(int(race.record["corridas"]) == 1 and float(race.record["volta"]) > 0.0, "Recorde anotado")
	pl.set_physics_process(true)
	race.window.close()
	_check(race.state == RaceDay.IDLE and race.cars.is_empty() and pl.mode == Player.FOOT, "De volta ao paddock a pé")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(race.snapshot()))
	race.record["volta"] = 0.0
	race.restore(saved)
	_check(float(race.record["volta"]) > 0.0, "Recorde na partida salva")


## A pista do mapa: linha contínua e chão asfaltado embaixo.
func _shape_map(t: RaceTrack) -> void:
	var step := 0.0
	for i in t.pts.size():
		step = maxf(step, absf(t.pts[i].y - t.pts[i - 1].y))
	_check(step < 0.5, "Pista do mapa sem degrau (%.2f)" % step)


## Para achar no mapa o que foi atingido.
func _label(o: Object) -> String:
	if not o is Node3D or o is Vehicle:
		return str(o.name) if o is Node else str(o)
	var n := o as Node3D
	return "%s em %s, dono %s" % [n.name, n.global_position.round(), n.get_parent().name]


func _shot(label: String) -> void:
	if output == "":
		return
	get_viewport().disable_3d = false
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output.path_join(label + ".png"))
	get_viewport().disable_3d = true
