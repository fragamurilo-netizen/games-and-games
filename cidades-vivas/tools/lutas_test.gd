extends Node
## godot --headless --path . -- --tool=lutas_test
## Usa duas malhas reais, uma parede e o mesmo laço das trocas de golpes.

const Fighter = preload("res://scripts/combat/fighter.gd")
class Yard extends Node:
	var npcs := {"bodies": {}}
	var daily: Node
	var camera := {"shake":0.0}
	var phone: Control
	var hud := self
	var crime := self
	var cops := []
	var complaints := 0
	func toast(_msg: String, _type: String) -> void:
		pass
	func commit(_type: String, _where: Vector3, _id: int = -1) -> void:
		complaints += 1

class Walk extends Nav:
	func path(a: Vector3, _aid: int, _af: int, b: Vector3, _bid: int, _bf: int) -> PackedVector3Array:
		return PackedVector3Array([a, b])

var checks := 0
var failed := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("Luta · ", message)


func _model() -> Player:
	var actor := Player.new()
	add_child(actor)
	actor.set_physics_process(false)
	actor.body = HumanBuilder.instantiate({"idade": 32, "sexo": "m", "altura": 1.76, "blusa": "camiseta", "calca": "calca_jeans"})
	actor.add_child(actor.body)
	actor.anim = HumanAnimator.new()
	actor.anim.setup(actor.body.get_node("esqueleto"), actor.body.get_meta("j"), 1)
	actor.anim.update(0.016)
	return actor


func _run() -> void:
	_skills()
	_feet()
	var a := _model()
	var b := _model()
	b.rotation.y = PI
	b.anim.update(0.02)
	var f := Fighter.new()
	for move: String in f.catalog.golpes:
		var hits := []
		for range_m: float in [0.6, 0.7, 0.8, 0.9, 1.0, 1.1, 1.2]:
			b.position.z = range_m
			f.cancel()
			f.active = 1
			f.move = move
			f.length = f.catalog.golpes[move].tempo
			f.elapsed = 0
			f.struck = false
			f._last_point = Vector3.INF
			for k in 30:
				f.tick(f.length / 30.0, "")
				f.pose(a.anim)
				a.anim.update(f.length / 30.0)
				var result := f.sweep(a, [b])
				if not result.is_empty():
					hits.append(range_m)
					_check(f.elapsed >= f.length * 0.33 and f.elapsed <= f.length * 0.59, "Acerto fora da janela")
					_check(f.sweep(a, [b]).is_empty(), "Acerto duplo")
		print(move, " · ", hits)
		_check(not hits.is_empty(), move + " ficou sem alcance")
	await _obstacle(a, b)
	b.free()
	await _integrated(a)
	print("Lutas · ", checks, " verificações · ", failed, " falhas")
	get_tree().quit(1 if failed else 0)



