class_name Missions
extends Node
## Campanha Maré Alta: as 57 missões do cap. 30, em ordem, com ida ao lugar, conversa
## e as escolhas que mudam o final. O marcador vai para o GPS. O celular mostra a ficha.

const CITIES := {
	"Porto Aurora": Vector3(80, 0, -180),
	"Nova Paulânia": Vector3(5735, 0, -11299),
	"Serra Azul": Vector3(-7101, 0, -8470),
	"Ribeira do Norte": Vector3(-4746, 0, -32454),
	"Planalto Central": Vector3(1321, 0, -22276),
}

var game: Node
var by_id: Dictionary = {}
var order: Array[int] = []
var free_play := false
var current_id := 0
var stage := "ir"                 # ir, falar, escolha, aviso, despedida, feita, livre
var done: Array[int] = []
var choices: Dictionary = {}      # id da missão -> id da opção
var final_id := ""
var history := {}
var last_call := ""
var last_playable := -1.0
var _warning_seen := false
var _actor: Node3D
var _nodes: Dictionary = {}
var _director: Node
var _actors := {}
var _destination := Vector3.INF
var _cast_ready := false
var _entry_hint := false
const DIRECTOR := preload("res://scripts/story/cutscene.gd")
const ACTOR := preload("res://scripts/story/story_actor.gd")


func setup(g: Node) -> void:
	game = g
	by_id.clear()
	order.clear()
	_nodes = DialogueGraph.build()["nodes"]
	for row in DB.story.get("missoes", []):
		var id := int(row["id"])
		by_id[id] = row
		order.append(id)
	order.sort()
	var opts: Dictionary = game.get_meta("opcoes_inicio", {}) if game else {}
	free_play = bool(opts.get("vida_livre", false))
	if free_play:
		stage = "livre"
	elif opts.get("continuar", false):
		# A restauração vem no mesmo quadro. Só anuncia a primeira missão quando
		# o arquivo não pôde ser restaurado, sem marcar uma rota transitória.
		_start_if_needed.call_deferred()
	else:
		_start_if_needed()


func _start_if_needed() -> void:
	if not free_play and current_id == 0 and not order.is_empty():
		start(order[0])


func start(id: int) -> void:
	if free_play or not by_id.has(id):
		return
	_clear_encounter()
	current_id = id
	var row: Dictionary = by_id[id]
	stage = "ir"
	_mark()
	if game and game.hud:
		game.hud.toast("Missão %d · %s" % [id, row["nome"]], "missao")


func current() -> Dictionary:
	return by_id.get(current_id, {})


func blurb() -> String:
	var row := current()
	if row.is_empty():
		return "Nenhuma missão agora."
	return "%d. %s — %s" % [current_id, row["nome"], row["resumo"]]


func marker() -> Vector3:
	var row := current()
	if row.is_empty():
		return Vector3.INF
	if row.has("destino") and game and "city" in game and game.city:
		var dest: Dictionary = row.destino
		if dest.has("bairro") and game.costa:
			var data: WorldData = game.costa.data
			for district: Dictionary in data.districts:
				if district.nome == dest.bairro and district.cidade == row.cidade:
					# No bairro do roteiro, procura o exterior mais perto do ponto.
					# Edifícios e rios mudam de posição quando o mapa é gerado de novo.
					return data.safe_stand(district.c[0], district.c[1])
		if dest.has("balsa") and game.costa:
			for crossing: Dictionary in game.costa.data.meta.balsas:
				if crossing.nome == dest.balsa:
					return game.costa.data.safe_stand(crossing.de[0], crossing.de[1])
		if dest.has("area") and game.costa:
			for area: Dictionary in game.costa.data.meta.areas:
				if area.tipo == dest.area and game.costa.data.districts[int(area.bairro)].cidade == row.cidade:
					var edge := float(area.d) * 0.5 - 6.0
					return Vector3(area.c[0], 0, area.c[1]) + Vector3.BACK.rotated(Vector3.UP, area.rot) * edge
		if dest.has("marco") and game.costa:
			for site: Dictionary in game.costa.data.wilds.marcos:
				if site.nome == dest.marco:
					return Vector3(site.x, site.get("y", 0.0), site.z)
		if dest.has("casa") and game.sim:
			var home: Building = game.city.index.building(int(game.sim.player_home.get("bid", -1)))
			if home:
				return home.entrance_world
		if dest.has("predio"):
			for b: Building in game.city.buildings:
				if b.lot.get("predio", "") == dest.predio and b.lot.get("nome", "") == dest.get("nome", ""):
					return b.entrance_world
		if dest.has("ponto"):
			return Vector3(dest.ponto[0], 0.0, dest.ponto[1])
	var base: Vector3 = CITIES.get(String(row.get("cidade", "")), Vector3.ZERO)
	var spin := float(current_id) * 2.399
	return base + Vector3(cos(spin) * 36.0, 0, sin(spin) * 36.0)


