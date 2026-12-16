extends Node
## Fotos da bicicleta, do skate (grind no corrimão, voo na rampinha), da pista e do surf no pico.
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=preview_rides --out=/tmp/rides [--so=pista|surf]

var _out := "/tmp/rides"
var _only := ""
var world: Node3D
var rig: CameraRig

const RIDER := {"altura": 1.76, "sexo": "m", "idade": 27, "peso": 0.3, "musculo": 0.55, "pele": "#b07a52", "cabelo": "cacheado_curto", "cabelo_cor": "#1b1410", "blusa": "camiseta", "cor_blusa": "#1f3a5f", "calca": "bermuda", "cor_calca": "#2c3e50", "cor_calcado": "#ecf0f1"}
const RIDER_F := {"altura": 1.66, "sexo": "f", "idade": 31, "peso": 0.35, "musculo": 0.4, "pele": "#e2b48f", "cabelo": "rabo", "cabelo_cor": "#3b2414", "blusa": "regata", "cor_blusa": "#a93226", "calca": "short", "cor_calca": "#1c2833", "cor_calcado": "#17202a"}
const SURFER := {"altura": 1.78, "sexo": "m", "idade": 30, "peso": 0.25, "musculo": 0.6, "pele": "#94603f", "cabelo": "curto", "cabelo_cor": "#1b1410", "blusa": "nenhuma", "cor_blusa": "#ffffff", "calca": "bermuda", "cor_calca": "#117864", "cor_calcado": "#94603f", "chinelo": true}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--so="):
			_only = a.substr(5)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	world = Node3D.new()
	add_child(world)
	if _only in ["", "pista"]:
		await _park()
	if _only in ["", "surf"]:
		await _surf()
	get_tree().quit()


class Rider:
	var node: Node3D
	var anim: HumanAnimator
	var v: Vehicle


func _rider(desc: Dictionary, v: Vehicle, seed_v: int) -> Rider:
	var r := Rider.new()
	r.node = HumanBuilder.instantiate(desc)
	world.add_child(r.node)
	r.anim = HumanAnimator.new()
	r.anim.setup(r.node.get_node("esqueleto"), r.node.get_meta("j"), seed_v)
	r.v = v
	return r


func _sit(r: Rider) -> void:
	## Mesmo encaixe do jogador (`player._ride_body`).
	var v := r.v
	var st: Dictionary = v.parts.seats[0]
	r.node.global_transform = v.parts.root.global_transform * Transform3D(Basis(Vector3.UP, float(st.get("yaw", 0.0))), st["p"])
	if float(st.get("h", 0.0)) > 0.0:
		r.anim.seat_h = float(st["h"])
	r.anim.crank = float(v.ride.get("crank")) if v.ride is BikeRide else 0.0
	r.anim.ride_lean = rad_to_deg(float(v.ride.get("lean")))
	r.anim.push_phase = float(v.ride.get("push_phase")) if v.ride is SkateRide else 0.0
	r.anim.ride_crouch = 0.3 + 0.4 * clampf(absf(v.speed) / 8.0, 0.0, 1.0)
	r.anim.set_pose(v.ride.rider_pose(), 0.12)
	r.anim.update(1.0 / 60.0)


func _ride(kind: String, at: Vector3, yaw: float, color: Color) -> Vehicle:
	var v := Vehicle.new()
	v.setup(DB.vehicles[kind], color)
	world.add_child(v)
	v.global_position = at
	v.rotation.y = yaw
	v.set_mode(Vehicle.PLAYER)
	v.driver_id = -2
	return v


