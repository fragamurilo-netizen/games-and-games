class_name NadoTela
extends RefCounted
## Tela da natação: relógio e recorde, placar, parciais, tanque, comando de cada nado, quadro de decisão das provas
## longas e escalação do revezamento. Só lê o estado de swim.gd (s).

const NOMES := {"livre": "crawl", "costas": "costas", "peito": "peito", "borboleta": "borboleta"}


static func desenha(s: Sport, h: Hud) -> void:
	var r: Dictionary = s.run[s.me]
	var fase := "Final" if s.round == s.rounds - 1 else "Eliminatória"
	if s.ev.has("fase"):
		fase = str(s.ev["fase"]["nome"])
	if s.state == "escala":
		_escala(s, h)
		return
	if s.state == "plano":
		_plano(s, h)
		return
	h.clock(Sport.fmt_time(maxf(0.0, s.gun if float(r["done"]) < 0.0 else float(r["done"]))), "%s  ·  %s  ·  RM %s" % [str(s.ev["prova"]), fase, Sport.fmt_time(float(s.ev.get("rm", 0.0)))])
	match s.state:
		"entre":
			_entre(s, h)
			return
		"prontos":
			var rows: Array = []
			for i in s.people.size():
				rows.append({"p": s.people[i], "pos": int(s.run[i]["lane"]) + 1, "txt": str(s.people[i]["pais"])})
			rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["pos"]) < int(b["pos"]))
			h.board("%s · raias" % fase.to_upper(), rows)
			h.hint("Espere o bipe e aperte {a}. Sair antes desclassifica", -1, 32)
			return
	h.board(str(s.ev["prova"]), s._order())
	_parciais(s, h, r)
	_voltas(s, h, r)
	if s.state == "fora" or float(r["done"]) > 0.0:
		return
	var com_ar: bool = str(s.strokes[int(r["lap"])]) in ["livre", "borboleta"] or r["mode"] == "sub"
	h.slab(Rect2(h.W - 368, 284, 340, 126 if com_ar else 68), Color(Hud.NAVY, 0.78), 12)
	_tanque(s, h, r)
	if s.rapido:
		_rapido(s, h, r)
		return
	if s.msg_t < 1.1:
		h.text(Vector2(h.W * 0.5, h.H - (232 if r["mode"] != "sub" else 268)), s.msg, 26, Color(s.msg_c, 1.0 - maxf(0.0, s.msg_t - 0.7) * 2.5), "destaque", 0, 6)
	if s.fundo() and s.painel_t < 5.0 and r["mode"] != "sub":
		_decisao(s, h, r, clampf(minf(s.painel_t * 4.0, (5.0 - s.painel_t) * 2.0), 0.0, 1.0))
	match str(r["mode"]):
		"bloco": h.hint("{a} SALTAR!", -1, 44)
		"troca": h.hint("{a} SALTE!", -1, 44)
		"sub": _submerso(s, h, r)
		"nado":
			_nado(s, h, r)
			if str(s.strokes[int(r["lap"])]) in ["livre", "costas"]:
				_esteira(s, h, r, Vector2(48, h.H - 172))


# ------------------------------------------------------------------ pedaços

## Barra da prova com um risco por piscina e a contagem do que falta.
static func _voltas(s: Sport, h: Hud, r: Dictionary) -> void:
	var q := Rect2(h.W - 348, 168, 300, 10)
	h.bar(q, float(r["s"]) / s.total, Hud.CORAL)
	if s.laps < 2:
		return
	for k in range(1, s.laps):
		h.draw_rect(Rect2(q.position.x + q.size.x * k / s.laps - 1, q.position.y, 2, q.size.y), Color(Hud.NAVY, 0.9))
	if float(r["done"]) > 0.0 or s.laps < 4:
		return
	var falta: int = s.laps - int(r["lap"]) - 1
	var tx := "ÚLTIMA PISCINA" if falta == 0 else ("falta 1 piscina" if falta == 1 else "faltam %d piscinas" % falta)
	h.slab(Rect2(h.W - 368, 188, 340, 40), Color(Hud.NAVY, 0.78), 10)
	h.text(Vector2(h.W - 348, 209), "%dª de %d" % [int(r["lap"]) + 1, s.laps], 22, Hud.WHITE, "numero", -1)
	h.text(Vector2(h.W - 48, 209), tx, 20, Hud.GOLD if falta < 2 else Hud.DIM.lightened(0.3), "texto_forte", 1)


