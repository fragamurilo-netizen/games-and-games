extends Node
## A tela da luta da 4.23 nos três papéis: apresentação, tela limpa, efeito do grito, ajustes num
## botão só, momento decisivo (ou a mesa do presidente) e o resultado com o que cada escolha rendeu.
## xvfb-run … --script res://tools/design_shots.gd -- --runner=momentos_runner --out=DIR --papel=empresario|presidente|atleta [--vista=octagon3d]

const Moments := preload("res://scripts/systems/fight_moments.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Creation := preload("res://scripts/ui/screens/new_career_screen.gd")

var out_dir := "user://shots"
var prefix := ""
var _bad := 0
var _role := "empresario"


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Segundos de jogo passando depressa: cada quadro da luta custa caro no processador, então a espera
## anda em passos largos.
func _wait(secs: float) -> void:
	Engine.time_scale = 4.0
	await _frames(ceili(secs * 15.0))
	Engine.time_scale = 1.0


## Só desenha perto da captura (`--fixed-fps 60` mantém o passo). Quem puser partícula de GPU na luta
## precisa tirar isto.
func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		await _frames(4)
		return
	RenderingServer.render_loop_enabled = true
	await _frames(5)
	var g := 0
	while Portraits.pending() > 0 and g < 600:
		await get_tree().process_frame
		g += 1
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	RenderingServer.render_loop_enabled = false
	print("[tela] ", name)


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "ERRO ", what, "  (%.0f s)" % (Time.get_ticks_msec() / 1000.0))
	if not ok:
		_bad += 1
		push_error(what)


func _arg(key: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return fallback


func _button(root: Node, text: String) -> Button:
	for n: Node in root.find_children("*", "Button", true, false):
		if not n.is_queued_for_deletion() and (n as Button).text.containsn(text) and (n as Button).is_visible_in_tree():
			return n
	return null


func _ready() -> void:
	_role = _arg("papel", "empresario")
	AppSettings.fight_view = _arg("vista", "2d")
	AppSettings.fight_theater = "--cheia" in OS.get_cmdline_user_args()
	AppSettings.fight_panels = not AppSettings.fight_theater
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var seed_v := int(_arg("seed", "2027"))
	var b: Bout = null
	match _role:
		"presidente": b = _president(seed_v)
		"atleta": b = _athlete(seed_v)
		_: b = _manager(seed_v)
	_check(b != null, "há uma luta para assistir (%s)" % _role)
	if b == null:
		get_tree().quit(1)
		return
	UIManager.goto("hub")
	UIManager.push("fight", {"bout": b.id, "spectator": _role == "presidente"})
	var fs := UIManager.current() as FightScreen
	RenderingServer.render_loop_enabled = DisplayServer.get_name() == "headless"
	await _wait(3.0)
	await _shot("01_apresentacao")
	var portrait := not UILayout.is_landscape()
	if fs._stage != null and fs._stage.holding():
		if not fs._cinema:
			_check(_button(fs.footer(), I18n.t("Pular apresentação")) != null, "na apresentação o rodapé só pula")
		fs._advance_broadcast()
	await _frames(6)
	fs._clock = 24.0
	await _wait(4.0)
	if portrait and not fs._cinema:
		_check(not fs._tabs_holder.visible, "sem abas em pé durante o round")
		var seen := fs.find_children("*", "Button", true, false).filter(func(n: Node) -> bool: return (n as Button).is_visible_in_tree() and not n.is_queued_for_deletion())
		print("botões visíveis: ", seen.size(), " ", seen.map(func(n: Node) -> String: return (n as Button).text if (n as Button).text != "" else (n as Button).tooltip_text))
		_check(seen.size() <= 7, "a tela do round tem no máximo 7 botões contando voltar (%d)" % seen.size())
	await _shot("02_luta_limpa")
	if fs._side >= 0:
		fs._shout(FightScreen.SHOUTS.pe[0])
		await _frames(6)
		print("faixa: ", fs._echo.text())
		_check(fs._echo.busy(), "o grito responde na faixa")
		await _shot("03_grito")
		var order := not fs._order.is_empty()
		var g0 := 0
		while order and not fs._order.is_empty() and g0 < 200:
			g0 += 1
			fs._clock += 1.0
			if fs._stage != null:
				fs._stage.skip()
			await get_tree().process_frame
		if order:
			print("faixa: ", fs._echo.text())
			await _shot("04_efeito_do_grito")
	if not fs._cinema and fs._e.round_live:
		fs._options_menu()
		await _frames(12)
		_check(UIManager.has_modal(), "o botão abre a folha de ajustes")
		await _shot("05_ajustes")
		UIManager.close_modal()
		await _frames(12)
		_check(not fs._desk_paused, "fechar a folha solta a luta")
	var seen_moments := 0
	var guard := 0
	while is_instance_valid(fs) and fs._state != "done" and guard < 12000:
		guard += 1
		await get_tree().process_frame
		if is_instance_valid(fs._moment_card):
			seen_moments += 1
			await _frames(12)
			var m: Dictionary = fs._moment
			print("momento: %s | %s" % [m.title, (m.picks as Array).map(func(p: Dictionary) -> String: return "%s: %s" % [p.text, p.note])])
			await _shot("06_momento_%d_%s" % [seen_moments, m.key])
			var pick := 0 if seen_moments != 2 else mini(1, (m.picks as Array).size() - 1)
			fs._moment_card.pick_index(pick)
			await _frames(3)
			_check(not is_instance_valid(fs._moment_card) or fs._moment_card.is_queued_for_deletion(), "a folha fecha com a escolha")
			await _wait(2.6)
			await _shot("07_depois_%d_%s" % [seen_moments, m.key])
			continue
		if fs._state == "round":
			if fs._moment.is_empty():
				fs._clock += 2.5
			if fs._stage != null:
				fs._stage.skip()
		elif fs._state == "recap":
			fs._leave_recap()
		elif fs._state == "corner":
			if seen_moments == 0 and guard < 3000:
				await _frames(20)
				await _shot("08_intervalo")
			fs._start_round()
	_check(fs._state == "done", "a luta chegou ao fim")
	_check(seen_moments <= Moments.PER_FIGHT, "no máximo três momentos (%d)" % seen_moments)
	print("escolhas: ", fs._decided)
	print("mesa: ", b.result.get("table", []))
	fs._end_reveal()
	await _wait(2.0)
	await _shot("09_resultado")
	fs.scroll().scroll_vertical = 700
	await _shot("10_resultado_abaixo")
	print("%s: %d momentos, %d falhas" % [_role, seen_moments, _bad])
	GameManager.delete_save()
	get_tree().quit(1 if _bad > 0 else 0)


func _manager(seed_v: int) -> Bout:
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, seed_v)
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(w.year(), w.month()) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in [pros[2], pros[5], pros[9]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 5}
	return _until_fight(w)


