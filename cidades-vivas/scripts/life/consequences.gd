extends Node
## Vínculos e lembranças persistem por id. Uma família regional pode entrar no
## mapa muito depois do carregamento. O sinal residents_ready repõe só essa casa.
const Menu := preload("res://scripts/ui/social_menu.gd")
const PARTNERS := ["namoro", "casamento"]
const PRIVATE := ["residencia", "apartamentos"]
const BLOCKED := ["dormir", "nocaute", "caido_chao", "intimidade"]
var game: Node
var cfg: Dictionary
var contacts := {}
var partner := -1
var invite := -1
var _menu: CanvasLayer
var _pending := {}
var _damage := {}
var _inside_bid := -1
var _inside_unit := ""
var _forced := ""
var _forced_until := -1.0
var _since := -1


func setup(g: Node) -> void:
	game = g
	cfg = DB._read("life/consequencias.json", {})
	_menu = Menu.new()
	add_child(_menu)
	for w: SimWorld in game.life.worlds():
		w.crime_seen.connect(_witness)
		w.person_died.connect(_death)
		if w is RegionSim:
			(w as RegionSim).residents_ready.connect(_residents_ready)
	Clock.day_changed.connect(_day)
	Clock.hour_changed.connect(_check_doors)
	Bus.crime.connect(_crime)


func record(p: Person) -> Dictionary:
	if not contacts.has(p.id):
		var old: Dictionary = p.rel.get(Mind.PLAYER, {})
		contacts[p.id] = {
			"id": p.id, "nome": p.full_name(), "tipo": String(old.get("tipo", "desconhecido")),
			"afeto": float(old.get("afeto", 0.0)), "conheceu": Clock.day(), "ultimo": Clock.day(),
			"conversa": -10000.0, "encontros": 0, "cafe": -1, "luto": -1, "apoio": -1,
			"lembrancas": [], "opiniao": 0.0, "morto": false, "crime": "", "desde": -1,
			"predio": int(p.get_meta("predio", p.home_bid)), "regional": p.has_meta("regiao"),
			"unidade": p.home_unit, "ponto": []
		}
		if p.has_meta("regiao"):
			game.region.mark(p)
	return contacts[p.id]


func _sync(p: Person, r: Dictionary) -> void:
	if r.tipo != "desconhecido":
		p.rel[Mind.PLAYER] = {"tipo": r.tipo, "afeto": float(r.afeto)}
	var m: Mind = game.life.mind(p)
	if r.tipo != "desconhecido" or r.crime != "":
		m.opinion[Mind.PLAYER] = float(r.opiniao)
	if p.has_meta("regiao"):
		game.region.mark(p)


func _remember(p: Person, key: String, value: float, who := "", identified := true) -> void:
	var r := record(p)
	var text := String(cfg.lembrancas[key]).format({"nome": who})
	var memo := {"t": Clock.minutes, "texto": text, "valor": value, "viu": identified, "id": key}
	r.lembrancas.push_back(memo)
	if r.lembrancas.size() > 6:
		r.lembrancas.pop_front()
	_recall(p, memo)


func _recall(p: Person, entry: Dictionary) -> void:
	var m: Mind = game.life.mind(p)
	var key := "vinculo/%s/%d" % [entry.id, int(entry.t)]
	if not m.knows(key):
		m.remember(entry.t, key, entry.texto, 1.0, entry.valor, Mind.PLAYER if entry.viu else -2, p.pos, entry.viu)
		p.remember(entry.t, entry.texto)


func snapshot() -> Dictionary:
	var rows := []
	for r: Dictionary in contacts.values():
		rows.append(r.duplicate(true))
	return {"portas": _damage.duplicate(true), "pessoas": rows, "par": partner, "contato": invite, "dia": _since}


