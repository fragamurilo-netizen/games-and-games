extends Node


const Season := preload("res://scripts/reality/sim/season.gd")
const House := preload("res://scripts/reality/view/house.gd")
const Plan := preload("res://scripts/reality/sim/plan.gd")
var total := 0
var falhas := 0


func verificar(ok: bool, rotulo: String) -> void:
	total += 1
	if not ok:
		falhas += 1
		print("FALHA: ", rotulo)


func _ready() -> void:
	var s := Season.new()
	s.create({"modo": "espectador", "participantes": 18, "dias": 40}, 5051)
	var h := House.new()
	add_child(h)
	h.build(Plan.load_layout())
	var vida := h.housekeeping
	var p: RefCounted = s.cast[0]
	s.sujeira = 1.0
	s.comida_pronta = 1.0
	p.recent[vida._idx.dormir] = s.now
	p.recent[vida._idx.treinar] = s.now
	h.set_housekeeping(s)
	verificar(vida.dishes.visible_instance_count == 14, "louça")
	verificar(vida.meals.visible_instance_count == 14, "travessas")
	verificar(vida.linen.visible_instance_count == 1, "coberta desfeita")
	verificar(vida.laundry.visible_instance_count == 1, "roupa de treino")
	s.space.occ[p.bed] = 0
	h.set_housekeeping(s)
	verificar(vida.linen.visible_instance_count + vida.laundry.visible_instance_count == 0, "cama ocupada")
	s.space.occ[p.bed] = -1
	s.now += 1.0
	p.recent[vida._idx.limpar] = s.now
	p.recent[vida._idx.lavar_roupa] = s.now
	s.comida_pronta = 0.0
	s.sujeira = 0.0
	h.set_housekeeping(s)
	verificar(vida.linen.visible_instance_count + vida.laundry.visible_instance_count == 0, "arrumação")
	verificar(vida.dishes.visible_instance_count + vida.meals.visible_instance_count == 0, "cozinha limpa")
	s.sujeira = 1.0
	h.set_housekeeping(s)
	h.set_housekeeping(null)
	verificar(vida.dishes.visible_instance_count == 0, "fim da temporada")
	verificar(vida.covers.visible_instance_count == 16, "mesa para dezesseis")
	var who := 0
	var ids := {"cozinhar": "refeicao", "geladeira": "beliscar", "comer": "comer", "louca": "lavar_louca"}
	for slot: Dictionary in s.space.slots:
		if not ids.has(slot.tag): continue
		var actor: RefCounted = s.cast[who]
		actor.trip.clear()
		actor.conv = -1
		actor.slot = slot.i
		actor.act = {"id": ids[slot.tag]}
		ids.erase(slot.tag)
		who += 1
	vida.update(s)
	vida.step(0.5)
	verificar(vida.covers.visible_instance_count == 15, "um lugar em uso, sem prato duplicado")
	verificar(vida.taps.visible_instance_count == 1, "torneira em uso")
	verificar(vida.heat.visible_instance_count == 1, "indução ligada")
	verificar(vida._fridges.size() > 0 and vida._fridges[0].angle > 0.0 and vida._fridges[0].angle < 1.0, "abertura contínua")
	h.set_housekeeping(null)
	vida.step(1.0)
	verificar(vida.taps.visible_instance_count == 0 and vida.heat.visible_instance_count == 0, "água e fogão desligados")
	verificar(vida._fridges[0].angle == 0.0, "porta fechada")
	var ring: MeshInstance3D = h.pool_gear.rings[0].node
	var pos := ring.position
	for i in 16: h.splash(pos)
	verificar(h._impacts.size() == 12, "limite de ondas")
	var swimmers: Array = []
	for i in 14: swimmers.append(Vector4(pos.x - 0.32, pos.z, 1.0, 0.0))
	for i in 10: h.set_swimmers(swimmers, 0.05)
	verificar(h._swim == 8, "limite de nadadores")
	verificar(h.pool_gear._spray.visible_instance_count > 0, "gotas no ar")
	verificar(ring.position.x - pos.x > 0.2, "deslocamento da boia")
	for i in 32: h.set_swimmers([], 0.05)
	verificar(h._impacts.is_empty() and h._swim == 0, "desaparecimento das ondas")
	verificar(h.pool_gear._spray.visible_instance_count == 0, "gotas de volta na água")
	var show: Node3D = h.party
	for i in show.ESTILOS.size():
		h.set_party({"estilo": show.ESTILOS[i], "ato": i % 3, "bpm": 90 + i}, true)
		show._process(1.5)
		verificar(show._painel.get_shader_parameter("estilo") == i, "cenografia " + show.ESTILOS[i])
		verificar(show.floor_mat.get_shader_parameter("batida") == show._painel.get_shader_parameter("batida"), "compasso")
		verificar(show._painel.get_shader_parameter("ato") == float(i % 3), "ato")
	verificar(h._water.get_shader_parameter("festa") == 1.0, "reflexos na água")
	h.set_party({}, false)
	show._process(1.5)
	verificar(not show._luminarias.visible and show._painel.get_shader_parameter("ligada") == 0.0, "desligar a pista")
	print("Casa viva: ", total, " verificações, ", falhas, " falhas.")
	get_tree().quit(1 if falhas else 0)
