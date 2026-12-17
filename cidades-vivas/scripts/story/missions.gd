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


func setup(g: Node) -> void:
	game = g
	by_id.clear()
	order.clear()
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
	current_id = id
	var row: Dictionary = by_id[id]
	stage = "escolha" if row.get("escolha", false) else "ir"
	if row.get("escolha", false):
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
	if stage == "ir" and game.player.global_position.distance_to(marker()) < 28.0:
		stage = "escolha" if current().get("escolha", false) else "falar"
		if game.hud:
			var msg := "Escolha no celular." if stage == "escolha" else "E  Falar com %s" % String(current().get("quem", "alguém"))
			game.hud.toast(msg, "missao")
			_show_line()


func talk() -> String:
	if stage != "falar":
		return ""
	var node: Dictionary = DialogueGraph.build().get("nodes", {}).get("m%d" % current_id, {})
	var line := String(node.get("line", current().get("resumo", "")))
	if not _show_line():
		_finish("")
	else:
		game.hud.dialogue.finished.connect(_after_line, CONNECT_ONE_SHOT)
	return line


func _show_line() -> bool:
	if game == null or game.hud == null or game.hud.dialogue == null:
		return false
	var node: Dictionary = DialogueGraph.build().get("nodes", {}).get("m%d" % current_id, {})
	var speaker := String(node.get("speaker", ""))
	var line := String(node.get("line", ""))
	if speaker == "" or line == "":
		return false
	return game.hud.dialogue.show_line(speaker, line, "neutra")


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
	stage = "feita"
	var nxt := int(row.get("proxima", 0))
	if nxt > 0:
		start(nxt)
	elif game and game.hud:
		game.hud.toast("Maré Alta · final: %s" % (final_id if final_id != "" else "mundo aberto"), "missao")


func snapshot() -> Dictionary:
	return {"atual": current_id, "etapa": stage, "feitas": done.duplicate(), "escolhas": choices.duplicate(), "final": final_id}


func restore(data: Dictionary) -> void:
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
