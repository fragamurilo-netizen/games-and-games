extends Node
## godot --resolution 960x540 --script res://tools/design_shots.gd -- --runner=ceremony_runner --out=DIR
## Também roda em --headless. Uma única luta de teste, dois visores e nenhum atleta real.
const Live := preload("res://scripts/ui/fight2d/round_broadcast.gd")
const Desk := preload("res://scripts/ui/fight2d/ceremony_desk.gd")
var out_dir := "user://cerimonia"
var st: FightStage2D
var view: FightView3D
var checks := 0
var fails := 0
var current := ""
var snapshots := {}


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		push_error(msg)
		fails += 1


func _advance(n: int) -> void:
	for _i in n:
		st._process(1.0/30.0)


func _beat(kind: String, n := 1) -> Dictionary:
	return {"r":n, "n":n, "t":0.0, "type":kind, "side":-1, "pos":"solto", "g":"", "top":-1, "cage":false, "dist":1}


func _shot(tag: String, scene: String = "") -> void:
	st._wipe = 0.0
	st._camera(0.0,true)
	st.queue_redraw()
	if view != null:
		view._snap = true
		view._process(1.0/30.0)
		_check(scene == "" or view._scene == scene, "Cena %s, esperada %s" % [view._scene,scene])
	var state := [st._winner,st._method,st._girl_cam,st._girl_n,st._stat_r,st._focus,st._ann,st._bt,st.program.caller]
	if snapshots.has(tag):
		_check(snapshots[tag] == state, "Continuidade " + tag)
	else:
		snapshots[tag] = state
	print(current, " ", tag, " ",state)
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_check(img.save_png(out_dir.path_join(current+"-"+tag+".png")) == OK, tag)


