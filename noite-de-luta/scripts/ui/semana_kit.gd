class_name SemanaKit
extends RefCounted
## A semana da luta na tela (regras em SemanaLuta): o que cada atleta fez até aqui, na ordem, e o tom que a equipe pede a ele.
## O empresário fala com o atleta dele; o presidente fala com os dois lados e pode levar o tom para a noite inteira.


## Quem está na tela dá o tom? No modo atleta a pessoa vive a semana, não pede nada.
static func pode(w: GameWorld, b: Bout) -> bool:
	if b == null or b.status != "marcada" or w.role == "atleta":
		return false
	if w.is_president():
		var ev := w.event(b.event_id)
		return ev != null and ev.tier == 2
	return Press.mine(w, b) != null


static func tem(w: GameWorld, b: Bout) -> bool:
	return pode(w, b) or not (b.promo.get("p", []) as Array).is_empty()


## A linha que abre a folha: na ponta, a última cena que a luta rendeu ou o recado que a equipe deu.
static func line(w: GameWorld, b: Bout, refresh: Callable = Callable()) -> ProgrammeLine:
	var st := SemanaLuta.estado(w, b)
	var done: Array = st["feitos"]
	var now := String((done.back() as Dictionary)["nome"]) if not done.is_empty() else _recado(w, b, String(st["tom"]))
	return ProgrammeLine.make(I18n.t("Semana da luta"), now, abre.bind(w, b, refresh))


static func abre(w: GameWorld, b: Bout, refresh: Callable = Callable()) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Semana da luta"), "Title"))
	var inner := block(w, b, func():
		UIManager.close_modal()
		if refresh.is_valid():
			refresh.call()
		abre(w, b, refresh), 12)
	if inner != null:
		v.add_child(inner)
	UIManager.show_modal(v, true)


## As últimas cenas e o tom. Nulo quando a luta ainda não rendeu assunto.
static func block(w: GameWorld, b: Bout, refresh: Callable, limit := 4) -> Control:
	if not tem(w, b):
		return null
	var st := SemanaLuta.estado(w, b)
	var v := UIKit.vbox(UITokens.S2)
	if pode(w, b):
		v.add_child(_tom(w, b, String(st["tom"]), refresh))
	var done: Array = st["feitos"]
	if done.is_empty():
		v.add_child(UIKit.colored(I18n.t("A divulgação começa quando os dois lados falarem da luta."), UIColors.MUTED, "Small", true))
	for n in mini(limit, done.size()):
		v.add_child(_cena(w, b, done[done.size() - 1 - n]))
	return v


static func _cena(w: GameWorld, b: Bout, e: Dictionary) -> Control:
	var f := w.fighter(int(e["fid"]))
	var h := UIKit.hbox(UITokens.S2)
	var p := FightKit.portrait(w, f, 72, UIColors.CORNER_RED if f.id == b.a else UIColors.CORNER_BLUE)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(p)
	var col := UIKit.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var left := b.week - int(e["semana"])
	var when := "" if left <= 0 else ", " + (I18n.t("1 semana antes") if left == 1 else I18n.t("%d semanas antes") % left)
	col.add_child(UIKit.colored(String(e["nome"]) + when, UIColors.MUTED, "Small"))
	var t := UIKit.label(String(e["texto"]), "Body", true)
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	col.add_child(t)
	if bool(e["contra"]):
		col.add_child(UIKit.colored(I18n.t("Não seguiu o combinado"), UIColors.ORANGE, "Small"))
	h.add_child(col)
	return h


static func _recado(w: GameWorld, b: Bout, now: String) -> String:
	match now:
		"calma":
			return I18n.t("Pedir calma")
		"vender":
			return I18n.t("Vender a luta")
	if w.is_president():
		return I18n.t("Livre")
	var me := Press.mine(w, b)
	return I18n.t("Do jeito dela") if me != null and me.is_female() else I18n.t("Do jeito dele")


static func _tom(w: GameWorld, b: Bout, now: String, refresh: Callable) -> Control:
	var v := UIKit.vbox(UITokens.S1)
	var boss := w.is_president()
	var me := Press.mine(w, b)
	if not boss:
		v.add_child(UIKit.colored(Persona.mic_advice(me), UIColors.MUTED, "Small", true))
	v.add_child(UIKit.segment([["livre", _recado(w, b, "")], ["calma", _recado(w, b, "calma")], ["vender", _recado(w, b, "vender")]], now if now != "" else "livre", func(k: String):
		SemanaLuta.orienta(b, k)
		GameManager.save_now()
		refresh.call()))
	if boss:
		var ev := w.event(b.event_id)
		v.add_child(UIKit.button(I18n.t("Usar na noite toda"), "TextButton", func():
			SemanaLuta.orienta_noite(w, ev, now)
			GameManager.save_now()
			UIManager.toast(I18n.t("Recado dado ao card inteiro."))))
	elif Assistant.on(w, "imprensa"):
		v.add_child(UIKit.colored(I18n.t("%s cuida da imprensa e dá o tom.") % String(Assistant.who(w).get("name", I18n.t("O assistente"))), UIColors.MUTED, "Small", true))
	return v
