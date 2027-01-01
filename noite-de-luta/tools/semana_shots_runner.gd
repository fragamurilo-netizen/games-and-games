extends Node

## A semana da luta na tela (SemanaKit): o cartaz da noite no Início, a folha da luta e, com --presidente, a folha do card.
## Com --ficha, o perfil de um atleta que parou por uma temporada (Ritmo).
## Roda pelo design_shots.gd com --runner=semana_shots_runner.

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Sem placa de vídeo, desenhar enquanto as semanas andam custa mais que a simulação. Precisa de --fixed-fps.
func _draw(on: bool) -> void:
	RenderingServer.render_loop_enabled = on


func _shot(name: String) -> void:
	_draw(true)
	await _frames(6)
	var waited := 0
	while Portraits.pending() > 0 and waited < 900:
		await get_tree().process_frame
		waited += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	_draw(false)
	print("[tela] ", name)


func _run() -> void:
	var boss := "--presidente" in OS.get_cmdline_user_args()
	_draw(false)
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w: GameWorld
	if boss:
		w = Org.new_career("Liga Nova", "LN", "BRA", Color("#B3262E"), Color("#F1F0EC"), 20000000.0, 2027)
	else:
		w = Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	if not boss:
		var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(w.year(), w.month()) == "profissional")
		pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
		for f: Fighter in [pros[2], pros[5], pros[9]]:
			f.team_id = w.user_team_id
			f.contract = {"cut": 0.2, "fights": 5}
	GameManager.start_career(w)
	w.tut = {"on": false, "skipped": true, "tips_on": false}
	w.pops.clear()
	if "--ficha" in OS.get_cmdline_user_args():
		var stopped: Array = Promotions.roster(w, "M70").filter(func(f: Fighter) -> bool: return Ritmo.pausa(w, f) != "")
		UIManager.goto("fighter", {"id": (stopped[0] if not stopped.is_empty() else Promotions.roster(w, "M70")[0]).id, "tab": "carreira"})
		await _frames(12)
		await _shot("ritmo_ficha")
		GameManager.delete_save()
		get_tree().quit()
		return
	var b: Bout = null
	for i in 30:
		if not boss:
			if not w.offers.is_empty() and i > 1:
				Matchmaker.accept_offer(w, w.offers[0])
			var list := Career.pending_user_bouts(w)
			if not list.is_empty() and (list[0] as Bout).promo.size() > 0:
				b = list[0]
				break
		elif i >= 5:
			for ev: FightEvent in Calendar.events_in_week(w, w.week + 1):
				if ev.tier == 2 and not ev.bouts.is_empty():
					b = w.bout(ev.bouts[0])
			if b != null and b.promo.size() > 0:
				break
		Career.advance_week(w, boss)
	w.pops.clear()
	if b == null:
		print("sem luta para mostrar")
		get_tree().quit(1)
		return
	UIManager.goto("org_hub" if boss else "hub")
	UIManager.current().refresh()
	await _frames(10)
	if not boss:
		(UIManager.current() as BaseScreen).scroll().scroll_vertical = 1250
		await _shot("semana_inicio")
	SemanaKit.abre(w, b)
	await _shot("semana_folha" + ("_presidente" if boss else ""))
	GameManager.delete_save()
	get_tree().quit()

