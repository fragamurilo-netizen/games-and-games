class_name VehicleCrew
extends Node
## Gente de verdade em todo veículo em movimento (GDD cap. 10, 17 e 46). Cada carro, moto,
## caminhão, van e ônibus do trânsito leva motorista e, conforme o caso, passageiros: casal,
## família com as crianças no banco de trás, amigos, passageiros de aplicativo; a viatura leva a
## dupla de PMs fardados, a ambulância os socorristas, o caminhão de lixo os garis, o ônibus o
## motorista, o cobrador e quem está indo para algum lugar (moradores daqui que embarcam no
## ponto e gente de fora). Todos são pessoas da simulação (SimWorld): têm nome, família, idade,
## emprego e uniforme, aparecem no dossiê e voltam a ser usadas na próxima viagem.
## Quando o jogador toma o carro, quem estava dentro desce e foge; numa batida, desce e fica.

const TICK := 0.1
const POOL_REUSE := 10           ## com tantos livres de fora, reaproveita em vez de criar
const UNIFORMED := ["policial", "socorrista", "bombeiro", "gari", "vigilante", "motorista_onibus", "cobrador", "taxista", "motorista_caminhao", "marinheiro", "piloto"]
const PRIVATE_JOBS := ["trabalho_fora", "trabalho_fora", "trabalho_fora", "", "caminhoneiro", "entregador", "motorista_particular"]

var sim: SimWorld
var traffic: Traffic
var crews: Dictionary = {}       # id da instância do veículo -> {v: Vehicle, ids: Array[int], seats: Dictionary seat->id, t_off: float}
var places: Array = []           # [nome do bairro, cidade]
var rng := RandomNumberGenerator.new()
var stats := {"veiculos": 0, "pessoas": 0, "criadas": 0, "reusadas": 0, "embarques": 0}
var _t := 0.0


func setup(s: SimWorld, t: Traffic, districts: Array) -> void:
	sim = s
	traffic = t
	name = "GenteNosVeiculos"
	rng.seed = int(DB.cfg("semente", 2026)) + 77
	for d: Dictionary in districts:
		if String(d.get("nome", "")) != "":
			places.append([String(d["nome"]), String(d.get("cidade", ""))])
	if places.is_empty():
		places.append(["Centro", "Porto Aurora"])
	traffic.bus_at_stop.connect(_on_bus_at_stop)
	_tick()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	_tick()


func _tick() -> void:
	# 1) todo veículo andando no trânsito ganha quem vai nele
	for c: Traffic.Car in traffic.cars:
		if is_instance_valid(c.v) and c.v.mode == Vehicle.AI and not crews.has(c.v.get_instance_id()):
			_staff(c.v)
	# 2) acompanha cada tripulação: posição, veículo sumido, roubado ou batido
	for key: int in crews.keys():
		var cr: Dictionary = crews[key]
		var o: Variant = cr["v"]
		if not is_instance_valid(o) or (o as Node).is_queued_for_deletion():
			_leave(cr, "sumiu")
			crews.erase(key)
			continue
		var v := o as Vehicle
		if v.mode == Vehicle.PLAYER:
			_eject(cr, v, true)
			crews.erase(key)
			continue
		if v.wrecked or v.mode == Vehicle.PARKED:
			cr["t_off"] = float(cr.get("t_off", 0.0)) + TICK
			if float(cr["t_off"]) > 2.5:
				_eject(cr, v, false)
				crews.erase(key)
				continue
		var yaw := v.rotation.y
		for id: int in cr["ids"]:
			var p: Person = sim.people[id]
			p.pos = v.global_position
			p.yaw = yaw
			if v.has_meta("driver_exit") and p.state == Person.RIDE:
				var st: Dictionary = v.parts.seats[int(p.ride.get("seat", 0))]
				var progress := driver_exit(v, p, st)
				if progress >= 0.0:
					var xf := exit_transform(v, st, progress)
					p.pos = xf.origin
					p.yaw = xf.basis.get_euler().y
	stats["veiculos"] = crews.size()
	var n := 0
	for key in crews:
		n += (crews[key]["ids"] as Array).size()
	stats["pessoas"] = n


