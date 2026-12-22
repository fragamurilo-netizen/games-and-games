class_name Minigames
extends Node
## Os minijogos do cap. 15. Cada um tem habilidade que sobe com o uso, aposta e prêmio.
## Surf, skate, bicicleta, pesca e cavalo continuam no mundo; aqui também dá para treinar
## qualquer um da lista, com a mesma conta de acerto.

var game: Node
var skill: Dictionary = {}


func setup(g: Node) -> void:
	game = g


func all() -> Array:
	return DB.minigames.get("jogos", [])


func play(id: String, quality: float) -> Dictionary:
	## quality 0..1: quanto o jogador acertou a janela. Devolve pontuação, dinheiro e texto.
	var row := _row(id)
	if row.is_empty():
		return {"ok": false, "texto": "Não existe esse jogo."}
	var have := float(skill.get(id, 0.0))
	var hit := clampf(quality, 0.0, 1.0)
	var score := int(round(hit * (70.0 + have * 30.0)))
	var won := score >= 55
	var money := 0
	var bet := int(row.get("aposta", 0))
	if bet > 0:
		if Game.money < bet:
			return {"ok": false, "texto": "Falta dinheiro para a aposta de R$ %d." % bet}
		Game.add_money(-bet)
	if won:
		money = int(row.get("premio", 40)) + int(have * 30.0)
		Game.add_money(money)
		skill[id] = minf(have + 0.08 + hit * 0.05, 1.0)
	else:
		skill[id] = maxf(have - 0.02, 0.0)
	var where := _world_hint(id)
	return {"ok": true, "id": id, "nome": row["nome"], "pontos": score, "ganhou": won, "dinheiro": money - bet, "texto": where, "habilidade": float(skill[id])}


func _row(id: String) -> Dictionary:
	for row in all():
		if String(row["id"]) == id:
			return row
	return {}


func _world_hint(id: String) -> String:
	match id:
		"surf", "bodyboard", "stand_up":
			return "No mar o controle é o de verdade: prancha no posto, remar e levantar."
		"skate":
			return "O skate da porta de casa usa a pista e o corrimão."
		"ciclismo", "patins":
			return "A bicicleta da porta pedala de verdade."
		"pesca_de_linha", "pesca_esportiva", "pesca_de_rede":
			return "No píer a vara é o minijogo de fisgar."
		"montaria", "cavalgada":
			return "O cavalo do piquete se monta com o assobio."
		_:
			return ""


func snapshot() -> Dictionary:
	return skill.duplicate()


func restore(data: Dictionary) -> void:
	skill = data.duplicate()
