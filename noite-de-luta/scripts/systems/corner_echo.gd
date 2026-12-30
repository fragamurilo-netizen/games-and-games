extends RefCounted
## O efeito do grito, em segundos de luta (4.23): o que o atleta fez depois da ordem contra o mesmo
## tempo antes dela. Só usa os lances que já apareceram na tela (`ls`, `st` e `pos` de cada um), então
## a faixa nunca conta o que quem assiste ainda não viu.

## Janela por velocidade, em segundos de luta. No normal é o tempo de ver acontecer.
const WINDOW := [20.0, 60.0, 90.0]
## Menos que isso não dá comparação.
const MIN_S := 6.0


## Números do round de um lado até o segundo `t`, pelo último lance mostrado.
static func _at(events: Array, side: int, t: float) -> Dictionary:
	var out := {"st": 1.0, "pos": "solto"}
	for ev: Dictionary in events:
		if float(ev.t) > t:
			break
		var ls: Array = ev.get("ls", [])
		if ls.size() == 2:
			out.merge(ls[side], true)
		out["st"] = float((ev.get("st", [1.0, 1.0]) as Array)[side])
		out["pos"] = String(ev.get("pos", "solto"))
	return out


static func _delta(a: Dictionary, b: Dictionary, key: String) -> int:
	return roundi(float(b.get(key, 0.0)) - float(a.get(key, 0.0)))


static func _on_top(pos: String, side: int) -> bool:
	return pos.begins_with("chao:") and int(pos.split(":")[2]) == side


## `events`: lances mostrados do round. Devolve {done, tone, text}; `done` quando a ordem já se
## cumpriu e não precisa esperar o fim da janela.
static func read(events: Array, side: int, key: String, from: float, now: float) -> Dictionary:
	var secs := maxi(1, roundi(now - from))
	var start := _at(events, side, from)
	var end := _at(events, side, now)
	var foe0 := _at(events, 1 - side, from)
	var foe1 := _at(events, 1 - side, now)
	var pos := String(end.pos)
	var floor_now := pos.begins_with("chao:")
	if _delta(start, end, "kd") > 0:
		return _out(true, 1, I18n.t("Knockdown em %d s.") % secs)
	match key:
		"calma":
			return _out(false, 1 if float(end.st) >= float(start.st) - 0.01 else 0,
				I18n.t("Fôlego de %d%% para %d%%.") % [roundi(100.0 * float(start.st)), roundi(100.0 * float(end.st))])
		"derruba":
			if _delta(start, end, "td") > 0:
				return _out(true, 1, I18n.t("Derrubou em %d s.") % secs)
			var tries := _delta(start, end, "td_att")
			return _out(false, -1 if tries > 1 else 0, _count(tries, "Tentou uma queda, sem sucesso.", "Tentou %d quedas, sem sucesso.", "Ainda procura a entrada."))
		"em_pe":
			if floor_now:
				return _out(true, -1, I18n.t("Foi parar no chão."))
			return _out(false, 1, _count(_delta(foe0, foe1, "td_att"), "Defendeu uma queda.", "Defendeu %d quedas.", "Segue em pé."))
		"finaliza":
			if _delta(start, end, "sub_att") > 0:
				return _out(true, 1, I18n.t("Foi para a finalização em %d s.") % secs)
			return _out(false, 0 if floor_now else -1, I18n.t("Ainda procura o encaixe.") if floor_now else I18n.t("Perdeu a posição."))
		"segura":
			var held := _delta(start, end, "ctrl")
			return _out(not floor_now, 1 if _on_top(pos, side) else -1, (I18n.t("%d s de controle.") % held) if _on_top(pos, side) else I18n.t("Perdeu a posição."))
		"solta", "levanta":
			if not floor_now:
				return _out(true, 1, I18n.t("Voltou em pé em %d s.") % secs)
			return _out(false, 0 if key == "solta" else -1, I18n.t("Segue por cima.") if _on_top(pos, side) else I18n.t("Segue por baixo."))
		"raspa":
			if _on_top(pos, side):
				return _out(true, 1, I18n.t("Virou a posição em %d s.") % secs)
			if not floor_now:
				return _out(true, 1, I18n.t("Voltou em pé em %d s.") % secs)
			return _out(false, -1, I18n.t("Segue por baixo."))
	# O resto é golpe: quantos entraram depois da ordem e quantos entravam antes.
	var part: String = {"corpo": "body", "perna": "legs", "corte": "head"}.get(key, "sig_land")
	var after := _delta(start, end, part)
	var span := minf(from, now - from)
	var text: String = {"body": I18n.t("%d no corpo em %d s."), "legs": I18n.t("%d na perna em %d s."), "head": I18n.t("%d no rosto em %d s.")}.get(part, I18n.t("%d golpes certos em %d s.")) % [after, secs]
	if after == 1 and part == "sig_land":
		text = I18n.t("Um golpe certo em %d s.") % secs
	if span < MIN_S:
		return _out(false, 1 if after > 0 else 0, text)
	var before := roundi(float(_delta(_at(events, side, from - span), start, part)) * (now - from) / span)
	return _out(false, signi(after - before), text + " " + I18n.t("Antes: %d.") % before)


static func _count(n: int, one: String, many: String, none: String) -> String:
	return I18n.t(none) if n <= 0 else (I18n.t(one) if n == 1 else I18n.t(many) % n)


static func _out(done: bool, tone: int, text: String) -> Dictionary:
	return {"done": done, "tone": tone, "text": text}
