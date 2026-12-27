class_name PlacarSkate
extends RefCounted
## Grafismo das provas de pista (skate e BMX): cartão da volta no canto, a sequência viva embaixo, no centro, e o que pede reação
## (equilíbrio, carga do salto, hora de firmar) desenhado em volta do atleta, onde os olhos já estão.

const X := 48.0
const Y := 40.0


static func desenha(h: Hud, s: SkateRun, dt: float) -> void:
	_cartao(h, s)
	_sequencia(h, s)
	if s.mode != "caiu":
		_corpo(h, s)
		_dica(h, s, dt)


static func _cartao(h: Hud, s: SkateRun) -> void:
	var p := s.P()
	var w := 372.0
	h.slab(Rect2(X, Y, w, 86), Color(Hud.NAVY, 0.90), 16)
	h.flag(p["pais"], Rect2(X + 16, Y + 14, 42, 28))
	h.text(Vector2(X + 70, Y + 28), str(p.get("sobrenome", "")), 27, Hud.WHITE, "titulo", -1, 0, w - 200)
	var fase := "VOLTA %d DE %d" % [s.attempt + 1, 2 if s.tipo != "park" else 3]
	if s.best_trick:
		fase = "MELHOR MANOBRA %d DE 3" % (s.attempt - 1)
	h.text(Vector2(X + 18, Y + 64), fase, 19, Hud.DIM.lightened(0.25), "texto_forte", -1)
	var nota := Sport.num(s.score(), 1)
	var viva := h.changed("nota_skate", nota, 1.2)
	h.text(Vector2(X + w - 18, Y + 36), nota, 50, Hud.WHITE.lerp(Hud.GOLD, viva), "numero", 1)
	# régua: a nota de agora contra a minha melhor e a de quem lidera
	var r := Rect2(X + 14, Y + 90, w - 28, 6)
	h.draw_rect(r, Color(Hud.NAVY, 0.75 * h.al))
	h.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(s.score() / 100.0, 0.0, 1.0), r.size.y)), Color(Hud.GOLD if viva > 0.1 else Hud.TEAL, h.al))
	var minha := -1.0
	for k in s.marks[s.me].size():
		if (k >= 2) == s.best_trick or s.tipo != "rua":
			minha = maxf(minha, float(s.marks[s.me][k]))
	if minha > 0.0:
		var x := r.position.x + r.size.x * clampf(minha / 100.0, 0.0, 1.0)
		h.draw_rect(Rect2(x - 1.5, r.position.y - 3, 3, 12), Color(1, 1, 1, h.al))
		h.text(Vector2(X + 18, Y + 114), "Sua melhor %s" % Sport.num(minha, 1), 18, Color(1, 1, 1, 0.85), "texto_forte", -1, 5)
	var lider: Dictionary = {}
	for e: Dictionary in s.standings():
		if int(e["i"]) != s.me and float(e["valor"]) >= 0.0:
			lider = e
			break
	if not lider.is_empty():
		h.text(Vector2(X + w - 16, Y + 114), "%s %s" % [str(lider["p"].get("sobrenome", "")), str(lider["txt"])], 18, Hud.DIM.lightened(0.3), "texto_forte", 1, 5)


## Nome da sequência aberta, com os pontos correndo; quando fecha, o total sobe e some.
static func _sequencia(h: Hud, s: SkateRun) -> void:
	var y := h.H - 148.0
	var partes: Array = s.air_parts.map(func(q: Array) -> String: return q[0])
	if s.mode == "ar" and not s.flip.is_empty():
		partes.append(str(s.flip["nome"]))
	elif s.mode == "ar" and not s.grab.is_empty():
		partes.append(str(s.grab["nome"]))
	elif s.mode == "trilho":
		partes.append(str(s.rail["nome"]))
	elif not s.man.is_empty():
		partes.append("Manual")
	if s.mode == "ar" and absf(s.spin) > 135.0:
		partes.append("%d" % (int((absf(s.spin) + 30.0) / 180.0) * 180) if absf(s.spin) >= 150.0 else "")
		partes = partes.filter(func(q: String) -> bool: return q != "")
	if not partes.is_empty():
		var txt := " + ".join(partes).to_upper()
		_linha(h, Vector2(h.W * 0.5, y), txt, 32.0, Hud.WHITE)
		h.text(Vector2(h.W * 0.5, y + 36), "+" + Sport.num(s.parcial(), 1), 28, Hud.GOLD, "numero", 0, 5)
	elif not s.fechada.is_empty() and s.t - float(s.fechada["t"]) < 1.9:
		var id: float = s.t - float(s.fechada["t"])
		var al0 := h.al
		h.al = al0 * (1.0 - smoothstep(1.45, 1.9, id))
		var pts := float(s.fechada["pts"])
		var cor := Hud.GOLD if pts > 14.0 else Hud.WHITE
		var up := 10.0 * Hud.ease_out(clampf(id / 0.35, 0.0, 1.0))
		_linha(h, Vector2(h.W * 0.5, y - up), str(s.fechada["nome"]).to_upper(), 32.0, Color(cor, h.al))
		h.text(Vector2(h.W * 0.5, y + 36 - up), "+" + Sport.num(pts, 1), 28.0 + 12.0 * (1.0 - smoothstep(0.0, 0.28, id)), Color(Hud.GOLD, h.al), "numero", 0, 5)
		h.al = al0
	if s.line_size > 1 or s.link_time > 0.0 and s.line_size > 0:
		# linha: emendar outra manobra antes de a barra acabar vale mais
		var bx := Rect2(X, h.H - 96, 210, 7)
		h.text(Vector2(X, h.H - 118), "LINHA ×%d" % s.line_size, 26, Hud.GOLD, "destaque", -1, 6)
		h.draw_rect(bx, Color(Hud.NAVY, 0.7 * h.al))
		h.draw_rect(Rect2(bx.position, Vector2(bx.size.x * clampf(s.link_time / 2.4, 0.0, 1.0), bx.size.y)), Color(Hud.GOLD, h.al))


