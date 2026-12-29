class_name PlacarTenis
extends RefCounted
## Grafismo do tênis, no jeito da transmissão: placar pequeno no canto com o fôlego de cada um, e o que importa para bater perto da
## bola e do jogador, onde os olhos já estão.

const X := 48.0
const Y := 40.0
const LH := 50.0                     # altura de cada linha
const NOME := 268.0


static func tela(s: Sport, h: Hud, p: Vector3) -> Vector2:
	return s.cam.unproject_position(p) * Vector2(h.W, h.H) / Vector2(s.cam.get_viewport().get_visible_rect().size)


static func desenha(h: Hud, s: Sport) -> void:
	_placar(h, s)
	_golpes(h, s)
	_hora(h, s)
	var st: String = s.get("st")
	var y := h.H - 100.0
	var pz := int(s.get("F")[0]["posz"])
	if pz != 0:
		_etiqueta(h, Vector2(X, y), "NA REDE" if pz > 0 else "FUNDO RECUADO", Hud.GOLD)
	var dica: String = s.get("read_hint")
	if dica != "" and st in ["saque", "rali"]:
		h.text(Vector2(h.W - X, y + 14.0), dica, 21, Hud.GOLD, "texto_forte", 1, 5)


static func _placar(h: Hud, s: Sport) -> void:
	var hist: Array = s.get("hist")
	var games: Array = s.get("games")
	var F: Array = s.get("F")
	var acabou: bool = s.get("st") == "fim"
	var cols := hist.size() + (0 if acabou else 1)
	var cw := 42.0
	var pw := 62.0
	var w := NOME + cols * cw + pw
	h.slab(Rect2(X, Y, w, LH * 2.0 + 2.0), Color(Hud.NAVY, 0.92), 16)
	for i in 2:
		var p: Dictionary = s.P() if i == 0 else s.foe_p()
		var y := Y + i * (LH + 2.0)
		h.flag(p["pais"], Rect2(X + 14, y + 11, 38, 26))
		var saca: bool = int(s.get("server")) == i and not acabou
		var nome: String = s.nome_lado(i)
		h.text(Vector2(X + 64, y + 22), nome, 25, Hud.WHITE, "titulo", -1, 0, NOME - 96)
		if saca:
			h.draw_circle(Vector2(X + NOME - 18, y + 24), 6.0, Color(Hud.GOLD, h.al), true, -1, true)
		# fôlego: um fio debaixo do nome
		var sta := clampf(float(F[i]["sta"]) / 100.0, 0.0, 1.0)
		var fio := Rect2(X + 64, y + 40, NOME - 98, 4)
		h.draw_rect(fio, Color(1, 1, 1, 0.16 * h.al))
		var cor := Hud.TEAL if sta > 0.5 else (Hud.GOLD if sta > 0.3 else Hud.CORAL)
		h.draw_rect(Rect2(fio.position, Vector2(fio.size.x * sta, 4)), Color(cor, h.al))
		var x := X + NOME
		for k in cols:
			var agora := k == hist.size()
			var v := str(int(games[i])) if agora else str(int(hist[k][i]))
			var ganhou: bool = not agora and int(hist[k][i]) > int(hist[k][1 - i])
			if agora:
				h.draw_rect(Rect2(x, y, cw, LH), Color(Hud.NAVY2.lerp(Hud.GOLD, 0.7 * h.changed("tg%d" % i, v, 1.4)), h.al))
			h.text(Vector2(x + cw * 0.5, y + 25), v, 28, Hud.WHITE if agora or ganhou else Hud.DIM, "numero")
			x += cw
		if not acabou:
			var pt: String = s._pts_txt(i)
			if not bool(s.get("tiebreak")) and int(s.get("pts2")[i]) > 3 and int(s.get("pts2")[i]) > int(s.get("pts2")[1 - i]):
				pt = "V"
			h.draw_rect(Rect2(x, y, pw, LH), Color(Hud.CHALK.lerp(Hud.GOLD, h.changed("tp%d" % i, pt, 1.1)), h.al))
			h.text(Vector2(x + pw * 0.5, y + 26), pt, 32, Hud.NAVY, "numero", 0, 0, pw - 8)
	var sub: String = Duel.NAMES[s.stage]
	if s.get("tiebreak"):
		sub += "  ·  TIE-BREAK"
	elif int(s.get("srv_n")) == 2 and s.get("st") == "saque":
		sub += "  ·  2º SAQUE"
	if int(s.get("rally")) > 4 and s.get("st") == "rali":
		sub += "  ·  %d GOLPES" % int(s.get("rally"))
	h.text(Vector2(X + 14, Y + LH * 2.0 + 20), sub, 18, Color(1, 1, 1, 0.86), "texto_forte", -1, 5)
	var ds: Array = s.get("chal_left")
	h.text(Vector2(X + w - 8, Y + LH * 2.0 + 20), "DESAFIOS %d" % int(ds[0]), 18, Hud.DIM.lightened(0.2), "texto_forte", 1, 5)


