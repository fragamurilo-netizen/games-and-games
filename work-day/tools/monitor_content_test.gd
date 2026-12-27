extends Node
## --tool=monitor_content_test [--out=/pasta]. Só os quadros do jogo, em resolução nativa.
const Document := preload("res://scripts/computer/live_document.gd")
const View := preload("res://scripts/computer/workstation.gd").View
const PRIVATE := "TEXTO_PESSOAL"
var out := ""
var checks := 0
var failed := 0
var scenes := {}
var screen := Document.new()


func _check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(why)


func _record(pc: ComputerSystem, e: Employee, expected: String, auxiliary := false) -> void:
	var row := pc.work.screen_frame(e, auxiliary)
	var now := pc.sim.clock_text()
	_check(row.layout == expected, "App %s observado %s" % [expected, row.layout])
	screen.refresh(row, pc.work.portal, now)
	_check(not PRIVATE in JSON.stringify(row) + screen.visible_text, "Texto privado fora da tela")
	var cursor := screen.pointer
	_check(not screen.refresh(row, pc.work.portal, now) and screen.pointer == cursor, "Cursor estável")
	_check(Rect2(Vector2.ZERO, Document.SIZE).has_point(cursor), "Cursor no monitor")
	if not scenes.has(expected):
		scenes[expected] = [row, pc.work.portal, now]


func _company(cid: String) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid, "m", 788)
	sim.hour = 10.0
	var store := DeskInteractions.new()
	store.setup(sim, [{"desk": DeskInteractions.OWN_DESK, "position": sim.boss.pos, "item": ""}])
	var pc := store.pc
	var e := sim.staff[0]
	e.status = "presente"
	e.phase = "fazendo"
	e.slot = sim.workstation_slot(e.mesa, "trabalhar")
	e.act = DB.activities.trabalhar
	e.talking = false
	e.ocupado_chefe = false
	e.moving = false
	e.trabalho_min_hoje = 56.25
	e.produzido_hoje = 1.47
	var p: Dictionary = sim.projects[0]
	p.feito = p.pontos * 0.56
	var job: String = e.cargo
	for row: Array in {"agencia": [["Designer", "studio"], ["Redatora", "brief"], ["Desenvolvedor", "code"]], "advocacia": [["Advogada", "legal"]], "atendimento": [["Operadora", "calls"]]}[cid]:
		e.cargo = row[0]
		_record(pc, e, row[1])
	e.cargo = job
	ProjectsModule.add_task(sim, pc.store, e.id, p.id, PRIVATE, "doing")
	_record(pc, e, "sheet", true)
	_check(screen.frame.tasks == [0, 1, 0] and screen.frame.rows.size() == sim.projects.size(), "Planilha real")
	var rows: Array = screen.frame.rows
	e.cargo = "Gerente de projetos"
	_record(pc, e, "board")
	_check(screen.frame.rows == rows, "Projetos do segundo monitor")
	e.cargo = job
	var copy := pc.work.edit(ComputerSystem.BOSS, "", PRIVATE, PRIVATE, p.id)
	pc.work.send(ComputerSystem.BOSS, e.id, PRIVATE, copy.id)
	_record(pc, e, "mail")
	pc.work.tick()
	_record(pc, e, "mail")
	_check(screen.frame.sent, "Recibo")
	var ticket := TicketsModule.create(pc.store, ComputerSystem.BOSS, PRIVATE, 1, sim.clock_text())
	TicketsModule.assign(pc.store, ComputerSystem.BOSS, ticket.id, e.id, 1, sim.clock_text())
	pc.work.tick()
	e.trabalho_min_hoje += 5.0
	_record(pc, e, "ticket")
	_check(is_equal_approx(screen.frame.progress, 0.5), "Chamado acompanha o relógio")
	e.trabalho_min_hoje += 5.0
	pc.work.tick()
	var order := pc.work.assign(p.id, e.id, PRIVATE)
	pc.work.tick()
	e.trabalho_min_hoje += 9
	_record(pc, e, "edit")
	_check(screen.visible_text == str(pc.work.portal.sample).left(floori(pc.work.portal.sample.length() * 0.75)), "Texto parcial exato")
	e.trabalho_min_hoje += 3
	pc.work.tick()
	_record(pc, e, "review")
	_check(screen.visible_text == pc.work.portal.sample, "Texto da entrega")
	pc.work.review(order.id, "revise", PRIVATE)
	pc.work.tick()
	e.trabalho_min_hoje += 4
	_record(pc, e, "edit")
	_check(screen.visible_text == str(pc.work.portal.revision).left(floori(pc.work.portal.revision.length() * 0.5)), "Revisão parcial")
	scenes["revision"] = [screen.frame, pc.work.portal, sim.clock_text()]
	e.talking = true
	_record(pc, e, "break")
	_check(screen.visible_text == "" and not screen.frame.has("project"), "Interrompeu a exibição")
	e.moving = true
	_check(pc.work.screen_frame(e).mode == View.OFF, "Estação vazia")


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_company(cid)
	screen.free()
	_check(checks >= 140 and scenes.size() == 13, "Conteúdo gerado para todas as telas")
	if not out.is_empty():
		await _page("gestao", ["board", "sheet", "studio", "review"])
		await _page("criacao", ["studio", "code", "sheet", "brief"])
		await _page("entrega", ["edit", "review", "revision", "mail"])
		await _page("rotina", ["ticket", "legal", "calls", "break"])
	print("MONITOR_CONTENT ", checks, " falhas ", failed)
	get_tree().quit(1 if failed else 0)


func _page(label: String, keys: Array) -> void:
	var page := Control.new()
	add_child(page)
	for i in keys.size():
		var document := Document.new()
		page.add_child(document)
		document.position = Vector2(80 + (i % 2) * 928, 46 + (i / 2) * 520)
		document.size = Document.SIZE
		var pair: Array = scenes[keys[i]]
		document.refresh(pair[0], pair[1], pair[2])
	for i in 3:
		await RenderingServer.frame_post_draw
	_check(get_viewport().get_texture().get_image().save_png(out.path_join(label + ".png")) == OK, label)
	page.free()