static func _linha(h: Hud, p: Vector2, txt: String, sz: float, cor: Color) -> void:
	var w := h.text_w(txt, sz, "destaque")
	if w > h.W * 0.62:
		sz *= h.W * 0.62 / w
	h.text(p, txt, sz, cor, "destaque", 0, 7)


static func _corpo(h: Hud, s: SkateRun) -> void:
	var a := s.A()
	var cor := Hud.TEAL
	if s.mode == "trilho" or not s.man.is_empty():
		# equilíbrio: arco sobre a cabeça no trilho, ao lado do corpo na empinada
		var e := clampf(s.bal if s.mode == "trilho" else float(s.man["bal"]), -1.0, 1.0)
		var lado := s.mode != "trilho"
		var c := PlacarTenis.tela(s, h, a.global_position + Vector3(0, 0.95, 0))
		var r := 118.0
		var meio := PI if lado else -PI * 0.5
		var ab := 0.62
		cor = Hud.CORAL if absf(e) > 0.65 else (Hud.GOLD if absf(e) > 0.4 else Hud.TEAL)
		h.draw_arc(c, r, meio - ab, meio + ab, 36, Color(Hud.NAVY, 0.75 * h.al), 13.0, true)
		h.draw_arc(c, r, meio - ab * 0.4, meio + ab * 0.4, 20, Color(Hud.TEAL, 0.75 * h.al), 5.0, true)
		h.draw_arc(c, r, meio - ab, meio - ab * 0.4, 14, Color(1, 1, 1, 0.30 * h.al), 5.0, true)
		h.draw_arc(c, r, meio + ab * 0.4, meio + ab, 14, Color(1, 1, 1, 0.30 * h.al), 5.0, true)
		var g := meio + e * ab * (1.0 if not lado else -1.0)
		var d := Vector2(cos(g), sin(g))
		h.draw_line(c + d * (r - 15.0), c + d * (r + 15.0), Color(cor, h.al), 7.0, true)
	elif s.mode == "ar":
		var c := PlacarTenis.tela(s, h, a.global_position + Vector3(0, 0.8, 0)) + Vector2(132, 0)
		c.x = minf(c.x, h.W - 90.0)
		var bom := s.landing <= s.byd(0.32, 0.24, 0.17) and s.grab.is_empty()
		if s.clean_catch:
			h.draw_circle(c, 17.0, Color(Hud.TEAL, 0.85 * h.al), true, -1, true)
		elif s.landing > 0.0 and s.landing < 0.9:
			# a hora de firmar: o anel fecha até a tábua tocar o chão
			h.draw_arc(c, 17.0, 0, TAU, 30, Color(1, 1, 1, 0.85 * h.al), 3.0, true)
			h.draw_arc(c, 17.0 + 42.0 * s.landing, 0, TAU, 40, Color(Hud.TEAL if bom else Hud.GOLD, h.al), 4.0, true)
		if absf(s.spin) > 40.0:
			h.text(c + Vector2(0, 52), "%d°" % roundi(absf(s.spin)), 26, Hud.WHITE, "numero", 0, 5)
	elif s.charge > 0.05:
		var c := PlacarTenis.tela(s, h, a.global_position + Vector3(0, 0.1, 0))
		h.draw_arc(c, 74.0, PI * 0.18, PI * 0.82, 30, Color(Hud.NAVY, 0.6 * h.al), 11.0, true)
		h.draw_arc(c, 74.0, PI * 0.82 - PI * 0.64 * s.charge, PI * 0.82, 30, Color(Hud.GOLD if s.charge < 0.98 else Hud.TEAL, h.al), 6.0, true)


## Cada legenda aparece até ser lida (uns nove segundos somados) e depois sai da frente.
static func _dica(h: Hud, s: SkateRun, dt: float) -> void:
	var m := s.mode if s.man.is_empty() else "manual"
	var lido := float(s.lidas.get(m, 0.0))
	s.lidas[m] = lido + dt
	if h.tips == 1 and lido > 9.0:
		return
	var txt := ""
	match m:
		"trilho": txt = "{left}{right} equilibra  ·  {a} salta para sair" if not bool(s.rail.get("para", false)) else "{left}{right} equilibra  ·  {a} volta para a pista"
		"manual": txt = "{up}{down} equilibra  ·  segure {b}  ·  {a} salta e continua a sequência"
		"ar": txt = "{left}{right} gira  ·  {x} manobra  ·  segure {y} agarra%s  ·  {r} firma o pouso" % ("" if s.bmx and s.rails.is_empty() else "  ·  {l} difícil  ·  {b} trilho")
		_: txt = "{left}{right} vira  ·  segure e solte {a} para saltar" + ("  ·  {b} empina" if s.bmx else "  ·  {b} empina  ·  {l}{b} nose manual  ·  {y} vira")
	h.hint(txt, h.H - 48, 23)
