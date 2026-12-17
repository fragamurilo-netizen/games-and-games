class_name DomesticLife
extends Node
## Vida doméstica e diária de caixa: usa as próprias interações do mundo, o mesmo
## relógio, os móveis e as vagas da simulação. Grava um bloco versionado separado.

const SAVE_PATH := "user://save/partida.json"
const SCHEMA := 1
const PLAYER_SLOT := -2

var game: Node
var needs := {}
var cfg := {}
var owned := {}
var job_paid := {}
var job := {}
var pet := {}
var dog: AdoptedDog
var active := ""
var _last := -1.0
var _finish_at := -1.0
var _save_at := 0.0
var _status: Label
var _sign: Label3D
var _work_sign: Label3D
var _property: Building
var _base: Dictionary
var _autosave := false


func setup(g: Node, opt: Dictionary, auto_save: bool) -> void:
	game = g
	cfg = game.sim.domestic_spec
	needs = NeedRules.initial()
	_base = game.sim.player_home.duplicate()
	_autosave = auto_save
	if opt.get("continuar", false):
		load_progress()
	var sale: Dictionary = game.sim.sale_home
	_property = game.city.index.building(int(sale.get("bid", -1)))
	if _property != null:
		for d: Door in _property.doors:
			if d.lockable:
				d.set_locked(true)
		_sign = Label3D.new()
		_sign.text = "À VENDA · R$ %d" % int(cfg.imovel.preco)
		_sign.font_size = 38
		_sign.pixel_size = 0.007
		_sign.outline_size = 10
		_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_sign.position = Vector3(0, 2.3, 0)
		game.world.add_child(_sign)
		_sign.global_position += _property.entrance_world
		_sign.hide()
		if owns(_property):
			_spawn_pet()
			game.player.global_position = _property.entrance_world + Vector3(0, 0.2, 0)
	for b: Building in game.city.buildings:
		if b.lot.get("predio", "") == cfg.get("diaria", {}).get("predio", "#"):
			_work_sign = Label3D.new()
			_work_sign.text = "DIÁRIA NO CAIXA · 8h–12h"
			_work_sign.font_size = 31
			_work_sign.outline_size = 7
			_work_sign.pixel_size = 0.006
			_work_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			game.world.add_child(_work_sign)
			_work_sign.global_position = b.entrance_world + Vector3(0, 2.15, 0)
			_work_sign.hide()
			break
	_status = Label.new()
	_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_status.offset_left = -340
	_status.offset_right = 340
	_status.offset_top = 15
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 16)
	_status.add_theme_color_override("font_outline_color", Color("#151211"))
	_status.add_theme_constant_override("outline_size", 6)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.hud.root.add_child(_status)
	_last = Clock.minutes
	game.sim._last_min = _last
	_save_at = _last + 60.0
	if _autosave and not opt.get("continuar", false):
		save_progress()


func owns(b: Building, unit := "") -> bool:
	if game == null or b == null:
		return false
	var home: Dictionary = game.sim.sale_home
	return owned.has(String(cfg.get("imovel", {}).get("id", ""))) and b.bid == int(home.get("bid", -1)) and unit in ["", "comum", home.get("unit", "")]


func is_home(bid: int, unit: String) -> bool:
	return (bid == int(_base.get("bid", -1)) and unit == _base.get("unit", "")) or owns(game.city.index.building(bid), unit)


func pet_prompt(p: Vector3) -> Array:
	if not owns(_property):
		return []
	if pet.is_empty():
		if _property.entrance_world.distance_to(p) <= 2.2:
			return ["E  Receber cão do abrigo · R$ %d" % int(cfg.adocao.taxa), _adopt]
		return []
	if is_instance_valid(dog) and dog.global_position.distance_to(p) < 1.65:
		var hungry := float(pet.fome) < 0.62
		if hungry:
			return ["E  Dar ração a %s (R$ %d)" % [cfg.adocao.nome, int(cfg.adocao.racao)], _feed_pet]
		return ["E  Fazer carinho em %s" % cfg.adocao.nome, _pet_dog]
	return []


