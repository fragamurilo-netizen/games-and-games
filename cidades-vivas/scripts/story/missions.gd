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
var current_id := 0
var stage := "ir"                 # ir, falar, escolha, feita
var done: Array[int] = []
var choices: Dictionary = {}      # id da missão -> id da opção
var final_id := ""
var _actor: Node3D
var _nodes: Dictionary = {}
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
	if current_id == 0 and not order.is_empty():
		start(order[0])


func start(id: int) -> void:
	if not by_id.has(id):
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
	var base: Vector3 = CITIES.get(String(row.get("cidade", "")), Vector3.ZERO)
	var spin := float(current_id) * 2.399
	return base + Vector3(cos(spin) * 36.0, 0, sin(spin) * 36.0)


func _process(_delta: float) -> void:
	if game == null or game.player == null or current_id == 0 or stage == "feita":
		return
	# O marcador é uma coordenada do mapa. Nas serras o chão fica centenas de metros acima do mar.
	var delta: Vector3 = game.player.global_position - marker()
	var distance_sq := delta.x * delta.x + delta.z * delta.z
	if stage == "ir" and distance_sq < 28.0 * 28.0:
		stage = "escolha" if current().get("escolha", false) else "falar"
		if game.hud:
			var who := String(current().get("quem", ""))
			var msg := "E  Continuar" if who == "—" else "E  Falar com %s" % who
			game.hud.toast("Escolha no celular." if stage == "escolha" else msg, "missao")
			if stage == "escolha":
				_show_line()
	if stage == "ir":
		return
	if distance_sq > 48.0 * 48.0:
		if _actor != null or stage == "falar":
			_clear_encounter()
		if stage == "falar":
			stage = "ir"
		return
	if _actor == null and distance_sq < 28.0 * 28.0 and game.hud:
		var node: Dictionary = _nodes.get("m%d" % current_id, {})
		var speaker := String(node.get("speaker", ""))
		if speaker == "" or speaker == "protagonista":
			return
		var looks: Dictionary = DB.characters.get(speaker, {}).get("aparencia", {})
		if not looks.is_empty():
			var actor := ACTOR.new()
			actor.setup(game.player, game.hud.dialogue, speaker, looks)
			add_child(actor)
			_actor = actor


func _clear_encounter() -> void:
	if is_instance_valid(_actor):
		_actor.queue_free()
	_actor = null
	if game and game.hud and game.hud.dialogue and game.hud.dialogue.finished.is_connected(_after_line):
		game.hud.dialogue.finished.disconnect(_after_line)


func talk() -> String:
	if stage != "falar":
		return ""
	var node: Dictionary = _nodes.get("m%d" % current_id, {})
	var line := String(node.get("line", current().get("resumo", "")))
	if not _show_line():
		_finish("")
	elif not game.hud.dialogue.finished.is_connected(_after_line):
		game.hud.dialogue.finished.connect(_after_line, CONNECT_ONE_SHOT)
	return line


func _show_line() -> bool:
	if game == null or game.hud == null or game.hud.dialogue == null:
		return false
	var node: Dictionary = _nodes.get("m%d" % current_id, {})
	var speaker := String(node.get("speaker", ""))
	var line := String(node.get("line", ""))
	if speaker == "" or line == "":
		return false
	return game.hud.dialogue.show_line(speaker, line, String(current().get("expressao", "neutra")))


func _after_line() -> void:
	if stage == "falar":
		_finish("")


func choose(option_id: String) -> bool:
	var row := current()
	if stage != "escolha":
		return false
	for op in row.get("opcoes", []):
		if String(op["id"]) == option_id:
			choices[current_id] = option_id
			if current_id == 55:
				final_id = option_id
			_finish(option_id)
			return true
	return false


func _finish(option_id: String) -> void:
	var row := current()
	if not current_id in done:
		done.append(current_id)
	var pay := int(row.get("recompensa", 0))
	if game:
		Game.add_money(pay)
		if game.hud:
			game.hud.toast("Missão concluída. +R$ %d" % pay, "dinheiro")
		if game.phone:
			game.phone.notify("%s" % row["nome"], "Concluída.")
		var som := game.get_node_or_null("SomDaCidade")
		if som and som.has_method("ui_blip"):
			som.ui_blip()
	_clear_encounter()
	stage = "feita"
	var nxt := int(row.get("proxima", 0))
	if nxt > 0:
		start(nxt)
	elif game and game.hud:
		game.hud.toast("Maré Alta · final: %s" % (final_id if final_id != "" else "mundo aberto"), "missao")


func snapshot() -> Dictionary:
	return {"atual": current_id, "etapa": stage, "feitas": done.duplicate(), "escolhas": choices.duplicate(), "final": final_id}


func restore(data: Dictionary) -> void:
	_clear_encounter()
	current_id = int(data.get("atual", current_id))
	stage = String(data.get("etapa", stage))
	done.clear()
	for id in data.get("feitas", []):
		done.append(int(id))
	choices = (data.get("escolhas", {}) as Dictionary).duplicate()
	final_id = String(data.get("final", ""))
	_mark()


func _mark() -> void:
	if game and game.hud and current_id > 0:
		game.hud.set_waypoint(marker())