func _skills() -> void:
	var f := Fighter.new()
	var seen := {}
	var all := {}
	for i in f.catalog.estilos.size():
		var style: Dictionary = f.catalog.estilos[f.style]
		seen[f.style] = true
		_check(f.level() == 1, "Treino não deve misturar estilos")
		var first := 0.0
		for k in 4:
			f.stamina = 1.0
			_check(f.request(k == 3), "Faltou comando")
			if k == 0:
				first = f.length
			_check(f.move == (style.forte if k == 3 else style.serie[k]), "Sequência " + f.style)
			all[f.move] = true
			_check(not f.next_style(), "Não pode cancelar com troca de estilo")
			for j in 33:
				f.tick(f.length / 30.0, "")
		f.train(360)
		f.cancel()
		f.stamina = 1.0
		f.request(false)
		_check(f.length < first and f.level() > 1, "Treino não melhorou a recuperação")
		f.cancel()
		f.next_style()
	_check(seen.size() == 8 and all.size() == 16, "Estilos ou técnicas inacessíveis")
	var saved := JSON.parse_string(JSON.stringify(f.snapshot())) as Dictionary
	var restored := Fighter.new()
	restored.restore(saved)
	_check(restored.level() == f.level() and restored.practice.size() == 8 and restored.style == f.style, "Progresso salvo")
	restored.restore({"estilo":"inexistente"})
	_check(restored.level() == 1 and restored.style == "rua", "Partida antiga")
	f.stamina = 0.01
	_check(not f.request(true), "Técnica sem fôlego")
	f.tick(5.0, "")
	_check(f.stamina > 0.6, "Descanso")
	f.stamina = 1.0
	f.style = "boxe"
	f.request(false)
	var initial := f.length
	for k in 20:
		f.tick(0.04 * initial, "")
	f.request(false)
	f.tick(0.3 * initial, "")
	_check(f.move == "direto", "Próximo golpe aguardando a recuperação")
	var guard := Fighter.new()
	guard.displace("puxada", Vector3.BACK * 0.8, 75.0)
	_check(is_equal_approx(guard.take_step(0.25).z, -0.19), "Puxada reserva o espaço dos lutadores")
	guard.displace("empurrao", Vector3.BACK, 100.0)
	_check(guard.take_step(0.2).z > 0.35, "Empurrão desloca")
	guard.cancel()
	guard.tick(0.016, "alta")
	var parry := f.resolve(guard, "peito", true)
	_check(parry.dano == 0.0 and guard.counter > 0.0 and f.stagger > 0.0, "Aparo e contra-ataque")
	guard.tick(0.3, "alta")
	_check(guard.defend(f.catalog.golpes.jab, true) < 1.0, "Bloqueio frontal")
	_check(guard.defend(f.catalog.golpes.jab, false) == 1.0, "Defesa de costas")
	_check(guard.defend(f.catalog.golpes.chute_baixo, true) == 1.0, "Guarda errada")
	guard.tick(0.01, "baixa")
	_check(guard.defend(f.catalog.golpes.chute_baixo, true) == 0.0, "Guarda baixa")
	guard.stamina = 0.0
	_check(guard.defend(f.catalog.golpes.chute_baixo, true) == 1.0 and guard.stagger > 0.0, "Guarda esgotada")
	guard.cancel()
	f.cancel()
	f.style = "jiu_jitsu"
	f.weight = 60.0
	guard.weight = 110.0
	f.train(1215)
	f.request(true)
	_check(f.resolve(guard, "coxa", true).queda, "Queda com vantagem de técnica")


func _obstacle(a: Player, b: Player) -> void:
	var f := Fighter.new()
	f.style = "boxe"
	f.request(false)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 0.08)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0, 1.0, 0.37)
	add_child(wall)
	await get_tree().physics_frame
	b.position.z = 0.8
	var high := Vector3(0.0, 1.37, 0.87)
	_check(f.contact(a, b, high - Vector3.BACK, high).is_empty(), "Golpe atravessou a parede")
	wall.free()
	await get_tree().physics_frame
	_check(not f.contact(a, b, high - Vector3.BACK, high).is_empty(), "Golpe sem parede")
	b.position.z = -0.8
	_check(f.contact(a, b, high - Vector3.BACK * 2.0, high).is_empty(), "Alvo atrás do lutador")


func _press(pl: Player, command: String) -> void:
	var event := InputEventAction.new()
	event.action = command
	event.pressed = true
	pl._unhandled_input(event)