func _park() -> void:
	var sky := SkyRig.new()
	sky.fixed_hour = 16.5
	world.add_child(sky)
	var floor_b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400)
	cs.shape = bs
	floor_b.add_child(cs)
	world.add_child(floor_b)
	floor_b.position = Vector3(0, -0.5, 0)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	ground.mesh = pm
	ground.material_override = Mats.surface("calcada")
	world.add_child(ground)
	SkatePark.reset()
	var model: Dictionary = {}
	for m: Dictionary in DB.rides.get("pistas", {}).get("modelos", []):
		if m["id"] == "grande":
			model = m
	SkatePark.build_park(world, null, model, Transform3D.IDENTITY)
	rig = CameraRig.new()
	world.add_child(rig)
	for i in 4:
		await get_tree().physics_frame
	var dt := 1.0 / 60.0
	# 1) pista inteira
	rig.focus = Vector3(0, 0.5, 0)
	rig.zoom = 20.0
	rig.yaw_deg = 35.0
	rig._apply(true)
	await _shot("pista_inteira")
	# 2) grind no corrimão (x 8.5, ao longo de z): mesma entrada do ride_test
	var sk := _ride("skate", Vector3(8.5, 0, -7.5), 0.0, Color(0.15, 0.15, 0.17))
	var rs := _rider(RIDER, sk, 11)
	await get_tree().physics_frame
	sk.speed = 4.5
	var s := sk.ride as SkateRide
	var g_t := 0.0
	for i in 300:
		sk.ride_jump = i > 0 and (sk.global_position.z + 3.0) > -1.5 and not s.airborne() and not s.grinding and g_t == 0.0
		sk.drive(dt, 0.0, 0.0, 0.0, false)
		_sit(rs)
		if s.grinding:
			g_t += dt
		await get_tree().physics_frame
		if g_t > 0.45:
			break
	print("grind: %s (%.2f s)" % [s.grinding, g_t])
	rig.focus = sk.global_position + Vector3(0, 0.8, 0)
	rig.zoom = 4.5
	rig.yaw_deg = 70.0
	rig._apply(true)
	await _shot("skate_grind_corrimao")
	# 3) voo saindo da rampinha (x 5.5, z -2.6)
	sk.queue_free()
	rs.node.queue_free()
	sk = _ride("skate", Vector3(5.5, 0, 2.0), PI, Color(0.15, 0.15, 0.17))
	rs = _rider(RIDER, sk, 11)
	await get_tree().physics_frame
	await get_tree().physics_frame
	sk.speed = 5.0
	s = sk.ride as SkateRide
	var best_y := 0.0
	for i in 200:
		sk.drive(dt, 0.0, 0.0, 0.0, false)
		_sit(rs)
		await get_tree().physics_frame
		if s.airborne() and sk._vy < 0.5 and sk.global_position.y > 0.4:
			best_y = sk.global_position.y
			break
	print("rampinha: altura %.2f" % best_y)
	rig.focus = sk.global_position + Vector3(0, 0.6, 0)
	rig.zoom = 5.0
	rig.yaw_deg = 100.0
	rig._apply(true)
	await _shot("skate_na_rampinha")
	sk.queue_free()
	rs.node.queue_free()
	# 4) bicicletas: urbana e speed pedalando lado a lado; skate e pranchas paradas
	var b1 := _ride("bicicleta_urbana", Vector3(-20, 0, 18), PI * 0.5, Color(0.55, 0.12, 0.1))
	var b2 := _ride("bicicleta_speed", Vector3(-20, 0, 20.2), PI * 0.5, Color(0.1, 0.1, 0.12))
	var r1 := _rider(RIDER_F, b1, 23)
	var r2 := _rider(RIDER, b2, 29)
	await get_tree().physics_frame
	for i in 90:
		b1.drive(dt, 0.8, 0.0, 0.0, false)
		b2.ride_sprint = i > 30
		b2.drive(dt, 1.0, 0.0, 0.0, false)
		_sit(r1)
		_sit(r2)
		await get_tree().physics_frame
	var x0 := b1.global_position.x - 2.0
	for k in ["skate", "skate_longboard", "prancha", "prancha_fun", "pranchao"]:
		var pv := Vehicle.new()
		pv.setup(DB.vehicles[k], Color(0.9, 0.9, 0.88) if k.begins_with("prancha") else Color(0.2, 0.25, 0.3))
		world.add_child(pv)
		pv.position = Vector3(x0, 0.02, b2.global_position.z + 2.0)
		pv.rotation.y = 0.0
		x0 += 0.6 if k.begins_with("skate") else 0.9
	rig.focus = (b1.global_position + b2.global_position) * 0.5 + Vector3(0, 0.8, 1.5)
	rig.zoom = 6.5
	rig.yaw_deg = 25.0
	rig._apply(true)
	await _shot("bicicletas_e_pranchas")
	rig.yaw_deg = 160.0
	rig._apply(true)
	await _shot("bicicletas_lado")
	world.queue_free()
	world = Node3D.new()
	add_child(world)
	await get_tree().process_frame


