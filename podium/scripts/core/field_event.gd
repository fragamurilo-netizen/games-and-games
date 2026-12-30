class_name FieldEvent
extends Sport
## Provas de tentativas: cada atleta tem algumas chances e vale a melhor marca (ou a soma).
## O esporte escreve _begin(n) e chama done(marca) (menor que 0 = queimou).

var tries := 3
var attempt := 0
var marks: Array = []              # por pessoa: lista de marcas
var acting := false
var sum_mode := false
var unit := "m"
var dec := 2
var span := [7.6, 8.6]             # marca do mais fraco e do mais forte
var foul_chance := 0.14
var wait_t := 0.0
var lowest := false
var wait_len := 3.0                # pausa entre tentativas
var quiet := false                 # sem aviso grande a cada marca (tiros)

# ---- formato de final (opcional; desligado, nada muda para quem já usa esta base) ----
var final_fmt := false             # rodadas com ordem de chamada, corte e rivais em cena
var cut_at := 3                    # rodadas antes do corte
var cut_n := 4                     # quantos seguem depois do corte
var order: Array = []              # quem tenta na rodada, em ordem
var turn_i := 0
var round_n := 0
var now_i := -1                    # quem está tentando agora
var cut_done := false
var cut_on := true                 # false: rodadas em ordem, sem corte (tries fica como o esporte definiu)
var telas: Array[PainelLed] = []   # as duas faces do placar de campo
# ---- escolha antes da tentativa (opcional) ----
var menu: Array = []               # linhas {t: título, o: [opções], s: escolhida, d: [explicações]}
var menu_row := 0
var menu_cb := Callable()
var menu_title := ""
var menu_t := 0.0


