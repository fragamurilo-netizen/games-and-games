class_name Gestos
extends RefCounted
## Gestos de esporte captados de atletas de verdade, no formato dos quadros-chave da marionete ([[tempo, {rig}], ...]).
## Servem onde servem Plays e Strokes: `Mover.act`, `Athlete.play_keys`, `Athlete.sample_keys`. O contato, o pé preso ao chão
## e o espelho continuam valendo. Gerados por tools/content/gerar_gestos.py; medidas para um quadril a 0,95 m.

const ARQUIVO := "res://assets/animacoes/gestos.json"

static var _k := {}


static func keys(nome: String) -> Array:
	if _k.is_empty():
		_le()
	return _k[nome]


static func _le() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ARQUIVO))
	for n: String in d:
		var saida := []
		for q: Array in d[n]:
			var r := {}
			for c: String in q[1]:
				var v: Array = q[1][c]
				r[c] = Vector3(v[0], v[1], v[2])
			saida.append([float(q[0]), r])
		_k[n] = saida


## O mesmo gesto na escala do atleta, para quem usa `play_keys` direto (o Mover já faz essa conta).
static func do_corpo(a: Athlete, nome: String) -> Array:
	return escala(a, keys(nome))


static func escala(a: Athlete, quadros: Array) -> Array:
	var s := a.hip_h / 0.95
	var saida := []
	for q: Array in quadros:
		var r: Dictionary = (q[1] as Dictionary).duplicate()
		for c: String in ["hip", "hl", "hr", "fl", "fr"]:
			if r.has(c):
				r[c] = (r[c] as Vector3) * s
		saida.append([q[0], r])
	return saida
