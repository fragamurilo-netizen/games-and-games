extends RefCounted
## Índice criado ao abrir a fita. Funciona com registros anteriores à leitura
## da defesa. O próximo lance serve apenas como destino de navegação.
const Defense := preload("res://scripts/systems/defense_read.gd")
const TARGETS := ["head", "body", "legs", "queda"]
# Colunas por lado. Cada par conta acertos e tentativas até o lance inclusive.
var totals := {}
var insights := {}
var moments: Array[int] = []
var decisions: Array[int] = []


func _init(beats: Array) -> void:
	var round_no := -1
	var books := [Defense.new(), Defense.new()]
	var samples := [[], []]
	var last_shot := [-1, -1]
	var last_strike := -1
	var replies := {}
	var last_frame := [{}, {}]
	var rows := [Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO]
	var count := [rows.duplicate(), rows.duplicate()]
	for j in beats.size():
		var d: Dictionary = beats[j]
		if d.r != round_no:
			round_no = d.r
			last_strike = -1
			replies.clear()
			for i in 2:
				books[i].reset()
				samples[i].clear()
				last_frame[i] = {}
				last_shot[i] = -1
				count[i] = rows.duplicate()
		var side := int(d.side)
		if side not in [0, 1]:
			continue
		var marked := d.has("read")
		if d.type == "queda":
			var landed := bool(d.get("ok", false))
			count[side][3] += Vector2i(int(landed), 1)
			if not landed and last_shot[side] >= 0 and marked:
				insights[j] = {"key":"stuffed", "origin":last_shot[side], "applied":false}
				moments.append(j)
			last_shot[side] = -1 if landed else j
		elif d.type in ["golpe", "gnp"]:
			var line := TARGETS.find(d.get("z", ""))
			if line in [0, 1, 2]:
				count[side][line] += Vector2i(int(d.get("hit", false)), 1)
			if d.get("ctr", false) and d.get("hit", false) and last_strike >= 0:
				# Uma resposta deve ter vindo na mesma troca, imediatamente
				# depois do golpe defendido. Não associar trocas distintas.
				var previous: Dictionary = beats[last_strike]
				if previous.side != side and previous.t == d.t and previous.has("def"):
					replies[last_strike] = j
			last_strike = j
			if d.type == "golpe" and d.pos == "solto" and not d.get("ctr", false):
				var book: Defense = books[side]
				var samples_i: Array = samples[side]
				book.refresh(d.t)
				# A escola escolheu a combinação inteira antes do primeiro
				# soco. Não usar a defesa do primeiro para justificar o segundo.
				var info: Dictionary = d.get("read", {})
				var linked := int(info.get("step", 0)) > 0
				var snap: Array = info.get("reaction", [])
				var applied := not snap.is_empty()
				if not linked:
					last_frame[side] = {}
					if not book.key.is_empty() and (not applied or snap == book.snapshot()):
						for k in range(samples_i.size()-1, -1, -1):
							var prior: Dictionary = beats[samples_i[k]]
							if d.t - prior.t > Defense.AGE:
								break
							if Defense.response(prior.get("z", ""), prior.get("def", "")) != book.key:
								continue
							if last_frame[side].is_empty():
								last_frame[side] = {"key":book.key, "count":book.matches, "n":book.attempts,
									"origin":samples_i[k], "applied":applied}
							if replies.has(samples_i[k]):
								last_frame[side]["reply"] = replies[samples_i[k]]
								last_frame[side]["origin"] = samples_i[k]
								break
				if not last_frame[side].is_empty() and marked:
					insights[j] = last_frame[side]
					if not linked:
						moments.append(j)
						if applied:
							decisions.append(j)
				book.observe(d.get("z",""), d.get("def",""), d.t)
				samples_i.append(j)
				if samples_i.size() > Defense.WINDOW:
					samples_i.pop_front()
		if marked:
			totals[j] = count.duplicate(true)
