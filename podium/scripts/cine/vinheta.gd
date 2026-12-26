class_name Vinheta
extends Hud
## O que a transmissão desenha por cima da imagem: vinheta de corte, selo de replay, abertura e nome do atleta.
## Usa as peças e as cores do Hud, então acompanha a identidade do jogo.

var dir: Diretor
var _bar := 0.0                    # faixas de cinema


func _init() -> void:
	super._init()
	remove_from_group("legendas")


func _process(dt: float) -> void:
	time += dt
	_bar = move_toward(_bar, 1.0 if dir.no_ar() else 0.0, dt * 3.0)
	var was := visible
	visible = dir.on() and (dir.no_ar() or dir._wipe >= 0.0 or _bar > 0.0)
	if visible or was:
		queue_redraw()


func _draw() -> void:
	W = size.x
	H = size.y
	if _bar > 0.0:
		var b := H * 0.062 * ease_out(_bar)
		draw_rect(Rect2(0, 0, W, b), Color.BLACK)
		draw_rect(Rect2(0, H - b, W, b), Color.BLACK)
	match dir.estado:
		"abre": _abre()
		"replay": _replay()
		"vencedor": _vencedor()
	if dir._wipe >= 0.0:
		_corte(dir._wipe / Diretor.FECHO)


func _in(t: float, a: float, d := 0.35) -> float:
	return ease_out(clampf((t - a) / d, 0, 1))


## Três degraus de pódio sobem, fecham a tela e saem por cima. u: 0 a 1 fechando, 1 a 2 abrindo.
func _corte(u: float) -> void:
	var cols := [TEAL, GOLD, CORAL, NAVY]
	for i in 4:
		var a := ease_out(clampf(u * 1.55 - i * 0.18, 0, 1))
		var z := ease_out(clampf((u - 1.0) * 1.55 - i * 0.14, 0, 1))
		# os degraus: o do meio é o mais alto
		for k in 3:
			var x0 := W * (k / 3.0) - (30.0 if k > 0 else 40.0)
			var x1 := W * ((k + 1) / 3.0) + (30.0 if k < 2 else 40.0)
			var lag: float = [0.10, 0.0, 0.18][k]
			var top := H * (1.0 - 1.12 * clampf(a * (1.0 + lag) - lag, 0, 1))
			var bot := H * (1.0 - 1.12 * clampf(z * (1.0 + lag) - lag, 0, 1)) + H * 0.06
			if bot - top > 1.0 and z < 1.0:
				draw_colored_polygon(PackedVector2Array([Vector2(x0 + 30, top), Vector2(x1 + 30, top), Vector2(x1 - 30, bot), Vector2(x0 - 30, bot)]), cols[i])
	var m := clampf(1.0 - absf(u - 1.0) * 3.2, 0, 1)
	if m > 0.0:
		var c := Vector2(W * 0.5, H * 0.5)
		for k: Array in [[-1, 0.55, TEAL], [0, 1.0, GOLD], [1, 0.36, CORAL]]:
			var hh := 150.0 * float(k[1]) * m
			slab(Rect2(c.x - 40 + int(k[0]) * 88, c.y + 75 - hh, 80, hh), Color(k[2], m), 10)


func _replay() -> void:
	var l := dir.legenda()
	if l.is_empty():
		return
	var y := H * 0.062 + 26.0
	var p := 0.75 + 0.25 * sin(time * 5.0)
	slab(Rect2(60, y, 226, 52), CORAL, 14)
	draw_colored_polygon(PackedVector2Array([Vector2(94, y + 26), Vector2(110, y + 15), Vector2(110, y + 37)]), Color(1, 1, 1, p))
	draw_colored_polygon(PackedVector2Array([Vector2(110, y + 26), Vector2(126, y + 15), Vector2(126, y + 37)]), Color(1, 1, 1, p))
	text(Vector2(140, y + 27), "REPLAY", 34, WHITE, "destaque", -1)
	if str(l[1]) != "":
		var w := text_w(l[1], 27, "texto_forte") + 116.0
		slab(Rect2(292, y, w, 52), Color(NAVY, 0.9), 14)
		flag(l[2], Rect2(316, y + 12, 38, 28))
		text(Vector2(368, y + 27), l[1], 27, WHITE, "texto_forte", -1)
	# régua do lance: onde está e o ritmo da câmera lenta
	var s: Dictionary = dir._shots[dir._shot]
	var u := (float(s["t"]) - float(s["t0"])) / maxf(0.01, float(s["t1"]) - float(s["t0"]))
	var r := Rect2(60, y + 60, 226, 5)
	draw_rect(r, Color(1, 1, 1, 0.28))
	draw_rect(Rect2(r.position, Vector2(r.size.x * u, 5)), GOLD)
	if dir._t > 0.7:
		_pula()


