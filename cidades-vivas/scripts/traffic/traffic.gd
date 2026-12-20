class_name Traffic
extends Node3D
## Trânsito da cidade. Carros, táxis, viaturas e ônibus andam pelas faixas da RoadNet com o modelo
## de motorista inteligente (IDM: distância segura, aceleração e freio suaves), respeitam semáforo
## (verde/amarelo/vermelho), PARE e preferencial, não entram no cruzamento se outra conversão
## conflitante está lá dentro, trocam de faixa quando precisam virar, freiam para pedestres e para o
## carro do jogador. Entram e saem pelas pontas do mapa. Ônibus seguem a linha e param nos pontos;
## táxis atendem o jogador (aceno com T). Carros estacionados ficam nas vagas.

signal bus_at_stop(bus: Vehicle, stop: Dictionary)
signal taxi_arrived(taxi: Vehicle)

const LOOK_AHEAD := 60.0
const STOP_GAP := 4.6        # para antes da linha de retenção (fim da faixa)

class Car:
	var v: Vehicle
	var edge := -1
	var s := 0.0
	var spd := 0.0
	var v0 := 13.0
	var path: Array = []         # próximas arestas planejadas
	var lc_from := -1            # troca de faixa: aresta antiga
	var lc_t := 1.0
	var in_inter := -1
	var stopped_t := 0.0
	var pending_dt := 0.0
	var wait_t := 0.0            # parado de propósito (ponto de ônibus, passageiro)
	var line: Dictionary = {}
	var next_stop := 0
	var service_stop := {}        # ponto da ocorrência no grafo da área inicial
	var taxi_job := {}           # {state: "indo_buscar"/"levando", target_edge, target_s}
	var blocked := 0.0
	var obstacle_d := 1e9
	var obstacle_t := 0.0
	var life := 0.0
	var gone := false
	var reason := ""
	var stop_done := -1          # aresta onde já cumpriu o PARE


var net: RoadNet
var city: CityBuilder.Result
var cars: Array = []
var parked: Array = []           # Vehicle estacionados
var wrecks: Array = []           # [Vehicle, hora] tirados do trânsito por batida
var time := 0.0
var target_cars := 34
var target_taxis := 4
var rng := RandomNumberGenerator.new()
var _spawn_t := 0.0
var _bus_t: Dictionary = {}
var _signal_state: Dictionary = {}
var focus := Vector3.ZERO        # onde está a câmera (para checagens caras só por perto)
var _probe_shapes: Dictionary = {}  # largura (dm) -> BoxShape3D do sensor à frente
var night := false
var _weights: Array = []         # [id, peso] dos modelos que andam no trânsito
var _weight_sum := 0.0


func setup(res: CityBuilder.Result, frame := Callable()) -> void:
	city = res
	net = res.net
	rng.seed = int(DB.cfg("semente", 2026)) + 11
	var tr: Dictionary = res.def.get("transito", {})
	target_cars = int(tr.get("carros", 34))
	target_taxis = int(tr.get("taxis", 4))
	for ln in res.bus_lines:
		_bus_t[ln["id"]] = rng.randf_range(5.0, float(ln["intervalo"]) * 0.6)
	if frame.is_valid():
		# O carregamento em etapas também prepara quem vai entrar pelas pontas da cidade.
		# Um molde por vez, sem criar carros invisíveis nem mudar as escolhas do trânsito.
		var services: Dictionary = tr.get("servicos", {})
		for id in DB.vehicles:
			var def: Dictionary = DB.vehicles[id]
			if float(def.get("transito", 0.0)) > 0.0 or int(services.get(id, def.get("frota_cidade", 0))) > 0:
				var profile := String(def.get("perfil", def.get("classe", "sedan")))
				if profile in VehicleCache.NO_RECOLOR:
					for color in def.get("cores", ["#cccccc"]):
						VehicleCache.prepare(def, DB.col(color))
						await frame.call()
				else:
					VehicleCache.prepare(def, VehicleCache.MARK)
					await frame.call()
	await _spawn_parked(frame)
	# carros já espalhados pela cidade no começo
	for i in target_cars:
		_spawn_anywhere(_pick_kind())
		if frame.is_valid() and i % 6 == 5:
			await frame.call()
	for i in target_taxis:
		_spawn_anywhere("taxi")
	_spawn_anywhere("viatura")
	_spawn_anywhere("viatura")
	for ln in res.bus_lines:
		_spawn_bus(ln, true)


