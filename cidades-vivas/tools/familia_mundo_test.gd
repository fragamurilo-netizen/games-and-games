extends Node
## --tool=familia_mundo_test leva uma família ao apartamento da partida real,
## à escola, à mesa e de volta pelo JSON do SaveGame.
var checked := 0
var failed := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		push_error(what)


func _run() -> void:
	var g: Node = load("res://scripts/game_root.gd").new()
	add_child(g)
	if not g.family:
		push_error("Família não iniciada")
		get_tree().quit(1)
		return
	var home: Building = g.household.home
	var room: Vector3 = Vector3.INF
	for entry: Dictionary in home.rooms.values():
		if entry.unit == g.sim.player_home.unit and not entry.get("externo", false):
			var cell: Vector2i = entry.cells[0]
			room = home.world_xf() * (home.plan.cell_center(cell.x, cell.y) + Vector3.UP * home.plan.floor_y(int(entry.floor)))
			break
	_check(room.is_finite(), "Faltou apartamento do protagonista")
	g.player.global_position = room
	g.phone._open("familia")
	_check(g.family._at_home() and not g.phone.text_for("familia").is_empty(), "Página Família e endereço")
	g.player.age = 31
	Clock.advance(1440.0 - Clock.minute_of_day() + 600.0)
	var count: int = g.sim.people.size()
	for key: String in ["planos", "adocao", "pedido"]:
		g.family.perform(key)
	Clock.advance(1440 * int(g.family.cfg.visita_dias))
	g.family.perform("visita")
	Clock.advance(1440 * int(g.family.cfg.espera_dias))
	g.family.perform("acolher")
	_check(g.sim.people.size() == count + 1, "Faltou a criança")
	if g.sim.people.size() <= count:
		get_tree().quit(1)
		return
	var p: Person = g.sim.people.back()
	_check(home.locate(p.pos).unit == g.sim.player_home.unit and p.bid == home.bid, "Morador na unidade errada")
	_check(p.work_bid >= 0 and p.job == "estudante", "Turma escolar")
	_check(g.sim._go_work(p) and not p.path.is_empty(), "Percurso de casa à escola")
	Game.money = 500
	g.daily.metabolism.body.saciedade = 0.3
	g.family.perform("lar")
	g.family.perform("preparar")
	_check(g.daily.metabolism.body.saciedade > 0.3 and Game.money == 500 - int(g.family.cfg.refeicao), "Refeição, saciedade e extrato")
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(g)))
	SaveGame.apply(g, data)
	_check(g.family.children.size() == 1 and g.sim.people.size() == count + 1, "Família após reabrir")
	_check(g.family.children[0].nome == p.first and g.family.children[0].sobrenome == p.last, "Identidade após reabrir")
	var invited: Person = null
	for local: Person in g.sim.people:
		if local.is_adult() and local.alive() and local.state == Person.IDLE and local.home_bid >= 0:
			invited = local
			break
	_check(invited != null, "Morador local para o teste de visita")
	if invited:
		g.family._come_for_dinner(invited)
		_check(invited.state == Person.WALK and int(invited.goal.get("bid", -1)) == home.bid and not invited.path.is_empty(), "Rota para o jantar no apartamento")
	if g.costa and g.interiors:
		# Emula a primeira consulta vencendo. O teste leve cobre o acordo
		# presencial do casal e a espera até o nascimento.
		g.family.plan = {"etapa": "gestacao", "inicio": Clock.day() - int(g.family.cfg.consultas[0]),
			"prazo": Clock.day() + 200, "avisado": false, "consultas": 0}
		g.family.begin()
		g.family.perform("planos")
		g.family.perform("consulta")
		_check(g.family.plan.consultas == 0 and g.hud.waypoint.is_finite(), "GPS da consulta de pré-natal")
		g.player.global_position = g.hud.waypoint
		g.family.perform("consulta")
		_check(g.family.plan.consultas == 1, "Consulta realizada no posto")
	print("FAMÍLIA NO MUNDO · %d verificações · %d falhas" % [checked, failed])
	get_tree().quit(1 if failed > 0 else 0)
