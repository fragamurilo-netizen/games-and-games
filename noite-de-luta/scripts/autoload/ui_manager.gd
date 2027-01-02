extends Node
## Navegação entre telas (pilha), diálogos, folhas inferiores, toasts e botão "voltar" do Android.
## Veio do Mais Uma Rodada; as telas aqui são scripts que montam o próprio esqueleto (BaseScreen).

const SCREENS := {
	"athlete_office": "res://scripts/ui/screens/athlete_office_screen.gd",
	"athlete_camp": "res://scripts/ui/screens/athlete_camp_screen.gd",
	"athlete_phone": "res://scripts/ui/screens/athlete_phone_screen.gd",
	"athlete_brands": "res://scripts/ui/screens/athlete_brands_screen.gd",
	"athlete_moves": "res://scripts/ui/screens/athlete_moves_screen.gd",
	"athlete_spar": "res://scripts/ui/screens/athlete_spar_screen.gd",
	"athlete_turn": "res://scripts/ui/screens/athlete_turn_screen.gd",
	"farewell": "res://scripts/ui/screens/farewell_screen.gd",
	"athlete_path": "res://scripts/ui/screens/athlete_path_screen.gd",
	"athlete_select": "res://scripts/ui/screens/athlete_select_screen.gd",
	"athlete_home": "res://scripts/ui/screens/athlete_home_screen.gd",
	"place": "res://scripts/ui/screens/place_screen.gd",
	"promo": "res://scripts/ui/screens/promo_screen.gd",
	"film": "res://scripts/ui/screens/film_screen.gd",
	"athlete_create": "res://scripts/ui/screens/athlete_create_screen.gd",
	"amateur": "res://scripts/ui/screens/amateur_screen.gd",
	"amateur_hall": "res://scripts/ui/screens/hall_screen.gd",
	"turn_pro": "res://scripts/ui/screens/turn_pro_screen.gd",
	"contender_night": "res://scripts/ui/screens/contender_night_screen.gd",
	"amateur_table": "res://scripts/ui/screens/amateur_table_screen.gd",
	"menu": "res://scripts/ui/screens/menu_screen.gd",
	"fight_night": "res://scripts/ui/screens/fight_night_screen.gd",
	"assistir": "res://scripts/ui/screens/watch_screen.gd",
	"quick_fight": "res://scripts/ui/screens/select_screen.gd",
	"fighter_pick": "res://scripts/ui/screens/select_screen.gd",
	"cup": "res://scripts/ui/screens/cup_screen.gd",
	"campaign": "res://scripts/ui/screens/campaign_screen.gd",
	"arcade": "res://scripts/ui/screens/arcade_screen.gd",
	"historic": "res://scripts/ui/modes/historic_screen.gd",
	"reign": "res://scripts/ui/modes/reign_screen.gd",
	"card_builder": "res://scripts/ui/screens/card_builder_screen.gd",
	"free_fight": "res://scripts/ui/screens/quick_fight_screen.gd",
	"boxing": "res://scripts/ui/screens/boxing_screen.gd",
	"boxing_fight": "res://scripts/ui/screens/boxing_fight_screen.gd",
	"box_start": "res://scripts/ui/boxing/life/start_screen.gd",
	"box_life": "res://scripts/ui/boxing/life/boxer_screen.gd",
	"box_office": "res://scripts/ui/boxing/life/office_screen.gd",
	"new_career": "res://scripts/ui/screens/new_career_screen.gd",
	"hub": "res://scripts/ui/screens/hub_screen.gd",
	"projects": "res://scripts/ui/screens/projects_screen.gd",
	"hub_world": "res://scripts/ui/screens/hub_world_screen.gd",
	"team": "res://scripts/ui/screens/team_screen.gd",
	"academias": "res://scripts/ui/screens/academies_screen.gd",
	"talentos": "res://scripts/ui/screens/talent_screen.gd",
	"perfis_mma": "res://scripts/ui/screens/athlete_files_screen.gd",
	"ufc_roster": "res://scripts/ui/screens/ufc_roster_screen.gd",
	"rankings": "res://scripts/ui/screens/rankings_screen.gd",
	"market": "res://scripts/ui/screens/market_screen.gd",
	"gym": "res://scripts/ui/screens/gym_screen.gd",
	"fighter": "res://scripts/ui/screens/fighter_screen.gd",
	"fighter_stats": "res://scripts/ui/screens/fighter_stats_screen.gd",
	"elencos": "res://scripts/ui/screens/org_rosters_screen.gd",
	"real_catalog": "res://scripts/ui/screens/real_catalog_screen.gd",
	"world_editor": "res://scripts/ui/screens/world_editor_screen.gd",
	"records": "res://scripts/ui/screens/records_screen.gd",
	"look": "res://scripts/ui/screens/creator_screen.gd",
	"wardrobe": "res://scripts/ui/screens/look_screen.gd",
	"photo_ref": "res://scripts/ui/screens/photo_reference_screen.gd",
	"ink_reference": "res://scripts/ui/screens/ink_reference_screen.gd",
	"photo_gallery": "res://scripts/ui/screens/photo_gallery_screen.gd",
	"scout": "res://scripts/ui/screens/scout_screen.gd",
	"offer": "res://scripts/ui/screens/offer_screen.gd",
	"offer_set": "res://scripts/ui/screens/offer_set_screen.gd",
	"challenge": "res://scripts/ui/screens/challenge_screen.gd",
	"fight_plan": "res://scripts/ui/screens/fight_plan_screen.gd",
	"fight": "res://scripts/ui/screens/fight_screen.gd",
	"sparring": "res://scripts/ui/screens/sparring_screen.gd",
	"event": "res://scripts/ui/screens/event_screen.gd",
	"settings": "res://scripts/ui/screens/settings_screen.gd",
	"career_editor": "res://scripts/ui/screens/career_editor_screen.gd",
	"athlete_edit": "res://scripts/ui/screens/athlete_edit_screen.gd",
	"mods": "res://scripts/ui/screens/mods_screen.gd",
	"mod_editor": "res://scripts/ui/screens/mod_editor_screen.gd",
	"mod_guide": "res://scripts/ui/screens/mod_guide_screen.gd",
	"workshop": "res://scripts/ui/screens/workshop_screen.gd",
	"full_career": "res://scripts/ui/screens/full_career_screen.gd",
	"credits": "res://scripts/ui/screens/credits_screen.gd",
	"laboratorio": "res://scripts/ui/screens/lab_screen.gd",
	"licenses": "res://scripts/ui/screens/licenses_screen.gd",
	# Os dois papéis (acompanhar o mundo como fã)
	"titles": "res://scripts/ui/screens/titles_screen.gd",
	"assistant": "res://scripts/ui/screens/assistant_screen.gd",
	"business": "res://scripts/ui/screens/business_screen.gd",
	"gym_logo": "res://scripts/ui/screens/gym_logo_screen.gd",
	"combate": "res://scripts/ui/screens/combate_screen.gd",
	"results": "res://scripts/ui/screens/results_screen.gd",
	"highlights": "res://scripts/ui/screens/highlights_screen.gd",
	"tv_specials": "res://scripts/ui/screens/tv_specials_screen.gd",
	"tecnicas": "res://scripts/ui/screens/technique_screen.gd",
	"replay": "res://scripts/ui/screens/replay_screen.gd",
	"legacy": "res://scripts/ui/screens/legacy_screen.gd",
	"competicao": "res://scripts/ui/screens/competition_screen.gd",
	"circuito": "res://scripts/ui/screens/circuit_screen.gd",
	"mapa": "res://scripts/ui/screens/mapa_screen.gd",
	"history": "res://scripts/ui/screens/history_screen.gd",
	"inbox": "res://scripts/ui/screens/inbox_screen.gd",
	"season": "res://scripts/ui/screens/season_screen.gd",
	"gala": "res://scripts/ui/screens/gala_screen.gd",
	"rivalidade": "res://scripts/ui/screens/rivalry_screen.gd",
	"secoes": "res://scripts/ui/screens/sections_screen.gd",
	# Presidente da organização
	"org_hub": "res://scripts/ui/screens/org_hub_screen.gd",
	"events": "res://scripts/ui/screens/org_events_screen.gd",
	"org_event": "res://scripts/ui/screens/org_event_screen.gd",
	"book": "res://scripts/ui/screens/book_screen.gd",
	"venue": "res://scripts/ui/screens/venue_screen.gd",
	"tv": "res://scripts/ui/screens/tv_screen.gd",
	"night": "res://scripts/ui/screens/night_screen.gd",
	"org": "res://scripts/ui/screens/org_screen.gd",
}
## As cinco áreas da carreira de cada papel. Cada área guarda a própria pilha: trocar de área e
## voltar devolve a tela como o jogador deixou (filtros, busca, rolagem).
const TABS_BY_ROLE := {
	"atleta": ["hub", "athlete_train", "rankings", "athlete_offers", "athlete_history"],
	"empresario": ["hub", "team", "rankings", "market", "gym"],
	"presidente": ["hub", "events", "rankings", "titles", "org"],
}
## Telas de noite: ficam no escuro (paleta e tema escuros) enquanto os menus são claros. A noite do
## presidente ("night") saiu daqui na 3.44 (pedido do dono): segue a Aparência, branca no modo claro.
const DARK_SCREENS := ["laboratorio", "tecnicas", "talentos", "ufc_roster", "perfis_mma", "photo_ref", "ink_reference", "photo_gallery", "scout", "highlights", "tv_specials", "fight", "replay", "gala", "menu", "assistir", "fight_night", "quick_fight", "free_fight", "fighter_pick", "cup", "campaign", "arcade", "historic", "reign", "card_builder", "boxing", "boxing_fight", "box_start", "box_life", "box_office", "settings", "workshop", "place", "promo", "athlete_create", "amateur", "amateur_hall", "turn_pro", "amateur_table", "athlete_moves", "look", "contender_night", "athlete_path", "film", "sparring", "athlete_brands", "athlete_spar", "athlete_turn", "farewell"]
const DARK_THEME := "res://assets/theme/dark_theme.tres"
const WARMUP := "res://scripts/ui/screen_warmup.gd"
## 0: o aquecimento ainda não começou; 1: compilando em segundo plano; 2: pronto.
var _warm_state := 0
var _warm: Resource = null # segurá-lo mantém as telas compiladas no cache
var _dark_theme: Theme = null