func _pick_kind() -> String:
	## Sorteio pelo peso de trânsito de cada modelo (data/vehicles*, "transito"): carro popular
	## aparece muito, cupê esportivo e caminhão truck aparecem pouco.
	if _weights.is_empty():
		for id in DB.vehicles:
			var w := float((DB.vehicles[id] as Dictionary).get("transito", 0.0))
			if w > 0.0:
				_weights.append([id, w])
				_weight_sum += w
	if _weights.is_empty():
		return "sedan"
	var r := rng.randf() * _weight_sum
	for e: Array in _weights:
		r -= float(e[1])
		if r <= 0.0:
			return e[0]
	return _weights[-1][0]


func _service_fleet() -> void:
	## Veículos de serviço que circulam sempre (ambulância, coleta de lixo, polícia, carro-forte):
	## quantos de cada um vêm de "frota_cidade" no modelo, ou de "transito.servicos" da cidade.
	var want: Dictionary = (city.def.get("transito", {}) as Dictionary).get("servicos", {}).duplicate()
	for id in DB.vehicles:
		var n := int((DB.vehicles[id] as Dictionary).get("frota_cidade", 0))
		if n > 0 and not want.has(id):
			want[id] = n
	var have := {}
	for c: Car in cars:
		if is_instance_valid(c.v):
			have[c.v.kind] = int(have.get(c.v.kind, 0)) + 1
	for id in want:
		if int(have.get(id, 0)) < int(want[id]):
			var entry: int = net.entries[rng.randi() % net.entries.size()]
			if _free_at(entry, 0.0, 16.0):
				_spawn(id, entry, 0.5)
				return


func _color_for(kind: String) -> Color:
	var d: Dictionary = DB.vehicles.get(kind, {})
	var cs: Array = d.get("cores", ["#cccccc"])
	return DB.col(cs[rng.randi() % cs.size()])


func make_vehicle(kind: String, col := Color(-1, 0, 0), extra := {}) -> Vehicle:
	var d: Dictionary = DB.vehicles.get(kind, DB.vehicles.get("sedan", {}))
	var v := Vehicle.new()
	v.setup(d, _color_for(kind) if col.r < 0.0 else col, extra)
	add_child(v)
	return v


# ------------------------------------------------------------------ estacionados

func _spawn_parked(frame: Callable) -> void:
	var occ := float(city.def.get("estacionamento", {}).get("ocupacao", 0.45))
	for spot in city.parking:
		if rng.randf() > occ:
			continue
		var kind := _pick_kind()
		# vaga de rua: só carro de passeio e moto que caibam nela
		for k in 12:
			var vd: Dictionary = DB.vehicles.get(kind, {})
			if vd.get("classe", "") in ["carro", "moto"] and float(vd.get("comp", 4.0)) <= 5.4:
				break
			kind = _pick_kind()
		if DB.vehicles.get(kind, {}).get("classe", "") == "moto" and rng.randf() < 0.5:
			kind = "hatch"
		var v := make_vehicle(kind)
		v.global_position = spot["pos"]
		v.rotation.y = spot["yaw"]
		v.set_mode(Vehicle.PARKED)
		parked.append(v)
		if frame.is_valid() and parked.size() % 6 == 0:
			await frame.call()
	# viaturas no pátio da delegacia
	for b: Building in city.buildings:
		if "policia" in b.tags:
			var front: Vector3 = b.entrance_world
			for k in 2:
				var v := make_vehicle("viatura")
				var side := b.global_transform.basis.x
				v.global_position = front + side * (11.0 + k * 2.6) + b.global_transform.basis.z * 2.0
				v.global_position.y = CityBuilder.CURB_H
				v.rotation.y = b.rotation.y + PI * 0.5
				v.set_mode(Vehicle.PARKED)
				parked.append(v)


