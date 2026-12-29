class_name Pentathlon
extends Sport
## Pentatlo moderno no formato de 2028: esgrima, natação, pista de obstáculos e corrida com tiro a laser.
## Cada etapa é uma prova inteira, uma depois da outra; as três primeiras valem pontos, e os pontos viram
## vantagem na largada da última. Quem cruza a chegada primeiro é o campeão.

const HANDICAP := 0.25             # segundos de vantagem por ponto na largada da corrida

var cur: Sport
var stage := 0
var first := 0
var pts: Array = []
var gain: Array = []
var mode := "etapa"                # etapa, placar, troca, fim
var mode_t := 0.0
var _rows: Array = []


func _stages() -> Array:
	var fem := str(ev.get("sexo", "m")) == "f"
	var pulse := "Toque {r}" if Rhythm.one_button() else "Alterne {left} {right}"
	return [
		{"nome": "Esgrima", "script": "fencing", "kit": "esgrima", "p": {"fases": 2, "toques": 10},
			"ajuda": ["{left}{right} controlam a distância: ela decide tudo.", "{a} afundo, {x} flecha para longe.", "{b} para a lâmina na hora do ataque. Depois da parada, responda logo com {a}."]},
		{"nome": "Natação, 200 m livre", "script": "swim", "kit": "natacao", "p": {"nados": ["livre", "livre", "livre", "livre"], "vel": 1.54 if fem else 1.70, "faixa": [138.0, 128.0] if fem else [125.0, 116.0]},
			"ajuda": ["{a} salta no sinal e sobe na hora certa.", pulse + " nas braçadas e use {up} para respirar.", "{a} na virada e no toque."]},
		{"nome": "Pista de obstáculos", "script": "obstacle", "kit": "atletismo", "p": {},
			"ajuda": [pulse + " para correr.", "{a} passa os muros e a rampa quando o anel fechar.", "Nas barras, uma mão de cada vez. Na trave, segure o equilíbrio."]},
		{"nome": "Corrida com tiro a laser", "script": "laser_run", "kit": "atletismo", "p": {},
			"ajuda": ["A largada é escalonada: cada ponto de vantagem vale um quarto de segundo.", "{up}{down} regulam o ritmo e {a} arranca.", "No estande, {a} dispara quando a mira passar pelo alvo: cinco acertos para sair."]},
	]


func setup(p_ev: Dictionary, p_people: Array, p_hud: Hud, sd := 0) -> void:
	super.setup(p_ev, p_people, p_hud, sd)
	cine.cala = true               # cada etapa tem a sua própria transmissão
	for i in people.size():
		pts.append(0)
		gain.append(0)
	# conferência: ETAPA=2 começa pela terceira etapa, com pontos de mentira nas anteriores
	first = clampi(int(OS.get_environment("ETAPA")), 0, 3) if OS.has_environment("ETAPA") else 0
	stage = first
	if first > 0:
		for i in people.size():
			pts[i] = 250 * first - rng.randi() % (30 * first)
	_make()


func _make() -> void:
	var s: Dictionary = _stages()[stage]
	var e := {"id": "%s_%d" % [ev["id"], stage], "esporte": ev["esporte"], "prova": s["nome"], "sexo": ev["sexo"], "script": s["script"], "kit": s["kit"],
		"corpo": ev.get("corpo", "leve"), "forte": ev.get("forte", ""), "n": people.size(), "p": (s["p"] as Dictionary).duplicate(true), "un": "", "menor": true, "ajuda": s["ajuda"]}
	if str(s["script"]) == "laser_run":
		var best := 0
		for v: int in pts:
			best = maxi(best, v)
		var late: Array = []
		for v: int in pts:
			late.append((best - v) * HANDICAP)
		e["p"]["atraso"] = late
	cur = (load("res://scripts/sports/%s.gd" % s["script"]) as Script).new()
	cur.dif = dif
	add_child(cur)
	cur.setup(e, people, hud, int(rng.randi() % 100000) + 1)
	if e["script"] in ["swim", "laser_run"]:
		# A mesma reserva de esforço na piscina e na corrida com tiro.
		cur._preferences = _preferences.duplicate()
	cur.finished.connect(_stage_done)
	if cam != null and is_instance_valid(cam):
		cam.queue_free()
	cam = cur.cam


