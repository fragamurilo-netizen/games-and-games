class_name DuelSheet
extends RefCounted
## As peças das telas de uma luta (proposta, noite da luta, luta de um card): o cartaz, os fatos que decidem e a
## folha que põe os dois lado a lado. Quem quer o número inteiro abre a folha; a tela mostra só o que muda a escolha.

const ReadKit := preload("res://scripts/ui/components/athlete_read_kit.gd")
const OfferPreview := preload("res://scripts/ui/components/offer_preview.gd")


## `list` = [[rótulo, valor, cor opcional], ...]. Valor vazio pula a linha.
static func facts(list: Array) -> Control:
	var v := UIKit.vbox(0)
	for it: Array in list:
		if String(it[1]) == "":
			continue
		var tint: Color = it[2] if it.size() > 2 else UIColors.TEXT
		var row := UIKit.kv(String(it[0]), String(it[1]), tint)
		row.custom_minimum_size.y = 40 if AppSettings.only_3d() else 46
		v.add_child(row)
	return v


## Um aviso que muda a decisão, em frase curta.
static func warn(text: String, tint := Color(0, 0, 0, 0)) -> Control:
	var l := UIKit.label(text, "", true)
	l.add_theme_color_override(&"font_color", UIColors.ink(tint if tint.a > 0.0 else UIColors.ORANGE))
	return l


## Os dois lado a lado: o que favorece cada um, a ficha e os atributos. `study` traz o que a fita mostra.
static func compare(w: GameWorld, me: Fighter, opp: Fighter, b: Bout = null) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label("%s vs %s" % [me.short_name(), opp.short_name()], "Title"))
	v.add_child(FightKit.tape(w, me, opp))
	v.add_child(UIKit.label(I18n.t("A favor e contra"), "Section"))
	v.add_child(ReadKit.against(w, me, opp, b))
	v.add_child(UIKit.label(I18n.t("O que a fita mostra"), "Section"))
	v.add_child(UIKit.label(OfferPreview.evidence(w, me, opp), "", true))
	v.add_child(UIKit.label(I18n.t("Atributos de %s") % opp.short_name(), "Section"))
	v.add_child(FightKit.attr_card(opp, me))
	UIManager.show_modal(v, true)


static func compare_line(w: GameWorld, me: Fighter, opp: Fighter, b: Bout = null) -> Control:
	return ProgrammeLine.make(I18n.t("Comparar os dois"), I18n.t("Atributos"), compare.bind(w, me, opp, b))


## O interesse do público na luta, com os motivos numa folha.
static func hype_line(h: Dictionary) -> Control:
	var v := float(h.get("value", 0.0))
	return ProgrammeLine.make(I18n.t("Interesse do público"), Hype.label(v), func():
		UIManager.show_modal(EventKit.thermometer(h, "Interesse do público", "", false, 5), true), EventKit.tone_color(v) if v >= 60.0 else Color(0, 0, 0, 0))


## Botões de resposta no rodapé, da saída à ação: [[texto, estilo, ação, travado], ...].
static func answers(foot: Container, list: Array) -> void:
	var row := UIKit.hbox(UITokens.S2)
	for it: Array in list:
		var b := UIKit.button(String(it[0]), String(it[1]), it[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.35 if String(it[1]) == "PrimaryButton" else 1.0
		b.disabled = it.size() > 3 and bool(it[3])
		row.add_child(b)
	foot.add_child(row)