# ------------------------------------------------------------------ criação

func _free_at(edge: int, s: float, gap: float) -> bool:
	var e: RoadNet.Edge = net.edges[edge]
	for c: Car in e.vehicles:
		if absf(c.s - s) < gap:
			return false
	return true


func _spawn_anywhere(kind: String) -> Car:
	for tries in 30:
		var e: RoadNet.Edge = net.edges[rng.randi() % net.edges.size()]
		if e.kind != 0 or e.length < 20.0:
			continue
		var s := rng.randf_range(5.0, e.length - 10.0)
		if _free_at(e.id, s, 12.0):
			return _spawn(kind, e.id, s)
	return null


func _spawn(kind: String, edge: int, s: float, extra := {}) -> Car:
	var c := Car.new()
	c.v = make_vehicle(kind, Color(-1, 0, 0), extra)
	c.v.set_mode(Vehicle.AI)
	c.edge = edge
	c.s = s
	var e: RoadNet.Edge = net.edges[edge]
	c.v0 = e.speed * rng.randf_range(0.82, 1.08)
	c.spd = c.v0 * 0.6
	e.vehicles.append(c)
	cars.append(c)
	_place(c)
	c.v.set_lights(night)
	if kind == "viatura" or c.v.service == "policia":
		c.v.is_police = true
	return c


func _spawn_bus(ln: Dictionary, anywhere := false) -> void:
	var path: Array = ln["path"]
	if path.is_empty():
		return
	var start := 0
	var s := 2.0
	if anywhere:
		start = rng.randi() % maxi(path.size() / 2, 1)
		while (net.edges[path[start]] as RoadNet.Edge).kind != 0 and start < path.size() - 1:
			start += 1
		s = (net.edges[path[start]] as RoadNet.Edge).length * 0.3
	if not _free_at(path[start], s, 16.0):
		return
	var c := _spawn("onibus", path[start], s, {"letreiro": "%s  %s" % [ln["id"], (ln["nome"] as String).get_slice("·", 1).strip_edges().to_upper()]})
	c.v.is_bus = true
	c.line = ln
	c.path = path.slice(start + 1)
	c.v0 = 11.0
	# próximo ponto ainda à frente
	c.next_stop = 0
	var stops: Array = ln["stops"]
	while c.next_stop < stops.size() and not (c.path.has(stops[c.next_stop]["edge"]) or (stops[c.next_stop]["edge"] == c.edge and stops[c.next_stop]["s"] > c.s)):
		c.next_stop += 1


# ------------------------------------------------------------------ laço

func _physics_process(delta: float) -> void:
	time += delta
	_update_signals()
	for c: Car in cars:
		if c.gone:
			continue
		c.pending_dt += delta
		# Trânsito distante anda pelo mesmo grafo em passos de até 1/15 s.
		# Veículos de serviço e os próximos ao jogador mantêm a precisão normal.
		if c.v.mode == Vehicle.AI and c.taxi_job.is_empty() and c.v.service == "" and not c.v.is_bus and not c.v.is_police and c.v.global_position.distance_squared_to(focus) > 150.0 * 150.0:
			if c.pending_dt < 0.066 and (c.v.get_instance_id() + Engine.get_physics_frames()) % 4 != 0:
				continue
		_drive(c, c.pending_dt)
		c.pending_dt = 0.0
	_cleanup()
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 1.2
		_maintain()
	for ln in city.bus_lines:
		_bus_t[ln["id"]] = float(_bus_t[ln["id"]]) - delta
		if float(_bus_t[ln["id"]]) <= 0.0:
			_bus_t[ln["id"]] = float(ln["intervalo"])
			_spawn_bus(ln)


