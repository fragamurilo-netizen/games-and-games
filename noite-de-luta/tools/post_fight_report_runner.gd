extends "res://tools/career_diary_runner.gd"
## Pega ações do jogo e acelera só o relógio da transmissão. Casos raros são
## controles nomeados; não são contabilizados como lutas da semente.
const Report := preload("res://scripts/systems/post_fight_report.gd")
const Kit := preload("res://scripts/ui/post_fight_kit.gd")


func _sig(w: GameWorld, b: Bout) -> String:
	return JSON.stringify([w.rng.state,w.next_id,w.user_team().balance,w.user_team().ledger,w.played_this_week,
		w.fighter(b.a).record,w.fighter(b.b).record,b.to_dict().res,b.reel]).sha256_text()


func _canonical(v: Variant) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(v)))


func _contrast(c: Color, bg: Color) -> float:
	var a := c.srgb_to_linear()
	var z := bg.srgb_to_linear()
	var l1 := a.r * 0.2126 + a.g * 0.7152 + a.b * 0.0722
	var l2 := z.r * 0.2126 + z.g * 0.7152 + z.b * 0.0722
	return (maxf(l1,l2) + 0.05) / (minf(l1,l2) + 0.05)


func _measure(fight: FightScreen, role: String, b: Bout, phone: Vector2i) -> Array:
	var pane := fight.find_child("PostFightSport",true,false) as PanelContainer
	var rows: Array = []
	if not _check(pane != null and pane.is_visible_in_tree(),"Cartão esportivo real no resultado: "+role):
		return rows
	var pair := [pane.find_child("Atleta1",true,false),pane.find_child("Atleta2",true,false)]
	_check(pair[0] != null and pair[1] != null,"Os dois atletas têm linhas próprias: "+role)
	var viewport := pane.get_viewport_rect()
	_check(pane.get_global_rect().position.x >= -0.5 and pane.get_global_rect().end.x <= viewport.end.x + 1.0,
		"Cartão cabe na largura da tela "+str(phone)+" "+role)
	var scale := float(phone.x) / maxf(1.0,viewport.size.x)
	for l: Label in pane.find_children("*","Label",true,false):
		var margin := l.get_global_rect()
		var min_size := l.get_combined_minimum_size()
		_check(margin.position.x >= -1.0 and margin.end.x <= viewport.end.x + 1.0 and min_size.x <= l.size.x+1.0 and min_size.y <= l.size.y+1.0,
			"Sem corte: "+l.text+" "+role+" "+str(phone))
		rows.append({"text":l.text,"rect":[margin.position.x,margin.position.y,margin.size.x,margin.size.y],
			"font_px":l.get_theme_font_size(&"font_size") * scale, "contrast":_contrast(l.get_theme_color(&"font_color"),Kit.INK)})
	_check(rows.all(func(q: Dictionary) -> bool: return float(q.contrast) >= 4.5),"Contraste de texto ao menos 4,5:1")
	for side in 2:
		_check(not Report.ranks(b,side).is_empty(),"Dois snapshots registrados no peso da luta "+str(side))
	var bottom := _action("Voltar ao card")
	_check(bottom != null and bottom.size.y * scale >= 44.0, "Ação de continuar no rodapé, alvo de toque")
	_check(bottom != null and get_viewport().gui_get_focus_owner() == bottom,"Foco acessível entra no botão do rodapé")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var out := FileAccess.open(out_dir.path_join(role+"-"+str(phone.x)+".json"),FileAccess.WRITE)
	if out != null:
		out.store_string(JSON.stringify({"phone":[phone.x,phone.y],"logical":[viewport.size.x,viewport.size.y],
			"labels":rows,"bout":b.id,"current_mode":role}, "  "))
	var texture := get_viewport().get_texture()
	if DisplayServer.get_name() != "headless" and texture != null:
		await RenderingServer.frame_post_draw
		var img := texture.get_image()
		if img != null and not img.is_empty():
			img.save_png(out_dir.path_join(role+"-"+str(phone.x)+".png"))
	return rows


func _finish_ui(fight: FightScreen, b: Bout) -> bool:
	fight.set_process(false)
	for i in 54:
		match fight._state:
			"round":
				fight._process(2.0)
				if not await _tap("Pular"):
					return false
				for k in 22:
					if fight._state != "round":
						break
					fight._process(1.0)
			"corner":
				if not await _tap_prefix("Começar o "):
					return false
			"recap":
				if not await _tap("Pular reprise"):
					return false
			"done":
				break
		await _frames(2)
		fight.set_process(false)
	await _frames()
	return _check(fight._state == "done" and b.status == "feita" and not b.reel.is_empty(),"Fluxo real resolveu e gravou a fita")


