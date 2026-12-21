extends Node
## A rotina acompanha minutos de jogo, inclusive ao dormir ou viajar. Só uma
## mudança visível de comprimento ou um corte exige reconstruir o protagonista.

const Growth = preload("res://scripts/life/hair_growth.gd")
const Furniture = preload("res://scripts/play/furnishing_actions.gd")
const Orders = preload("res://scripts/play/local_orders.gd")
var game: Node
var cfg: Dictionary
var state: Dictionary
var _page := ""
var _choice := 0
var _bath := 0.0


func setup(g: Node) -> void:
	game = g
	cfg = DB._read("life/cuidados.json", {})
	restore({})
	Clock.hour_changed.connect(_clock_changed)
	Clock.day_changed.connect(_clock_changed)
	var timer := Timer.new()
	timer.wait_time = 0.6
	timer.autostart = true
	add_child(timer)
	timer.timeout.connect(_tick)


func _clock_changed(_value: int) -> void:
	_tick()


func _exercise() -> float:
	if not game.get("daily"):
		return 0.0
	return float(game.daily.metabolism.body.get("treino", 0.0))


func _bearded() -> bool:
	var lk: Dictionary = game.player.looks
	return lk.get("sexo", "m") == "m" and int(lk.get("idade", 30)) >= 18


func restore(data: Dictionary) -> void:
	var lk: Dictionary = game.player.looks
	var style := String(lk.get("barba", "nenhuma"))
	state = {"hora": Clock.minutes, "treino": _exercise(), "higiene": 0.95, "social": 0.85,
		"cabelo": lk.get("cabelo", "curto"), "mm": lk.get("crescimento_mm", 0.0),
		"barba": style, "barba_mm": lk.get("barba_mm", Growth.initial_mm(style)),
		"ultimo_corte": -10000.0, "ultima_pia": -10000.0, "conversas": {}, "ultimo_banho": -2,
		"sequencia": 0, "ultimo_contato": -2, "recado": ""}
	state.merge(data.duplicate(true), true)
	state.hora = minf(state.hora, Clock.minutes)
	state.mm = clampf(state.mm, 0.0, Growth.MAX_HAIR)
	state.barba_mm = clampf(state.barba_mm, 0.0, Growth.MAX_BEARD)
	_bath = 0.0
	begin()
	_tick()
	if not data.is_empty():
		_sync()


func snapshot() -> Dictionary:
	_tick()
	return state.duplicate(true)


func _washing() -> bool:
	var player = game.player
	if player.mode != Player.USE:
		return false
	if player.anim and player.anim.pose == "banho":
		return true
	var uid: int = player._use_obj
	return uid >= 0 and uid < game.city.index.objects.size() and game.city.index.objects[uid].def == "banheira"


func _tick() -> void:
	var elapsed := Clock.minutes - float(state.hora)
	if elapsed <= 0.0:
		return
	var day := floori(float(state.hora) / 1440.0)
	var previous_hair := floori(float(state.mm) + 0.0001)
	var previous_beard := floori(float(state.barba_mm) / Growth.BEARD_PER_DAY + 0.0001)
	state.hora = Clock.minutes
	var sleeping: bool = game.player.mode == Player.SLEEP
	var exercise := _exercise()
	var sweat := maxf(0.0, exercise - float(state.treino)) * float(cfg.suor_kcal)
	state.treino = exercise
	var hygiene := DB.need("higiene")
	var social := DB.need("social")
	var hours := elapsed / 60.0
	var loss := hours * float(hygiene.decai) * (float(hygiene.sono) if sleeping else 1.0)
	state.higiene = maxf(0.0, float(state.higiene) - loss - sweat)
	state.social = maxf(0.0, float(state.social) - hours * float(social.decai) * (float(social.sono) if sleeping else 1.0))
	if _washing():
		_bath += elapsed
		if _bath >= float(cfg.banho_min):
			state.higiene = 1.0
			if int(state.ultimo_banho) != Clock.day():
				state.sequencia = int(state.sequencia) + 1 if int(state.ultimo_banho) == Clock.day() - 1 else 1
				state.ultimo_banho = Clock.day()
				if int(state.sequencia) >= 3 and game.get("daily"):
					var body: Dictionary = game.daily.metabolism.body
					body.energia = minf(1.0, float(body.energia) + float(cfg.descanso))
				if game.get("hud"):
					game.hud.toast("Banho tomado  ·  Higiene 100%  ·  %d dias seguidos" % int(state.sequencia), "info")
	else:
		_bath = 0.0
	if state.cabelo != "careca" and int(game.player.looks.get("idade", 30)) >= 18:
		state.mm = float(state.mm) + hours * Growth.HAIR_PER_DAY / 24.0
	if _bearded():
		state.barba_mm = minf(Growth.MAX_BEARD, float(state.barba_mm) + hours * Growth.BEARD_PER_DAY / 24.0)
	if day != Clock.day() and int(state.ultimo_banho) < Clock.day() - 1:
		state.sequencia = 0
	if previous_hair != floori(float(state.mm) + 0.0001) or previous_beard != floori(float(state.barba_mm) / Growth.BEARD_PER_DAY + 0.0001):
		_sync()


