extends RefCounted
## A porta das carreiras de boxe: um cartaz para quem sobe no ringue, um para quem cuida de quem sobe e, embaixo, a
## carreira rápida, que começa com um boxeador já no ranking. Quem já começou continua de onde parou.

const Kit := preload("res://scripts/ui/boxing/life/kit.gd")
const Life := preload("res://scripts/systems/boxing_life/career.gd")
const Boxer := preload("res://scripts/systems/boxing_life/boxer.gd")
const Office := preload("res://scripts/systems/boxing_life/office.gd")
const ROLES := ["boxeador", "empresario"]
const SCREEN := {"boxeador": "box_life", "empresario": "box_office"}
const COVER := {"boxeador": ["Boxeador", "boxe", "Suba ao ringue"], "empresario": ["Empresário", "corner", "Cuide de quem sobe"]}

var files := {"boxeador": Boxer.FILE, "empresario": Office.FILE}
var _lives := {}


## Alguma das duas já começou?
func any() -> bool:
	return ROLES.any(func(role: String) -> bool: return FileAccess.file_exists(files[role]))


## Na volta de uma carreira o arquivo é lido de novo.
func forget() -> void:
	_lives.clear()


func life(role: String) -> Life:
	if not _lives.has(role):
		var l: Life = Boxer.new() if role == "boxeador" else Office.new()
		_lives[role] = l if l.restore(files[role]) else null
	return _lives[role]


## `quick` é a linha da carreira rápida, montada por quem é dono dela.
func page(c: VBoxContainer, quick: ProgrammeLine) -> void:
	var low: Array = [quick]
	var cols: Array[Control] = []
	var last := ROLES[0] if _played("boxeador") >= _played("empresario") else ROLES[1]
	for role: String in ROLES:
		var l := life(role)
		var v := UIKit.vbox(6)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var go := _open.bind(role)
		if l == null:
			var it: Array = COVER[role]
			var cover := CoverPoster.make(I18n.t(it[0]), it[1], I18n.t(it[2]))
			BoxKit.tall(cover, 0.27, true, 0.80)
			cover.open(go, I18n.t(it[0]))
			v.add_child(cover)
		else:
			var who := _boxer_face(l) if role == "boxeador" else _boss_face(l)
			var poster := Kit.person(who, 0.27)
			BoxKit.tall(poster, 0.27, true, 0.80)
			v.add_child(poster.open(go, String(who.name)))
			v.add_child(ProgrammeLine.make(I18n.t("Continuar"), _next(l, role), go))
			low.append(ProgrammeLine.make(I18n.t("Começar de novo"), String(who.role).to_lower(), _again.bind(role, String(who.name))))
		if role == last:
			(v.find_children("*", "Button", true, false)[0] as Button).name = "PCDefault"
		cols.append(v)
	c.add_theme_constant_override(&"separation", 22)
	var host: Container = UIKit.hbox(36) if HubKit.wide() else c
	for v: Control in cols:
		host.add_child(v)
	if host != c:
		c.add_child(host)
	c.add_child(HubKit.index(low))


func _played(role: String) -> int:
	return FileAccess.get_modified_time(files[role]) if FileAccess.file_exists(files[role]) else 0


func _open(role: String) -> void:
	var l := life(role)
	if l == null:
		UIManager.push("box_start", {"role": role, "path": files[role]})
	else:
		UIManager.push(SCREEN[role], {"league": l, "path": files[role]})


func _again(role: String, name_: String) -> void:
	UIManager.confirm(I18n.t("Começar de novo?"), I18n.t("A carreira de %s termina quando a nova começar.") % name_, I18n.t("Começar de novo"), func():
		UIManager.push("box_start", {"role": role, "path": files[role]}), true)


func _boxer_face(l: Boxer) -> Dictionary:
	var who := Kit.boxer(l, l.player, I18n.t("Boxeadora") if l.fem(l.me().div) else I18n.t("Boxeador"))
	who.name = l.me().name()
	who.low = Kit.record(l.me())
	who.far = Kit.rank_words(l, l.player) if l.me().fights() > 0 else Kit.years(l, l.me())
	return who


func _boss_face(l: Office) -> Dictionary:
	var chief: Dictionary = l.chief
	return {"name": "%s %s" % [chief.first, chief.last], "role": I18n.t("Empresária de boxe") if bool(chief.fem) else I18n.t("Empresário de boxe"),
		"sheet": Kit.sheet(int(chief.seed), String(chief.nation), bool(chief.fem), 46 + (l.w.week - int(chief.since)) / 52),
		"low": Fmt.plural(l.stable.size(), "boxeador", "boxeadores"), "far": BoxKit.cash(l.balance)}


## O que espera por quem volta, em poucas palavras.
func _next(l: Life, role: String) -> String:
	if not l.pending.is_empty():
		return I18n.t("no ringue")
	var soon := 999
	for o: Dictionary in l.bouts:
		soon = mini(soon, int(o.week) - l.w.week)
	if role == "boxeador":
		var g: Boxer = l
		if g.phase == "fim":
			return I18n.t("fim da carreira")
		if g.phase == "amador" and soon == 999:
			return "%s %s" % [I18n.t(String(Kit.CUPS[g.cup.key])), Kit.in_weeks(int(g.cup.week) - l.w.week)]
	return I18n.t("luta %s") % Kit.in_weeks(soon) if soon < 999 else I18n.t("sem luta marcada")