func _play(role: String, view: String, slot: int, seed: int) -> void:
	var pres := role == "presidente"
	var w := Org.new_career("Liga Farol QA","LFX","BRA",Color("#172F5A"),Color.GOLD,50000000.0,seed,"Recife") if pres \
		else Career.new_career("Academia Farol QA","AFQ","BRA","Recife",Color("#172F5A"),Color.GOLD,560000.0,seed)
	Tutorial.skip(w)
	var date := _arena(w,"Farol: noite do teste " + role,w.week)
	var a := _sport(w,81.0 if pres else 83.0)
	var z := _sport(w,71.0 if pres else 66.0)
	if pres:
		w.champions.M70 = z.id
		w.rankings.M70 = [a.id]
	else:
		a.team_id = w.user_team_id
		a.contract = {"cut":0.20,"fights":6}
		w.rankings.M70 = [z.id,a.id]
	var b := Org.book(w,date,z,a,true,true,1.0) if pres else Matchmaker.make_bout(w,date,a,z,false,true)
	if not _check(b != null,"Card real criado: " + role):
		return
	if not pres:
		var fixture_order := [b.b]
		for other: Fighter in w.in_division(b.division):
			if other.id not in [b.a,b.b] and fixture_order.size()<4:
				fixture_order.append(other.id)
		fixture_order.append(b.a)
		w.rankings[b.division]=fixture_order
	var expected := Impact.capture(w,b)
	var cash := w.user_team().balance
	AppSettings.fight_view = view
	get_tree().root.size = Vector2i(320,640)
	GameManager.use_slot(slot)
	GameManager.start_career(w)
	if not await _agenda(w,date):
		return
	if pres:
		if not await _tap("Ir para a luta acompanhada") or not await _tap("Assistir ao confronto"):
			return
	elif not await _tap("Preparar a luta") or not await _tap("Entrar no octógono"):
		return
	var fight := UIManager.current() as FightScreen
	if not _check(fight != null and fight._b.id == b.id, "A mesma luta entrou pelo menu: "+role):
		return
	if not await _finish_ui(fight,b):
		return
	for side in 2:
		var r := Report.ranks(b,side)
		_check(r.size()==2 and int(r[0][0])==int(expected[side][0]) and r[1]==Impact.capture(w,b)[side],
			"Snapshot representa o ranking real, lado "+str(side)+" "+role)
	var t := Report.title(w,b)
	if pres:
		_check(not t.is_empty() and int(t.after)==int(w.champions.M70) and t.label.contains(w.league_name()),"O título é da liga e peso reais")
		if int(b.result.get("winner_id",-1)) == a.id and not Report.voided(b):
			_check(t.events == [["won",a.id],["lost",z.id]],"Conquista e perda separadas no combate real")
	else:
		_check(t.is_empty(),"Luta comum não produz faixa de campeão")
		var credited := cash + float(b.purse_of(a.id).show) * 0.2
		_check(w.user_team().balance >= credited-0.01,"Economia real creditou a bolsa uma vez")
	var evidence := await _measure(fight,role,b,Vector2i(320,640))
	if not pres:
		_check(evidence.any(func(row: Dictionary) -> bool: return String(row.text).contains("↑") or String(row.text).contains("↓")),
			"A luta da semente muda ao menos uma posição numérica no cartão")
	_check(not evidence.is_empty(),"Mobile 320 aferido: "+role)
	if not await _tap("CagePulse TV"):
		return
	_check(UIManager.current().screen_name=="replay" and UIManager.current().params.bout==b.id,"Abre a fita gravada, não uma nova simulação")
	UIManager.back()
	await _frames()
	if not await _tap("Voltar ao card"):
		return
	var bid := b.id
	var snap := _canonical(b.to_dict().res)
	var tape := _canonical(b.reel)
	var balances := _canonical([w.user_team().balance,w.user_team().ledger])
	var sign := _sig(w,b)
	Career.simulate(w,b)
	Career.resolve(w,b,b.result,null)
	_check(_sig(w,b)==sign,"Voltar não reaplica economia, ranking, fita nem RNG")
	var loaded := await _save(w,slot)
	if loaded == null:
		return
	b = loaded.bout(bid)
	_check(b != null and _canonical(b.to_dict().res)==snap and _canonical(b.reel)==tape
		and _canonical([loaded.user_team().balance,loaded.user_team().ledger])==balances,
		"Continue conserva resultado, ranking, título, caixa e replay: "+role)
	if b != null:
		UIManager.push("fight",{"bout":b.id,"return_to_card":true})
		await _frames()
		fight=UIManager.current() as FightScreen
		_check(fight!=null and fight._state=="done" and _canonical(b.to_dict().res)==snap,"Rever pós-luta não volta ao ringue: "+role)
		if fight!=null:
			get_tree().root.size=Vector2i(390,844)
			await _frames(12)
			await _measure(fight,role,b,Vector2i(390,844))
	print("CAGE QA ",role," / ",view," seed=",seed," bout=",b.id," / ",b.result.method," digest=",_sig(loaded,b))
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()


