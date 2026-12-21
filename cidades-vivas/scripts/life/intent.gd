class_name Intent
extends RefCounted
## Decisão curta do pedestre na faixa. Entrar e sair usam limiares diferentes,
## senão a pessoa fica alternando entre esperar e atravessar na borda.


static func wait_for_car(already: bool, ahead_m: float, lateral_m: float) -> bool:
	if ahead_m < 0.0:
		return false
	if already:
		return ahead_m < 16.0 and lateral_m < 4.2
	return ahead_m < 11.0 and lateral_m < 3.4


## A janela entre a frente e a traseira do carro precisa coincidir com a
## passagem da pessoa pela faixa dele. Desconsidera viadutos e tráfego paralelo.
static func vehicle_risk(rel: Vector3, velocity: Vector3, fwd: Vector3, waiting: bool, meters: float, pace: float, half_width: float, half_length: float) -> int:
	if absf(rel.y) >= 2.5:
		return 0
	var lateral := rel.cross(fwd).y
	var speed := velocity.cross(fwd).y
	if absf(speed) < 0.8:
		return 0
	var eta := -lateral / speed
	var buffer := (half_length + 0.75) / absf(speed)
	if eta < -buffer or eta - buffer > (3.4 if waiting else 3.0):
		return 0
	var lane := rel.dot(fwd) + velocity.dot(fwd) * maxf(eta, 0.0)
	var gap := half_width + 0.65
	if lane < 0.65 or lane > meters + gap:
		return 0
	pace = maxf(0.5, pace)
	if eta - buffer > (lane + gap) / pace + 0.45 or eta + buffer < (lane - gap) / pace - (1.1 if waiting else 0.8):
		return 0
	var side := -1 if lateral > 0.0 else 1
	return side * 2 if absf(speed) > 7.0 and eta - buffer < 0.65 and lane < gap + 1.3 else side


static func in_crossing(p: Person) -> bool:
	if p.state != Person.WALK or p.path_i >= p.path.size() or not p.has_meta("travessia"):
		return false
	var status: Dictionary = p.get_meta("travessia")
	return status.destino == p.path[p.path_i] and status.via.x >= 0


static func look_delay(p: Person) -> float:
	return (0.30 if p.running else 0.55) + 0.035 * (absi(p.id * 7) % 11)


static func crossing_pace(p: Person) -> float:
	# Mesmo parado no sinal, estima o tempo de travessia pelo passo habitual.
	return (SimWorld.RUN if p.running else SimWorld.WALK) * clampf(p.gait, 0.5, 1.3)


## Na cidade inicial uma única reta da rota pode passar por várias esquinas.
## A cada aproximação, confere o semáforo e as duas direções do trânsito.
static func local_wait(p: Person, traffic: Traffic, car: Vehicle) -> bool:
	var dest := p.path[p.path_i]
	var step := dest - p.pos
	step.y = 0.0
	var meters := step.length()
	if meters < 0.35:
		return false
	var now := traffic.time
	var status: Dictionary = p.get_meta("travessia", {})
	var net_id := traffic.get_instance_id()
	if status.get("destino") != dest or status.get("rede") != net_id:
		status = {"destino": dest, "rede": net_id, "via": Vector2i(-1, -1),
			"espera": false, "pede": false, "olhar": now, "consulta": now, "sinal": -1}
		p.set_meta("travessia", status)
	if now < float(status.consulta):
		return bool(status.espera)
	status.consulta = now + 0.09 + 0.008 * (absi(p.id) % 5)
	var fwd := step / meters
	var light: int = traffic.pedestrian_signal(p.pos, fwd)
	if light >= 0 and status.sinal < 0:
		status.via = Vector2i.ZERO
		status.olhar = now + look_delay(p)
		p.set_meta("gesto_rua", "olhar_faixa")
	status.sinal = light
	var pace := crossing_pace(p)
	var waiting := bool(status.espera)
	var risk: int = traffic.crossing_risk(p.pos, fwd, waiting, meters, pace)
	if is_instance_valid(car):
		var risk_player := vehicle_risk(car.global_position - p.pos, car.moving_velocity(), fwd, waiting, meters, pace, car.width * 0.5, car.length * 0.5)
		if absi(risk_player) > absi(risk):
			risk = risk_player
	if risk != 0 and light <= 0:
		p.set_meta("lado_rua", signi(risk))
		if absi(risk) == 2 and now >= float(p.get_meta("susto_ate", -1.0)):
			p.set_meta("gesto_rua", "recuo_faixa")
			p.set_meta("susto_ate", now + 9.0)
			status.olhar = now + 0.65
		elif not waiting:
			p.set_meta("gesto_rua", "olhar_faixa")
	status.pede = light <= 0 and (light == 0 or risk != 0)
	status.espera = light > 0 or now < float(status.olhar) or risk != 0
	if status.espera:
		p.yaw = atan2(fwd.x, fwd.z)
	return bool(status.espera)