func specs() -> Array:
	return cur.specs()


func build() -> void:
	cur.build()


func _stage_done(rows: Array) -> void:
	_rows = rows
	var n := rows.size()
	for i in people.size():
		gain[i] = 0
	match str(_stages()[stage]["script"]):
		"fencing":
			for k in n:
				gain[index_of(rows[k]["p"])] = 250 - 10 * k
		"swim":
			var ref := 0.5 * (float(cur.ev["p"]["faixa"][0]) + float(cur.ev["p"]["faixa"][1]))
			for r: Dictionary in rows:
				gain[index_of(r["p"])] = clampi(250 + int(round((ref - float(r["valor"])) * 2.0)), 150, 320)
		"obstacle":
			for r: Dictionary in rows:
				gain[index_of(r["p"])] = clampi(250 + int(round((20.0 - float(r["valor"])) * 3.0)), 150, 300)
		_:
			# a corrida fecha a prova: a ordem de chegada é a classificação final
			mode = "fim"
			for r: Dictionary in rows:
				if r["p"].get("eu",false):
					report.stage_totals.append([str(_stages()[stage]["nome"]),str(r["txt"])])
			var out: Array = []
			for r: Dictionary in rows:
				out.append({"p": r["p"], "valor": r["valor"], "txt": r["txt"]})
			finish(out, 0.8)
			return
	for i in people.size():
		pts[i] += int(gain[i])
	report.stage_totals.append([str(_stages()[stage]["nome"]), "%d pontos" % int(gain[me])])
	note("etapa %d: eu +%d (%s), pontos %s" % [stage + 1, int(gain[me]), str(rows[0]["txt"]), str(pts)])
	mode = "placar"
	mode_t = 0.0
	Sfx.stop_loops()


func _order() -> Array:
	var o := range(people.size())
	o.sort_custom(func(a: int, b: int) -> bool: return int(pts[a]) > int(pts[b]))
	return o


func step(dt: float) -> void:
	pt += dt
	mode_t += dt
	match mode:
		"placar":
			cur.step(dt)
			if (mode_t > 0.8 and (Ctl.hit("a") or Ctl.hit("ok"))) or (Ctl.bot_on and mode_t > 0.5) or mode_t > 25.0:
				mode = "troca"
				mode_t = 0.0
				Sfx.play("ui_ok")
		"troca":
			# um quadro com o aviso na tela, depois a montagem da próxima etapa
			if mode_t > 0.05:
				remove_child(cur)
				cur.queue_free()
				stage += 1
				_make()
				cur.build()
				mode = "etapa"
				mode_t = 0.0
				Ctl.clear()
		_:
			if cur.ev["script"] in ["swim", "laser_run"]:
				cur.game_plan = game_plan
			cur.step(dt)
	if phase == "fim":
		_after(dt)
	elif stage == first and cur.phase == "intro":
		phase = "intro"
		destaque = cur.destaque
		destaque_cam = cur.destaque_cam
	else:
		if phase == "intro":
			pt = 0.0
		phase = "play"
		t += dt
	hype = cur.hype


func no_ar() -> bool:
	return cur != null and is_instance_valid(cur) and cur.cine.no_ar()


func help() -> Array:
	return ev.get("ajuda", [])


func _chase() -> Array:
	return []


