extends Node
## Bicicleta, skate e surf (GDD cap. 10, 15 e 17). Roda no CI, sem tela:
##   1. bicicleta no pátio: passeio no plano chega a ~20-28 km/h; em pé vai mais rápido e cansa;
##      subida de 8% derruba a velocidade; areia fofa quase não anda; pulo sobe o meio-fio; bater
##      de frente no muro derruba o ciclista;
##   2. skate no pátio: remada chega a ~15 km/h; areia trava e derruba; ollie sobe o meio-fio e
##      conta a manobra; sem ollie o meio-fio derruba; rápido demais dá tremedeira; pista de
##      skate montada: grind no corrimão e no caixote, voo saindo da rampinha;
##   3. surf no mar de Porto Aurora: remada no plano ~1,4 m/s; um surfista automático rema,
##      levanta na onda e anda de lado por vários segundos; descer reto na parte que quebra
##      dá vaca; levantar sem onda não dá certo.
##   godot --headless --path . -- --tool=ride_test [--so=bike|skate|surf] [--verbose]

var _fails := 0
var _only := ""
var _verbose := false
var yard: Node3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			_only = a.substr(5)
		elif a == "--verbose":
			_verbose = true
	_run.call_deferred()


func _ok(cond: bool, msg: String) -> void:
	if not cond:
		_fails += 1
		printerr("FALHA: " + msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	yard = Node3D.new()
	add_child(yard)
	_box(Vector3(3000, 1, 3000), Transform3D(Basis.IDENTITY, Vector3(5000, -0.5, 5000)))
	await _frames(2)
	if _only in ["", "bike"]:
		await _bike_tests()
	if _only in ["", "skate"]:
		await _skate_tests()
	if _only in ["", "surf"]:
		_surf_tests()
	if _fails > 0:
		printerr("%d falha(s)" % _fails)
		get_tree().quit(1)
	else:
		print("bicicleta, skate e surf ok")
		get_tree().quit(0)


func _box(size: Vector3, xf: Transform3D) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	yard.add_child(b)
	b.global_transform = xf
	return b


func _ride(kind: String, at: Vector3, yaw := 0.0) -> Vehicle:
	var v := Vehicle.new()
	v.setup(DB.vehicles[kind], Color(0.2, 0.4, 0.7))
	yard.add_child(v)
	v.global_position = at
	v.rotation.y = yaw
	v.set_mode(Vehicle.PLAYER)
	v.driver_id = -2
	return v


## Anda `secs` segundos com as entradas dadas; devolve o primeiro motivo de queda ("" = não caiu).
func _go(v: Vehicle, secs: float, thr: float, brk := 0.0, steer := 0.0, sprint := false, jump_at := -1.0) -> String:
	var dt := 1.0 / 60.0
	var n := int(secs * 60.0)
	for i in n:
		v.ride_sprint = sprint
		if jump_at >= 0.0 and absf(i * dt - jump_at) < dt * 0.5:
			v.ride_jump = true
		v.drive(dt, thr, brk, steer, false)
		var f := String(v.ride.get("fall"))
		if f != "":
			return f
		await get_tree().physics_frame
	return ""


# ------------------------------------------------------------------ bicicleta

func _bike_tests() -> void:
	var b := _ride("bicicleta", Vector3(4800, 0, 4700))
	await _frames(2)
	var f := await _go(b, 40.0, 1.0)
	var cruise := b.speed * 3.6
	var br := b.ride as BikeRide
	print("bicicleta: passeio no plano %.1f km/h, marcha %s, %.0f rpm, %.0f W, fôlego %.2f" % [cruise, br.gear_label(), br.cadence, br.power, br.stamina])
	_ok(f == "", "bicicleta caiu no plano: " + f)
	_ok(cruise > 19.0 and cruise < 29.0, "passeio no plano fora de 19-29 km/h: %.1f" % cruise)
	_ok(br.cadence > 70.0 and br.cadence < 100.0, "cadência estranha: %.0f" % br.cadence)
	br.stamina = 1.0
	f = await _go(b, 20.0, 1.0, 0.0, 0.0, true)
	var sprint := b.speed * 3.6
	print("bicicleta: em pé %.1f km/h, fôlego %.2f depois de 20 s" % [sprint, br.stamina])
	_ok(sprint > cruise + 6.0, "em pé não andou mais que o passeio")
	_ok(br.stamina < 0.75, "pedalar forte não cansou")
	# freio
	var t0 := 0
	while b.speed > 0.3 and t0 < 600:
		b.drive(1.0 / 60.0, 0.0, 1.0, 0.0, false)
		t0 += 1
		await get_tree().physics_frame
	print("bicicleta: parou em %.1f s" % (t0 / 60.0))
	_ok(t0 < 4 * 60, "freio fraco demais")
	b.queue_free()
	# subida de ~8%
	var ang := atan(0.08)
	var ramp := _box(Vector3(10, 1, 300), Transform3D(Basis(Vector3.RIGHT, -ang), Vector3(4600, -0.5 + 150.0 * tan(ang) * 0.0, 5150)))
	ramp.global_position = Vector3(4600, 150.0 * tan(ang) - 0.5 / cos(ang) + 0.02, 5005.0 + 150.0)
	var up := _ride("bicicleta", Vector3(4600, 0.3, 5010))
	await _frames(3)
	up.speed = 3.0
	f = await _go(up, 25.0, 1.0)
	print("  (subida: inclinação lida %.3f rad, altura %.1f)" % [up.chassis.ground_pitch, up.global_position.y])
	var climb := up.speed * 3.6
	print("bicicleta: subida de 8%%: %.1f km/h" % climb)
	_ok(f == "", "caiu na subida: " + f)
	_ok(climb < cruise * 0.55 and climb > 4.0, "subida de 8%% não pesou como devia: %.1f km/h" % climb)
	up.queue_free()
	# areia fofa
	var s := _ride("bicicleta", Vector3(4700, 0, 4500))
	s.chassis.fixed_ground = {"tipo": "areia", "atrito": 0.55, "rolamento": 2.6, "afunda": 0.07}
	await _frames(2)
	await _go(s, 15.0, 1.0)
	print("bicicleta: areia fofa %.1f km/h" % (s.speed * 3.6))
	_ok(s.speed * 3.6 < 9.0, "bicicleta anda bem demais na areia fofa")
	s.queue_free()
	# meio-fio: com pulo sobe, de frente sem pulo a 20 km/h (roda grande) também passa
	_box(Vector3(40, 0.15, 8), Transform3D(Basis.IDENTITY, Vector3(4500, 0.075, 4420)))
	var c := _ride("bicicleta", Vector3(4500, 0, 4400))
	await _frames(2)
	c.speed = 5.0
	f = await _go(c, 4.0, 0.6, 0.0, 0.0, false, (4416.0 - 4400.0 - 1.0) / 5.0)
	print("bicicleta: meio-fio com pulo -> altura %.2f, queda '%s'" % [c.global_position.y, f])
	_ok(f == "" and c.global_position.y > 0.1, "não subiu o meio-fio pulando")
	c.queue_free()
	# muro de frente a ~25 km/h
	_box(Vector3(10, 2, 0.5), Transform3D(Basis.IDENTITY, Vector3(4300, 1, 4330)))
	var w := _ride("bicicleta", Vector3(4300, 0, 4300))
	await _frames(2)
	w.speed = 7.0
	f = await _go(w, 6.0, 1.0)
	print("bicicleta: muro a 25 km/h -> '%s'" % f)
	_ok(f == "bateu", "bater no muro não derrubou o ciclista")
	w.queue_free()


# ------------------------------------------------------------------ skate

func _skate_tests() -> void:
	var k := _ride("skate", Vector3(5200, 0, 4700))
	await _frames(2)
	var f := await _go(k, 20.0, 1.0)
	var push := k.speed * 3.6
	print("skate: remada no plano %.1f km/h" % push)
	_ok(f == "", "skate caiu remando no plano: " + f)
	_ok(push > 11.0 and push < 18.0, "remada fora de 11-18 km/h: %.1f" % push)
	# deslize sem remar: rodinha rola longe
	var v0 := k.speed
	await _go(k, 4.0, 0.0)
	print("skate: depois de 4 s sem remar %.1f -> %.1f m/s" % [v0, k.speed])
	_ok(k.speed > v0 * 0.6, "skate freia sozinho demais")
	k.queue_free()
	# areia trava
	var s := _ride("skate", Vector3(5300, 0, 4700))
	await _frames(2)
	s.speed = 4.0
	s.chassis.fixed_ground = {"tipo": "areia", "atrito": 0.55, "rolamento": 2.6, "afunda": 0.07}
	f = await _go(s, 1.0, 0.0)
	print("skate: entrou na areia a 14 km/h -> '%s'" % f)
	_ok(f == "travou", "areia não travou o skate")
	s.queue_free()
	# meio-fio: sem ollie derruba; com ollie sobe e conta a manobra
	_box(Vector3(40, 0.15, 8), Transform3D(Basis.IDENTITY, Vector3(5500, 0.075, 4420)))
	var a := _ride("skate", Vector3(5495, 0, 4410))
	await _frames(2)
	a.speed = 3.5
	f = await _go(a, 3.0, 0.0)
	print("skate: meio-fio sem ollie -> '%s'" % f)
	_ok(f == "bateu", "bater no meio-fio sem ollie não derrubou")
	a.queue_free()
	var o := _ride("skate", Vector3(5505, 0, 4410))
	await _frames(2)
	o.speed = 3.5
	var sk := o.ride as SkateRide
	var tricks: Array = []
	var dt := 1.0 / 60.0
	f = ""
	for i in 180:
		o.ride_jump = not sk.airborne() and o.global_position.z > 4416.0 - 1.1 and o.global_position.z < 4416.0
		o.drive(dt, 0.0, 0.0, 0.0, false)
		if sk.trick_done != "":
			tricks.append(sk.trick_done)
			sk.trick_done = ""
		if sk.fall != "":
			f = sk.fall
			break
		await get_tree().physics_frame
	print("skate: ollie no meio-fio -> altura %.2f, manobras %s, queda '%s'" % [o.global_position.y, tricks, f])
	_ok(f == "" and o.global_position.y > 0.1, "ollie não subiu o meio-fio")
	_ok(tricks.size() == 1 and String(tricks[0]).begins_with("Ollie"), "ollie não foi contado")
	o.queue_free()
	# rápido demais (descida longa): tremedeira derruba
	var d := _ride("skate", Vector3(5600, 0, 4000))
	await _frames(2)
	(d.ride as SkateRide)._rng.seed = 7
	var fell := ""
	for i in 600:
		d.speed = 12.5      # mantém a velocidade como numa ladeira longa
		d.drive(1.0 / 60.0, 0.0, 0.0, 0.0, false)
		if (d.ride as SkateRide).fall != "":
			fell = (d.ride as SkateRide).fall
			break
		await get_tree().physics_frame
	print("skate: 45 km/h por 10 s -> queda '%s'" % fell)
	_ok(fell == "tremedeira", "velocidade alta não deu tremedeira")
	d.queue_free()
	await _park_tests()


func _park_tests() -> void:
	SkatePark.reset()
	var model: Dictionary = {}
	for m: Dictionary in DB.rides.get("pistas", {}).get("modelos", []):
		if m["id"] == "grande":
			model = m
	var at := Vector3(4850, 0, 5250)
	SkatePark.build_park(yard, null, model, Transform3D(Basis.IDENTITY, at))
	await _frames(3)
	print("pista: %d linhas de grind" % SkatePark.lines.size())
	_ok(SkatePark.lines.size() >= 8, "pista sem linhas de grind")
	# corrimão reto em x=8.5 (ao longo de z), altura 0.34: vem de trás alinhado e dá ollie
	var r := _ride("skate", at + Vector3(8.5, 0, -7.5))
	await _frames(2)
	r.speed = 4.5
	var sk := r.ride as SkateRide
	var dt := 1.0 / 60.0
	var got: Array = []
	var grinded := false
	var f := ""
	for i in 300:
		# pula quando o pé do corrimão está a ~0,9 m
		r.ride_jump = i > 0 and (r.global_position.z - (at.z - 3.0)) > -1.5 and not sk.airborne() and not grinded and not sk.grinding
		r.drive(dt, 0.0, 0.0, 0.0, false)
		if _verbose and absf(r.global_position.z - at.z + 3.0) < 2.5:
			print("  z %.2f y %.3f vy %.2f grind %s" % [r.global_position.z - at.z, r.global_position.y, r._vy, sk.grinding])
		grinded = grinded or sk.grinding
		if sk.trick_done != "":
			got.append(sk.trick_done)
			sk.trick_done = ""
		if sk.fall != "":
			f = sk.fall
			break
		await get_tree().physics_frame
	print("pista: corrimão -> grind %s, manobras %s, queda '%s'" % [grinded, got, f])
	_ok(grinded, "não encaixou no corrimão")
	_ok(got.size() > 0 and String(got[0]).contains("50-50"), "grind no corrimão não foi contado")
	r.queue_free()
	# rampinha (x 5.5, z -2.6, virada 180: sobe indo para -z): voa ao sair
	var k := _ride("skate", at + Vector3(5.5, 0, 2.0), PI)
	await _frames(2)
	k.speed = 5.0
	sk = k.ride as SkateRide
	var top := 0.0
	got.clear()
	for i in 200:
		k.drive(dt, 0.0, 0.0, 0.0, false)
		if _verbose and k.global_position.z - at.z < -1.0:
			print("  rz %.2f y %.3f vy %.2f pitch %.2f spd %.2f fall %s trick %s air_t %.2f" % [k.global_position.z - at.z, k.global_position.y, k._vy, k.chassis.ground_pitch, k.speed, sk.fall, sk.trick, sk.air_t])
		top = maxf(top, k.global_position.y)
		if sk.trick_done != "":
			got.append(sk.trick_done)
			sk.trick_done = ""
		if sk.fall != "":
			break
		await get_tree().physics_frame
	print("pista: rampinha -> altura máx %.2f, manobras %s, queda '%s'" % [top, got, sk.fall])
	_ok(got.size() > 0 and String(got[0]).begins_with("Aéreo") and sk.fall == "", "não voou da rampinha e pousou na transição")
	k.queue_free()


# ------------------------------------------------------------------ surf

func _surf_tests() -> void:
	var world := Node3D.new()
	add_child(world)
	var res := CityBuilder.build(DB.cities[DB.cfg("cidade_inicial", "porto_aurora")], world)
	var oc := res.ocean
	_ok(oc != null, "sem oceano")
	if oc == null:
		return
	oc.set_condition("agitado")
	var bv := Vehicle.new()
	bv.setup(DB.vehicles["prancha_fun"], Color.WHITE)
	world.add_child(bv)
	var s := SurfRide.new()
	var dt := 1.0 / 30.0
	# remada no plano (fora da arrebentação, sem onda empurrando muito)
	oc.set_condition("calmo")
	s.start(bv, Vector3(0, 0, 175), PI)
	for i in 600:
		oc.step(dt)
		s.step(dt, Vector3(0, 0, -1), 0.0, 0.0, false, false, false)
	var flat := s.vel.length()
	print("surf: remada no mar calmo %.2f m/s, fôlego %.2f" % [flat, s.stamina])
	_ok(flat > 0.9 and flat < 2.2, "remada fora de 0,9-2,2 m/s: %.2f" % flat)
	# levantar sem onda
	s.start(bv, Vector3(0, 0, 175), 0.0)
	oc.step(dt)
	s.step(dt, Vector3.ZERO, 0.0, 0.0, true, false, false)
	_ok(s.state != SurfRide.STAND, "levantou sem onda")
	# surfista automático no mar agitado
	oc.set_condition("agitado")
	var best := _auto_surf(oc, bv, s, dt, 55.0, false)
	print("surf: melhor onda (de lado) %.1f s em pé, nota %.1f, %d drops, eventos %s" % [best["t"], best["score"], best["drops"], best["events"]])
	_ok(int(best["drops"]) >= 1, "não conseguiu dropar nenhuma onda em 3 min")
	_ok(float(best["t"]) >= 4.0, "nenhuma onda durou 4 s em pé")
	var straight := _auto_surf(oc, bv, s, dt, 0.0, true)
	print("surf: reto para baixo -> %d drops, %.1f s em pé, nota %.1f, eventos %s" % [straight["drops"], straight["t"], straight["score"], straight["events"]])
	_ok(int(straight["drops"]) == 0 or "vaca" in straight["events"] or "fechou" in straight["events"] or float(straight["score"]) < float(best["score"]), "descer reto valeu tanto quanto andar na parede")


## Rema para fora, espera a série, rema para a praia na frente da onda e levanta; em pé segue
## `angle` graus da direção da onda (0 = reto para a praia). 3 minutos de mar.
func _auto_surf(oc: Ocean, bv: Vehicle, s: SurfRide, dt: float, angle: float, stop_at_first: bool, record: Callable = Callable()) -> Dictionary:
	var x0 := -40.0     # Pico do Canto (water.json "picos")
	# acha a arrebentação: primeiro ponto (vindo do fundo) onde a onda quebra
	var zb := 200.0
	for zz in range(190, 60, -1):
		var w := oc.eval_wave(x0, float(zz))
		if float(w["zone"]) > 0.2 or oc.water_depth_at(x0, float(zz)) < 1.4:
			zb = float(zz)
			break
	var wait := Vector3(x0, 0, zb + 14.0)
	s.start(bv, wait, PI)
	var out := {"t": 0.0, "score": 0.0, "drops": 0, "events": []}
	var tries := 0
	var catching := false
	for i in int(180.0 / dt):
		oc.step(dt)
		var wd: Vector2 = oc.eval_wave(s.pos.x, s.pos.z)["dir"]
		var shore := Vector3(wd.x, 0, wd.y)
		var wish := Vector3.ZERO
		var jump := false
		var turn := 0.0
		var low := false
		if s.state == SurfRide.STAND:
			# mantém o ângulo pedido em relação à direção da onda
			var want := shore.rotated(Vector3.UP, deg_to_rad(angle))
			var h := Vector3(sin(s.heading), 0, cos(s.heading))
			turn = clampf(h.cross(want).y * 3.0, -1.0, 1.0)
		elif s.state != SurfRide.WIPEOUT:
			var outside := s.pos.z >= wait.z - 3.0
			if not outside and not catching:
				wish = -shore       # volta para o fundo, furando a espuma
				low = float(oc.eval_wave(s.pos.x, s.pos.z)["zone"]) > 0.4
			else:
				catching = catching or s.face_push > 0.15
				if catching:
					wish = shore
					var frac := lerpf(0.72, 0.42, smoothstep(0.5, 3.0, s.face_push))
					if s.face_push > 0.5 and s.vel.dot(shore) > s.wave_speed * frac * 1.02:
						jump = true
				if s.face_push < -0.1 and catching and s.vel.dot(shore) < 1.0:
					catching = false
		s.step(dt, wish, turn, 0.0, jump, catching, low)
		if record.is_valid():
			record.call(oc, s)
		if _verbose and stop_at_first and i % 90 == 0:
			print("  reto: t %.0f pos %.1f,%.1f state %d catching %s push %.2f" % [i * dt, s.pos.x, s.pos.z, s.state, catching, s.face_push])
		if _verbose and not stop_at_first and catching and i % 3 == 0 and s.state == SurfRide.PADDLE:
			print("  catch z %.1f along %.2f c %.2f push %.2f dep %.2f zone %.2f" % [s.pos.z, s.vel.dot(shore), s.wave_speed, s.face_push, oc.water_depth_at(s.pos.x, s.pos.z), float(oc.eval_wave(s.pos.x, s.pos.z)["zone"])])
		if s.event != "":
			if s.event == "dropou":
				out["drops"] = int(out["drops"]) + 1
			if not (s.event in out["events"]):
				(out["events"] as Array).append(s.event)
		if s.state == SurfRide.STAND:
			out["t"] = maxf(float(out["t"]), float(s.ride_info().get("t", 0.0)))
		if s.last_score >= 0.0:
			out["score"] = maxf(float(out["score"]), s.last_score)
			s.last_score = -1.0
			tries += 1
			catching = false
			if stop_at_first:
				break
		if s.done:
			s.start(bv, wait, PI)
			catching = false
	return out
