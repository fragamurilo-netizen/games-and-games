class_name PressKit
extends RefCounted
## Peças da semana da luta do empresário (regras em Press): a coletiva no cartaz da noite, no
## Início, e a entrevista no octógono no resultado da luta. Cada uma é uma decisão de um toque:
## quem fala, o que ele disse e, depois da escolha, a manchete e o que mexeu.


## A fala de alguém: o rosto pequeno, o nome e a frase entre aspas.
static func line(w: GameWorld, f: Fighter, text: String, tone: Color) -> HBoxContainer:
	var h := UIKit.hbox(UITokens.S2)
	var p := FightKit.portrait(w, f, 56, tone)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(p)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := UIKit.colored(f.short_name(), tone, "Caps")
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(n)
	v.add_child(quote(text, "Body"))
	h.add_child(v)
	return h


## Uma pergunta da imprensa: o que o atleta disse (quando disse), quem pergunta e a pergunta.
static func ask(w: GameWorld, topic: Dictionary) -> VBoxContainer:
	var v := UIKit.vbox(UITokens.S1)
	var f := w.fighter(int(topic.get("fighter", -1))) if int(topic.get("fighter", -1)) >= 0 else null
	if f != null and String(topic.get("diz", "")) != "":
		v.add_child(line(w, f, String(topic["diz"]), UIColors.MUTED))
	var who := String(topic.get("quem", ""))
	v.add_child(UIKit.kicker(I18n.t("Pergunta da imprensa") if who == "" else I18n.t("%s, do Combate, pergunta") % who))
	v.add_child(UIKit.label(String(topic.get("pergunta", "")), "H3", true))
	return v


## Frase entre aspas, traduzida antes de ganhar as aspas.
static func quote(text: String, variation: String = "Small") -> Label:
	var q := UIKit.label("“%s”" % I18n.t(text), variation, true)
	q.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return q


## O que a escolha mexeu: [[texto, bom?], ...] em fila, verde para cima e vermelho para baixo.
static func effects(fx: Array) -> HFlowContainer:
	var fl := UIKit.flow(UITokens.S2)
	for e: Array in fx:
		var good := bool(e[1])
		var col := UIColors.GREEN if good else UIColors.RED
		var chip := PanelContainer.new()
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color(col, 0.12)
		cs.content_margin_left = 8
		cs.content_margin_right = 10
		cs.content_margin_top = 2
		cs.content_margin_bottom = 2
		chip.add_theme_stylebox_override(&"panel", cs)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := UIKit.hbox(4)
		var ic := UIKit.icon_rect("plus" if good else "minus", 16, col)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		h.add_child(UIKit.colored(String(e[0]), col, "Caps"))
		chip.add_child(h)
		fl.add_child(chip)
	return fl


## As escolhas de uma decisão: título, a frase que ele vai dizer e o que ela mexe.
## Cada uma é um cartão de toque: o ícone da postura, o nome em caixa alta, a frase grande entre
## aspas e, embaixo, o que ela mexe (verde sobe, vermelho desce), antes de escolher.
static func option(o: Dictionary, cb: Callable) -> PanelContainer:
	var h := UIKit.hbox(UITokens.S2)
	var tile := PanelContainer.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = UIColors.L_RED
	tile.add_theme_stylebox_override(&"panel", ts)
	tile.custom_minimum_size = Vector2(52, 52)
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var ic := UIKit.icon_rect(String(o.get("icon", "chat")), 28, Color.WHITE)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_child(ic)
	h.add_child(tile)
	var v := UIKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := UIKit.label(String(o["title"]), "Section", true)
	t.uppercase = true
	t.add_theme_font_size_override(&"font_size", 26)
	v.add_child(t)
	v.add_child(quote(String(o["quote"]), "Body"))
	var fx: Array = o.get("fx", [])
	if not fx.is_empty():
		v.add_child(effects(fx))
	elif String(o.get("tag", "")) != "":
		v.add_child(UIKit.colored(String(o["tag"]), UIColors.MUTED, "Caps", true))
	var fit := int(o.get("fit", 0))
	if fit != 0:
		var note := I18n.t("Combina com o atleta. A moral sobe.") if fit > 0 else I18n.t("Foge do perfil. A moral cai.")
		v.add_child(UIKit.colored(note, UIColors.GREEN if fit > 0 else UIColors.ORANGE, "Small", true))
	h.add_child(v)
	var arrow := UIKit.icon_rect("forward", 24, UIColors.DIM)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(arrow)
	var row := UIKit.tap_row(h, cb)
	# Cartão com contorno fino: parece botão, não texto solto.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.04) if not UIColors.light else UIColors.SURFACE
	sb.border_color = UIColors.LINE
	sb.set_border_width_all(1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	row.add_theme_stylebox_override(&"panel", sb)
	return row


static func _tone(b: Bout, f: Fighter) -> Color:
	return UIColors.CORNER_RED if f.id == b.a else UIColors.CORNER_BLUE


# --- Coletiva ------------------------------------------------------------------------------

## O bloco da coletiva para o cartaz da noite (vazio quando não há coletiva desta luta).
static func presser_block(w: GameWorld, b: Bout, on_change: Callable) -> Control:
	var me := Press.mine(w, b)
	if me == null or (not Press.done(b) and not Press.presser_open(w, b)):
		return null
	var opp := w.fighter(b.other(me.id))
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.kicker("Coletiva", UIColors.GOLD))
	v.add_child(line(w, opp, Press.opp_line(w, b), _tone(b, opp)))
	if Press.done(b):
		v.add_child(line(w, me, String(b.press.get("q", "")), _tone(b, me)))
		v.add_child(UIKit.label(String(b.press.get("r", "")), "H3", true))
		return v
	v.add_child(ask(w, {"quem": Press.asker(w, b), "pergunta": Press.question(w, b)}))
	v.add_child(UIKit.colored(Persona.mic_advice(me), UIColors.MUTED, "Small", true))
	for o: Dictionary in Press.presser_options(w, b):
		var oo := o
		v.add_child(option(o, func():
			var res := Press.presser_pick(w, b, String(oo["key"]))
			GameManager.save_now()
			if String(oo["key"]) == "provocar":
				Sfx.play("applause", -8.0)
			_result_sheet("Coletiva", me, w, String(oo["quote"]), res)
			on_change.call()))
	return v