func _adopt() -> void:
	if not pet.is_empty() or not owns(_property) or _property.entrance_world.distance_to(game.player.global_position) > 2.2:
		return
	var fee := int(cfg.adocao.taxa)
	if Game.money < fee:
		game.hud.toast("Adote quando tiver os R$ %d da taxa de vacinação." % fee, "info")
		return
	Game.add_money(-fee)
	pet = {"id": cfg.adocao.id, "fome":0.55, "vinculo":0.15, "adotado":Clock.minutes, "refeicoes":0}
	_spawn_pet()
	game.hud.toast("%s foi adotado. Alimente-o e faça companhia perto de casa." % cfg.adocao.nome, "info")
	_record()


func _spawn_pet() -> void:
	if pet.is_empty() or is_instance_valid(dog) or _property == null:
		return
	dog = AdoptedDog.new()
	game.world.add_child(dog)
	dog.setup(_property, int(cfg.adocao.variante), game.player)


func _feed_pet() -> void:
	if pet.is_empty() or not is_instance_valid(dog) or dog.global_position.distance_to(game.player.global_position) >= 1.65 or float(pet.fome) >= 0.62:
		return
	var price := int(cfg.adocao.racao)
	if Game.money < price:
		game.hud.toast("Sem R$ %d para a ração de %s." % [price, cfg.adocao.nome], "info")
		return
	Game.add_money(-price)
	pet["fome"] = 1.0
	pet["refeicoes"] = int(pet["refeicoes"]) + 1
	pet["vinculo"] = minf(1.0, float(pet["vinculo"]) + 0.06)
	dog.react()
	_record()


func _pet_dog() -> void:
	if not is_instance_valid(dog) or dog.global_position.distance_to(game.player.global_position) >= 1.65:
		return
	if Clock.minutes >= float(pet.get("carinho", -INF)) + 30.0:
		pet["vinculo"] = minf(1.0, float(pet["vinculo"]) + 0.04)
		pet["carinho"] = Clock.minutes
		needs["social"] = minf(1.0, float(needs.social) + 0.03)
		_record()
	dog.react()


func property_prompt(p: Vector3) -> Array:
	if _property == null or owns(_property):
		return []
	if _property.entrance_world.distance_to(p) > 3.0:
		return []
	return ["E  Comprar %s · R$ %d" % [cfg.imovel.nome, int(cfg.imovel.preco)], _buy_property]


func _buy_property() -> void:
	if _property == null or owns(_property) or _property.entrance_world.distance_to(game.player.global_position) > 3.0:
		return
	var amount := int(cfg.imovel.preco)
	if Game.money < amount:
		game.hud.toast("Faltam R$ %d. A padaria oferece uma diária de caixa pela manhã." % (amount - Game.money), "info")
		return
	owned[String(cfg.imovel.id)] = true
	Game.add_money(-amount)
	game.sim.player_home = game.sim.sale_home.duplicate()
	_sign.hide()
	game.hud.toast("Agora você tem a chave da %s." % cfg.imovel.nome, "dinheiro")
	_record()


func use_prompt(o: Dictionary, slot: int) -> String:
	var aid := action_for(o, slot)
	return String(cfg.get("usos", {}).get(aid, {}).get("acao", ""))


func action_for(o: Dictionary, slot: int) -> String:
	var allowed: Dictionary = cfg.get("usos", {})
	var mine := is_home(int(o["building"]), String(o["unit"]))
	for aid in o.get("activities", []):
		if not allowed.has(aid):
			continue
		if DB.activities.get(aid, {}).get("contexto", "") == "casa" and not mine:
			continue
		if o["slots"][slot]["role"] == "funcionario":
			continue
		return aid
	return ""


func start_use(o: Dictionary, slot: int, sleep: bool) -> void:
	var aid := action_for(o, slot)
	if not aid.is_empty():
		_begin(aid, float(cfg.usos[aid].minutos), 45.0 if sleep else (12.0 if aid in ["banho", "usar_banheiro"] else 8.0))