## A tecla da cena também abre portas. No apartamento, só pode assumir
## a interação depois que o jogador atravessar a soleira da unidade certa.
func _at_home(pos: Vector3) -> bool:
	if not "sim" in game or not game.sim or game.sim.player_home.is_empty():
		return true
	var home: Dictionary = game.sim.player_home
	var b: Building = game.city.index.building(int(home.bid))
	if not b:
		return true
	var info := b.locate(pos + Vector3.UP * 0.3)
	return info.inside and info.unit == home.unit


func _process(_delta: float) -> void:
	if free_play or game == null or game.player == null or current_id == 0 or stage == "feita":
		return
	var delta: Vector3 = game.player.global_position - _destination
	var distance_sq := delta.x * delta.x + delta.z * delta.z
	if distance_sq < 48.0 * 48.0:
		var dest: Dictionary = current().destino
		if dest.has("entrar") and not _at_home(game.player.global_position):
			if _cast_ready:
				_clear_encounter()
			stage = "ir"
			if distance_sq < 16.0 * 16.0 and not _entry_hint and game.hud:
				game.hud.toast(dest.entrar, "missao")
				_entry_hint = true
			return
	if stage == "ir" and distance_sq < 28.0 * 28.0:
		stage = "escolha" if current().get("escolha", false) else "falar"
		if game.hud:
			game.hud.toast("E   Conversar   ·   J   Decidir pela Agenda" if stage == "escolha" else "E   %s" % current().nome, "missao")
	if stage == "ir":
		return
	if distance_sq > 48.0 * 48.0:
		if not _actors.is_empty():
			_clear_encounter()
		if stage == "falar":
			stage = "ir"
		return
	if not _cast_ready and distance_sq < 28.0 * 28.0 and game.hud:
		_cast()


func _cast() -> void:
	_cast_ready = true
	for line: Dictionary in current().cena + current().get("saida", []):
		var speaker: String = line.ator
		if speaker == "protagonista" or line.get("remota", false) or _actors.has(speaker):
			continue
		var looks: Dictionary = DB.characters.get(speaker, {}).get("aparencia", {})
		if looks.is_empty():
			continue
		var actor := ACTOR.new()
		actor.setup(game.player, game.hud.dialogue, speaker, looks, _actors.size())
		_actors[speaker] = actor
		add_child(actor)
		if _actor == null:
			_actor = actor


func _clear_encounter() -> void:
	if is_instance_valid(_director):
		_director.close()
		_director.queue_free()
	_director = null
	for actor: Node3D in _actors.values():
		actor.queue_free()
	_actors.clear()
	_cast_ready = false
	_actor = null
	if game and game.hud and game.hud.dialogue and game.hud.dialogue.finished.is_connected(_after_line):
		game.hud.dialogue.finished.disconnect(_after_line)


func talk() -> String:
	if stage not in ["falar", "escolha", "aviso"] or _director:
		return ""
	var row: Dictionary = DB.story.encerramento.cobranca if stage == "aviso" else current()
	var first := String(row.get("chave", "m%d" % current_id))
	var node: Dictionary = _nodes[first]
	var line := String(node.line)
	if game and game.hud and game.hud.dialogue:
		var box: DialogueBox = game.hud.dialogue
		if box.visible or get_tree().paused:
			return ""
		if "camera" in game and game.camera and game.player:
			if current().destino.has("entrar") and not _at_home(game.player.global_position):
				return ""
			var delta: Vector3 = game.player.global_position - _destination
			if delta.x * delta.x + delta.z * delta.z > 48.0 * 48.0 or game.player.swim.state >= Swimmer.SWIM:
				return ""
			if not _cast_ready:
				_cast()
			_show_scene(row)
		else:
			# Leitores de retratos podem exibir uma fala sem criar o mapa e a câmera.
			box.show_line(node.speaker, line, node.expr)
			box.finished.connect(_after_line, CONNECT_ONE_SHOT)
	else:
		_after_line()
	return line


func _scene_done(option_id: String, canceled: bool) -> void:
	if canceled:
		_warning_seen = false
		_director.queue_free()
		_director = null
		if stage == "aviso" and game and game.hud:
			game.hud.toast("E   " + String(DB.story.encerramento.cobranca.nome), "missao")
	elif stage == "aviso":
		_settle(option_id)
	elif stage == "despedida":
		_return_to_life()
	elif option_id.is_empty():
		_after_line()
	else:
		choose(option_id)


func _after_line() -> void:
	if stage == "falar":
		_finish("")


func choose(option_id: String) -> bool:
	if stage not in ["falar", "escolha"] or current_id in done:
		return false
	for op: Dictionary in current().get("opcoes", []):
		if op.id == option_id and DialogueGraph.available(op, choices):
			choices[current_id] = option_id
			if current_id == 55:
				final_id = "" if option_id == "cobrar" else option_id
			_finish(op.registro)
			return true
	return false


