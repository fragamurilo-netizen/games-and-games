class_name SemanaKit
extends RefCounted
## A semana da luta na tela (regras em SemanaLuta): o que cada atleta fez até aqui, na ordem, e o tom que a equipe pede a ele.
## O empresário fala com o atleta dele; o presidente fala com os dois lados e pode levar o tom para a noite inteira.

const ICONES := {"anuncio": "book", "redes": "chat", "bastidores": "camera", "treino_aberto": "glove", "coletiva": "chat", "pesagem": "shield", "encarada": "bolt"}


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


## O botão que abre a folha.
static func entry(w: GameWorld, b: Bout, refresh: Callable = Callable()) -> Control:
	return UIKit.button(I18n.t("Semana da luta"), "GhostButton", func(): abre(w, b, refresh), "chat")


static func abre(w: GameWorld, b: Bout, refresh: Callable = Callable()) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 600
	v.add_child(UIKit.label(I18n.t("Semana da luta"), "Section"))
	var inner := block(w, b, func():
		UIManager.close_modal()
		if refresh.is_valid():
			refresh.call()
		abre(w, b, refresh), 12)
	if inner != null:
		v.add_child(inner)
	v.add_child(UIKit.button(I18n.t("Fechar"), "PrimaryButton", func(): UIManager.close_modal()))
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
	var tone := UIColors.CORNER_RED if f.id == b.a else UIColors.CORNER_BLUE
	var h := UIKit.hbox(UITokens.S2)
	var p := FightKit.portrait(w, f, 56, tone)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(p)
	var col := UIKit.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UIKit.hbox(6)
	head.add_child(UIKit.icon_rect(String(ICONES.get(e["passo"], "chat")), 18, UIColors.MUTED))
	var left := b.week - int(e["semana"])
	var when := "" if left <= 0 else " · " + (I18n.t("1 semana antes") if left == 1 else I18n.t("%d semanas antes") % left)
	head.add_child(UIKit.colored(String(e["nome"]) + when, UIColors.MUTED, "Caps"))
	col.add_child(head)
	var t := UIKit.label(String(e["texto"]), "Body", true)
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	col.add_child(t)
	if bool(e["contra"]):
		col.add_child(UIKit.colored(I18n.t("Não seguiu o combinado"), UIColors.ORANGE, "Small"))
	h.add_child(col)
	return h


static func _tom(w: GameWorld, b: Bout, now: String, refresh: Callable) -> Control:
	var v := UIKit.vbox(UITokens.S1)
	var boss := w.is_president()
	var me := Press.mine(w, b)
	if not boss:
		v.add_child(UIKit.colored(Persona.mic_advice(me), UIColors.MUTED, "Small", true))
	var free := I18n.t("Livre") if boss else (I18n.t("Do jeito dela") if me.is_female() else I18n.t("Do jeito dele"))
	v.add_child(UIKit.segment([["livre", free], ["calma", I18n.t("Pedir calma")], ["vender", I18n.t("Vender a luta")]], now if now != "" else "livre", func(k: String):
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
