class_name SkateRide
extends RefCounted
## Skate de verdade (GDD cap. 15 e 17):
##   · remada: o pé de trás empurra o chão num ciclo (~0,8 s; correndo ~0,55 s); cada empurrão
##     chega perto da velocidade de remada (4,3 m/s, ~6 forte) e gasta um pouco de fôlego;
##   · rolamento das rodinhas (liso no asfalto, pesado na pedra e na terra); areia, areia
##     molhada e lama travam a roda: devagar o skate para, rápido o skatista voa por cima;
##   · ladeira: a gravidade acelera na descida; acima de ~30 km/h o shape começa a tremer
##     (tremedeira) e quanto mais rápido maior a chance de cair; S arrasta o pé (freio);
##   · curva pelo peso no shape, raio que abre com a velocidade; curva fechada rápida demais
##     derrapa e depois derruba;
##   · ollie (pulo) sobe meio-fio e passa obstáculo; no ar, pulo de novo (ou correr + pulo) dá
##     kickflip: o shape gira inteiro e só dá para pousar se o giro terminou;
##   · bater de frente em meio-fio, poste ou gente acima de ~1 m/s derruba (rodinha é pequena);
##   · grind: caindo em cima de um corrimão, borda de caixote ou meio-fio (`SkatePark.lines`)
##     alinhado vira 50-50 (no ferro) ou 5-0 (na borda); atravessado vira boardslide. O atrito
##     freia (ferro menos que concreto), a descida acelera, A/D seguram o equilíbrio e Espaço
##     sai com ollie; no fim da linha o skate voa e pousa;
##   · rampa: saindo da borda de uma rampa o skate voa com a velocidade que tinha (aéreo).
## Parâmetros em data/rides.json ("skate").

const G := 9.8

var v: Vehicle
var c: Dictionary = {}
var rider_mass := 72.0
var deck: Node3D
var stamina := 1.0
var lean := 0.0
var pushing := false
var push_phase := 0.0
var braking := false
var fall := ""
var fall_speed := 0.0
var trick := ""               # manobra em andamento ("ollie", "kickflip")
var trick_done := ""          # manobra que acabou de pousar (o jogador mostra e zera)
var air_t := 0.0
var flip_t := -1.0
var wobble := 0.0
var _push_t := 0.0
var _pushed := false
var _takeoff_y := 0.0
var _wob_ph := 0.0
var _rng := RandomNumberGenerator.new()
var grinding := false
var grind := {}               # {line, t, dir, slide, bal, dist, kind, name}
var _air_from_grind := {}
var _lip_hold := 0.0
var _lip_pitch := 0.0


func gcfg(k: String, d: float) -> float:
	return float((c.get("grind", {}) as Dictionary).get(k, d))


func setup(vehicle: Vehicle) -> void:
	v = vehicle
	c = DB.rides.get("skate", {})
	rider_mass = float(c.get("massa_skatista", 72.0))
	deck = v.parts.root.get_node_or_null("shape")
	_rng.randomize()


func _f(k: String, d: float) -> float:
	return float(v.def.get(k, c.get(k, d)))


func airborne() -> bool:
	return v._vy != 0.0