func _finish(message: String) -> void:
	var row := current()
	if current_id in done:
		return
	done.append(current_id)
	var pay := int(row.get("recompensa", 0))
	if game:
		Game.add_money(pay)
		if game.hud:
			game.hud.toast("Missão concluída. +R$ %d" % pay, "dinheiro")
		if game.phone:
			game.phone.notify(row.nome, message if message != "" else "Concluída.")
		var som := game.get_node_or_null("SomDaCidade")
		if som and som.has_method("ui_blip"):
			som.ui_blip()
	if _pending_collection() and _can_collect():
		stage = "aviso"
		if game and "camera" in game and game.camera:
			_show_scene(DB.story.encerramento.cobranca)
		return
	_clear_encounter()
	stage = "feita"
	if current_id == 57:
		_remember()
	var nxt := int(row.get("proxima", 0))
	if nxt > 0:
		start(nxt)
	elif game and game.hud:
		game.hud.toast("Maré Alta   ·   %s" % DB.story.desfechos.get(final_id, "Mundo aberto"), "missao")


## O caderno e a comanda ocupam seus próprios registros (55 e 56). A
## resposta à ameaça é independente, inclusive ao sair e retomar a cena.
func _can_collect() -> bool:
	for option: Dictionary in by_id[55].opcoes:
		if option.id == "cobrar":
			return DialogueGraph.available(option, choices)
	return false


func _pending_collection() -> bool:
	return current_id == 56 and 56 in done and choices.get(55) == "cobrar" and choices.has(56) and last_call == ""


func _warning_presented() -> void:
	if stage == "aviso" and _pending_collection():
		_warning_seen = true


func _settle(answer: String) -> void:
	if not _warning_seen or not _pending_collection() or not _can_collect():
		return
	if answer not in ["sair", "insistir"]:
		return
	_warning_seen = false
	last_call = answer
	if answer == "sair":
		final_id = "destruir"
		if game and game.phone:
			game.phone.notify(current().nome, DB.story.encerramento.cobranca.opcoes[0].registro)
		start(57)
		return
	# Toda a despedida corre com a árvore pausada. Não há teleporte,
	# morte física nem rebobinagem dos moradores ao devolver o controle.
	last_playable = Clock.minutes
	final_id = "morto"
	current_id = 57
	stage = "despedida"
	if game and "camera" in game and game.camera:
		_show_scene(DB.story.encerramento.despedida)
	else:
		_return_to_life()


func _show_scene(row: Dictionary) -> void:
	if _director:
		_director.close()
		_director.queue_free()
	_director = DIRECTOR.new()
	add_child(_director)
	_director.completed.connect(_scene_done)
	_director.warning_presented.connect(_warning_presented)
	_director.begin(game, row, _actors, _nodes, choices)


func _remember() -> void:
	if final_id == "" or history.has(final_id):
		return
	history[final_id] = {"data": Clock.date_label(), "hora": Clock.hhmm()}


func history_text() -> String:
	var labels: PackedStringArray = []
	for key: String in history:
		var entry: Dictionary = history[key]
		labels.append("%s   ·   %s   %s" % [DB.story.desfechos.get(key, key), entry.data, entry.hora])
	return "\n".join(labels)


func _return_to_life() -> void:
	if stage != "despedida" or last_call != "insistir":
		return
	if 57 not in done:
		done.append(57)
	_remember()
	_clear_encounter()
	current_id = 0
	stage = "livre"
	free_play = true
	if game and game.hud:
		if "waypoint" in game.hud and game.hud.waypoint == _destination:
			game.hud.set_waypoint(Vector3.INF)
		game.hud.toast("%s   ·   %s" % [DB.story.titulo, DB.story.desfechos[final_id]], "missao")
		game.hud.toast(DB.story.encerramento.despedida.memorial.retorno, "info")
	_destination = Vector3.INF


func snapshot() -> Dictionary:
	return {"vida_livre": free_play, "atual": current_id, "etapa": stage, "feitas": done.duplicate(), "escolhas": choices.duplicate(), "final": final_id,
		"historico": history.duplicate(true), "ultima_ligacao": last_call, "ultimo_instante": last_playable}


func restore(data: Dictionary) -> void:
	_clear_encounter()
	free_play = bool(data.get("vida_livre", false))
	current_id = 0 if free_play else int(data.get("atual", current_id))
	stage = "livre" if free_play else String(data.get("etapa", "ir"))
	if free_play and _destination.is_finite() and game and game.hud and "waypoint" in game.hud and game.hud.waypoint == _destination:
		game.hud.set_waypoint(Vector3.INF)
	done.clear()
	for id in data.get("feitas", []):
		done.append(int(id))
	# O JSON converte chaves numéricas em texto. O grafo consulta ids inteiros.
	choices.clear()
	for key in data.get("escolhas", {}):
		choices[int(key)] = String(data.escolhas[key])
	final_id = String(data.get("final", ""))
	last_playable = float(data.get("ultimo_instante", -1.0))
	last_call = String(data.get("ultima_ligacao", ""))
	history = (data.get("historico", {}) as Dictionary).duplicate(true)
	_warning_seen = false
	if stage == "despedida":
		_return_to_life()
	_mark()


func _mark() -> void:
	_entry_hint = false
	_destination = marker()
	if game and game.hud and current_id > 0 and stage != "feita":
		game.hud.set_waypoint(_destination)
