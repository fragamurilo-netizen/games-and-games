extends RefCounted
## Cartão da transmissão. Compara os dois atletas pelos mesmos fundamentos
## da prova. A imagem de fundo continua mostrando o adversário escolhido.


static func opponent(ps: Array, current: int) -> int:
	if current >= 0 and current < ps.size() and not ps[current].get("eu", false):
		return current
	var pick := -1
	for i in ps.size():
		if ps[i].get("eu", false):
			continue
		if pick == -1 or float(ps[i]["forca"]) > float(ps[pick]["forca"]):
			pick = i
	return pick


static func rows(mine: Dictionary, rival: Dictionary) -> Array:
	var skills := Atributos.lista(mine)
	var weights := Atributos.pesos(str(mine.get("mod", "")))
	var out: Array = []
	for item: Array in skills:
		var key: String = item[0]
		if not rival.get("atr", {}).has(key):
			continue
		var left := roundi(100.0 * float(item[3]))
		var right := roundi(100.0 * Atributos.v(rival, key))
		# A mesma ordem para cada rival. Os fundamentos de maior
		# peso no esporte ganham espaço em telas menores.
		out.append([item[1], left, right, float(weights.get(key, 0.0))])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[3] > b[3])
	return out


static func _name_line(h: Hud, p: Dictionary, pos: Vector2, width: float, color: Color) -> void:
	h.flag(p["pais"], Rect2(pos.x - 20, pos.y, 40, 28))
	h.text(pos + Vector2(0, 49), str(p["sobrenome"]).to_upper(), 28, color, "destaque", 0, 0, width)
	h.text(pos + Vector2(0, 77), Atributos.estilo_nome(p), 17, Hud.CHALK, "texto_forte", 0, 0, width)


static func draw(g: Node, h: Hud, x: float, y: float, w: float) -> float:
	var mine: Dictionary = g.people[g.sport.me]
	var rival: Dictionary = g.people[g.sport.destaque]
	var skills := rows(mine, rival)
	var total := minf(h.H - y - 136.0, 687.0)
	var count := mini(skills.size(), clampi(floori((total - 263.0) / 39.0), 4, 10))
	var rh := minf(46.0, (total - 263.0) / maxi(1, count))
	var height := 263.0 + count * rh
	var mid := x + 0.5 * w
	h.slab(Rect2(x, y, w, height), Color(Hud.NAVY, 0.96), 28)
	h.draw_rect(Rect2(x, y, 5, 45), Hud.GOLD)
	h.text(Vector2(x + 20, y + 24), "FRENTE A FRENTE", 22, Hud.WHITE, "destaque", -1)
	h.text(Vector2(x + w - 20, y + 24), "0 – 100", 18, Hud.DIM, "numero", 1)
	_name_line(h, mine, Vector2(x + w * 0.25, y + 58), w * 0.46, Hud.TEAL)
	_name_line(h, rival, Vector2(x + w * 0.75, y + 58), w * 0.46, Hud.GOLD)
	var yy := y + 165.0
	var span := w * 0.5 - 22
	var spoken := "%s e %s. " % [mine["sobrenome"], rival["sobrenome"]]
	for i in count:
		var r: Array = skills[i]
		h.text(Vector2(mid, yy), r[0], 18, Hud.WHITE, "texto_forte", 0, 0, w - 126)
		for side in 2:
			var value: int = r[1 + side]
			var direction := 1 if side == 0 else -1
			var col := Hud.TEAL if side == 0 else Hud.GOLD
			var xx := mid - direction * span
			h.text(Vector2(xx, yy), str(value), 22, col, "numero", -direction)
			var bar := Rect2(minf(xx, mid - direction * 3.0), yy + 15, span - 3.0, 4)
			h.draw_rect(bar, Color(Hud.WHITE, 0.13))
			var amount := bar.size.x * value * 0.01
			if side == 0:
				bar.position.x += bar.size.x - amount
			bar.size.x = amount
			h.draw_rect(bar, col)
		spoken += "%s, %d a %d. " % [r[0], r[1], r[2]]
		yy += rh
	var plan := Person.preference(rival, g.ev)
	var label := str(TelasProvas.choice(g.ev, plan)[0])
	var form := Atributos.recado(rival)
	var weather := Clima.texto(g.sport.clima, false)
	h.text(Vector2(x + 20, yy + 8), "Plano rival  ·  " + label, 19, Hud.GOLD, "texto_forte", -1, 0, w - 40)
	if form.is_empty():
		form = "Confiança  ·  %d / 100" % roundi(100.0 * float(rival["cond"]["confianca"]))
	h.text(Vector2(x + 20, yy + 35), form, 18, Hud.WHITE, "texto", -1, 0, w - 40)
	h.text(Vector2(x + 20, yy + 65), weather, 17, Hud.DIM, "texto_forte", -1, 0, w - 40)
	if Hud.voice and g._said != spoken:
		g._said = spoken
		Hud.speak(spoken + ". ".join([label, form, weather]))
	return height