func restore(data: Dictionary) -> void:
	contacts.clear()
	_damage = data.get("portas", {}).duplicate(true)
	_pending.clear()
	partner = int(data.get("par", -1))
	invite = int(data.get("contato", -1))
	_since = int(data.get("dia", Clock.day()))
	for row: Dictionary in data.get("pessoas", []):
		var id := int(row.id)
		contacts[id] = row.duplicate(true)
		var p: Person = game.life.find(id)
		if p:
			_restore_one(p, contacts[id])
		elif id >= RegionSim.ID0:
			var bid: int = (id - RegionSim.ID0) / RegionSim.PER_BUILDING
			if not _pending.has(bid):
				_pending[bid] = []
			_pending[bid].append(id)
	if not contacts.has(partner) or not contacts[partner].tipo in PARTNERS:
		partner = -1
	if not contacts.has(invite):
		invite = -1


func _residents_ready(bid: int) -> void:
	if not _pending.has(bid):
		return
	for id: int in _pending[bid]:
		var p: Person = game.life.find(id)
		if p:
			_restore_one(p, contacts[id])
	_pending.erase(bid)


func _restore_one(p: Person, r: Dictionary) -> void:
	if r.morto:
		p.state = Person.DEAD
		p.health = 0.0
		p.pose = "morto"
		p.label = "Morto"
		if p.has_meta("regiao"):
			game.region.mark(p)
		return
	if not p.is_adult() and r.tipo in PARTNERS:
		r.tipo = "conhecido"
		partner = -1
		invite = -1
	_sync(p, r)
	for entry: Dictionary in r.lembrancas:
		_recall(p, entry)
	if int(r.luto) > Clock.day():
		_grieve(p)


func dossier(p: Person) -> Array:
	var out := []
	if not contacts.has(p.id):
		return out
	var r: Dictionary = contacts[p.id]
	if r.tipo != "desconhecido":
		out.append(["Vínculo", cfg.vinculo.get(r.tipo, r.tipo)])
	if int(r.luto) > Clock.day():
		out.append(["Família", "Em luto"])
	return out


# ----------------------- casa, testemunhas e luto

func sees(p: Person, pos: Vector3) -> bool:
	if p.state in [Person.DEAD, Person.AWAY, Person.RIDE] or p.goal.get("act", "") in BLOCKED:
		return false
	if absf(p.pos.y - pos.y) > 2.1 or p.pos.distance_squared_to(pos) > 30.0 * 30.0:
		return false
	if not game.player or not game.player.is_inside_tree():
		return false
	var ray := PhysicsRayQueryParameters3D.create(p.pos + Vector3.UP * 1.23,
		pos + Vector3.UP * 1.05, 1 | Door.LAYER_DOOR)
	return game.player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _crime(kind: String, _pos: Vector3, actor: Node, victim_id: int) -> void:
	if actor != game.player or victim_id < 0 or kind not in ["agressao", "assalto", "atropelamento"]:
		return
	var p: Person = game.life.find(victim_id)
	if p and p.alive():
		_distrust(p, kind)


func _witness(p: Person, kind: String, _pos: Vector3) -> void:
	if kind in ["arrombamento", "morte"]:
		_distrust(p, kind)


func _distrust(p: Person, kind: String, name_of_victim := "") -> void:
	var r := record(p)
	if r.crime == kind and not r.lembrancas.is_empty() and Clock.minutes - float(r.lembrancas[-1].t) < 3.0:
		return
	if partner == p.id:
		partner = -1
		_notify(p.full_name(), _line("flagrante", p))
	if invite == p.id:
		invite = -1
	r.tipo = "inimigo"
	r.afeto = -1.0
	r.opiniao = -1.0 if kind != "arrombamento" else minf(float(r.opiniao), -0.65)
	r.crime = kind
	_sync(p, r)
	_remember(p, kind, -1.0, name_of_victim)