func _maintain() -> void:
	# carro batido some depois de um tempo, longe da câmera (o reboque levou)
	var keep_w: Array = []
	for w: Array in wrecks:
		var wv: Vehicle = w[0]
		if not is_instance_valid(wv):
			continue
		if wv.mode == Vehicle.PARKED and time - float(w[1]) > 90.0 and wv.global_position.distance_to(focus) > 80.0:
			wv.queue_free()
			continue
		keep_w.append(w)
	wrecks = keep_w
	var n_car := 0
	var n_taxi := 0
	for c: Car in cars:
		if c.v.is_taxi:
			n_taxi += 1
		elif not c.v.is_bus and not c.v.is_police and c.v.service == "":
			n_car += 1
	_service_fleet()
	if n_car < target_cars or n_taxi < target_taxis:
		var kind := "taxi" if n_taxi < target_taxis else _pick_kind()
		var entry: int = net.entries[rng.randi() % net.entries.size()]
		if _free_at(entry, 0.0, 14.0):
			_spawn(kind, entry, 0.5)


func _cleanup() -> void:
	var keep: Array = []
	for c: Car in cars:
		if c.gone:
			_leave_edge(c)
			if c.in_inter >= 0:
				(net.inters[c.in_inter] as RoadNet.Inter).occupants.erase(c.v.get_instance_id())
			if is_instance_valid(c.v) and c.v.mode == Vehicle.AI:
				c.v.queue_free()
		else:
			keep.append(c)
	cars = keep


func _leave_edge(c: Car) -> void:
	if c.edge >= 0:
		(net.edges[c.edge] as RoadNet.Edge).vehicles.erase(c)


func _update_signals() -> void:
	for hi in city.signal_heads.size():
		var h: Dictionary = city.signal_heads[hi]
		var it: RoadNet.Inter = net.inters[h["inter"]]
		var st := net.signal_state(it, h["axis"], time)
		if _signal_state.get(hi, -1) == st:
			continue
		_signal_state[hi] = st
		var lamps: Array = h["lamps"]
		for i in 3:
			var on := (i == 0 and st == 2) or (i == 1 and st == 1) or (i == 2 and st == 0)
			var col: Color = [Color(1, 0.1, 0.05), Color(1, 0.7, 0.05), Color(0.1, 1.0, 0.4)][i]
			(lamps[i] as MeshInstance3D).material_override = Mats.emissive(col, 4.0) if on else Mats.painted(Color(0.12, 0.12, 0.12), 0.3)


# ------------------------------------------------------------------ dirigir um carro

func _next_edge(c: Car) -> int:
	if not c.path.is_empty():
		return c.path[0]
	var e: RoadNet.Edge = net.edges[c.edge]
	if e.next.is_empty():
		return -1
	if c.v.is_bus:
		return -1
	# escolha aleatória respeitando a faixa: mais chance de seguir reto
	var opts: Array = []
	var weights: Array = []
	for nx in e.next:
		var ne: RoadNet.Edge = net.edges[nx]
		opts.append(nx)
		weights.append(3.0 if ne.turn == "reto" else 1.0)
	var tot := 0.0
	for w in weights:
		tot += w
	var r := rng.randf() * tot
	for i in opts.size():
		r -= weights[i]
		if r <= 0.0:
			c.path.append(opts[i])
			return opts[i]
	c.path.append(opts[0])
	return opts[0]


static func stop_duration(boarding: int, leaving: int, rain: float) -> float:
	## A porta de saída funciona ao mesmo tempo que a de entrada.
	## Na chuva demora um pouco mais para subir e guardar o guarda-chuva.
	var flow := maxf(1.35 * boarding, 0.95 * leaving)
	return minf(5.0 + flow * (1.0 + 0.25 * rain), 22.0)