## O Início do presidente é outra tela, com o mesmo nome de área.
const ROLE_SCREENS := {
	"presidente": {"hub": "org_hub"},
	"atleta": {"hub": "athlete_home", "athlete_train": "athlete_camp", "athlete_offers": "athlete_phone",
		"athlete_history": "athlete_path", "inbox": "athlete_phone", "offer": "athlete_phone", "offer_set": "athlete_phone",
		"business": "athlete_office", "world_editor": "career_editor",
		# Telas de quem dirige equipe ou liga: quem é atleta cai na vida dele.
		"team": "athlete_home", "market": "athlete_home", "gym": "athlete_home", "assistant": "athlete_home", "gym_logo": "athlete_home",
		"hub_world": "athlete_home", "talentos": "athlete_home", "scout": "athlete_home", "org": "athlete_home", "book": "athlete_home", "org_event": "athlete_home"},
}

var main: Node = null # scripts/ui/main.gd
var area := "hub"
var stacks: Dictionary = {} # área -> Array[BaseScreen]
var stack: Array = [] # pilha da área atual (a mesma instância de stacks[area])
var _modals: Array = []
var _script_cache: Dictionary = {}
## Quadro da última troca de tela (main.gd usa para saber se um toque só navegou).
var nav_frame := -1
## Atletas abertos nesta sessão, do mais recente para o mais antigo (o Menu mostra os primeiros).
var recent_fighters: Array = []


func register_main(m: Node) -> void:
	main = m
	# Os scripts das telas são compilados em segundo plano logo na abertura: a primeira visita a
	# cada tela não paga a compilação. 1.68: tudo num script só, gerado por
	# tools/gen_screen_warmup.py, que segura todas as classes globais enquanto compila as telas;
	# uma a uma, cada tela relia os mesmos kits e a preparação levava quase três vezes mais.
	# Começa depois do primeiro quadro: o menu compila antes, sem esperar.
	get_tree().process_frame.connect(_warm_step)
	if not GameManager.save_failed.is_connected(_on_save_failed):
		GameManager.save_failed.connect(_on_save_failed)


var _save_warn_at := -1000000


## A carreira não foi para o disco (quase sempre falta de espaço): o jogador precisa saber, senão
## fecha o jogo achando que está salvo. No máximo um aviso por minuto.
func _on_save_failed() -> void:
	var now := Time.get_ticks_msec()
	if now - _save_warn_at < 60000:
		return
	_save_warn_at = now
	toast(I18n.t("Não deu para salvar a carreira. Veja se o aparelho tem espaço livre."), UIColors.RED)


func _warm_step() -> void:
	if _warm_state == 0:
		ResourceLoader.load_threaded_request(WARMUP)
		_warm_state = 1
		return
	if ResourceLoader.load_threaded_get_status(WARMUP) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_warm = ResourceLoader.load_threaded_get(WARMUP)
	_warm_state = 2
	get_tree().process_frame.disconnect(_warm_step)
	read_rosters()


## Com as telas compiladas e o menu na frente, os elencos da Luta rápida são lidos do disco em segundo
## plano: a seleção de lutador abre sem espera.
func read_rosters() -> void:
	if _warm_state == 2 and not GameManager.has_career():
		await load("res://scripts/systems/exhibition_roster.gd").warm(get_tree())
		load("res://scripts/ui/screens/select_screen.gd").foresee(get_tree())


## Espera, com os quadros correndo (o aviso girando), o aquecimento ter compilado as telas.
## Enquanto ele compila, qualquer outra compilação no quadro principal travaria a tela até ele
## acabar. Para quem abre uma carreira logo de cara.
func screens_ready() -> void:
	while _warm_state == 1:
		await get_tree().process_frame


## Reconstrói a tela atual agora.
func refresh_current() -> bool:
	var cur := current()
	if not is_instance_valid(cur) or cur.is_queued_for_deletion():
		return false
	cur.refresh()
	return true