func drive(delta: float, thr: float, brk: float, steer_in: float, jump: bool, sprint: bool) -> void:
	fall = ""
	if grinding:
		_grind_step(delta, steer_in, jump)
		return
	var air := airborne()
	var spd := absf(v.speed)
	var surf := v.chassis.surface
	if SkatePark.paved(v.global_position):
		surf = "pavimento"
	var locked := surf in (c.get("trava", []) as Array)
	var slope := sin(v.chassis.ground_pitch) if v.chassis.has_ground else 0.0
	var m := v.mass + rider_mass
	# remada
	pushing = thr > 0.05 and not air and not locked and stamina > 0.02
	braking = brk > 0.1 and not air and spd > 0.2
	if pushing:
		var cycle := _f("remada_forte_s", 0.56) if sprint else _f("remada_s", 0.78)
		var cap := _f("remada_forte_vel", 5.6) if sprint else _f("remada_vel", 4.3)
		_push_t += delta
		push_phase = fposmod(_push_t / cycle, 1.0)
		if push_phase > 0.45 and not _pushed:
			_pushed = true
			v.speed += maxf(cap - v.speed, 0.0) * _f("remada_ganho", 0.42) * thr
			stamina -= _f("gasto_remada", 0.006) * (1.6 if sprint else 1.0)
		elif push_phase < 0.45:
			_pushed = false
	else:
		_push_t = 0.0
		push_phase = 0.0
		_pushed = false
		stamina = minf(stamina + 0.05 * delta, 1.0)
	stamina = clampf(stamina, 0.0, 1.0)
	# ladeira, rolamento, ar e freio de pé
	var acc := -0.55 * _f("cda", 0.5) * v.speed * absf(v.speed) / m
	if not air:
		acc -= G * slope
	v.speed += acc * delta
	if not air:
		var crr := float((c.get("rolamento", {}) as Dictionary).get(surf, 0.02))
		var dec := crr * G + (_f("freio_pe", 2.3) * brk if braking else 0.0)
		v.speed = move_toward(v.speed, 0.0, dec * delta)
		if locked:
			# a roda finca na areia/lama
			if spd > 1.3:
				fall = "travou"
			v.speed = move_toward(v.speed, 0.0, 9.0 * delta)
		elif surf == "terra" and spd > 3.0 and _rng.randf() < 0.025 * spd * delta:
			fall = "pedrinha"
	v.set_brake(braking)
	# curva pelo peso
	var radius := lerpf(_f("curva_raio_min", 1.3), _f("curva_raio_rapido", 7.0), clampf(spd / 9.0, 0.0, 1.0))
	v.steer = move_toward(v.steer, steer_in, delta * 4.0)
	var yaw_rate := v.speed * v.steer / radius if not air else 0.0
	var a_lat := v.speed * yaw_rate
	lean = lerpf(lean, atan(a_lat / G), clampf(delta * 8.0, 0.0, 1.0))
	if absf(a_lat) > _f("cai_curva_g", 1.15) * G:
		fall = "curva"
	elif absf(a_lat) > _f("derrapa_g", 0.85) * G:
		v.speed *= 1.0 - 0.9 * delta     # derrapando de lado (power slide)
	v.rotate_y(yaw_rate * delta)
	# tremedeira em velocidade
	var w0 := _f("tremedeira_ms", 8.5)
	var w1 := _f("cai_tremedeira_ms", 11.5)
	wobble = clampf((spd - w0) / maxf(w1 - w0, 0.1), 0.0, 1.5) if not air else 0.0
	if wobble > 0.0 and _rng.randf() < pow(wobble, 2.0) * 0.7 * delta:
		fall = "tremedeira"
	# pulo e manobra
	if jump:
		if not air and spd > 0.3:
			v.hop(_f("ollie_ms", 2.75))
			trick = "kickflip" if sprint else "ollie"
			flip_t = 0.0 if sprint else -1.0
			air_t = 0.0
			_takeoff_y = v.global_position.y
			air = true
		elif air and flip_t < 0.0 and trick == "ollie":
			trick = "kickflip"
			flip_t = 0.0
	# no ar: encaixa no ferro/borda se cair em cima dele
	if air and _try_grind():
		return
	# anda
	var pitch0 := v.chassis.ground_pitch
	var fwd := v.global_transform.basis.z
	v.velocity = fwd * v.speed
	var before := v.global_position
	var pre := v.velocity
	var vy0 := v._vy
	v.move_and_slide()
	var nv := v._resolve_hits(pre)
	if (pre - nv).length() > _f("queda_batida_ms", 1.1) and not (air and air_t < 0.25):
		fall = "bateu"
	v.speed = nv.dot(fwd)
	v.velocity = nv
	v.chassis.sample(delta)
	if not air:
		_lip(delta, pitch0)
	if airborne():
		# no ar o shape não "deita" para o chão lá embaixo (a caixa raspava na borda da rampa) e
		# pousa quando a primeira rodinha toca (numa rampa, a de cima)
		v.chassis.ground_pitch = 0.0
		v.chassis.ground_roll = 0.0
		if v._vy < 0.0 and v.chassis.has_ground and not v.chassis.offsets.is_empty():
			v.chassis.ground_y = maxf(v.chassis.ground_y, v.global_position.y + float(v.chassis.offsets.max()))
	v._follow_ground(delta)
	if Ocean.current:
		v.speed *= Ocean.current.car_step(v, delta)
	fall_speed = maxf(spd, pre.length())
	# no ar e pouso
	if air:
		air_t += delta
		if flip_t >= 0.0:
			flip_t += delta
		if not airborne():
			_land(vy0)
	_visual(delta, (v.global_position - before).dot(fwd))