func _drive(c: Car, delta: float) -> void:
	if not is_instance_valid(c.v) or c.v.mode != Vehicle.AI:
		c.gone = true
		return
	c.life += delta
	var e: RoadNet.Edge = net.edges[c.edge]
	# troca de faixa planejada (o caminho pede a faixa vizinha)
	if not c.path.is_empty() and e.siblings.has(c.path[0]) and c.lc_t >= 1.0:
		var target: int = c.path[0]
		if _free_at(target, c.s, 9.0) and c.s < e.length - 6.0:
			_leave_edge(c)
			c.lc_from = c.edge
			c.edge = target
			c.lc_t = 0.0
			c.path.pop_front()
			e = net.edges[c.edge]
			e.vehicles.append(c)
	if c.lc_t < 1.0:
		c.lc_t = minf(c.lc_t + delta / 2.2, 1.0)
	# parado de propósito
	if c.wait_t > 0.0:
		c.wait_t -= delta
		c.spd = 0.0
		c.v.set_brake(true)
		_place(c)
		return
	var gap := INF
	var lead_v := 0.0
	c.reason = ""
	# 1) carro da frente na mesma aresta
	for o: Car in e.vehicles:
		if o != c and o.s > c.s:
			var g := o.s - c.s - (o.v.length + c.v.length) * 0.5
			if g < gap:
				gap = g
				lead_v = o.spd
				c.reason = "fila"
	# 2) olhando adiante pelas próximas arestas (e semáforo/cruzamento)
	var dist := e.length - c.s
	var nx := _next_edge(c)
	if gap == INF and nx >= 0:
		var ahead_e: RoadNet.Edge = net.edges[nx]
		var acc := dist
		var k := 0
		var cur := nx
		while acc < LOOK_AHEAD and cur >= 0 and k < 4:
			var ce: RoadNet.Edge = net.edges[cur]
			var best := INF
			var bv := 0.0
			for o: Car in ce.vehicles:
				if o != c:
					var g := acc + o.s - (o.v.length + c.v.length) * 0.5
					if g < best:
						best = g
						bv = o.spd
			if best < INF:
				gap = best
				lead_v = bv
				c.reason = "fila_adiante"
				break
			acc += ce.length
			k += 1
			cur = c.path[k] if k < c.path.size() else -1
		if ahead_e == null:
			pass
	# 3) controle do cruzamento: para na linha se não pode entrar
	if e.kind == 0 and nx >= 0 and e.to_inter >= 0:
		var stop_d := dist - STOP_GAP
		var why := _may_enter(c, e, net.edges[nx], stop_d)
		if why != "":
			if stop_d < gap:
				gap = maxf(stop_d, 0.0)
				lead_v = 0.0
				c.reason = why
	# 4) fim do mundo: some na saída
	if nx < 0 and e.exit and dist < 2.0:
		c.gone = true
		return
	if nx < 0 and not e.exit and c.v.is_bus and dist < STOP_GAP + 1.0:
		c.gone = true
		return
	# 5) ônibus: ponto
	if c.v.is_bus and c.line.has("stops"):
		var stops: Array = c.line["stops"]
		if c.next_stop < stops.size():
			var st: Dictionary = stops[c.next_stop]
			if int(st["edge"]) == c.edge:
				var d_stop := float(st["s"]) - c.s
				# +2: o IDM para a s0 (2,2 m) do alvo; assim o ônibus encosta no ponto mesmo
				if d_stop + 2.0 < gap:
					gap = maxf(d_stop + 2.0, 0.0)
					lead_v = 0.0
					c.reason = "ponto"
				if d_stop < 1.0 and c.spd < 0.6:
					c.next_stop += 1
					# Somente esta visita recebe os totais, sem mudar o ponto da linha.
					var visit := st.duplicate()
					bus_at_stop.emit(c.v, visit)
					var rain := Weather.current.rain if Weather.current else 0.0
					c.wait_t = stop_duration(visit.get("embarques", 0), visit.get("desembarques", 0), rain)
					c.spd = 0.0
					c.v.set_brake(true)
					_place(c)
					return
	# 6) Táxis e veículos de emergência param no destino combinado.
	var stop := c.service_stop if not c.service_stop.is_empty() else c.taxi_job
	if stop.has("edge") and int(stop["edge"]) == c.edge:
		var d_t := float(stop["s"]) - c.s
		if d_t + 2.0 < gap:
			gap = maxf(d_t + 2.0, 0.0)
			lead_v = 0.0
			c.reason = "passageiro" if c.service_stop.is_empty() else "ocorrencia"
		if d_t < 1.0 and c.spd < 0.5:
			if not c.service_stop.is_empty():
				c.service_stop["chegou"] = true
				c.wait_t = 600.0
			else:
				c.taxi_job.erase("edge")
				c.wait_t = 0.5
				taxi_arrived.emit(c.v)
	# 7) obstáculo físico (pedestre, jogador, carro do jogador) — só perto da câmera
	c.obstacle_t -= delta
	if c.obstacle_t <= 0.0:
		c.obstacle_t = 0.18
		c.obstacle_d = _probe(c) if c.v.global_position.distance_to(focus) < 90.0 else 1e9
	if c.obstacle_d < gap:
		gap = c.obstacle_d
		lead_v = 0.0
		c.reason = "obstaculo"
	# IDM
	var v0 := minf(c.v0, e.speed * 1.05)
	if e.kind == 1:
		v0 = minf(v0, e.speed)
	var a_max := 1.6 if not c.v.is_bus else 1.0
	var wet := Weather.current.rain if Weather.current else 0.0
	v0 *= 1.0 - 0.2 * wet
	# Ônibus carrega gente em pé, por isso antecipa mais as paradas.
	var b_comf := (1.9 if c.v.is_bus else 2.6) * (1.0 - 0.2 * wet)
	var s0 := 2.2
	var T := (1.5 if c.v.is_bus else 1.25) * (1.0 + 0.35 * wet)
	var acc_free := 1.0 - pow(c.spd / maxf(v0, 0.1), 4.0)
	var acc_int := 0.0
	if gap < INF:
		var dv := c.spd - lead_v
		var s_star := s0 + maxf(0.0, c.spd * T + c.spd * dv / (2.0 * sqrt(a_max * b_comf)))
		acc_int = pow(s_star / maxf(gap, 0.1), 2.0)
	var a := a_max * (acc_free - acc_int)
	a = clampf(a, -9.0, a_max)
	c.spd = maxf(c.spd + a * delta, 0.0)
	if gap < 0.3:
		c.spd = 0.0
	c.v.set_brake(a < -0.8 or c.spd < 0.2)
	if c.spd < 0.2:
		c.stopped_t += delta
	else:
		c.stopped_t = 0.0
	# preso há muito tempo longe da câmera: some (evita engarrafamento eterno)
	if c.stopped_t > 45.0 and c.v.global_position.distance_to(focus) > 70.0 and not c.v.is_bus:
		c.gone = true
		return
	c.s += c.spd * delta
	c.v.speed = c.spd
	c.v.spin_wheels(c.spd * delta)
	# passa para a próxima aresta
	while c.s >= e.length:
		var nxt := _next_edge(c)
		if nxt < 0:
			c.s = e.length
			if e.exit:
				c.gone = true
			break
		c.s -= e.length
		_leave_edge(c)
		if c.in_inter >= 0:
			(net.inters[c.in_inter] as RoadNet.Inter).occupants.erase(c.v.get_instance_id())
			c.in_inter = -1
		c.edge = nxt
		c.path.pop_front()
		c.lc_t = 1.0
		e = net.edges[c.edge]
		e.vehicles.append(c)
		if e.kind == 1:
			c.in_inter = e.inter
			(net.inters[e.inter] as RoadNet.Inter).occupants[c.v.get_instance_id()] = e.id
	_place(c)