func _death(p: Person) -> void:
	var r := record(p)
	if r.morto:
		return
	r.morto = true
	if partner == p.id or invite == p.id:
		_notify("Match", cfg.mensagens.falecimento.format({"nome": p.full_name()}))
		if partner == p.id:
			partner = -1
		if invite == p.id:
			invite = -1
	var household: Array = game.life.world_of(p).household_of(p)
	for kin: Person in household:
		if kin == p or not kin.alive():
			continue
		var k := record(kin)
		k.luto = Clock.day() + int(cfg.luto_dias)
		_grieve(kin)
		_remember(kin, "luto", -0.8, p.display_name(), false)
		# Só quem reconheceu o autor forma uma opinião sobre ele. A família
		# ausente recebe a notícia da morte, sem saber quem a causou.
		if p.killed_by_player and k.crime == "morte" and sees(kin, p.pos) and sees(kin, game.player.global_position):
			_distrust(kin, "assassinato", p.display_name())
			_report(kin, p.pos)


func _grieve(p: Person) -> void:
	var m: Mind = game.life.mind(p)
	m.feel("tristeza", 0.8)
	p.needs.diversao = minf(0.2, float(p.needs.get("diversao", 0.6)))
	p.needs.social = minf(0.3, float(p.needs.get("social", 0.6)))


func _report(p: Person, pos: Vector3, identified := true) -> void:
	if not p.is_adult() or not p.alive() or p.goal.get("act", "") in ["nocaute", "caido_chao"]:
		return
	# Uma única ligação por ocorrência, mesmo se uma família inteira presenciou.
	for call: Dictionary in game.life.calls:
		if call.tipo == "policia" and Clock.minutes - float(call.t) < 10.0 and pos.distance_to(call.pos) < 15:
			return
	game.life._call(p, {"tipo": "policia", "pos": pos, "by_player": identified})


func _map_id(b: Building) -> int:
	var code := String(b.def.get("id", ""))
	return code.trim_prefix("mapa_").to_int() if code.begins_with("mapa_") else -1


func _home_slot(b: Building, unit: String) -> String:
	# A agenda regional numera famílias em ordem. A planta numera apartamentos por andar.
	if _map_id(b) < 0:
		return unit
	var units := []
	for key: String in b.units:
		if not b.units[key].beds.is_empty():
			units.append(key)
	units.sort_custom(func(x: String, y: String) -> bool: return x.naturalnocasecmp_to(y) < 0)
	var i := units.find(unit)
	if i < 0:
		return ""
	var ids: Array = game.region.by_building.get(_map_id(b), [])
	if i == 0 and not ids.is_empty():
		var first: Person = game.region.by_id.get(ids[0])
		if first and first.home_unit == "casa":
			return "casa"
	return str(101 + i)


func has_key(b: Building, unit: String) -> bool:
	if b == null or partner < 0:
		return false
	var r: Dictionary = contacts[partner]
	var id := _map_id(b)
	if r.tipo != "casamento" or bool(r.regional) != (id >= 0):
		return false
	if (id if id >= 0 else b.bid) != int(r.predio):
		return false
	return unit in ["", "comum"] or _home_slot(b, unit) == r.unidade


func break_in(d: Door) -> void:
	var b := d.building as Building
	if not b or not b.kind in PRIVATE:
		return
	_forced = str(b.bid) + "/" + d.unit
	_forced_until = Clock.minutes + 10.0
	_intrusion(b, d.unit, true)


func observe(b: Building, unit: String) -> void:
	# O recorte da câmera já obteve o prédio, o piso e a unidade uma vez neste quadro.
	var bid := b.bid if b else -1
	if bid == _inside_bid and unit == _inside_unit:
		return
	_inside_bid = bid
	_inside_unit = unit
	if b == null or not b.kind in PRIVATE or game.player.has_key_for(b, unit):
		return
	if not b.units.has(unit) or b.units[unit].beds.is_empty():
		return
	var forced := Clock.minutes <= _forced_until and _forced == str(bid) + "/" + unit
	if not forced:
		game.crime.commit("invasao", game.player.global_position)
	_intrusion(b, unit, false)