func _sync() -> void:
	var lk: Dictionary = game.player.looks
	# Ao ultrapassar o comprimento de outro corte, os fios soltos passam
	# para a próxima silhueta. Coques e tranças mantêm a amarração.
	for next: String in ["curto", "medio", "longo"]:
		var base: Array = cfg.cortes.get(state.cabelo, [])
		if base.is_empty() or state.cabelo in ["coque", "rabo", "trancas", "black", "cacheado", "cacheado_curto"]:
			break
		var extra := float(cfg.cortes[next][1]) - float(base[1])
		if extra > 0.0 and float(state.mm) + 0.0001 >= extra:
			state.mm = maxf(0.0, float(state.mm) - extra)
			state.cabelo = next
	state.mm = minf(state.mm, Growth.MAX_HAIR)
	var hair := floorf(float(state.mm) + 0.0001)
	var beard := floorf(float(state.barba_mm) / Growth.BEARD_PER_DAY + 0.0001) * Growth.BEARD_PER_DAY
	var cut := Growth.beard_style(state.barba, beard)
	var changed: bool = lk.get("cabelo") != state.cabelo or float(lk.get("crescimento_mm", 0.0)) != hair
	if lk.get("cabelo") != state.cabelo:
		# Fichas antigas usam o cabelo como parte da semente anatômica.
		# Fixe os traços antes de trocar o corte para manter a identidade.
		var genes := Anatomy.derive(lk)
		for key in ["rosto", "corpo"]:
			genes[key].merge(lk.get(key, {}), true)
			lk[key] = genes[key]
		lk.textura = genes.textura
	lk.cabelo = state.cabelo
	lk.crescimento_mm = hair
	if _bearded():
		var last := float(lk.get("barba_mm", 0.0))
		var detail_changed := absf(last - beard) >= 0.3 if cut in ["nenhuma", "rala"] else floori(last) != floori(beard)
		changed = changed or lk.get("barba", "nenhuma") != cut or detail_changed
		lk.barba = cut
		lk.barba_mm = beard
	if changed:
		game.player.refresh_body()


## Chamado depois do aceite. Uma recusa ou a simples abertura do menu
## não satisfaz a necessidade, e cada morador reage no máximo uma vez por dia.
func greet(p: Person, key := "conversa") -> String:
	if not cfg.convivio.has(key) or not p.alive() or not p.is_adult() or p.relation_to(-1) == "inimigo":
		return ""
	_tick()
	if int(state.ultimo_contato) != Clock.day():
		state.conversas.clear()
		state.recado = ""
	var id := str(p.id)
	var first: bool = not state.conversas.has(id)
	if not first and Clock.minutes - float(state.conversas[id]) < float(cfg.intervalo_h) * 60.0:
		return ""
	var lonely: bool = state.social < 0.22
	state.ultimo_contato = Clock.day()
	state.conversas[id] = Clock.minutes
	state.social = minf(1.0, float(state.social) + float(cfg.convivio[key]))
	if not first or key != "conversa":
		return ""
	var reaction := ""
	if state.higiene < 0.15:
		reaction = "suor"
	elif Clock.minutes - float(state.ultimo_corte) < 720.0:
		reaction = "corte"
	elif lonely and not p.relation_to(-1).is_empty():
		reaction = "retorno"
	if reaction.is_empty():
		return ""
	var value := -0.08 if reaction == "suor" else 0.05
	var lines: Array = cfg.reacoes[reaction]
	var reply := String(lines[posmod(p.id + Clock.day(), lines.size())])
	state.recado = "%s  ·  %s" % [p.display_name(), reply]
	var mind: Mind = game.life.mind(p)
	mind.feel("alegria", value)
	mind.remember(Clock.minutes, "cuidados/%s/%d" % [reaction, Clock.day()], cfg.memorias[reaction], 0.22, value, -1, p.pos)
	return reply


