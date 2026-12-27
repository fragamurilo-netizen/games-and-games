extends Node

const Season := preload("res://scripts/reality/sim/season.gd")
const House := preload("res://scripts/reality/view/house.gd")
const Plan := preload("res://scripts/reality/sim/plan.gd")
var total := 0
var failed := 0
var t := 0.0
var pose_t := 0.0


func check(ok: bool, label: String) -> void:
	total += 1
	if not ok:
		failed += 1
		print("FALHA ", label)


func _ready() -> void:
	var s := Season.new()
	s.create({"modo": "espectador", "participantes": 18, "dias": 40}, 5051)
	var h := House.new()
	add_child(h)
	h.build(Plan.load_layout())
	var k := h.kinetics
	var state := {"forno": s.now + 32, "cafe": s.now + 5, "roupas": 4, "flores": s.now + 35, "fogo": s.now + 10,
		"despensa": 5, "mesa": 0, "tv": s.now + 5, "canal": 0}
	s.flags.casa_viva = state
	s.events = [{"tipo": "lider", "dia": 1, "quem": [3], "privado": false}, {"tipo": "lider", "dia": 2, "quem": [2], "privado": true}]
	var targets := {"r_torre_forno": "fornada", "r_bicicleta": "treinar", "r_esteira": "esteira", "r_saco": "treinar",
		"r_sinuca": "sinuca", "r_guarda_roupa": "arrumar_mala", "r_lavadora": "lavar_roupa", "r_rede": "descanso_rede"}
	var seen := {}
	for site: Dictionary in s.space.slots:
		var id: String = site.get("recipe", "")
		if seen.has(id) or not targets.has(id): continue
		var p: RefCounted = s.cast[seen.size()]
		p.slot = site.i
		p.trip = {}
		p.conv = -1
		p.act = {"id": targets[id]}
		seen[id] = site
	h.set_housekeeping(s)
	check(seen.size() == targets.size(), "todas as vagas")
	check(k.drives.size() == 7, "encaixe dos pivôs")
	check(h.screen.subjects == [3], "só o momento público chega à TV")
	check(k.coffee.visible and k.drip.visible, "cafeteira")
	check(k.heat.visible and k.pie.visible, "forno ligado")
	check(k.supply.size() == 8 and k.supply[4].visible and not k.supply[5].visible, "ingredientes")
	check(k.laundry.size() == 6 and k.laundry[3].visible and not k.laundry[4].visible, "varal")
	check(k.blooms.size() > 0 and k.blooms[0].visible, "floração")
	check(k.fire > 0, "fogueira")
	check(k.pool.player >= 0 and k.pool.balls.visible_instance_count == 11, "mesa de treino")
	var white := k.pool.points[0]
	var hit := false
	var contact := false
	for i in 211:
		pose_t = i / 60.0
		t = pose_t
		for seat: Dictionary in seen.values(): h.drive(seat.i, self, seat.pose)
		k.step(1.0 / 60.0)
		if i == 118: check(k.pool.points[0] == white, "branca parada antes da tacada")
		if i == 120: check(k.pool.points[0] != white, "contato aos dois segundos")
		if k.pool.speed[1].length() > 0.01: contact = true
		for d in k.pieces:
			if d.kind == "Saco" and absf(d.phase) > 0.01: hit = true
	check(contact, "transferência de impulso entre bolas")
	check(hit, "reação ao soco")
	for d in k.pieces:
		if d.active: check(not d.n.transform.is_equal_approx(d.rest), "movimento " + d.kind)
		elif d.kind != "Rede": check(d.n.transform == d.rest, "repouso " + d.kind)
	for p in k.pool.points:
		check(p.is_finite() and (p.x > 2.0 or (absf(p.x) <= 1.16 and absf(p.y) <= 0.57)), "bolas dentro das tabelas")
	s.now += 33
	state.cups = 2
	state.canal = 1
	state.tv = s.now + 10
	h.set_housekeeping(s)
	check(not k.heat.visible and k.pie.visible, "bolo pronto")
	check(h.screen.channel == 1 and h.screen.subjects.is_empty(), "canal memória")
	check(not k.drip.visible and is_equal_approx(k.coffee.scale.y, 0.5), "duas xícaras")
	check(k.fire == 0.0, "fogueira expirada")
	state.mesa = 6
	state.forno = 0
	h.set_housekeeping(s)
	check(not k.pie.visible and k.cake.visible_instance_count == 6, "bolo servido")
	h.set_housekeeping(null)
	k.step(1.0)
	check(h.screen.clip == -1 and k.cake.visible_instance_count == 0 and not k.coffee.visible, "retorno ao menu")
	for d in k.pieces:
		if d.kind in ["Forno", "Armario"]: check(d.n.transform.is_equal_approx(d.rest), "fechou " + d.kind)
	print("Objetos da casa: ", total, " verificações, ", failed, " falhas.")
	get_tree().quit(1 if failed else 0)