func _show(spatial: bool) -> void:
	current = "3d" if spatial else "2d"
	var w := GameWorld.new()
	w.rng.seed = 238
	var a := FighterGenerator.make(w,"M77",74.0,28,false,"BRA")
	var b := FighterGenerator.make(w,"M77",74.0,32,false,"USA")
	a.first = "César"
	a.last = "Antunes"
	b.first = "Neil"
	b.last = "Kerr"
	a.nickname = ""
	b.nickname = ""
	a.record = {"w":17,"l":3,"d":0}
	b.record = {"w":14,"l":2,"d":0}
	var before := w.rng.state
	st = Live.new()
	st.setup(w,a,b)
	st.production = 2
	st.apply_identity({"key":"lgc","c1":Color("#813ac3"),"c2":Color("#262334"),"name":"Prime Combat","logo":"PRIME"})
	st.bout_info = {"event":"Prime Combat 33","city":"Recife","venue":"Arena Recife","slot":"Luta principal","div":"Meio-médio","rounds":3}
	st.set_scorebug({"a":"ANTUNES","b":"KERR","rounds":3,"title":"LUTA PRINCIPAL"})
	st.theme = load("res://assets/theme/main_theme.tres")
	st.intro = true
	st.walkout = true
	st.custom_minimum_size = Vector2.ZERO
	var display: Control = st
	if spatial:
		view = FightView3D.new()
		view.setup(st,st._org,st.logo)
		display = view
	display.size = get_window().size
	add_child(display)
	st.set_process(false)
	display.set_process(false)
	await get_tree().process_frame
	st._start(_beat("round"))
	_check(st.holding() and st._walk_on(),"Abertura espera a caminhada")
	st._wk.cast[1].pole = st._wk.cast[1].ent != "bandeira"
	_advance(61)
	await _shot("01-entrada","entrada")
	if spatial:
		_check(view._flags.has(1) and view._flags[1].visible, "Bandeira do canto azul")
	st._walk_end()
	st._act.walk = 0.0
	_advance(69)
	await _shot("02-locutor","locutor")
	st._act.pre = 0.0
	st._caption_t = 0.0
	for moment: Array in [[0.079,"03-revista","revista"],[0.174,"04-azul","azul"],[0.656,"05-ficha","instrucoes"],[0.917,"06-arbitro","instrucoes"]]:
		for it in 18:
			st._act.p = moment[0]
			_advance(1)
		await _shot(moment[1],moment[2])
	st.skip()
	_check(not st.holding() and not st._loc_on() and not st._walk_on() and st._caption_t == 0.0,"Pulo encerra corte e legenda")
	st._start(_beat("fim_round"))
	st._stat[0].g = 22
	st._stat[1].g = 14
	_advance(122)
	await _shot("07-round","round")
	_check(st._girl_cam and st._girl_n == 2 and st.girl.fem,"Placa do round dois")
	if spatial:
		var board = view._board
		_check(board != null and board.visible and board.number.text == "2","Número no objeto")
		var mid: Vector3 = (view._cast[st.girl].na_hand + view._cast[st.girl].fa_hand)*0.5
		_check(board.position.distance_to(mid) < 0.53,"Placa nas mãos")
		for sign_x in [-1.0,1.0]:
			var point: Vector2 = view._cam.unproject_position(board.to_global(Vector3(sign_x*1.12,0.83,0)))
			_check(Rect2(Vector2.ZERO,view._vp.size).has_point(point),"Placa dentro do plano " + str(point))
	_advance(95)
	await _shot("08-numeros","intervalo")
	_advance(roundi(FightStage2D.STATS_S*30.0))
	await _shot("09-canto","intervalo")
	_check(st._focus == 0 and not st._girl_cam,"A instrução vem depois dos números")
	st._medical_side = 1
	_advance(6)
	await _shot("10-atendimento","medico")
	_check(not st._girl_live,"Atendimento sem placa")
	st._medical_side = -1
	st._start(_beat("round",2))
	_advance(36)
	st.decision(0)
	st.result_info = {"side":0,"method":"DEC","name":"César Antunes","cards":[["P. Souza",29,28],["N. Lima",30,27],["S. Lopes",29,28]]}
	st.announce(true,"NOVO CAMPEÃO")
	_advance(60)
	await _shot("11-cartoes","leitura")
	if spatial:
		_check(view._figs[0].plate.visible and st.rigs[0].belt == 0.0, "Dirigente ainda carrega o cinturão")
	_advance(62)
	await _shot("12-cinturao","vitoria")
	_check(st._winner == 0 and st.rigs[0].belt > 0.5,"Cinturão depois da leitura")
	if spatial:
		_check(view._figs[0].relief.visible and not view._figs[1].plate.visible,"Uma única fivela")
	_check(before == w.rng.state, "RNG da carreira")
	display.queue_free()
	view = null
	await get_tree().process_frame


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.reduce_motion = false
	AppSettings.fight_quality = 2
	var d := Desk.new()
	d.configure("ufc",1,"USA",true,[1,2],true,false)
	_check(d.caller == "Bruce Buffer" and d.host != d.caller,"Equipe real só no texto")
	d.configure("ufc",1,"USA",true,[1,2],false,false)
	_check(d.caller == d.host and d.referee not in Desk.UFC_REFS,"Pessoas fictícias no espelho")
	await _show(false)
	if DisplayServer.get_name() != "headless":
		await _show(true)
	var w := GameWorld.new()
	w.rng.seed = 52
	st = Live.new()
	st.setup(w, FighterGenerator.make(w,"F57",72),FighterGenerator.make(w,"F57",72))
	st.size = Vector2(800,450)
	add_child(st)
	st.set_process(false)
	AppSettings.reduce_motion = true
	st._start(_beat("round"))
	_check(not st.holding(),"Abertura reduzida")
	st._start(_beat("fim_round"))
	_advance(48)
	_check(not st._girl_live and not st._girl_cam,"Intervalo reduzido")
	st.decision(-1)
	st.announce(false)
	_advance(100)
	_check(st._ann_said and st._winner == -1 and st._iv == null and st.promoter == null,"Empate sem campeão")
	st._method = "SR"
	st._ann = -1.0
	_advance(3)
	_check(st._ann < 0.0,"Anulação não é empate")
	st.queue_free()
	await get_tree().process_frame
	print("Cerimônias · %d testes · %d falhas" % [checks,fails])
	get_tree().quit(int(fails > 0))