func begin() -> void:
	_page = ""
	_choice = 0


func _place() -> String:
	var player = game.player
	if player.mode != Player.FOOT or not game.get("city"):
		return ""
	var idx: WorldIndex = game.city.index
	var best := ""
	for obj: Dictionary in idx.near(player.global_position, 2.1):
		var kind := String(cfg.locais.get(obj.def, ""))
		if kind.is_empty():
			continue
		var b := idx.building(int(obj.building))
		if not Furniture._near(player, b, obj) or not b.is_open_at(Clock.hour_f(), Clock.weekday()):
			continue
		if "barbearia" in b.tags or "salao" in b.tags:
			kind = "salao"
		if not obj.slots.is_empty() and obj.slots[0].user != -1:
			continue
		if kind == "salao":
			return kind
		if best.is_empty() or kind == "pia":
			best = kind
	return best


func _cuts() -> Array:
	var available := []
	if _page == "barba":
		for id in cfg.barbas:
			if float(cfg.barbas[id][1]) <= float(state.barba_mm) + 0.0001:
				if id in ["nenhuma", "rala"] or state.barba not in ["bigode", "cavanhaque"] or id == state.barba:
					available.append(id)
	elif _page == "cabelo" and state.cabelo != "careca":
		var base: Array = cfg.cortes.get(state.cabelo, cfg.cortes.curto)
		if float(state.mm) >= 0.3:
			available.append(state.cabelo)
		for id in cfg.cortes:
			if id != state.cabelo and float(cfg.cortes[id][1]) <= float(base[1]) + float(state.mm):
				available.append(id)
	return available


func _label(id: String) -> String:
	if _page == "barba":
		return cfg.barbas[id][0]
	if id == state.cabelo:
		return "Raspar" if id == "raspado" else "Aparar pontas"
	return cfg.cortes[id][0]


func text_for() -> String:
	_tick()
	var place := _place()
	var lines := ["Higiene %d%%   ·   Convívio %d%%" % [roundi(state.higiene * 100), roundi(state.social * 100)]]
	var name_hair := String(cfg.cortes.get(state.cabelo, ["Sem cabelo"])[0])
	if state.cabelo == "raspado":
		name_hair = "Raspado"
	lines.append("%s   ·   +%.1f mm" % [name_hair, state.mm] if state.cabelo != "careca" else name_hair)
	if _bearded():
		lines.append("Barba   ·   %.1f mm" % state.barba_mm)
	if _page != "":
		var price := int(cfg.precos[_page]) if place == "salao" else 0
		lines.append("Salão   ·   R$ %d" % price if price else "Em casa   ·   Sem custo")
		lines.append("Só aparecem cortes que o comprimento permite.")
	elif place == "":
		lines.append("Use um espelho ou a pia do banheiro para se cuidar.")
	elif place == "salao":
		lines.append("Salão   ·   Cabelo R$ %d   ·   Barba R$ %d" % [cfg.precos.cabelo, cfg.precos.barba])
	else:
		if game.get("daily") and game.daily.metabolism.body.has("forca"):
			var body: Dictionary = game.daily.metabolism.body
			lines.append("%.1f kg  ·  Força %d  ·  Fôlego %d" % [body.peso, roundi(body.forca * 100), roundi(body.folego * 100)])
	if _page == "":
		if state.higiene < 0.35:
			lines.append("Suor acumulado. Tome um banho de %d min." % int(cfg.banho_min))
		elif state.social < 0.30:
			lines.append("Faz falta conversar. Que tal chamar alguém para um café?")
		elif int(state.ultimo_contato) == Clock.day() and not state.recado.is_empty():
			lines.append(state.recado)
		else:
			lines.append("Banho diário   ·   %d dias seguidos\nA partir do 3º dia, +4%% de energia." % int(state.sequencia))
	return "\n".join(lines)