func _integrated(pl: Player) -> void:
	var game: Node = load("res://scripts/game_root.gd").new()
	game._inputs()
	game.free()
	var yard := Yard.new()
	add_child(yard)
	pl.add_to_group("jogador")
	pl.game = yard
	pl.fighter.cancel()
	pl.anim.action = ""
	pl.fighter.pose(pl.anim)
	pl.anim.update(0.1)
	var sim := SimWorld.new()
	sim.nav = Walk.new()
	sim.rng.seed = 32
	var p := sim._make_person("m", 34, "", null, null)
	p.job = "vigilante"
	p.pos = Vector3(0, 0, 0.74)
	p.yaw = PI
	var nb := NpcBody.new()
	add_child(nb)
	nb.setup(p, sim)
	nb.set_process(false)
	yard.npcs.bodies[p.id] = nb
	_check(nb.can_fight(pl), "Adulto disponível")
	nb.hidden_by_cut = true
	_check(not nb.can_fight(pl), "Morador oculto")
	nb.hidden_by_cut = false
	p.age = 12
	_check(not nb.can_fight(pl), "Criança")
	p.age = 34
	_press(pl, "modo_tiro")
	_check(pl.fighter.style == "boxe" and pl.fight_info().estilo == "Boxe", "Escolha no teclado e HUD")
	_press(pl, "atacar")
	_check(pl.fighter.move == "jab", "Ataque do primeiro comando")
	var t := 1.0 / 60.0
	for i in 120:
		pl._update_fight(t)
		pl.anim.update(t)
		if pl.fighter.move != "" and not pl.fighter.finished:
			pl._strike()
		nb._process(t)
		if i < 4:
			_check(p.health == 100.0, "Dano antes do contato")
		if i == 20:
			_check(p.health < 100.0 and p.goal.get("act") == "duelo", "Morador escolhe reagir")
			_check(nb._duelist.style == "krav_maga", "Estilo da profissão")
	_check(yard.complaints == 1, "Uma ocorrência por golpe")
	_check(pl.health < 100.0, "Revide do morador")
	pl.position.z = -5.0
	nb._process(t)
	_check(p.state == Person.IDLE, "Fim da briga ao sair do alcance")
	pl.position.z = 0.0
	pl.fighter.cancel()
	pl.fighter.stamina = 1.0
	_press(pl, "recarregar")
	_check(pl.fighter.move == "uppercut", "Técnica forte")
	pl.weapon = "pe_de_cabra"
	pl._update_fight(t)
	_check(pl.fighter.move.is_empty() and pl.fight_info().is_empty(), "Arma cancela a luta")
	pl.weapon = "punhos"
	pl.receive_blow(110.0, p.pos, true, "peito")
	_check(pl.health == 1.0 and pl._thrown_t > 0.0, "Nocaute deixa o jogador vivo")
	pl._thrown_t = 0.0
	pl.health = 100.0
	p.age = 16
	p.health = 3.0
	pl.fighter.request(false)
	nb.exchange(pl, "peito")
	_check(p.health == 1.0 and p.alive() and p.goal.get("act") == "nocaute", "Nocaute de adolescente")
	_check(not nb.can_fight(pl), "Fim da agressão no nocaute")
	await get_tree().physics_frame
	nb.free()
	sim.free()
	yard.free()


func _feet() -> void:
	var f := Fighter.new()
	var n := 0
	var max_gap := 0.0
	var drift := 0.0
	for height in [1.56, 1.78, 1.96]:
		var proportions := HumanBuilder.proportions({"idade": 30, "altura":height})
		var sk := HumanBuilder.make_skeleton(proportions)
		add_child(sk)
		var anim := HumanAnimator.new()
		anim.setup(sk, proportions, 63)
		for move: String in f.catalog.golpes:
			var limb: String = f.catalog.golpes[move].membro
			var last := {}
			anim.fight_move = move
			anim.fight_style = "capoeira" if move in ["armada", "bencao", "rasteira"] else "boxe"
			for frame in 61:
				anim.fight_phase = frame / 60.0
				anim.update(1.0 / 60.0)
				for side in [1, -1]:
					if (side == 1 and limb == "pe_e") or (side == -1 and limb in ["pe_d", "canela_d"]):
						continue
					var foot := sk.get_bone_global_pose(HumanBuilder.PE_E if side == 1 else HumanBuilder.PE_D)
					var sole := foot * Vector3(0.0, -anim._ankle, 0.1 * anim.H)
					max_gap = maxf(max_gap, absf(sole.y))
					if last.has(side):
						drift = maxf(drift, sole.distance_to(last[side]))
					last[side] = sole
					n += 1
		sk.free()
	print("Tatame · %d apoios, erro vertical %.3f mm, deslocamento máximo %.3f mm" % [n, max_gap * 1000.0, drift * 1000.0])
	_check(max_gap < 0.001, "Sola de apoio fora do tatame")
	_check(drift < 0.001, "Sola de apoio deslizou")
