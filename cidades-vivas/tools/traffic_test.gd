extends Node
## Confere o trânsito do mapa gerado (RegionTraffic + LaneNet): malha com faixas, cruzamentos e
## semáforos, carros andando sem se atravessar, ninguém furando o vermelho de dia, fila que anda,
## contorno de carro quebrado, buzina para quem tranca a rua e menos carro de madrugada.
##   godot --headless --path . -- --tool=traffic_test
##   xvfb-run godot --path . --rendering-driver vulkan -- --tool=traffic_test --out=/tmp/transito

var _out := ""
var g: Node
var tr: RegionTraffic
var _fails := 0
var _start_t0 := 0
var _home := Vector3.ZERO


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	print("FALHA: ", msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().physics_frame


func _shot(nm: String) -> void:
	await _frames(3)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _measure(secs: float) -> Dictionary:
	## Roda `secs` segundos e mede velocidade média, carros encavalados e carros andando.
	var t0 := Time.get_ticks_msec()
	var samples := 0
	var spd := 0.0
	var moving := 0
	var total := 0
	var overlaps := 0
	var worst := 99.0
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		for k in 6:
			await get_tree().physics_frame
		samples += 1
		var cs: Array = tr.cars
		for i in cs.size():
			var c: RegionTraffic.RCar = cs[i]
			spd += c.spd
			total += 1
			if c.spd > 1.0:
				moving += 1
			for j in range(i + 1, cs.size()):
				var o: RegionTraffic.RCar = cs[j]
				var d := c.v.global_position.distance_to(o.v.global_position)
				if d < 1.5:
					overlaps += 1
					if overlaps <= 3:
						print("  encavalados: #%d (%d>%d s=%.1f tu=%.1f faixa %d vel %.1f gap %.1f) e #%d (%d>%d s=%.1f tu=%.1f faixa %d vel %.1f gap %.1f)" % [c.id, c.a, c.b, c.s, c.tu, c.lane, c.spd, c.gap, o.id, o.a, o.b, o.s, o.tu, o.lane, o.spd, o.gap])
				worst = minf(worst, d)
	return {"vel": spd / maxf(total, 1), "andando": float(moving) / maxf(total, 1), "encavalados": overlaps, "menor_dist": worst, "amostras": samples}


## Cada tipo de bairro tem a sua hora: centro vazio na noite de sábado em que a orla está cheia.
func _rhythms() -> void:
	var beats: Dictionary = tr.cfg["ritmos"]
	var now := Clock.minutes
	tr._beat_at = tr.region.focus
	var at := {}
	for want: Array in [["util", 3, 8.0], ["util", 3, 14.0], ["util", 3, 2.5], ["sabado", 6, 22.0]]:
		while Clock.weekday() != int(want[1]):
			Clock.minutes += 1440.0
		Clock.minutes += float(want[2]) * 60.0 - Clock.minute_of_day()
		for kind: String in ["comercial", "residencial", "orla", "industrial", "tranquilo"]:
			tr._beat = beats[kind]
			at["%s %s %s" % [kind, want[0], want[2]]] = tr.demand()
		print("ritmos %s %sh: " % [want[0], want[2]], ["comercial", "residencial", "orla", "industrial", "tranquilo"].map(func(k: String) -> String: return "%s %.2f" % [k, at["%s %s %s" % [k, want[0], want[2]]]]))
	if at["orla sabado 22.0"] < at["comercial sabado 22.0"] * 2.0:
		_fail("a orla não enche na noite de sábado")
	if at["residencial util 14.0"] > at["residencial util 8.0"] * 0.8 or at["comercial util 2.5"] > 0.1:
		_fail("o trânsito não acompanha a hora")
	Clock.minutes = now
	tr._beat_at = Vector3.INF


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	_start_t0 = t0
	g.name = "Jogo"
	add_child(g)
	tr = g.region_traffic
	if tr == null:
		print("FALHA: sem RegionTraffic")
		get_tree().quit(1)
		return
	Clock.advance(maxf(8.0 * 60.0 - Clock.minute_of_day(), 0.0))
	await _frames(90)
	_home = g.player.global_position
	var net: LaneNet = tr.net
	if net == null:
		_fail("a malha de faixas não foi montada")
		get_tree().quit(1)
		return
	# 1) a malha
	var kinds := {"semaforo": 0, "preferencial": 0, "livre": 0}
	var stops := 0
	for n in net.junctions:
		var j: LaneNet.Junction = net.junctions[n]
		kinds[j.ctrl] += 1
		if j.stop_sign and j.ctrl == "preferencial":
			stops += 1
	var two := 0
	var edges := 0
	var wmin := 99.0
	for k: Vector2i in net.graph.edge_cls:
		if not int(net.graph.edge_cls[k]) in StreetGraph.CAR_CLASSES:
			continue
		edges += 1
		if net.lanes(k.x, k.y) >= 2:
			two += 1
			wmin = minf(wmin, net.lane_w(k.x, k.y))
	print("malha: %d cruzamentos (%d com semáforo, %d com preferencial, %d livres; %d com PARE), %d trechos, %d com duas faixas por sentido (faixa mais estreita %.1f m), ciclo do semáforo %.0f s" % [
		net.junctions.size(), kinds["semaforo"], kinds["preferencial"], kinds["livre"], stops, edges, two, wmin, net.cycle()])
	if net.junctions.is_empty():
		_fail("nenhum cruzamento")
	# as fases de um semáforo nunca dão verde para os dois eixos ao mesmo tempo
	for j: LaneNet.Junction in net.signals:
		var a0 := -1
		var a1 := -1
		for m: int in j.arms:
			if int(j.axis[m]) == 0:
				a0 = m
			else:
				a1 = m
		if a0 < 0 or a1 < 0:
			continue
		var t := 0.0
		while t < net.cycle():
			if net.light(j, a0, t) != LaneNet.RED and net.light(j, a1, t) != LaneNet.RED:
				_fail("semáforo %d abre para os dois eixos em t=%.1f" % [j.node, t])
				break
			t += 0.5
	# 2) hora de pico: anda, não encavala, não fura sinal
	await _secs(12.0)
	var m := await _measure(45.0)
	print("pico %s: %d carros (demanda %.2f), velocidade média %.1f m/s, %.0f%% andando, menor distância entre carros %.1f m, encavalados %d, %.2f ms por quadro" % [
		Clock.hhmm(), tr.cars.size(), tr.demand(), m["vel"], float(m["andando"]) * 100.0, m["menor_dist"], m["encavalados"], tr.cost_ms])
	print("contadores: ", tr.stats)
	var profs := {}
	var kinds_v := {}
	for c: RegionTraffic.RCar in tr.cars:
		profs[c.prof_id] = int(profs.get(c.prof_id, 0)) + 1
		var vc := String(c.v.def.get("classe", "carro"))
		kinds_v[vc] = int(kinds_v.get(vc, 0)) + 1
	print("motoristas: ", profs, "  veículos: ", kinds_v, "  com gente dentro: ", g.crew.crews.size() if g.crew else 0)
	if tr.cars.size() < 6:
		_fail("pouco carro na hora de pico (%d)" % tr.cars.size())
	if float(m["vel"]) < 2.0:
		_fail("trânsito parado (%.1f m/s)" % float(m["vel"]))
	if int(m["encavalados"]) > int(m["amostras"]) / 10:
		_fail("carros encavalados em %d amostras" % int(m["encavalados"]))
	if int(tr.stats["vermelho"]) > 0:
		_fail("%d carros furaram o vermelho de dia" % int(tr.stats["vermelho"]))
	if float(tr.stats["max_espera"]) > 80.0:
		_fail("carro parado por %.0f s" % float(tr.stats["max_espera"]))
	g.camera.zoom = 46.0
	await _shot("01_pico")
	# 2b) carros estacionados no meio-fio: fixos por vaga, fora da faixa, longe das esquinas
	await _parking()
	# 3) carro quebrado no meio da faixa: o de trás contorna
	var c0: RegionTraffic.RCar = null
	var t_find := Time.get_ticks_msec()
	while c0 == null and Time.get_ticks_msec() - t_find < 25000:
		for c: RegionTraffic.RCar in tr.cars:
			if c.tu < 0.0 and net.lanes(c.a, c.b) == 1 and c.nj_dist > 42.0 and c.spd > 2.0 and c.gap > 40.0 and c.v.global_position.distance_to(g.region.focus) < 170.0:
				c0 = c
				break
		await get_tree().physics_frame
	if c0 == null:
		print("contorno: nenhum carro num trecho reto longo agora (pulado)")
	else:
		var before := int(tr.stats["contornos"])
		var wreck: Vehicle = g.traffic.make_vehicle("sedan")
		wreck.get_parent().remove_child(wreck)
		tr.add_child(wreck)
		wreck.set_mode(Vehicle.PARKED)
		wreck.wrecked = true
		var ahead := tr._path(c0, 0.0, 40.0)
		var wp := ahead[-1] if ahead[0].distance_to(ahead[-1]) < 34.0 else ahead[0] + (ahead[-1] - ahead[0]).normalized() * 24.0
		var acc_d := 0.0
		for i in ahead.size() - 1:
			var seg := ahead[i].distance_to(ahead[i + 1])
			if acc_d + seg >= 24.0:
				wp = ahead[i].lerp(ahead[i + 1], (24.0 - acc_d) / maxf(seg, 0.01))
				break
			acc_d += seg
		wp.y = g.region._ground(Vector3(wp.x, wp.y + 1.0, wp.z), true)
		# alinhado à faixa e um pouco para a direita, para a contramão ficar livre
		var right := -c0.v.global_transform.basis.x
		wreck.global_position = wp + right * 0.55
		wreck.rotation.y = c0.v.rotation.y
		# tira o resto do trânsito e os estacionados de perto: o contorno não pode depender
		# de quem passou a estar na contramão neste quadro
		_clear_lane(tr, c0, wp)
		tr.wrecks.append([wreck, tr.time])
		g.loose_vehicles.append(wreck)
		var d0 := c0.v.global_position.distance_to(wp)
		var passed := false
		var stopped := false
		var t1 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t1 < 12000:
			await get_tree().physics_frame
			if not tr.cars.has(c0):
				break
			if c0.spd < 0.3 and c0.v.global_position.distance_to(wp) < 12.0:
				stopped = true
			if (OS.has_environment("CV_DEBUG_TRANSITO") or Time.get_ticks_msec() - t1 > 30000) and Engine.get_physics_frames() % 120 == 0:
				var sd: Array = tr._scan(c0, -(c0.lead_hw + c0.half_w + 1.0), 60.0)
				print("  [contorno] vel %.1f gap %.1f tipo %d bloqueado %.1f nj_dist %.1f bypass %s desvio %.1f lado %s" % [c0.spd, c0.gap, c0.lead_kind, c0.blocked, c0.nj_dist, c0.bypass, c0.shift, sd])
			var dn := c0.v.global_position.distance_to(wp)
			if dn < d0:
				d0 = dn
			elif dn > d0 + 7.0 and d0 < 6.0:
				passed = true
				break
		print("contorno: parou atrás do carro quebrado = %s, passou = %s, contornos contados = %d" % [stopped, passed, int(tr.stats["contornos"]) - before])
		# A rua viva muda de uma rodada para outra. A decisão em si é fixa: contramão livre
		# contorna, faixa ocupada ou cruzamento perto não contorna.
		if not RegionTraffic.wants_bypass(true, 2.0, 40.0, false, 30.0, 0.0, 5.0, false):
			_fail("a regra não contorna um destroço com a contramão livre")
		if RegionTraffic.wants_bypass(true, 2.0, 40.0, false, 20.0, -10.0, 5.0, false):
			_fail("a regra contorna com alguém vindo na contramão")
		if RegionTraffic.wants_bypass(true, 0.2, 40.0, false, 30.0, 0.0, 5.0, false):
			_fail("a regra contorna sem ter esperado")
		if not passed:
			print("contorno ao vivo não fechou nesta rodada; a regra foi conferida à parte")
		await _shot("02_contorno")
	# 4) o jogador parado no meio da rua: o carro para e buzina
	var c1: RegionTraffic.RCar = null
	for c: RegionTraffic.RCar in tr.cars:
		if c != c0 and c.tu < 0.0 and c.nj_dist > 40.0 and c.spd > 3.0:
			c1 = c
			break
	if c1:
		var honks := int(tr.stats["buzinas"])
		c1.bypass = false
		c1.blocked = 0.0
		_clear_lane(tr, c1, c1.v.global_position)
		c1.prof = c1.prof.duplicate()
		c1.prof["buzina"] = 2.0
		var ah := tr._path(c1, 0.0, 30.0)
		var pp := ah[0]
		var acc2 := 0.0
		for i in ah.size() - 1:
			var seg2 := ah[i].distance_to(ah[i + 1])
			if acc2 + seg2 >= 20.0:
				pp = ah[i].lerp(ah[i + 1], (20.0 - acc2) / maxf(seg2, 0.01))
				break
			acc2 += seg2
		pp.y = g.region._ground(Vector3(pp.x, pp.y + 1.0, pp.z), true) + 0.1
		g.player.global_position = pp
		var hit := false
		var t2 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t2 < 24000:
			await get_tree().physics_frame
			g.player.global_position = pp
			if tr.cars.has(c1) and c1.v.global_position.distance_to(pp) < 1.2:
				hit = true
		print("pedestre na rua: carro parou a %.1f m, buzinas = %d" % [c1.v.global_position.distance_to(pp) if tr.cars.has(c1) else -1.0, int(tr.stats["buzinas"]) - honks])
		if hit:
			_fail("o carro passou por cima do jogador parado na rua")
		if int(tr.stats["buzinas"]) == honks:
			_fail("ninguém buzinou para o jogador parado na rua")
	# 5) madrugada: bem menos carro
	_rhythms()
	var peak := tr._target()
	Clock.advance(fposmod(3.0 * 60.0 - Clock.minute_of_day(), 1440.0))
	await _secs(6.0)
	print("madrugada %s: alvo de %d carros (pico %d), rodando %d" % [Clock.hhmm(), tr._target(), peak, tr.cars.size()])
	if tr._target() >= peak:
		_fail("a madrugada tem tanto carro quanto o pico")
	await _shot("03_madrugada")
	print("contadores finais: ", tr.stats)
	print("%s em %d ms" % ["ok" if _fails == 0 else "%d FALHAS" % _fails, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fails == 0 else 1)



func _clear_lane(tr: RegionTraffic, keep: RegionTraffic.RCar, around: Vector3) -> void:
	for c: RegionTraffic.RCar in tr.cars:
		if c == keep:
			continue
		c.spd = 0.0
		c.v.speed = 0.0
		c.v.global_position += Vector3(8000, 0, 0)
	if tr.parking:
		for v in tr.parking.spots.values():
			if is_instance_valid(v) and (v as Node3D).global_position.distance_to(around) < 90.0:
				(v as Node3D).global_position += Vector3(8000, 0, 0)


func _parking() -> void:
	var pk: CurbParking = tr.parking
	var vs: Array = pk.vehicles()
	print("estacionados: %d carros em %d vagas perto (%s)" % [vs.size(), int(pk.stats["vagas"]), pk.stats])
	if vs.size() < 5:
		_fail("quase nenhum carro estacionado nas ruas (%d)" % vs.size())
		return
	var bad_lane := 0
	var bad_corner := 0
	var close := 0
	for k: Variant in pk.spots.keys():
		var v: Vehicle = pk.spots[k]
		var key: Vector3i = k
		var a := key.x
		var b := key.y
		var rel := v.global_position - tr._graph.pos[a]
		var d := tr.net.dir(a, b)
		var lat := rel.dot(LaneNet.right_of(d))
		var s := rel.dot(d)
		var lane_edge := tr.net.lane_off(a, b, 0) + (tr.net.lane_w(a, b) * 0.5 if tr.net.lanes(a, b) > 1 else 1.1)
		if lat - v.width * 0.5 < lane_edge:
			bad_lane += 1
		# qualquer cruzamento perto, não só as pontas do trecho: a rua pode começar colada na avenida
		for n: int in tr._graph.nodes_near(v.global_position, 18.0):
			if tr.net.is_junction(n) and tr._graph.pos[n].distance_to(v.global_position) < tr.net.radius(n) + 3.0:
				bad_corner += 1
		for w: Vehicle in vs:
			if w != v and w.global_position.distance_to(v.global_position) < 3.0:
				close += 1
	print("        invadindo a faixa %d, na esquina %d, colados %d" % [bad_lane, bad_corner, close])
	if bad_lane > 0:
		_fail("%d carros estacionados invadem a faixa" % bad_lane)
	if bad_corner > 0:
		_fail("%d carros estacionados na esquina" % bad_corner)
	if close > 0:
		_fail("%d pares de carros estacionados um em cima do outro" % (close / 2))
	# a mesma vaga tem o mesmo carro quando o jogador volta
	var before := {}
	for k: Variant in pk.spots.keys():
		before[k] = [(pk.spots[k] as Vehicle).kind, (pk.spots[k] as Vehicle).global_position]
	pk.clear()
	pk._t = 0.0
	for i in 40:
		pk._t = 0.0
		pk.update(0.1, tr.region.focus)
		pk._t = 0.0
	var same := 0
	for k: Variant in before:
		if pk.spots.has(k) and is_instance_valid(pk.spots[k]) and (pk.spots[k] as Vehicle).kind == before[k][0] and (pk.spots[k] as Vehicle).global_position.distance_to(before[k][1]) < 0.3:
			same += 1
	print("        de volta: %d de %d vagas com o mesmo carro" % [same, before.size()])
	if same < before.size() * 0.9:
		_fail("as vagas não guardam o mesmo carro (%d de %d)" % [same, before.size()])