func _begin(aid: String, duration: float, boost: float) -> void:
	active = aid
	_finish_at = Clock.minutes + duration
	Clock.boost = boost


func finish_use() -> void:
	if not job.is_empty():
		var post: Dictionary = job["turno"]
		var salary := int(cfg.diaria.salario)
		# A diária mede a presença, mas cada pedido não atendido corta a parte correspondente.
		var effective := minf(float(job["minutos"]), int(job["pedidos"]) * 60.0)
		var wage := NeedRules.credits(job_paid, post, effective, salary)
		Game.add_money(wage)
		game.hud.toast("Caixa: %d pedidos entregues · R$ %d." % [job["pedidos"], wage], "dinheiro")
		job.clear()
		_record()
	active = ""
	_finish_at = -1.0


func job_prompt(o: Dictionary) -> Array:
	var spec: Dictionary = cfg.get("diaria", {})
	if not o.get("activities", []).has(spec.get("atividade", "#")):
		return []
	var b: Building = game.city.index.building(int(o["building"]))
	if b == null or b.lot.get("predio", "") != spec["predio"]:
		return []
	var si: int = game.city.index.free_slot(o, "funcionario")
	if si < 0:
		return []
	var shift_ := NeedRules.shift(spec, Clock.minutes)
	if shift_.is_empty() or job_paid.has(str(int(shift_["dia"]))):
		return []
	return ["E  %s · até R$ %d" % [spec["nome"], int(spec["salario"])], _start_job.bind(o, si)]


func _start_job(o: Dictionary, slot: int) -> void:
	if job_prompt(o).is_empty() or int(o.slots[slot]["user"]) != -1:
		return
	var spec: Dictionary = cfg.diaria
	var shift_ := NeedRules.shift(spec, Clock.minutes)
	job = {"turno":shift_, "minutos":0.0, "pedidos":0, "pedido_em":Clock.minutes}
	game.player._use(o, slot, false, true)
	_begin(String(spec.atividade), float(shift_["fim"]) - Clock.minutes, 18.0)


func in_job() -> bool:
	return not job.is_empty()


func counter_prompt() -> String:
	if Clock.minutes >= float(job.get("pedido_em", INF)):
		return "E  Registrar o próximo pedido  ·  F  Sair do caixa"
	return "Caixa · %d pedido(s)  ·  F  Sair" % int(job.get("pedidos", 0))


func serve_order() -> void:
	if not in_job() or Clock.minutes < float(job["pedido_em"]):
		return
	job["pedidos"] = int(job["pedidos"]) + 1
	job["pedido_em"] = Clock.minutes + 55.0
	game.hud.toast("Pedido %d registrado." % int(job["pedidos"]), "info")


func eat_prepared() -> void:
	# Compra pronta: o mesmo efeito por minuto da refeição, sem exigir mesa.
	NeedRules.step(needs, 18.0, "comer")
	_record()


func _process(_dt: float) -> void:
	if game == null or game.player == null:
		return
	var now := Clock.minutes
	var dm := clampf(now - _last, 0.0, 60.0)
	_last = now
	if not pet.is_empty():
		pet["fome"] = maxf(0.0, float(pet.fome) - dm * 0.055 / 60.0)
	var occupied := dm if _finish_at < 0.0 else clampf(_finish_at - (now - dm), 0.0, dm)
	NeedRules.step(needs, occupied, active)
	NeedRules.step(needs, dm - occupied)
	if in_job():
		job["minutos"] = float(job["minutos"]) + occupied
	if _finish_at >= 0.0 and now >= _finish_at:
		game.player._stop_use()
	if _autosave and not in_job() and game.player.mode == Player.FOOT and now >= _save_at:
		save_progress()
		_save_at = now + 60.0
	if _status == null:
		return
	var labels := ["Fome", "Energia", "Higiene", "Conforto"]
	var ids := ["fome", "energia", "higiene", "conforto"]
	for i in ids.size():
		labels[i] += " %d%%" % int(float(needs[ids[i]]) * 100)
	_status.text = "   ·   ".join(labels)
	if _work_sign != null:
		_work_sign.visible = game.player.global_position.distance_to(_work_sign.global_position) <= 25.0
	if _sign != null:
		_sign.visible = not owns(_property) and game.player.global_position.distance_to(_property.entrance_world) <= 28.0


