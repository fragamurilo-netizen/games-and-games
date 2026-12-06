extends BaseScreen
## Assistente: quem toca a academia junto com você. Em cima, o contratado (rosto, os cinco
## atributos, forte e fraco); depois, área por área, o que fica com ele (um interruptor cada); o
## diário do que ele fez; e os candidatos do mercado, para contratar ou trocar. Ver Assistant.


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Assistente"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	StaffMarket.ensure_assistants(w)
	var s := Assistant.who(w)
	screen_subtitle = String(s["name"]) if not s.is_empty() else "Candidatos deste mês"
	UIManager.refresh_chrome()
	var c := reset()
	if not s.is_empty():
		c.add_child(_profile(w, s, true))
		var adv := _advice(w)
		if adv != null:
			c.add_child(adv)
		c.add_child(_areas(w, s))
		var lg := _log(w)
		if lg != null:
			c.add_child(lg)
	c.add_child(UIKit.section_header("Outros nomes no mercado" if not s.is_empty() else "Candidatos"))
	for cand: Dictionary in w.staff_market:
		if String(cand["role"]) == "assistente":
			c.add_child(_candidate(w, cand, not s.is_empty()))
	if not s.is_empty():
		var sid := int(s["id"])
		c.add_child(UIKit.button("Dispensar", "GhostButton", func():
			UIManager.confirm("Dispensar %s?" % String(s["name"]), "Custa duas semanas de salário.", "Dispensar", func():
				StaffMarket.fire(w, sid)
				GameManager.save_now()
				UIManager.refresh_chrome()
				refresh())))
	columnize(c, 0, 2)


## Rosto, nome, idade, salário, os cinco atributos e o jeito dele.
func _profile(w: GameWorld, s: Dictionary, mine: bool) -> Control:
	var t := w.user_team()
	var card := UIKit.card("CardHighlight" if mine else "Card", UITokens.S2)
	var h := UIKit.hbox(UITokens.S2)
	h.add_child(FightKit.staff_portrait(s, 96 if mine else 72, t.color1))
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UIKit.hbox(8)
	top.add_child(UIKit.flag(String(s.get("nation", "BRA")), 30))
	var n := UIKit.label(String(s["name"]), "H3")
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(n)
	v.add_child(top)
	v.add_child(UIKit.label("%d anos · %s/sem" % [int(s["age"]), Fmt.money(float(s["wage"]))], "Small"))
	var bw := Assistant.best_worst(s)
	v.add_child(UIKit.colored("Forte em " + String(Assistant.ATTR_NAMES[bw[0]]).to_lower(), UIColors.GREEN, "Caps"))
	v.add_child(UIKit.colored("Fraco em " + String(Assistant.ATTR_NAMES[bw[1]]).to_lower(), UIColors.RED, "Caps"))
	h.add_child(v)
	card.add_child(h)
	var at := Assistant.attrs_of(s)
	for k: String in Assistant.ATTRS:
		card.add_child(_attr_row(String(Assistant.ATTR_NAMES[k]), int(at[k])))
	return UIKit.card_panel(card)


func _attr_row(name: String, v: int) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	var l := UIKit.label(name, "Small")
	l.custom_minimum_size.x = 210
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(l)
	var col := UIColors.GREEN if v >= 70 else (UIColors.GOLD if v >= 45 else UIColors.RED)
	var b := UIKit.bar(float(v), 100.0, col, 12)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	var n := UIKit.label(str(v), "Caps")
	n.custom_minimum_size.x = 44
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(n)
	return h


## Um interruptor por área, com o atributo que manda nela.
func _areas(w: GameWorld, s: Dictionary) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var head := UIKit.hbox(8)
	var tl := UIKit.label("Delegar", "Section")
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tl)
	var all_on := Assistant.count_on(w) == Assistant.AREAS.size()
	var flip := UIKit.button("Retomar tudo" if all_on else "Delegar tudo", "GhostButton", func():
		Assistant.set_all(w, not all_on)
		GameManager.save_now()
		refresh())
	head.add_child(flip)
	card.add_child(head)
	var at := Assistant.attrs_of(s)
	for a: Array in Assistant.AREAS:
		var key := String(a[0])
		var h := UIKit.hbox(UITokens.S2)
		h.custom_minimum_size.y = UITokens.H_ROW
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(UIKit.label(String(a[1]), "H3"))
		var av := int(at[String(a[2])])
		v.add_child(UIKit.colored("%s %d" % [String(Assistant.ATTR_NAMES[String(a[2])]), av], UIColors.GREEN if av >= 70 else (UIColors.GOLD if av >= 45 else UIColors.RED), "Caps"))
		h.add_child(v)
		var sw := CheckButton.new()
		sw.button_pressed = Assistant.on(w, key)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.toggled.connect(func(on: bool):
			Assistant.set_area(w, key, on)
			GameManager.save_now()
			refresh.call_deferred())
		h.add_child(sw)
		card.add_child(h)
	return UIKit.card_panel(card)