func _may_enter(c: Car, lane: RoadNet.Edge, conn: RoadNet.Edge, stop_d: float) -> String:
	## "" se pode entrar no cruzamento; senão o motivo (vermelho, amarelo, pare, conflito, saida).
	var it: RoadNet.Inter = net.inters[lane.to_inter]
	if it.lights:
		var st := net.signal_state(it, lane.axis, time)
		if st == 2:
			return "vermelho"
		if st == 1:
			# amarelo: passa só se não dá mais para parar
			var need := c.spd * c.spd / (2.0 * 4.0)
			if need < stop_d - 0.5:
				return "amarelo"
	elif lane.axis in it.stop_axes:
		# PARE: precisa parar antes de seguir (uma vez por faixa)
		if c.stop_done != lane.id:
			if c.stopped_t < 0.6 or stop_d > 3.5:
				return "pare"
			c.stop_done = lane.id
		if not _major_clear(it, lane):
			return "preferencial"
	# conflito com quem já está dentro
	for vid in it.occupants:
		var oe: int = it.occupants[vid]
		if conn.conflicts.has(oe):
			return "conflito"
	# saída livre (não trava o cruzamento)
	if conn.next.size() > 0:
		var out: RoadNet.Edge = net.edges[conn.next[0]]
		for o: Car in out.vehicles:
			if o.s < c.v.length + 3.0 and o.spd < 2.0:
				return "saida"
	return ""


