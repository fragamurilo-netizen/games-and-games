extends Node
## Somente em perfil de teste vazio.
## godot --script res://tools/design_shots.gd -- --runner=athlete_runner --out=DIR [--pc] [--real]
const Program := preload("res://scripts/systems/athlete_program.gd")
const Coach := preload("res://scripts/systems/coaching.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Creation := preload("res://scripts/ui/screens/new_career_screen.gd")
var out_dir := "user://test-athlete"
var failures := 0


func check(ok: bool, label: String) -> bool:
	print("ok    " if ok else "FALHA ",label)
	if not ok:
		failures += 1
	return ok


func shot(label: String) -> void:
	for i in 6:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		for i in 220:
			if Portraits.pending() == 0:
				break
			await get_tree().process_frame
		await get_tree().create_timer(0.38).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(label+".png"))


func _ready() -> void:
	for i in range(1,GameManager.SLOTS+1):
		if GameManager.slot_used(i):
			push_error("Use um perfil sem carreiras.")
			get_tree().quit(1)
			return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 7:
		await get_tree().process_frame
	await UIManager.screens_ready()
	if main.desktop != null:
		get_tree().root.size = Vector2i(1280,720)
	AppSettings.world_real = "--real" in OS.get_cmdline_user_args()
	AppSettings.reduce_motion = true
	UIManager.push("new_career",{"slot":2})
	UIManager.current().call("_change_role","atleta")
	UIManager.current().refresh()
	await shot("01-papel")
	if "--entry" in OS.get_cmdline_user_args():
		await _entry()
		return
	var initial := Creation._make_world({"role":"atleta","real":AppSettings.world_real,"seed":409})
	check(MirrorWorld.is_mirror(initial) != AppSettings.world_real, "Universo escolhido")
	UIManager.push("athlete_select",{"draft":initial,"slot":2,"photos":false})
	var selector := UIManager.current()
	await shot("02-elenco")
	check(GameManager.world == null,"Seleção sem iniciar a carreira")
	var target := "Alex Pereira" if AppSettings.world_real else "Alan Peres"
	selector.call("_update",target)
	check(selector.get("_hits").size() >= 1, "Busca por " + target)
	selector.call("_update","")
	var f: Fighter
	for row: Dictionary in selector.get("_hits"):
		var candidate: Fighter = row.f
		var rank := initial.rank_of(candidate)
		if AppSettings.world_real and not Coach.can_gain(candidate,"maos"):
			continue
		if candidate.division == "M70" and Matchmaker.bookable(initial,candidate) and rank >= 22 and rank < 100 and not Leagues.signed(candidate):
			f = candidate
			break
	if not check(f != null,"Candidato ativo livre"):
		get_tree().quit(1)
		return
	selector.call("_pick",f)
	await shot("03-escolha")
	check(not GameManager.slot_used(2),"Voltar antes da confirmação mantém o espaço livre")
	await selector.call("_begin",f)
	var w := GameManager.world
	var fid := f.id
	check(w.role == "atleta" and w.user_fighters().size() == 1 and Mode.selected(w) == f,"Um só titular  ·  " + f.display_name())
	check(Signing.exit_snapshot(w,f).is_empty() and w.goals.is_empty(),"Sem rescisão ou mandato de empresário")
	check(UIManager.tabs().size() == 5 and UIManager.tabs()[1] == "athlete_train","Cinco áreas do atleta")
	await shot("04-inicio")
	UIManager.switch_area("rankings")
	await shot("05-ranking")
	UIManager.push("secoes")
	UIManager.push("fighter",{"id":int(w.champions[f.division])})
	await shot("06-rival")
	check(UIManager.current().get_script().resource_path.ends_with("/fighter_screen.gd"),"Seções abre a ficha do adversário")
	UIManager.back()
	UIManager.back()
	UIManager.switch_area("athlete_offers")
	for i in 6:
		if not Mode.offers(w,f).is_empty():
			break
		await GameManager.advance_week_async()
		UIManager.current().refresh()
	await shot("07-propostas")
	var offers := Mode.offers(w,f)
	if not check(not offers.is_empty(),"Proposta de luta"):
		get_tree().quit(1)
		return
	var o: Dictionary = offers.front()
	var response := Program.negotiate(w,o,"bolsa15")
	check(not response.gone and Negotiation.asked(o,"bolsa"),"Contraproposta de bolsa registrada")
	check(Mode.book(w,o).is_empty(),"Proposta aceita")
	check(not Mode.book(w,o).is_empty(),"Proposta não pode ser aceita duas vezes")
	var b := w.bout(f.bout_id)
	if not check(b != null and int(f.camp.bout) == b.id,"Camp ligado à luta aceita"):
		get_tree().quit(1)
		return
	print("Camp terá ",b.week-w.week," semanas")
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(2.6).timeout
	UIManager.push("athlete_brands")
	await shot("08-marcas")
	UIManager.back()
	UIManager.push("athlete_office")
	var rng_before := w.rng.state
	var deal := Program.quote(w,"midia",false)
	var upfront := Program.quote(w,"midia",true)
	check(float(upfront.down) > float(deal.down) and float(upfront.down)+float(upfront.rest) < float(deal.down)+float(deal.rest),"Antecipar custa parte do total")
	var opening := w.user_team().balance
	check(Program.sign(w,deal) and not Program.sign(w,deal) and is_equal_approx(w.user_team().balance-opening,deal.down),"Entrada creditada uma única vez")
	check(Program.schedule(w,w.week,"aula") and Program.schedule(w,w.week+2,"midia") and Program.schedule(w,w.week+3,"midia") and not Program.schedule(w,w.week+6,"aula"),"Agenda de seis semanas")
	UIManager.current().call("_change","agenda")
	await shot("08-agenda")
	UIManager.current().call("_change","staff")
	await shot("08-academias")
	var schools := Program.schools(w)
	check(not schools.is_empty(),"Academias do mundo disponíveis")
	var active := false
	for school: Dictionary in schools:
		for key: String in Coach.SKILLS[school.role]:
			if not Coach.can_gain(f,key):
				continue
			var cost := Coach.price(school,false)
			var start := w.user_team().balance
			var reason := Program.enroll(w,school,key,false)
			active = reason.is_empty()
			check(active and is_equal_approx(start-w.user_team().balance,cost),"Ciclo contratado   /   " + reason)
			if active:
				var s := Coach.mentor(w.user_team(),f.id)
				check(Coach.switch_load(w,s).is_empty() and Coach.switch_load(w,s).is_empty() and is_equal_approx(start-w.user_team().balance,cost),"Ajuste reversível da carga")
			break
		if active:
			break
	var has_video := false
	if not active and not schools.is_empty():
		has_video = Program.hire_video(w,schools[0])
		check(has_video and not Program.hire_video(w,schools[0]),"Consultoria para atleta no limite técnico")
	check(active or has_video,"Treino contratado")
	check(w.rng.state == rng_before,"Agenda e contratos não alteram o sorteio")
	UIManager.current().refresh()
	await shot("08-aulas")
	var posts := Social.pitches(w,f)
	for pitch: Dictionary in posts:
		if pitch.k == "desafio":
			var target_f := w.fighter(int(pitch.target))
			var heat := Rivalry.heat(w,f,target_f)
			check(not Social.publish(w,f,pitch.k,target_f.id).is_empty() and Rivalry.heat(w,f,target_f)>heat and Social.pitches(w,f).is_empty(),"Provocação, rivalidade e prazo de publicação")
			break
	UIManager.back()
	f.training.focus = "wrestling"
	f.camp.focus = "folego"
	GameManager.save_now()
	UIManager.current().refresh()
	await shot("08-treino")
	UIManager.switch_area("hub")
	await shot("09-preparacao")
	var bid := b.id
	var date := w.week
	var rng := w.rng.state
	GameManager.close_career()
	check(GameManager.load_save(),"Continuação pelo arquivo de carreira")
	w = GameManager.world
	f = Mode.selected(w)
	b = w.bout(bid)
	check(w.role == "atleta" and f.id == fid and w.week == date and w.rng.state == rng,"Titular, semana e sorteio preservados")
	check(w.athlete.activity == "aula" and f.camp.focus == "folego" and f.training.focus == "wrestling","Agenda, treino e estratégia restaurados")
	check(w.athlete.sponsor.brand == deal.brand and Program.plan(w,date+3) == "midia","Contrato e compromissos preservados")
	if active:
		check(not Coach.mentor(w.user_team(),f.id).is_empty(),"Treinador particular preservado")
	if has_video:
		check(w.athlete.has("video"),"Contrato de vídeo restaurado")
	UIManager.restart_career()
	await UIManager.current().call("_advance")
	check(w.week == date + 1 and w.athlete.diary.size() == 1 and w.athlete.activity == "livre","Atividade resolvida uma única vez")
	# O fundo também paga mensalidade, aula e equipe na mesma semana: a receita é a linha do seminário, e não o saldo do fim.
	var paid := float(w.athlete.diary[-1].cash)
	check(paid > 0.0 and w.user_team().ledger.any(func(e: Dictionary) -> bool: return int(e.week) >= date and is_equal_approx(float(e.value), paid)),"Receita do seminário")
	if has_video:
		check(not w.athlete.has("video") or float(w.athlete.video.extra) > 0.0,"Vídeo melhora o preparo")
	if active:
		var loaded := Coach.mentor(w.user_team(),f.id)
		check(not loaded.is_empty() and int(loaded.lesson.n) > 0,"Aula realmente aplicada")
	if "--real" not in OS.get_cmdline_user_args():
		for i in 18:
			if w.week >= b.week or b.status != "marcada":
				break
			await GameManager.advance_week_async()
			print("Semana ",w.week)
		UIManager.current().refresh()
		if check(Career.pending_user_bouts(w).has(b),"Semana da luta aguarda o jogador"):
			UIManager.current().call("_fight")
			await shot("10-plano")
			check(UIManager.current().screen_name in ["promo", "fight_plan"],"O botão de lutar segue para a pesagem ou para o plano")
			var total := f.fights()
			var cash := w.user_team().balance
			Career.simulate(w,b)
			check(f.fights() == total+1 and f.bout_id < 0 and f.history.back().bout == bid,"Motor do jogo concluiu a luta e registrou o histórico")
			check(w.user_team().balance > cash,"Parte da bolsa no fundo de treino")
			GameManager.save_now()
			UIManager.goto("hub")
			await shot("11-resultado")
			for i in 5:
				if w.week >= date+5:
					break
				await GameManager.advance_week_async()
			check(not w.athlete.has("sponsor") and w.athlete.log.any(func(item: Dictionary)->bool: return String(item.text).begins_with("Contrato cumprido.")),"Meta cumprida e bônus depositado")
			if active:
				var m := Coach.mentor(w.user_team(),f.id)
				check(m.is_empty() or int(m.lesson.n) > 0,"Aulas avançam com o treino real")
			GameManager.save_now()
			UIManager.push("athlete_office",{"tab":"staff"})
			await shot("11-ciclo")
			UIManager.back()
	UIManager.switch_area("athlete_history")
	await shot("12-trajetoria")
	for key: String in ["lutas","evolucao","caca","ganhos"]:
		UIManager.current().call("_open",key)
		await shot("13-"+key)
	_posters(GameManager.world)
	GameManager.flush()
	GameManager.close_career()
	check(GameManager.load_save() and Mode.selected(GameManager.world).fights() == f.fights(),"Cartel preservado ao reabrir")
	print("Modo atleta   ·   ",failures," falhas")
	get_tree().quit(1 if failures else 0)