## Parciais de 50 m do jogador, as quatro mais novas: tempo, os últimos 50 m, a distância para o líder e, na última
## coluna, a diferença para o plano escolhido (provas longas) ou para o ritmo do recorde mundial.
static func _parciais(s: Sport, h: Hud, r: Dictionary) -> void:
	var sp: Array = r["sp"]
	if sp.is_empty() or s.laps < 2:
		return
	var y := 48.0 + 48.0 + 40.0 * mini(8, s.people.size()) + 14.0
	var n := mini(4, sp.size())
	var pl: bool = s.tem_plano()
	var rm := float(s.ev.get("rm", 0.0))
	h.rect(Rect2(48, y, 390, 32 + 28 * n), Color(Hud.NAVY, 0.90), 6)
	h.text(Vector2(62, y + 16), "PARCIAIS", 17, Hud.GOLD, "texto_forte", -1)
	h.text(Vector2(280, y + 16), "50 m", 16, Hud.DIM.lightened(0.2), "texto_forte", 1)
	h.text(Vector2(350, y + 16), "líder", 16, Hud.DIM.lightened(0.2), "texto_forte", 1)
	h.text(Vector2(424, y + 16), "plano" if pl else "recorde", 16, Hud.DIM.lightened(0.2), "texto_forte", 1)
	for k in range(sp.size() - n, sp.size()):
		var yy := y + 44.0 + 28.0 * (k - (sp.size() - n))
		var nova: bool = k == sp.size() - 1
		if nova:
			h.rect(Rect2(52, yy - 13, 382, 26), Color(1, 1, 1, 0.10), 4)
		var volta := float(sp[k]) - (float(sp[k - 1]) if k > 0 else 0.0)
		var lider := 1.0e9
		for q: Dictionary in s.run:
			if (q["sp"] as Array).size() > k:
				lider = minf(lider, float(q["sp"][k]))
		var dl := float(sp[k]) - lider
		var ult: float = s.contra_plano(k) if pl else float(sp[k]) - s.fis.tempo_em((k + 1) * 50.0) * rm / s.fis.curva_t
		h.text(Vector2(62, yy), str((k + 1) * 50), 19, Hud.WHITE, "texto_forte", -1)
		h.text(Vector2(204, yy), Sport.fmt_time(float(sp[k])), 21, Hud.WHITE, "numero", 1)
		h.text(Vector2(280, yy), Sport.num(volta, 2), 21, Hud.TEAL, "numero", 1)
		h.text(Vector2(350, yy), "1º" if dl < 0.005 else "+" + Sport.num(dl, 2), 20, Hud.GOLD if dl < 0.005 else Hud.CORAL, "numero", 1)
		if pl or rm > 0.0:
			h.text(Vector2(424, yy), _sinal(ult), 20, Hud.TEAL if ult <= 0.0 else Hud.WHITE, "numero", 1)


static func _sinal(x: float) -> String:
	return ("+" if x >= 0.0 else "-") + Sport.num(absf(x), 2 if absf(x) < 10.0 else 1)


