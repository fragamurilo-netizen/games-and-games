extends RefCounted
const OfferPreview := preload("res://scripts/ui/components/offer_preview.gd")

## Componentes dos menus da carreira. As áreas de toque incluem a legenda e o ícone.

static func _link(inner: Control, cb: Callable, label: String, detail: String = "", bg := Color.TRANSPARENT) -> PanelContainer:
	var row := UIKit.tap_row(inner, cb)
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	row.add_theme_stylebox_override(&"panel", style)
	var tap := row.find_child("Tap", true, false) as Button
	tap.accessibility_name = label
	tap.accessibility_description = detail
	tap.tooltip_text = detail
	row.custom_minimum_size.y = UITokens.H_BUTTON
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row


## Duas colunas no celular. Em colunas estreitas do tablet cada título ainda pode quebrar.
## Cada entrada contém ícone, título, ação e, se preciso, descrição e contador. Em número ímpar, a
## última ocupa a linha inteira, sem buraco ao lado.
static func grid(items: Array, width: float, directory := false) -> VBoxContainer:
	var g := UIKit.vbox(2)
	var cols := 2 if width >= 462 else 1
	var line: HBoxContainer
	for entry: Array in items:
		var h := UIKit.hbox(UITokens.S2)
		var pending := entry.size() > 4 and int(entry[4]) > 0
		h.add_child(UIKit.icon_rect(String(entry[0]), 27 if directory else 30, UIColors.MUTED if directory and not pending else UIColors.ACCENT))
		var text := UIKit.label(String(entry[1]), "H3", true)
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(text)
		if pending:
			var note := UIKit.kicker(str(entry[4]), UIColors.RED)
			note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			h.add_child(note)
		var detail := String(entry[3]) if entry.size() > 3 else ""
		var row := _link(UIKit.margin(h, 13, 5, 10, 5), entry[2], entry[1], detail, UIColors.SURFACE)
		if directory:
			row.custom_minimum_size.y = 66
			text.add_theme_font_override(&"font", Fonts.ui(660, 91))
			text.add_theme_font_size_override(&"font_size", 23)
		if line == null or line.get_child_count() >= cols:
			line = UIKit.hbox(2)
			g.add_child(line)
		line.add_child(row)
	return g


## Faixa da academia. O primeiro toque já abre a ficha. Nos recentes, preserva o cartel
## e a categoria. No elenco, a cor e o texto identificam os atletas que precisam de descanso.
static func faces(w: GameWorld, athletes: Array, width: float, mode: String) -> Control:
	var row := UIKit.hbox(UITokens.S1)
	var px := clampi(int((width + 6) / maxi(1, athletes.size())) - 10, 64, 92 if mode == "recent" else 96)
	for f: Fighter in athletes:
		var fid := f.id
		var tile := UIKit.vbox(0)
		tile.add_child(FightKit.cutout(w, f, px, false, 1.14))
		var nm := UIKit.fit_font(UIKit.label(f.short_name(), "Section"), UITokens.F_BODY_SMALL)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tile.add_child(nm)
		var team := w.team(f.team_id)
		var div := Matchmaker.division_short(f.division)
		var detail := "%s · %s" % [f.display_name(), div]
		var sub := div
		var color := UIColors.ON_INK_MUTED
		if mode == "team":
			sub = "%d%%" % roundi(f.condition)
			color = UIColors.GREEN if f.condition >= 85 else UIColors.ORANGE
			if not f.injury.is_empty():
				sub = I18n.t("Lesão")
				color = UIColors.RED
			elif f.suspension > 0 or int(f.dope.get("left", 0)) > 0:
				sub = I18n.t("Suspensão")
				color = UIColors.RED
			detail += " · " + sub
		elif mode == "recent":
			detail += " · " + f.record_text()
			if team != null:
				detail += " · " + team.name
			if f.retired:
				sub = I18n.t("Aposentado")
				detail += " · " + sub
		var info := UIKit.fit_font(UIKit.colored(sub, color, "Small"), UITokens.F_CAPTION)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(info)
		if mode == "team":
			var readiness := UIKit.bar(f.condition, 100, color, 6)
			tile.add_child(readiness)
		if mode == "recent":
			var rec := UIKit.fit_font(UIKit.colored(f.record_text(), UIColors.ON_INK_MUTED, "Caps"), UITokens.F_CAPTION)
			rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tile.add_child(rec)
		var go := func(): UIManager.push("fighter", {"id": fid})
		row.add_child(_link(tile, go, f.display_name(), detail))
	return row