# ------------------------------------------------------------------ montar a tripulação

func _staff(v: Vehicle) -> void:
	var seats: Array = v.parts.seats
	var cr := {"v": v, "ids": [], "seats": {}, "t_off": 0.0}
	crews[v.get_instance_id()] = cr
	if seats.is_empty():
		return
	var tri: Dictionary = v.def.get("tripulacao", {})
	var origin := _place_name()
	var dest := _place_name()
	var drv_job := String(tri.get("motorista", ""))
	var driver: Person
	if drv_job != "":
		driver = _get_visitor(drv_job, 21, 62, origin)
		driver.in_uniform = not driver.work_looks.is_empty()
	else:
		var job: String = PRIVATE_JOBS[rng.randi() % PRIVATE_JOBS.size()]
		if v.two_wheels():
			job = "entregador" if v.def.get("estilo", "") == "entrega" else ("trabalho_fora" if rng.randf() < 0.7 else "")
		driver = _get_visitor(job, 18, 78, origin)
	_sit(cr, driver, _seat_of(seats, "motorista", 0), "Dirigindo %s" % _trip_label(v, dest))
	var service := String(v.def.get("servico", ""))
	# serviço: o resto da equipe nos bancos que sobrarem, na ordem
	for job in tri.get("extra", []):
		var free := _free_seat(cr, seats, ["passageiro"])
		if free < 0:
			break
		var q := _get_visitor(String(job), 21, 58, driver.origin)
		q.in_uniform = not q.work_looks.is_empty()
		_sit(cr, q, free, "Em serviço (%s)" % String(DB.jobs.get(job, {}).get("nome", job)).to_lower())
	if tri.has("cobrador"):
		var cs := _seat_of(seats, "cobrador", -1)
		if cs >= 0:
			var cb := _get_visitor(String(tri["cobrador"]), 19, 58, driver.origin)
			cb.in_uniform = true
			_sit(cr, cb, cs, "Cobrando as passagens")
	if tri.has("passageiros"):
		_fill_passengers(cr, seats, tri, dest)
		return
	if service != "" or v.is_taxi:
		return
	_private_company(cr, seats, driver, v, dest)


func _private_company(cr: Dictionary, seats: Array, driver: Person, v: Vehicle, dest: String) -> void:
	## Carro, moto e caminhão de gente comum: sozinho, casal, família (criança sempre atrás),
	## amigos ou passageiro de aplicativo.
	var r := rng.randf()
	var front := _seat_of(seats, "passageiro", -1)
	if v.two_wheels():
		if r < 0.22 and front >= 0:
			var g := _family_member(driver, "conjuge" if driver.age >= 20 and rng.randf() < 0.6 else "amigo")
			_sit(cr, g, front, "Na garupa, indo para %s" % dest)
		return
	if driver.job == "motorista_particular":
		for k in rng.randi_range(1, 2):
			var back := _free_seat(cr, seats, ["passageiro"], 2)
			if back < 0:
				break
			var q := _get_visitor("", 18, 75, _place_name())
			_sit(cr, q, back, "Passageiro de aplicativo, indo para %s" % dest)
		return
	if r < 0.42:
		return
	if r < 0.9 and driver.age >= 22 and front >= 0:
		var sp := _family_member(driver, "conjuge")
		_sit(cr, sp, front, "Indo para %s" % dest)
		if r >= 0.7:
			for k in rng.randi_range(1, 3):
				var back := _free_seat(cr, seats, ["passageiro"], 2)
				if back < 0:
					break
				var kid := _family_member(driver, "filho")
				_sit(cr, kid, back, "Indo com a família para %s" % dest)
		return
	for k in rng.randi_range(1, 3):
		var s := _free_seat(cr, seats, ["passageiro"])
		if s < 0:
			break
		var fr := _family_member(driver, "amigo")
		_sit(cr, fr, s, "Indo com amigos para %s" % dest)