func _athlete(seed_v: int) -> Bout:
	var w: GameWorld = Creation._make_world({"role": "atleta", "real": false, "seed": seed_v})
	for f: Fighter in w.fighters.values():
		if Mode.eligible(f) and Matchmaker.bookable(w, f) and w.rank_of(f) >= 12 and w.rank_of(f) < 60 and not Leagues.signed(f):
			if Mode.begin(w, f):
				return _until_fight(w)
	return null


func _until_fight(w: GameWorld) -> Bout:
	GameManager.start_career(w)
	Tutorial.skip(w)
	w.tut = {"on": false, "skipped": true, "tips_on": false}
	var guard := 0
	while Career.pending_user_bouts(w).is_empty() and guard < 40:
		guard += 1
		if not w.offers.is_empty() and guard > 2:
			Matchmaker.accept_offer(w, w.offers[0])
		Career.advance_week(w)
	w.pops.clear()
	return null if Career.pending_user_bouts(w).is_empty() else Career.pending_user_bouts(w)[0]


func _president(seed_v: int) -> Bout:
	var w := Org.new_career("Liga Global de Combate", "LGC", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], seed_v)
	GameManager.start_career(w)
	Tutorial.skip(w)
	w.tut = {"on": false, "skipped": true, "tips_on": false}
	var guard := 0
	while guard < 30:
		guard += 1
		var ev := Org.night_this_week(w)
		if ev != null and not Org.pending_bouts(w).is_empty():
			w.pops.clear()
			var bouts := Org.pending_bouts(w)
			for b: Bout in bouts:
				if b.title:
					return b
			return bouts.back()
		Career.advance_week(w)
	return null