func current() -> BaseScreen:
	return stack.back() if not stack.is_empty() else null


func tabs() -> Array:
	var role := GameManager.world.role if GameManager.has_career() else "empresario"
	return TABS_BY_ROLE.get(role, TABS_BY_ROLE["empresario"])


## Nome de verdade da tela (o papel da carreira troca algumas) e o script que a monta.
func _resolve(name: String, params: Dictionary) -> Array:
	var real := name
	if GameManager.has_career():
		real = String((ROLE_SCREENS.get(GameManager.world.role, {}) as Dictionary).get(name, name))
	var path: String = SCREENS[real]
	var pc: Node = main.get("desktop") if main != null else null
	var dedicated: bool = pc != null and pc.has_screen(real, params)
	if dedicated:
		path = pc.screen_path(real)
	return [real, path, dedicated]


# ---------------------------------------------------------------------------
# Telas que demoram a abrir
# ---------------------------------------------------------------------------

## Telas que montam a luta 3D: corpos, arena e shaders levam alguns segundos na primeira vez.
const HEAVY_SCREENS := ["campaign", "place", "athlete_create", "amateur_hall", "turn_pro", "contender_night", "fight", "boxing_fight", "replay", "sparring", "farewell"]
## Uma tela está abrindo atrás do aviso: outro toque não abre a segunda.
var _opening := false


## O jogo de verdade (não as ferramentas, que montam a raiz à mão e contam com a troca na hora).
func _in_game() -> bool:
	return main != null and is_instance_valid(main) and DisplayServer.get_name() != "headless" and get_tree().current_scene == main


## A tela pede espera com aviso: monta a luta 3D, ou o script dela ainda está sendo compilado em
## segundo plano (logo depois da abertura) e carregá-lo agora travaria a tela sem dizer nada.
func _must_wait(name: String, params: Dictionary) -> bool:
	if _opening or not _in_game() or not SCREENS.has(name):
		return false
	var got := _resolve(name, params)
	if _warm_state == 1 and not _script_cache.has(got[1]):
		return true
	return _heavy(String(got[0]), params)


func _heavy(real: String, params: Dictionary) -> bool:
	if real not in HEAVY_SCREENS or AppSettings.no_rigs:
		return false
	if real in ["campaign", "place", "athlete_create", "amateur_hall", "turn_pro", "contender_night", "farewell"]:
		return true
	# Luta já simulada (só o resultado) ou vista em 2D abre na hora.
	if bool(params.get("fresh", false)):
		return false
	return String(params.get("view", AppSettings.fight_view)) != "2d"


func _open_later(name: String, params: Dictionary, open: Callable) -> void:
	_opening = true
	var heavy := _heavy(String(_resolve(name, params)[0]), params)
	var veil: Control = null
	if heavy:
		veil = _veil(name, params)
	else:
		await busy(I18n.t("Carregando…"))
	# Dois quadros: o aviso precisa estar desenhado antes de a tela travar na montagem.
	for i in 2:
		await get_tree().process_frame
	await screens_ready()
	open.call(name, params)
	if veil == null:
		busy_done()
	else:
		# A luta desenha o primeiro quadro (o mais caro) ainda atrás do aviso.
		for i in 2:
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
		if is_instance_valid(veil):
			var tw := veil.create_tween()
			tw.tween_property(veil, "modulate:a", 0.0, 0.16)
			tw.tween_callback(veil.queue_free)
	_opening = false


## Enquanto a luta se monta, a tela é o cartaz dela: os dois nomes enchendo a largura. Nada gira nem anda, porque
## a montagem segura os quadros e uma animação parada parece travamento.
func _veil(name: String, params: Dictionary) -> Control:
	var layer := _curtain(UIColors.D_BG)
	var view: Vector2 = main.get_viewport_rect().size
	var width := minf(view.x - 48.0, 1000.0)
	var v := UIKit.vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.custom_minimum_size.x = width
	var names := _corner_names(params)
	var px := clampi(roundi(minf(width * 0.25, view.y * 0.20)), 60, 210)
	if names.is_empty():
		v.add_child(PosterLabel.make(I18n.t("Abrindo a porta" if name in ["place", "athlete_create", "amateur_hall", "turn_pro", "contender_night", "farewell"] else ("Preparando o ringue" if name == "boxing_fight" else "Preparando o octógono")), px / 2, UIColors.D_TEXT, 104.0))
	else:
		v.add_child(PosterLabel.make(names[0], px, UIColors.D_TEXT))
		var mid := UIKit.hbox(18)
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tag := Control.new()
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.custom_minimum_size = Vector2(px * 0.62, px * 0.40)
		tag.draw.connect(func():
			TapeBox.paint(tag.get_canvas_item(), Rect2(Vector2.ZERO, tag.size), UIColors.L_RED, 7.0)
			PosterLabel.print_line(tag, Rect2(Vector2.ZERO, tag.size).grow(-6.0), "VS", roundi(px * 0.34), Color.WHITE, 92.0, HORIZONTAL_ALIGNMENT_CENTER))
		mid.add_child(tag)
		var about := UIKit.colored(names[2], UIColors.D_MUTED, "Meta")
		about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		about.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		about.size_flags_vertical = Control.SIZE_FILL
		about.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mid.add_child(about)
		v.add_child(mid)
		v.add_child(PosterLabel.make(names[1], px, UIColors.D_TEXT))
	(layer.get_child(0) as Control).add_child(v)
	return layer


## Os dois nomes e o que está em jogo, tirados da luta que vai abrir.
func _corner_names(params: Dictionary) -> Array:
	var w: GameWorld = params.get("exhibition", GameManager.world)
	if params.get("me") is Fighter and params.get("mate") is Fighter:
		return [params.me.short_name(), params.mate.short_name(), I18n.t("Sparring")]
	if w == null or not params.has("bout"):
		return []
	var b := w.bout(int(params["bout"]))
	if b == null or w.fighter(b.a) == null or w.fighter(b.b) == null:
		return []
	var stake := Matchmaker.division_short(b.division)
	if b.title or b.interim:
		stake += ", " + I18n.t("Cinturão" if b.title else "Interino").to_lower()
	return [w.fighter(b.a).short_name(), w.fighter(b.b).short_name(), stake + ", " + Fmt.plural(b.rounds, "round", "rounds")]


func _instance(name: String, params: Dictionary) -> BaseScreen:
	var got := _resolve(name, params)
	var real: String = got[0]
	var path: String = got[1]
	var dedicated: bool = got[2]
	var pc: Node = main.get("desktop") if main != null else null
	if not _script_cache.has(path):
		# Já compilada pelo aquecimento (ou compila agora; se o aquecimento estiver nela, espera ele).
		_script_cache[path] = load(path)
	var dark := real in DARK_SCREENS or AppSettings.dark_ui() or dedicated
	_set_palette(dark)
	var node: BaseScreen = _script_cache[path].new()
	node.screen_name = name
	if dark:
		node.theme = pc.theme() if pc != null and real not in ["fight", "sparring", "boxing_fight", "replay"] else dark_theme()
		node.set_meta(&"dark", true)
	if real in DARK_SCREENS:
		node.set_meta(&"night", true)
	node.setup(params)
	if pc != null and node.show_top and node.fit_content and node.max_content_width == 1100.0:
		node.max_content_width = 1480.0
	return node