func _major_clear(it: RoadNet.Inter, lane: RoadNet.Edge) -> bool:
	for eid in it.conns:
		var cn: RoadNet.Edge = net.edges[eid]
		var inc: RoadNet.Edge = net.edges[cn.prev[0]]
		if inc.axis == lane.axis:
			continue
		for o: Car in inc.vehicles:
			if inc.length - o.s < 22.0 and o.spd > 1.0:
				return false
	return true


func _probe(c: Car) -> float:
	## Caixa da largura do carro arrastada à frente seguindo o caminho (também nas curvas e
	## conversões) atrás de gente, do carro do jogador, de estacionado fora da vaga e de carro batido.
	## Devolve a folga até o obstáculo (m).
	var space := get_world_3d().direct_space_state
	var reach := 3.0 + c.spd * 1.6
	var half := c.v.length * 0.5
	var key := int(round(c.v.width * 10.0))
	if not _probe_shapes.has(key):
		var bs := BoxShape3D.new()
		bs.size = Vector3(maxf(c.v.width * 0.8, 0.4), 1.0, 0.5)
		_probe_shapes[key] = bs
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe_shapes[key]
	q.collision_mask = 2 | 4
	q.exclude = [c.v.get_rid()]
	var up := Vector3(0, 0.75, 0)
	var prev := c.v.global_position + c.v.global_transform.basis.z * (half + 0.3) + up
	var done := 0.0
	for k in 3:
		var p := _path_point(c, c.s + half + 0.3 + reach * float(k + 1) / 3.0) + up
		var seg := p - prev
		var L := seg.length()
		if L < 0.2:
			continue
		var dir := seg / L
		q.transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), prev)
		q.motion = seg
		var r := space.cast_motion(q)
		if r[0] < 1.0:
			return maxf(done + L * float(r[0]) - 0.8, 0.0)
		done += L
		prev = p
	return 1e9


## Ponto do caminho planejado a `s` metros do começo da aresta atual (segue para as próximas).
func _path_point(c: Car, s: float) -> Vector3:
	var e: RoadNet.Edge = net.edges[c.edge]
	var k := 0
	while s > e.length:
		var nx: int = c.path[k] if k < c.path.size() else (e.next[0] if not e.next.is_empty() else -1)
		if nx < 0:
			break
		s -= e.length
		e = net.edges[nx]
		k += 1
	var p := e.point_at(s)
	return Vector3(p.x, 0.0, p.z)


