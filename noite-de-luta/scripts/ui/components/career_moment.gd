class_name CareerMoment
extends RefCounted
## O momento da carreira na ficha: a fase e a causa (Fase), se é a sensação da vez, o pedido que espera
## resposta e a promessa que está de pé (Pedidos). Sem nada para contar, a ficha não mostra nada.


## O pedido do atleta, na voz dele, com a resposta logo embaixo. Null sem pedido esperando.
static func ask(w: GameWorld, f: Fighter, refresh: Callable) -> Control:
	if f.retired:
		return null
	var open := Decisions.find(w, "pedido", f.id)
	if open.is_empty():
		return null
	var v := UIKit.vbox(UITokens.S3)
	var said := String((open.get("a", {}) as Dictionary).get("q", ""))
	v.add_child(quote(said if said != "" else I18n.t("Preciso falar com você.")))
	var id := int(open["id"])
	var b := UIKit.button(I18n.t("Responder"), "InkButton", func(): DecisionSheet.open(w, id, refresh))
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if HubKit.wide() else Control.SIZE_EXPAND_FILL
	v.add_child(b)
	return v


## A fase dele numa linha; tocar conta a causa. Null sem nada para contar.
static func line(w: GameWorld, f: Fighter) -> Control:
	if f.retired:
		return null
	var phase := Fase.kind(f) != ""
	var hot := Fase.sensation(f)
	if Fase.why(w, f) == "" and not hot and Pedidos.promise_text(w, f) == "":
		return null
	var now := Fase.label(f) if phase else (I18n.t("Sensação") if hot else I18n.t("Promessa em aberto"))
	var tint := Color(0, 0, 0, 0) if not phase or Fase.tone(f) > 0 else UIColors.ORANGE
	return ProgrammeLine.make(I18n.t("Momento"), now, UIManager.open_sheet.bind(_story.bind(w, f)), tint)


static func _story(w: GameWorld, f: Fighter) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(I18n.t("Momento"), "Section"))
	var why := Fase.why(w, f)
	if why != "":
		v.add_child(UIKit.label(why, "", true))
	if Fase.sensation(f):
		v.add_child(UIKit.label(I18n.t("É a sensação da categoria."), "", true))
	var promise := Pedidos.promise_text(w, f)
	if promise != "":
		v.add_child(UIKit.label(promise, "", true))
	return v


## A fala de alguém, em letra de cartaz.
static func quote(text: String) -> Control:
	var l := UIKit.label("“%s”" % text, "H2", true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## A fase em uma palavra para a linha da equipe: [texto, cor] ou [].
static func tag(f: Fighter) -> Array:
	var k := Fase.kind(f)
	return [Fase.label(f).to_lower(), UIColors.GREEN if Fase.tone(f) > 0 else UIColors.ORANGE] if k != "" else []