func _intrusion(b: Building, unit: String, forced: bool) -> void:
	if unit in ["", "comum", "publico"]:
		return
	var id := _map_id(b)
	var slot := _home_slot(b, unit)
	var people: Array = []
	if id >= 0:
		for uid: int in game.region.by_building.get(id, []):
			people.append(game.region.by_id[uid])
	else:
		for row: Dictionary in game.sim.households:
			if int(row.bid) == b.bid and row.unit == unit:
				for uid: int in row.members:
					people.append(game.sim.people[uid])
	var pos: Vector3 = game.player.global_position
	var spoke := false
	var absent := []
	for p: Person in people:
		if p.home_unit != slot or not p.alive() or p.goal.get("act", "") in ["nocaute", "caido_chao"]:
			continue
		if id >= 0:
			if not HomeLife.is_in(p, id):
				if p.is_adult():
					absent.append(p.id)
				continue
		elif p.bid != b.bid or p.state == Person.AWAY or b.locate(p.pos).unit != unit:
			if p.is_adult():
				absent.append(p.id)
			continue
		# No mapa regional o morador em casa é uma presença lógica, sem corpo no corredor.
		var saw := (sees(p, pos) if HomeLife.busy_inside(p) and p.state != Person.AWAY else not forced) if id >= 0 else sees(p, pos)
		if not saw and not forced:
			continue
		if saw:
			_distrust(p, "invasao")
		else:
			_remember(p, "susto", -0.55, "", false)
		game.life.mind(p).feel("medo", 0.6)
		if not p.is_adult():
			if id < 0:
				game.sim.flee(p, pos)
			continue
		if not spoke:
			var text := _line("invasao" if saw else "invasao_medo", p)
			if id >= 0:
				game.hud.toast(text, "crime")
			else:
				p.say(text, 4.0)
			spoke = true
		_report(p, pos, saw)
	var key := "%s:%d:%s" % ["regional" if id >= 0 else "local", id if id >= 0 else b.bid, slot]
	if spoke:
		_damage.erase(key)
	elif forced and not absent.is_empty():
		_damage[key] = {"moradores": absent, "porta": [pos.x, pos.y, pos.z], "ate": Clock.day() + 7}


func _check_doors(_hour: int) -> void:
	# Só percorre unidades com arrombamento pendente. Quem estava trabalhando
	# descobre os danos ao voltar, sem saber por mágica quem quebrou a porta.
	for key: String in _damage.keys():
		var row: Dictionary = _damage[key]
		if Clock.day() >= int(row.ate):
			_damage.erase(key)
			continue
		for uid in row.moradores:
			var p: Person = game.life.find(int(uid))
			if not p or not p.alive() or not p.is_adult():
				continue
			if p.has_meta("regiao"):
				if not HomeLife.is_in(p, int(p.get_meta("predio"))):
					continue
			else:
				if p.state == Person.AWAY or p.bid != p.home_bid:
					continue
				var b: Building = game.city.index.building(p.bid)
				if not b or b.locate(p.pos).unit != p.home_unit:
					continue
			_remember(p, "retorno", -0.65, "", false)
			game.life.mind(p).feel("medo", 0.4)
			_report(p, Vector3(row.porta[0], row.porta[1], row.porta[2]), false)
			_damage.erase(key)
			break


# ----------------------- contato, encontros e decisões

func _line(key: String, p: Person) -> String:
	var options: Array = cfg.falas[key]
	return String(options[posmod(hash(p.id + Clock.day() * 37 + int(Clock.minutes / 30)), options.size())])


func _notify(title: String, text: String) -> void:
	if game.get("phone"):
		game.phone.notify(title, text)


func _free(p: Person) -> bool:
	if p.state in [Person.AWAY, Person.RIDE, Person.FLEE, Person.DEAD] or p.goal.get("act", "") in BLOCKED:
		return false
	if p.health <= 0 or game.player.health <= 0 or p.fear > 0.4:
		return false
	return game.player.mode == Player.FOOT and game.player.global_position.distance_squared_to(p.pos) <= 6.25