## Abre uma tela do zero. Área (Início, Elenco...): recomeça a pilha dela. Fora das áreas
## (menu, boas-vindas, nova carreira): descarta todas as pilhas.
func goto(name: String, params: Dictionary = {}) -> void:
	if _must_wait(name, params):
		_open_later(name, params, _goto_now)
		return
	_goto_now(name, params)


func _goto_now(name: String, params: Dictionary = {}) -> void:
	nav_frame = Engine.get_process_frames()
	close_all_modals()
	if name in tabs():
		_hide_top()
		_free_stack(name)
		_set_area(name)
		_show(_instance(name, params), 0.0)
		return
	for a in stacks.keys():
		_free_stack(a)
	_set_area("hub")
	_show(_instance(name, params), 0.0)


## Troca de papel (RoleSwap): as abas mudam, então nenhuma pilha do papel antigo sobra.
func restart_career() -> void:
	close_all_modals()
	for a in stacks.keys():
		_free_stack(a)
	goto("hub")


## Toque na barra de navegação: volta à área como ela estava. Tocar na área atual sobe
## para a raiz dela (ou para o topo da lista, se já estiver na raiz).
func switch_area(a: String) -> void:
	nav_frame = Engine.get_process_frames()
	close_all_modals()
	if a == area:
		if stack.size() > 1:
			pop_to_root()
		elif current() != null:
			current().scroll_to_top()
		return
	_hide_top()
	_set_area(a)
	if stack.is_empty():
		_show(_instance(a, {}), 0.0)
		return
	var top := current()
	top.visible = true
	top.process_mode = Node.PROCESS_MODE_INHERIT
	_apply_chrome(top)
	top.on_show()
	_restore_scroll(top)
	_animate_in(top, 0.0)


## O saldo da barra de cima leva ao extrato de quem joga.
func open_cash() -> void:
	var w := GameManager.world
	if w == null:
		return
	if w.is_president():
		goto("org", {"tab": "extrato"})
	elif w.role == "atleta":
		push("athlete_office")
	else:
		goto("gym", {"tab": "fin"})


func pop_to_root() -> void:
	nav_frame = Engine.get_process_frames()
	close_all_modals()
	while stack.size() > 1:
		var s: BaseScreen = stack.pop_back()
		s.queue_free()
	var root := current()
	root.visible = true
	_apply_chrome(root)
	root.on_show()
	_animate_in(root, -40.0)


## A tela reconstrói o conteúdo ao reaparecer; a rolagem volta ao ponto em que o jogador estava.
func _remember_scroll(s: BaseScreen) -> void:
	var sc := s.scroll()
	if sc != null:
		s.set_meta(&"scroll_y", sc.scroll_vertical)


func _restore_scroll(s: BaseScreen) -> void:
	var y := int(s.get_meta(&"scroll_y", 0))
	var sc := s.scroll()
	if y <= 0 or sc == null:
		return
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(sc):
			return
	sc.scroll_vertical = y


func _set_area(a: String) -> void:
	area = a
	if not stacks.has(a):
		stacks[a] = []
	stack = stacks[a]


func _hide_top() -> void:
	var cur := current()
	if cur != null:
		_remember_scroll(cur)
		_stop_nav_tween(cur)
		cur.visible = false
		cur.position.x = 0.0
		cur.on_hide()
		# Telas de outras áreas ficam guardadas, paradas.
		cur.process_mode = Node.PROCESS_MODE_DISABLED


func _free_stack(a: String) -> void:
	for s in stacks.get(a, []):
		s.queue_free()
	if stacks.has(a):
		stacks[a].clear()


## Empilha uma tela (perfil, negociação...). "Voltar" retorna à anterior.
func push(name: String, params: Dictionary = {}) -> void:
	if _must_wait(name, params):
		_open_later(name, params, _push_now)
		return
	_push_now(name, params)


func _push_now(name: String, params: Dictionary = {}) -> void:
	nav_frame = Engine.get_process_frames()
	if name == "fighter" and params.has("id"):
		var fid := int(params["id"])
		recent_fighters.erase(fid)
		recent_fighters.push_front(fid)
		if recent_fighters.size() > 12:
			recent_fighters.resize(12)
	# O Menu aberto por cima do Menu não empilha outro.
	if name == "secoes" and current() != null and current().screen_name == "secoes" and current().params.get("athletes", false) == params.get("athletes", false):
		return
	close_all_modals()
	var cur := current()
	if cur != null:
		_remember_scroll(cur)
		cur.on_hide()
		_animate_out(cur, -20.0, false)
	_show(_instance(name, params), 36.0)


## Substitui a tela do topo (fluxos lineares: pré-jogo → partida → resultados).
func replace(name: String, params: Dictionary = {}) -> void:
	if _must_wait(name, params):
		_open_later(name, params, _replace_now)
		return
	_replace_now(name, params)


func _replace_now(name: String, params: Dictionary = {}) -> void:
	nav_frame = Engine.get_process_frames()
	close_all_modals()
	var cur := current()
	if cur != null:
		stack.pop_back()
		cur.queue_free()
	_show(_instance(name, params), 24.0)


func back() -> bool:
	if not _modals.is_empty():
		close_modal()
		return true
	if stack.size() <= 1:
		return false
	nav_frame = Engine.get_process_frames()
	var cur: BaseScreen = stack.pop_back()
	cur.on_hide()
	# A tela que sai vai para baixo da que volta: o toque já é da tela de trás.
	if cur.get_parent() != null:
		cur.get_parent().move_child(cur, 0)
	_animate_out(cur, 28.0, true)
	var prev := current()
	prev.visible = true
	prev.process_mode = Node.PROCESS_MODE_INHERIT
	_apply_chrome(prev)
	prev.on_show()
	_restore_scroll(prev)
	_animate_in(prev, -24.0)
	return true


func _show(screen: BaseScreen, from_x: float) -> void:
	stack.append(screen)
	main.screen_host.add_child(screen)
	_apply_chrome(screen)
	screen.on_show()
	_animate_in(screen, from_x)
	screen.play_intro()