func _land(vy: float) -> void:
	if flip_t >= 0.0 and flip_t < _f("kickflip_s", 0.42) * 0.85:
		fall = "pouso"
	elif -vy > _f("pouso_max_ms", 4.6):
		fall = "pouso"
	elif v.chassis.surface in (c.get("trava", []) as Array):
		fall = "travou"
	elif fall == "" and not _air_from_grind.is_empty():
		trick_done = _air_from_grind["label"]
	elif fall == "" and trick == "aereo":
		if air_t > 0.15:
			trick_done = ("Aéreo (%.1f s)" % air_t).replace(".", ",")
	elif fall == "" and trick in ["ollie", "kickflip"]:
		var label := "Kickflip" if trick == "kickflip" else "Ollie"
		var dy := v.global_position.y - _takeoff_y
		if dy > 0.08:
			label += " subindo"
		elif dy < -0.25:
			label += " descendo"
		trick_done = label
	trick = ""
	flip_t = -1.0
	air_t = 0.0
	_air_from_grind = {}


func _visual(delta: float, moved: float) -> void:
	v.spin_wheels(moved)
	v.chassis.spring(delta)
	v.parts.root.position.y = v.chassis.heave
	v.parts.root.rotation.z = lerpf(v.parts.root.rotation.z, -lean * 0.45, clampf(delta * 8.0, 0.0, 1.0))
	if deck == null:
		return
	_wob_ph += delta * (9.0 + absf(v.speed))
	var roll := sin(_wob_ph) * 0.09 * wobble
	if flip_t >= 0.0:
		roll += clampf(flip_t / _f("kickflip_s", 0.42), 0.0, 1.0) * TAU
	deck.rotation.z = roll
	# ollie: o tail bate e o nose sobe no começo do pulo
	var pop := 0.0
	if air_t > 0.0:
		pop = 0.35 * (1.0 - smoothstep(0.0, 0.25, air_t))
	deck.rotation.x = lerpf(deck.rotation.x, -pop, clampf(delta * 20.0, 0.0, 1.0))


func rider_pose() -> String:
	if grinding:
		return "skate"
	if airborne():
		return "skate_ar"
	if pushing:
		return "skate_remar"
	if braking:
		return "skate_freio"
	return "skate"


## Borda da rampa: quando a roda da frente passa do alto e o chão some na frente, o skate ainda
## sobe pela rampa até as rodas de trás chegarem na borda; aí voa com a velocidade que tinha
## (velocidade vertical = velocidade × seno da inclinação).
func _lip(delta: float, pitch0: float) -> void:
	var y := v.global_position.y
	if _lip_hold <= 0.0:
		if pitch0 > 0.12 and v.speed > 1.0 and v.chassis.ground_pitch < pitch0 - 0.15 and v.chassis.ground_y < y - 0.03:
			_lip_hold = v.length * 0.3
			_lip_pitch = pitch0
		else:
			return
	var d := v.speed * delta
	_lip_hold -= d
	v.chassis.ground_y = y + d * sin(_lip_pitch)
	v.chassis.ground_pitch = _lip_pitch
	if _lip_hold <= 0.0:
		_lip_hold = 0.0
		v.hop(v.speed * sin(_lip_pitch))
		air_t = 0.0
		trick = "aereo"
		_takeoff_y = v.global_position.y


# ------------------------------------------------------------------ grind