func _fill_passengers(cr: Dictionary, seats: Array, tri: Dictionary, dest: String) -> void:
	## Ônibus: gente de fora sentada (e algumas em pé no corredor). No escolar, um monitor adulto
	## e alunos da idade certa.
	var rg: Array = tri["passageiros"]
	var n := rng.randi_range(int(rg[0]), int(rg[1]))
	var ages: Array = tri.get("idade_passageiros", [14, 80])
	if tri.get("monitor", false):
		var ms := _free_seat(cr, seats, ["passageiro"])
		if ms >= 0:
			_sit(cr, _get_visitor("", 24, 60, _place_name()), ms, "Monitor do ônibus escolar")
	var spread := _shuffled_free(cr, seats, ["passageiro"])
	var standing := _shuffled_free(cr, seats, ["em_pe"])
	for i in n:
		var s := -1
		if not spread.is_empty():
			s = spread.pop_back()
		elif not standing.is_empty() and int(ages[0]) >= 13:
			s = standing.pop_back()
		if s < 0:
			break
		var q := _get_visitor("estudante" if int(ages[1]) <= 17 else "", int(ages[0]), int(ages[1]), _place_name())
		_sit(cr, q, s, ("Indo para a escola" if int(ages[1]) <= 17 else "De ônibus para %s" % dest))


func _on_bus_at_stop(bus: Vehicle, stop: Dictionary) -> void:
	## Moradores daqui que acabaram de embarcar no ponto (SimWorld os pôs "fora") entram no
	## ônibus de verdade: sentam onde tiver banco, senão vão em pé.
	var cr: Dictionary = crews.get(bus.get_instance_id(), {})
	if cr.is_empty():
		return
	var sp: Vector3 = stop.get("pos", bus.global_position)
	var seats: Array = bus.parts.seats
	for p: Person in sim.people:
		if p.state != Person.AWAY or not p.ride.is_empty() or p.origin != "":
			continue
		if Vector2(p.pos.x - sp.x, p.pos.z - sp.z).length() > 9.0:
			continue
		var s := _free_seat(cr, seats, ["passageiro"])
		if s < 0:
			s = _free_seat(cr, seats, ["em_pe"])
		if s < 0:
			break
		_sit(cr, p, s, "De ônibus, indo trabalhar")
		stats["embarques"] += 1


# ------------------------------------------------------------------ lugares

func _seat_of(seats: Array, role: String, fallback: int) -> int:
	for i in seats.size():
		if String(seats[i]["papel"]) == role:
			return i
	return fallback


func _free_seat(cr: Dictionary, seats: Array, roles: Array, skip_rows := 0) -> int:
	## Primeiro lugar livre com esse papel (skip_rows = quantos lugares de passageiro pular do
	## começo: 2 deixa o banco da frente para o adulto).
	var seen := 0
	var taken: Dictionary = cr["seats"]
	for i in seats.size():
		if not (String(seats[i]["papel"]) in roles):
			continue
		seen += 1
		if seen <= skip_rows - 1:
			continue
		if not taken.has(i):
			return i
	return -1


func _shuffled_free(cr: Dictionary, seats: Array, roles: Array) -> Array:
	var out: Array = []
	for i in seats.size():
		if String(seats[i]["papel"]) in roles and not (cr["seats"] as Dictionary).has(i):
			out.append(i)
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out


func _sit(cr: Dictionary, p: Person, seat: int, label: String) -> void:
	if seat < 0 or p == null:
		return
	var v: Vehicle = cr["v"]
	var st: Dictionary = v.parts.seats[seat]
	p.ride = {"v": v, "seat": seat}
	p.state = Person.RIDE
	p.bid = -1
	p.floor_i = 0
	p.pose = String(st.get("pose", "sentado"))
	p.seat = float(st.get("h", 0.0))
	p.pos = v.global_position
	p.yaw = v.rotation.y
	p.label = label
	(cr["ids"] as Array).append(p.id)
	(cr["seats"] as Dictionary)[seat] = p.id
	if seat == _seat_of(v.parts.seats, "motorista", 0) and p.age >= 18:
		v.driver_id = p.id


