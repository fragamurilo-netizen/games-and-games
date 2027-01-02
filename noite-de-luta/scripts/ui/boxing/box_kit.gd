class_name BoxKit
extends RefCounted
## As peças do boxe no papel. O cartaz é mostarda, como os de ginásio, com as cordas do ringue atrás dos dois; quando o
## cinturão de outra entidade está em jogo, a noite sai na cor dela. Quem está no cartaz aparece de luva e calção.

const League := preload("res://scripts/systems/boxing_world.gd")
const Camp := preload("res://scripts/systems/boxing_camp.gd")
const MUSTARD := Color("#D9A01C")
## O que se lê num boxeador, na ordem do cartaz.
const MARKS := ["maos", "potencia", "defesa", "movimentacao", "cardio"]


static func look(belts: Array = []) -> Dictionary:
	var c := MUSTARD if belts.is_empty() or int(belts[0]) == 0 else Color(String(League.BODIES[int(belts[0])][2]))
	return {"stripe": c, "c1": c, "c2": FightPoster.INK, "ropes": true}


## O nome do atributo sem o "em pé", que no boxe sobra.
static func skill(key: String) -> String:
	return I18n.t(String(Fighter.ATTR_NAMES[key]).trim_suffix(" em pé"))


static func weight(d: int) -> String:
	return I18n.t(String(League.DIVISIONS[d][1]))


## "Dublin · 8 rounds" cabe no pé do cartaz; o dia e a cidade ficam no alto.
static func foot(d: int, rounds: int) -> String:
	return "%s · %s" % [weight(d), I18n.t("%d rounds") % rounds]


## Em pé, o cartaz ocupa `upright` da tela. Deitado e no computador ele enche a altura livre, ou a parte `share` dela.
static func tall(p: Control, upright: float, tabs := true, share := 1.0) -> void:
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size.y = clampf(HubKit.free_height(tabs) * share, 290.0, 900.0) if HubKit.wide() else clampf(UILayout.viewport.y * upright, 420.0, 640.0)


## Os dois no mesmo cartaz, com o corpo inteiro. `see` recebe o lado tocado.
static func duel(w: GameWorld, red: Fighter, blue: Fighter, see := Callable(), upright := 0.43, tabs := true, share := 1.0) -> MatchPoster:
	var p := MatchPoster.table()
	tall(p, upright, tabs, share)
	p.seat(0, w, red)
	p.seat(1, w, blue)
	if see.is_valid():
		p.touched.connect(see)
	return p


## O que está em jogo, a data, a cidade e os rounds no cartaz de uma luta marcada ou proposta.
static func dress(p: MatchPoster, row: Dictionary) -> void:
	p.set_night(look(row.get("belts", [])), night(row), GameWorld.fight_date_text(int(row.week), false), String(row.venue), foot(int(row.div), int(row.rounds)))


## Um boxeador e as marcas dele.
static func solo(l: League, f: Fighter, head: String, low: String, upright := 0.43, tabs := true, share := 1.0) -> MatchPoster:
	var p := MatchPoster.table(true)
	tall(p, upright, tabs, share)
	p.marks = MARKS.map(func(k: String) -> Array: return [skill(k), f.a(k)])
	p.seat(0, l.w, f)
	p.set_night(look(l.belts_of(f.id)), head, "", "", low)
	return p