func _pula() -> void:
	var g := key_w("ok", 28.0)
	var tw := text_w("pular", 22, "texto_forte")
	var x := W - 70 - g - tw - 12
	var y := H - H * 0.062 - 34
	key(Vector2(x, y), "ok", 28.0)
	text(Vector2(x + g + 12, y), "pular", 22, WHITE, "texto_forte", -1, 5)


func _abre() -> void:
	var ev: Dictionary = dir.sport.ev
	var t := dir._t
	if t < 3.0:
		var out := 1.0 - _in(t, 2.65, 0.3)
		var a := _in(t, 0.35) * out
		var b := _in(t, 0.55) * out
		var y := H * 0.66
		if a > 0.01:
			var w := minf(W - 140.0, maxf(text_w(str(ev["prova"]).to_upper(), 84, "destaque") + 120.0, 420.0))
			slab(Rect2(70, y, w * a, 104), CORAL, 26)
			if a > 0.6:
				text(Vector2(124, y + 54), str(ev["prova"]).to_upper(), 84, Color(1, 1, 1, (a - 0.6) * 2.5), "destaque", -1, 0, w * a - 84)
		if b > 0.01:
			var s := "%s  ·  %s" % [str(ev["esporte"]).to_upper(), {"m": "MASCULINO", "f": "FEMININO", "x": "MISTO"}.get(str(ev.get("sexo", "")), "")]
			var w2 := text_w(s, 30, "texto_forte") + 90.0
			slab(Rect2(54, y + 108, w2 * b, 52), Color(NAVY, 0.92), 14)
			if b > 0.6:
				text(Vector2(96, y + 135), s, 30, Color(GOLD, (b - 0.6) * 2.5), "texto_forte", -1, 0, w2 * b - 60)
	else:
		_nome(dir.sport.P(), "", _in(t, 3.2))
	if t > 0.8:
		_pula()


func _vencedor() -> void:
	var w := dir.campeao()
	if w == null:
		return
	var place := dir._lugar(w) - 1
	var p: Dictionary = dir.sport.results[place]["p"] if place < dir.sport.results.size() else dir.sport.P()
	var r: Dictionary = dir.sport.results[place] if place < dir.sport.results.size() else {}
	_nome(p, str(r.get("txt", "")), _in(dir._t, 0.45), place)
	if dir._t > 0.7:
		_pula()


## Tarja com o nome: medalha ou país, atleta e marca.
func _nome(p: Dictionary, marca: String, a: float, place := -1) -> void:
	if a <= 0.01:
		return
	var n := str(p.get("time", "")) if p.has("time") else Person.full(p)
	var y := H * 0.745
	var w := minf(W - 190, maxf(text_w(n, 50, "destaque") + 190.0, 470.0))
	slab(Rect2(70, y, w * a, 78), Color(NAVY, 0.94), 20)
	slab(Rect2(58, y, 14, 78), [GOLD, SILVER, BRONZE][place] if place >= 0 and place < 3 else CORAL, 6)
	if a < 0.6:
		return
	var k := (a - 0.6) * 2.5
	flag(str(p["pais"]), Rect2(104, y + 19, 54, 40))
	text(Vector2(178, y + 41), n, 50, Color(1, 1, 1, k), "destaque", -1, 0, w * a - 134)
	var s := str(Person.country(p["pais"])["nome"])
	if place >= 0:
		s = ["Medalha de ouro", "Medalha de prata", "Medalha de bronze"][place] if place < 3 else "%dº lugar" % (place + 1)
		s += "  ·  " + marca if marca != "" and not marca in ["Ouro", "Prata", "Bronze"] else ""
	elif not p.has("time"):
		var tr: Array = Person.TRACO_TXT.get(str(p.get("traco", "")), Person.TRACO_TXT["calmo"])
		s += "   ·   " + str(tr[1 if p.get("sexo", "") == "f" else 0])
	var w2 := minf(W - 280, text_w(s, 26, "texto_forte") + 76.0)
	slab(Rect2(60, y + 82, w2 * a, 44), Color([GOLD, SILVER, BRONZE][place] if place >= 0 and place < 3 else CORAL, 0.97), 12)
	text(Vector2(92, y + 105), s, 26, Color(NAVY if place >= 0 and place < 3 else WHITE, k), "texto_forte", -1, 0, w2 * a - 52)
