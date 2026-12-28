extends Node
## Executa o fluxo da opção do menu até o placar com o mesmo sorteio.
var bad := 0
var total := 0
var g: Node


func check(v: bool, what: String) -> void:
	total += 1
	if not v:
		print("FALHOU ",what)
		bad += 1


func tap(code: Key) -> void:
	for down: bool in [true,false]:
		var e := InputEventKey.new()
		e.pressed = down
		e.keycode = code
		e.physical_keycode = code
		Ctl.feed(e)
	g._process(0.016)
	g._process(0.016)


func sample(mark: float, txt: String, place := 1) -> Array:
	var rows := []
	for j in place:
		rows.append({"p":{"eu":j == place-1},"txt":txt,"valor":mark})
	return rows


func scoring() -> void:
	var m := preload("res://scripts/core/local_match.gd").new()
	var race := {"rm":9.9,"menor":true}
	m.begin(race,[],1,1)
	check(not m.take_over(),"não pula a vez")
	m.record(sample(10.71,"10,71"),[])
	check(m.take_over(),"passa o controle após a primeira marca")
	m.record(sample(10.45,"10,45"),[])
	m.record(sample(8.0,"8"),[])
	check(m.points == Vector2i(0,1) and m.rounds == 1, "tempo menor e sem duplicação")
	m.begin({"rm":8.5},[],1,1)
	check(m.turn == 1, "ordem alternada")
	m.record(sample(7.1,"7,10"),[])
	m.take_over()
	m.record(sample(7.3,"7,30"),[])
	check(m.points == Vector2i(1,1), "marca maior")
	m.begin(race,[],1,1)
	m.record(sample(10.411,"10,41"),[])
	m.take_over()
	m.record(sample(10.414,"10,41"),[])
	check(m.ties == 1 and m.winner == -1, "empate na precisão exibida")
	m.begin(race,[],1,1)
	m.record(sample(0,"DQ"),[])
	m.take_over()
	m.record(sample(17.1,"17,10"),[])
	check(m.winner == 0,"desclassificação não vence")
	m.begin({},[],1,1)
	m.record(sample(0,"",3),[{"won":true}])
	m.take_over()
	m.record(sample(0,"",2),[])
	check(m.winner == 1 and m.ledger[0].wins == 1,"torneio por posição")
	m.reset()
	check(m.points == Vector2i.ZERO and m.rounds == 0 and not m.complete(),"nova sessão")


func options() -> void:
	var cfg := {"ajuda":0}
	Ctl.configure_aids(cfg)
	check(Sport.ease_k() > 1.0 and Ctl.flick_threshold() < 0.6, "tempo e gesto acessíveis")
	var safe := Ctl.pass_score(0.3,0.2,2.5,true)
	cfg["aux_tempo"] = 3
	Ctl.configure_aids(cfg)
	check(Sport.ease_k() == 1.0 and Ctl.flick_threshold() < 0.6, "sobreposição independente")
	cfg["ajuda"] = 2
	Ctl.configure_aids(cfg)
	check(Ctl.flick_threshold() > 0.7 and safe > Ctl.pass_score(0.3,0.2,2.5,true), "ângulo e gesto na simulação")
	Ctl.bot_on = true
	check(Ctl.flick_threshold() == 0.68 and Ctl.aid(Ctl.Aid.BALANCE) == 0.0,"robô independente")
	Ctl.bot_on = false
	Ctl.configure_aids({"ajuda":1})


func duel() -> void:
	g = (load("res://scripts/core/game.gd") as Script).new()
	get_tree().root.add_child.call_deferred(g)
	for i in 5:
		await get_tree().process_frame
	g.set_process(false)
	g._open("menu")
	var before_book: Dictionary = Save.d.duplicate(true)
	g.sel = TelasInicio.lugar(g, "atlas")
	tap(KEY_ENTER)
	check(g.state == "atlas" and g.book.team.size() == 18, "almanaque inclui titulares e reservas")
	var first: String = g.book.key
	g.sel = 3
	tap(KEY_RIGHT)
	check(g.book.index == 1 and g.book.key != first, "troca de atleta")
	g.sel = 4
	tap(KEY_RIGHT)
	check(g.book.page == 1 and not g.book.skills.is_empty(), "ficha de atributos")
	tap(KEY_ESCAPE)
	check(g.state == "menu" and Save.d == before_book, "a consulta não grava dados")
	g.sel = TelasInicio.lugar(g, "rede")
	tap(KEY_ENTER)
	check(g.state == "rede" and g.online.page == "home", "sala de duelos")
	tap(KEY_ENTER)
	check(g.online.page == "host" and g.online.net.link == null, "opções antes de abrir a porta")
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	check(g.state == "menu" and Save.d == before_book, "voltar da sala sem conexão")
	g.sel = TelasInicio.lugar(g, "local")
	tap(KEY_ENTER)
	check(g.state == "lista" and g.format == g.Format.LOCAL,"acesso pelo menu")
	g.sel = g.list().find(Roster.event("100m"))
	check(g.sel >= 0,"prova na lista")
	tap(KEY_ENTER)
	check(g.state == "partida" and g.local_duel(),"opções antes do duelo")
	tap(KEY_ENTER)
	check(g.state == "vez" and g.local_duel(),"tela de entrega")
	var before: Dictionary = Save.d.duplicate(true)
	var sd: int = g._sport_seed
	var ref: Array = g.local_match.roster.duplicate(true)
	for turn in 2:
		g.t = 1.5
		g.fade = 0.0
		g._process(0.016)
		tap(KEY_ENTER)
		for i in 600:
			g._process(0.02)
			if g.state == "prova" and g.sport != null:
				break
			await get_tree().process_frame
		check(g.state == "prova" and g.sport != null,"partida de J%d" % (turn+1))
		if g.sport == null:
			return
		check(g._sport_seed == sd and g.people[0].nome == ref[0].nome and g.local_match.turn == turn,"mesmo sorteio")
		Ctl.clear()
		Ctl.bot_on = true
		Sport.draw_anim = false
		for i in 5400:
			g.sport.advance(1.0/60.0,true)
			if g.state == "resultado":
				break
		Ctl.bot_on = false
		Ctl.clear()
		check(g.state == "resultado" and g.local_match.ledger[turn].get("valid",false),"marca real")
		check(ref == g.local_match.roster,"elenco preservado")
		print("J",turn+1," ",g.local_match.ledger[turn])
		g.t = 1.2
		g.fade = 0.0
		tap(KEY_TAB)
		check(g.report_page == 0, "abre estatísticas")
		tap(KEY_ESCAPE)
		check(g.report_page == -1, "fecha estatísticas")
	check(g.local_match.complete() and g.local_match.winner == -1,"mesmo robô e mesma prova")
	check(Save.d == before,"sem alterações da carreira")
	tap(KEY_R)
	for i in 24:
		g._process(0.02)
	check(g.state == "vez" and g.local_match.turn == 1,"revanche alterna quem começa")


func _ready() -> void:
	Save.dry = true
	Cast.stub = true
	scoring()
	options()
	await duel()
	# fecha como o jogo fecha: tira a tela, cala o som e deixa o servidor de áudio largar os arquivos
	g.queue_free()
	Sfx.cala()
	for i in 12:
		await get_tree().process_frame
	print("Duelo local e assistência · %d verificações, %d falhas" % [total,bad])
	get_tree().quit(int(bad != 0))