## Os quatro cinturões da categoria e quem está com cada um.
static func belts(l: League, d: int, own := 0) -> Control:
	var grid := GridContainer.new()
	grid.columns = 4 if HubKit.wide() and not UILayout.viewport.y < 700.0 else 2
	grid.add_theme_constant_override(&"h_separation", 18)
	grid.add_theme_constant_override(&"v_separation", 14)
	for k in League.BODIES.size():
		var who := l.w.fighter(int(l.belts[d][k]))
		var cell := UIKit.vbox(0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var art := BeltArt.make(BeltDesigns.boxing(k), 150.0, false, "boxe%d" % k)
		art.custom_minimum_size.y = 64.0
		cell.add_child(art)
		var line := PosterLabel.make(who.short_name(), 27, UIColors.TEXT, 96.0, HORIZONTAL_ALIGNMENT_CENTER)
		cell.add_child(line)
		var low := UIKit.colored(String(League.BODIES[k][0]), UIColors.L_RED if who.id == own and own != 0 else UIColors.MUTED, "Small")
		low.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(low)
		grid.add_child(cell)
	return grid


## Os dois lado a lado, com o que a fita mostra do rival.
static func compare(a: Fighter, b: Fighter, extra: Array = []) -> void:
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	var rows: Array = [[I18n.t("Estilo"), style(a), style(b)], [I18n.t("Cartel"), a.record_text(), b.record_text()],
		[I18n.t("Alcance"), "%d cm" % a.reach_cm, "%d cm" % b.reach_cm, a.reach_cm - 140.0, b.reach_cm - 140.0]]
	for k: String in ["maos", "potencia", "movimentacao", "defesa", "cardio", "queixo", "qi"]:
		rows.append([skill(k), str(roundi(a.a(k))), str(roundi(b.a(k))), a.a(k), b.a(k)])
	v.add_child(DuelTable.make(a.short_name(), b.short_name(), rows))
	for one: Control in extra:
		if one != null:
			v.add_child(one)
	UIManager.show_modal(v, true)


static func style(f: Fighter) -> String:
	return I18n.t(String(League.STYLES[f.look.bx_style]))


## A faixa de uma noite: o que está em jogo ou, sem nada em jogo, a noite de boxe.
static func night(row: Dictionary) -> String:
	var plain: bool = (row.get("belts", []) as Array).is_empty() and not row.get("title", false) and String(row.get("stage", "ranked")) in ["ranked", "comeback"]
	return I18n.t("Noite de boxe") if plain else stage(row)


## "US$ 11.700", com o sinal na frente quando falta.
static func cash(value: int) -> String:
	var text := str(absi(value))
	var ix := text.length() - 3
	while ix > 0:
		text = text.insert(ix, ".")
		ix -= 3
	return ("−" if value < 0 else "") + "US$ " + text


static func kg(value: float) -> String:
	return ("%.2f kg" % value).replace(".", ",")


## O que está em jogo, por extenso. Luta sem nada em jogo é a noite de boxe.
static func stage(row: Dictionary) -> String:
	var key := String(row.get("stage", "title" if row.get("title", false) else "ranked"))
	var stake: Array = row.get("belts", [])
	if bool(row.get("unify", false)) and stake.size() >= 2:
		return I18n.t("Unificação") + " " + League.belt_names(stake)
	if not stake.is_empty() and key not in ["title", "mandatory"]:
		return I18n.t("Cinturão") + " " + League.belt_names(stake)
	return I18n.t(String({"title": "Cinturão mundial", "mandatory": "Defesa obrigatória", "eliminator": "Eliminatória",
		"comeback": "Recuperação", "ranked": "Ranking"}.get(key, "Ranking")))


## O título que o atleta carrega hoje: indiscutível, unificado, mundial ou de uma entidade. Vazio, não tem.
static func crown(l: League, f: Fighter) -> String:
	var held: Array = l.belts_of(f.id)
	if held.is_empty():
		return ""
	var fem := f.is_female()
	match l.belt_rank(f.id):
		"indiscutivel":
			return I18n.t("Campeã indiscutível") if fem else I18n.t("Campeão indiscutível")
		"unificado":
			return I18n.t("Campeã unificada") if fem else I18n.t("Campeão unificado")
	if held[0] == 0:
		return I18n.t("Campeã mundial") if fem else I18n.t("Campeão mundial")
	return (I18n.t("Campeã da %s") if fem else I18n.t("Campeão da %s")) % League.BODIES[held[0]][0]


## "C" ou "7": o lugar do atleta na categoria.
static func place(l: League, id: int) -> String:
	var n := l.rank_of(id)
	return "C" if n == 0 else str(n)


static func rank_line(l: League, f: Fighter) -> String:
	var held := crown(l, f)
	return held if held != "" else I18n.t("%s no ranking") % (Fmt.ordinal(l.rank_of(f.id)))


## O cartaz pequeno de quem é da academia: o peso no alto e o que ele faz agora no pé.
static func card(l: League, f: Fighter, why: String) -> AthletePoster:
	var p := AthletePoster.new()
	p.world = l.w
	p.people = [f]
	p.look = look(l.belts_of(f.id))
	p.brief = true
	p.torn = Vector4(0, 3, 0, 4)
	p.headline = f.short_name()
	p.foot = [why, "", weight(l.div_of(f.id))]
	p._make()
	return p


## A vaga na academia, no mesmo papel.
static func vacancy(why: String) -> AthletePoster:
	var p := AthletePoster.new()
	p.look = look()
	p.brief = true
	p.torn = Vector4(0, 3, 0, 4)
	p.headline = I18n.t("Vaga")
	p.foot = [why, "", ""]
	p._make()
	return p