func talk(p: Person) -> bool:
	if p.has_meta("filho_jogador") and game.get("family"):
		return game.family.talk(p)
	if not p.is_adult() or not ActionGate.allows("conversar", game.player, p):
		return false
	if get_tree().paused or not _free(p):
		return true
	if p.relation_to(Mind.PLAYER) == "inimigo" or game.life.mind(p).opinion_of(Mind.PLAYER) < -0.45:
		p.say(_line("recusa_crime", p))
		return true
	_menu.present(self, p)
	return true


func choices(p: Person) -> Array:
	if p.has_meta("filho_jogador"):
		return []
	if not p.is_adult() or not _free(p):
		return []
	var r := record(p)
	var out := ["conversa"]
	if int(r.luto) > Clock.day():
		out.append("apoio")
	elif (partner < 0 or partner == p.id) and r.tipo not in ["desconhecido", "inimigo", "ex"]:
		out.append("cafe")
		if int(r.encontros) >= int(cfg.min_encontros_namoro) and partner < 0:
			out.append("namoro")
		elif r.tipo == "namoro":
			out.append("casamento")
	if partner == p.id:
		out.append("separar")
	return out


func _attached(p: Person) -> bool:
	for oid: int in p.rel:
		if oid < 0 or p.rel[oid].tipo not in ["conjuge", "namoro", "casamento"]:
			continue
		var existing: Person = game.life.find(oid)
		if existing and existing.alive():
			return true
	if p.has_meta("regiao"):
		for q: Person in game.region.household_of(p):
			if q != p and q.is_adult() and q.alive() and q.last == p.last and absi(q.age - p.age) <= 15:
				return true
	return false


func _consent(p: Person, kind: String, r: Dictionary) -> String:
	if p.has_meta("filho_jogador") or not p.is_adult():
		return "recusa"
	if not _free(p) or not ActionGate.allows("paquerar", game.player, p):
		return "ocupado"
	if _attached(p) or partner >= 0 and partner != p.id:
		return "compromisso"
	if r.tipo in ["ex", "inimigo"] or p.relation_to(Mind.PLAYER) == "inimigo" or r.crime != "":
		return "recusa_crime"
	if int(r.luto) > Clock.day() or Game.wanted > 0 or p.in_uniform or p.goal.get("act") in ["trabalhar", "estudar"]:
		return "ocupado"
	var m: Mind = game.life.mind(p)
	if m.busy(Clock.minutes) or m.opinion_of(Mind.PLAYER) < -0.1 or p.mood() < -0.28:
		return "ocupado"
	var score := posmod(hash(p.id * 829 + 19), 100)
	if score >= int(cfg.orientacao.bi_ate):
		var likes_same := score < int(cfg.orientacao.mesmo_sexo_ate)
		if likes_same != (p.sex == String(game.player.looks.get("sexo", "m"))):
			return "recusa"
	match kind:
		"familia":
			if p.id != partner or r.tipo != "casamento":
				return "recusa"
		"cafe":
			if int(r.cafe) == Clock.day():
				return "repetido"
			if float(r.afeto) < 0.1 + 0.12 * (1.0 - m.axis("abertura")):
				return "espera"
		"namoro":
			if int(r.encontros) < int(cfg.min_encontros_namoro) or Clock.day() - int(r.conheceu) < int(cfg.min_dias_namoro) or float(r.afeto) < 0.56:
				return "espera"
		"casamento":
			if r.tipo != "namoro" or p.id != partner or Clock.day() - int(r.desde) < int(cfg.min_dias_casamento) or int(r.encontros) < int(cfg.min_encontros_casamento) or float(r.afeto) < 0.85:
				return "espera"
		_:
			return "recusa"
	return ""


func _decline(p: Person, reason: String) -> bool:
	p.say(_line(reason, p))
	return false


