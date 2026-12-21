extends RefCounted
## A intervenção existe só enquanto o socorrista está junto ao alvo.
## O turno guarda o contador, sem referências à cena ou ao tráfego.

const Bones := preload("res://scripts/actors/body/bones.gd")
const OBSTACLES := 1 | Door.LAYER_DOOR | Vehicle.LAYER_VEHICLE | Vehicle.LAYER_TRAFFIC | PhysProp.LAYER_PROP

class Action:
	extends Node3D
	var target: Node3D
	var step: Callable
	var elapsed := 0.0
	var spray: CPUParticles3D

	func _physics_process(delta: float) -> void:
		step.call(delta)


var _action: Action
var _cfg: Dictionary = DB._read("life/plantao.json", {})


func active() -> bool:
	return is_instance_valid(_action)


func pose() -> String:
	return "trabalhar" if _action.spray else "agachado"


func _eligible(game: Node, shift: Dictionary) -> bool:
	if int(shift.get("etapa", -1)) < 0 or shift.id not in ["medico", "bombeiro"] or Clock.minutes > float(shift.limite):
		return false
	var player: Player = game.player
	return player.health > 0.0 and player._hands_free() and not player.aim and player.fighter.move == ""


func _reachable(game: Node, node: Node3D, radius: float) -> bool:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_visible_in_tree():
		return false
	var pos: Vector3 = game.player.global_position
	var at := node.global_position
	if pos.distance_squared_to(at) > radius * radius or absf(pos.y - at.y) > 1.2:
		return false
	if node is NpcBody:
		var body := node as NpcBody
		var p := body.person
		if body.hidden_by_cut or not p or not p.is_adult() or p.state in [Person.DEAD, Person.RIDE, Person.AWAY] or p.health <= 0.0:
			return false
		if pos.distance_squared_to(p.pos) > radius * radius or p.pos.distance_squared_to(at) > 0.75:
			return false
		var bleeding := body.has_meta("dano") and Wounds.of(body).bleed > 0.0
		var stable: bool = Clock.minutes <= float(p.get_meta("socorro_ate", -1.0)) and p.health >= float(p.get_meta("socorrido", 100.0))
		if not bleeding and (p.health >= 50.0 or stable):
			return false
	elif node is FireArea:
		if node.life <= 0.0 or (game.npcs.index and not game.npcs.can_see(at)):
			return false
	else:
		return false
	var ray := PhysicsRayQueryParameters3D.create(pos + Vector3.UP, at + Vector3.UP * 0.32, OBSTACLES)
	return game.world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _find(game: Node, shift: Dictionary) -> Node3D:
	if not _eligible(game, shift):
		return null
	var radius := float(_cfg[shift.id].alcance)
	var fire: bool = shift.id == "bombeiro"
	var targets: Array = game.get_tree().get_nodes_in_group("focos_incendio") if fire else game.npcs.bodies.values()
	var best: Node3D
	var score := INF
	for target: Node3D in targets:
		if not _reachable(game, target, radius):
			continue
		# Em uma ocorrência com várias vítimas, prioriza a mais grave ao alcance.
		var weight := target.global_position.distance_squared_to(game.player.global_position)
		if not fire:
			weight += (target as NpcBody).person.health * 5.0
		if weight < score:
			best = target
			score = weight
	return best


func prompt(game: Node, shift: Dictionary) -> String:
	if active() and _eligible(game, shift):
		return "%s  %d%%    E  Cancelar" % [_cfg[shift.id].progresso, floori(100.0 * _action.elapsed / float(_cfg[shift.id].duracao))]
	var target := _find(game, shift)
	if not target:
		return ""
	var suffix := " · " + (target as NpcBody).person.display_name() if target is NpcBody else ""
	return "E  " + String(_cfg[shift.id].acao) + suffix


func interact(game: Node, shift: Dictionary) -> bool:
	if game.get_tree().paused:
		return false
	if active():
		_stop(game, "fim")
		return true
	var target := _find(game, shift)
	if not target:
		return false
	_action = Action.new()
	_action.target = target
	_action.step = _tick.bind(game, shift)
	game.world.add_child(_action)
	if target is FireArea:
		_extinguisher()
		_aim(game.player, target)
	return true


