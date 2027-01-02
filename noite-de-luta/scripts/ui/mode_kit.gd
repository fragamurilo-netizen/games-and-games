class_name ModeKit
extends RefCounted
## O que os modos fora da carreira (luta rápida, noite, torneio, arcade, reinado, lutas históricas) têm em comum: quem o
## jogador comanda, a câmera, a competição, a arena e a capa do modo impressa no papel.

const Show := preload("res://scripts/systems/exhibition_show.gd")
const Compare := preload("res://scripts/ui/components/athlete_compare.gd")


## A câmera com que a tela abre: a da carreira, ou 2D em aparelho sem 3D.
static func view_now() -> String:
	return "octagon3d" if not AppSettings.no_rigs and AppSettings.fight_view == "octagon3d" else "2d"


## No celular troca entre o desenho 2D e o 3D. No computador a luta é sempre em 3D e a linha escolhe o enquadramento.
static func camera(view: String, choose: Callable) -> OptionRow:
	if not AppSettings.only_3d():
		return OptionRow.pick(I18n.t("Câmera"), [["octagon3d", "3D"], ["2d", "2D"]], view, choose)
	var shots := []
	for k in AppSettings.PLAYER_CAMERAS.size():
		shots.append([k, I18n.t(AppSettings.PLAYER_CAMERAS[k])])
	return OptionRow.pick(I18n.t("Câmera"), shots, AppSettings.player_camera, AppSettings.set_player_camera)


## Quem o jogador comanda, pelo nome do atleta: "0" vermelho, "1" azul, "-1" só assiste, "corner" manda do córner.
static func sides(a: Fighter, b: Fighter, coach := true) -> Array:
	var out := [["0", a.short_name() if a != null else I18n.t("Vermelho")], ["1", b.short_name() if b != null else I18n.t("Azul")], ["-1", I18n.t("Só assistir")]]
	if coach:
		out.append(["corner", I18n.t("No córner")])
	return out


static func who(a: Fighter, b: Fighter, now: String, choose: Callable, coach := true) -> OptionRow:
	return OptionRow.pick(I18n.t("Você"), sides(a, b, coach), now, choose)


static func rounds(now: int, choose: Callable) -> OptionRow:
	return OptionRow.pick(I18n.t("Rounds"), [[1, "1"], [3, "3"], [5, "5"]], now, choose)


static func pick_comp(now: String, choose: Callable) -> void:
	PickSheet.open("Competição", Show.competitions(), now, choose)


## A arena da casa de cada competição.
static func home_of(comp: String) -> int:
	return int(Show.HOME.get(comp, Show.HOME.get(Show.org_of(comp), 28)))


static func pick_arena(now: int, choose: Callable) -> void:
	var items := []
	for i in Show.ARENAS.size():
		items.append([str(i), Show.arena_line(i)])
	PickSheet.open("Arena", items, str(now), func(key: String): choose.call(int(key)))


## O cartaz de uma luta de exibição: sem data, com a arena e a cidade no lugar dela.
static func poster(w: GameWorld, b: Bout, ev: FightEvent, alone := false) -> FightPoster:
	var p := HubKit.sized(FightPoster.of_bout(w, b, ev), alone)
	var arena := String(w.event_counters.get("_arena", ""))
	p.date = arena if arena != "" else I18n.t(ev.city)
	p.place = I18n.t(ev.city) if arena != "" else ""
	return p


## A capa do modo: a foto dele no alto e o nome na folha do pé. `part` é a fração da altura da tela.
static func cover(words: String, key: String, part: float, low := "") -> CoverPoster:
	var p := CoverPoster.make(words, key, low)
	p.custom_minimum_size.y = clampf(UILayout.viewport.y * part, 250.0, 760.0)
	return p


static func compare_line(a: Fighter, b: Fighter) -> ProgrammeLine:
	return ProgrammeLine.make(I18n.t("Comparar"), I18n.t("Atributos"), Compare.open.bind([a, b]))


## No computador sobra altura: a comparação já aparece na tela. No celular ela fica atrás de uma linha.
static func compare(a: Fighter, b: Fighter, facts := 1) -> Control:
	return Compare.table(a, b, facts) if AppSettings.only_3d() else compare_line(a, b)