func _try_grind() -> bool:
	if v._vy > 1.2:
		return false
	var vel := v.global_transform.basis.z * v.speed
	# o truck da frente é que encosta primeiro no ferro
	var p := v.global_position + v.global_transform.basis.z * signf(v.speed) * v.length * 0.3
	var reach := gcfg("alcance_m", 0.38)
	var hv := Vector2(vel.x, vel.z)
	if hv.length() < 0.8:
		return false
	for ln: Dictionary in SkatePark.lines:
		var a: Vector3 = ln["a"]
		var b: Vector3 = ln["b"]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var L2 := ab.length_squared()
		if L2 < 0.01:
			continue
		var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / L2, 0.0, 1.0)
		var q := a.lerp(b, t)
		if Vector2(p.x - q.x, p.z - q.z).length() > reach or t <= 0.01 or t >= 0.99:
			continue
		if p.y < q.y - 0.16 or p.y > q.y + 0.5:
			continue
		var dir := ab.normalized()
		var cosang := absf(hv.normalized().dot(dir))
		var ang := rad_to_deg(acos(clampf(cosang, 0.0, 1.0)))
		var slide := false
		if ang <= gcfg("angulo_reto", 35.0):
			slide = false
		elif ang >= gcfg("angulo_atravessado", 55.0):
			slide = true
		else:
			if p.y < q.y + 0.08:
				fall = "bateu"
				return true
			continue
		var sgn := 1.0 if hv.dot(dir) >= 0.0 else -1.0
		grinding = true
		grind = {"line": ln, "t": t, "dir": sgn, "slide": slide, "bal": _rng.randf_range(-0.15, 0.15), "dist": 0.0,
			"kind": String(ln.get("kind", "ferro")), "name": String(ln.get("name", ""))}
		v.speed = maxf(absf(hv.dot(dir)) if not slide else hv.length() * 0.8, 1.0)
		v._vy = 0.0
		flip_t = -1.0
		trick = ""
		return true
	return false


func grind_label() -> String:
	if grind.is_empty():
		return ""
	var ferro := String(grind["kind"]) == "ferro"
	var nm := "Boardslide" if bool(grind["slide"]) else ("50-50" if ferro else "5-0")
	return ("%s no %s (%.1f m)" % [nm, String(grind["name"]), float(grind["dist"])]).replace(".", ",")


func _grind_step(delta: float, steer_in: float, jump: bool) -> void:
	var ln: Dictionary = grind["line"]
	var a: Vector3 = ln["a"]
	var b: Vector3 = ln["b"]
	var L := maxf(a.distance_to(b), 0.01)
	var dir3 := (b - a) / L * float(grind["dir"])
	var ferro := String(grind["kind"]) == "ferro"
	var mu := gcfg("atrito_ferro", 0.7) if ferro else gcfg("atrito_borda", 1.5)
	if bool(grind["slide"]):
		mu *= 1.4
	v.speed += (-G * dir3.y - mu) * delta
	# equilíbrio: instável, o jogador corrige com A/D
	var bal := float(grind["bal"])
	bal += (_rng.randf_range(-1.0, 1.0) * gcfg("equilibrio_deriva", 1.1) + bal * 0.9 + steer_in * gcfg("equilibrio_controle", 2.6)) * delta
	grind["bal"] = bal
	var step := v.speed * delta / L * float(grind["dir"])
	var t := float(grind["t"]) + step
	grind["t"] = t
	grind["dist"] = float(grind["dist"]) + v.speed * delta
	var q := a.lerp(b, clampf(t, 0.0, 1.0))
	var yaw := atan2(dir3.x, dir3.z)
	v.rotation.y = yaw + (PI * 0.5 if bool(grind["slide"]) else 0.0)
	v.global_position = q - Vector3(0, 0.03 if not bool(grind["slide"]) else 0.11, 0)
	v.spin_wheels(0.0)
	if deck:
		deck.rotation.z = -bal * 0.35
	lean = bal * 0.4
	fall_speed = v.speed
	if absf(bal) > 1.0:
		_end_grind(false)
		fall = "equilibrio"
		return
	if jump:
		_end_grind(true)
		v.hop(_f("ollie_ms", 2.75) * 0.85)
		return
	if t <= 0.0 or t >= 1.0 or v.speed < 0.35:
		_end_grind(true)
		v._vy = minf(dir3.y * v.speed, -0.05)
		v.global_position.y += 0.03


func _end_grind(clean: bool) -> void:
	var label := grind_label()
	var ln: Dictionary = grind.get("line", {})
	if bool(grind.get("slide", false)) and not ln.is_empty():
		# sai do boardslide virando o shape de volta para a linha
		var d := ((ln["b"] as Vector3) - (ln["a"] as Vector3)) * float(grind["dir"])
		v.rotation.y = atan2(d.x, d.z)
	grinding = false
	grind = {}
	if clean:
		_air_from_grind = {"label": label}
		air_t = 0.01
	if deck:
		deck.rotation.z = 0.0