static func _etiqueta(h: Hud, p: Vector2, txt: String, cor: Color) -> void:
	var w := h.text_w(txt, 20, "texto_forte") + 28.0
	h.rect(Rect2(p.x, p.y, w, 32), Color(Hud.NAVY, 0.80), 6)
	h.text(Vector2(p.x + 14, p.y + 17), txt, 20, cor, "texto_forte", -1)


## Nome, velocidade e tempo do golpe, em cima de quem bateu.
static func _golpes(h: Hud, s: Sport) -> void:
	for i: int in (s.get("F") as Array).size():
		var idade: float = s.t - float(s.get("last_t")[i])
		var nm := str(s.get("last_name")[i])
		if idade > 1.25 or nm == "" or idade < 0.0 or i > 1 and int(s.get("hitter")) != i:
			continue
		var K: Dictionary = s.get("K")["tenis"]
		if not K.has(nm):
			continue
		var a: Athlete = s.get("F")[i]["a"]
		var c := tela(s, h, a.global_position + Vector3(0, 2.25 if i % 2 == 0 else 2.5, 0))
		c.y = maxf(c.y - 14.0 * Hud.ease_out(clampf(idade / 0.4, 0.0, 1.0)), 150.0)
		c.x = clampf(c.x, 190.0, h.W - 190.0)
		var al0 := h.al
		h.al = al0 * (1.0 - smoothstep(0.85, 1.25, idade)) * smoothstep(0.0, 0.08, idade)
		var txt := str(K[nm]["n"])
		var v := int(s.get("last_v")[i])
		var sz := 25.0 if i == 0 else 20.0
		h.text(c, "%s  %d km/h" % [txt, v] if v > 0 else txt, sz, Color(Hud.WHITE, h.al), "destaque", 0, 6)
		if i == 0:
			var n: Array = s.get("nota")
			if not n.is_empty():
				h.text(c - Vector2(0, 32), str(n[0]), 30, Color(n[1] as Color, h.al), "destaque", 0, 6)
		h.al = al0


## A hora de bater: um anel que fecha em volta do ponto onde a raquete vai encontrar a bola, e o arco da carga por fora.
static func _hora(h: Hud, s: Sport) -> void:
	var st: String = s.get("st")
	if st == "saque" and int(s.get("srv_i")) == 0:
		var u: float = s.get("serve_u")
		if u <= 0.0:
			return
		var c := tela(s, h, s._hit_point(0)) + Vector2(70, -8)
		c.y = maxf(c.y, 210.0)
		var ped: Array = s.get("saque_ped")
		_anel(h, c, clampf(1.0 - (1.0 - u) * 1.9, 0.0, 1.4), absf(u - 1.0) < 0.05, 0.0, not ped.is_empty(), "")
	elif st == "rali" and int(s.get("hitter")) % 2 == 1 and int(s.get("rcv")) == 0 and int(s.get("ih")) >= 0 and not s.get("missed"):
		var u: float = s.get("ring_u")
		if u <= 0.0:
			return
		var hp: Vector3 = s.get("tr")[int(s.get("ih"))]
		var c := tela(s, h, hp)
		c.x = clampf(c.x, 120.0, h.W - 120.0)
		c.y = clampf(c.y, 220.0, h.H - 170.0)
		_anel(h, c, u, absf(u - 1.0) < 0.10, s.get("carga"), false, "")


static func _anel(h: Hud, c: Vector2, u: float, ok: bool, carga: float, preso: bool, _rot: String) -> void:
	if u > 1.35:
		return
	var cor := Hud.TEAL if ok else Hud.GOLD
	var al := h.al * smoothstep(0.0, 0.18, u)
	var r := 30.0
	h.draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.92 * al), 3.0, true)
	if preso:
		h.draw_circle(c, r - 5.0, Color(Hud.TEAL, 0.75 * al), true, -1, true)
		return
	h.draw_arc(c, r + 74.0 * maxf(0.0, 1.0 - u), 0, TAU, 48, Color(cor, al), 5.0, true)
	if ok:
		h.draw_circle(c, r - 5.0, Color(Hud.TEAL, 0.55 * al), true, -1, true)
	if carga > 0.0:
		h.draw_arc(c, r + 9.0, -PI * 0.5, -PI * 0.5 + TAU * carga, 36, Color(Hud.CORAL.lerp(Hud.GOLD, 1.0 - carga), al), 6.0, true)