# ------------------------------------------------------------------ descer

func _leave(cr: Dictionary, _why: String) -> void:
	## O veículo saiu do mapa (ou foi tirado): quem estava nele segue a vida fora daqui.
	for id: int in cr["ids"]:
		var p: Person = sim.people[id]
		if p.state != Person.RIDE:
			continue
		p.ride = {}
		p.state = Person.AWAY
		p.seat = 0.0
		p.pose = "em_pe"
		if p.origin != "":
			p.away_until = 1e12
			p.in_uniform = false
			p.label = "Fora da cidade (mora em %s)" % p.origin
		else:
			p.label = "Trabalhando fora da cidade"


## A entrega do carro ao jogador e a próxima atualização da tripulação podem
## estar em quadros diferentes. Não deixe o condutor voltar ao banco neste intervalo.
static func driver_exit(v: Vehicle, p: Person, st: Dictionary) -> float:
	if st.get("papel") != "motorista" or not (st.has("ceiling") or st.has("moto")):
		return -1.0
	if v.mode == Vehicle.PLAYER and p.ride.has("exiting"):
		return 1.0
	if v.mode != Vehicle.AI or not v.has_meta("boarding") or not v.has_meta("driver_exit"):
		p.ride.erase("exiting")
		return -1.0
	p.ride["exiting"] = true
	return clampf(float(v.get_meta("driver_exit")), 0.0, 1.0)


static func exit_transform(v: Vehicle, st: Dictionary, progress: float) -> Transform3D:
	var seat: Vector3 = st["p"]
	var start := v.parts.root.global_transform * Transform3D(Basis(Vector3.UP, float(st.get("yaw", 0.0))), seat)
	if st.has("moto"):
		# empurrado para o lado contrário de quem chegou
		var away := -float(v.get_meta("boarding_side", 1.0))
		var off := v.global_transform * Transform3D(Basis(Vector3.UP, away * 0.7), Vector3(away * 0.95, 0, seat.z - 0.05))
		var over := start.interpolate_with(off, smoothstep(0.1, 1.0, progress))
		over.origin.y = lerpf(start.origin.y, off.origin.y, smoothstep(0.4, 1.0, progress))
		return over
	# Sai pela esquerda, alinhado ao banco. O jogador espera 65 cm atrás.
	var end := v.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(v.width * 0.5 + 0.7, 0, seat.z))
	var xf := start.interpolate_with(end, smoothstep(0.0, 1.0, progress))
	xf.origin.y = lerpf(start.origin.y, end.origin.y, smoothstep(0.38, 0.97, progress))
	return xf


## Quem dirigia acabou de ser posto para fora: já não faz parte da tripulação. Arrancado à força cai
## no chão e corre quando levanta; rendido, sai correndo na hora.
func throw_out(v: Vehicle, from: Vector3, forced: bool) -> void:
	var cr: Dictionary = crews.get(v.get_instance_id(), {})
	for id: int in cr.get("ids", []):
		var p: Person = sim.people[id]
		var st: Dictionary = v.parts.seats[int(p.ride.get("seat", 0))] if p.state == Person.RIDE else {}
		if st.get("papel") != "motorista":
			continue
		var xf := exit_transform(v, st, 1.0)
		(cr["ids"] as Array).erase(id)
		p.pos = xf.origin
		p.yaw = xf.basis.get_euler().y
		p.ride = {}
		p.seat = 0.0
		p.pose = "em_pe"
		p.bid = -1
		p.state = Person.IDLE
		p.fear = 1.0
		p.remember(Clock.minutes, "Teve o veículo tomado na rua")
		v.driver_id = -1
		if not forced:
			sim.flee(p, from)
			return
		sim.fall_down(p, 3.0)
		p.goal["fugir_de"] = from
		var nb: NpcBody = traffic.game.npcs.body_of(p) if traffic and traffic.game else null
		if nb:
			var push := (p.pos - v.global_position).slide(v.global_basis.z).slide(Vector3.UP).normalized()
			nb.knock_down((push + Vector3.UP * 0.12) * 34.0)
		return


