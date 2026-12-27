extends Node
## A mesma ficha desenhada na apresentação alimenta o cálculo da partida.
const Card := preload("res://scripts/ui/scouting.gd")
const Game := preload("res://scripts/core/game.gd")
var checks := 0
var failed := 0


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed < 8:
			print("FALHOU ", reason)


func _ready() -> void:
	Save.dry = true
	for ev: Dictionary in DB.sports:
		var ps := Roster.make(ev, "BRA", 5)
		var choice := Card.opponent(ps, 0)
		check(choice > 0 and choice < ps.size(), "rival " + ev.id)
		if choice <= 0:
			continue
		var skills := Card.rows(ps[0], ps[choice])
		check(not skills.is_empty(), ev.id)
		for r: Array in skills:
			check(not str(r[0]).is_empty() and mini(r[1], r[2]) >= 0 and maxi(r[1], r[2]) <= 100, ev.id)
		for i in range(1, ps.size()):
			check(Card.opponent(ps, i) == i, "seleção manual")
			check(ps[choice].forca >= ps[i].forca, "destaque inicial")
	_navigation()
	_actions()
	print("Comparação · %d provas · %d verificações · %d falhas" % [DB.sports.size(), checks, failed])
	get_tree().quit(1 if failed else 0)


func _navigation() -> void:
	var game := Game.new()
	game.ev = Roster.event("tenis_m")
	game.people = Roster.make(game.ev, "BRA", 42)
	game.sport = Sport.new()
	game.sport.people = game.people
	game._clicked = true
	game._hover = "matchup"
	check(game._matchup_input() and game.show_matchup and game.sport.focus_rivals, "abertura")
	game._hover = "match_next"
	game.sport.destaque = game.people.size() - 1
	check(game._matchup_input() and game.sport.destaque == 1, "próximo")
	game._hover = "match_prev"
	check(game._matchup_input() and game.sport.destaque == game.people.size() - 1, "anterior")
	game._hover = "matchup"
	check(game._matchup_input() and not game.show_matchup and not game.sport.focus_rivals, "voltar à biografia")
	check(game.sport.phase == "intro" and game.sport.t == 0.0, "clique não dispara a largada")
	game.sport.free()
	game.free()


func _actions() -> void:
	var team := TeamSport.new()
	team.people = Roster.make(Roster.event("fut_m"), "BRA", 8)
	var a := Athlete.new()
	var m := Mover.new(a, Vector3.ZERO)
	m.data = {"s": 0}
	a.info = team.people[0].duplicate(true)
	var original := team.skill(m)
	check(is_equal_approx(team.action_skill(m, "ausente"), original), "atributo ausente")
	for k: String in ["finalizacao", "passe", "goleiro", "conducao", "desarme"]:
		var p := a.info
		check(p.atr.has(k), k)
		p.atr[k] = 0.2
		var low := team.action_skill(m, k)
		p.atr[k] = 1.0
		var high := team.action_skill(m, k)
		check(low < high and low >= 0.1 and high <= 1.1, "efeito de " + k)
		check(is_equal_approx(team.skill(m), original), "nível da seleção")
	a.free()
	team.free()
