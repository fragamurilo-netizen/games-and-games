class_name SurfRide
extends RefCounted
## Surf na onda simulada do `Ocean` (GDD cap. 15 e 22.4). Nada de onda "de mentira": a prancha é
## um corpo na superfície da mesma função de onda que se vê e que empurra quem nada.
##   · Forças: a gravidade puxa ladeira abaixo pela inclinação da água (`normal_at`); a água
##     arrasta pela velocidade relativa (`velocity_at` já traz o vai e vem da onda, a espuma que
##     corre para a praia, a corrente e o retorno); a quilha segura o lado quando se está em pé.
##   · Remar (deitado): braçada contra o arrasto (~1,4 m/s; forte ~1,8 m/s, gasta mais fôlego).
##     Furar a onda (segurar agachar): passa por baixo da espuma, gasta ar.
##   · Pegar a onda: remar para a praia na frente da onda; quando a face levanta a rabeta e a
##     prancha já corre perto da velocidade da onda, levantar (pulo) dá certo. Cedo demais
##     (sem onda) afunda a rabeta; tarde demais a onda passa.
##   · Em pé: A/D cavam a borda (raio mínimo pela velocidade), W bombeia, S recua o peso,
##     agachar abaixa o corpo (tubo). Na parede, a gravidade da face mantém a velocidade enquanto
##     se anda de lado; reto para baixo na parte que quebra = vaca (o bico enterra, caldo).
##     Curva fechada rápida demais = a borda pega. Sem velocidade, perde a onda e afunda.
##   · Tubo: andar de lado, agachado, onde a crista está quebrando por cima. Em pé onde fecha
##     sem estar agachado = caldo.
##   · Caldo: fica embaixo d'água pelo tamanho da onda, a espuma arrasta, gasta o ar; depois
##     volta deitado na prancha (leash).
##   · Nota da onda (0 a 10) pelo tempo em pé, velocidade, manobras e tubo.
## Parâmetros em data/rides.json ("surf"). Usado pelo `Player` no modo SURF.

enum { PADDLE, SIT, STAND, WIPEOUT }

const G := 9.81

var state := PADDLE
var board: Vehicle
var c: Dictionary = {}
var pos := Vector3.ZERO           # centro da prancha (y = superfície)
var vel := Vector3.ZERO           # velocidade horizontal (m/s)
var heading := 0.0                # yaw da prancha
var lean := 0.0                   # rad, + = esquerda
var crouch := 0.0
var push_phase := 0.0
var duck := false
var stamina := 1.0                # o jogador sincroniza com Swimmer.stamina / breath
var breath := 1.0
var done := false                 # chegou no raso: volta a andar carregando a prancha
var event := ""                   # aviso do quadro para o HUD ("" = nada)
var last_score := -1.0
var in_tube := false
var wave_speed := 0.0             # celeridade local da onda (m/s)
var face_push := 0.0              # aceleração da face na direção da praia (m/s²)
var _idle_t := 0.0
var _slow_t := 0.0
var _wipe_t := 0.0
var _push_t := 0.0
var _ride := {}                   # {t, dist, top, turns, tube, acc}
var _bob := 0.0
var _wave_dir := Vector3.ZERO
var _wake_distance := 0.0
var peel := Vector3.ZERO          # direção da parede aberta sobre a bancada
var face := 0.0                    # 0 fora da parede, 1 no trecho mais íngreme


func _f(k: String, d: float) -> float:
	return float(c.get(k, d))


func start(b: Vehicle, at: Vector3, yaw: float) -> void:
	c = DB.rides.get("surf", {})
	board = b
	pos = at
	heading = yaw
	vel = Vector3.ZERO
	state = PADDLE
	done = false
	event = ""
	duck = false
	in_tube = false
	face = 0.0
	face_push = 0.0
	lean = 0.0
	crouch = 0.0
	_idle_t = 0.0
	_wave_dir = Vector3.ZERO
	peel = Vector3.ZERO
	_wake_distance = 0.0
	_ride = {}
	_place(0.0)