## O diário: o que ele fez nas últimas semanas, o mais novo primeiro. Erro em vermelho.
## O que ele recomenda nas áreas que continuam com o jogador (cada linha leva ao lugar certo).
func _advice(w: GameWorld) -> Control:
	var lst := Assistant.advice(w)
	if lst.is_empty():
		return null
	var card := UIKit.card("CardHighlight", UITokens.S1)
	card.add_child(UIKit.label("Recomendações", "Section"))
	for a: Dictionary in lst:
		var act := String(a["act"])
		var arg: Dictionary = a["arg"]
		var row := UIKit.hbox(8)
		var l := UIKit.label(String(a["t"]), "Body", true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if act != "":
			var ic := UIKit.icon_rect("forward", 18, UIColors.DIM)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(ic)
		var cb := Callable()
		if act != "":
			cb = func(): _go(act, arg)
		card.add_child(UIKit.tap_row(row, cb))
	return UIKit.card_panel(card)


static func _go(act: String, arg: Dictionary) -> void:
	match act:
		"offer":
			UIManager.push("offer", {"id": int(arg["id"])})
		"fighter":
			UIManager.push("fighter", {"id": int(arg["id"])})
		"gym":
			UIManager.switch_area("gym")
		"market":
			UIManager.switch_area("market")


func _log(w: GameWorld) -> Control:
	var lst := Assistant.recent(w, 14)
	if lst.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Diário", "Section"))
	for e: Dictionary in lst:
		card.add_child(entry(w, e))
	return UIKit.card_panel(card)


## Uma anotação: a área e a semana em cima, o que ele fez embaixo.
static func entry(w: GameWorld, e: Dictionary) -> Control:
	var v := UIKit.vbox(0)
	var area := String(e.get("a", ""))
	var wk := int(e["wk"])
	var when := "Esta semana" if wk == w.week else "Semana de " + GameWorld.week_short(wk)
	var top := UIKit.hbox(8)
	if area != "":
		top.add_child(UIKit.kicker(Assistant.area_name(area), UIColors.GOLD))
	var wl := UIKit.label(when, "Caps")
	wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(wl)
	v.add_child(top)
	var k := int(e.get("k", 0))
	v.add_child(UIKit.colored(String(e["t"]), UIColors.RED if k < 0 else UIColors.TEXT, "Body", true))
	return v


## Candidato do mercado: o perfil e o botão de contratar (ou trocar pelo atual).
func _candidate(w: GameWorld, cand: Dictionary, swap: bool) -> Control:
	var box := UIKit.vbox(UITokens.S1)
	box.add_child(_profile(w, cand, false))
	var cur := Assistant.who(w)
	var b := UIKit.button("Trocar por %s" % String(cand["name"]).split(" ")[0] if swap else "Contratar", "PrimaryButton" if not swap else "GhostButton", func():
		var body := "Salário de %s por semana." % Fmt.money(float(cand["wage"]))
		if swap:
			body = "%s sai e recebe duas semanas de salário. %s" % [String(cur["name"]), body]
		UIManager.confirm("Contratar %s?" % String(cand["name"]), body, "Contratar", func():
			var t := w.user_team()
			var sev := float(cur.get("wage", 0.0)) * 2.0 if swap else 0.0
			if t.balance - sev < float(cand["wage"]) * 4.0:
				UIManager.toast("Caixa curto: contratar pede pelo menos quatro semanas de salário em caixa.", UIColors.RED)
				return
			var keep: Dictionary = (w.assist.get("areas", {}) as Dictionary).duplicate()
			if swap and not Assistant.who(w).is_empty():
				StaffMarket.fire(w, int(Assistant.who(w)["id"]))
			var err := StaffMarket.hire(w, cand)
			if err != "":
				UIManager.toast(err, UIColors.RED)
			else:
				# Quem chega herda as áreas que já estavam delegadas.
				w.assist["areas"] = keep
				Assistant.run(w)
				Sfx.play("sign", -4.0)
				UIManager.toast("%s contratado." % String(cand["name"]), UIColors.GREEN)
				GameManager.save_now()
			UIManager.refresh_chrome()
			refresh()))
	box.add_child(b)
	return box