func _controls() -> void:
	var old := Bout.new()
	_check(Report.ranks(old,0).is_empty() and Report.movement([]).key=="unknown","Save sem histórico não inventa antes/depois")
	for case: Array in [
		[[[8,false],[4,false]],"up","↑ 4"],[[[3,false],[6,false]],"down","↓ 3"],[[[7,false],[7,false]],"same","Sem mudança"],
		[[[-1,false],[12,false]],"entry","Entrou no ranking"],[[[4,false],[-1,false]],"exit","Saiu do ranking"],
		[[[-1,false],[-1,false]],"same","Sem ranking nos dois momentos"],[[[8,false],[0,false]],"belt","Mudou o status de campeão"]]:
		var x := Report.movement(case[0])
		_check(x.key==case[1] and x.text==case[2],"Movimento simbólico "+String(case[2]))
	_check(Report.movement([[9,false],[1,false]],true).key=="void","Resultado revisto não promete progresso")
	var w := GameWorld.new()
	var ev := _arena(w,"Comissão QA - controles",w.week)
	var a := _sport(w,73.0)
	var z := _sport(w,74.0)
	w.rankings.M70 = [z.id]
	w.champions.M70 = a.id
	a.title_defenses=2
	var b := Matchmaker.make_bout(w,ev,a,z,true,true)
	var before := Report.start(w,b,ev,false)
	b.result={"winner_id":a.id,"method":"DEC"}
	a.title_defenses=3
	Report.complete(w,b,before)
	var defended := Report.title(w,b)
	_check(defended.events==[["defended",a.id]] and int(defended.defenses)==3,"Defesa confirmada e contador do mesmo peso")
	b.result={"winner_id":-1,"method":"EMP"}
	Report.complete(w,b,before)
	_check(Report.title(w,b).events==[["retained",a.id]],"Empate retém e não soma defesa")
	b.result={"winner_id":a.id,"method":"DEC","overturned":true}
	Report.complete(w,b,before)
	_check(Report.title(w,b).events.is_empty(),"Anulação não declara conquista/defesa")
	b.result={"winner_id":z.id,"method":"DEC"}
	b.title_for=a.id
	Report.complete(w,b,before)
	_check(Report.title(w,b).events==[["retained",a.id]],"Pesagem: vencedor inelegível não recebe o cinturão")
	b.lg="zen:t"
	_check(Report.start(w,b,ev,false).is_empty(),"Título com sigla e evento contraditórios não é rotulado")


func _ready() -> void:
	if not OS.get_user_data_dir().contains("CagePulse-QA-PostFight-400") or GameManager.any_save():
		push_error("Perfil QA descartável não confirmado; abstendo de ler ou gravar saves.")
		get_tree().quit(90)
		return
	Portraits.process_mode=Node.PROCESS_MODE_DISABLED
	AppSettings.reduce_motion=true
	AppSettings.real_ufc=false
	RealWorld.pending=false
	get_tree().root.size=Vector2i(320,640)
	var main: Node=load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames()
	await UIManager.screens_ready()
	_controls()
	await _play("empresario","2d",1,2107)
	RealWorld.pending=false
	await _play("presidente","texto",2,2113)
	UIManager.close_all_modals()
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames()
	main.queue_free()
	await _frames()
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main=null
	print("Pós-luta 4.00: ",checks," verificações; ",fails," falhas")
	get_tree().quit(1 if fails>0 else 0)