static func decisions(w: GameWorld, refresh: Callable, limit: int, skip: Array = []) -> Control:
	var all := Inbox.pending(w)
	var pending := all.filter(func(m: Dictionary) -> bool:
		return not skip.has(String(m.get("key", "")).get_slice(":", 0)))
	var v := UIKit.vbox(UITokens.S1)
	var head := UIKit.hbox(UITokens.S2)
	var title := I18n.t("Para resolver") + " (%d)" % all.size() if not all.is_empty() else I18n.t("Em dia")
	head.add_child(UIKit.icon_rect("mail" if not all.is_empty() else "check", 30, UIColors.ACCENT if not all.is_empty() else UIColors.GREEN))
	var label := UIKit.fit_font(UIKit.label(title, "Section"), UITokens.F_BODY_SMALL)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(label)
	head.add_child(UIKit.colored(I18n.t("Caixa de entrada"), UIColors.ACCENT, "H3"))
	head.add_child(UIKit.icon_rect("forward", 20, UIColors.ACCENT))
	v.add_child(_link(head, func(): UIManager.push("inbox"), I18n.t("Caixa de entrada"), title))
	for m: Dictionary in pending.slice(0, limit):
		var offer := _offer(w, m, refresh) if m.act == "offer" else null
		v.add_child(offer if offer != null else InboxKit.decide_card(w, m, refresh))
	return v

## Propostas individuais. Mostra as duas bolsas e o prazo, sem cortar a frase na
## metade. A caixa ainda controla a aceitação, a recusa e o estado de leitura.
static func _offer(w: GameWorld, m: Dictionary, refresh: Callable) -> Control:
	var id := int(m.arg.get("id", -1))
	for offer: Dictionary in w.offers:
		if int(offer.id) != id:
			continue
		var me := w.fighter(int(offer.fighter))
		var other := w.fighter(int(offer.opp))
		if me == null or other == null:
			return null
		var card := UIKit.card("Card", UITokens.S1)
		var h := UIKit.hbox(UITokens.S2)
		var faces_row := UIKit.hbox(2)
		faces_row.add_child(FightKit.portrait(w, me, 54, UIColors.CORNER_RED))
		faces_row.add_child(FightKit.portrait(w, other, 54, UIColors.CORNER_BLUE))
		h.add_child(faces_row)
		var desc := UIKit.vbox(0)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var left := int(offer.expires) - w.week
		var expiry := I18n.t("Vence nesta semana") if left <= 0 else I18n.t("Prazo de %d sem.") % left
		desc.add_child(UIKit.fit_font(UIKit.kicker("%s   /   %s" % [m["from"], expiry], UIColors.ACCENT), UITokens.F_CAPTION))
		desc.add_child(UIKit.fit_font(UIKit.label(m.t, "H3"), UITokens.F_BODY_SMALL))
		var pay := I18n.t("%s + %s por vitória") % [Fmt.money(float(offer.show)), Fmt.money(float(offer.win))]
		desc.add_child(UIKit.fit_font(UIKit.label(pay, "Small"), UITokens.F_CAPTION))
		h.add_child(desc)
		card.add_child(_link(h, InboxKit.run.bind(w, m, refresh), m.t, m.x))
		var actions := UIKit.hbox(UITokens.S1)
		OfferPreview.append_to(card, w, offer, true)
		for spec: Dictionary in InboxKit.buttons(w, m, refresh):
			var button := UIKit.button(spec.text, InboxKit.card_style(spec.style), spec.cb)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.size_flags_stretch_ratio = 1.4 if spec.style == "PrimaryButton" else 1.0
			button.custom_minimum_size.y = UITokens.H_BUTTON_SM
			button.clip_text = true
			actions.add_child(button)
		card.add_child(actions)
		return UIKit.card_panel(card)
	return null