func interact(p: Person, key: String) -> bool:
	if p.has_meta("filho_jogador"):
		return false
	if not p.is_adult() or not _free(p) or not ActionGate.allows("conversar", game.player, p):
		return false
	var r := record(p)
	if r.tipo == "inimigo" or p.relation_to(Mind.PLAYER) == "inimigo":
		return _decline(p, "recusa_crime")
	if not key in choices(p):
		return false
	var reply := key
	var reward := 0.0
	var minutes := 0.0
	match key:
		"conversa", "apoio":
			if key == "apoio":
				if int(r.apoio) == Clock.day():
					return _decline(p, "repetido")
				r.apoio = Clock.day()
				game.life.mind(p).feel("tristeza", -0.3)
				reward = 0.16
				_remember(p, key, 0.75)
			else:
				if int(r.luto) > Clock.day():
					return _decline(p, "luto")
				if Clock.minutes - float(r.conversa) < float(cfg.intervalo_conversa):
					return _decline(p, "repetido")
				reply = "reencontro" if r.tipo != "desconhecido" else "conversa"
				r.conversa = Clock.minutes
				reward = 0.18
			if r.tipo == "desconhecido":
				r.tipo = "conhecido"
		"cafe", "namoro", "casamento":
			var refusal := _consent(p, key, r)
			if refusal != "":
				return _decline(p, refusal)
			if key == "cafe":
				var price := int(cfg.cafe_reais)
				if Game.money < price:
					game.hud.toast(cfg.mensagens.sem_dinheiro.format({"preco": price}), "info")
					return false
				if game.get("household"):
					if not game.household.move(-price, "Café para dois"):
						return false
				else:
					Game.add_money(-price)
				minutes = float(cfg.cafe_minutos)
				r.cafe = Clock.day()
				r.encontros = int(r.encontros) + 1
				if partner == -1:
					r.tipo = "amigo"
				if invite != p.id:
					_notify(p.full_name(), cfg.mensagens.encontro)
				invite = p.id
				var pos := p.pos
				if p.bid >= 0:
					var place: Building = game.city.index.building(p.bid)
					if place:
						pos = place.entrance_world
				r.ponto = [pos.x, pos.y, pos.z]
				reward = 0.24
			else:
				partner = p.id
				invite = p.id
				r.tipo = key
				r.desde = Clock.day()
				reward = 0.2
				_notify(p.full_name(), _line(key, p))
			_remember(p, key, 0.9)
		"separar":
			_separate(r)
			_remember(p, key, -0.5)
		_:
			return false
	r.afeto = minf(1.0, float(r.afeto) + reward)
	r.opiniao = clampf(float(r.opiniao) + reward, -1.0, 1.0)
	r.ultimo = Clock.day()
	_sync(p, r)
	if reward > 0.0:
		p.needs.social = minf(1.0, float(p.needs.get("social", 0.5)) + reward)
		game.life.mind(p).feel("alegria", reward)
	if minutes > 0:
		Clock.advance(minutes)
	if p.get_meta("encontro_match", false):
		p.remove_meta("encontro_match")
		p.remove_meta("encontro_ate")
	game.life._hold(game.life.world_of(p), p, {"pose": "em_pe_falando", "label": "Conversando com você", "mins": 5.0, "face": game.player.global_position})
	var greeting := ""
	if game.get("grooming"):
		greeting = game.grooming.greet(p, key)
	p.say(greeting if greeting != "" else _line(reply, p), 5.0)
	if game.player.anim:
		game.player.anim.set_pose("em_pe_falando", 0.2)
	return true


func _separate(r: Dictionary) -> void:
	r.tipo = "ex"
	r.afeto = 0.0
	r.opiniao = -0.15
	partner = -1
	invite = -1
	var p: Person = game.life.find(int(r.id))
	if p:
		_sync(p, r)


