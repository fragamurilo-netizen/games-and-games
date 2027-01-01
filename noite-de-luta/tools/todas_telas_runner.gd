extends Node
## Uma captura (a primeira dobra) de cada tela do jogo: sem carreira, empresário, presidente e atleta.
## Rode sempre com XDG_DATA_HOME e XDG_CONFIG_HOME descartáveis: as telas gravam ajustes em
## user://settings.cfg, e uma sonda de luta que venha depois na mesma pasta lê esses ajustes.
## Serve de inventário para rever a interface inteira e de "antes e depois" de uma leva de
## mudanças. Grava também `lista.txt` com as telas que abriram e as que não abriram.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 \
##   --script res://tools/design_shots.gd -- --runner=todas_telas_runner --out=PASTA [--so=menu|empresario|presidente|atleta] [--telas=emp_offer,emp_season]

const AthleteCareer := preload("res://scripts/systems/athlete_career.gd")

var out_dir := "user://shots"
var prefix := ""
var _log: Array = []
var _n := 0
var _only := ""
var _pick := PackedStringArray()
var _text: Array = []
var _touch: Array = []
var _touch_seen := {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			_only = a.substr(5)
		if a.begins_with("--telas="):
			_pick = a.substr(8).split(",", false)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(8)
	var guard := 0
	while Portraits.pending() > 0 and guard < 900:
		await get_tree().process_frame
		guard += 1
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	_n += 1
	get_viewport().get_texture().get_image().save_png("%s/%s%03d_%s.png" % [out_dir, prefix, _n, name])
	print("[tela] ", name)
	_text.append("%s\t%s" % [name, _text_load()])
	_touch_load(name)


## Alvos de toque menores que 44 px (o mínimo confortável para o dedo) na tela inteira, com a
## barra do topo e a navegação. Cada linha: tela, tipo do botão, texto, largura x altura.
func _touch_load(name: String) -> void:
	var seen := 0
	for b: BaseButton in get_tree().root.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree() or b.disabled or b.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if b.has_meta(&"row_overlay"):
			continue
		var r := b.get_global_rect()
		if r.size.x < 1.0 or r.size.y < 1.0:
			continue
		seen += 1
		if r.size.y < 44.0 or r.size.x < 44.0:
			var label := (b as Button).text if b is Button else ""
			if label == "":
				label = b.accessibility_name if b.accessibility_name != "" else (b.tooltip_text if b.tooltip_text != "" else String(b.name))
			_touch.append("%s\t%s\t%s\t%dx%d" % [name, String(b.theme_type_variation) if String(b.theme_type_variation) != "" else b.get_class(), label.substr(0, 28), int(r.size.x), int(r.size.y)])
	_touch_seen[name] = seen


## Quanto texto corrido a tela mostra: parágrafos de ajuda com mais de duas linhas e as letras
## deles, na tela inteira (não só na primeira dobra). Serve para achar as telas mais carregadas.
func _text_load() -> String:
	var cur := UIManager.current()
	if cur == null:
		return "0\t0\t0"
	var long := 0
	var chars := 0
	var labels := 0
	for l: Label in cur.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			continue
		labels += 1
		if l.get_line_count() > 2 and (l.max_lines_visible < 0 or l.max_lines_visible > 2):
			long += 1
			chars += l.text.length()
	return "%d\t%d\t%d" % [long, chars, labels]


## Abre a tela por cima do Início (ou do menu) e fotografa. Tela que não abre entra na lista.
func _open(group: String, name: String, params: Dictionary = {}, label: String = "") -> void:
	var tag := "%s_%s" % [group, label if label != "" else name]
	if not _pick.is_empty() and tag not in _pick:
		return
	if not UIManager.SCREENS.has(name):
		_log.append("%s\tnão existe" % tag)
		return
	UIManager.close_all_modals()
	UIManager.goto("hub" if GameManager.has_career() else "menu")
	await _frames(4)
	var before := UIManager.current()
	UIManager.push(name, params)
	await _frames(2)
	var cur := UIManager.current()
	if cur == before or cur == null:
		_log.append("%s\tnão abriu" % tag)
		return
	await _shot(tag)
	_log.append("%s\tok" % tag)


func _area(group: String, name: String) -> void:
	if not _pick.is_empty() and ("%s_area_%s" % [group, name]) not in _pick:
		return
	UIManager.close_all_modals()
	if name == "hub":
		UIManager.goto("hub")
	else:
		UIManager.switch_area(name)
	await _shot("%s_area_%s" % [group, name])
	_log.append("%s_area_%s\tok" % [group, name])


func _run() -> void:
	GameManager.delete_save()
	AppSettings.intro = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(10)
	await UIManager.screens_ready()
	if _only == "" or _only == "menu":
		await _menu()
	if _only == "" or _only == "empresario":
		await _manager()
	if _only == "" or _only == "presidente":
		await _president()
	if _only == "" or _only == "atleta":
		await _athlete()
	var f := FileAccess.open(out_dir + "/" + prefix + "lista.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_log) + "\n")
		f.close()
	var t := FileAccess.open(out_dir + "/" + prefix + "texto.txt", FileAccess.WRITE)
	if t != null:
		t.store_string("tela\tparagrafos_longos\tletras\trotulos_com_quebra\n" + "\n".join(_text) + "\n")
		t.close()
	var tt := FileAccess.open(out_dir + "/" + prefix + "toque.txt", FileAccess.WRITE)
	if tt != null:
		tt.store_string("tela\ttipo\ttexto\ttamanho\n" + "\n".join(_touch) + "\n")
		tt.close()
	print("telas: %d, sem abrir: %d" % [_log.size(), _log.filter(func(l: String) -> bool: return not l.ends_with("ok")).size()])
	get_tree().quit()


func _menu() -> void:
	UIManager.goto("menu")
	await _shot("menu_menu")
	_log.append("menu_menu\tok")
	await _open("menu", "menu", {"tv": true}, "cagepulse_tv")
	for s: String in ["quick_fight", "fight_night", "cup", "arcade", "card_builder", "free_fight", "boxing", "new_career",
			"settings", "mods", "credits", "licenses", "world_editor", "real_catalog", "laboratorio", "full_career", "perfis_mma", "tecnicas"]:
		await _open("menu", s)


func _manager() -> void:
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var ams: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.is_pro())
	for f: Fighter in [pros[2], pros[5], ams[0]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 5}
	StaffMarket.hire(w, w.staff_market[0])
	GameManager.start_career(w)
	var guard := 0
	var offer_id := -1
	while Career.pending_user_bouts(w).is_empty() and guard < 30:
		guard += 1
		if not w.offers.is_empty() and guard > 2:
			if offer_id < 0:
				offer_id = int(w.offers[0]["id"])
				await _open("emp", "offer", {"id": offer_id})
			Matchmaker.accept_offer(w, w.offers[0])
		Career.advance_week(w)
	for a: String in ["hub", "team", "rankings", "market", "gym"]:
		await _area("emp", a)
	var me: Fighter = w.user_fighters()[0]
	for tab: String in ["ficha", "biografia", "linha", "carreira", "tecnicas", "treino", "contrato"]:
		await _open("emp", "fighter", {"id": me.id, "tab": tab}, "fighter_" + tab)
	var champ: Fighter = null
	for div: String in w.champions:
		champ = w.fighter(int(w.champions[div]))
		if champ != null:
			break
	if champ != null:
		await _open("emp", "fighter", {"id": champ.id}, "fighter_campeao")
		await _open("emp", "fighter_stats", {"id": champ.id})
		await _open("emp", "look", {"id": me.id})
		await _open("emp", "rivalidade", {"a": me.id, "b": champ.id})
	var pending := Career.pending_user_bouts(w)
	if not pending.is_empty():
		await _open("emp", "fight_plan", {"bout": (pending[0] as Bout).id})
	var next: FightEvent = null
	for e: FightEvent in w.events.values():
		if not e.done and (next == null or e.week < next.week):
			next = e
	if next != null:
		await _open("emp", "event", {"id": next.id})
	for s: String in ["inbox", "secoes", "season", "titles", "results", "legacy", "combate", "competicao", "circuito", "history",
			"records", "academias", "talentos", "ufc_roster", "elencos", "business", "assistant", "gym_logo", "scout", "highlights",
			"tv_specials", "hub_world", "projects", "settings", "career_editor", "gala", "menu"]:
		await _open("emp", s)
	# Telas que só abrem com um alvo: o desafio a um ranqueado da categoria e os caminhos de luta.
	var rival: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.division == me.division and f.team_id != w.user_team_id and not f.retired and f.stage(y, m) == "profissional":
			if rival == null or f.level() > rival.level():
				rival = f
	if rival != null:
		await _open("emp", "challenge", {"target": rival.id})
	for o: Dictionary in w.offers:
		if int(o.get("set", -1)) >= 0:
			await _open("emp", "offer_set", {"set": int(o["set"])})
			break
	GameManager.close_career()
	GameManager.delete_save()


func _athlete() -> void:
	var w := WorldGenerator.generate(2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	if pros.is_empty() or not AthleteCareer.begin(w, pros[3]):
		_log.append("atl\tnão criou a carreira")
		return
	GameManager.start_career(w)
	for i in 3:
		Career.advance_week(w)
	for a: String in ["hub", "athlete_train", "rankings", "athlete_offers", "athlete_history"]:
		await _area("atl", a)
	for s: String in ["athlete_office", "inbox", "secoes", "season", "settings"]:
		await _open("atl", s)
	GameManager.close_career()
	GameManager.delete_save()


func _president() -> void:
	var w := Org.new_career("Liga Global de Combate", "LGC", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	GameManager.start_career(w)
	for i in 3:
		Career.advance_week(w)
	for a: String in ["hub", "events", "rankings", "titles", "org"]:
		await _area("pres", a)
	var up := Org.upcoming_events(w)
	if not up.is_empty():
		await _open("pres", "org_event", {"id": (up[0] as FightEvent).id})
		await _open("pres", "book", {"event": (up[0] as FightEvent).id})
		await _open("pres", "night", {"id": (up[0] as FightEvent).id})
		await _open("pres", "venue", {"id": (up[0] as FightEvent).id})
	for s: String in ["tv", "inbox", "secoes", "season", "combate", "elencos", "ufc_roster", "settings"]:
		await _open("pres", s)
	GameManager.close_career()
	GameManager.delete_save()
