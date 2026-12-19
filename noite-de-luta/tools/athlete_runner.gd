extends Node
## Somente em perfil de teste vazio.
## godot --script res://tools/design_shots.gd -- --runner=athlete_runner --out=DIR [--pc] [--real]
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
		if candidate.division == "M70" and Matchmaker.bookable(initial,candidate) and rank >= 22 and rank < 70 and not Leagues.signed(candidate):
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
	UIManager.current().call("_book",o)
	check(not Mode.book(w,o).is_empty(),"Proposta não pode ser aceita duas vezes")
	var b := w.bout(f.bout_id)
	if not check(b != null and int(f.camp.bout) == b.id,"Camp ligado à luta aceita"):
		get_tree().quit(1)
		return
	print("Camp terá ",b.week-w.week," semanas")
	w.athlete.activity = "aula"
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
	var training_money := w.user_team().balance
	GameManager.close_career()
	check(GameManager.load_save(),"Continuação pelo arquivo de carreira")
	w = GameManager.world
	f = Mode.selected(w)
	b = w.bout(bid)
	check(w.role == "atleta" and f.id == fid and w.week == date and w.rng.state == rng,"Titular, semana e sorteio preservados")
	check(w.athlete.activity == "aula" and f.camp.focus == "folego" and f.training.focus == "wrestling","Agenda, treino e estratégia restaurados")
	UIManager.restart_career()
	await UIManager.current().call("_next_week")
	check(w.week == date + 1 and w.athlete.diary.size() == 1 and w.athlete.activity == "livre","Atividade resolvida uma única vez")
	check(w.user_team().balance > training_money,"Receita do seminário")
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
			check(UIManager.current().screen_name=="fight_plan","Plano de luta")
			var total := f.fights()
			var cash := w.user_team().balance
			Career.simulate(w,b)
			check(f.fights() == total+1 and f.bout_id < 0 and f.history.back().bout == bid,"Motor do jogo concluiu a luta e registrou o histórico")
			check(w.user_team().balance > cash,"Parte da bolsa no fundo de treino")
			GameManager.save_now()
			UIManager.goto("hub")
			await shot("11-resultado")
	UIManager.switch_area("athlete_history")
	await shot("12-trajetoria")
	for key: String in ["skills","diary","money"]:
		UIManager.current().call("_history_change",key)
		await shot("13-"+key)
	GameManager.flush()
	GameManager.close_career()
	check(GameManager.load_save() and Mode.selected(GameManager.world).fights() == f.fights(),"Cartel preservado ao reabrir")
	print("Modo atleta   ·   ",failures," falhas")
	get_tree().quit(1 if failures else 0)

## Percorre o fluxo normal de geração em thread, incluindo um atleta que
## entra na carreira com uma luta assinada pela simulação.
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