func _vol() -> float:
	## Prancha grande boia mais, rema mais rápido e pega a onda mais cedo; curta vira mais.
	return float(board.def.get("volume_l", 30.0)) if board else 30.0


func step(delta: float, wish: Vector3, turn: float, fwd_in: float, jump: bool, sprint: bool, low: bool) -> void:
	event = ""
	var oc := Ocean.current
	if oc == null:
		done = true
		return
	var x := pos.x
	var z := pos.z
	var w := oc.surf_sample(x, z)
	var n := _board_normal(oc, float(w["height"]))
	var g_face := Vector3(n.x, 0.0, n.z) / maxf(n.y, 0.35) * G
	var wd: Vector2 = w["dir"]
	var wdir := Vector3(wd.x, 0, wd.y)        # para a praia
	_wave_dir = wdir
	var tangent: Vector2 = w["peel"]
	peel = Vector3(tangent.x, 0, tangent.y)
	face = w["face"]
	wave_speed = w["speed"]
	face_push = g_face.dot(wdir)
	var uw: Vector3 = w["velocity"]
	uw.y = 0.0
	var h := Vector3(sin(heading), 0, cos(heading))
	var side := Vector3(cos(heading), 0, -sin(heading))
	var vk := clampf(_vol() / 30.0, 0.7, 2.4)
	match state:
		PADDLE, SIT:
			_paddle(delta, wish, jump, sprint, low, g_face, uw, h, side, vk)
		STAND:
			_stand(delta, turn, fwd_in, low, g_face, uw, h, side, wdir, w)
		WIPEOUT:
			_wipe(delta, uw)
	# não entra em pedra nem sobe na areia correndo
	var nxt := pos + vel * delta
	var surface := oc.height_at(nxt.x, nxt.z)
	var depth := surface - oc.bed_at(nxt.x, nxt.z)
	if depth < 0.12 and state != STAND:
		vel *= 0.2
		nxt = pos + vel * delta
		surface = oc.height_at(nxt.x, nxt.z)
		depth = surface - oc.bed_at(nxt.x, nxt.z)
	_wake_distance = _wake_distance + pos.distance_to(nxt) if state == STAND else 0.0
	pos = nxt
	pos.y = surface
	if state == STAND and _wake_distance >= 1.25:
		_wake_distance = 0.0
		var aft := float(board.def.get("comp", 2.0)) * 0.4 if board else 0.8
		oc.board_wake(pos - Vector3(sin(heading), 0, cos(heading)) * aft, vel, lean)
	var leave := _f("sai_em_pe_m", 0.32) if state == STAND else _f("sai_m", 0.45)
	if depth < leave and state != WIPEOUT:
		if state == STAND:
			_end_ride("")
		done = true
	_place(delta)


# ------------------------------------------------------------------ deitado e sentado