func _play() -> void:
	for p: Dictionary in people:
		marks.append([])
	if ev["p"].has("tent"):
		# prova de decatlo ou heptatlo: poucas tentativas, sem corte
		cut_on = false
		tries = int(ev["p"]["tent"])
	if final_fmt:
		if cut_on:
			tries = cut_at * 2
		for i in people.size():
			order.append(i)
		for i in range(order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: int = order[i]
			order[i] = order[j]
			order[j] = tmp
		turn_i = -1
		_next_turn()
		return
	next_attempt()


func next_attempt() -> void:
	acting = true
	wait_t = 0.0
	_begin(attempt)


func _begin(_n: int) -> void:
	pass


func done(m: float, note := "") -> void:
	if not acting:
		return
	acting = false
	wait_t = 0.0
	marks[me].append(m)
	var b4 := best(me, attempt)
	if m < 0.0:
		hud.say("QUEIMOU" if note == "" else note, "Tentativa %d de %d" % [attempt + 1, tries], Hud.CORAL, 2.0)
		Sfx.aww(0.6)
	elif quiet:
		pass
	else:
		var sub := note
		if not sum_mode and m > b4 and attempt > 0:
			sub = "SUA MELHOR MARCA" + ("" if note == "" else " · " + note)
		hud.say(Sport.num(m, dec) + " " + unit, sub, Hud.GOLD, 2.4)
		cheer(clampf(inverse_lerp(float(span[0]) * 0.9, float(span[1]), m), 0.2, 1.0))
	if final_fmt:
		attempt += 1
		after(wait_len, _next_turn)
		return
	_rivals_try()
	attempt += 1
	after(wait_len, _advance)


## Nas combinadas só aparece quem interessa à conta geral (p["cena"], um por rodada); a marca dos outros sai na hora.
func fora_de_cena(i: int) -> bool:
	if not ev["p"].has("cena"):
		return false
	var c: Array = ev["p"]["cena"]
	return c.is_empty() or int(c[round_n % c.size()]) != i


## Entrada para a tentativa. Nas combinadas a transmissão corta para o atleta já ao lado da marca, sem a volta a pé.
func entra(i: int, mark: Vector3, yaw: float, cb: Callable, via := Vector3.INF) -> void:
	if ev["p"].has("tent"):
		_routes.erase(i)
		var a := ath[i]
		a.emote_stop()
		a.ik = {}
		a.layers = {}
		a.hip_offset = Vector3.ZERO
		a.hip_turn = Quaternion.IDENTITY
		a.position = mark + Vector3(-1.4, 0, -0.5)
		a.rotation.y = atan2(1.4, 0.5)
		a.play("parado", {"blend": 0.0})
		var o := a.position + Vector3.UP * a.hip_h
		cam.cut(o + Vector3(2.7, 1.65, 5.3), o, 43)
		via = Vector3.INF
	approach(i, mark, yaw, cb, via)


## Abre mão da tentativa: poupa as pernas (combinadas).
func passa_tentativa() -> void:
	if not acting:
		return
	acting = false
	marks[me].append(-2.0)
	hud.pop("PASSOU A TENTATIVA: PERNAS POUPADAS", Hud.WHITE)
	attempt += 1
	after(0.5, _next_turn)


## O atleta reage à marca que acabou de sair (já anotada). m negativo: tentativa queimada.
func reacao(i: int, m: float) -> void:
	if not draw_anim or i < 0 or i >= ath.size():
		return
	var nota := -0.85
	if m >= 0.0:
		var antes := best(i, marks[i].size() - 1)
		var melhor := m > antes and antes > 0.0
		var lider: Dictionary = standings()[0]
		nota = Reage.nota_marca(inverse_lerp(float(span[0]) * 0.98, float(span[1]), m), melhor, int(lider.get("i", -1)) == i and m >= best(i) and round_n + attempt > 0)
	Reage.lance(ath[i], nota)


func _rivals_try() -> void:
	for i in people.size():
		if i != me:
			marks[i].append(rival_mark(i))


func rival_mark(i: int) -> float:
	# Saltos horizontais e lançamentos. Sem marca válida vale
	# assegurar uma tentativa. Depois do corte dá para arriscar.
	var risk := athlete_plan(i)
	if not marks[i].is_empty():
		if best(i) < 0.0:
			risk = -1.0
		elif marks[i].size() >= tries - 1:
			risk = 1.0
	# quem é regular queima menos; na última rodada a cabeça pesa
	decisivo = 1.0 if marks[i].size() >= tries - 1 else 0.3
	if rng.randf() < foul_chance * (1.0 + 0.43 * risk) * (1.35 - 0.6 * dom(i, "consistencia")):
		return -1.0
	var u := clampf((_na_tentativa(i) - 0.35) / 0.65, 0.0, 1.05)
	var speed := 0.042 if ev["script"] == "field_throw" else 0.034
	var q := u + rng.randfn(-0.12 + speed * risk, 0.14 + 0.025 * risk)
	return lerpf(float(span[0]), float(span[1]), clampf(q, -0.2, 1.08))


## Nível de people[i] nesta tentativa: a força geral puxada pelo fundamento que ela mais cobrou (a corrida, o impulso, o
## giro...) e pelos nervos. Quem tem um ponto fraco oscila mais.
func _na_tentativa(i: int) -> float:
	var f := power(i)
	var w := Atributos.pesos(str(people[i].get("mod", "")))
	if w.is_empty():
		return f
	var ks := w.keys()
	return (f + 0.35 * (dom(i, str(ks[rng.randi() % ks.size()])) - f)) * lerpf(1.0, nervo(i), 0.5)


func _advance() -> void:
	if attempt >= tries:
		finish(standings(), 1.0)
	else:
		next_attempt()


func best(i: int, upto := 99) -> float:
	var b := -1.0
	var s := 0.0
	for k in mini(upto, marks[i].size()):
		var m := float(marks[i][k])
		b = maxf(b, m)
		s += maxf(m, 0.0)
	return s if sum_mode else b


func standings() -> Array:
	var rows: Array = []
	for i in people.size():
		var b := best(i)
		rows.append({"p": people[i], "valor": b, "txt": Sport.num(b, dec) if b >= 0.0 else "sem marca", "i": i, "v2": second(i)})
	if final_fmt:
		# empate na melhor marca: decide a segunda melhor
		rows.sort_custom(func(a: Dictionary, c: Dictionary) -> bool:
			if not is_equal_approx(float(a["valor"]), float(c["valor"])):
				return float(a["valor"]) > float(c["valor"])
			return float(a["v2"]) > float(c["v2"]))
		return rows
	return Sport.rank(rows)


## Segunda melhor marca (desempate).
func second(i: int) -> float:
	var l: Array = (marks[i] as Array).duplicate()
	l.sort()
	return float(l[-2]) if l.size() > 1 else -1.0


# ------------------------------------------------------------------ formato de final

## Passa a vez: próximo da ordem, fim de rodada, corte e fim da prova.
func _next_turn() -> void:
	if phase != "play":
		return
	turn_i += 1
	if turn_i >= order.size():
		turn_i = 0
		round_n += 1
		if round_n >= tries:
			now_i = -1
			finish(standings(), 1.0)
			return
		if cut_on and round_n == cut_at and not cut_done:
			cut_done = true
			var st := standings()
			order = []
			for k in range(mini(cut_n, st.size()) - 1, -1, -1):
				order.append(int(st[k]["i"]))
			_cut(order.has(me))
			if not order.has(me):
				# fora do corte: os outros terminam sem o jogador ver
				for r in range(cut_at, tries):
					for i: int in order:
						marks[i].append(rival_mark(i))
				now_i = -1
				finish(standings(), 2.6)
				return
	now_i = int(order[turn_i])
	if now_i == me:
		attempt = round_n
		next_attempt()
	else:
		_rival_turn(now_i)


## Aviso do corte. O esporte pode trocar.
func _cut(inside: bool) -> void:
	if inside:
		hud.say("CLASSIFICADO", "Os %d melhores fazem mais %d tentativas, do pior para o melhor" % [cut_n, tries - cut_at], Hud.TEAL, 2.6)
	else:
		hud.say("FORA DO CORTE", "Só os %d melhores seguem" % cut_n, Hud.CORAL, 2.4)


## Tentativa de um rival. Padrão: só a marca. O esporte mostra em cena e chama rival_done.
func _rival_turn(i: int) -> void:
	rival_done(i, rival_mark(i), 0.25)


func rival_done(i: int, m: float, wait := 0.6) -> void:
	marks[i].append(m)
	after(wait, _next_turn)


## Colocação atual de alguém (1 = líder).
func place_of(i: int) -> int:
	var st := standings()
	for k in st.size():
		if int(st[k]["i"]) == i:
			return k + 1
	return st.size()


## Placar de LED do gramado: quem tenta, as marcas da série, a colocação e o vento. mark é a marca que acabou de sair
## (ainda pode não estar em marks); vazia enquanto o atleta se prepara. extra troca qualquer campo (salto com barra).
func mostra_campo(i: int, mark: String, good := true, extra := {}) -> void:
	if telas.is_empty():
		return
	var d := {"titulo": str(ev["prova"]).to_upper(), "fase": fase_txt("FINAL")}
	if i >= 0:
		var p: Dictionary = people[i]
		var minhas: Array = marks[i].duplicate() if i < marks.size() else []
		var saiu := mark != "" and (not good or mark.replace(",", ".").is_valid_float())
		if saiu and minhas.size() <= round_n:
			minhas.append(mark.replace(",", ".").to_float() if good else -1.0)
		var txt: Array = []
		var boas: Array = []
		var melhor := -1.0
		for m: Variant in minhas:
			var v := float(m)
			txt.append(Sport.num(v, dec) if v >= 0.0 else "X")
			boas.append(v >= 0.0)
			melhor = maxf(melhor, v)
		var pos := 0
		if melhor >= 0.0:
			pos = 1
			for k in people.size():
				if k != i and k < marks.size() and best(k) > melhor:
					pos += 1
		var rm := float(ev.get("rm", 1.0e9))
		d.merge({"cod": str(p["pais"]), "nome": str(p["sobrenome"]).to_upper(), "num": str(int(p.get("num", i + 1)) + 100), "tent": round_n, "total": tries, "marcas": txt, "boas": boas,
			"marca": mark if saiu else (Sport.num(melhor, dec) if melhor >= 0.0 else "—"), "boa": good, "pos": pos,
			"recorde": saiu and good and unit == "m" and mark.replace(",", ".").to_float() > rm}, true)
	d.merge(extra, true)
	for t in telas:
		t.muda(d)


# ------------------------------------------------------------------ escolha antes da tentativa

func menu_open(rows: Array, cb: Callable, title := "") -> void:
	menu = rows
	menu_row = 0
	menu_cb = cb
	menu_title = title
	menu_t = 0.0


func menu_on() -> bool:
	return not menu.is_empty()


## Lê as direções e o botão. Chame a cada quadro enquanto menu_on().
func menu_step(dt: float) -> void:
	if menu.is_empty():
		return
	menu_t += dt
	if Ctl.hit("up"):
		menu_row = posmod(menu_row - 1, menu.size())
		Sfx.play("bipe_fino", 0.4)
	if Ctl.hit("down"):
		menu_row = posmod(menu_row + 1, menu.size())
		Sfx.play("bipe_fino", 0.4)
	var r: Dictionary = menu[menu_row]
	var n: int = (r["o"] as Array).size()
	var d := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	if Ctl.pad:
		d += int(Ctl.hit("r")) - int(Ctl.hit("l"))
	if d != 0:
		r["s"] = clampi(int(r["s"]) + d, 0, n - 1)
		Sfx.play("bipe_fino", 0.5, 1.2)
	if menu_t > 0.25 and Ctl.hit("a"):
		menu_pick([])


## Fecha a escolha. sel (opcional) troca as opções antes: é como o robô escolhe.
func menu_pick(sel: Array) -> void:
	if menu.is_empty():
		return
	var out: Array = []
	for k in menu.size():
		if k < sel.size():
			menu[k]["s"] = clampi(int(sel[k]), 0, (menu[k]["o"] as Array).size() - 1)
		out.append(int(menu[k]["s"]))
	var cb := menu_cb
	menu = []
	Sfx.play("ok", 0.5)
	cb.call(out)


func menu_draw(h: Hud) -> void:
	if menu.is_empty():
		return
	var w := 860.0
	var rh := 86.0
	var x := h.W * 0.5 - w * 0.5
	var y := h.H - 150.0 - rh * menu.size()
	if menu_title != "":
		h.slab(Rect2(x, y - 50, w, 44), Hud.CORAL, 12)
		h.text(Vector2(h.W * 0.5, y - 28), menu_title, 26, Hud.WHITE, "destaque")
	for k in menu.size():
		var r: Dictionary = menu[k]
		var on := k == menu_row
		var yy := y + k * rh
		h.slab(Rect2(x, yy, w, rh - 6), Color(Hud.NAVY2 if on else Hud.NAVY, 0.93), 12)
		if on:
			h.slab(Rect2(x - 6, yy, 10, rh - 6), Hud.GOLD, 12)
		h.text(Vector2(x + 26, yy + 22), str(r["t"]), 21, Hud.DIM, "texto_forte", -1)
		var opts: Array = r["o"]
		var ow := (w - 230.0) / opts.size()
		for j in opts.size():
			var sel := j == int(r["s"])
			var rc := Rect2(x + 210 + j * ow, yy + 8, ow - 10, 36)
			h.rect(rc, Hud.TEAL if sel else Color(1, 1, 1, 0.10), 6)
			h.text(rc.get_center(), str(opts[j]), 22, Hud.NAVY if sel else Hud.WHITE, "texto_forte", 0, 0, ow - 20)
		var ds: Array = r.get("d", [])
		if int(r["s"]) < ds.size():
			h.text(Vector2(x + 210, yy + 62), str(ds[int(r["s"])]), 19, Hud.WHITE if on else Hud.DIM, "texto", -1, 0, w - 230)
	h.hint(("{up} {down} linha  ·  " if menu.size() > 1 else "") + "{left} {right} troca  ·  {a} confirma", h.H - 50, 24)


func draw_board(h: Hud) -> void:
	if marks.is_empty():
		return
	h.board(str(ev["prova"]), standings())
	var x := h.W - 48.0
	h.slab(Rect2(x - 250, 48, 250, 44), Hud.CORAL, 12)
	h.text(Vector2(x - 125, 70), "TENTATIVA %d/%d" % [mini((round_n if final_fmt else attempt) + 1, tries), tries], 26, Hud.WHITE, "destaque")
	for k in marks[me].size():
		var m := float(marks[me][k])
		h.slab(Rect2(x - 250, 96 + k * 40, 250, 37), Color(Hud.NAVY, 0.88), 12)
		h.text(Vector2(x - 125, 115 + k * 40), Sport.num(m, dec) + " " + unit if m >= 0.0 else ("X" if m > -1.5 else "passou"), 25, Hud.WHITE if m >= 0.0 else Hud.CORAL, "numero")
