extends Node
## Confere a rotina e o jeito de viver dos moradores do mapa (Routine + PlaceLife): a rua muda
## com a hora do dia, quem sai junto anda junto, quem está num lugar não fica congelado (troca de
## postura, dá uma volta, roda de conversa, pelada correndo), cada um anda no seu passo e quem
## para na faixa para de verdade (sem andar parado no lugar), a chuva tira o povo da rua, a
## madrugada fica vazia e quem passa por alguém caído no chão repara.
## Também mede a rua (o "antes e depois"): quantos na rua, quantos andando, posturas, grupos.
##   godot --headless --path . -- --tool=rotina_test [--so_medir]

var g: Node
var reg: RegionSim
var _fails := 0
var _only_measure := false
var _labels_all: Dictionary = {}
var _new_labels := ["Na padaria", "Almoçando fora", "Bebendo na porta do bar", "Na porta de casa", "Brincando na frente de casa", "Com os amigos na praça", "Passeando com a família", "Vendendo na rua", "Levando os filhos na escola", "Esperando na porta da escola"]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--so_medir":
			_only_measure = true
	_run.call_deferred()


func _fail(msg: String) -> void:
	if _only_measure:
		print("(seria falha) ", msg)
		return
	_fails += 1
	print("FALHA: ", msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame


func _to(hour: float, weekday := -1) -> void:
	## Avança o relógio até a hora pedida (e o dia da semana, 0 = domingo).
	var m := hour * 60.0 - Clock.minute_of_day()
	if m < 0.0:
		m += 1440.0
	if weekday >= 0:
		var wd := (Clock.weekday() + (1 if Clock.minute_of_day() + m >= 1440.0 else 0)) % 7
		m += float((weekday - wd + 7) % 7) * 1440.0
	Clock.advance(m)


func _around(radius: float) -> Array:
	var out: Array = []
	var pp: Vector3 = g.player.global_position
	for p: Person in reg.people:
		if p.alive() and p.state != Person.AWAY and p.state != Person.RIDE and p.pos.distance_to(pp) < radius:
			out.append(p)
	return out


func _outdoors_all() -> int:
	var n := 0
	for p: Person in reg.people:
		if p.alive() and p.state != Person.AWAY and p.state != Person.RIDE:
			n += 1
	return n


func _snap(tag: String, secs: float) -> Dictionary:
	## Olha a rua em volta do jogador por `secs` segundos, uma vez por segundo.
	var seen_n := 0.0
	var moving_n := 0.0
	var samples := 0
	var moon := 0
	var walk_samples := 0
	var poses: Dictionary = {}
	var labels: Dictionary = {}
	var pairs := 0
	var groups := 0
	var first_pos: Dictionary = {}
	var first_pose: Dictionary = {}
	var changed: Dictionary = {}
	var last: Dictionary = {}
	var paces: Dictionary = {}
	var t := 0.0
	while t < secs:
		await _secs(1.0)
		t += 1.0
		var ppl := _around(75.0)
		samples += 1
		seen_n += ppl.size()
		var walkers: Array = []
		var still: Array = []
		for p: Person in ppl:
			labels[p.label] = int(labels.get(p.label, 0)) + 1
			_labels_all[p.label] = true
			if p.state == Person.WALK or p.state == Person.FLEE:
				walk_samples += 1
				var moved := p.pos.distance_to(last.get(p.id, p.pos))
				if last.has(p.id) and p.on_screen and p.pace > 0.08 and moved < 0.03 and p.path_i < p.path.size():
					moon += 1
				if p.pace > 0.08 and moved > 0.05:
					moving_n += 1.0
					walkers.append(p)
					paces[snappedf(p.pace, 0.05)] = true
			else:
				still.append(p)
				poses[p.pose] = int(poses.get(p.pose, 0)) + 1
				if not first_pos.has(p.id):
					first_pos[p.id] = p.pos
					first_pose[p.id] = p.pose
				elif p.pos.distance_to(first_pos[p.id]) > 0.6 or p.pose != first_pose[p.id]:
					changed[p.id] = true
			last[p.id] = p.pos
		for i in walkers.size():
			for j in range(i + 1, walkers.size()):
				var a: Person = walkers[i]
				var b: Person = walkers[j]
				if a.pos.distance_to(b.pos) < 1.8 and Vector3(sin(a.yaw), 0, cos(a.yaw)).dot(Vector3(sin(b.yaw), 0, cos(b.yaw))) > 0.85:
					pairs += 1
		for p: Person in still:
			var k := 0
			for q: Person in still:
				if q != p and q.pos.distance_to(p.pos) < 3.0:
					k += 1
			if k >= 2:
				groups += 1
	var frozen := 0
	for id in first_pos:
		if not changed.has(id):
			frozen += 1
	var top: Array = []
	for k in labels:
		top.append([labels[k], k])
	top.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var top_txt: Array = []
	for e: Array in top.slice(0, 7):
		top_txt.append("%s (%d)" % [e[1], int(e[0]) / maxi(samples, 1)])
	var out := {
		"na_rua": seen_n / maxf(samples, 1),
		"andando": moving_n / maxf(samples, 1),
		"moonwalk": moon,
		"posturas": poses.size(),
		"juntos": float(pairs) / maxf(samples, 1),
		"em_grupo": float(groups) / maxf(samples, 1),
		"parados": first_pos.size(),
		"congelados": frozen,
		"passos": paces.size(),
		"fora_no_mapa": _outdoors_all(),
	}
	print("%s %s: %.1f na rua (a 75 m), %.1f andando, %.1f andando juntos, %.1f em roda; parados %d, %d sem se mexer em %d s; %d posturas %s; %d passos diferentes; andar parado no lugar %d; fora de casa no mapa %d" % [
		Clock.WEEKDAYS_SHORT[Clock.weekday()], tag, out["na_rua"], out["andando"], out["juntos"], out["em_grupo"],
		out["parados"], frozen, int(secs), poses.size(), poses.keys(), paces.size(), moon, out["fora_no_mapa"]])
	print("        fazendo: %s" % ", ".join(top_txt))
	return out


func _move_to(pos: Vector3) -> void:
	g.player.global_position = pos + Vector3(0, 1.0, 0)
	if g.player is CharacterBody3D:
		(g.player as CharacterBody3D).velocity = Vector3.ZERO
	await _frames(2)
	reg.prime(pos, 180.0)
	await _secs(6.0)


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	reg = g.region
	if reg == null:
		print("FALHA: sem RegionSim")
		get_tree().quit(1)
		return
	if Weather.current:
		Weather.current.force("sol")
	await _secs(4.0)
	# uma praça perto do começo: tem casa, comércio e gente passando
	var start: Vector3 = g.player.global_position
	var pr := reg._nearest_area(start, "praca", 4000.0)
	var spot := start
	if not pr.is_empty():
		spot = pr["pos"]
	print("praça de teste a %.0f m do começo" % start.distance_to(spot))
	await _move_to(spot)

	# dia útil: manhã, almoço, fim de tarde e noite
	_to(7.2, 2)
	await _secs(5.0)
	var morning := await _snap("07h15", 16.0)
	_to(12.3)
	await _secs(4.0)
	var lunch := await _snap("12h20", 12.0)
	_to(17.6)
	await _secs(5.0)
	var evening := await _snap("17h40", 20.0)
	_to(21.5)
	await _secs(4.0)
	var night := await _snap("21h30", 10.0)
	_to(3.2)
	await _secs(4.0)
	var dawn := await _snap("03h15", 8.0)
	# sábado de manhã
	_to(10.4, 6)
	await _secs(6.0)
	var sat := await _snap("10h30", 20.0)
	# chuva no sábado
	if Weather.current:
		Weather.current.force("chuva")
	Clock.advance(25.0)
	await _secs(8.0)
	var rain := await _snap("chuva", 10.0)
	if Weather.current:
		Weather.current.force("sol")
	print("simulação da região: %.2f ms por quadro (%d moradores ativos)" % [reg.cost_ms, reg.people.size()])

	# --- conferências (o que a rotina nova garante)
	var new_seen: Array = []
	for k in _new_labels:
		if _labels_all.has(k):
			new_seen.append(k)
	print("rótulos novos vistos: %s" % [new_seen])
	if new_seen.size() < 3:
		_fail("a rua não mostrou a rotina nova (só %s)" % [new_seen])
	if float(morning["juntos"]) + float(sat["juntos"]) + float(evening["juntos"]) < 0.3:
		_fail("ninguém andou junto (família, criança indo para a escola, casal)")
	if int(evening["posturas"]) < 5 or int(sat["posturas"]) < 5:
		_fail("pouca variedade de postura entre quem está parado (%d no fim de tarde, %d no sábado)" % [int(evening["posturas"]), int(sat["posturas"])])
	for s: Dictionary in [evening, sat]:
		if int(s["parados"]) >= 6 and float(s["congelados"]) / float(s["parados"]) > 0.55:
			_fail("gente demais congelada no mesmo ponto e postura (%d de %d)" % [int(s["congelados"]), int(s["parados"])])
	var moon := int(morning["moonwalk"]) + int(lunch["moonwalk"]) + int(evening["moonwalk"]) + int(sat["moonwalk"])
	if moon > 3:
		_fail("%d vezes alguém 'andou' sem sair do lugar" % moon)
	if int(evening["passos"]) + int(sat["passos"]) < 4:
		_fail("todo mundo anda no mesmo passo")
	if int(dawn["fora_no_mapa"]) * 3 > int(evening["fora_no_mapa"]):
		_fail("a madrugada está tão cheia quanto o fim de tarde (%d contra %d)" % [int(dawn["fora_no_mapa"]), int(evening["fora_no_mapa"])])
	if float(rain["na_rua"]) > float(sat["na_rua"]) * 0.75 and float(sat["na_rua"]) > 4.0:
		_fail("a chuva não tirou o povo da rua (%.1f contra %.1f)" % [float(rain["na_rua"]), float(sat["na_rua"])])
	if reg.cost_ms > 3.5:
		_fail("a simulação da região ficou cara: %.2f ms por quadro" % reg.cost_ms)

	# quem passa por alguém caído repara
	if not _only_measure and g.life != null:
		await _notice_check()

	print("rotina_test: %s em %d ms" % ["ok" if _fails == 0 else "%d falha(s)" % _fails, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fails == 0 else 1)


func _notice_check() -> void:
	_to(16.0, 3)
	await _secs(5.0)
	var pp: Vector3 = g.player.global_position
	var victim: Person = null
	for p: Person in _around(40.0):
		if p.is_adult() and p.state != Person.FLEE and p.on_screen:
			victim = p
			break
	if victim == null:
		print("sem ninguém perto para o teste de quem repara")
		return
	var r0 := int(g.life.stats.get("repararam", 0))
	reg.kill(victim, false)
	await _secs(12.0)
	var r1 := int(g.life.stats.get("repararam", 0))
	print("caído no chão perto da praça: %d pessoas repararam depois (%.0f m do jogador)" % [r1 - r0, victim.pos.distance_to(pp)])
	if r1 - r0 == 0 and _around(40.0).size() > 4:
		_fail("ninguém que passou reparou em quem estava caído")