func _paddle(delta: float, wish: Vector3, jump: bool, sprint: bool, low: bool, g_face: Vector3, uw: Vector3, h: Vector3, side: Vector3, vk: float) -> void:
	var moving := wish.length() > 0.1
	duck = low and state == PADDLE and breath > 0.05
	if moving or duck or jump:
		_idle_t = 0.0
		state = PADDLE
	else:
		_idle_t += delta
		if _idle_t > 2.5 and vel.length() < 0.4:
			state = SIT
	# vira para onde se quer ir (sentado gira com a perna, devagar)
	if moving:
		var want := atan2(wish.x, wish.z)
		heading = lerp_angle(heading, want, clampf(delta * (2.2 if state == PADDLE else 1.2), 0.0, 1.0))
	var thrust := 0.0
	if moving and state == PADDLE and not duck:
		var strong := sprint and stamina > 0.1
		thrust = (_f("remada_forte", 2.35) if strong else _f("remada", 1.55)) * clampf(0.85 + 0.15 * vk, 0.9, 1.25)
		stamina -= (_f("gasto_remada_forte", 0.03) if strong else _f("gasto_remada", 0.012)) * delta
		thrust *= 0.45 + 0.55 * smoothstep(0.0, 0.3, stamina)
		_push_t += delta * (1.5 if strong else 1.1)
	else:
		stamina = minf(stamina + 0.04 * delta, 1.0)
	stamina = maxf(stamina, 0.0)
	push_phase = fposmod(_push_t, 1.0)
	# furando a onda: embaixo da espuma a água corre menos e o corpo passa
	var water := uw * (0.25 if duck else 1.0)
	if duck:
		breath = maxf(breath - delta / maxf(_f("furar_s", 2.4), 0.5) * 0.5, 0.0)
	else:
		breath = minf(breath + delta * 0.2, 1.0)
	var rel := vel - water
	var k := _f("arrasto_deitado", 0.75) / clampf(0.8 + 0.2 * vk, 0.9, 1.3)
	var acc := h * thrust - rel * rel.length() * k - rel * 0.25
	# a quilha deitada também segura um pouco o lado
	acc -= side * rel.dot(side) * 1.2
	if state == PADDLE:
		acc += g_face * _f("peso_face_deitado", 0.55)
	else:
		acc += g_face * 0.25
	vel += acc * delta
	vel.y = 0.0
	if jump and state == PADDLE and not duck:
		_pop_up()


func takeoff_ready() -> bool:
	## O aviso do HUD usa a mesma janela de drop da ação de levantar.
	return _takeoff_error().is_empty()


func _takeoff_error() -> String:
	if done or duck or state != PADDLE or face_push < _f("levantar_ladeira", 0.5):
		return "sem_onda"
	var along := vel.dot(_wave_dir)
	var vk := clampf(_vol() / 30.0, 0.7, 2.4)
	# face em pé (íngreme) empurra mais: dá para levantar com menos velocidade, porque em pé a
	# gravidade inteira da face acelera a prancha
	var frac := lerpf(_f("levantar_vel_frac", 0.72), _f("levantar_vel_frac_ingreme", 0.42), smoothstep(0.5, 3.0, face_push))
	var need := wave_speed * frac / clampf(0.9 + 0.1 * vk, 1.0, 1.15)
	if along < need:
		return "atrasou"
	if Vector3(sin(heading), 0, cos(heading)).dot(_wave_dir) <= 0.2:
		return "de_lado"
	return ""


func _pop_up() -> void:
	event = _takeoff_error()
	if event.is_empty():
		state = STAND
		crouch = 0.6
		_slow_t = 0.0
		_ride = {"t": 0.0, "wall": 0.0, "dist": 0.0, "top": 0.0, "turns": 0, "tube": 0.0, "acc": 0.0, "t_turn": 0.0}
		event = "dropou"
		return
	vel *= 0.6


# ------------------------------------------------------------------ em pé