func _tick(delta: float, game: Node, shift: Dictionary) -> void:
	if not active():
		return
	if not is_same(game.careers.shift, shift) or not _eligible(game, shift) or not _reachable(game, _action.target, _cfg[shift.id].alcance):
		_stop(game, "fim")
		return
	var player: Player = game.player
	var toward := _action.target.global_position - player.global_position
	player.rotation.y = lerp_angle(player.rotation.y, atan2(toward.x, toward.z), minf(1.0, delta * 14.0))
	_action.elapsed += delta
	var central: Responders = game.crime._central()
	var note := ""
	if _action.target is FireArea:
		var fire := _action.target as FireArea
		_aim(player, fire)
		if not fire.suppress(delta):
			return
		if central:
			central.stats.apagados += 1
			for j: Responders.Job in central.jobs:
				if j.kind == "bombeiros" and j.state <= Responders.OUT and j.pos.distance_to(fire.global_position) <= 23.0:
					j.extinguished += 1
					central._update(j, _cfg.fogo, true)
					break
		note = "fogo"
	else:
		if _action.elapsed < float(_cfg.medico.duracao):
			return
		note = _treat(_action.target as NpcBody, central)
	shift.socorros = int(shift.get("socorros", 0)) + 1
	_stop(game, note)


func _stop(game: Node, note: String) -> void:
	_action.set_physics_process(false)
	_action.hide()
	_action.queue_free()
	_action = null
	game.hud.toast(_cfg[note], "info")


func _treat(body: NpcBody, central: Responders) -> String:
	var p := body.person
	if body.has_meta("dano"):
		var wounds := Wounds.of(body)
		wounds.bleed = 0.0
		wounds.shock *= 0.25
	p.remember(Clock.minutes, _cfg.memoria)
	if body.sim is RegionSim:
		(body.sim as RegionSim).touched[p.id] = true
	var critical: bool = p.health < 35.0 or p.goal.get("act") in ["ferido_grave", "nocaute"]
	if critical:
		# Somente o SAMU decide a internação e leva a vítima.
		p.health = maxf(20.0, p.health)
		p.set_meta("socorrido", p.health)
		p.set_meta("socorro_ate", Clock.minutes + 180.0)
		var job := central.call_for("socorro", p.pos) if central else null
		if not job:
			return "lotado"
		job.treated.erase(p.id)
		if p not in job.victims:
			job.victims.append(p)
		return "grave"
	p.health = maxf(70.0, p.health)
	if central:
		central.stats.atendidos += 1
		for j: Responders.Job in central.jobs:
			if j.kind == "socorro" and j.state <= Responders.OUT and p in j.victims:
				j.treated[p.id] = true
				if p.state == Person.ACT:
					p.act_until = Clock.minutes
	return "leve"


func _extinguisher() -> void:
	# O cilindro de serviço não entra no inventário de armas.
	var tank := MeshInstance3D.new()
	tank.mesh = WeaponMesh.build(DB.weapons.extintor)
	tank.position.y = -0.32
	_action.add_child(tank)
	var jet := CPUParticles3D.new()
	var puff := SphereMesh.new()
	puff.radius = 0.09
	puff.height = 0.18
	puff.rings = 3
	puff.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.95, 1.0, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.material = mat
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.mesh = puff
	jet.amount = 65
	jet.spread = 6.0
	jet.gravity = Vector3.DOWN
	jet.lifetime = 0.4
	jet.scale_amount_min = 0.6
	jet.scale_amount_max = 1.5
	_action.add_child(jet)
	_action.spray = jet


func _aim(player: Player, fire: FireArea) -> void:
	var sk := player.anim.sk
	var hand := sk.global_transform * sk.get_bone_global_pose(Bones.MAO_D)
	_action.global_position = hand.origin
	_action.rotation.y = player.rotation.y
	var axis := fire.global_position + Vector3.UP * 0.3 - hand.origin
	var jet := _action.spray
	jet.global_basis = Basis.IDENTITY
	jet.direction = axis.normalized()
	jet.initial_velocity_min = axis.length() / jet.lifetime
	jet.initial_velocity_max = jet.initial_velocity_min * 1.1
