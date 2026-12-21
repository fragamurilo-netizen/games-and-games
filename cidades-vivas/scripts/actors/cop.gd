class_name Cop
extends CharacterBody3D
## O policial se dirige ao último local confirmado. Precisa ver o jogador
## para prender ou reagir a uma ameaça armada.

const RUN := 3.9

var game: Node
var crime: CrimeSystem
var body: Node3D
var anim: HumanAnimator
var health := 100.0
var calm := false
var gone := false
var _path := PackedVector3Array()
var _pi := 0
var _repath := 0.0
var _fire := 0.0
var _grab := 0.0
var _dead_t := 0.0
var rng := RandomNumberGenerator.new()
var gun: Weapon                     # pistola de serviço (a balística é a mesma do jogador)
var held: HeldWeapon


func setup(g: Node, c: CrimeSystem, seed_v: int, responder: Person = null) -> void:
	game = g
	crime = c
	rng.seed = seed_v
	name = "policial_%d" % get_instance_id()
	collision_layer = 2
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	var lk := {"sexo": "m" if rng.randf() < 0.75 else "f", "idade": rng.randi_range(24, 50), "altura": rng.randf_range(1.66, 1.88),
		"peso": rng.randf_range(0.3, 0.6), "musculo": rng.randf_range(0.5, 0.8), "pele": DB.looks["pele"][rng.randi() % 11],
		"cabelo": "militar", "cabelo_cor": "#2b1d15", "blusa": "farda", "cor_blusa": "#3c4a5c", "calca": "calca_social",
		"cor_calca": "#2a3442", "cor_calcado": "#0f0f0f", "chapeu": "boina", "cinto": true}
	if lk["sexo"] == "f":
		lk["cabelo"] = "coque"
	body = HumanBuilder.instantiate(responder.current_looks() if responder else lk)
	add_child(body)
	anim = HumanAnimator.new()
	anim.setup(body.get_node("esqueleto"), body.get_meta("j"), seed_v)
	gun = Weapon.make("pst_tapajos_t9", rng)
	anim.hold = gun.hold()
	anim.recoil = gun.recoil()
	held = HeldWeapon.equip(body, gun.def)


func alive() -> bool:
	return health > 0.0


func can_see(at: Vector3) -> bool:
	if not is_inside_tree() or not alive() or calm:
		return false
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, at + Vector3.UP * 1.15, 1 | Door.LAYER_DOOR)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func hit(dmg: float, from: Vector3) -> void:
	if not alive():
		return
	health -= dmg
	if health <= 0.0:
		anim.set_pose("morto", 0.2)
		collision_layer = 0


func _physics_process(delta: float) -> void:
	if not alive():
		_dead_t += delta
		anim.update(delta)
		if _dead_t > 40.0:
			gone = true
		return
	var pl: Player = game.player
	var d := global_position.distance_to(pl.global_position)
	var visible_now := d < 32.0 and can_see(pl.global_position)
	var target := pl.global_position if visible_now else crime.last_pos
	var lvl := crime.wanted
	if calm or lvl == 0:
		anim.set_pose("em_pe", 0.3)
		anim.update(delta)
		return
	_repath -= delta
	if _repath <= 0.0:
		_repath = 1.2
		var central := crime._central()
		if central:
			_path = central.footpath(global_position, target)
		else:
			var info: Dictionary = game.city.index.building_at(target)
			var tb := -1
			var tf := 0
			if info["building"] != null:
				tb = (info["building"] as Building).bid
				tf = maxi(int(info["floor"]), 0)
			var mine: Dictionary = game.city.index.building_at(global_position)
			var mb := -1
			var mf := 0
			if mine["building"] != null:
				mb = (mine["building"] as Building).bid
				mf = maxi(int(mine["floor"]), 0)
			_path = game.nav.path(global_position, mb, mf, target, tb, tf)
		_pi = 0
	var threat := (pl.weapon != "punhos" and pl.aim) or lvl >= 3
	var shooting := visible_now and threat and ((lvl >= 2 and d < 20.0 and pl.mode == Player.FOOT) or (lvl >= 3 and d < 26.0))
	if shooting:
		var to := target - global_position
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), delta * 8.0)
		anim.set_pose("em_pe", 0.15)
		anim.aiming = true
		gun.tick(delta)
		var aim_at := target + Vector3(0, 1.2, 0)
		var from := held.muzzle() if held else global_position + Vector3(0, 1.38, 0)
		anim.aim_pitch = rad_to_deg(atan2(aim_at.y - from.y, Vector2(aim_at.x - from.x, aim_at.z - from.z).length()))
		if held:
			held.place(aim_at - from, true, global_transform.basis.z)
		_fire -= delta
		if gun.reload_len > 0.0 and not gun.reloading():
			gun.finish_reload(999)
			gun.reload_len = 0.0
		elif gun.mag <= 0 and not gun.reloading():
			anim.play_action("recarregar", 1.0, gun.start_reload(999))
		if _fire <= 0.0 and not gun.reloading():
			_fire = rng.randf_range(0.45, 1.1)
			if pl.mode == Player.DRIVE and is_instance_valid(pl.vehicle):
				game.fx.shot(from, aim_at)
				if rng.randf() < clampf(0.7 - d * 0.03, 0.1, 0.7):
					pl.vehicle.health -= 6.0
					pl.hurt(2.0, from)
			elif gun.pull(true, rng) == 1:
				gun.pull(false, rng)
				var spread := 2.0 + d * 0.12 + gun.bloom
				var r := Ballistics.fire(gun, self, {"age": 30}, from, (aim_at - from).normalized(), spread, rng, [get_rid()])
				game.fx.shot(from, r["fim"])
				if held:
					held.flash_now()
				anim.play_action("disparo")
			game.sim.scare(global_position, 30.0, "disparo", false)
			Bus.noise.emit(global_position, 30.0, "disparo", self)
	elif visible_now and d < 1.7 and pl.mode == Player.FOOT:
		anim.set_pose("em_pe_falando", 0.2)
		_grab += delta
		if _grab > 1.3:
			_grab = 0.0
			game.on_player_down("preso")
	else:
		_grab = 0.0
		anim.aiming = false
		if held:
			held.place(global_transform.basis.z, false, global_transform.basis.z)
		_follow(delta)
	anim.update(delta)


func _follow(delta: float) -> void:
	var rem := RUN * delta
	var moved := false
	while rem > 0.0 and _pi < _path.size():
		var t := _path[_pi]
		var dv := t - global_position
		var dist := dv.length()
		if Vector2(dv.x, dv.z).length() > 0.05:
			rotation.y = lerp_angle(rotation.y, atan2(dv.x, dv.z), clampf(delta * 10.0, 0.0, 1.0))
		if dist <= rem:
			global_position = t
			_pi += 1
			rem -= dist
		else:
			global_position += dv / dist * rem
			rem = 0.0
		moved = true
	anim.set_pose("correr" if moved else "em_pe", 0.2)
	anim.speed = RUN if moved else 0.0