func _stand(delta: float, turn: float, fwd_in: float, low: bool, g_face: Vector3, uw: Vector3, h: Vector3, side: Vector3, wdir: Vector3, w: Dictionary) -> void:
	var spd := vel.length()
	crouch = move_toward(crouch, 1.0 if low else 0.35, delta * 3.0)
	# curva: a borda segura um raio mínimo; prancha curta vira mais
	var giro := float(board.def.get("giro", _f("giro_em_pe", 2.6))) if board else 2.6
	var yaw_rate := turn * giro * clampf(spd / 3.0, 0.35, 1.0)
	yaw_rate = clampf(yaw_rate, -spd / _f("raio_min", 2.6), spd / _f("raio_min", 2.6))
	heading += yaw_rate * delta
	h = Vector3(sin(heading), 0, cos(heading))
	side = Vector3(cos(heading), 0, -sin(heading))
	var a_lat := spd * yaw_rate
	lean = lerpf(lean, atan(a_lat / G), clampf(delta * 6.0, 0.0, 1.0))
	var rel := vel - uw
	var rf := rel.dot(h)
	var rl := rel.dot(side)
	# A borda converte a pressão da face em velocidade transversal
	# se o jogador embica para o ombro aberto, sem virar por conta própria.
	var trim := maxf(h.dot(peel), 0.0) * face
	var acc := g_face + h * trim * minf(maxf(face_push, 0.0), 3.0) * _f("borda_parede", 0.72)
	acc -= h * (_f("arrasto_em_pe", 0.06) * rf + _f("arrasto_quadrado_em_pe", 0.012) * rf * absf(rf))
	acc -= side * _f("quilha", 5.5) * rl
	if fwd_in > 0.1 and face_push > 0.2:
		acc += h * _f("bombear", 0.9) * fwd_in
	elif fwd_in < -0.1:
		acc -= h * _f("agachar_freia", 0.9) * rf * -fwd_in
	vel += acc * delta
	vel.y = 0.0
	spd = vel.length()
	# placar da onda
	_ride["t"] = float(_ride["t"]) + delta
	_ride["dist"] = float(_ride["dist"]) + spd * delta
	_ride["top"] = maxf(float(_ride["top"]), spd)
	_ride["t_turn"] = float(_ride["t_turn"]) + delta
	if spd > 3.0:
		_ride["acc"] = float(_ride["acc"]) + absf(yaw_rate) * delta
		if float(_ride["acc"]) > 1.1:
			_ride["turns"] = int(_ride["turns"]) + 1
			_ride["acc"] = 0.0
			event = "manobra"
	if float(_ride["t_turn"]) > 1.4:
		_ride["t_turn"] = 0.0
		_ride["acc"] = 0.0
	# tubo, vaca, borda e perder a onda
	var br := float(w["break"])
	var steep := face_push
	# tempo na parede (onda ainda em pé, não na espuma): é o que vale nota
	if face > 0.12 and br < 0.65 and steep > 0.3:
		_ride["wall"] = float(_ride["wall"]) + delta
	var angle := rad_to_deg(acos(clampf(h.dot(wdir), -1.0, 1.0)))
	in_tube = br > 0.5 and face > 0.3 and steep > 1.0 and angle > 50.0 and crouch > 0.75
	if in_tube:
		_ride["tube"] = float(_ride["tube"]) + delta
	if absf(a_lat) > _f("cai_curva_g", 1.5) * G:
		_wipeout("borda")
		return
	# o drop em si é reto para baixo: a vaca vale depois de ~0,7 s (era hora de cavar)
	if float(_ride["t"]) > _f("drop_s", 0.7) and br > _f("vaca_quebra", 0.6) and steep > _f("vaca_ladeira", 0.42) * G and angle < _f("vaca_angulo_graus", 28.0):
		_wipeout("vaca")
		return
	if br > 0.9 and steep > 0.5 * G and crouch < 0.7:
		_wipeout("fechou")
		return
	if rel.length() < _f("perde_onda_ms", 1.25) and spd < wave_speed * 0.5:
		_slow_t += delta
		if _slow_t > _f("perde_onda_s", 0.6):
			_end_ride("perdeu")
			state = PADDLE
			vel *= 0.4
	else:
		_slow_t = 0.0


func _wipeout(why: String) -> void:
	_end_ride(why)
	state = WIPEOUT
	var hgt := 0.0
	if Ocean.current:
		hgt = float(Ocean.current.surf_sample(pos.x, pos.z)["e"]) * 2.0
		Ocean.current.splash(pos, clampf(hgt * 0.65, 0.4, 1.6))
	_wipe_t = _f("caldo_s", 1.2) + _f("caldo_por_m", 1.6) * hgt
	vel *= 0.3
	event = why