## Transição curta: a tela entra deslizando do lado de onde veio (avançar = da direita,
## voltar = da esquerda) enquanto aparece. Trocar de aba é só um fade rápido.
func _animate_in(screen: Control, from_x: float) -> void:
	_stop_nav_tween(screen)
	screen.modulate.a = 0.0
	if AppSettings.reduce_motion:
		from_x = 0.0
	screen.position.x = from_x
	if not Anim.on() or (main != null and main.get("desktop") != null and screen.screen_name == "menu"):
		screen.modulate.a = 1.0
		screen.position.x = 0.0
		return
	var tw := screen.create_tween().set_parallel()
	screen.set_meta(&"nav_tw", tw)
	tw.tween_property(screen, "modulate:a", 1.0, 0.09 if from_x != 0.0 else 0.07)
	if from_x != 0.0:
		tw.tween_property(screen, "position:x", 0.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## A tela que sai some deslizando para o lado contrário de quem entra. Com `free_after` ela é
## descartada no fim (voltar); sem, fica guardada e escondida (empilhar outra por cima).
func _animate_out(screen: Control, to_x: float, free_after: bool) -> void:
	_stop_nav_tween(screen)
	if AppSettings.reduce_motion or not screen.is_inside_tree() or DisplayServer.get_name() == "headless" or (main != null and main.get("desktop") != null and screen.screen_name == "menu"):
		if free_after:
			screen.queue_free()
		else:
			screen.visible = false
		return
	var tw := screen.create_tween().set_parallel()
	screen.set_meta(&"nav_tw", tw)
	tw.tween_property(screen, "modulate:a", 0.0, 0.07)
	tw.tween_property(screen, "position:x", to_x, 0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func():
		if free_after:
			screen.queue_free()
		else:
			screen.visible = false
			screen.position.x = 0.0
			screen.modulate.a = 1.0)


func _stop_nav_tween(screen: Control) -> void:
	if screen.has_meta(&"nav_tw"):
		var old: Tween = screen.get_meta(&"nav_tw")
		if old != null and old.is_valid():
			old.kill()
		screen.remove_meta(&"nav_tw")


## Tema das telas de noite (carregado uma vez).
func dark_theme() -> Theme:
	if _dark_theme == null and ResourceLoader.exists(DARK_THEME):
		_dark_theme = load(DARK_THEME)
	return _dark_theme


func _set_palette(dark: bool) -> void:
	if UIColors.light == dark:
		UIColors.set_dark(dark)


func is_dark(screen: Node) -> bool:
	return screen != null and screen.has_meta(&"dark")


## Tela de noite (luta, gala, abertura, transmissão): fundo de arena e barra de cima transparente.
## Os menus no modo escuro são escuros mas não são noite: fundo chapado e barra preta.
func is_night(screen: Node) -> bool:
	return screen != null and screen.has_meta(&"night")


## Troca de aparência (Opções): remonta todas as telas no modo novo e volta para as Opções.
func restyle() -> void:
	close_all_modals()
	var a := area
	for k in stacks.keys():
		_free_stack(k)
	if GameManager.has_career():
		goto(a if a in tabs() else "hub")
	else:
		goto("menu")
	push("settings", {"tab": "jogo"})


func _apply_chrome(screen: BaseScreen) -> void:
	_set_palette(is_dark(screen))
	if main == null:
		return
	main.apply_chrome(screen, stack.size() > 1)
	Sfx.screen_changed(screen.screen_name)


## Atualiza título/barras da tela atual (quando os dados mudam).
func refresh_chrome() -> void:
	var cur := current()
	if cur != null:
		_apply_chrome(cur)


## A tela rolou: a barra do alto mostra ou esconde o nome (ver `BaseScreen.big_title`).
func hush_title(screen: BaseScreen) -> void:
	if current() == screen and main != null and main.desktop == null:
		main.top_bar.hush(screen.title_on_page())


func _redraw_tree(n: Node) -> void:
	if n is CanvasItem:
		(n as CanvasItem).queue_redraw()
	for c in n.get_children():
		_redraw_tree(c)


## A tela é uma luta da carreira, do jogador, que ainda não terminou.
func _live_fight(screen: BaseScreen) -> bool:
	if screen == null or screen.screen_name != "fight" or not GameManager.has_career():
		return false
	var p: Dictionary = screen.params
	if p.has("exhibition") or bool(p.get("spectator", false)) or bool(p.get("fresh", false)):
		return false
	var b: Bout = GameManager.world.bout(int(p.get("bout", -1)))
	return b != null and b.status != "feita"


## Botão voltar do Android / Esc.
var _back_quit_at := -100000


func handle_back() -> void:
	# 3.45: durante a virada da semana (conta em outra thread) o voltar não troca de tela: a tela
	# nova leria o mundo no meio da conta.
	if GameManager.turning or is_instance_valid(_busy) or _opening:
		return
	# Uma capa (a pausa da luta) volta uma página por vez antes de fechar. Com `hold`, nem isso.
	var top := top_modal()
	if top != null:
		if top.get_meta(&"hold", false):
			return
		var cover: Control = top.get_child(0) if top.get_meta(&"cover", false) and top.get_child_count() > 0 else null
		if cover != null and cover.has_method(&"step_back") and cover.call(&"step_back"):
			return
	var editor := current()
	if not has_modal() and editor != null and editor.has_method(&"editor_back") and editor.call(&"editor_back"):
		return
	# Luta de carreira do jogador ainda em andamento: sair deixava a luta marcada, e dava para
	# refazê-la com outro plano. (O aviso que existia mais abaixo nunca chegava a aparecer.)
	if not has_modal() and _live_fight(editor):
		toast(I18n.t("A luta está em andamento."))
		return
	if back():
		return
	var cur := current()
	if cur == null:
		return
	if cur.screen_name == "menu":
		# 3.45: o gesto de voltar no menu fechava o jogo na hora (parecia que tinha caído).
		# Agora pede um segundo voltar em até 2 s.
		var now := Time.get_ticks_msec()
		if now - _back_quit_at > 2000:
			_back_quit_at = now
			toast(I18n.t("Volte de novo para sair do jogo."))
			return
		GameManager.flush()
		get_tree().quit()
	elif area != "hub" and GameManager.has_career() and cur.screen_name == area:
		switch_area("hub")
	elif cur.screen_name == "hub":
		# Gancho do fim da sessão: o que vem pela frente, e "Mais uma semana" vira a semana daqui.
		var w := GameManager.world
		var hub := cur
		var stay := Callable()
		if w != null and Career.pending_user_bouts(w).is_empty() and (not w.is_president() or Org.pending_bouts(w).is_empty()):
			stay = func(): DashKit.close_week(hub, false)
		SessionHook.open(w, func(): goto("menu"), stay)
	elif cur.screen_name == "fight":
		toast("A luta está em andamento.")


# ---------------------------------------------------------------------------
# Modais
# ---------------------------------------------------------------------------

## Folga de cada lado da rolagem de uma folha, para a fita não sair cortada.
const SHEET_SPILL := 14


## Mostra um conteúdo como modal centralizado (dialog) ou folha inferior (sheet).
func show_modal(content: Control, as_sheet: bool = false, dismissable: bool = true) -> Control:
	var layer: Control = main.modal_host
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var holder := MarginContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var safe: Rect2 = main.safe_margins()
	# Telas largas (paisagem, tablet): folha e diálogo ficam numa coluna central com largura de
	# leitura, em vez de atravessar a tela inteira.
	var side := 0 if as_sheet else 28
	var vw := layer.get_viewport_rect().size.x
	var cap := 820.0 if as_sheet else 680.0
	if content.get_meta(&"pc_wide", false) and main.get("desktop") != null:
		cap = 1080.0
	if vw > cap + 2.0 * side:
		side = int((vw - cap) / 2.0)
	var right := side
	if as_sheet and side > 0 and vw >= 1000.0 and vw > layer.get_viewport_rect().size.y * 1.15:
		# Deitado e no computador, a folha abre sobre a coluna da direita: o cartaz da esquerda continua à vista.
		right = UITokens.GUTTER + int(safe.size.x)
	holder.add_theme_constant_override(&"margin_left", side * 2 - right)
	holder.add_theme_constant_override(&"margin_right", right)
	holder.add_theme_constant_override(&"margin_top", int(safe.position.y) + 60)
	holder.add_theme_constant_override(&"margin_bottom", 0 if as_sheet else int(safe.size.y) + 60)
	dim.add_child(holder)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(box)
	var top_spacer := Control.new()
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top_spacer)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "Sheet" if as_sheet else "Dialog"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(panel)
	# Conteúdo com largura mínima fixa (pensada para telas maiores) nunca vaza para os lados.
	var psb := panel.get_theme_stylebox(&"panel")
	_clamp_width(content, vw - side * 2.0 - (psb.get_minimum_size().x if psb != null else 0.0), 2)
	# Conteúdo maior que a tela rola dentro do modal em vez de vazar para fora dela.
	var reserved := safe.position.y + 60.0 + (safe.size.y if as_sheet else safe.size.y + 60.0)
	var body := _fit_to_screen(content, layer, panel, reserved)
	var inner := MarginContainer.new()
	if body != content:
		# A fita passa dos lados da linha: a rolagem abre a mesma folga, sem mexer no alinhamento do texto.
		inner.add_theme_constant_override(&"margin_left", -SHEET_SPILL)
		inner.add_theme_constant_override(&"margin_right", -SHEET_SPILL)
	inner.add_child(body)
	panel.add_child(inner)
	if as_sheet:
		inner.add_theme_constant_override(&"margin_bottom", int(safe.size.y))
	else:
		var bottom_spacer := Control.new()
		bottom_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(bottom_spacer)
	if dismissable:
		dim.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				close_modal())
	_claim_modal(dim,content)
	if as_sheet:
		Sfx.play("sheet", -9.0)
	# Entrada: o fundo escurece e o painel sobe um pouco (a folha inferior vem de baixo).
	dim.modulate.a = 0.0
	holder.position.y = 60.0 if as_sheet else 16.0
	var tw := dim.create_tween().set_parallel()
	tw.tween_property(dim, "modulate:a", 1.0, 0.09)
	tw.tween_property(holder, "position:y", 0.0, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return dim


## Abre um assunto numa folha. `build` devolve o bloco pronto; nulo não abre nada.
func open_sheet(build: Callable) -> void:
	var panel: Control = build.call()
	if panel != null:
		show_modal(UIKit.as_sheet(panel), true)


## Cobre a tela inteira com um conteúdo próprio (a pausa da luta, a medição do aparelho). Entra na mesma pilha
## dos diálogos: prende o foco e fecha com `close_modal`. Se tiver `step_back`, o voltar pergunta a ele primeiro.
func show_cover(content: Control) -> Control:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.set_meta(&"cover", true)
	layer.theme = dark_theme()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(content)
	main.modal_host.add_child(layer)
	_claim_modal(layer, content)
	return layer


## Limita a altura do conteúdo do modal ao espaço da tela. Se o conteúdo já é uma rolagem
## (listas longas), só limita sua altura; senão, embrulha num ScrollContainer que cresce
## junto com o conteúdo até o limite e então passa a rolar.
func _clamp_width(n: Control, max_w: float, depth: int) -> void:
	if n.custom_minimum_size.x > max_w:
		n.custom_minimum_size.x = maxf(0.0, max_w)
	if depth <= 0:
		return
	for ch in n.get_children():
		if ch is Control:
			_clamp_width(ch, max_w, depth - 1)


func _fit_to_screen(content: Control, layer: Control, panel: PanelContainer, reserved: float) -> Control:
	var max_h := func() -> float:
		var style := panel.get_theme_stylebox(&"panel")
		var pad := style.get_minimum_size().y if style != null else 0.0
		return maxf(200.0, layer.get_viewport_rect().size.y - reserved - pad)
	if content is ScrollContainer:
		var want := content.custom_minimum_size.y
		content.custom_minimum_size.y = minf(want, max_h.call()) if want > 0.0 else want
		return content
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 14
	# Não segue o foco: no toque, a folha rolava sob o dedo (main.gd rola no teclado).
	sc.follow_focus = false
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var air := StyleBoxEmpty.new()
	air.content_margin_left = SHEET_SPILL
	air.content_margin_right = SHEET_SPILL
	sc.add_theme_stylebox_override(&"panel", air)
	sc.add_child(content)
	var fit := func() -> void:
		if is_instance_valid(sc) and is_instance_valid(content):
			sc.custom_minimum_size.y = minf(content.get_combined_minimum_size().y, max_h.call())
	content.minimum_size_changed.connect(fit)
	sc.ready.connect(fit)
	return sc


## Popover: informação curta presa ao elemento tocado (o que é um atributo, a forma de um
## jogador, a origem de um número). Não escurece a tela; tocar fora fecha. Um popover novo
## fecha o anterior (nunca um sobre o outro).
func popover(content: Control, anchor: Control, width: float = 460.0) -> Control:
	if not _modals.is_empty() and bool(_modals.back().get_meta(&"popover", false)):
		close_modal()
	var layer: Control = main.modal_host
	var catcher := Control.new()
	catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.set_meta(&"popover", true)
	layer.add_child(catcher)
	_claim_modal(catcher,content)
	catcher.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			if not _modals.is_empty() and _modals.back() == catcher:
				close_modal())
	var panel := PanelContainer.new()
	panel.theme_type_variation = "Popover"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if content is Label:
		(content as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(content)
	panel.custom_minimum_size.x = width
	catcher.add_child(panel)
	var place := func() -> void:
		if not is_instance_valid(panel) or not is_instance_valid(anchor):
			return
		var vr := layer.get_viewport_rect().size
		var a := anchor.get_global_rect()
		var sz := panel.get_combined_minimum_size()
		panel.size = sz
		var x := clampf(a.position.x, 16.0, vr.x - sz.x - 16.0)
		var y := a.end.y + 8.0
		if y + sz.y > vr.y - main.safe_margins().size.y - 16.0:
			y = a.position.y - sz.y - 8.0
		panel.position = Vector2(x, maxf(main.safe_margins().position.y + 8.0, y))
	place.call_deferred()
	panel.minimum_size_changed.connect(place)
	return catcher


## Uma folha só captura foco ao ser mostrada; a anterior recupera o dono original ao fechar.
## Sem teclado virtual automático no celular: mostramos o foco num botão, não num campo de texto.
func _claim_modal(layer: Control, content: Control) -> void:
	var prior := get_viewport().gui_get_focus_owner()
	var backdrop: Control = main.safe_area if _modals.is_empty() else _modals.back()
	if is_instance_valid(prior):
		layer.set_meta(&"return_control",prior.get_instance_id())
	if is_instance_valid(backdrop):
		layer.set_meta(&"backdrop",backdrop.get_instance_id())
		layer.set_meta(&"previous_focus_mode",int(backdrop.focus_behavior_recursive))
		backdrop.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_modals.append(layer)
	_focus_modal.call_deferred(layer,content)

func _focus_modal(layer: Control, content: Control) -> void:
	if not is_instance_valid(content) or not is_instance_valid(layer) or _modals.is_empty() or _modals.back() != layer:
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner != null and layer.is_ancestor_of(focus_owner):
		return
	for button: BaseButton in content.find_children("*","BaseButton",true,false):
		if button.is_visible_in_tree() and not button.disabled and button.get_focus_mode_with_override() == Control.FOCUS_ALL:
			button.grab_focus(not by_keys)
			return
	# Texto informativo sem botões também isola o teclado da tela ao fundo.
	layer.focus_mode = Control.FOCUS_ALL
	layer.grab_focus()

func _release_modal(layer: Control) -> void:
	layer.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var shadow := int(layer.get_meta(&"backdrop",0))
	var backdrop := instance_from_id(shadow) as Control if shadow != 0 and is_instance_id_valid(shadow) else null
	if is_instance_valid(backdrop):
		backdrop.focus_behavior_recursive = int(layer.get_meta(&"previous_focus_mode",Control.FOCUS_BEHAVIOR_INHERITED)) as Control.FocusBehaviorRecursive
	var ref_id := int(layer.get_meta(&"return_control",0))
	if ref_id != 0 and is_instance_id_valid(ref_id):
		var prior := instance_from_id(ref_id) as Control
		if is_instance_valid(prior) and prior.is_visible_in_tree() and prior.get_focus_mode_with_override() != Control.FOCUS_NONE:
			# Com o dedo, a linha que abriu a folha não fica pintada depois que ela fecha.
			prior.grab_focus(not by_keys)

## O diálogo que está por cima, para quem precisa saber quando ele fecha.
## A janela ainda está aberta (fechar tira da lista na hora; o nó some depois da animação).
func modal_open(m: Control) -> bool:
	return m != null and _modals.has(m)


func top_modal() -> Control:
	return _modals.back() if not _modals.is_empty() else null


func close_modal() -> void:
	if _modals.is_empty():
		return
	var m: Control = _modals.pop_back()
	_release_modal(m)
	if AppSettings.reduce_motion or not m.is_inside_tree() or DisplayServer.get_name() == "headless":
		m.queue_free()
		return
	# Saída: o painel desce um pouco enquanto o fundo clareia. Um escudo por cima engole os
	# toques até o modal sumir (um segundo toque no mesmo botão não repete a ação).
	var shield := Control.new()
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shield.mouse_filter = Control.MOUSE_FILTER_STOP
	m.add_child(shield)
	var holder := m.get_child(0) as Control
	var tw := m.create_tween().set_parallel()
	tw.tween_property(m, "modulate:a", 0.0, 0.08)
	if holder != null and not m.get_meta(&"cover", false):
		tw.tween_property(holder, "position:y", holder.position.y + 20.0, 0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(m.queue_free)


func close_all_modals() -> void:
	while not _modals.is_empty():
		close_modal()


func has_modal() -> bool:
	return not _modals.is_empty()


## Diálogo com título, texto e botões [{text, style, cb}] (cb pode ser vazio = só fecha).
func dialog(title: String, body: String, buttons: Array) -> void:
	var v := UIKit.vbox(18)
	v.custom_minimum_size.x = 560
	var t := UIKit.label(title, "H2", true)
	v.add_child(t)
	if body != "":
		var bl := UIKit.label(body, "", true)
		bl.add_theme_color_override(&"font_color", UIColors.MUTED)
		v.add_child(bl)
	# Dois botões lado a lado (confirmar e cancelar), com o principal à direita, como nos
	# diálogos de console; mais de dois, empilhados.
	var row: BoxContainer = UIKit.hbox(12) if buttons.size() == 2 else UIKit.vbox(10)
	if buttons.size() == 2:
		buttons = [buttons[1], buttons[0]]
	for b in buttons:
		var cb: Callable = b.get("cb", Callable())
		var btn := UIKit.button(b.get("text", "OK"), b.get("style", ""), func():
			close_modal()
			if cb.is_valid():
				cb.call())
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(btn)
	v.add_child(row)
	show_modal(v)


func confirm(title: String, body: String, yes_text: String, cb: Callable, danger: bool = false) -> void:
	# Ações que destroem algo (apagar, demitir, vender...) ganham o botão vermelho. Vale para o
	# texto em português e para o já traduzido; `danger` marca à mão o que a lista não pega.
	for word in ["Apagar", "Excluir", "Remover", "Demitir", "Dispensar", "Rescindir", "Sair", "Encerrar", "Recusar", "Liberar", "Desistir"]:
		if yes_text.begins_with(word) or yes_text.begins_with(I18n.t(word)):
			danger = true
	dialog(title, body, [{"text": yes_text, "style": "DangerButton" if danger else "PrimaryButton", "cb": cb}, {"text": "Cancelar", "style": "GhostButton"}])


func info(title: String, body: String) -> void:
	dialog(title, body, [{"text": "OK", "style": "PrimaryButton"}])


# ---------------------------------------------------------------------------
# Toasts
# ---------------------------------------------------------------------------

var _toast_live: Control
var _toast_at := 0


## Tocar em qualquer lugar tira o aviso da frente na hora, sem gastar o toque.
## Quem joga está com o teclado ou o controle na mão? Só então a escolha aparece marcada ao abrir uma folha: no
## toque e no mouse, a fita é de quem foi apertado.
var by_keys := false


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		by_keys = true
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		by_keys = false
	var press: bool = (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed
	if press and is_instance_valid(_toast_live) and Time.get_ticks_msec() - _toast_at > 120:
		var p := _toast_live
		_toast_live = null
		var tw := p.create_tween()
		tw.tween_property(p, "modulate:a", 0.0, 0.08)
		tw.tween_callback(p.queue_free)


## Aviso curto: o retorno de cada decisão (ver Notice). Um de cada vez: o novo toma o lugar do anterior.
## Vermelho quando não deu; no celular o aparelho dá um toque leve.
func toast(text: String, color: Color = UIColors.TEXT) -> void:
	if main == null:
		print(text)
		return
	_toast_sound(color)
	var good := color == UIColors.GREEN
	var bad := color == UIColors.RED
	_notice(Notice.make(text, bad, _notice_room()), clampf(0.9 + text.length() * 0.016, 1.1, 2.4))
	if (good or bad) and OS.has_feature("mobile") and AppSettings.vibration and not AppSettings.reduce_motion:
		Input.vibrate_handheld(18 if good else 40)


func _notice_room() -> float:
	main.place_toasts()
	var box := main.toast_host.get_parent() as MarginContainer
	return main.get_viewport_rect().size.x - box.get_theme_constant(&"margin_left") - box.get_theme_constant(&"margin_right")


func _notice(n: Notice, hold: float) -> void:
	if is_instance_valid(_toast_live):
		_toast_live.queue_free()
	_toast_live = n
	_toast_at = Time.get_ticks_msec()
	main.toast_host.add_child(n)
	main.toast_host.move_child(n, 0)
	n.leave(hold)


## A semana que começou, com o que mudou, num aviso só. Não segura o toque e não cobre o conteúdo.
func banner(title: String, lines: Array = []) -> void:
	if main == null or DisplayServer.get_name() == "headless":
		return
	_notice(Notice.week(title, lines, _notice_room()), 2.0)


## Aviso enquanto o jogo faz uma conta pesada (a virada da semana), para a tela não parecer travada em
## celular fraco. Segura o toque. Use com `await`: a função volta depois de o aviso ter sido desenhado, e
## quem chamou faz a conta e chama `busy_done`.
var _busy: Control
var _busy_line: PosterLabel
## O jogador tocou no aviso enquanto ele estava na tela (quem adianta várias semanas para aqui).
var busy_tapped := false


## `key` dá nome à espera: a fita anda pelo tempo que ela levou da última vez neste aparelho. Sem nome, a
## própria frase serve.
func busy(text: String, hint: String = "", key: String = "") -> void:
	busy_done()
	busy_tapped = false
	if main == null or DisplayServer.get_name() == "headless":
		return
	_busy_key = key if key != "" else text
	_busy_at = Time.get_ticks_msec()
	var layer := _curtain(Color(UIColors.D_BG, 0.9))
	var view: Vector2 = main.get_viewport_rect().size
	var v := WaitTape.board(I18n.t(text).trim_suffix("…"), I18n.t(hint), _wait_expect(_busy_key), minf(view.x - 48.0, 760.0))
	_busy_line = v.get_node(^"Frase")
	(layer.get_child(0) as Control).add_child(v)
	if hint != "":
		layer.gui_input.connect(func(ev: InputEvent):
			if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.is_pressed():
				busy_tapped = true)
	_busy = layer
	layer.modulate.a = 0.0
	layer.create_tween().tween_property(layer, "modulate:a", 1.0, 0.08)
	await get_tree().process_frame
	await get_tree().process_frame


## A mesma espera com uma cena no lugar da frase (a viagem da semana). Devolve quando ela já está desenhada.
func busy_scene(scene: Control, key: String) -> void:
	busy_done()
	busy_tapped = false
	_busy_key = key
	_busy_at = Time.get_ticks_msec()
	_busy = _curtain(UIColors.D_BG)
	_busy.add_child(scene)
	_busy.modulate.a = 0.0
	_busy.create_tween().tween_property(_busy, "modulate:a", 1.0, 0.12)
	await get_tree().process_frame
	await get_tree().process_frame


## Quanto essa espera costuma levar neste aparelho (ms).
func wait_expect(key: String) -> float:
	return _wait_expect(key)


## Fundo que cobre a tela e segura o toque, com um centro para o que vai por cima.
func _curtain(tint: Color) -> ColorRect:
	var layer := ColorRect.new()
	layer.color = tint
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(holder)
	main.modal_host.add_child(layer)
	return layer


## Congela as telas (e a barra de cima e de baixo) durante a virada da semana em outra thread:
## nada delas roda até a conta acabar. O aviso de "fechando a semana" fica no ModalHost e segue
## animando.
func hold_screens(on: bool) -> void:
	if main == null or not is_instance_valid(main):
		return
	var area_node := main.get_node_or_null(^"SafeArea")
	if area_node != null:
		area_node.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## Troca o texto do aviso sem tirá-lo da tela.
func busy_text(text: String) -> void:
	if is_instance_valid(_busy) and is_instance_valid(_busy_line):
		_busy_line.text = I18n.t(text).trim_suffix("…")


func busy_done() -> void:
	if is_instance_valid(_busy):
		_busy.queue_free()
		if _busy_key != "":
			_wait_store(_busy_key, Time.get_ticks_msec() - _busy_at)
	_busy = null
	_busy_line = null
	_busy_key = ""


var _busy_key := ""
var _busy_at := 0
## Quanto cada espera levou da última vez (ms), por chave. Arquivo à parte das opções.
const WAIT_MEMO := "user://esperas.cfg"
const WAIT_DEFAULT := {"criar": 22000.0, "abrir": 1500.0, "elencos": 6000.0, "luta": 2500.0, "viagem": 3200.0}


func _wait_expect(key: String) -> float:
	var cfg := ConfigFile.new()
	var base := float(WAIT_DEFAULT.get(key, 900.0))
	if cfg.load(WAIT_MEMO) == OK:
		base = float(cfg.get_value("ms", key, base))
	return clampf(base, 400.0, 120000.0)


func _wait_store(key: String, ms: int) -> void:
	if ms < 200:
		return
	var cfg := ConfigFile.new()
	cfg.load(WAIT_MEMO)
	cfg.set_value("ms", key, ms)
	cfg.save(WAIT_MEMO)


## Aviso de comemoração (meta cumprida, conquista), com o som de conquista. Fica um pouco mais na tela do
## que um aviso comum. Quando vários saem juntos, aparece um por vez e os outros esperam na fila.
const AWARD_LIVE_MAX := 1
var _award_queue: Array = []
var _award_live := 0
var _award_sfx_at := -10.0


func award_toast(title: String, text: String, icon_name: String = "trophy", _sound: bool = true) -> void:
	if main == null:
		print("%s: %s" % [title, text])
		return
	_award_queue.append([title, text, icon_name])
	_award_pump()


func _award_pump() -> void:
	if main == null or not is_instance_valid(main) or not is_instance_valid(main.toast_host):
		_award_queue.clear()
		_award_live = 0
		return
	while _award_live < AWARD_LIVE_MAX and not _award_queue.is_empty():
		var a: Array = _award_queue.pop_front()
		if _award_queue.size() >= 2:
			# Muitos de uma vez (uma virada de semana cheia): o primeiro aparece e o resto vira um
			# aviso só, em vez de uma fila que cobre a tela por dez segundos.
			var more := _award_queue.size()
			_award_queue.clear()
			_award_queue.append(["E mais %d" % more, "Veja em Temporada › Conquistas", "trophy"])
		_award_show(String(a[0]), String(a[1]), String(a[2]), 1.5 if not _award_queue.is_empty() else 2.2)


func _award_done() -> void:
	_award_live = maxi(0, _award_live - 1)
	if is_inside_tree():
		_award_pump.call_deferred()


func _award_show(title: String, text: String, _icon_name: String, hold: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _award_sfx_at >= 1.0:
		_award_sfx_at = now
		Sfx.play("achievement", -6.0)
	_award_live += 1
	var n := Notice.named(title, text, _notice_room())
	n.tree_exited.connect(_award_done)
	main.toast_host.add_child(n)
	n.leave(hold)


var _toast_sfx_at := -10.0


## Aviso com som discreto (bom, ruim ou neutro), no máximo um a cada meio segundo.
func _toast_sound(color: Color) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _toast_sfx_at < 0.5:
		return
	_toast_sfx_at = now
	if color == UIColors.GREEN:
		Sfx.play("notify_good", -10.0)
	elif color == UIColors.RED:
		Sfx.play("notify_bad", -10.0)
	else:
		Sfx.play("notify", -12.0)