func options() -> Array:
	if _page != "":
		var cuts := _cuts()
		var out := []
		if not cuts.is_empty():
			var id: String = cuts[_choice % cuts.size()]
			out.append(["aplicar", "%s  ·  %d min" % [_label(id), cfg.minutos[_page]]])
			if cuts.size() > 1:
				out.append(["proximo", "Próximo estilo  ·  %d/%d" % [_choice % cuts.size() + 1, cuts.size()]])
		out.append(["voltar", "Voltar aos cuidados"])
		return out
	var buttons := []
	if state.cabelo != "careca":
		buttons.append(["cabelo", "Cortar cabelo"])
	if _bearded():
		buttons.append(["barba", "Cuidar da barba"])
	buttons.append(["lavar", "Lavar rosto e escovar dentes"] if _place() == "pia" else ["gps", "Localizar salão ou barbearia"])
	return buttons


func perform(id: String) -> String:
	_tick()
	if id == "voltar":
		begin()
		return ""
	if id == "proximo":
		_choice += 1
		return ""
	if id == "gps":
		return _route()
	var place := _place()
	if place == "":
		return "Aproxime-se de uma pia, espelho ou cadeira de salão disponível."
	if id == "lavar":
		if place != "pia":
			return "Vá até a pia do banheiro."
		if Clock.minutes - float(state.ultima_pia) < 120.0:
			return "Você já escovou os dentes há pouco."
		state.ultima_pia = Clock.minutes
		state.higiene = maxf(state.higiene, minf(0.72, float(state.higiene) + 0.20))
		Clock.advance(cfg.minutos.lavar)
		return "Rosto lavado e dentes escovados."
	if id == "cabelo" or id == "barba":
		if id == "barba" and (not _bearded() or state.barba_mm < 0.3):
			return "O rosto está liso. Espere a barba crescer."
		if id == "cabelo" and (state.cabelo == "careca" or (state.cabelo == "raspado" and state.mm < 0.3)):
			return "Não há cabelo para cortar."
		_page = id
		_choice = 0
		return ""
	var cuts := _cuts()
	if id != "aplicar" or cuts.is_empty():
		return ""
	var style: String = cuts[_choice % cuts.size()]
	var length := float(cfg.barbas[style][1]) if _page == "barba" else 0.0
	if _page == "cabelo" and style == state.cabelo and state.mm < 0.3:
		return "As pontas já estão alinhadas."
	if _page == "barba" and style == Growth.beard_style(state.barba, state.barba_mm) and absf(length - state.barba_mm) < 0.1:
		return "A barba já está nesse comprimento."
	if place == "salao" and not game.household.move(-int(cfg.precos[_page]), "Salão de beleza"):
		return "Saldo insuficiente para o corte."
	if _page == "cabelo":
		state.mm = 0.0
		state.cabelo = style
	else:
		state.barba_mm = length
		state.barba = style
	state.ultimo_corte = Clock.minutes
	_sync()
	Clock.advance(cfg.minutos[_page])
	begin()
	return "Visual renovado."


func _route() -> String:
	var pos: Vector3 = game.player.global_position
	var dest := Vector3.INF
	var limit := float(cfg.raio)
	for b: Building in game.city.buildings:
		if not is_instance_valid(b) or ("barbearia" not in b.tags and "salao" not in b.tags):
			continue
		var d := Orders.distance(pos, b.entrance_world)
		if d < limit:
			limit = d
			dest = b.entrance_world
	if game.get("region") and game.get("interiors"):
		var desk := Orders.new()
		desk.game = game
		var region: RegionSim = game.region
		for bd: Dictionary in region.data.nearby_buildings(pos, limit, 96.0):
			if bd.kind != WorldCell.K_COMERCIO or Vector2(float(bd.x) - pos.x, float(bd.z) - pos.z).length() > limit + float(bd.d):
				continue
			if desk._shop_type(bd) not in ["salao", "barbearia"]:
				continue
			var door := CivicService._door(region.data, bd)
			var d := Orders.distance(pos, door)
			if d < limit and not region.data.is_water(door.x, door.z):
				limit = d
				dest = door
	if not dest.is_finite():
		return "Nenhum salão perto. Use o espelho de casa."
	game.hud.set_waypoint(dest)
	return "Salão no GPS   ·   %d m" % roundi(limit)