func _unhandled_key_input(event: InputEvent) -> void:
	if _autosave and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F8:
		if in_job():
			game.hud.toast("Conclua ou saia da diária antes de salvar.", "info")
		elif save_progress():
			game.hud.toast("Vida doméstica e trabalho salvos.", "info")


func _record() -> void:
	if _autosave:
		save_progress()


func _key_for(p: Person) -> String:
	if p.household < 0 or p.household >= game.sim.households.size():
		return ""
	var b: Building = game.city.index.building(p.home_bid)
	if b == null or not b.lot.has("pos"):
		return ""
	var members: Array = game.sim.households[p.household]["members"]
	return "%s/%s/%s/%d" % [b.lot.get("predio", b.def.get("id", "")), str(b.lot.pos), p.home_unit, members.find(p.id)]


func save_progress(path := SAVE_PATH) -> bool:
	var old: Variant = null
	if FileAccess.file_exists(path):
		old = JSON.parse_string(FileAccess.get_file_as_string(path))
	var doc: Dictionary = old if old is Dictionary else {}
	var npc := {}
	for p: Person in game.sim.people:
		var k := _key_for(p)
		if not k.is_empty():
			npc[k] = {"ficha": [p.first, p.last, p.age], "necessidades":p.needs, "dinheiro":p.money,
				"folha":p.get_meta("folha", {}), "memorias":p.memory, "contato":p.rel.get(-1, {})}
	doc["vida_domestica"] = {"versao":SCHEMA, "cidade":game.city.def.id, "dinheiro":Game.money,
		"relogio":Clock.minutes, "necessidades":needs, "imoveis":owned, "diarias":job_paid, "vizinhos":npc, "adocao":pet}
	var abs_path := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var stream := FileAccess.open(abs_path + ".tmp", FileAccess.WRITE)
	if stream == null:
		return false
	stream.store_string(JSON.stringify(doc))
	stream.flush()
	stream.close()
	return DirAccess.rename_absolute(abs_path + ".tmp", abs_path) == OK


func load_progress(path := SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not doc is Dictionary:
		return false
	var data: Dictionary = doc.get("vida_domestica", {})
	if int(data.get("versao", 0)) != SCHEMA or data.get("cidade", "") != game.city.def.id:
		return false
	if data.get("imoveis", {}) is Dictionary:
		owned = data["imoveis"].duplicate()
	if data.get("adocao", {}) is Dictionary and data.get("adocao", {}).get("id", "") == cfg.get("adocao", {}).get("id", "#"):
		pet = data["adocao"].duplicate()
	if data.get("diarias", {}) is Dictionary:
		job_paid = data["diarias"].duplicate()
	for k: String in needs:
		needs[k] = clampf(float(data.get("necessidades", {}).get(k, needs[k])), 0.0, 1.0)
	Game.add_money(int(data.get("dinheiro", Game.money)) - Game.money)
	Clock.advance(maxf(0.0, float(data.get("relogio", Clock.minutes)) - Clock.minutes))
	Clock.boost = 1.0
	if owned.has(String(cfg.get("imovel", {}).get("id", ""))):
		game.sim.player_home = game.sim.sale_home.duplicate()
	for p: Person in game.sim.people:
		var entry: Dictionary = data.get("vizinhos", {}).get(_key_for(p), {})
		var who: Array = entry.get("ficha", [])
		if who.size() != 3 or who[0] != p.first or who[1] != p.last or int(who[2]) != p.age:
			continue
		p.needs.merge(entry.get("necessidades", {}), true)
		p.money = int(entry.get("dinheiro", p.money))
		p.memory = entry.get("memorias", []).duplicate()
		p.set_meta("folha", entry.get("folha", {}).duplicate(true))
		if not entry.get("contato", {}).is_empty():
			p.rel[-1] = entry["contato"]
	return true
