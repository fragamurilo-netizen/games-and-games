class_name PressKit
extends RefCounted
## Peças da semana da luta do empresário (regras em Press): a coletiva no cartaz da noite, no
## Início, e a entrevista no octógono no resultado da luta. Cada uma é uma decisão de um toque:
## quem fala, o que ele disse e, depois da escolha, a manchete e o que mexeu.


## A fala de alguém: o rosto recortado, o nome em letra de cartaz com a cor do canto e a frase entre aspas.
static func line(w: GameWorld, f: Fighter, text: String, tone: Color) -> HBoxContainer:
	var h := UIKit.hbox(UITokens.S2)
	var p := FightKit.cutout(w, f, 92, false, 1.1)
	p.size_flags_vertical = Control.SIZE_SHRINK_END
	h.add_child(p)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UIKit.hbox(8)
	if tone in [UIColors.CORNER_RED, UIColors.CORNER_BLUE]:
		var mark := ColorRect.new()
		mark.color = tone
		mark.custom_minimum_size = Vector2(11, 11)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(mark)
	top.add_child(PosterLabel.make(f.short_name(), 27, UIColors.TEXT, 96.0))
	v.add_child(top)
	v.add_child(quote(text, "Body"))
	h.add_child(v)
	return h


## O alto de uma folha sobre alguém: o assunto, a situação numa frase e os rostos recortados na ponta.
static func head(w: GameWorld, people: Array, title: String, sub := "", tint := Color(0, 0, 0, 0)) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	var v := UIKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UIKit.label(title, "Title", true))
	if sub != "":
		v.add_child(UIKit.colored(sub, UIColors.ink(tint) if tint.a > 0.0 else UIColors.MUTED, "", true))
	h.add_child(v)
	for f: Fighter in people:
		if f != null:
			var face := FightKit.cutout(w, f, 112 if people.size() == 1 else 92, f == people[-1] and people.size() > 1, 1.1)
			face.size_flags_vertical = Control.SIZE_SHRINK_END
			h.add_child(face)
	return h


## Uma pergunta da imprensa: o que o atleta disse (quando disse), a pergunta e quem assina.
static func ask(w: GameWorld, topic: Dictionary) -> VBoxContainer:
	var v := UIKit.vbox(2)
	var f := w.fighter(int(topic.get("fighter", -1))) if int(topic.get("fighter", -1)) >= 0 else null
	if f != null and String(topic.get("diz", "")) != "":
		v.add_child(line(w, f, String(topic["diz"]), UIColors.MUTED))
	v.add_child(UIKit.label(String(topic.get("pergunta", "")), "H3", true))
	var who := String(topic.get("quem", ""))
	if who != "":
		v.add_child(UIKit.colored(I18n.t("%s, do Combate") % who, UIColors.MUTED, "Small"))
	return v


## Frase entre aspas, traduzida antes de ganhar as aspas.
static func quote(text: String, variation: String = "Small") -> Label:
	var q := UIKit.label("“%s”" % I18n.t(text), variation, true)
	q.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return q


## O que a escolha mexeu: [[texto, bom?], ...] em fila, verde para cima e vermelho para baixo.
static func effects(fx: Array) -> HFlowContainer:
	var fl := UIKit.flow(UITokens.S3)
	for e: Array in fx:
		var l := UIKit.colored(("+ " if e[1] else "− ") + I18n.t(String(e[0])), UIColors.ink(UIColors.GREEN if e[1] else UIColors.RED), "Small")
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		fl.add_child(l)
	return fl


## Uma escolha: a postura, a frase que ele vai dizer e o que ela mexe, à vista antes do toque.
static func option(o: Dictionary, cb: Callable) -> AnswerRow:
	var fx: Array = (o.get("fx", []) as Array).duplicate()
	var fit := int(o.get("fit", 0))
	if fit != 0:
		fx.append([I18n.t("Moral, é o jeito dele") if fit > 0 else I18n.t("Moral, foge do jeito dele"), fit > 0])
	return AnswerRow.make(I18n.t(String(o["title"])), "“%s”" % I18n.t(String(o["quote"])), cb, fx, I18n.t(String(o.get("tag", ""))) if fx.is_empty() else "")


static func _tone(b: Bout, f: Fighter) -> Color:
	return UIColors.CORNER_RED if f.id == b.a else UIColors.CORNER_BLUE


# --- Coletiva ------------------------------------------------------------------------------

## O bloco da coletiva para o cartaz da noite (vazio quando não há coletiva desta luta).
## `sheet`: o bloco está numa folha, que fecha antes de a manchete abrir.
static func presser_block(w: GameWorld, b: Bout, on_change: Callable, sheet := false) -> Control:
	var me := Press.mine(w, b)
	if me == null or (not Press.done(b) and not Press.presser_open(w, b)):
		return null
	var opp := w.fighter(b.other(me.id))
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label("Coletiva", "Title"))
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
			if sheet:
				UIManager.close_modal()
			_result_sheet("Coletiva", me, w, String(oo["quote"]), res)
			on_change.call()))
	return v


## A manchete depois da escolha, numa folha por cima: a frase, o que saiu dela e o que mexeu.
static func _result_sheet(head: String, me: Fighter, w: GameWorld, said: String, res: Dictionary) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(UIKit.label(head, "Title"))
	v.add_child(NewsClip.of_words(w, me, String(res.get("text", "")), "", Callable()))
	v.add_child(quote(said, "Body"))
	v.add_child(effects(res.get("fx", [])))
	var post: Dictionary = res.get("post", {})
	var other := w.fighter(int(post.get("o", -1)))
	if post.has("reply") and other != null:
		v.add_child(line(w, other, String(post.reply), UIColors.MUTED))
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
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label("Entrevista no octógono", "Section"))
	var body := UIKit.vbox(UITokens.S2)
	v.add_child(body)
	_fill_talk(w, b, me, body, opts, on_pick)
	return v


static func _fill_talk(w: GameWorld, b: Bout, me: Fighter, body: VBoxContainer, opts: Array, on_pick: Callable = Callable()) -> void:
	UIKit.clear(body)
	if Press.talk_done(b):
		body.add_child(line(w, me, String(b.press.get("tq", "")), _tone(b, me)))
		body.add_child(UIKit.label(String(b.press.get("tr", "")), "H3", true))
		var other := w.fighter(int(b.press.get("respondent", -1)))
		if b.press.has("reply") and other != null:
			body.add_child(line(w, other, String(b.press.reply), UIColors.MUTED))
		if not Social.timeline(w, "todas", b.id).is_empty():
			body.add_child(UIKit.button(I18n.t("Ver repercussão"), "GhostButton", func(): UIManager.push("combate", {"tab": "redes", "bout": b.id})))
		return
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
