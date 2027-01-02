extends "res://tools/post_fight_report_runner.gd"
const Art := preload("res://scripts/ui/title_art_kit.gd")

func _asset_checks() -> void:
	var book := {}
	var cells := ["won","defended","retained","lost","current"]
	for kind: String in cells:
		var t := Time.get_ticks_usec()
		var tex := Art.texture(kind)
		var dt := float(Time.get_ticks_usec()-t)/1000.0
		_check(tex != null and tex.get_size() == Vector2(112,112),"Arte vetorial carrega em 112px "+kind)
		_check(tex == Art.texture(kind),"Cache reutilizado "+kind)
		var spec := Art.style(kind)
		for color: Color in [spec[2],Art.BODY,Art.SUB]:
			_check(_contrast(color,spec[0])>=4.5,"Contraste calculado no fundo real "+kind)
		var key := Art.motif(kind)
		if not book.has(key):
			var source: String = Art.CROWN if key=="ascensao" else (Art.SPLIT if key=="passagem" else Art.SHIELD)
			var png := Image.new()
			var valid := png.load_svg_from_string(source)==OK
			_check(valid and png.get_pixel(0,0).a==0 and (png.get_pixel(56,56).a>0.9 if kind!="lost" else (png.get_pixel(56,56).a<0.5 and png.get_pixel(71,56).a>0.9)),"Transparência e relevo no alpha real "+kind)
			if valid:
				var hash_png := png.get_data().hex_encode().sha256_text()
				book[key]=hash_png
				png.save_png(out_dir.path_join(key+"-112.png"))
				png.resize(42,42,Image.INTERPOLATE_LANCZOS)
				png.save_png(out_dir.path_join(key+"-42.png"))
			print("REINADO SVG ", key," | bake headless ",snappedf(dt,0.01),"ms")
	_check(book.size()==3 and book.ascensao!=book.guarda and book.ascensao!=book.passagem and book.guarda!=book.passagem,
		"Silhuetas diferentes mesmo em escala de tela")

func _band(root_view: Node, kind: String) -> PanelContainer:
	return root_view.find_child("TitleArtwork_"+kind,true,false) as PanelContainer

func _geometry(root_view: Node, kind: String, phone: int) -> void:
	var pane := _band(root_view,kind)
	if not _check(pane != null, "Faixa visível em "+str(phone)+" "+kind):
		return
	var viewport := pane.get_viewport_rect()
	var fixed := pane.get_global_rect()
	_check(fixed.position.x >= -0.5 and fixed.end.x<=viewport.end.x+1.0,"Faixa cabe no menu em "+str(phone))
	for l: Label in pane.find_children("*","Label",true,false):
		var min_size := l.get_combined_minimum_size()
		_check(min_size.x<=l.size.x+1.0 and min_size.y<=l.size.y+1.0, "Legenda sem corte em "+str(phone)+" "+l.text)
	# Com desenho na tela o motivo de quem é ou foi campeão é a placa do cinturão da liga; sem ele, a gravura.
	var emblem := pane.find_child("Emblema",true,false) as Control
	var icon := emblem as TextureRect
	var plate := emblem as BeltArt
	_check((icon != null and icon.texture != null) or (plate != null and not plate.look.is_empty()), "Motivo presente em "+str(phone))
	_check(emblem != null and emblem.size.x >= 40.0 and emblem.size.y >= 40.0, "Motivo legível em "+str(phone))

func _fake_fixture(w: GameWorld, ev: FightEvent, b: Bout, old: Fighter, challenger: Fighter, state: String) -> void:
	# Ledger sintético para verificar cada ramo de pintura; lutas reais ficam no runner-base.
	w.champions.M70=old.id
	var pre := Report.start(w,b,ev,false)
	b.result = {"winner_id": -1 if state=="retained" else (challenger.id if state=="won" else old.id),
		"winner":-1 if state=="retained" else (1 if state=="won" else 0), "method":"EMP" if state=="retained" else "DEC"}
	if state == "won":
		w.champions.M70 = challenger.id
	elif state == "defended":
		old.title_defenses = 3
	elif state == "void":
		b.result["overturned"] = true
	Report.complete(w,b,pre)
	b.status="feita"
	ev.done = state!="scheduled"

func _displays() -> void:
	var w := Org.new_career("Liga do Cais QA","LCX","BRA",Color("#0F1826"),Color.GOLD,50000000.0,1927,"Recife")
	var old := _sport(w,81.0)
	var challenger := _sport(w,78.0)
	var ev := _arena(w,"Noite do Cais QA",w.week)
	w.champions.M70 = old.id
	w.rankings.M70=[challenger.id]
	var b := Matchmaker.make_bout(w,ev,old,challenger,true,true)
	if not _check(b!=null,"Fixture da noite de cinturão"):
		return
	Tutorial.skip(w)
	GameManager.use_slot(1)
	GameManager.start_career(w)
	for phone: Vector2i in [Vector2i(320,640),Vector2i(390,844)]:
		get_tree().root.size=phone
		for state: String in ["won","defended","retained","void"]:
			_fake_fixture(w,ev,b,old,challenger,state)
			UIManager.goto("event",{"id":ev.id})
			await _frames(6)
			if state=="void":
				_check(_band(UIManager.current(),"won")==null and _band(UIManager.current(),"defended")==null,"Anulação sem destaque falso no evento")
			else:
				_geometry(UIManager.current(),state,phone.x)
			var block := Kit.build(w,b)
			var l := block.find_child("TitleArtwork_lost",true,false)
			_check((l!=null)==(state=="won"),"Fim do reinado só aparece na troca do cinturão")
			if state=="void":
				_check(_band(block,"won")==null and _band(block,"defended")==null,"Anulação sem gravação de conquista")
			block.free()
		_fake_fixture(w,ev,b,old,challenger,"defended")
		UIManager.goto("fighter",{"id":old.id})
		await _frames(7)
		_geometry(UIManager.current(),"current",phone.x)
		UIManager.goto("fighter",{"id":challenger.id})
		await _frames(7)
		_check(_band(UIManager.current(),"current")==null,"Desafiante não ganha selo de campeão")
	var u := Time.get_ticks_usec()
	for i in 80:
		var box := Art.band("won" if i % 2 == 0 else "defended", "Faixa de leitura", "Categoria · liga")
		box.free()
	print("REINADO UI 80x warm-up/band headless ",snappedf(float(Time.get_ticks_usec()-u)/80.0/1000.0,0.001),"ms/band; somente construção de Controls")
	var cached := Art.texture("won")
	_check(cached.get_size() == Vector2(112,112),"Textura reutilizada nos loops")

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CagePulse-QA-PostFight-400-Reinado") or GameManager.any_save():
		push_error("Sem perfil isolado, arte QA cessa")
		get_tree().quit(90)
		return
	Portraits.process_mode=Node.PROCESS_MODE_DISABLED
	AppSettings.reduce_motion=true
	AppSettings.real_ufc=false
	RealWorld.pending=false
	var main: Node=load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames()
	await UIManager.screens_ready()
	_asset_checks()
	await _displays()
	UIManager.close_all_modals()
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	main.queue_free()
	await _frames()
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main=null
	print("Arte de reinado: ",checks," verificações; ",fails," falhas")
	get_tree().quit(1 if fails>0 else 0)
