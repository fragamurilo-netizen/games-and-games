extends Node
## Capturas da 1.22: saúde, reputação, golpe da casa, contrato com o UFC, peso e dieta, notas das
## lutas, diário dos atributos, ex-atletas, comissão técnica, programa antidoping, cinturões
## continentais, ranking com o elenco, identidade de cada torneio e a luta no ringue.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=v122_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	var _pw := 0
	while Portraits.pending() > 0 and _pw < 1200:
		await get_tree().process_frame
		_pw += 1
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _scroll_to(text: String, offset: int = 40) -> bool:
	await _frames(3)
	var s := UIManager.current()
	for l: Node in s.find_children("*", "Label", true, false):
		var lt := (l as Label).text
		if (lt == text or lt.to_lower() == text.to_lower()) and (l as Label).is_visible_in_tree():
			s.scroll().scroll_vertical = int((l as Label).global_position.y - s.scroll().global_position.y + s.scroll().scroll_vertical) - offset
			return true
	print("não achei: ", text)
	return false


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	w.user_team().balance += 1500000.0
	for f: Fighter in [pros[3], pros[8], pros[15], pros[30]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 8}
		f.known = 0.45
		Alumni.joined(w, f)
		CareerStats.snapshot(w, f)
	StaffMarket.ensure_late(w)
	for role: String in StaffMarket.ORDER:
		if w.user_team().staff_of(role).is_empty():
			for cand: Dictionary in w.staff_market.duplicate():
				if String(cand["role"]) == role and w.user_team().staff_of(role).is_empty():
					StaffMarket.hire(w, cand)
	GameManager.start_career(w)
	# Um ano e pouco de carreira: lutas, notas, diário dos atributos, rivalidades e decisões.
	for i in 60:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
		if i % 8 == 0:
			await get_tree().process_frame
	# Um ex-atleta para a lista da academia.
	var mine := w.user_fighters()
	if mine.size() >= 3:
		Signing.release(w, mine.back(), true)
	var star: Fighter = w.user_fighters()[0]
	for f: Fighter in w.user_fighters():
		if f.history.size() > star.history.size():
			star = f
	print("estrela: ", star.display_name(), " ", star.record_text(), " promo ", star.promo, " clima ", int(w.user_team().climate))
	UIManager.goto("hub")
	await _shot("v01_inicio")
	UIManager.push("fighter", {"id": star.id})
	await _shot("v02_ficha")
	if await _scroll_to("Saúde"):
		await _shot("v03_saude")
	if await _scroll_to("Reputação"):
		await _shot("v04_reputacao")
	if await _scroll_to("Golpe da casa", 260):
		await _shot("v05_golpe_da_casa")
	UIManager.replace("fighter", {"id": star.id, "tab": "carreira"})
	if await _scroll_to("Notas das lutas"):
		await _shot("v06_notas")
	if await _scroll_to("Diário dos atributos"):
		await _shot("v07_diario")
	if await _scroll_to("Passagens por equipes") or await _scroll_to("Rivalidades encerradas"):
		await _shot("v08_passagens")
	UIManager.replace("fighter", {"id": star.id, "tab": "treino"})
	if await _scroll_to("Peso e dieta"):
		await _shot("v09_peso_dieta")
	UIManager.switch_area("gym")
	if await _scroll_to("Comissão técnica"):
		await _shot("v10_comissao")
	if await _scroll_to("Programa antidoping"):
		await _shot("v11_antidoping")
	UIManager.switch_area("team")
	if await _scroll_to("Ex-atletas"):
		await _shot("v12_ex_atletas")
	UIManager.switch_area("titles")
	if await _scroll_to("Cinturões continentais", 200):
		await _shot("v13_cinturoes_continentais")
	UIManager.push("rankings", {"div": star.division})
	await _shot("v14_ranking_elenco")
	if await _scroll_to("Fora do UFC", 120):
		await _shot("v15_ranking_fora")
	# Uma noite de cada organização: UFC, Contender Series, circuito continental e regional.
	var seen := {}
	var order := ["ufc", "dwcs", "OFC", "AFC", "UEFA", "CONMEBOL", "reg"]
	var ring_bout: Bout = null
	var cage_bout: Bout = null
	for ev: FightEvent in w.events.values():
		if ev.week < w.week or ev.bouts.is_empty():
			continue
		var k := Promotions.org_key(w, ev)
		if not seen.has(k):
			seen[k] = ev
		var r := Promotions.rules(w, ev)
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "marcada":
				continue
			if not bool(r.get("cage", true)) and ring_bout == null:
				ring_bout = b
			if k == "ufc" and cage_bout == null:
				cage_bout = b
	var n := 16
	for k: String in order:
		if seen.has(k):
			UIManager.push("event", {"id": (seen[k] as FightEvent).id})
			await _shot("v%02d_evento_%s" % [n, k.to_lower()])
			n += 1
	if ring_bout != null:
		print("ringue: ", w.event(ring_bout.event_id).name)
		UIManager.push("fight", {"bout": ring_bout.id, "spectator": true})
		# Passa a apresentação do locutor: a captura pega a troca de golpes.
		await _frames(480)
		await _shot("v%02d_luta_ringue" % n)
		n += 1
	if cage_bout != null:
		UIManager.push("fight", {"bout": cage_bout.id, "spectator": true})
		await _frames(150)
		await _shot("v%02d_luta_ufc" % n)
		n += 1
	UIManager.goto("hub")
	UIManager.push("settings")
	if await _scroll_to("Organização de topo"):
		await _shot("v%02d_opcoes_ufc" % n)
		n += 1
	UIManager.goto("hub")
	UIManager.push("legacy")
	await _shot("v%02d_premios" % n)
	n += 1
	if not w.decisions.is_empty():
		var d: Dictionary = w.decisions[0]
		DecisionSheet.open(w, int(d["id"]), func(): pass)
		await _shot("v%02d_decisao" % n)
	get_tree().quit()