func _eject(cr: Dictionary, v: Vehicle, stolen: bool) -> void:
	## Desce todo mundo pela porta; com o carro tomado, fogem; depois de uma batida, ficam ali.
	for id: int in cr["ids"]:
		var p: Person = sim.people[id]
		if p.state != Person.RIDE:
			continue
		var st: Dictionary = v.parts.seats[int(p.ride.get("seat", 0))]
		var local: Vector3 = st["p"]
		var side := 1.0 if local.x >= 0.0 else -1.0
		if stolen and p.ride.has("exiting"):
			var xf := exit_transform(v, st, 1.0)
			p.pos = xf.origin
			p.yaw = xf.basis.get_euler().y
		else:
			p.pos = v.global_transform * Vector3(side * (v.width * 0.5 + 0.7), 0.0, local.z)
			p.pos.y = v.global_position.y
		p.ride = {}
		p.seat = 0.0
		p.pose = "em_pe"
		p.state = Person.IDLE
		p.bid = -1
		p.label = "Desceu do veículo"
		if stolen:
			p.remember(Clock.minutes, "Teve o veículo tomado na rua")
			sim.flee(p, v.global_position)
		else:
			p.remember(Clock.minutes, "Sofreu uma batida de trânsito")
			p.fear = minf(p.fear + 0.5, 1.0)
	if v.driver_id >= 0:
		v.driver_id = -1


# ------------------------------------------------------------------ quem

func _get_visitor(job: String, lo: int, hi: int, origin: String) -> Person:
	## Alguém de fora livre (com esse emprego) ou uma pessoa nova.
	var free: Array = []
	for p: Person in sim.people:
		if p.origin == "" or p.state != Person.AWAY or not p.ride.is_empty() or p.has_meta("em_patrulha") or p.has_meta("internado"):
			continue
		if p.age < lo or p.age > hi:
			continue
		if job != "" and p.job != job:
			continue
		if job == "" and p.job in UNIFORMED:
			continue
		free.append(p)
	if free.size() >= (1 if job in UNIFORMED else POOL_REUSE):
		stats["reusadas"] += 1
		return free[rng.randi() % free.size()]
	stats["criadas"] += 1
	return sim.make_visitor(lo, hi, job, origin)


func _family_member(of: Person, tipo: String) -> Person:
	## Reaproveita o parente que já existe (e está livre); senão cria e liga.
	for oid in of.rel:
		var t := String((of.rel[oid] as Dictionary).get("tipo", ""))
		var want := tipo
		if tipo == "filho" and t in ["filho", "filha"]:
			want = t
		if t != want:
			continue
		var q: Person = sim.people[int(oid)]
		if q.state == Person.AWAY and q.ride.is_empty() and q.origin != "" and not q.has_meta("em_patrulha") and not q.has_meta("internado"):
			stats["reusadas"] += 1
			return q
	stats["criadas"] += 1
	return sim.make_relative(of, tipo)


func _place_name() -> String:
	var pl: Array = places[rng.randi() % places.size()]
	return pl[0] if pl[1] == "" or pl[1] == pl[0] else "%s, %s" % [pl[0], pl[1]]


func _trip_label(v: Vehicle, dest: String) -> String:
	var nm := String(v.def.get("nome", "veículo")).to_lower()
	return "%s para %s" % [nm, dest]


func riders_of(v: Vehicle) -> Array:
	var cr: Dictionary = crews.get(v.get_instance_id(), {})
	var out: Array = []
	for id in cr.get("ids", []):
		out.append(sim.people[id])
	return out