func _day(today: int) -> void:
	if _since >= today:
		return
	_since = today
	if partner < 0:
		return
	var r: Dictionary = contacts[partner]
	var delta := today - int(r.ultimo)
	if delta >= int(cfg.distancia_dias):
		_separate(r)
		_notify(r.nome, String(cfg.falas.distancia[0]))
	elif delta == int(cfg.saudade_dias):
		_notify(r.nome, String(cfg.falas.saudade[0]))
	elif delta > int(cfg.saudade_dias):
		r.afeto = maxf(0.05, float(r.afeto) - 0.05)
		var p: Person = game.life.find(partner)
		if p:
			_sync(p, r)
	elif today > int(r.desde) and (today - int(r.desde)) % 365 == 0:
		_notify(r.nome, String(cfg.falas.aniversario[0]))


func relationship_text() -> String:
	if invite < 0:
		return cfg.mensagens.conhecer
	var r: Dictionary = contacts[invite]
	var lines := ["%s  ·  %s" % [r.nome, cfg.vinculo[r.tipo]], "Encontros  ·  %d" % int(r.encontros)]
	if partner >= 0:
		lines.append("Dias juntos  ·  %d" % (Clock.day() - int(r.desde)))
	if r.tipo == "casamento":
		lines.append("\n" + cfg.mensagens.casa)
	elif r.tipo == "namoro":
		lines.append("\nContinuem saindo e conversem sobre o futuro.")
	else:
		lines.append("\nConvide para outro café em um novo dia.")
	return "\n".join(lines)


func locate_partner() -> String:
	if invite < 0:
		return cfg.mensagens.inativo
	var r: Dictionary = contacts[invite]
	var p: Person = game.life.find(invite)
	if r.ponto.size() < 3 or r.morto or r.crime != "":
		return cfg.mensagens.inativo
	var target := Vector3(r.ponto[0], r.ponto[1], r.ponto[2])
	var home := false
	if r.tipo == "casamento" and p:
		if p.has_meta("porta"):
			target = p.get_meta("porta")
			home = true
		elif p.home_bid >= 0:
			var b: Building = game.city.index.building(p.home_bid)
			if b:
				target = b.entrance_world
				home = true
	game.hud.set_waypoint(target)
	if not p or game.player.global_position.distance_squared_to(target) > 250.0 * 250.0:
		return cfg.mensagens.distante
	if p.state in [Person.FLEE, Person.RIDE, Person.DEAD] or p.in_uniform or p.goal.get("act", "") in BLOCKED or p.fear > 0.4 or p.goal.get("act") == "trabalhar":
		return cfg.mensagens.trabalho
	if p.state == Person.AWAY and (not p.has_meta("regiao") or int(p.get_meta("predio_atual", -1)) != int(p.get_meta("predio", -2))):
		return cfg.mensagens.trabalho
	if p.pos.distance_squared_to(target) > 650.0 * 650.0:
		return cfg.mensagens.distante
	if float(p.get_meta("encontro_ate", -1.0)) > Clock.minutes:
		return cfg.mensagens.esperando if p.get_meta("encontro_match", false) else cfg.mensagens.trabalho
	if game.life.mind(p).busy(Clock.minutes) or Game.wanted > 0:
		return cfg.mensagens.trabalho
	p.set_meta("encontro_ate", Clock.minutes + 60.0)
	p.set_meta("encontro_match", true)
	var then := {"pose": "celular", "label": cfg.mensagens.espera, "mins": 60.0}
	var w: SimWorld = game.life.world_of(p)
	if w is RegionSim:
		var region := w as RegionSim
		if region.home_life and HomeLife.busy_inside(p):
			region.home_life.release(p)     # sai do interior pela porta, como quem estava em casa
		var exit_id := int(p.get_meta("predio_atual", -1)) if p.state == Person.AWAY else -1
		p.set_meta("predio_atual", -1)
		p.state = Person.WALK
		p.goal = {"act": "reacao", "then": then}
		p.halt = false
		p.running = false
		p.pose = "andar"
		p.label = cfg.mensagens.chegando
		region._route(p, target, region._entrance(exit_id), PackedVector3Array())
	else:
		game.life._go(w, p, target, false, then, cfg.mensagens.chegando)
	return String(cfg.mensagens.endereco if home else cfg.mensagens.ponto) + " " + String(cfg.mensagens.esperando)