func _hud(h: Hud) -> void:
	if mode == "troca":
		h.rect(Rect2(0, 0, h.W, h.H), Color(Hud.NAVY, 0.92), 0)
		h.text(Vector2(h.W * 0.5, h.H * 0.5 - 20), "PRÓXIMA ETAPA", 30, Hud.GOLD, "texto_forte")
		h.text(Vector2(h.W * 0.5, h.H * 0.5 + 30), str(_stages()[mini(stage + 1, 3)]["nome"]).to_upper(), 54, Hud.WHITE, "destaque")
		return
	cur._hud(h)
	var st: Array = _stages()
	if mode == "placar":
		_board(h)
		return
	if mode == "fim":
		return
	# faixa do pentatlo: etapa e pontos do jogador
	var o := _order()
	var txt := "PENTATLO · etapa %d de 4 · %s" % [stage + 1, st[stage]["nome"]]
	if stage > 0:
		txt += " · você: %d pts, %dº" % [int(pts[me]), o.find(me) + 1]
	var w := h.text_w(txt, 20, "texto_forte") + 44.0
	h.slab(Rect2(48, h.H - 96, w, 34), Color(Hud.NAVY2, 0.92), 10)
	h.text(Vector2(48 + w * 0.5, h.H - 79), txt, 20, Hud.WHITE, "texto_forte")
	if cur.phase == "intro" and stage > first:
		# cartão da etapa: o do jogo só aparece na primeira
		var x := h.W * 0.5 - 430.0
		var y := h.H * 0.5 - 150.0
		h.slab(Rect2(x, y, 860, 84), Color(Hud.CORAL, 0.96), 18)
		h.text(Vector2(h.W * 0.5, y + 28), "ETAPA %d DE 4" % (stage + 1), 22, Hud.WHITE, "texto_forte")
		h.text(Vector2(h.W * 0.5, y + 60), str(st[stage]["nome"]).to_upper(), 38, Hud.WHITE, "destaque")
		h.rect(Rect2(x, y + 88, 860, 190), Color(Hud.NAVY, 0.92), 10)
		var yy := y + 122.0
		for line: String in st[stage]["ajuda"]:
			h.hint(line, yy, 24)
			yy += 44.0
		h.hint("{ok} começar", y + 300.0, 28)


func _board(h: Hud) -> void:
	var st: Array = _stages()
	var o := _order()
	var x := h.W * 0.5 - 380.0
	var y := 150.0
	h.rect(Rect2(0, 0, h.W, h.H), Color(0, 0, 0, 0.45), 0)
	h.slab(Rect2(x, y, 760, 70), Color(Hud.CORAL, 0.96), 18)
	h.text(Vector2(h.W * 0.5, y + 24), "PENTATLO MODERNO · depois de %d de 4 etapas" % (stage + 1), 20, Hud.WHITE, "texto_forte")
	h.text(Vector2(h.W * 0.5, y + 52), str(st[stage]["nome"]).to_upper(), 30, Hud.WHITE, "destaque")
	var best := int(pts[o[0]])
	for k in o.size():
		var i: int = o[k]
		var yy := y + 80.0 + k * 50.0
		h.rect(Rect2(x, yy, 760, 46), Color(Hud.NAVY2 if i == me else Hud.NAVY, 0.94), 6)
		h.text(Vector2(x + 30, yy + 23), str(k + 1), 26, Hud.GOLD if k < 3 else Hud.WHITE, "numero")
		h.flag(str(people[i]["pais"]), Rect2(x + 58, yy + 10, 40, 26))
		h.text(Vector2(x + 112, yy + 23), Person.full(people[i]), 24, Hud.GOLD if i == me else Hud.WHITE, "texto_forte", -1)
		h.text(Vector2(x + 500, yy + 23), "+%d" % int(gain[i]), 22, Hud.TEAL, "numero")
		h.text(Vector2(x + 600, yy + 23), "%d" % int(pts[i]), 26, Hud.WHITE, "numero")
		if stage == 2:
			h.text(Vector2(x + 700, yy + 23), "larga" if int(pts[i]) == best else "+%s s" % Sport.num((best - int(pts[i])) * HANDICAP, 1), 20, Hud.WHITE, "texto")
	h.hint("{ok} próxima etapa: " + str(st[mini(stage + 1, 3)]["nome"]), y + 100.0 + o.size() * 50.0, 26)