## Um carro do trânsito levou uma batida: sai do trânsito, desliza com o que sobrou da velocidade
## e fica parado ali como destroço. Os outros freiam atrás dele (o sensor enxerga a camada 3).
func wreck(v: Vehicle) -> void:
	var c := car_of(v)
	var spd := c.spd if c else 0.0
	release(v)
	v.set_mode(Vehicle.PARKED)
	v.wrecked = true
	v.driver_id = -1
	v.locked = false
	v.set_brake(false)
	v.siren_on = false
	v._coast += v.global_transform.basis.z * spd
	v.speed = 0.0
	wrecks.append([v, time])


func _place(c: Car) -> void:
	var e: RoadNet.Edge = net.edges[c.edge]
	var p := e.point_at(c.s)
	var t := e.tangent_at(c.s)
	if c.lc_t < 1.0 and c.lc_from >= 0:
		var oe: RoadNet.Edge = net.edges[c.lc_from]
		var k := smoothstep(0.0, 1.0, c.lc_t)
		p = oe.point_at(c.s).lerp(p, k)
	var yaw := atan2(t.x, t.z)
	var tf := c.v.global_transform
	var cur_yaw := c.v.rotation.y
	var new_yaw := lerp_angle(cur_yaw, yaw, 0.35)
	c.v.global_position = Vector3(p.x, 0.0, p.z)
	c.v.rotation.y = new_yaw
	c.v.steer = clampf(angle_difference(cur_yaw, yaw) * 4.0, -0.5, 0.5)


# ------------------------------------------------------------------ serviços

func car_of(v: Vehicle) -> Car:
	for c: Car in cars:
		if c.v == v:
			return c
	return null


func release(v: Vehicle) -> void:
	## Tira o veículo do trânsito (roubado pelo jogador, batido...).
	var c := car_of(v)
	if c:
		_leave_edge(c)
		if c.in_inter >= 0:
			(net.inters[c.in_inter] as RoadNet.Inter).occupants.erase(v.get_instance_id())
		cars.erase(c)


func nearest_taxi(pos: Vector3, max_d := 140.0) -> Vehicle:
	var best: Vehicle = null
	var bd := max_d
	for c: Car in cars:
		if c.v.is_taxi and not c.taxi_job.has("busy"):
			var d := c.v.global_position.distance_to(pos)
			if d < bd:
				bd = d
				best = c.v
	return best


func call_taxi(taxi: Vehicle, pickup: Vector3) -> bool:
	## Manda o táxi buscar alguém na calçada perto de pickup.
	var c := car_of(taxi)
	if c == null:
		return false
	var r := net.nearest_lane(pickup, 25.0)
	if int(r[0]) < 0:
		return false
	var e: RoadNet.Edge = net.edges[r[0]]
	# faixa da direita do mesmo sentido (encosta na calçada)
	var target: int = r[0]
	for sib in e.siblings:
		if (net.edges[sib] as RoadNet.Edge).lane > (net.edges[target] as RoadNet.Edge).lane:
			target = sib
	var path := net.find_path(c.edge, target)
	if path.is_empty():
		return false
	path.pop_front()
	c.path = path
	c.taxi_job = {"busy": true, "edge": target, "s": clampf(float(r[1]), 4.0, (net.edges[target] as RoadNet.Edge).length - 6.0)}
	return true


func send_taxi_to(taxi: Vehicle, dest: Vector3) -> bool:
	var c := car_of(taxi)
	if c == null:
		return false
	var r := net.nearest_lane(dest, 60.0)
	if int(r[0]) < 0:
		return false
	var path := net.find_path(c.edge, r[0])
	if path.is_empty():
		return false
	path.pop_front()
	c.path = path
	c.taxi_job = {"busy": true, "edge": r[0], "s": clampf(float(r[1]), 4.0, (net.edges[r[0]] as RoadNet.Edge).length - 6.0)}
	return true


func free_taxi(taxi: Vehicle) -> void:
	var c := car_of(taxi)
	if c:
		c.taxi_job = {}
		c.path = []


func set_night(on: bool) -> void:
	if on == night:
		return
	night = on
	for c: Car in cars:
		c.v.set_lights(on)
	for v: Vehicle in parked:
		if is_instance_valid(v):
			v.set_lights(false)