## Percorre o fluxo normal de geração em thread, incluindo um atleta que
## entra na carreira com uma luta assinada pela simulação.
## A virada da semana roda em outra thread: a limpeza das fotos tem de mexer só no espaço da carreira aberta.
func _posters(w: GameWorld) -> void:
	var promo := load("res://scripts/systems/athlete_promo.gd") as GDScript
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(promo.FOLDER))
	var other := 1 if GameManager.slot != 1 else 2
	var kept := "%s/%d_abc_vizinha.webp" % [promo.FOLDER, other]
	var old := "%s/%d_abc_antiga.webp" % [promo.FOLDER, GameManager.slot]
	for path: String in [kept, old]:
		FileAccess.open(path, FileAccess.WRITE).store_string("foto")
	promo.state(w).erase("tidy")
	var id := WorkerThreadPool.add_task(func() -> void: promo.tidy(w))
	WorkerThreadPool.wait_for_task_completion(id)
	check(FileAccess.file_exists(kept) and not FileAccess.file_exists(old), "Foto de outra carreira fica, a da carreira antiga deste espaço sai")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(kept))


func _entry() -> void:
	await UIManager.current().call("_start")
	if not check(UIManager.current().screen_name == "athlete_select","Geração pela tela de nova carreira"):
		get_tree().quit(1)
		return
	var selector := UIManager.current()
	var w: GameWorld = selector.params.draft
	var f: Fighter
	for row: Dictionary in selector.get("_rows"):
		if row.f.bout_id >= 0:
			f = row.f
			break
	if not check(f != null,"Atleta com compromisso prévio"):
		get_tree().quit(1)
		return
	var bout := f.bout_id
	selector.call("_pick",f)
	await shot("02-perfil")
	await selector.call("_begin",f)
	check(GameManager.slot == 2 and GameManager.has_save(),"Espaço escolhido gravado")
	check(f.bout_id == bout and Mode.offers(w,f).is_empty() and f.camp.bout == bout,"Luta anterior preservada")
	await shot("03-luta")
	UIManager.switch_area("athlete_train")
	await shot("04-agenda")
	GameManager.close_career()
	print("Modo atleta   ·   ", failures," falhas")
	get_tree().quit(1 if failures else 0)
