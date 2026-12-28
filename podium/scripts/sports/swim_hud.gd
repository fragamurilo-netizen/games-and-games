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
	h.bar(Rect2(h.W - 348, 168, 300, 10), float(r["s"]) / s.total, Hud.CORAL)
	if s.state == "fora" or float(r["done"]) > 0.0:
		return
	var com_ar: bool = str(s.strokes[int(r["lap"])]) in ["livre", "borboleta"] or r["mode"] == "sub"
	h.slab(Rect2(h.W - 368, 284, 340, 126 if com_ar else 68), Color(Hud.NAVY, 0.78), 12)
	_tanque(s, h, r)
	if s.rapido:
		_rapido(s, h, r)
		return
	if s.msg_t < 1.1:
		h.text(Vector2(h.W * 0.5, h.H - 232), s.msg, 26, Color(s.msg_c, 1.0 - maxf(0.0, s.msg_t - 0.7) * 2.5), "destaque", 0, 6)
	if s.fundo() and s.painel_t < 5.0 and r["mode"] != "sub":
		_decisao(s, h, r, clampf(minf(s.painel_t * 4.0, (5.0 - s.painel_t) * 2.0), 0.0, 1.0))
	match str(r["mode"]):
		"bloco": h.hint("{a} SALTAR!", -1, 44)
		"troca": h.hint("{a} SALTE!", -1, 44)
		"sub": _submerso(s, h, r)
		"nado": _nado(s, h, r)


# ------------------------------------------------------------------ pedaços

## Parciais de 50 m do jogador, as quatro mais novas, com a diferença para o melhor tempo do momento.
static func _parciais(s: Sport, h: Hud, r: Dictionary) -> void:
	var sp: Array = r["sp"]
	if sp.is_empty() or s.laps < 2:
		return
	var y := 48.0 + 48.0 + 40.0 * mini(8, s.people.size()) + 14.0
	h.rect(Rect2(48, y, 390, 28 + 26 * mini(4, sp.size())), Color(Hud.NAVY, 0.82), 6)
	h.text(Vector2(64, y + 15), "PARCIAIS", 17, Hud.GOLD, "texto_forte", -1)
	h.text(Vector2(422, y + 15), "líder", 15, Hud.DIM, "texto", 1)
	var de := maxi(0, sp.size() - 4)
	for k in range(de, sp.size()):
		var yy := y + 40.0 + 26.0 * (k - de)
		var volta := float(sp[k]) - (float(sp[k - 1]) if k > 0 else 0.0)
		var lider := 1.0e9
		for q: Dictionary in s.run:
			if (q["sp"] as Array).size() > k:
				lider = minf(lider, float(q["sp"][k]))
		var dif_ := float(sp[k]) - lider
		h.text(Vector2(64, yy), "%d m" % ((k + 1) * 50), 19, Hud.WHITE, "texto_forte", -1)
		h.text(Vector2(230, yy), Sport.fmt_time(float(sp[k])), 20, Hud.WHITE, "numero", 1)
		h.text(Vector2(316, yy), Sport.num(volta, 2), 20, Hud.TEAL, "numero", 1)
		h.text(Vector2(422, yy), "1º" if dif_ < 0.005 else "+" + Sport.num(dif_, 2), 20, Hud.GOLD if dif_ < 0.005 else Hud.CORAL, "numero", 1)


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


static func _submerso(s: Sport, h: Hud, r: Dictionary) -> void:
	var st: String = s.strokes[int(r["lap"])]
	var d: float = float(r["s"]) - int(r["lap"]) * 50.0
	if st == "peito":
		var mt := float(r["mt"])
		var alvo := maxf(0.2, float(r["alvo_t"]))
		if float(r["pull"]) < 0.0:
			h.ring(mt / alvo, absf(mt - alvo) < 0.14, "down", "BRAÇADA")
		else:
			var u := mt - float(r["pull"])
			h.ring(u / alvo, absf(u - alvo) < 0.14, "up", "PERNADA E SOBE")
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
	h.text(Vector2(x + 28, y + 28), "VOLTAS ACELERADAS  %sx" % Sport.num(s.vel_t, 0), 22, Hud.GOLD, "destaque", -1)
	h.text(Vector2(x + w - 28, y + 28), "PISCINA %d DE %d" % [lap + 1, s.laps], 24, Hud.WHITE, "numero", 1)
	h.text(Vector2(x + 28, y + 64), "%dº  ·  %s" % [s.lugar(s.me), _distancia(s)], 26, Hud.WHITE, "texto_forte", -1)
	h.text(Vector2(x + 28, y + 100), str(s.tecnica(r)).to_lower(), 20, Hud.TEAL, "texto_forte", -1)
	# degraus de ritmo
	var nomes := ["GUARDA", "LEVE", "PLANO", "FORTE", "TUDO"]
	for k in 5:
		var q := Rect2(x + w - 28 - 78.0 * (5 - k), y + 58, 72, 26)
		var on: bool = k - 2 == s.ritmo
		h.rect(q, (Hud.TEAL if k < 3 else Hud.CORAL) if on else Color(1, 1, 1, 0.13), 6)
		h.text(q.get_center() + Vector2(0, 1), nomes[k], 16, Hud.NAVY if on else Hud.DIM, "texto_forte")
	h.text(Vector2(x + w - 28, y + 104), "tanque para %s" % _autonomia(s, r), 19, Hud.WHITE, "texto", 1)
	h.hint("{up} {down} ritmo  ·  {y} técnica  ·  {a} assume o nado agora", h.H - 50, 24)
	if not s.alerta.is_empty():
		var i := int(s.alerta["i"])
		var gap := float(s.run[i]["s"]) - float(r["s"])
		var cx := h.W * 0.5
		h.slab(Rect2(cx - 330, y - 132, 660, 108), Color(Hud.CORAL, 0.96), 18)
		h.flag(str(s.people[i]["pais"]), Rect2(cx - 306, y - 112, 52, 36))
		h.text(Vector2(cx - 236, y - 94), "%s ATACA  (%s m %s)" % [str(s.people[i]["sobrenome"]).to_upper(), Sport.num(absf(gap), 1), "à frente" if gap > 0.0 else "atrás"], 28, Hud.WHITE, "destaque", -1, 0, 550)
		h.hint("{up} vai junto por 80 m  ·  {down} segue o seu ritmo", y - 50, 24)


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
	h.slab(Rect2(x, y, 350, 116), Color(Hud.NAVY, 0.88 * al), 14)
	h.text(Vector2(x + 20, y + 24), "FALTAM %d m" % roundi(s.total - float(r["s"])), 22, Color(Hud.GOLD, al), "destaque", -1)
	h.text(Vector2(x + 20, y + 54), "%dº  ·  %s" % [s.lugar(s.me), _distancia(s)], 21, Color(Hud.WHITE, al), "texto_forte", -1, 0, 320)
	h.text(Vector2(x + 20, y + 84), "Tanque para %s" % _autonomia(s, r), 20, Color(Hud.TEAL, al), "texto_forte", -1, 0, 320)


# ------------------------------------------------------------------ entre séries e escalação

static func _entre(s: Sport, h: Hud) -> void:
	var rows: Array = []
	for k in s.heat.size():
		var e: Dictionary = (s.heat[k] as Dictionary).duplicate()
		e["txt"] = "%s  ·  raia %d" % [e["txt"], int(s.SEED[k]) + 1]
		rows.append(e)
	h.board("ELIMINATÓRIA · raias da final", rows, 48.0, 48.0, 8, 520.0)
	h.hint("O melhor tempo nada na raia 4; as raias 1 e 8 pegam a marola da parede", -1, 26)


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
