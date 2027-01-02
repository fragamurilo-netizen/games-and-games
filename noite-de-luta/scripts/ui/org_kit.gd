class_name OrgKit
extends RefCounted
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
const Archive := preload("res://scripts/systems/fight_archive.gd")
## Peças das telas do presidente e do "fã que acompanha o mundo": o duelo (corner vermelho ×
## corner azul), o cartão de uma noite da liga, as contas da noite e a lista de quem o jogador
## segue. Seguem o DESIGN.md: vermelho e azul só dentro da luta, ouro só para cinturão.


## As contas de uma noite em papel: o que entrou, o que saiu e a soma no pé. Embaixo, o público e a audiência.
static func accounts(w: GameWorld, ev: FightEvent, r: Dictionary, title: String) -> Control:
	var rows: Array = [[I18n.t("Bilheteria"), _sum(r.get("gate", 0.0))]]
	if ev.ppv:
		rows.append([I18n.t("Pay-per-view"), I18n.t("No contrato") if bool(r.get("ppv_in_deal", false)) else _sum(r.get("ppv", 0.0))])
	rows.append([I18n.t("Direitos de TV"), _sum(r.get("tv", 0.0))])
	rows.append([I18n.t("Patrocínio"), _sum(r.get("sponsors", 0.0))])
	if float(r.get("host_fee", 0.0)) > 0.0:
		rows.append([I18n.t("Acordo de sede"), _sum(r.host_fee)])
	if r.has("retail"):
		rows.append([I18n.t("Loja da arena"), _sum(r.retail.net)])
	rows.append([I18n.t("Bolsas"), _sum(-float(r.get("purses", 0.0)))])
	rows.append([I18n.t("Produção e arena"), _sum(-float(r.get("production", 0.0)))])
	rows.append([I18n.t("Bônus da noite"), _sum(-float(r.get("bonus", r.get("bonuses", 0.0))))])
	rows.append([I18n.t("Resultado"), _sum(r.get("profit", 0.0))])
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(PaperSheet.of(PaperTable.make(title, [""], rows, FightPoster.inks(OrgLook.of_event(w, ev))["second"]).bill()))
	var extra := float(r.get("tv_bonus", 0.0))
	v.add_child(DuelSheet.facts([
		[I18n.t("Público"), I18n.t("%s de %s") % [Fmt.thousands(int(r.get("crowd", 0))), Fmt.thousands(int(r.get("capacity", 0)))]],
		[I18n.t("Ingresso médio"), Fmt.money(float(r["ticket"])) if r.has("ticket") else ""],
		[I18n.t("Compras do pay-per-view"), Fmt.thousands(int(r.get("ppv_buys", 0))) if ev.ppv and not bool(r.get("ppv_in_deal", false)) else ""],
		[I18n.t("Audiência"), I18n.t("%s mi de pessoas") % Fmt.dec(float(r["viewers"]) / 1000000.0, 1) if int(r.get("viewers", 0)) > 0 else ""],
		[I18n.t("Bônus de audiência") if extra > 0.0 else I18n.t("Desconto da TV"), Fmt.money(extra) if extra != 0.0 else "", UIColors.GREEN if extra > 0.0 else UIColors.RED]]))
	return v


static func _sum(v: Variant) -> String:
	return Fmt.money(float(v))


## "Quem você acompanha": cada lutador seguido com a próxima luta ou o último resultado.
static func followed_section(w: GameWorld, c: VBoxContainer) -> void:
	var ids: Array = w.followed.filter(func(id: int) -> bool: return w.fighter(id) != null)
	var pins := Archive.saved(w)
	if ids.is_empty() and pins.is_empty():
		return
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header("Quem você acompanha"))
	for id: int in ids:
		var f := w.fighter(id)
		var line := ""
		var col := Color(0, 0, 0, 0)
		var b := w.bout(f.bout_id)
		if f.retired:
			line = I18n.t("Aposentada") if f.is_female() else I18n.t("Aposentado")
		elif b != null and b.status == "marcada":
			line = I18n.t("Contra %s, %s") % [w.fighter(b.other(f.id)).short_name(), I18n.t(w.weeks_from_now(b.week))]
			col = UIColors.TEXT
		elif not f.history.is_empty():
			var h: Dictionary = f.history.back()
			var res := String(h.get("res", ""))
			line = "%s %s, %s" % [{"V": I18n.t("Venceu"), "D": I18n.t("Perdeu de"), "E": I18n.t("Empatou com")}.get(res, res), String(h.get("opp_name", "")), I18n.t(w.weeks_from_now(int(h.get("week", w.week))))]
			col = UIColors.GREEN if res == "V" else (UIColors.RED if res == "D" else Color(0, 0, 0, 0))
		v.add_child(FightKit.fighter_row(w, f, UIManager.push.bind("fighter", {"id": id}), line, col))
	for row: Dictionary in pins.values():
		v.add_child(ProgrammeLine.say(String(row.name), I18n.t("Histórico"), ArchiveRoutes.show.bind(row)))
	c.add_child(v)


## Nas primeiras semanas do ano: a linha que leva aos prêmios do ano que passou.
static func awards_line(w: GameWorld, c: VBoxContainer) -> void:
	if w.awards.is_empty():
		return
	var a: Dictionary = w.awards.back()
	var y := int(a["year"])
	if y != w.year() - 1 or w.week - _first_week_of(y + 1) > 5:
		return
	var best := ""
	for it: Dictionary in a["items"]:
		var f := w.fighter(int(it.get("id", -1)))
		if f != null:
			best = f.short_name()
			break
	c.add_child(ProgrammeLine.make(I18n.t("Prêmios de %d") % y, best, UIManager.push.bind("gala", {"year": y, "review": true})))


static func _first_week_of(year: int) -> int:
	var wk := 0
	while int(GameWorld.date_of(wk)["year"]) < year:
		wk += 52 if int(GameWorld.date_of(wk + 52)["year"]) < year else 1
	return wk