func _surf() -> void:
	var sky := SkyRig.new()
	sky.fixed_hour = 15.0
	world.add_child(sky)
	var res := CityBuilder.build(DB.cities[DB.cfg("cidade_inicial", "porto_aurora")], world)
	var oc := res.ocean
	if oc == null:
		printerr("sem oceano")
		return
	oc.set_condition("agitado")
	var bv := Vehicle.new()
	bv.setup(DB.vehicles["prancha_fun"], Color(0.95, 0.95, 0.92))
	world.add_child(bv)
	var surfer := _rider(SURFER, bv, 41)
	var s := SurfRide.new()
	var dt := 1.0 / 30.0
	var x0 := -40.0
	var zb := 200.0
	for zz in range(190, 60, -1):
		var w := oc.eval_wave(x0, float(zz))
		if float(w["zone"]) > 0.2 or oc.water_depth_at(x0, float(zz)) < 1.4:
			zb = float(zz)
			break
	var wait := Vector3(x0, 0, zb + 14.0)
	s.start(bv, wait, PI)
	rig = CameraRig.new()
	world.add_child(rig)
	var catching := false
	var shot_paddle := false
	var stood := 0.0
	for i in int(240.0 / dt):
		oc.step(dt)
		var wd: Vector2 = oc.eval_wave(s.pos.x, s.pos.z)["dir"]
		var shore := Vector3(wd.x, 0, wd.y)
		var wish := Vector3.ZERO
		var jump := false
		var turn := 0.0
		var low := false
		if s.state == SurfRide.STAND:
			var want := shore.rotated(Vector3.UP, deg_to_rad(55.0))
			var h := Vector3(sin(s.heading), 0, cos(s.heading))
			turn = clampf(h.cross(want).y * 3.0, -1.0, 1.0)
		elif s.state != SurfRide.WIPEOUT:
			var outside := s.pos.z >= wait.z - 3.0
			if not outside and not catching:
				wish = -shore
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
		var xf := s.rider_xform()
		surfer.node.global_transform = xf
		surfer.anim.ride_lean = rad_to_deg(s.lean)
		surfer.anim.ride_crouch = s.crouch
		surfer.anim.push_phase = s.push_phase
		surfer.anim.set_pose(s.rider_pose(), 0.2)
		surfer.anim.update(dt)
		if catching and not shot_paddle and s.state == SurfRide.PADDLE and s.face_push > 0.4:
			shot_paddle = true
			_frame_on(s.pos, 8.0, s.heading)
			await _shot("surf_remando_na_onda")
		if s.state == SurfRide.STAND:
			stood += dt
			if stood > 2.0:
				print("surf: em pé %.1f s, %s" % [stood, s.ride_info()])
				_frame_on(s.pos, 9.0, s.heading)
				await _shot("surf_na_parede")
				_frame_on(s.pos, 16.0, s.heading + 1.2)
				await _shot("surf_pico_aberto")
				return
		else:
			stood = 0.0
		if s.done:
			s.start(bv, wait, PI)
			catching = false
		if i % 4 == 0:
			await get_tree().process_frame
	printerr("surf: não ficou em pé a tempo")


func _frame_on(p: Vector3, zoom: float, heading: float) -> void:
	rig.focus = p + Vector3(0, 0.8, 0)
	rig.zoom = zoom
	rig.yaw_deg = rad_to_deg(heading) + 120.0
	rig._apply(true)


func _shot(name: String) -> void:
	for i in 4:
		await get_tree().process_frame
	var path := "%s/%s.png" % [_out, name]
	get_viewport().get_texture().get_image().save_png(path)
	print("foto: ", path)