## A manchete depois da escolha, numa folha por cima: a frase, o que saiu dela e o que mexeu.
static func _result_sheet(head: String, me: Fighter, w: GameWorld, said: String, res: Dictionary) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 540
	v.add_child(UIKit.label(head, "Section"))
	v.add_child(line(w, me, said, UIColors.GOLD))
	v.add_child(UIKit.label(String(res.get("text", "")), "H3", true))
	v.add_child(effects(res.get("fx", [])))
	var post: Dictionary = res.get("post", {})
	var other := w.fighter(int(post.get("o", -1)))
	if post.has("reply") and other != null:
		v.add_child(UIKit.kicker(I18n.t("Resposta nas redes")))
		v.add_child(line(w, other, String(post.reply), UIColors.ACCENT))
	v.add_child(UIKit.button("Continuar", "PrimaryButton", func(): UIManager.close_modal()))
	UIManager.show_modal(v, true)


# --- Entrevista no octógono ----------------------------------------------------------------

## O cartão da entrevista no resultado (null quando não há o que falar). A escolha só vale logo
## depois da luta (`live`); rever uma luta antiga mostra só o que foi dito. `on_pick` recebe a fala
## escolhida (o palco põe na boca do lutador, na entrevista no octógono).
static func talk_card(w: GameWorld, b: Bout, live: bool, on_pick: Callable = Callable()) -> Control:
	var me := Press.mine(w, b)
	if me == null:
		return null
	var opts: Array = Press.talk_options(w, b) if live and not Press.talk_done(b) else []
	if not Press.talk_done(b) and opts.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.label("Entrevista no octógono", "Section"))
	var body := UIKit.vbox(UITokens.S2)
	card.add_child(body)
	_fill_talk(w, b, me, body, opts, on_pick)
	return UIKit.card_panel(card)


static func _fill_talk(w: GameWorld, b: Bout, me: Fighter, body: VBoxContainer, opts: Array, on_pick: Callable = Callable()) -> void:
	UIKit.clear(body)
	if Press.talk_done(b):
		body.add_child(line(w, me, String(b.press.get("tq", "")), _tone(b, me)))
		body.add_child(UIKit.label(String(b.press.get("tr", "")), "H3", true))
		var other := w.fighter(int(b.press.get("respondent", -1)))
		if b.press.has("reply") and other != null:
			body.add_child(UIKit.kicker(I18n.t("Resposta nas redes")))
			body.add_child(line(w, other, String(b.press.reply), UIColors.ACCENT))
		if not Social.timeline(w, "todas", b.id).is_empty():
			body.add_child(UIKit.button(I18n.t("Ver repercussão"), "GhostButton", func(): UIManager.push("combate", {"tab": "redes", "bout": b.id}), "chat"))
		return
	body.add_child(UIKit.kicker(I18n.t("Ao vivo com %s") % me.short_name()))
	body.add_child(UIKit.label(Press.question(w, b), "H3", true))
	body.add_child(UIKit.colored(Persona.mic_advice(me), UIColors.MUTED, "Small", true))
	for o: Dictionary in opts:
		var oo := o
		body.add_child(option(o, func():
			var res := Press.talk_pick(w, b, oo)
			GameManager.save_now()
			if on_pick.is_valid():
				on_pick.call(String(oo.get("quote", "")))
			Sfx.play("applause", -8.0)
			_fill_talk(w, b, me, body, [])
			body.add_child(effects(res.get("fx", [])))
			Anim.stagger(body.get_children())))