func _wipe(delta: float, uw: Vector3) -> void:
	_wipe_t -= delta
	breath = maxf(breath - delta * 0.12, 0.0)
	vel = vel.lerp(uw * 0.9, clampf(delta * 3.0, 0.0, 1.0))
	vel.y = 0.0
	if _wipe_t <= 0.0:
		state = PADDLE
		event = "voltou"


func _end_ride(why: String) -> void:
	in_tube = false
	if _ride.is_empty():
		return
	var t := float(_ride["t"])
	var sc := 0.45 * minf(float(_ride["wall"]), 12.0) + 0.05 * minf(t, 20.0) + 0.5 * minf(int(_ride["turns"]), 6) + 1.6 * minf(float(_ride["tube"]), 3.0) + 0.18 * float(_ride["top"])
	if why in ["vaca", "fechou", "borda"]:
		sc *= 0.75
	last_score = clampf(sc, 0.0, 10.0) if t > 1.5 else 0.0
	_ride = {}


func ride_info() -> Dictionary:
	return _ride


# ------------------------------------------------------------------ prancha e corpo

func _board_normal(oc: Ocean, y: float) -> Vector3:
	# Bico e rabeta leem a água de acordo com o comprimento da prancha.
	# A borda lê a inclinação transversal. Uma crista curta sob o centro
	# não lança a prancha como acontecia com uma única normal pontual.
	var axis := Vector2(sin(heading), cos(heading))
	var side := Vector2(axis.y, -axis.x)
	var span := float(board.def.get("comp", 2.0)) * 0.40 if board else 0.80
	var nose := oc.height_at(pos.x + axis.x * span, pos.z + axis.y * span)
	var tail := oc.height_at(pos.x - axis.x * span, pos.z - axis.y * span)
	var rail := oc.height_at(pos.x + side.x * 0.32, pos.z + side.y * 0.32)
	var slope := axis * ((nose - tail) / (2.0 * span)) + side * ((rail - y) / 0.32)
	return Vector3(-slope.x, 1.0, -slope.y).normalized()


func _place(delta: float) -> void:
	var oc := Ocean.current
	if oc == null or board == null:
		return
	if delta == 0.0:
		pos.y = oc.height_at(pos.x, pos.z)
	var n := _board_normal(oc, pos.y)
	var f := Vector3(sin(heading), 0, cos(heading))
	var up := n.lerp(Vector3.UP, 0.08).normalized()
	var r := up.cross(f).normalized()
	f = r.cross(up).normalized()
	var b := Basis(r, up, f)
	var rl := -lean * (0.8 if state == STAND else 0.1)
	b = b * Basis(Vector3.BACK, rl)
	_bob += delta
	var sink := 0.0
	match state:
		SIT:
			sink = 0.12
		PADDLE:
			sink = 0.05 + (0.45 if duck else 0.0)
		WIPEOUT:
			# a prancha vai embora presa no leash, rolando na espuma
			b = b * Basis(Vector3.BACK, sin(_bob * 5.0) * 1.2) * Basis(Vector3.UP, _bob * 2.0)
			board.global_transform = Transform3D(b, pos + Vector3(f.x * -2.0, 0.0, f.z * -2.0))
			return
	board.global_transform = Transform3D(b, pos - Vector3(0, sink, 0))


## Onde fica o corpo do surfista (transform) e a pose.
func rider_xform() -> Transform3D:
	var b := board.global_transform
	match state:
		STAND:
			return Transform3D(b.basis * Basis(Vector3.UP, -PI * 0.5), b.origin + b.basis.y * 0.06)
		WIPEOUT:
			return Transform3D(Basis(Vector3.UP, heading), pos - Vector3(0, 1.0, 0))
		_:
			return Transform3D(b.basis, b.origin + b.basis.y * 0.04 - b.basis.z * 0.25)


func rider_pose() -> String:
	match state:
		STAND:
			return "surf_em_pe"
		SIT:
			return "surf_sentado"
		WIPEOUT:
			return "caldo"
	return "surf_furar" if duck else "surf_remar"