## Lactato (o tanque ao contrário), com a marca de quem nada no ritmo ideal, e o fôlego.
static func _tanque(s: Sport, h: Hud, r: Dictionary) -> void:
	var L := float(r["L"])
	var ideal: float = 1.0 - s.fis.w_em(float(r["s"]))
	if s.rev:
		var ini: float = int(r["leg"]) * s.leg_laps * 50.0
		ideal = 1.0 - s.fis.w_em(float(r["s"])) if float(r["s"]) > ini else 0.0
	var txt := "Ácido lático"
	if L > 0.80:
		txt += "  ·  TRAVANDO"
	elif L > ideal + 0.10:
		txt += "  ·  acima do plano"
	elif L < ideal - 0.10:
		txt += "  ·  sobra"
	var q := Rect2(h.W - 348, 322, 300, 16)
	h.bar(q, L, Hud.TEAL if L < 0.70 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), txt)
	h.draw_rect(Rect2(q.position.x + q.size.x * clampf(ideal, 0, 1) - 2, q.position.y - 5, 4, q.size.y + 10), Hud.GOLD)
	var st: String = s.strokes[int(r["lap"])]
	if st in ["livre", "borboleta"] or r["mode"] == "sub":
		var br := float(r["B"])
		h.bar(Rect2(h.W - 348, 380, 300, 16), br, Hud.TEAL if br > 0.3 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Fôlego" + ("  ·  RESPIRE" if br < 0.3 and r["mode"] == "nado" and st == "livre" else ""))


## Esteira e marola do vizinho, com a raia em que se está encostado.
static func _esteira(s: Sport, h: Hud, r: Dictionary, p: Vector2, larg := 340.0) -> void:
	if not s.fundo() or s.rev:
		return
	var est := float(r["esteira"])
	var mar := float(r["marola"])
	var c := int(r["cola"])
	var tx := "raia livre, água limpa"
	var cor := Hud.DIM.lightened(0.3)
	if est > 0.25:
		tx = "na esteira de %s: %s%% menos água" % [str(r["zig"]), Sport.num(3.0 * est, 1)]
		cor = Hud.TEAL
	elif mar > 0.25:
		tx = "onda do vizinho na cara"
		cor = Hud.CORAL
	h.slab(Rect2(p.x, p.y, larg, 62), Color(Hud.NAVY, 0.82), 12)
	h.text(Vector2(p.x + 16, p.y + 19), tx, 19, cor, "texto_forte", -1, 0, larg - 30)
	h.hint_at(Vector2(p.x + 14, p.y + 43), "{l} {r} " + (["encostado na raia %d" % (int(r["lane"])), "no meio da raia", "encostado na raia %d" % (int(r["lane"]) + 2)][c + 1]), 17)


static func _submerso(s: Sport, h: Hud, r: Dictionary) -> void:
	var st: String = s.strokes[int(r["lap"])]
	var d: float = float(r["s"]) - int(r["lap"]) * 50.0
	if st == "peito":
		var mt := float(r["mt"])
		var alvo := maxf(0.2, float(r["alvo_t"]))
		if float(r["pull"]) < 0.0:
			h.ring(mt / alvo, absf(mt - alvo) < 0.14, "down", "BRAÇADA", Vector2(h.W * 0.5, h.H - 178))
		else:
			var u := mt - float(r["pull"])
			h.ring(u / alvo, absf(u - alvo) < 0.14, "up", "PERNADA E SOBE", Vector2(h.W * 0.5, h.H - 178))
		h.hint("Filipina: {down} uma braçada longa, depois {up} pernada para subir", h.H - 50, 26)
		return
	# régua dos 15 m
	var q := Rect2(h.W * 0.5 - 300, h.H - 150, 600, 22)
	h.slab(q.grow_individual(34, 46, 34, 30), Color(Hud.NAVY, 0.82), 20)
	h.rect(q, Color(1, 1, 1, 0.13), 5)
	h.draw_rect(Rect2(q.position.x + q.size.x * 13.5 / 16.0, q.position.y, q.size.x * 1.5 / 16.0, q.size.y), Color(Hud.GOLD, 0.8))
	h.draw_rect(Rect2(q.position.x + q.size.x * 15.0 / 16.0, q.position.y, q.size.x / 16.0, q.size.y), Color(Hud.CORAL, 0.9))
	h.draw_rect(Rect2(q.position.x + q.size.x * clampf(d / 16.0, 0, 1) - 3, q.position.y - 7, 6, q.size.y + 14), Hud.WHITE)
	h.text(Vector2(q.position.x, q.position.y - 24), "SUBMERSO  %s m" % Sport.num(d, 1), 24, Hud.WHITE, "numero", -1)
	h.text(Vector2(q.end.x, q.position.y - 24), "LIMITE 15 m", 22, Hud.CORAL if d > 13.5 else Hud.DIM, "texto_forte", 1)
	h.bar(Rect2(q.position.x, q.end.y + 8, q.size.x, 8), float(r["kp"]), Hud.TEAL)
	# a hora de subir é quando a ondulação já não rende mais que o nado
	var lenta: bool = float(r["v"]) < s.fis.v_nado(r) * 1.03 and d > 5.0
	h.hint("{a} SUBA: a ondulação já não rende" if lenta else "{down} repetido ondula  ·  {a} sobe antes dos 15 m", h.H - 50, 24)


static func _nado(s: Sport, h: Hud, r: Dictionary) -> void:
	var lap := int(r["lap"])
	var st: String = s.strokes[lap]
	var left := (lap + 1) * 50.0 - float(r["s"])
	var last: bool = lap == s.laps - 1
	var c := Vector2(h.W * 0.5, h.H - 290)
	if s.rev and s.fis.fim_da_perna(lap) and left < 6.5:
		_passa(s, h, r, left, c)
		return
	s.rh.draw(h, h.H - 128)
	var gear := int(r["gear"])
	h.text(Vector2(h.W * 0.5 + 400, h.H - 142), ["POUPANDO", "CRUZEIRO", "FORÇANDO"][gear + 1], 26, [Hud.TEAL, Hud.WHITE, Hud.CORAL][gear + 1], "destaque", -1, 6)
	h.hint_at(Vector2(h.W * 0.5 + 400, h.H - 108), "{y} " + str(s.tecnica(r)).to_lower(), 19)
	if s.visto.has("t") and float(s.visto["t"]) < 1.9:
		# o que se viu ao virar a boca para respirar
		var dirt: bool = s.visto["lado"] == "right"
		var tx := str(s.visto["txt"])
		var w := h.text_w(tx, 24, "texto_forte") + 48.0
		var px := h.W * 0.5 + (120.0 if dirt else -120.0 - w)
		h.slab(Rect2(px, h.H - 218, w, 40), Color(Hud.NAVY, 0.88), 10)
		h.text(Vector2(px + w * 0.5, h.H - 197), tx, 24, Hud.GOLD, "texto_forte")
	if st == "costas" and s.conta_alvo > 0 and not r.has("wall%d" % lap):
		_bandeirinhas(s, h, c, last)
	elif left < 7.0 and st != "costas" and not r.has("wall%d" % lap):
		var idl: float = s._ideal(lap)
		var two: bool = s.fis.duas_maos(lap)
		h.ring(1.0 - (left - idl) / 6.0, absf(left - idl) < 0.3, "l" if two else "a", ("DUAS MÃOS" if two else ("TOQUE" if last else "VIRE")), c - Vector2(46 if two else 0, 0))
		if two:
			h.ring(1.0 - (left - idl) / 6.0, absf(left - idl) < 0.3, "r", "", c + Vector2(46, 0))
	var wall := "{l}+{r} juntos na parede" if s.fis.duas_maos(lap) else ("conte as braçadas e {a}" if st == "costas" else "{a} na parede")
	h.hint({"livre": "{left} {right} no ritmo  ·  {up} respira", "costas": "{left} {right} no ritmo", "peito": "{down} puxa, {up} pernada, deslize", "borboleta": "{down} e {up}: duas pernadas por braçada"}[st] + "  ·  {x} força, {b} poupa  ·  " + wall, h.H - 50, 23)


## Costas: passou das bandeirolas, conta as braçadas até a parede que não se vê.
static func _bandeirinhas(s: Sport, h: Hud, c: Vector2, last: bool) -> void:
	var n: int = s.conta_alvo
	var agora: bool = s.conta >= n
	h.text(c + Vector2(0, -70), "TOQUE" if agora and last else ("GIRE" if agora else "BANDEIRINHAS"), 28, Hud.WHITE, "destaque", 0, 6)
	for k in n:
		var p := c + Vector2((k - (n - 1) * 0.5) * 58.0, 0)
		var ok: bool = k < s.conta
		h.draw_circle(p, 23, Color(Hud.NAVY, 0.85), true, -1, true)
		h.draw_circle(p, 20, (Hud.TEAL if ok else Color(1, 1, 1, 0.22)), true, -1, true)
		h.text(p, str(k + 1), 24, Hud.NAVY if ok else Hud.WHITE, "numero")
	if agora:
		h.in_circle(c + Vector2(((n - 1) * 0.5 + 1.0) * 58.0 + 12.0, 0), "a", 25, Hud.WHITE, 70)


## Troca do revezamento: o anel fecha quando é hora de começar o movimento, antes do toque de quem chega.
static func _passa(s: Sport, h: Hud, r: Dictionary, left: float, c: Vector2) -> void:
	var v := maxf(1.0, float(r["v_med"]))
	var alvo: float = v * (0.45 - 0.08)
	var prox: Dictionary = s.time_de[s.me][int(r["leg"]) + 1]
	if float(r["pe"]) < 0.0:
		var ok := absf(left - alvo) < v * 0.07
		h.ring(1.0 - (left - alvo) / 4.6, ok, "a", "SALTE", c)
	else:
		h.text(c, "NO AR" if s.gun > float(r["pe"]) else "IMPULSO", 34, Hud.TEAL, "destaque", 0, 6)
	h.text(Vector2(h.W * 0.5, h.H - 118), "%s no bloco  ·  %s a %s m" % [str(prox["sobrenome"]).to_upper(), str(s.pessoa(s.me)["sobrenome"]), Sport.num(maxf(0.0, left), 1)], 26, Hud.WHITE, "texto_forte", 0, 5)
	h.hint("{a} começa o salto: os pés largam 0,45 s depois. Antes do toque é desclassificação", h.H - 50, 24)


# ------------------------------------------------------------------ provas longas

## Voltas aceleradas: contagem, potência, técnica e ataques.
static func _rapido(s: Sport, h: Hud, r: Dictionary) -> void:
	var lap := int(r["lap"])
	var w := 760.0
	var x := h.W * 0.5 - w * 0.5
	var y := h.H - 214.0
	h.slab(Rect2(x, y, w, 126), Color(Hud.NAVY, 0.92), 20)
	var z: int = s._zona()
	var ate := maxf(0.0, float(s.zonas[z][1]) - float(r["s"])) if z >= 0 else 0.0
	h.text(Vector2(x + 28, y + 28), "VOLTAS ACELERADAS %sx  ·  você assume em %d m" % [Sport.num(s.vel_t, 0), int(ate / 5.0) * 5], 21, Hud.GOLD, "destaque", -1, 0, w - 250)
	h.text(Vector2(x + w - 28, y + 28), "PISCINA %d DE %d" % [lap + 1, s.laps], 24, Hud.WHITE, "numero", 1)
	_pelotao(s, h, r)
	h.text(Vector2(x + 28, y + 64), "%dº  ·  %s" % [s.lugar(s.me), _distancia(s)], 26, Hud.WHITE, "texto_forte", -1)
	var pl := ""
	if s.tem_plano() and not (r["sp"] as Array).is_empty():
		pl = "plano %s s  ·  " % _sinal(s.contra_plano())
	if not s.rev:
		pl += "chega em %s" % Sport.fmt_time(s._previsto(s.me), 1)
	h.text(Vector2(x + 28, y + 100), pl, 20, Hud.TEAL, "texto_forte", -1, 0, 420)
	_esteira(s, h, r, Vector2(48, y))
	# degraus de ritmo
	var nomes := ["GUARDA", "LEVE", "PLANO", "FORTE", "TUDO"]
	for k in 5:
		var q := Rect2(x + w - 28 - 78.0 * (5 - k), y + 58, 72, 26)
		var on: bool = k - 2 == s.ritmo
		h.rect(q, (Hud.TEAL if k < 3 else Hud.CORAL) if on else Color(1, 1, 1, 0.13), 6)
		h.text(q.get_center() + Vector2(0, 1), nomes[k], 16, Hud.NAVY if on else Hud.DIM, "texto_forte")
	h.text(Vector2(x + w - 28, y + 104), "tanque para %s" % _autonomia(s, r), 19, Hud.WHITE, "texto", 1)
	h.hint("{up} {down} ritmo  ·  {y} %s  ·  {l} {r} raia do vizinho  ·  {a} assume o nado agora" % str(s.tecnica(r)).to_lower(), h.H - 50, 24)
	if not s.alerta.is_empty():
		var i := int(s.alerta["i"])
		var gap := float(s.run[i]["s"]) - float(r["s"])
		var cx := h.W * 0.5
		h.slab(Rect2(cx - 330, y - 132, 660, 108), Color(Hud.CORAL, 0.96), 18)
		h.flag(str(s.people[i]["pais"]), Rect2(cx - 306, y - 112, 52, 36))
		h.text(Vector2(cx - 236, y - 94), "%s ATACA  (%s m %s)" % [str(s.people[i]["sobrenome"]).to_upper(), Sport.num(absf(gap), 1), "à frente" if gap > 0.0 else "atrás"], 28, Hud.WHITE, "destaque", -1, 0, 550)
		h.hint("{up} vai junto por 80 m  ·  {down} segue o seu ritmo", y - 50, 24)
		# quanto tempo resta para decidir
		h.rect(Rect2(cx - 330, y - 136, 660.0 * clampf(float(s.alerta["t"]) / 3.2, 0.0, 1.0), 7), Hud.WHITE, 3)


## O grupo visto de cima, em metros: quem está ao alcance, quem escapou e onde anda a linha do recorde.
static func _pelotao(s: Sport, h: Hud, r: Dictionary) -> void:
	const RAIO := 9.0
	# entre o placar e o relógio
	var w := h.W - 548.0 - 482.0
	var q := Rect2(548, 48, w, 96)
	h.slab(q, Color(Hud.NAVY, 0.88), 14)
	var cx := q.get_center().x
	var esc := (w - 90.0) * 0.5 / RAIO
	var meio := q.position.y + 45.0
	for m in range(-8, 9, 2):
		var px := cx + m * esc
		h.draw_line(Vector2(px, meio - 30), Vector2(px, meio + 30), Color(1, 1, 1, 0.30 if m == 0 else 0.10), 2.0)
		if m != 0:
			h.text(Vector2(px, q.end.y - 11), "%s%d m" % ["+" if m > 0 else "", m], 14, Hud.DIM.lightened(0.2), "texto_forte")
	var meu := float(r["s"])
	var rm := float(s.ev.get("rm", 0.0))
	if rm > 0.0:
		var g: float = s.fis.recorde_em(s.gun, rm) - meu
		if absf(g) < RAIO:
			h.draw_line(Vector2(cx + g * esc, meio - 34), Vector2(cx + g * esc, meio + 30), Hud.GOLD, 4.0)
			h.text(Vector2(cx + g * esc + 8, q.position.y + 14), "RM", 15, Hud.GOLD, "texto_forte", -1, 4)
	for i in s.run.size():
		var o: Dictionary = s.run[i]
		if o["dsq"] != "":
			continue
		var g := clampf(float(o["s"]) - meu, -RAIO, RAIO)
		# as raias de cima para baixo, como na piscina
		var p := Vector2(cx + g * esc, q.position.y + 14.0 + 8.4 * float(o["lane"]))
		if i == s.me:
			h.draw_circle(p, 9.0, Hud.TEAL, true, -1, true)
			h.draw_circle(p, 9.0, Hud.WHITE, false, 2.0, true)
		else:
			h.flag(str(s.people[i]["pais"]), Rect2(p.x - 12, p.y - 8, 24, 16))




static func _distancia(s: Sport) -> String:
	var meu := float(s.run[s.me]["s"])
	var frente := 1.0e9
	var tras := 1.0e9
	var cod := ""
	for i in s.run.size():
		if i == s.me or s.run[i]["dsq"] != "":
			continue
		var g := float(s.run[i]["s"]) - meu
		if g >= 0.0 and g < frente:
			frente = g
			cod = str(s.people[i]["pais"])
		elif g < 0.0:
			tras = minf(tras, -g)
	var v := maxf(1.0, float(s.run[s.me]["v_med"]))
	if s.lugar(s.me) == 1:
		return "na frente" if tras > 1.0e8 else "na frente por %s s" % Sport.num(tras / v, 2)
	if frente < 1.0e8:
		return "%s s atrás de %s" % [Sport.num(frente / v, 2), cod]
	return "na frente por %s s" % Sport.num(tras / v, 2)


## Até onde o tanque dura no ritmo de agora.
static func _autonomia(s: Sport, r: Dictionary) -> String:
	var falta: float = s.fim_perna(r) - float(r["s"])
	var m: float = s.fis.autonomia(r)
	return "chegar com sobra" if m > falta * 1.25 else ("chegar" if m > falta * 0.97 else "só mais %d m" % (int(m / 10.0) * 10))


## Quadro que aparece ao retomar o comando: onde está cada um e quanto resta.
static func _decisao(s: Sport, h: Hud, r: Dictionary, al: float) -> void:
	var x := h.W - 398.0
	var y := 430.0
	h.slab(Rect2(x, y, 350, 146 if not s.rev else 116), Color(Hud.NAVY, 0.88 * al), 14)
	h.text(Vector2(x + 20, y + 24), "FALTAM %d m" % roundi(s.total - float(r["s"])), 22, Color(Hud.GOLD, al), "destaque", -1)
	h.text(Vector2(x + 20, y + 54), "%dº  ·  %s" % [s.lugar(s.me), _distancia(s)], 21, Color(Hud.WHITE, al), "texto_forte", -1, 0, 320)
	h.text(Vector2(x + 20, y + 84), "Tanque para %s" % _autonomia(s, r), 20, Color(Hud.TEAL, al), "texto_forte", -1, 0, 320)
	if not s.rev:
		h.text(Vector2(x + 20, y + 114), "Neste ritmo: %s" % Sport.fmt_time(s._previsto(s.me), 1), 20, Color(Hud.WHITE, al), "texto_forte", -1, 0, 320)


# ------------------------------------------------------------------ entre séries e escalação

static func _entre(s: Sport, h: Hud) -> void:
	var rows: Array = []
	for k in s.heat.size():
		var e: Dictionary = (s.heat[k] as Dictionary).duplicate()
		e["txt"] = "%s  ·  raia %d" % [e["txt"], int(s.SEED[k]) + 1]
		rows.append(e)
	h.board("ELIMINATÓRIA · raias da final", rows, 48.0, 48.0, 8, 520.0)
	h.hint("O melhor tempo nada na raia 4; as raias 1 e 8 pegam a marola da parede", -1, 26)


## Antes da largada das provas longas: três jeitos de gastar o mesmo tanque, com as passagens que cada um pede.
static func _plano(s: Sport, h: Hud) -> void:
	var w := 400.0
	var x0 := h.W * 0.5 - (w * 3 + 40.0) * 0.5
	var y := h.H - 470.0
	h.slab(Rect2(x0, y, w * 3 + 40.0, 58), Color(Hud.CORAL, 0.96), 18)
	h.text(Vector2(x0 + 28, y + 31), "PLANO DE PROVA  ·  %s" % str(s.ev["prova"]).to_upper(), 28, Hud.WHITE, "destaque", -1)
	h.text(Vector2(x0 + w * 3 + 12, y + 31), "%d s" % ceili(s.set_t), 24, Hud.WHITE, "numero", 1)
	var passo: int = {400: 2, 800: 4, 1500: 6}.get(int(s.total), 2)
	for k in 3:
		var x := x0 + (w + 20.0) * k
		var on: bool = k == s.plano
		var yy := y + 66.0
		h.rect(Rect2(x, yy, w, 300), Color(Hud.NAVY2 if on else Hud.NAVY, 0.95), 8)
		if on:
			h.frame(Rect2(x, yy, w, 300), Hud.GOLD, 4.0, 8)
		h.text(Vector2(x + 24, yy + 30), str(s.PLANOS[k][0]), 28, Hud.GOLD if on else Hud.WHITE, "destaque", -1)
		h.text(Vector2(x + 24, yy + 62), str(s.PLANOS[k][1]), 19, Hud.DIM.lightened(0.3), "texto", -1, 0, w - 40)
		var ps: Array = s.passagens[k]
		var ant := 0.0
		var ln := 0
		for q in range(passo - 1, ps.size(), passo):
			var ly := yy + 98.0 + 32.0 * ln
			h.text(Vector2(x + 24, ly), "%d m" % ((q + 1) * 50), 20, Hud.WHITE, "texto_forte", -1)
			h.text(Vector2(x + 240, ly), Sport.fmt_time(float(ps[q]), 1), 22, Hud.WHITE, "numero", 1)
			h.text(Vector2(x + w - 24, ly), Sport.fmt_time(float(ps[q]) - ant, 1), 22, Hud.TEAL, "numero", 1)
			ant = float(ps[q])
			ln += 1
		h.text(Vector2(x + 24, yy + 276), "tempo previsto", 18, Hud.DIM.lightened(0.2), "texto", -1)
		h.text(Vector2(x + w - 24, yy + 276), Sport.fmt_time(float(ps[-1]), 1), 28, Hud.GOLD, "numero", 1)
	h.hint("{left} {right} escolhe  ·  {a} confirma  ·  o placar mostra a diferença para o plano a cada 50 m", h.H - 50, 24)


static func _escala(s: Sport, h: Hud) -> void:
	var w := 900.0
	var x := 48.0
	var y := h.H - 520.0
	h.slab(Rect2(x, y, w, 60), Color(Hud.CORAL, 0.96), 18)
	h.text(Vector2(x + 28, y + 32), "ESCALAÇÃO  ·  %s" % str(s.ev["prova"]).to_upper(), 28, Hud.WHITE, "destaque", -1)
	h.text(Vector2(x + w - 28, y + 32), "%d s" % ceili(s.set_t), 24, Hud.WHITE, "numero", 1)
	var soma := 0.0
	for k in 4:
		var p: Dictionary = s.banco[s.ordem[k]]
		var st: String = s.nado_perna(k)
		var yy := y + 66.0 + 66.0 * k
		var on: bool = k == s.linha
		h.rect(Rect2(x, yy, w, 62), Color(Hud.NAVY2 if on else Hud.NAVY, 0.94), 6)
		if on:
			h.frame(Rect2(x, yy, w, 62), Hud.GOLD, 3.0, 6)
		h.text(Vector2(x + 34, yy + 32), str(k + 1), 32, Hud.GOLD, "numero")
		h.text(Vector2(x + 66, yy + 22), str(NOMES[st]).to_upper(), 20, Hud.TEAL, "texto_forte", -1)
		h.text(Vector2(x + 66, yy + 44), ["abre parado no bloco", "", "", "fecha a prova"][k] if s.leg_laps > 0 else "", 15, Hud.DIM, "texto", -1)
		h.text(Vector2(x + 240, yy + 24), Person.full(p), 25, Hud.WHITE, "texto_forte", -1, 0, 330)
		h.text(Vector2(x + 240, yy + 47), ("homem  ·  " if str(p["sexo"]) == "m" else "mulher  ·  ") + _perfil(p) if s.misto else _perfil(p), 16, Hud.DIM, "texto", -1, 0, 360)
		var e: float = s._estima(p, st, k)
		soma += e
		h.text(Vector2(x + w - 30, yy + 32), Sport.fmt_time(e, 1), 28, Hud.WHITE, "numero", 1)
	h.rect(Rect2(x, y + 66.0 + 66.0 * 4, w, 42), Color(Hud.NAVY, 0.94), 6)
	h.text(Vector2(x + w - 30, y + 66.0 + 66.0 * 4 + 22), "soma estimada  %s" % Sport.fmt_time(soma, 1), 22, Hud.GOLD, "numero", 1)
	if s.aviso_t < 2.5:
		h.text(Vector2(x + 30, y + 66.0 + 66.0 * 4 + 22), s.aviso, 22, Hud.CORAL, "texto_forte", -1, 5)
	h.hint("{up} {down} perna  ·  {left} {right} " + ("troca homem e mulher (dois e duas, ordem livre)" if s.misto else "troca de lugar com o vizinho") + "  ·  {a} confirma", h.H - 50, 24)


## Em que este nadador é melhor, em poucas palavras.
static func _perfil(p: Dictionary) -> String:
	var e: Array = Atributos.extremos(p)
	var out := ""
	if e.size() > 0:
		out = "forte: " + Atributos.rotulo(str(e[0])).to_lower()
	if e.size() > 1:
		out += "  ·  fraco: " + Atributos.rotulo(str(e[1])).to_lower()
	return out
