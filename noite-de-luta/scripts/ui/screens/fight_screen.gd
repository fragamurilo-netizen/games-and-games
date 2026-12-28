class_name FightScreen
extends BaseScreen
const Board := preload("res://scripts/ui/components/corner_board.gd")
const Playbook := preload("res://scripts/systems/corner_book.gd")
## A luta ao vivo, como numa transmissão: o placar (round, relógio, fôlego, dano e a linha de
## números da luta), o palco com a luta animada e três abas embaixo: os lances narrados, os
## números ao vivo (round ou luta inteira) e o placar não oficial da transmissão.
## No intervalo, o corner: números do round, a leitura do técnico e o plano para o round
## seguinte. No fim, a ficha dos juízes round a round, o resultado e a bolsa.
## Com `spectator` (presidente, ou um fã assistindo), ninguém é "a sua equipe": os dois corners
## ajustam o plano sozinhos e o intervalo mostra o que cada um pediu.
## Com o aparelho deitado, o placar e o palco ficam à esquerda e as abas, o conteúdo e o rodapé
## vão para uma coluna à direita.

const Recording := preload("res://scripts/systems/bout_recording.gd")
const Review := preload("res://scripts/ui/components/tape_review.gd")
const Duel := preload("res://scripts/systems/distance_duel.gd")
const Exhibition := preload("res://scripts/systems/fight_night.gd")
const FightPad := preload("res://scripts/ui/components/fight_pad.gd")
const PC := preload("res://scripts/ui/pc_controls.gd")
const Desk := preload("res://scripts/ui/components/fight_desk.gd")
const Minute := preload("res://scripts/ui/components/corner_minute.gd")
const Corner := preload("res://scripts/systems/fight_corner.gd")
const Commentary := preload("res://scripts/ui/fight2d/live_commentary.gd")
const RoundTV := preload("res://scripts/ui/fight2d/round_broadcast.gd")
const Theater := preload("res://scripts/ui/components/fight_theater.gd")
## Quem só assiste em tela cheia não precisa tocar a cada intervalo: o round seguinte vem sozinho.
const NEXT_S := [9.0, 5.0, 3.0]
const TABS := [["lances", "Lances"], ["numeros", "Números"], ["placar", "Placar"]]
## Gritos do corner durante o round: [chave, texto do botão, o que muda no plano, o que volta ao soltar].
const SHOUTS := {
	"pe": [
		["cima", "Pra cima!", {"postura": 2, "ritmo": 2}, {"postura": 1, "ritmo": 1}],
		["calma", "Respira!", {"postura": 0, "ritmo": 0, "contra": 1}, {"postura": 1, "ritmo": 1, "contra": 0}],
		["derruba", "Derruba!", {"jogo": 2}, {"jogo": 1}],
		["em_pe", "Em pé!", {"jogo": 0}, {"jogo": 1}],
	],
	"cima": [
		["bate", "Bate!", {"por_cima": 0}, {}],
		["finaliza", "Finaliza!", {"por_cima": 1}, {}],
		["segura", "Segura!", {"por_cima": 2}, {}],
		["solta", "Solta!", {"por_cima": 3}, {}],
	],
	"baixo": [
		["levanta", "Levanta!", {"por_baixo": 0}, {}],
		["raspa", "Raspa!", {"por_baixo": 1}, {}],
		["finaliza", "Finaliza!", {"por_baixo": 2}, {}],
	],
}
## Quantos lances narrados ficam na tela durante o round.
const FEED_LINES := 3

var _exhibition: GameWorld
var _preview_mode := "2d"
var _view_mode: String:
	get: return _preview_mode if _exhibition != null else AppSettings.fight_view
	set(value):
		if _exhibition != null:
			_preview_mode = value
		else:
			AppSettings.fight_view = value
var _pad: FightPad
var _play_side := -1
var _handover := false
var _e: FightEngine
var _b: Bout
var _side := 0
## Campeão da categoria antes da luta (para o anúncio: "e ainda" ou "e o novo").
var _champ_before := -1
var _state := "round" # round | recap | corner | done
var _events: Array = []
var _shown := 0
var _clock := 0.0
var _paused := false
var _live_damage: Array = []
var _speed := 0
## Batida dos 10 segundos já tocou neste round.
var _clap_done := false
var _plan: Dictionary = {}
var _book := {}
var _decision := {}
var _debrief := []
var _gas_at_bell := 1.0
var _feed: VBoxContainer
var _booth := Commentary.new()
var _caption: Label
var _board: PanelContainer
var _board_holder: MarginContainer
var _board_matchup: Control
var _clock_lbl: Label
var _round_lbl: Label
var _pips: FightHud.Pips
var _bars: Array = [] # [ProgressBar fôlego, ProgressBar dano] por lado
var _bar_numbers: Array = [[null, null], [null, null]]
var _pos_lbl: Label
var _bars_box: Control
var _mini: FightHud.MiniLine
var _spectator := false
## Onde a luta está na tela (pe | cima | baixo): escolhe os gritos do corner.
var _ctx := "pe"
var _shout_row: HBoxContainer
## Gritos dados neste round, hora do último e a abertura ou a toalha que estão na tela.
var _calls := 0
var _last_call := -60.0
var _spotted := {}
var _spot_used := {}
var _cue_row: HBoxContainer
var _cue_key := ""
## Luta animada (lances do motor encenados) e onde ela está na lista de lances.
var _stage: RoundTV
var _tv_tag: Label
var _recap_take := -1
var _recap_pause := false
var _recap_pause_button: Button
var _recap_caption: VBoxContainer
var _recap_marks: Array[ProgressBar] = []
var _stage_holder: MarginContainer
var _view3d: FightView3D
var _desk: Desk
var _desk_stats: FightHud.StatPanel
## Tela cheia: `_cinema_want` é a escolha de quem assiste, `_cinema` é o que está na tela agora
## (o intervalo de quem comanda um atleta e o resultado voltam aos painéis).
var _cinema := false
var _cinema_want := false
var _theater: Theater
var _next_left := 0.0
var _next_button: Button
var _desk_paused := false
var _bi := 0
var _cue_i := 0
var _skip := false
## Abas embaixo do palco e os números ao vivo: `_base` soma os rounds que já acabaram e
## `_live` é o round atual até o último lance mostrado (o motor corre o round inteiro antes).
var _tab := "lances"
var _tabs_holder: MarginContainer
var _scope := "luta"
var _num_box: VBoxContainer
var _num_panel: FightHud.StatPanel
var _floor_map: FightHud.FloorMap
var _reserves: Array[FightHud.StatRow] = []
var _score_box: VBoxContainer
var _lean_bar: FightHud.DuelBar
var _lean_lbl: Label
var _live_card: FightHud.LiveCard
var _base: Array = [{}, {}]
var _live: Array = [{}, {}]
## Esqueleto: em pé é uma coluna só; deitado, placar e palco à esquerda e o resto numa coluna.
var _body: VBoxContainer
var _split: HBoxContainer
var _side_col: VBoxContainer
var _land := false
var _laid := false
## Revelação dos cartões na decisão (um juiz por vez).
var _reveal: Tween
var _reveal_nodes: Array = []
var _after_reveal := Callable()


func world() -> GameWorld:
	return _exhibition if _exhibition != null else GameManager.world


func setup(p: Dictionary) -> void:
	super.setup(p)
	_exhibition = p.get("exhibition")
	_preview_mode = String(p.get("view", "2d"))
	show_nav = false
	screen_title = "Luta"
	intro_enabled = false
	_speed = AppSettings.fight_speed
	_cinema_want = AppSettings.fight_theater
	# O que estava para salvar vai para o arquivo agora, para a gravação não cair no meio da luta.
	if _exhibition == null:
		GameManager.flush()


func _ready() -> void:
	var w := world()
	_body = get_node("Body")
	_b = w.bout(int(params["bout"]))
	var ev := w.event(_b.event_id)
	screen_title = RealOrgs.title_of(w, ev)
	screen_subtitle = "%s vs %s" % [w.fighter(_b.a).short_name(), w.fighter(_b.b).short_name()]
	_spectator = bool(params.get("spectator", false))
	_side = -1 if _spectator else (0 if w.is_user_fighter(w.fighter(_b.a)) else 1)
	if _exhibition != null and params.get("coach",-1) in [0,1]:
		_side = int(params.coach)
		_spectator = false
	if _side>=0 and Playbook.valid(params.get("book",{}),false):
		_book = params.book
	_base = [FightHud.blank(), FightHud.blank()]
	_live = [FightHud.blank(), FightHud.blank()]
	_build_board(w)
	if _b.status != "feita" and (_exhibition != null or not AppSettings.no_rigs):
		_build_stage(w)
		if PC.enabled():
			_desk = Desk.new()
			_desk.action.connect(_desk_action)
			_desk_stats = FightHud.StatPanel.new(["sig", "accuracy", "kd", "td", "sub_att", "ctrl"], 118)
			_desk_stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_desk_stats.alignment = BoxContainer.ALIGNMENT_CENTER
			show_top = false
			UIManager.refresh_chrome()
	_build_tabs()
	_layout()
	if _b.status == "feita":
		_state = "done"
		_board_done()
		# `fresh`: a luta acabou de ser simulada a pedido (o resultado ainda é novidade).
		_show_result(bool(params.get("fresh", false)))
		return
	_champ_before = _holder(w, _b)
	# A torcida da casa: ginásio pequeno, arena ou noite grande (1.56.0).
	_booth.setup(w, _b)
	Sfx.crowd_start(_booth.audience([0.55, 0.9, 1.12][clampi(FightStage2D.production_for(w, ev), 0, 2)]))
	_plan = (params.get("plan", {}) as Dictionary).duplicate()
	if _exhibition == null:
		_e = Career.engine_for(w, _b, true)
	else:
		_e = Exhibition.engine(w, _b)
		if params.get("distance_duel", false):
			Duel.prepare(_e)
	if _side >= 0:
		# A toalha do seu córner é sua: o motor não joga sozinho.
		_e.own_towel[_side] = true
	if _side >= 0:
		if not _book.is_empty():
			_decision = Playbook.choose(_book,[],_side,1.,false)
			_plan = Playbook.mma_plan(_e.plans[_side] if _plan.is_empty() else _plan,_decision.action)
		if not _plan.is_empty():
			_e.set_plan(_side, _plan)
		else:
			_plan = (_e.plans[_side] as Dictionary).duplicate()
	_play_side = clampi(int(params.get("control", -1)), -1, 1) if _stage_holder != null else -1
	_start_round()


var _suspended := false
var _resume_motion := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and not _suspended:
		_suspended = true
		_resume_motion = is_instance_valid(_stage) and _stage.is_processing()
		if _resume_motion:
			_stage.set_process(false)
			_stage.ring_voice.pause(true)
			if is_instance_valid(_view3d):
				_view3d.play_motion(false)
	elif what == NOTIFICATION_APPLICATION_RESUMED and _suspended:
		_suspended = false
		if _resume_motion and is_instance_valid(_stage) and not _desk_paused and not _paused:
			_stage.set_process(true)
			_stage.ring_voice.pause(false)
			if is_instance_valid(_view3d):
				_view3d.play_motion(true)
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if _pad != null and is_inside_tree() and is_visible_in_tree():
			_pad.clear_input()
			if not _desk_paused and not UIManager.has_modal():
				_control_menu()


func on_hide() -> void:
	if _pad != null:
		_pad.clear_input()
		_hold(true)
	_rest_cinema()


func _exit_tree() -> void:
	_rest_cinema()


## Sair da tela devolve o aparelho e o quadro dos menus ao normal.
func _rest_cinema() -> void:
	Theater.lie_down(false)
	if _cinema:
		Theater.spread(_body, false)


func on_show() -> void:
	super.on_show()
	_sync_cinema()
	if _pad != null and _desk_paused and not UIManager.has_modal():
		_control_menu()


## Voltar do Android e Esc saem da tela cheia antes de sair da luta.
func editor_back() -> bool:
	if _pad != null:
		_control_menu()
		return true
	if not _cinema:
		return false
	_leave_cinema()
	return true


## O palco 2D está na tela (ele toca os sons dos lances); no texto quem toca é a tela.
func _stage_audible() -> bool:
	return _stage != null and _stage_holder != null and _stage_holder.is_visible_in_tree() and _stage.is_visible_in_tree()


## A luta é montada uma vez; girar o aparelho só troca o esqueleto de lugar.
func refresh() -> void:
	if _body != null:
		_layout()


# --- Esqueleto --------------------------------------------------------------------------

func _layout() -> void:
	var land := (UILayout.is_landscape() or _desk != null) and _stage_holder != null
	if not _laid or land != _land:
		# Deitar o aparelho abre a luta inteira; levantar volta aos painéis.
		if _desk == null and _stage_holder != null:
			if land:
				_cinema_want = true
			elif _laid:
				_cinema_want = AppSettings.fight_theater
		_laid = true
		_land = land
		for n: Control in [_board_holder, _stage_holder, _tabs_holder, _scroll_node, _footer_node]:
			if n != null and n.get_parent() != null:
				n.get_parent().remove_child(n)
		if _split != null:
			_split.queue_free()
			_split = null
			_side_col = null
		if land:
			_split = HBoxContainer.new()
			_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_split.add_theme_constant_override(&"separation", 0)
			_body.add_child(_split)
			var left := VBoxContainer.new()
			left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left.add_theme_constant_override(&"separation", 0)
			_split.add_child(left)
			left.add_child(_board_holder)
			left.add_child(_stage_holder)
			if _desk != null:
				left.add_child(_desk_stats)
				left.add_child(_desk)
				_desk_stats.visible = _stage == null
			_side_col = VBoxContainer.new()
			_side_col.add_theme_constant_override(&"separation", 0)
			_split.add_child(_side_col)
			for n: Control in [_tabs_holder, _scroll_node, _footer_node]:
				_side_col.add_child(n)
		else:
			for n: Control in [_board_holder, _stage_holder, _tabs_holder, _scroll_node, _footer_node]:
				if n != null:
					_body.add_child(n)
		fit_content = not land
		_tabs_holder.add_theme_constant_override(&"margin_left", 0 if land else UITokens.GUTTER_DENSE)
		if land:
			_margin_node.add_theme_constant_override(&"margin_left", 0)
			_margin_node.add_theme_constant_override(&"margin_right", UITokens.GUTTER_DENSE)
			_footer_box.custom_minimum_size.x = 0
			_footer_box.size_flags_horizontal = Control.SIZE_FILL
		else:
			_fit_content_width()
	if _side_col != null:
		_side_col.custom_minimum_size.x = clampf(UILayout.viewport.x * 0.32, 448.0, 610.0) if _desk != null else clampf(UILayout.viewport.x * 0.5, 440.0, 680.0)
	if _stage_holder != null:
		_stage_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_stage_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL if _land else Control.SIZE_FILL
		_stage_holder.add_theme_constant_override(&"margin_bottom", UITokens.S2 if _land else 0)
		_size_stage()
	_sync_cinema()


# --- Tela cheia ---------------------------------------------------------------------------

## A luta ocupa a tela enquanto há luta para ver: os rounds, a reprise, o intervalo de quem só
## assiste e a comemoração de quem venceu antes do gongo.
func _cinema_fits() -> bool:
	if _pad != null:
		return true
	if not _cinema_want or _stage == null or _stage_holder == null:
		return false
	match _state:
		"round", "recap":
			return true
		"corner":
			return _spectator
		"done":
			return _cinema and _e != null and not Bout.full_time(_b.result)
	return false


func _sync_cinema() -> void:
	if not _laid or not is_inside_tree():
		return
	var on := _cinema_fits()
	var fresh := on != _cinema
	_cinema = on
	# Só trava deitado quem escolheu a tela cheia no botão. Quem virou o aparelho desvira quando quiser.
	Theater.lie_down(_cinema_want and AppSettings.fight_theater and _state != "done" and _stage != null)
	if on and _theater == null:
		_theater = Theater.new()
		_theater.action.connect(_theater_action)
		add_child(_theater)
	elif not on and _theater != null:
		remove_child(_theater)
		_theater.queue_free()
		_theater = null
		_next_button = null
	if _theater != null:
		_theater.visible = _pad == null
	var body_edge := Theater.spread(_body, on and _pad == null)
	_board_holder.visible = not on
	if _side_col != null:
		_side_col.visible = not on
	_scroll_node.visible = not on
	_tabs_holder.visible = not on and _state == "round"
	if _stage_holder != null:
		_stage_holder.add_theme_constant_override(&"margin_top", 0 if on else UITokens.S2)
		_stage_holder.add_theme_constant_override(&"margin_bottom", UITokens.S2 if _land and not on else 0)
		_stage_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL if _land or on else Control.SIZE_FILL
	if _stage != null:
		_stage.set_theater(on, AppSettings.theater_score and _pad == null, body_edge.position)
	if _pad != null:
		_fit_pad()
	if _desk != null:
		_desk.visible = _state == "round" and not on
	if fresh:
		if _desk == null:
			show_top = not on
			UIManager.refresh_chrome()
		if _state == "round":
			_controls()
	_footer_node.visible = not on and _footer_box.get_child_count() > 0
	if on and _pad == null:
		_theater_buttons()
	_size_stage()


func _set_cinema(on: bool) -> void:
	_cinema_want = on
	AppSettings.fight_theater = on
	AppSettings.save_settings()
	if on and _view_mode == "texto":
		_view_mode = "2d"
		AppSettings.save_settings()
		_mount_view()
	if not on and _desk_paused:
		_hold(false)
	_sync_cinema()


func _leave_cinema() -> void:
	if _state == "done":
		# Só fecha a imagem: a próxima luta continua abrindo do jeito escolhido.
		_cinema_want = false
		_sync_cinema()
		return
	_set_cinema(false)


## A bandeja muda com o momento: luta, reprise, intervalo e fim.
func _theater_buttons() -> void:
	if _theater == null or _pad != null:
		return
	var items: Array = []
	match _state:
		"round":
			items = [["pause", "", I18n.t("Continuar") if _desk_paused else I18n.t("Pausar")],
				["speed", "", "%d×" % int(AppSettings.FIGHT_SPEEDS[clampi(_speed, 0, 2)])],
				["view", "", "2D" if _view3d != null else "3D"],
				["play", "", I18n.t("Lutar")],
				["score", "", "Placar"],
				["skip", "", "Pular"]]
		"recap":
			items = [["recap_pause", "", I18n.t("Continuar") if _recap_pause else I18n.t("Pausar")],
				["recap_skip", "", I18n.t("Pular reprise")]]
	items.append(["exit", "", "Painéis"])
	_theater.set_buttons(items)
	_theater.pin((_state == "round" and _desk_paused) or (_state == "recap" and _recap_pause))
	if _state != "round":
		UIKit.clear(_theater.extra)
		_theater.extra.visible = false
		UIKit.clear(_theater.cue)
	_next_button = null
	if _state == "corner":
		if _next_left <= 0.0:
			_next_left = NEXT_S[clampi(_speed, 0, 2)]
		set_process(true)
		_next_button = UIKit.button("", "PrimaryButton", _start_round)
		_theater.cue.add_child(_next_button)
		_tick_next(0.0)
	elif _state == "done":
		_theater.cue.add_child(UIKit.button("Ver resultado", "PrimaryButton", _leave_cinema))


func _theater_action(command: String) -> void:
	match command:
		"play":
			_control_menu()
		"exit":
			_leave_cinema()
		"recap_pause":
			_pause_recap()
			_theater_buttons()
		"recap_skip":
			_leave_recap()
		"score":
			AppSettings.theater_score = not AppSettings.theater_score
			AppSettings.save_settings()
			_sync_cinema()
		"pause":
			_hold(not _desk_paused)
			_theater_buttons()
		"speed":
			_speed = (_speed + 1) % AppSettings.FIGHT_SPEEDS.size()
			AppSettings.fight_speed = _speed
			AppSettings.save_settings()
			_theater_buttons()
		"view":
			_view_mode = "2d" if _view3d != null else "octagon3d"
			AppSettings.save_settings()
			_mount_view()
			if _desk_paused:
				_hold(true)
		"skip":
			_advance_broadcast()


## Enquanto o relógio espera pela apresentação, pular começa o round.
## Depois do sino preserva o atalho de simular o restante do round.
func _advance_broadcast() -> void:
	_hold(false)
	if _stage != null and _stage.holding():
		_stage.skip_intro()
		return
	_clock = 99999.0
	_skip = true


## Para e solta a luta inteira: relógio, palco e câmera.
func _hold(on: bool) -> void:
	_desk_paused = on
	if _stage != null:
		_stage.set_process(not on)
		_stage.ring_voice.pause(on)
	if _view3d != null:
		_view3d.play_motion(not on)
	if _desk != null:
		_sync_desk()


## Contagem do intervalo de quem só assiste.
func _tick_next(delta: float) -> void:
	if not is_instance_valid(_next_button):
		return
	_next_left -= delta
	_next_button.text = "%s  ·  %d" % [(I18n.t("%dº round") % (_e.round_no + 1)).to_upper(), maxi(1, ceili(_next_left))]
	if _next_left <= 0.0:
		_start_round()


## Em pé, o palco encolhe quando a luta acaba: o resultado precisa do espaço.
func _stage_h() -> float:
	if _cinema:
		return 0.0
	if _land:
		return 220.0
	var h := FightStage2D.stage_height()
	if _state == "recap":
		return clampf(UILayout.viewport.y - 650.0, 280.0, h)
	if _state == "round":
		# Reserva lugar para ler o lance mais recente ou o quadro de alvos.
		var free := UILayout.viewport.y - (698.0 if _tab == "lances" else 936.0)
		return maxf(272, minf(h if _tab == "lances" else h * 0.70, free))
	return h * (0.6 if _state == "done" else 0.5)


func _size_stage(animate: bool = false) -> void:
	var h := _stage_h()
	for n: Control in [_view3d if _view3d != null else _stage]:
		if n == null:
			continue
		if animate and Anim.on() and n.custom_minimum_size.y > h:
			var tw := n.create_tween()
			tw.tween_property(n, "custom_minimum_size:y", h, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			n.custom_minimum_size.y = h


# --- Placar fixo ------------------------------------------------------------------------

func _build_board(w: GameWorld) -> void:
	_board = PanelContainer.new()
	_board.theme_type_variation = "Card"
	var v := UIKit.vbox(UITokens.S1)
	v.add_child(_broadcast_strip(w))
	var top := UIKit.hbox(UITokens.S2)
	_board_matchup = top
	for i in 2:
		var f := w.fighter(_b.a if i == 0 else _b.b)
		var side := UIKit.hbox(8)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bar := ColorRect.new()
		bar.color = FightHud.corner_color(i)
		bar.custom_minimum_size = Vector2(5, 52)
		var p := FightKit.portrait(w, f, 52)
		var tv := UIKit.vbox(-2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var n := UIKit.label(f.last.to_upper() if not f.last.is_empty() else f.short_name(), "H3")
		n.add_theme_font_override(&"font", BrandLogo.font(800, 78))
		# Nome de gente não se traduz ("Cruz", "Marco", "Mercado" também são palavras do jogo).
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var rk := w.rank_text(f)
		var sub := UIKit.label("Sua equipe" if i == _side else ("%s · %s" % [rk, f.record_text()] if rk != "Sem ranking" else f.record_text()), "Meta")
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if i == _side:
			sub.add_theme_color_override(&"font_color", UIColors.GOLD)
		tv.add_child(n)
		tv.add_child(sub)
		if i == 0:
			side.add_child(bar)
			side.add_child(p)
			side.add_child(tv)
		else:
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			side.add_child(tv)
			side.add_child(p)
			side.add_child(bar)
		top.add_child(side)
		if i == 0:
			var mid := UIKit.vbox(-4)
			mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var clock_box := PanelContainer.new()
			var cb := StyleBoxFlat.new()
			cb.bg_color = Color("#000000")
			cb.content_margin_left = 14
			cb.content_margin_right = 14
			cb.content_margin_top = 6
			cb.content_margin_bottom = 8
			clock_box.add_theme_stylebox_override(&"panel", cb)
			clock_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			clock_box.add_child(mid)
			_round_lbl = UIKit.label("R1", "Caps")
			_round_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mid.add_child(_round_lbl)
			_clock_lbl = UIKit.label("5:00", "Stat")
			_clock_lbl.add_theme_font_override(&"font", DataTable.tabular_font())
			_clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mid.add_child(_clock_lbl)
			_pips = FightHud.Pips.new()
			_pips.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_pips.set_round(1, _b.rounds)
			mid.add_child(UIKit.margin(_pips, 0, 4, 0, 0))
			top.add_child(clock_box)
	v.add_child(top)
	# Fôlego e dano: uma linha para cada, com o rótulo no meio (vermelho à esquerda, azul à direita).
	var bars := UIKit.vbox(0)
	_bars = [[null, null], [null, null]]
	var defs := [[I18n.t("Fôlego"), UIColors.GREEN, 10, 100.0], [I18n.t("Danos +"), UIColors.RED, 10, 0.0]]
	for k in defs.size():
		var row := UIKit.hbox(UITokens.S2)
		for i in 2:
			var pb := UIKit.bar(float(defs[k][3]), 100.0, defs[k][1], int(defs[k][2]))
			pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if i == 1:
				pb.fill_mode = ProgressBar.FILL_END_TO_BEGIN
			var number := UIKit.label("", "Meta")
			number.add_theme_font_override(&"font", DataTable.tabular_font())
			number.custom_minimum_size.x = 56
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			_bars[i][k] = pb
			_bar_numbers[i][k] = number
			_set_meter(i, k, float(defs[k][3]))
			row.add_child(number if i == 0 else pb)
			row.add_child(pb if i == 0 else number)
			if i == 0:
				var cap := UIKit.label(String(defs[k][0]), "Caps")
				cap.custom_minimum_size.x = 92
				cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				row.add_child(cap)
		bars.add_child(row)
	var tap := Button.new()
	tap.theme_type_variation = "RowOverlay"
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.tooltip_text = I18n.t("Mapa de danos")
	var track := PanelContainer.new()
	track.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	track.add_child(bars)
	track.add_child(tap)
	_bars_box = track
	tap.pressed.connect(_open_damage)
	v.add_child(track)
	_mini = FightHud.MiniLine.new()
	_mini.set_stats(_base[0], _base[1])
	v.add_child(_mini)
	_pos_lbl = UIKit.label("Em pé, no centro", "Meta")
	_pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pos_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(_pos_lbl)
	_board.add_child(v)
	# Placar de transmissão chapado, como o da TV do UFC: preto liso, o corner só no filete de
	# cada ponta (sem brilho de cor), e uma linha vermelha embaixo da faixa da noite.
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color("#141414")
	flat.border_color = Color("#2A2A2A")
	flat.border_width_bottom = 1
	flat.content_margin_left = 12
	flat.content_margin_right = 12
	flat.content_margin_top = 10
	flat.content_margin_bottom = 10
	_board.add_theme_stylebox_override(&"panel", flat)
	_board_holder = UIKit.margin(_board, UITokens.GUTTER_DENSE, UITokens.S2, UITokens.GUTTER_DENSE, 0)


## Faixa de cima do placar, como na transmissão: o logo da casa (oficial no UFC), o nome da
## noite e a luta (cinturão, categoria, rounds) e a etiqueta AO VIVO.
func _broadcast_strip(w: GameWorld) -> Control:
	var ev := w.event(_b.event_id)
	var h := UIKit.hbox(8)
	if ev != null:
		var ident := Promotions.identity(w, ev)
		var tex := OrgMarks.logo(ident, true)
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(16.0 * OrgMarks.aspect(tex), 16.0)
			h.add_child(tr)
		else:
			h.add_child(OrgBadge.make(ident, 18.0))
	var what := "%s · %s" % [OrgMarks.short_event_name(Promotions.identity(w, ev), RealOrgs.title_of(w, ev, false)) if ev != null else "", ("Cinturão " + Matchmaker.division_short(_b.division)) if _b.title else Matchmaker.division_short(_b.division)]
	var l := UIKit.label(what.to_upper(), "Caps")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_color_override(&"font_color", OrgMarks.UFC_GOLD if _b.title else UIColors.MUTED)
	h.add_child(l)
	var live := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = OrgMarks.UFC_RED
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	live.add_theme_stylebox_override(&"panel", sb)
	var ll := UIKit.label(I18n.t("AO VIVO") if _b.status != "feita" else I18n.t("REPRISE"), "Caps")
	ll.add_theme_color_override(&"font_color", Color.WHITE)
	_tv_tag = ll
	live.add_child(ll)
	h.add_child(live)
	var crew := RealOrgs.crew(w, ev)
	if crew != "":
		var strip := UIKit.vbox(0)
		strip.add_child(h)
		strip.add_child(UIKit.fit_font(UIKit.label(crew, "Caps"), 16))
		return strip
	return h


## Luta que já acabou sem passar na tela (simulada): o placar mostra onde ela terminou, sem as
## barras de fôlego e dano de uma luta que ninguém viu.
func _board_done() -> void:
	var r := _b.result
	var finish := not Bout.full_time(r)
	var last := int(r.get("round", 1)) if finish else _b.rounds
	_round_lbl.text = "Fim · R%d" % last
	_clock_lbl.text = Fmt.clock(maxf(0.0, FightEngine.ROUND_S - float(r.get("time", 0.0)))) if finish else "0:00"
	_pips.set_round(last, _b.rounds, true)
	_bars_box.visible = false
	_pos_lbl.text = "Luta encerrada"
	var st: Array = r.get("stats", [])
	if st.size() == 2:
		_mini.set_stats(st[0], st[1])
	else:
		_mini.visible = false


func _build_stage(_w: GameWorld) -> void:
	_stage_holder = MarginContainer.new()
	# Em pé o palco vai de ponta a ponta, como a imagem da transmissão.
	_stage_holder.add_theme_constant_override(&"margin_left", 0)
	_stage_holder.add_theme_constant_override(&"margin_right", 0)
	_stage_holder.add_theme_constant_override(&"margin_top", UITokens.S2)
	_mount_view()


func _impact_feedback(beat: Dictionary, blocked: bool) -> void:
	if _pad != null and _state == "round" and not _desk_paused and not _paused and not UIManager.has_modal():
		_pad.contact_feedback(beat,blocked)


func _prepare_stage(w: GameWorld) -> void:
	_stage = RoundTV.new()
	_stage.impact_shown.connect(_impact_feedback)
	_stage.setup(w, w.fighter(_b.a), w.fighter(_b.b))
	_stage.set_weigh(_b.weigh if _b.status == "feita" or _exhibition != null else Career.weigh_in(w, _b))
	# Quem provocou na coletiva chega à encarada mais perto e sem tocar as luvas.
	_stage.heated = Press.done(_b) and String(_b.press.get("k", "")) == "provocar"
	var ev0 := w.event(_b.event_id)
	_stage.set_event(w, ev0)
	# A atração principal da exibição recebe o portal completo.
	# Não muda o nível de evento usado por contrato, bolsa ou regras.
	if _exhibition != null and _b.main_event:
		_stage.production = 2
	# 1.73: a caminhada até o octógono nas lutas que merecem: card principal, cinturão e a luta de
	# quem joga (nas preliminares dos outros ela cansaria).
	_stage.walkout = (_b.title or _b.interim or _b.belt != "" or not _spectator
		or Card.slot(w, ev0, _b) != "prelim")
	# Placar da transmissão (o palco só desenha nas noites com marca oficial).
	var fa := w.fighter(_b.a)
	var fb := w.fighter(_b.b)
	var title := ""
	if _b.lg == "vfl:f":
		title = ("Final da %s · %s" % [Leagues.short_of("vfl"), Matchmaker.division_name(_b.division)]).to_upper()
	elif _b.lg == "zen:t":
		title = ("Cinturão %s · %s" % [Matchmaker.division_name(_b.division), Leagues.short_of("zen")]).to_upper()
	elif _b.title:
		title = ("Cinturão %s do %s" % [Matchmaker.division_name(_b.division), Promotions.top_short()]).to_upper()
	elif _b.belt != "":
		title = ("Cinturão %s · %s" % [Matchmaker.division_name(_b.division), Promotions.circuit_name(_b.belt)]).to_upper()
	elif _b.main_event:
		title = ("Luta principal · %s" % Matchmaker.division_name(_b.division)).to_upper()
	_stage.set_scorebug({"a": (fa.last if fa.last != "" else fa.short_name()).to_upper(), "b": (fb.last if fb.last != "" else fb.short_name()).to_upper(),
		"ta": RosterKit.rank_tag(w, fa).trim_prefix("#"), "tb": RosterKit.rank_tag(w, fb).trim_prefix("#"), "title": title, "rounds": _b.rounds})
	# Faixa da luta na apresentação (TvGfx.bumper): que luta é, a categoria, os rounds e o cinturão.
	if ev0 != null:
		_stage.bout_info = {"event": RealOrgs.title_of(w, ev0, false), "city": ev0.city, "venue": Promotions.venue(w, ev0), "ppv": ev0.ppv,
			"slot": Card.slot_name(Card.slot(w, ev0, _b)), "div": Matchmaker.division_name(_b.division),
			"rounds": _b.rounds, "title": _b.title or _b.interim or _b.belt != "" or _b.lg in ["zen:t", "vfl:f"]}



func _build_tabs() -> void:
	var seg := UIKit.segment(TABS, _tab, func(k: String): _set_tab(k))
	_tabs_holder = UIKit.margin(seg, UITokens.GUTTER_DENSE, UITokens.S2, UITokens.GUTTER_DENSE, 0)
	_tabs_holder.visible = false


## Uma única fila de poses para as duas câmeras. Ao trocar entre elas, inclusive
## no meio de uma queda, preserva os apoios, o dano, o replay e os lances pendentes.
func _mount_view() -> void:
	if _stage_holder == null:
		return
	var spatial := _view_mode == "octagon3d"
	var text_only := _view_mode == "texto"
	if _view3d != null and not spatial:
		_view3d.release()
		_stage_holder.remove_child(_view3d)
		_view3d.queue_free()
		_view3d = null
	if text_only:
		if _stage != null:
			if _stage.get_parent() != null:
				_stage_holder.remove_child(_stage)
			_stage.queue_free()
			_stage = null
	else:
		var fresh := _stage == null
		if fresh:
			_prepare_stage(world())
		if spatial and _view3d == null:
			if _stage.get_parent() != null:
				_stage_holder.remove_child(_stage)
			_view3d = FightView3D.new()
			_view3d.setup(_stage, _stage._org, _stage.logo)
			_stage_holder.add_child(_view3d)
		elif not spatial and _stage.get_parent() == null:
			_stage_holder.add_child(_stage)
		if fresh and _e != null:
			if _clock > 0.0:
				_stage.walkout = false
				_stage.skip()
			_stage.set_clock(_e.round_no, _clock_lbl.text)
			if _bi > 0 and int(_e.beats[_bi-1].r) == _e.round_no:
				_stage.add_beat(_e.beats[_bi-1])
			for i in range(_bi,_cue_i):
				_stage.add_beat(_e.beats[i])
	_stage_holder.visible = not text_only
	if _desk != null:
		_desk_stats.visible = text_only
		if text_only:
			_cinema_want = false
			_refresh_live()
		_sync_desk()
	if _board_matchup != null:
		_board_matchup.visible = _stage == null or _stage.broadcast_profile() == "neutral"
	_size_stage()
	_sync_cinema()


func _feed_stage() -> void:
	if _e == null:
		return
	var before := _bi
	if _stage != null:
		_stage.time_scale = 1.0 if _pad != null else AppSettings.FIGHT_MOTION[clampi(_speed, 0, 2)]
	# A preparação usa o espaço anterior ao lance. O mapa, as reservas
	# e a narração continuam presos ao relógio oficial. No intervalo
	# uma avaliação médica pode ter chegado diretamente ao palco.
	_cue_i = maxi(_cue_i, _bi)
	while _cue_i < _e.beats.size():
		var next: Dictionary = _e.beats[_cue_i]
		if float(next.get("cue", next.t)) > _clock:
			break
		if _stage != null:
			_stage.add_beat(next)
		_cue_i += 1
	while _bi < _e.beats.size() and float((_e.beats[_bi] as Dictionary)["t"]) <= _clock:
		var beat: Dictionary = _e.beats[_bi]
		if is_instance_valid(_floor_map):
			_floor_map.receive(beat)
		_live_damage = beat["damage"]
		for i in 2:
			_set_meter(i, 1, FightDamage.overall(_live_damage[i]))
		_bi += 1
	if before != _bi and _tab == "numeros" and _state == "round":
		_show_reserves()
	if _skip:
		_skip = false
		if _stage != null:
			_stage.skip()


## Só mostra as ações já entregues à transmissão. O motor calcula o lance seguinte antes.
func _open_damage() -> void:
	if _paused:
		return
	if _state == "done":
		DamageMap.show_report(world(), _b, _b.result["damage"])
		return
	var live := _state == "round"
	var rounds := _e.round_damage.slice(0, _e.round_no - 1) if live else _e.round_damage.duplicate()
	if live and not _live_damage.is_empty():
		rounds.append(_live_damage)
	if rounds.is_empty():
		return
	_paused = true
	if _view3d != null:
		_view3d.play_motion(false)
	var playing := _stage != null and _stage.is_processing()
	if _stage != null:
		_stage.set_process(false)
		_stage.ring_voice.pause(true)
	var modal := DamageMap.show_report(world(), _b, rounds, live)
	modal.tree_exited.connect(func():
		_paused = false
		if is_instance_valid(_view3d):
			_view3d.play_motion(playing)
		if is_instance_valid(_stage):
			_stage.set_process(playing)
			_stage.ring_voice.pause(not playing), CONNECT_ONE_SHOT)


func _toggle_view() -> void:
	var i := AppSettings.FIGHT_VIEWS.find(_view_mode)
	_view_mode = AppSettings.FIGHT_VIEWS[(i + 1) % AppSettings.FIGHT_VIEWS.size()]
	AppSettings.save_settings()
	if _stage_holder != null:
		_mount_view()
	if _state == "round":
		_controls()


func _set_meter(side: int, metric: int, value: float) -> void:
	var number: Label = _bar_numbers[side][metric]
	var amount := clampi(roundi(value), 0, 100)
	var meter: ProgressBar = _bars[side][metric]
	if not number.text.is_empty() and int(meter.value) == amount:
		return
	meter.value = amount
	number.text = "%d%%" % amount if metric == 0 else str(amount)
	var alert := amount <= 25 if metric == 0 else amount >= 65
	number.add_theme_color_override(&"font_color", UIColors.RED if alert else UIColors.TEXT)


func _update_board(ev: Dictionary) -> void:
	var st: Array = ev.get("st", [1.0, 1.0])
	if _stage != null:
		_stage.stamina = [float(st[0]), float(st[1])]
	for i in 2:
		_set_meter(i, 0, float(st[i]) * 100.0)
	var pos := String(ev.get("pos", "solto"))
	var ctx := "pe"
	if pos.begins_with("chao:") and _side >= 0:
		ctx = "cima" if int(pos.split(":")[2]) == _side else "baixo"
	if ctx != _ctx:
		_ctx = ctx
		_fill_shouts()
	if pos.begins_with("chao:"):
		var parts := pos.split(":")
		var tp := int(parts[2])
		var w := world()
		var who := w.fighter(_b.a if tp == 0 else _b.b).short_name()
		_pos_lbl.text = "No chão: %s por cima (%s)" % [who, String(FightEngine.GPOS_NAME.get(parts[1], parts[1]))]
	elif pos == "clinch":
		_pos_lbl.text = "No clinch"
	else:
		_pos_lbl.text = "Em pé"


## Números ao vivo: a linha do placar (luta inteira) e a aba aberta.
func _refresh_live() -> void:
	var tot := [FightHud.sum([_base[0], _live[0]]), FightHud.sum([_base[1], _live[1]])]
	_mini.set_stats(tot[0], tot[1])
	if _desk_stats != null and _desk_stats.visible:
		_desk_stats.set_stats(tot[0], tot[1])
	if _state != "round" or _num_box == null:
		return
	if _tab == "numeros" and _num_panel != null:
		_floor_map.visible = _scope == "mapa"
		_num_panel.visible = _scope != "mapa"
		if _scope == "mapa":
			return
		if _scope == "luta":
			_num_panel.set_stats(tot[0], tot[1])
		else:
			_num_panel.set_stats(_live[0], _live[1])
	elif _tab == "placar" and _lean_bar != null:
		var w := world()
		var whole := _e.whole_fight()
		var data := tot if whole else _live
		if not whole:
			_live_card.set_stats(_live[0], _live[1])
		_lean_bar.set_values(FightHud.weight(data[0]), FightHud.weight(data[1]))
		_lean_lbl.text = FightHud.lean_text(data[0], data[1], w.fighter(_b.a).short_name(), w.fighter(_b.b).short_name(), whole)


func _set_tab(k: String) -> void:
	_tab = k
	_size_stage()
	if _feed != null:
		_feed.visible = k == "lances"
	if _num_box != null:
		_num_box.visible = k == "numeros"
	if _score_box != null:
		_score_box.visible = k == "placar"
	_refresh_live()
	if k == "numeros":
		_show_reserves()
	var sc := scroll()
	if k == "lances":
		# O jogador pode pular o round no mesmo quadro. O intervalo já tem outra rolagem.
		(func():
			if is_instance_valid(sc) and _state == "round" and _tab == "lances":
				sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)).call_deferred()
	else:
		sc.scroll_vertical = 0


# --- Round ao vivo ----------------------------------------------------------------------

func _start_round() -> void:
	if _stage != null:
		_stage.reset_round()
	_state = "round"
	_clap_done = false
	# Na vista em texto o palco não toca o sino; a tela toca.
	if not _stage_audible() and _e.round_no >= 1:
		Sfx.play("sino_round", -6.0)
	# O round corre aos poucos, junto com o relógio: o grito do corner vale dali em diante.
	_events = _e.begin_round()
	_live_damage = _e.damage_snapshot()
	_shown = 0
	_clock = 0.0
	_calls = 0
	_last_call = -60.0
	_round_lbl.text = "R%d de %d" % [_e.round_no, _e.rounds]
	_pips.set_round(_e.round_no, _e.rounds)
	var prev: Array = [[], []]
	for r in _e.round_stats.size() - 1:
		for i in 2:
			(prev[i] as Array).append(_e.round_stats[r][i])
	_base = [FightHud.sum(prev[0]), FightHud.sum(prev[1])]
	_live = [FightHud.blank(), FightHud.blank()]
	var c := reset()
	_feed = UIKit.vbox(UITokens.S1)
	c.add_child(_feed)
	_build_numbers(c)
	_build_score(c)
	_tabs_holder.visible = true
	_set_tab(_tab)
	_ctx = "pe"
	_mini.visible = false
	_pos_lbl.visible = false
	_controls()
	_sync_cinema()
	_size_stage(true)
	_clock_lbl.text = Fmt.clock(FightEngine.ROUND_S)
	if _play_side >= 0:
		_set_control(_play_side)
	_feed_stage()
	set_process(true)


## Aba "Números": a comparação completa, da luta inteira ou só do round que está correndo.
func _build_numbers(c: Container) -> void:
	_num_box = UIKit.vbox(UITokens.S2)
	_num_box.add_child(UIKit.segment([["luta", "Luta inteira"], ["round", "%dº round" % _e.round_no], ["mapa", I18n.t("Mapa")]], _scope, func(k: String):
		_scope = k
		_refresh_live()))
	var w := world()
	_floor_map = FightHud.FloorMap.new([w.fighter(_b.a).short_name(), w.fighter(_b.b).short_name()], _e.ring)
	_floor_map.visible = _scope == "mapa"
	_num_box.add_child(_floor_map)
	_num_panel = FightHud.StatPanel.new([], 96)
	_num_box.add_child(_num_panel)
	_num_box.add_child(UIKit.label(I18n.t("Reserva muscular agora"), "H3"))
	_reserves = [FightHud.StatRow.new("guard_reserve", I18n.t("Guarda"), 72),
		FightHud.StatRow.new("grip_reserve", I18n.t("Pegada"), 72)]
	for row in _reserves:
		_num_box.add_child(row)
	_num_box.add_child(UIKit.label(I18n.t("Bloqueios cansam a guarda. O clinch e o chão cansam a pegada. A distância ajuda a recuperar as duas."), "Meta", true))
	c.add_child(_num_box)


## Valor instantâneo do último lance exibido, mesmo na aba de totais.
func _show_reserves() -> void:
	if _reserves.is_empty():
		return
	var beat: Dictionary = _e.beats[_bi - 1] if _bi > 0 else {}
	for row in _reserves:
		var loads: Array = beat.get("load" if row.key == "guard_reserve" else "grip_load", [0.0, 0.0])
		row.set_stats({row.key: 100.0 * (1.0 - float(loads[0]))}, {row.key: 100.0 * (1.0 - float(loads[1]))})


## Aba "Placar": os rounds fechados pela conta da transmissão e quem leva o round de agora.
func _build_score(c: Container) -> void:
	var w := world()
	_score_box = UIKit.vbox(UITokens.S2)
	if _e.whole_fight():
		_score_box.add_child(FightHud.legend(w.fighter(_b.a).short_name(), w.fighter(_b.b).short_name()))
	else:
		var closed := FightHud.broadcast_cards(_e.round_stats, _e.round_no - 1)
		_live_card = FightHud.LiveCard.new([w.fighter(_b.a).short_name(), w.fighter(_b.b).short_name()], closed, _e.rounds)
		_score_box.add_child(_live_card)
	_lean_lbl = UIKit.label("Round ainda sem dono", "H3")
	_lean_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_box.add_child(_lean_lbl)
	_lean_bar = FightHud.DuelBar.new(8)
	_score_box.add_child(_lean_bar)
	var note := "Estimativa da transmissão. Cada juiz avalia a luta inteira." if _e.whole_fight() else "Placar não oficial. Em destaque, a estimativa do round em curso."
	_score_box.add_child(UIKit.label(I18n.t(note), "Meta", true))
	c.add_child(_score_box)


func _controls() -> void:
	var foot := footer()
	UIKit.clear(foot)
	_shout_row = null
	_cue_row = null
	if _theater != null:
		UIKit.clear(_theater.extra)
		UIKit.clear(_theater.cue)
	if _pad != null:
		return
	if _side >= 0:
		# O corner grita e o lutador muda o jeito de lutar dali em diante.
		_cue_row = UIKit.hbox(UITokens.S1)
		_cue_row.visible = false
		_cue_key = ""
		foot.add_child(_cue_row)
		_shout_row = UIKit.hbox(UITokens.S1)
		_shout_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(_shout_row)
		_fill_shouts()
		if _theater != null:
			# O corner continua valendo: os gritos na bandeja, a janela e a toalha sempre à vista.
			_cue_row.reparent(_theater.cue, false)
			_shout_row.reparent(_theater.extra, false)
			_theater.extra.visible = true
	if _desk != null:
		_sync_desk()
		var commands := UIKit.hbox(UITokens.S2)
		for button: Button in [UIKit.button(I18n.t("Lutar"), "PrimaryButton", _control_menu), UIKit.button("Pular", "GhostButton", _desk_action.bind("skip"))]:
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			commands.add_child(button)
		foot.add_child(commands)
		return
	if _stage_holder != null:
		var modes: Array = []
		for i in AppSettings.FIGHT_VIEWS.size():
			modes.append([AppSettings.FIGHT_VIEWS[i], AppSettings.FIGHT_VIEW_NAMES[i]])
		var views := UIKit.hbox(UITokens.S2)
		var picker := UIKit.segment(modes,_view_mode,func(k: String):
			if _view_mode != k:
				_view_mode = k
				AppSettings.save_settings()
				_mount_view()
				(func():
					if _state == "round":
						_controls()).call_deferred())
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		views.add_child(picker)
		views.add_child(UIKit.button(I18n.t("Lutar"), "PrimaryButton", _control_menu))
		if _stage != null:
			views.add_child(UIKit.button("Tela cheia", "GhostButton", _set_cinema.bind(true)))
		foot.add_child(views)
	var row := UIKit.hbox(UITokens.S2)
	var items: Array = []
	for i in AppSettings.FIGHT_SPEED_NAMES.size():
		items.append([str(i), AppSettings.FIGHT_SPEED_NAMES[i]])
	var seg := UIKit.segment(items, str(_speed), func(k: String):
		_speed = int(k)
		AppSettings.fight_speed = _speed
		AppSettings.save_settings())
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(seg)
	row.add_child(UIKit.button("Pular", "GhostButton", _advance_broadcast))
	foot.add_child(row)


# --- Controle direto ---------------------------------------------------------------------

func _fit_pad() -> void:
	if _pad != null:
		_stage_holder.add_theme_constant_override(&"margin_top", ceili(_pad.header_height()))
		_stage_holder.add_theme_constant_override(&"margin_bottom", ceili(_pad.tray_height()))


func _control_menu() -> void:
	if _state != "round" or _paused or UIManager.has_modal() or _e == null:
		return
	if not _e.round_live:
		_hold(false)
		return
	var keep_pause := _desk_paused and _pad == null
	if _pad != null:
		_pad.clear_input()
	_hold(true)
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 524
	v.add_child(UIKit.label(I18n.t("Controle da luta"), "H2"))
	var choose := func(i: int):
		UIManager.close_modal()
		_set_control(i)
		_hold(false)
	# Confirmar a pausa com Enter ou A retoma o mesmo atleta, inclusive no azul.
	var preferred := _play_side if _play_side >= 0 else _side
	for i: int in ([1, 0] if preferred == 1 else [0, 1]):
		var name_txt := _e.f[i].short_name()
		var who := I18n.t("Continuar com %s") if i == _play_side else I18n.t("Lutar com %s")
		var line := UIKit.hbox(UITokens.S1)
		var mark := ColorRect.new()
		mark.color = FightHud.corner_color(i)
		mark.custom_minimum_size.x = 7
		line.add_child(mark)
		var button := UIKit.button(who % name_txt, "InkButton", choose.bind(i))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(button)
		v.add_child(line)
	if _pad != null:
		var read := I18n.t("Treinador") if _side >= 0 else I18n.t("Assistir")
		v.add_child(UIKit.button(read, "GhostButton", choose.bind(-1)))
		v.add_child(UIKit.button(I18n.t("Simular o resto do round"), "GhostButton", func():
			choose.call(-1)
			_clock = 99999.0
			_skip = true))
		if _exhibition != null:
			v.add_child(UIKit.button(I18n.t("Sair da exibição"), "GhostButton", func():
				UIManager.close_modal()
				UIManager.back()))
	else:
		v.add_child(UIKit.button(I18n.t("Voltar"), "GhostButton", UIManager.close_modal))
	if _pad != null and _pad.uses_gamepad():
		v.add_child(UIKit.label(I18n.t("X Y A B  Ações     LB + botão  Segunda fileira"), "Small", true))
		v.add_child(UIKit.label(I18n.t("RB  Defender     RT  Esquiva     R3  Sprawl     L3  Base     LT  Mais"), "Small", true))
		v.add_child(UIKit.label(I18n.t("LB + RT  Checar     Back  Câmera     Start  Pausa"), "Small", true))
	elif not DisplayServer.is_touchscreen_available():
		v.add_child(UIKit.label(I18n.t("WASD  Mover     Q  Defender     E  Esquivar     T  Sprawl     R  Base"), "Small", true))
		v.add_child(UIKit.label(I18n.t("Y U I O  e  H J K L  Ações da posição atual"), "Small", true))
		v.add_child(UIKit.label(I18n.t("G  Checar     F  Mais golpes     V  Câmera     Espaço  Pausa"), "Small", true))
	v.add_child(UIKit.label(I18n.t("Azul indica combinação. Verde indica brecha."), "Small", true))
	v.add_child(UIKit.section_header(I18n.t("Defesa em movimento")))
	v.add_child(UIKit.label(I18n.t("Contra um jab ou direto, recue e toque em Esquiva para responder com uma reta. Para sair no ângulo, use Esquiva com o direcional para cima ou para baixo. Procure o corpo ou entre nas pernas."), "Small", true))
	v.add_child(UIKit.label(I18n.t("A grade corta o recuo. Alterne a saída quando o rival aprender seu passo. Para ameaçar embaixo e atacar em cima, avance e toque em Finta."), "Small", true))
	var dialog := UIManager.show_modal(v, true)
	dialog.tree_exited.connect(func():
		if is_inside_tree() and _desk_paused:
			_hold(keep_pause), CONNECT_ONE_SHOT)


func _pad_command(key: String) -> void:
	if key == "view":
		_view_mode = "2d" if _view3d != null else "octagon3d"
		if _exhibition == null:
			AppSettings.save_settings()
		_mount_view()
		_sync_pad(0.0)
	else:
		_control_menu()


func _set_control(side: int) -> void:
	if _stage_holder == null or not _e.round_live:
		return
	if UIManager.main != null:
		UIManager.main.controller.release()
	_play_side = side
	if side < 0:
		_drop_pad()
		_controls()
		_sync_cinema()
		_refresh_cue()
		return
	if _stage == null:
		_view_mode = "2d"
		_mount_view()
	if _pad == null:
		_pad = FightPad.new()
		add_child(_pad)
		_pad.resized.connect(_fit_pad)
		_pad.command.connect(_pad_command)
		# A transmissão calcula a próxima troca de uma vez. Entregue somente
		# essa troca antes de aceitar toques, sem avançar o adversário de novo.
		_handover = _clock + 0.001 < _e.t
	if _stage.holding():
		_stage.skip_intro()
	elif _clock == 0.0:
		_stage.intro = false
	_e.set_control(side)
	_pad.setup(_e, _view3d != null)
	_sync_pad(0.0)
	_controls()
	_sync_cinema()


func _drop_pad() -> void:
	_stage.set_direct_state({})
	_e.set_control(-1)
	_pad.clear_input()
	remove_child(_pad)
	_pad.queue_free()
	_pad = null
	_handover = false


func _sync_pad(delta: float) -> void:
	_pad.sync(_e, _clock_lbl.text, _view3d != null, _handover or not _e.round_live, delta, _stage.direct_stopped())


func _direct_frame(delta: float) -> void:
	if _handover:
		_clock = minf(_e.t, _clock + delta * 3.0)
		_handover = _clock < _e.t or not _stage.idle()
		return
	# O árbitro para o combate, mas o palco continua com o atendimento.
	if _stage.direct_stopped():
		_pad.clear_input()
		return
	# O motor acumula o passo fixo. Não compense uma suspensão do aparelho.
	if _e.round_live:
		_e.direct_step(minf(delta, 0.2), _pad.direction(), _pad.take_action())
	_clock = _e.t
	_stage.set_direct_state(_e.direct_state())
	for i in 2:
		_stage.stamina[i] = float(_e.s[i].st)


## Teclas de transmissão do PC. Os diálogos e a tela de intervalo mantêm
## o foco e o mapeamento de teclado próprios.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or UIManager.has_modal() or UIManager.current() != self:
		return
	if _pad != null:
		if not _desk_paused and _pad.handle(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed:
		if _state == "recap" and event.button_index == JOY_BUTTON_START:
			_pause_recap()
		elif _state == "round":
			match event.button_index:
				JOY_BUTTON_START: _theater_action("pause")
				JOY_BUTTON_BACK: _theater_action("view")
				JOY_BUTTON_RIGHT_SHOULDER: _theater_action("speed")
				JOY_BUTTON_LEFT_SHOULDER:
					if _stage == null or not _stage.holding():
						return
					_advance_broadcast()
				JOY_BUTTON_Y: _control_menu()
				JOY_BUTTON_X: _set_cinema(not _cinema)
				_: return
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if _desk == null:
		return
	if not event is InputEventKey or not event.pressed or event.echo or event.is_command_or_control_pressed() or event.alt_pressed or event.shift_pressed:
		return
	if _state == "recap" and event.keycode == KEY_SPACE:
		_pause_recap()
	elif _state == "round":
		match event.keycode:
			KEY_C: _control_menu()
			KEY_SPACE: _desk_action("pause")
			KEY_T: _desk_action("tv")
			KEY_V:
				var i := AppSettings.FIGHT_VIEWS.find(_view_mode)
				_desk_action(AppSettings.FIGHT_VIEWS[(i + 1) % AppSettings.FIGHT_VIEWS.size()])
			KEY_1, KEY_2, KEY_3: _desk_action(str(event.keycode - KEY_1))
			_: return
	else:
		return
	get_viewport().set_input_as_handled()


func _sync_desk() -> void:
	var live := _state == "round"
	_desk.visible = live and not _cinema
	_desk.sync(_desk_paused, _cinema, _speed, _view_mode)
	if _stage != null:
		_stage.set_process(not _desk_paused)
		_stage.ring_voice.pause(_desk_paused)
	if _view3d != null:
		_view3d.play_motion(not _desk_paused)
	_theater_buttons()


func _desk_action(command: String) -> void:
	if _state != "round" or _paused:
		return
	match command:
		"pause":
			_desk_paused = not _desk_paused
		"tv":
			if _stage != null:
				_cinema_want = not _cinema_want
				AppSettings.fight_theater = _cinema_want
				AppSettings.save_settings()
				_sync_cinema()
		"skip":
			_advance_broadcast()
		_:
			if command in AppSettings.FIGHT_VIEWS:
				if command != _view_mode:
					_view_mode = command
					_mount_view()
			elif command in ["0", "1", "2"]:
				_speed = int(command)
				AppSettings.fight_speed = _speed
			AppSettings.save_settings()
	_sync_desk()


func _shout_on(sh: Array) -> bool:
	for k: String in (sh[2] as Dictionary):
		if int(_plan.get(k, -1)) != int(sh[2][k]):
			return false
	return true


func _fill_shouts() -> void:
	if _shout_row == null or not is_instance_valid(_shout_row):
		return
	UIKit.clear(_shout_row)
	for sh: Array in SHOUTS[_ctx]:
		var on := _shout_on(sh)
		var b := UIKit.chip(String(sh[1]), on, null, func(): _shout(sh))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Grito do corner na hora certa pede alvo grande e letra que se lê de relance (era 56 e 17).
		b.custom_minimum_size.y = UITokens.H_BUTTON_SM
		b.add_theme_font_size_override(&"font_size", 20)
		_shout_row.add_child(b)


## Grito do corner: troca o plano na hora, se o atleta ouvir. Gritar de novo a mesma ordem solta
## (volta ao equilíbrio).
func _shout(sh: Array) -> void:
	var release := _shout_on(sh) and not (sh[3] as Dictionary).is_empty()
	if not _heard(String(sh[1])):
		return
	var change: Dictionary = sh[3] if release else sh[2]
	for k: String in change:
		_plan[k] = int(change[k])
	_e.set_plan(_side, _plan)
	_fill_shouts()


## Põe o grito na narração. O atleta frio obedece; balançado, no calor da briga ou soterrado de
## ordens ele segue no automático, e a linha diz por quê.
func _heard(text: String) -> bool:
	var now := minf(_clock, FightEngine.ROUND_S)
	var got := Corner.hears(_e, _side, _calls, now - _last_call)
	_calls += 1
	_last_call = now
	if _feed != null:
		var me := _e.f[_side]
		var h := UIKit.hbox(8)
		var t := UIKit.label(Fmt.clock(FightEngine.ROUND_S - now), "Meta")
		t.custom_minimum_size.x = 52
		t.add_theme_font_override(&"font", DataTable.tabular_font())
		h.add_child(t)
		var mark := ColorRect.new()
		mark.custom_minimum_size = Vector2(3, 0)
		mark.color = UIColors.GOLD if got.ok else UIColors.DIM
		h.add_child(mark)
		var line := "Corner de %s: “%s”" % [me.short_name(), text]
		if not got.ok:
			line = I18n.t("“%s” %s não ouviu: %s.") % [text, me.short_name(), I18n.t(String(got.why))]
		h.add_child(UIKit.colored(line, UIColors.GOLD if got.ok else UIColors.MUTED, "Small", true))
		_push_line(h)
	return bool(got.ok)


## A janela que o córner enxerga no rival e, quando o seu atleta apanha demais, a toalha.
func _refresh_cue() -> void:
	if _cue_row == null or not is_instance_valid(_cue_row) or _side < 0:
		return
	_spotted = Corner.opening(_e, _side)
	if not _spotted.is_empty() and int(_spot_used.get(_spotted.key, -1)) == _e.round_no:
		_spotted = {}
	var trouble := Corner.in_trouble(_e, _side)
	var key := "%s|%s" % [_spotted.get("key", ""), trouble]
	if key == _cue_key:
		return
	_cue_key = key
	UIKit.clear(_cue_row)
	if not _spotted.is_empty():
		var fem := _e.f[1 - _side].is_female()
		var b := UIKit.button(I18n.t(String(_spotted.text_f if fem else _spotted.text)), "PrimaryButton", _call_opening)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cue_row.add_child(b)
	if trouble:
		var towel := UIKit.button(I18n.t("Jogar a toalha"), "DangerButton", _ask_towel)
		towel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cue_row.add_child(towel)
	_cue_row.visible = _cue_row.get_child_count() > 0 and (trouble or not _spotted.is_empty())


func _call_opening() -> void:
	var o := _spotted
	if o.is_empty() or _state != "round" or _e.finished:
		return
	_spot_used[o.key] = _e.round_no
	if _heard(String(o.text_f if _e.f[1 - _side].is_female() else o.text)):
		for k: String in (o.plan as Dictionary):
			_plan[k] = int(o.plan[k])
		_e.set_plan(_side, _plan)
		_e.incidents.push(_e, _side, o.add, float(o.secs))
		Sfx.vibrate(30)
	_fill_shouts()
	_refresh_cue()


## A toalha pede confirmação com a luta parada.
func _ask_towel() -> void:
	if _paused or _e.finished:
		return
	_paused = true
	var playing := _stage != null and _stage.is_processing()
	if _stage != null:
		_stage.set_process(false)
		_stage.ring_voice.pause(true)
	var resume := func():
		_paused = false
		if is_instance_valid(_stage):
			_stage.set_process(playing)
			_stage.ring_voice.pause(not playing)
	UIManager.confirm("Jogar a toalha?", I18n.t("%s perde por nocaute técnico.") % _e.f[_side].short_name(), "Jogar a toalha", _throw_towel)
	var modal := UIManager.top_modal()
	if modal != null:
		modal.tree_exited.connect(resume, CONNECT_ONE_SHOT)
	else:
		resume.call()


func _throw_towel() -> void:
	if _e.finished:
		return
	_e.give_up(_side)
	if _state == "corner":
		while _bi < _e.beats.size():
			if _stage != null:
				_stage.add_beat(_e.beats[_bi])
			_bi += 1
		_finish()
	else:
		_cue_row.visible = false
		_clock = maxf(_clock, _e.t)


## Põe uma linha na narração e deixa só as últimas na tela.
func _push_line(h: Control) -> void:
	_feed.add_child(h)
	var kids := _feed.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	while kids.size() > FEED_LINES:
		(kids.pop_front() as Node).queue_free()
	var n := kids.size()
	for i in n:
		(kids[i] as Control).modulate.a = [0.4, 0.7, 1.0][clampi(i + 3 - n, 0, 2)]


func _process(delta: float) -> void:
	if _suspended:
		return
	if _state == "recap":
		_update_recap()
		return
	if _state == "corner" and is_instance_valid(_next_button) and not _paused and not UIManager.has_modal():
		_tick_next(delta)
		return
	if _state != "round" or _paused or _desk_paused:
		return
	# Na apresentação dos lutadores (round 1, vista 2D) o relógio espera; "Pular" passa por cima.
	var held := _stage != null and _stage_holder.visible and _stage.holding() and _clock < 9000.0
	var previous := _clock
	if _pad != null:
		if not held and not UIManager.has_modal():
			_direct_frame(delta)
	else:
		if not held:
			_clock += delta * AppSettings.FIGHT_SPEEDS[clampi(_speed, 0, AppSettings.FIGHT_SPEEDS.size() - 1)]
		var guard := 0
		while _e.round_live and _e.t <= _clock and guard < 400:
			_e.step_round()
			guard += 1
	var last: Dictionary = {}
	while _shown < _events.size() and float((_events[_shown] as Dictionary)["t"]) <= _clock:
		last = _events[_shown]
		_add_line(last)
		_shown += 1
	if not last.is_empty():
		_update_board(last)
		_refresh_live()
		_refresh_cue()
	_feed_stage()
	var shown_clock := minf(_clock, FightEngine.ROUND_S)
	# No intervalo entre ações, o último texto não determina o relógio da luta.
	if _e.finished and _shown > 0 and _shown >= _events.size():
		shown_clock = float((_events.back() as Dictionary)["t"])
	_clock_lbl.text = Fmt.clock(FightEngine.ROUND_S - shown_clock)
	if _pad != null:
		_sync_pad(delta)
	if _desk != null:
		_desk.update_clock(_e.round_no, _clock_lbl.text, _pos_lbl.text)
	var closing := FightEngine.ROUND_S - shown_clock <= 10.0
	if closing != _clock_lbl.has_theme_color_override(&"font_color"):
		if closing:
			_clock_lbl.add_theme_color_override(&"font_color", UIColors.INK_LOSS)
		else:
			_clock_lbl.remove_theme_color_override(&"font_color")
	# Batida de madeira dos 10 segundos finais (como na transmissão).
	if not _clap_done and previous < FightEngine.ROUND_S - 10.0 and closing and shown_clock < FightEngine.ROUND_S and not _e.finished:
		_clap_done = true
		Sfx.play("batida_10s", -5.0)
	_sync_caption(held)
	if not _stage_audible():
		Sfx.crowd(_booth.crowd(shown_clock))
	if _stage != null:
		_stage.set_clock(_e.round_no, _clock_lbl.text)
	var stage_busy := _stage != null and _stage_holder.visible and not _stage.idle()
	if not _e.round_live and _shown >= _events.size() and (_clock >= FightEngine.ROUND_S or _e.finished) and not stage_busy:
		set_process(false)
		_end_round()


## Com o painel de lances recolhido, a cabine usa uma única linha na área
## segura abaixo do placar. A legenda não participa da entrada por toque.
func _sync_caption(held: bool) -> void:
	var show_it := _cinema and not held and (_pad != null or AppSettings.theater_score)
	var line := _booth.current(_clock) if show_it else ""
	if line.is_empty() or _stage == null or _stage.direct_stopped():
		if _caption != null:
			_caption.hide()
		return
	if _caption == null:
		_caption = UIKit.colored("", Color.WHITE, "Small")
		_caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caption.clip_text = true
		_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_caption.add_theme_font_override(&"font", Fonts.ui(650, 82))
		var strip := StyleBoxFlat.new()
		strip.bg_color = Color("#090C11DD")
		strip.border_width_left = 4
		strip.border_color = UIColors.GOLD
		strip.set_content_margin_all(5)
		strip.content_margin_left = 12
		_caption.add_theme_stylebox_override(&"normal", strip)
		add_child(_caption)
	var y := _pad.header_height() if _pad != null else 0.0
	if line != _caption.text or _caption.get_meta(&"screen", Vector2.ZERO) != size:
		_caption.text = line
		_caption.set_meta(&"screen", size)
		var w := size.x * 0.82
		var font := _caption.get_theme_font(&"font")
		var px := 22
		while px > 16 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 23 > w:
			px -= 1
		_caption.add_theme_font_size_override(&"font_size", px)
		_caption.size = Vector2(minf(w, ceilf(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 23)), 0)
	_caption.position = Vector2(10, y + 6)
	_caption.show()


func _add_line(ev: Dictionary) -> void:
	var kind := String(ev.get("kind", "info"))
	var side := int(ev.get("side", -1))
	var h := UIKit.hbox(8)
	var t := UIKit.label(Fmt.clock(FightEngine.ROUND_S - float(ev["t"])), "Meta")
	t.custom_minimum_size.x = 52
	t.add_theme_font_override(&"font", DataTable.tabular_font())
	h.add_child(t)
	var mark := ColorRect.new()
	mark.custom_minimum_size = Vector2(3, 0)
	mark.color = Color(0, 0, 0, 0) if side < 0 else FightHud.corner_color(side)
	h.add_child(mark)
	var var_name := "H3" if kind in ["forte", "kd", "fin", "fim", "queda"] else ("Small" if kind == "info" else "")
	var l := UIKit.label(String(ev["text"]), var_name, true)
	l.max_lines_visible = 2
	if kind in ["kd", "fim"]:
		l.add_theme_color_override(&"font_color", UIColors.GOLD)
	elif kind == "fin":
		l.add_theme_color_override(&"font_color", UIColors.ORANGE)
	h.add_child(l)
	_push_line(h)
	var ls: Array = ev.get("ls", [])
	if ls.size() == 2:
		_live = ls
	if not _skip and _clock <= FightEngine.ROUND_S:
		var line := _booth.receive(ev, _base)
		if not line.is_empty():
			var comment := UIKit.colored(line, UIColors.GOLD, "Small", true)
			comment.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			comment.max_lines_visible = 2
			_push_line(comment)
			if not _booth.reaction.is_empty():
				Sfx.react(_booth.reaction, -6.0)
	if kind == "fim" and not _stage_audible():
		Sfx.react("explode", -4.0)
	if kind == "kd":
		# Na vista 2D o palco faz a torcida gritar no tempo da queda; no texto, a tela.
		if not _stage_audible():
			Sfx.react("grito", -4.0)
		Sfx.vibrate(60)
		Anim.pulse(_mini, 1.05, 0.4)


func _end_round() -> void:
	if _caption != null:
		_caption.hide()
	if _pad != null:
		# A escolha sobrevive ao intervalo. A reprise recebe somente a fita.
		_drop_pad()
		_sync_cinema()
	if _desk != null:
		_desk.visible = false
	if not _stage_audible() and not _e.finished:
		Sfx.play("sino_fim", -6.0)
	if not _book.is_empty():
		_gas_at_bell = float(_e.s[_side].st)
		_debrief.append(Playbook.record(_e.round_no,_side,_e.round_stats.back(),_decision))
	if not _e.finished and _e.round_no < _e.rounds:
		_e.between_rounds()
		# Avaliação médica acontece depois do gongo e também precisa chegar ao palco.
		while _bi < _e.beats.size():
			if _stage != null:
				_stage.add_beat(_e.beats[_bi])
			_bi += 1
	# Sem interrupção, o gongo abre a janela da TV antes da próxima
	# decisão. Uma avaliação médica na fila do palco tem prioridade.
	if not _e.finished and _stage_audible() and _stage.play_round(_e.round_no, _speed):
		_begin_recap()
		return
	_after_round()


func _after_round() -> void:
	if _e.finished or _e.round_no >= _e.rounds:
		_finish()
	else:
		_corner()


# --- CagePulse TV · intervalo -------------------------------------------------------------

func _begin_recap() -> void:
	_state = "recap"
	_tabs_holder.visible = false
	_tv_tag.text = I18n.t("REPRISE")
	_bars_box.visible = false
	_pos_lbl.visible = false
	_mini.visible = false
	_recap_take = -1
	_recap_pause = false
	_size_stage()
	var c := reset()
	_feed = null
	_shout_row = null
	_num_panel = null
	_lean_bar = null
	scroll().scroll_vertical = 0
	var marks := UIKit.hbox(UITokens.S1)
	c.add_child(marks)
	for i in _stage.clips.size():
		var mark := UIKit.bar(0, 1, UIColors.ACCENT, 6)
		mark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mark.step = 0.001
		marks.add_child(mark)
		_recap_marks.append(mark)
	_recap_caption = UIKit.vbox(UITokens.S1)
	c.add_child(_recap_caption)
	var rs: Array = _e.round_stats.back()
	var second := "td"
	if int(rs[0].kd) + int(rs[1].kd) > 0:
		second = "kd"
	elif int(rs[0].sub_att) + int(rs[1].sub_att) > 0:
		second = "sub_att"
	var stats := FightHud.StatPanel.new(["sig", second])
	stats.set_stats(rs[0], rs[1])
	c.add_child(stats)
	_recap_controls()
	_update_recap()
	_sync_cinema()
	set_process(true)


func _recap_controls() -> void:
	var foot := footer()
	UIKit.clear(foot)
	var row := UIKit.hbox(UITokens.S1)
	_recap_pause_button = UIKit.button(I18n.t("Pausar"), "GhostButton", _pause_recap)
	UIKit.shrink_button(_recap_pause_button)
	row.add_child(_recap_pause_button)
	var skip := UIKit.button(I18n.t("Pular reprise"), "PrimaryButton", _leave_recap, "forward")
	UIKit.shrink_button(skip)
	row.add_child(skip)
	_recap_pause_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(row)


func _pause_recap() -> void:
	if _state != "recap":
		return
	_recap_pause = not _recap_pause
	_stage.set_process(not _recap_pause)
	if _view3d != null:
		_view3d.play_motion(not _recap_pause)
	# Altera o mesmo botão para preservar foco de teclado/controle e área de toque.
	_recap_pause_button.text = I18n.t("Continuar") if _recap_pause else I18n.t("Pausar")


func _update_recap() -> void:
	if AppSettings.reduce_motion or not _stage_audible() or not _stage.in_replay():
		_leave_recap()
		return
	var take := _stage.replay_take()
	if take < 0 or take >= _stage.clips.size():
		return
	var clip: Dictionary = _stage.clips[take]
	if _recap_take != take:
		_recap_take = take
		for i in _recap_marks.size():
			_recap_marks[i].value = 1.0 if i < take else 0.0
		var beat: Dictionary = clip.beat
		_clock_lbl.text = Fmt.clock(FightEngine.ROUND_S - beat.t)
		_clock_lbl.remove_theme_color_override(&"font_color")
		UIKit.clear(_recap_caption)
		var row := UIKit.hbox(UITokens.S2)
		var person := _e.f[beat.side] as Fighter
		var who := UIKit.fit_font(UIKit.colored(person.display_name().to_upper(), FightHud.corner_ink(beat.side), "Section"), UITokens.F_META)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		row.add_child(who)
		var label := UIKit.label("%02d / %02d" % [take + 1, _stage.clips.size()], "Caps")
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)
		_recap_caption.add_child(row)
		_recap_caption.add_child(UIKit.fit_font(UIKit.label(RoundTV.label_for(beat), "H3"), UITokens.F_META))
	_recap_marks[take].value = float(_stage.replay.t) / (clip.finish - clip.start)


func _leave_recap() -> void:
	if _state != "recap":
		return
	set_process(false)
	if _stage != null:
		_stage.leave_round()
		_stage.set_process(true)
		if _view3d != null:
			_view3d.play_motion(true)
	_recap_marks.clear()
	_recap_pause = false
	_recap_pause_button = null
	_recap_caption = null
	_clock_lbl.text = Fmt.clock(0.0)
	_tv_tag.text = I18n.t("AO VIVO")
	_bars_box.visible = true
	_after_round()


# --- Corner -----------------------------------------------------------------------------

## O conselho e o plano vêm antes da análise completa na tela estreita.
func _interval_details(c: Container) -> void:
	var w := world()
	var rs: Array = _e.round_stats.back()
	var card := UIKit.card("CardHighlight", UITokens.S2)
	card.add_child(UIKit.label("Números do %dº round" % _e.round_no, "Section"))
	var panel := FightHud.StatPanel.new(["sig", "kd", "td", "sub_att", "ctrl"])
	panel.set_stats(rs[0], rs[1])
	card.add_child(panel)
	card.add_child(UIKit.button(I18n.t("Mapa de danos"), "GhostButton", _open_damage))
	c.add_child(UIKit.card_panel(card))
	var sc := UIKit.card("Card", UITokens.S1)
	sc.add_child(UIKit.label("Placar da transmissão", "Section"))
	sc.add_child(FightHud.legend(w.fighter(_b.a).short_name(), w.fighter(_b.b).short_name()))
	if _e.whole_fight():
		var total := [FightHud.sum(_e.round_stats.map(func(row): return row[0])), FightHud.sum(_e.round_stats.map(func(row): return row[1]))]
		sc.add_child(UIKit.label(FightHud.lean_text(total[0], total[1], _e.f[0].short_name(), _e.f[1].short_name(), true), "H3", true))
		sc.add_child(UIKit.label("Estimativa da transmissão. Cada juiz avalia a luta inteira.", "Meta", true))
	else:
		sc.add_child(FightHud.cards_table(["Transmissão"], [FightHud.broadcast_cards(_e.round_stats, _e.round_no)], _e.rounds))
		sc.add_child(UIKit.label("Placar não oficial.", "Meta", true))
	c.add_child(UIKit.card_panel(sc))
	if not _e.timeline.is_empty():
		var pace := UIKit.card("Card", UITokens.S1)
		pace.add_child(FightHud.pace_panel(_e.timeline, _e.f[0].short_name(), _e.f[1].short_name()))
		c.add_child(UIKit.card_panel(pace))


func _corner_evidence(card: Container, side: int, advice: Dictionary) -> void:
	var ids := FightStudy.examples(_e, side, advice.get("evidence", ""))
	if ids.is_empty():
		return
	var row := UIKit.hbox(UITokens.S1)
	card.add_child(row)
	for j: int in ids:
		var d: Dictionary = _e.beats[j]
		var button := UIKit.button(Fmt.clock(FightEngine.ROUND_S - d.t), "GhostButton", _corner_clip.bind(j), "play")
		button.tooltip_text = Review.action(d)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)


func _corner_clip(index: int) -> void:
	var v := UIKit.vbox(UITokens.S2)
	var d: Dictionary = _e.beats[index]
	v.add_child(UIKit.label(Review.clock(d) + "   /   " + _e.f[d.side].short_name(), "Caps"))
	v.add_child(UIKit.label(Review.action(d), "H3", true))
	var clip := FightStage2D.new()
	clip.setup(world(), _e.f[0], _e.f[1])
	clip.set_weigh(_b.weigh)
	clip.archive_clip = true
	clip.walkout = false
	clip.intro = false
	clip.time_scale = 0.7
	clip.custom_minimum_size = Vector2(0, 260)
	v.add_child(clip)
	var play := func():
		if clip.idle():
			for beat: Dictionary in Recording.clip(_e.beats, index):
				clip.add_beat(beat)
	v.add_child(UIKit.button(I18n.t("Rever lance"), "GhostButton", play))
	UIManager.show_modal(v, true)
	play.call()


func _corner() -> void:
	_state = "corner"
	_tabs_holder.visible = false
	_size_stage(true)
	if _spectator:
		_corner_both()
		_next_left = NEXT_S[clampi(_speed, 0, 2)]
		_sync_cinema()
		return
	_sync_cinema()
	var rs: Array = _e.round_stats.back()
	var c := reset()
	_feed = null
	_num_panel = null
	_lean_bar = null
	var card := UIKit.card("CardHighlight", UITokens.S2)
	c.add_child(UIKit.card_panel(card))
	card.add_child(UIKit.label("Intervalo · fim do %dº round" % _e.round_no, "Section"))
	var advice := FightStudy.review(_e, _side)
	card.add_child(UIKit.label(advice.tip if advice.tip != "" else _read_for(rs, _side), "H3", true))
	if not _book.is_empty():
		_decision = Playbook.choose(_book,rs,_side,_gas_at_bell,_e.round_no+1==_e.rounds)
		_plan = Playbook.mma_plan(_plan,_decision.action)
		card.add_child(Board.note(_decision))
		card.add_child(Board.report(_debrief,_e.f[_side].short_name()))
	_corner_evidence(card, _side, advice)
	var marks := Minute.marks(_e, _side)
	if marks != null:
		card.add_child(marks)
	# Um minuto de banco, duas escolhas. O resto do trabalho fica para o próximo intervalo.
	card.add_child(UIKit.label("Um minuto. Escolha duas.", "Caps"))
	var minute := Minute.new()
	minute.setup(_e, _side, world().team(_e.f[_side].team_id),
		advice if _book.is_empty() else advice.merged({"plan":_plan},true))
	card.add_child(minute)
	# O plano inteiro fica guardado: quem quiser mexer em tudo abre; o resto se grita no round.
	# Passar a leitura leva o plano do técnico, a não ser que você já tenha mexido nele à mão.
	var before := _plan.duplicate()
	var pc := UIKit.card("Card", UITokens.S2)
	var pc_panel := UIKit.card_panel(pc)
	pc_panel.visible = false
	var open := UIKit.button("Editar plano do próximo round", "GhostButton", Callable())
	open.pressed.connect(func():
		if _book.is_empty() and "tatica" in minute.picks:
			_plan = (advice.plan as Dictionary).duplicate()
		pc.add_child(PlanEditor.build(_plan, func(): pass, false))
		pc_panel.visible = true
		open.visible = false)
	c.add_child(open)
	c.add_child(pc_panel)
	if Corner.in_trouble(_e, _side):
		c.add_child(UIKit.button("Jogar a toalha", "DangerButton", _ask_towel))
	_interval_details(c)
	var foot := footer()
	UIKit.clear(foot)
	var delegate := UIKit.button(I18n.t("Delegar ao técnico"), "GhostButton", func():
		if not _book.is_empty():
			_decision = {"reason":"Delegado à equipe","rule":0,"action":"manual"}
		_e.apply_corner(_side)
		_plan = _e.plans[_side].duplicate()
		_e.apply_corner(1 - _side)
		_start_round())
	c.add_child(delegate)
	foot.add_child(UIKit.button("Começar o %dº round" % (_e.round_no + 1), "PrimaryButton", func():
		if not pc_panel.visible:
			_plan = (advice.plan as Dictionary).duplicate() if _book.is_empty() and "tatica" in minute.picks else before
		elif not _book.is_empty() and _plan!=before:
			_decision = {"reason":"Ajuste no intervalo","rule":0,"action":"manual"}
		_e.set_plan(_side, _plan)
		Corner.apply(_e, _side, minute.picks)
		_e.apply_corner(1 - _side)
		_start_round()))
	scroll().scroll_vertical = 0
	Anim.stagger(c.get_children())


## Intervalo visto de fora: os números do round e o que cada corner pediu para o próximo.
func _corner_both() -> void:
	var w := world()
	var rs: Array = _e.round_stats.back()
	var c := reset()
	_feed = null
	_num_panel = null
	_lean_bar = null
	for i in 2:
		var me := w.fighter(_b.a if i == 0 else _b.b)
		var advice := _e.apply_corner(i)
		var cc := UIKit.card("Card", UITokens.S1)
		var head := UIKit.hbox(8)
		var bar := ColorRect.new()
		bar.color = FightHud.corner_color(i)
		bar.custom_minimum_size = Vector2(4, 30)
		head.add_child(bar)
		head.add_child(UIKit.label("Corner de %s" % me.short_name(), "H3"))
		cc.add_child(head)
		cc.add_child(UIKit.label(advice.read, "Caps", true))
		cc.add_child(UIKit.label(advice.tip if advice.tip != "" else _read_for(rs, i), "", true))
		_corner_evidence(cc, i, advice)
		cc.add_child(UIKit.label("Plano: " + FightPlan.summary(_e.plans[i]) + ".", "Small", true))
		var stam := float(_e.s[i]["st"])
		cc.add_child(UIKit.kv("Fôlego após o descanso", "%d%%" % roundi(stam * 100.0), UIColors.GREEN if stam > 0.6 else (UIColors.ORANGE if stam > 0.35 else UIColors.RED)))
		if float(_e.s[i]["cut"]) > 0.5:
			cc.add_child(UIKit.colored("Corte feio: o médico olha de perto.", UIColors.RED, "Small"))
		c.add_child(UIKit.card_panel(cc))
	_interval_details(c)
	var foot := footer()
	UIKit.clear(foot)
	foot.add_child(UIKit.button("Começar o %dº round" % (_e.round_no + 1), "PrimaryButton", func(): _start_round()))
	scroll().scroll_vertical = 0
	Anim.stagger(c.get_children())


## O que o corner `i` diz no intervalo, pelos números do round (o técnico chuta quem levou o
## round; não vê os cartões dos juízes).
func _read_for(rs: Array, i: int) -> String:
	if float(_e.s[i]["legs"]) > 0.75:
		return I18n.t("“Protege essa perna. Encurta sem cruzar os pés.”")
	if float(_e.s[i]["body"]) > 0.7:
		return I18n.t("“Fecha o cotovelo e sai do golpe no corpo.”")
	if float(_e.s[i]["st"]) < 0.55:
		return I18n.t("“Respira. Golpes curtos e volta para a guarda.”")
	if int(rs[1 - i].get("escapes", 0)) >= 2 and float(rs[i].get("pressure", 0.0)) > 50.0:
		return I18n.t("“Você está seguindo o rival. Fecha a saída lateral antes de avançar.”")
	var sequence := _e.anticipated_sequence(i)
	if not sequence.is_empty():
		return I18n.t("“Já leram %s. Muda a entrada na próxima troca.”") % I18n.t(sequence)
	# A recuperação do intervalo já passou. O gongo ainda mostra o desgaste do round.
	for j in range(_bi - 1, -1, -1):
		var beat: Dictionary = _e.beats[j]
		if int(beat["r"]) != _e.round_no:
			break
		if beat["type"] == "fim_round":
			if float(beat.get("grip_load", [0.0, 0.0])[i]) > 0.56:
				return I18n.t("“A pegada cansou. Respira de longe antes de voltar pro clinch.”")
			if float(beat.get("load", [0.0, 0.0])[i]) > 0.52:
				return I18n.t("“A guarda pesou. Mexe a cabeça e sai da linha.”")
			break
	var edge := float(_e.corner_margin[i])
	if edge > 1.4:
		return "“Esse round é nosso. Continua assim.”"
	if edge < -1.4:
		return "“Perdemos esse round. Precisa mudar alguma coisa.”"
	return "“Round apertado, pode ter ido para qualquer lado.”"


# --- Fim --------------------------------------------------------------------------------

func _finish() -> void:
	_state = "done"
	var res := _e.finalize()
	var w := world()
	if _exhibition == null:
		Career.resolve(w, _b, res, _e)
		GameManager.save_now()
	else:
		Exhibition.settle(w, _b, _e, res)
		if not _debrief.is_empty() and params.get("night",false):
			_b.result["board"] = {"side":_side,"rows":_debrief.duplicate(true)}
	if _stage != null and String(res.get("method", "")) in ["DEC", "EMP"]:
		var dw := int(_b.result.get("winner_id", -1))
		_stage.decision(-1 if dw < 0 else (0 if dw == _b.a else 1))
	keep_log(_b, _e)
	if _exhibition != null and params.get("night", false) and not Exhibition.save(w):
		UIManager.toast(I18n.t("Não foi possível salvar a noite de lutas."))
	_pips.set_round(_e.round_no, _e.rounds, true)
	_mini.visible = true
	_size_stage(true)
	_show_result(true)
	_sync_cinema()


## Guarda os lances principais da luta para rever no perfil.
static func keep_log(b: Bout, e: FightEngine) -> void:
	var lg: Array = []
	for ev: Dictionary in e.events:
		if String(ev["kind"]) in ["forte", "kd", "fin", "fim", "queda"]:
			lg.append({"r": int(ev["r"]), "t": float(ev["t"]), "text": String(ev["text"]), "side": int(ev["side"])})
	b.log = lg.slice(maxi(0, lg.size() - 60))


## Os pontos que o árbitro tirou, embaixo da papeleta que já traz o desconto.
func _deductions(c: Container) -> void:
	for row: Array in _b.result.get("fouls", []):
		if int(row[4]) > 0:
			var who := _e.f[int(row[2])] if _e != null else world().fighter(_b.a if int(row[2]) == 0 else _b.b)
			c.add_child(UIKit.label("−%d  %s · R%d, %s" % [int(row[4]), who.short_name(), int(row[0]), I18n.t(String(FightEngine.Incidents.FOULS[row[3]][0]))], "Small", true))


## O resultado. Na decisão, a ficha dos juízes vem antes do anúncio e, se a luta acabou agora
## na tela (`fresh`), cada juiz aparece na sua vez. Depois de uma finalização ou nocaute, os
## cartões entram mais abaixo, em "Como estava nos cartões".
const PostReport := preload("res://scripts/systems/post_fight_report.gd")
const PostKit := preload("res://scripts/ui/post_fight_kit.gd")


## O placar de entrada é imutável. Rever o resultado depois da TV ou
## remontar a tela só recalcula a soma, sem dar duas vitórias pela luta.
func _series_score(winner: int) -> Vector2i:
	var score: Vector2i = params.get("series", Vector2i.ZERO)
	if winner == _b.a:
		score.x += 1
	elif winner == _b.b:
		score.y += 1
	return score


func _rematch(score: Vector2i) -> void:
	if UIManager.current() != self or _exhibition == null or not params.has("series") or maxi(score.x, score.y) >= 2:
		return
	var next := Exhibition.create(params.city, 1, hash([_exhibition.seed, "revanche"]))
	var bout: Bout = next.bouts.values()[0]
	next.event(bout.event_id).elbow_profile = _exhibition.event(_b.event_id).elbow_profile
	var pair: Array[Fighter] = [_exhibition.fighter(_b.a), _exhibition.fighter(_b.b)]
	if Exhibition.replace_pair(next, bout, pair, _b.rounds):
		if not _book.is_empty():
			Board.new().open(pair,_b.rounds,func(side: int,draft: Dictionary):
				UIManager.replace("fight", {"exhibition":next,"bout":bout.id,"control":-1,"coach":side,
					"book":draft,"series":score,"city":params.city,"view":_view_mode}),_side,false,_book)
			return
		UIManager.replace("fight", {"exhibition": next, "bout": bout.id, "control": params.control,
			"spectator": true, "series": score, "city": params.city, "view": _view_mode})


func _show_result(fresh: bool = false) -> void:
	set_process(false)
	_tabs_holder.visible = false
	var w := world()
	var c := reset()
	_feed = null
	_num_panel = null
	_lean_bar = null
	var res := _b.result
	var reviewed := PostReport.voided(_b)
	var paid_winner := int(res.get("winner_id", -1))
	var wid := -1 if reviewed else paid_winner
	var dec := String(res.get("method", "")) in ["DEC", "EMP"]
	var rcards: Array = res.get("rcards", [])
	var has_cards := rcards.size() == 3 and not (rcards[0] as Array).is_empty()
	var fa := w.fighter(_b.a)
	var fb := w.fighter(_b.b)
	var me: Fighter = null if _side < 0 or _exhibition!=null else (fa if _side == 0 else fb)
	var judge_rows: Array = []
	if dec and res.has("ballots"):
		var votes := UIKit.card("Card", UITokens.S1)
		votes.add_child(UIKit.label("Votos pela luta inteira", "Section"))
		var names := FightHud.judge_names(_b)
		for j in 3:
			var side := int(res.ballots[j])
			var label := (fa if side == 0 else fb).short_name() if side >= 0 else I18n.t("Empate")
			var row := UIKit.kv(names[j], label, FightHud.corner_color(side) if side >= 0 else UIColors.DIM)
			votes.add_child(row)
			judge_rows.append(row)
		c.add_child(UIKit.card_panel(votes))
	elif dec and has_cards:
		var jc := UIKit.card("Card", UITokens.S1)
		jc.add_child(UIKit.label("Cartões dos juízes", "Section"))
		jc.add_child(FightHud.legend(fa.short_name(), fb.short_name()))
		var table := FightHud.cards_table(FightHud.judge_names(_b), rcards, _b.rounds)
		jc.add_child(table)
		_deductions(jc)
		judge_rows = table.get_meta(&"rows")
		c.add_child(UIKit.card_panel(jc))
	# Placa do resultado, como na transmissão: a régua na cor do corner de quem venceu, o rosto, o
	# "VENCEDOR" pequeno em cima, o nome grande e o jeito que acabou.
	var card := UIKit.card("CardHighlight", UITokens.S2)
	var win_side := -1 if wid < 0 else (0 if wid == _b.a else 1)
	var plate := (card.get_parent() as PanelContainer)
	var psb := get_theme_stylebox(&"panel", &"CardHighlight")
	if psb is StyleBoxFlat:
		psb = (psb as StyleBoxFlat).duplicate()
		(psb as StyleBoxFlat).border_color = FightHud.corner_color(win_side) if win_side >= 0 else UIColors.DIM
		(psb as StyleBoxFlat).set_border_width_all(0)
		(psb as StyleBoxFlat).border_width_left = 10
		plate.add_theme_stylebox_override(&"panel", psb)
	# 3.26: no jeito do site do UFC. A foto do vencedor com a etiqueta vermelha "VITÓRIA", a
	# categoria em cima ("PESO-LEVE · LUTA"), o nome e "VS" o outro, e embaixo Round, Tempo e
	# Método lado a lado.
	var hrow := UIKit.hbox(UITokens.S3)
	ArenaArt.mount(hrow, ArenaArt.fight(_b))
	ArenaArt.shade(hrow, 0.08 if wid >= 0 else 0.64, 0.82)
	if wid >= 0:
		var wf := w.fighter(wid)
		var pcol := UIKit.vbox(0)
		pcol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var pr := FightKit.cutout(w, wf, 132)
		pcol.add_child(pr)
		pcol.add_child(FightKit.win_tag())
		hrow.add_child(pcol)
	var hv := UIKit.vbox(0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mine_won := me != null and wid == me.id
	var bout_kind := "Luta pelo cinturão" if ArenaArt.fight(_b) == ArenaArt.Scene.TITLE else "Luta"
	var kick := "%s · %s" % [Matchmaker.division_name(_b.division), I18n.t(bout_kind)]
	if reviewed:
		kick = "Decisão da comissão" if String(res.get("method", "")) != "SR" else String(res.get("detail", "")).trim_prefix("sem resultado (").trim_suffix(")").capitalize()
	elif me != null:
		kick = "Vitória da sua equipe" if mine_won else ("Empate" if wid < 0 else "Derrota da sua equipe")
	hv.add_child(UIKit.kicker(kick, Color("#69E3AB") if mine_won else (Color("#FF9595") if me != null and wid >= 0 else Color("#F6CD86"))))
	var official := ("Resultado anulado" if bool(res.get("overturned", false)) else "Sem resultado") if reviewed else ("Empate" if wid < 0 else w.fighter(wid).display_name())
	var hl := UIKit.label(official, "Title", true)
	hl.uppercase = true
	hl.add_theme_color_override(&"font_color", Color.WHITE)
	hl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if wid >= 0 else Node.AUTO_TRANSLATE_MODE_INHERIT
	hv.add_child(hl)
	var other := w.fighter(_b.b if wid == _b.a else _b.a) if wid >= 0 else null
	var vs := UIKit.label(("VS " + other.display_name()) if other != null else ("%s VS %s" % [fa.display_name(), fb.display_name()]), "Caps", true)
	vs.uppercase = true
	vs.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	vs.add_theme_color_override(&"font_color", Color("#DFE2E9"))
	hv.add_child(vs)
	hrow.add_child(hv)
	card.add_child(hrow)
	card.add_child(UIKit.separator())
	var series := _exhibition != null and params.has("series")
	var score := _series_score(wid)
	var clinched := maxi(score.x, score.y) >= 2
	if series:
		var tag := I18n.t("Primeiro a duas vitórias")
		if clinched:
			tag = I18n.t("%s venceu a série") % (fa if score.x > score.y else fb).short_name()
		card.add_child(UIKit.fit_font(UIKit.label(tag, "Section"), UITokens.F_CAPTION))
		card.add_child(FightHud.legend("%s    %d" % [fa.short_name(), score.x], "%d    %s" % [score.y, fb.short_name()]))
		card.add_child(UIKit.separator())
	var recap: Dictionary = res.get("board",{"rows":_debrief,"side":_side})
	if not recap.rows.is_empty():
		card.add_child(Board.report(recap.rows, (fa if recap.side==0 else fb).short_name()))
	card.add_child(PostKit.build(w, _b))
	card.add_child(FightKit.result_trio(_b))
	card.add_child(UIKit.separator())
	if dec and not has_cards and not res.has("ballots"):
		card.add_child(UIKit.kv("Juízes", FightKit.cards_text(_b)))
	if me != null:
		_result_mine(w, card, me, paid_winner)
	else:
		_result_neutral(w, card)
	if mine_won:
		# Momento para mostrar: a vitória (ou o cinturão) vira imagem (Moment).
		var bb := _b
		var share := UIKit.button("Salvar imagem", "GhostButton", func(): Moment.save(func() -> Control: return Moment.win_poster(w, bb), "vitoria-" + me.short_name()), "save")
		share.size_flags_horizontal = Control.SIZE_SHRINK_END
		card.add_child(share)
	if not _b.reel.is_empty():
		var replay := {"bout": _b.id}
		if _exhibition != null:
			replay.tv_world = _exhibition
			replay.exhibition = true
			replay.view = _view_mode
		card.add_child(UIKit.button("CagePulse TV", "InkButton", UIManager.push.bind("replay", replay)))
	if _b.result.has("damage"):
		card.add_child(UIKit.button(I18n.t("Mapa de danos"), "GhostButton", _open_damage))
	var result_panel := UIKit.card_panel(card)
	c.add_child(result_panel)
	var rest: Array = []
	# Por que ganhou ou perdeu: o plano ligado ao que aconteceu (FightReading).
	var why := FightReading.lines_of(_b) if me != null else []
	if not why.is_empty():
		var yc := UIKit.card("Card", UITokens.S1)
		yc.add_child(UIKit.label(FightReading.title(_b, me.id), "Section"))
		for ln: Array in why:
			var tone := int(ln[1])
			yc.add_child(UIKit.colored(String(ln[0]), UIColors.GREEN if tone > 0 else (UIColors.RED if tone < 0 else UIColors.TEXT), "Body", true))
		rest.append(UIKit.card_panel(yc))
	# A entrevista no octógono: uma fala logo depois do resultado (Press).
	# 1.73: a fala escolhida também sai da boca do lutador na entrevista do palco.
	var talk := PressKit.talk_card(w, _b, fresh, func(q: String):
		if _stage != null and is_instance_valid(_stage) and _side >= 0:
			_stage.interview_say(_side, q))
	if talk != null:
		rest.append(talk)
	if not dec and has_cards:
		var kc := UIKit.card("Card", UITokens.S1)
		kc.add_child(UIKit.label("Como estava nos cartões", "Section"))
		kc.add_child(FightHud.legend(fa.short_name(), fb.short_name()))
		kc.add_child(FightHud.cards_table(FightHud.judge_names(_b), rcards, _b.rounds))
		_deductions(kc)
		rest.append(UIKit.card_panel(kc))
	var timeline: Array = res.get("timeline", [])
	if not timeline.is_empty():
		var pace := UIKit.card("Card", UITokens.S1)
		pace.add_child(FightHud.pace_panel(timeline, fa.short_name(), fb.short_name()))
		rest.append(UIKit.card_panel(pace))
	var totals := FightHud.totals_panel(_b)
	if totals != null:
		var nc := UIKit.card("Card", UITokens.S2)
		nc.add_child(UIKit.label("Números da luta", "Section"))
		nc.add_child(FightHud.legend(fa.short_name(), fb.short_name()))
		nc.add_child(totals)
		rest.append(UIKit.card_panel(nc))
	if not _b.log.is_empty():
		var lc := UIKit.vbox(UITokens.S1)
		lc.add_child(UIKit.section_header("Lances principais"))
		for ev: Dictionary in _b.log:
			var h := UIKit.hbox(8)
			var tl := UIKit.label("R%d %s" % [int(ev["r"]), Fmt.clock(FightEngine.ROUND_S - float(ev["t"]))], "Meta")
			tl.custom_minimum_size.x = 84
			tl.add_theme_font_override(&"font", DataTable.tabular_font())
			h.add_child(tl)
			var mark := ColorRect.new()
			mark.custom_minimum_size = Vector2(3, 0)
			var sd := int(ev.get("side", -1))
			mark.color = Color(0, 0, 0, 0) if sd < 0 else FightHud.corner_color(sd)
			h.add_child(mark)
			h.add_child(UIKit.label(String(ev["text"]), "Small", true))
			lc.add_child(h)
		rest.append(lc)
	for n: Control in rest:
		c.add_child(n)
	scroll().scroll_vertical = 0
	var done := func():
		_reveal_nodes = []
		# Som e destaque só na hora em que a luta acaba; rever uma luta antiga é em silêncio.
		if fresh:
			_announce(w, wid)
			if me == null:
				Sfx.play("applause", -6.0)
			elif wid == me.id:
				Sfx.play("win", -4.0)
			elif wid >= 0:
				Sfx.play("lose", -6.0)
			Anim.pulse(hl, 1.06, 0.4)
			_show_headline(result_panel)
			if _exhibition == null:
				SeasonKit.celebrate_later(1.4)
		var foot := footer()
		UIKit.clear(foot)
		var to_card := bool(params.get("return_to_card",false))
		var continua := UIKit.button("Voltar ao card" if to_card else "Continuar", "PrimaryButton", func():
			if to_card or me == null:
				UIManager.back()
			else:
				UIManager.goto("hub"))
		continua.custom_minimum_size.y = maxf(continua.custom_minimum_size.y, 84.0)
		if series and not clinched:
			var actions := UIKit.hbox(UITokens.S2)
			for b: Button in [UIKit.button(I18n.t("Revanche"), "GhostButton", _rematch.bind(score)), continua]:
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				UIKit.shrink_button(b)
				actions.add_child(b)
			foot.add_child(actions)
		else:
			foot.add_child(continua)
		continua.grab_focus.call_deferred()
	if fresh and not judge_rows.is_empty() and Anim.on():
		_play_reveal(judge_rows, [result_panel] + rest, done)
	else:
		done.call()
		if fresh:
			Anim.stagger(c.get_children())


## A final da temporada e o título da outra liga são apurados fora
## de w.champions. Uma semifinal nunca deve disparar a cerimônia.
static func _holder(w: GameWorld, bout: Bout) -> int:
	if bout.lg in ["vfl:f", "zen:t"]:
		var league: Dictionary = w.leagues.get(bout.lg.left(3), {})
		return int(league.get("champ", {}).get(bout.division, -1))
	if bout.belt != "":
		return int(w.cont_belts.get(Promotions.cont_key(bout.belt, bout.division), -1))
	return int(w.champions.get(bout.division, -1)) if bout.title else -1


## No palco, o árbitro levanta o braço do vencedor; quem sai com o cinturão leva ele na cintura e
## o locutor diz se é o novo campeão ou se o campeão continua.
func _announce(w: GameWorld, wid: int) -> void:
	var drawn := wid < 0 and String(_b.result.get("method","")) == "EMP"
	if _stage == null or (wid < 0 and not drawn):
		return
	var f := w.fighter(wid)
	var belt := false
	var caption := ""
	if f != null and _holder(w, _b) == wid:
		belt = true
		if _b.lg == "vfl:f":
			caption = "CAMPEÃ DA TEMPORADA!" if f.is_female() else "CAMPEÃO DA TEMPORADA!"
		elif _champ_before == wid:
			caption = "E AINDA CAMPEÃ!" if f.is_female() else "E AINDA CAMPEÃO!"
		else:
			caption = "E A NOVA CAMPEÃ!" if f.is_female() else "E O NOVO CAMPEÃO!"
	elif f != null and _b.interim and Titles.interim_of(w, _b.division) == f:
		belt = true
		caption = "CAMPEÃ INTERINA!" if f.is_female() else "CAMPEÃO INTERINO!"
	elif String(_b.result.get("method", "")) == "SR":
		caption = "SEM RESULTADO"
	# Resultado oficial e cartões dos juízes na tela da transmissão (TvGfx).
	var cards: Array = []
	var names := FightHud.judge_names(_b)
	var tot: Array = _b.result.get("cards", [])
	for j in mini(names.size(), tot.size()):
		cards.append([String(names[j]), int((tot[j] as Array)[0]), int((tot[j] as Array)[1])])
	var how := String(_b.result.get("detail", ""))
	var when := ""
	if not Bout.full_time(_b.result):
		when = "%s %d · %s" % [I18n.t("ROUND"), int(_b.result.get("round", 1)), Fmt.elapsed(float(_b.result.get("time", 0.0)))]
	if _stage != null:
		var side := -1 if drawn else (0 if wid == _b.a else 1)
		var headline := f.display_name() if f != null else ""
		if drawn:
			headline = "%s  ×  %s" % [w.fighter(_b.a).short_name(), w.fighter(_b.b).short_name()]
		_stage.result_info = {"side": side, "name": headline, "method": how.substr(0, 1).to_upper() + how.substr(1),
			"when": when, "caption": caption, "cards": cards, "round": int(_b.result.get("round", 1)), "secs": float(_b.result.get("time", 0.0)), "rounds": _b.rounds}
		_stage.announce(belt, caption)


## Depois dos cartões, a rolagem desce o que faltar para o anúncio aparecer inteiro.
func _show_headline(panel: Control) -> void:
	var sc := scroll()
	(func():
		if not is_instance_valid(sc) or not is_instance_valid(panel):
			return
		var top := panel.global_position.y - sc.global_position.y + sc.scroll_vertical
		var want := int(clampf(top + minf(panel.size.y, 260.0) - sc.size.y, 0.0, top))
		if want <= sc.scroll_vertical:
			return
		if Anim.on():
			var tw := sc.create_tween()
			tw.tween_property(sc, "scroll_vertical", want, 0.35).set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			sc.scroll_vertical = want).call_deferred()


## A parte do resultado que só interessa a quem tem um lutador na luta: o dinheiro, o cartel,
## o ranking, os marcos e a moral.
func _result_mine(w: GameWorld, card: VBoxContainer, me: Fighter, wid: int) -> void:
	var p := _b.purse_of(me.id)
	var earned := (float(p["show"]) + (float(p["win"]) if wid == me.id else 0.0)) * float(me.contract.get("cut", 0.2))
	# Os três números que importam depois da luta, lado a lado.
	var g := UIKit.hbox(UITokens.S2)
	for st: Array in [[Fmt.money(earned), "Para a academia", UIColors.GREEN], [me.record_text(), "Cartel", UIColors.TEXT]]:
		var sv := UIKit.stat(String(st[0]), String(st[1]), st[2])
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(sv)
	card.add_child(g)
	# Marcos que chegaram com esta luta e como ficou a moral.
	for mk: Array in me.marks:
		if int(mk[1]) == w.week and String(mk[0]) != "estreia":
			var mrow := UIKit.hbox(8)
			mrow.add_child(UIKit.icon_rect("medal", 24, UIColors.GOLD))
			mrow.add_child(UIKit.colored("Marco: %s" % CareerStats.mark_sentence(String(mk[0])), UIColors.GOLD, "H3", true))
			card.add_child(mrow)
	var mood_d := 0
	for e: Array in me.mood_log:
		if int(e[0]) == w.week:
			mood_d += int(e[1])
	card.add_child(UIKit.kv("Moral", "%s (%s)" % [Morale.label(me).to_lower(), Fmt.signed(mood_d)] if mood_d != 0 else Morale.label(me).to_lower(), UIColors.GREEN if mood_d > 0 else (UIColors.RED if mood_d < 0 else UIColors.TEXT)))
	if not me.injury.is_empty():
		card.add_child(UIKit.colored("%s saiu com %s (%d semanas)." % [me.short_name(), String(me.injury["name"]).to_lower(), int(me.injury["weeks"])], UIColors.RED, "Small", true))


## Resultado visto de fora: as fichas da noite. Ranking e cinturão ficam no cartão esportivo.
func _result_neutral(w: GameWorld, card: VBoxContainer) -> void:
	for fid: int in [_b.a, _b.b]:
		var f := w.fighter(fid)
		card.add_child(UIKit.kv(f.short_name(), f.record_text()))
		if not f.injury.is_empty():
			card.add_child(UIKit.colored("%s saiu com %s (%d semanas)." % [f.short_name(), String(f.injury["name"]).to_lower(), int(f.injury["weeks"])], UIColors.RED, "Small", true))


## Um juiz por vez, depois o anúncio. O botão do rodapé corta a espera.
func _play_reveal(rows: Array, after: Array, done: Callable) -> void:
	_reveal_nodes = rows + after
	_after_reveal = done
	for n: Control in _reveal_nodes:
		n.modulate.a = 0.0
	var foot := footer()
	UIKit.clear(foot)
	foot.add_child(UIKit.button("Ver o resultado", "PrimaryButton", _end_reveal))
	_reveal = create_tween()
	_reveal.tween_interval(0.5)
	for r: Control in rows:
		_reveal.tween_callback(func(): Sfx.play("score", -4.0))
		_reveal.tween_property(r, "modulate:a", 1.0, 0.25)
		_reveal.tween_interval(0.85)
	_reveal.tween_interval(0.35)
	_reveal.tween_callback(_end_reveal)


func _end_reveal() -> void:
	if _reveal != null and _reveal.is_valid():
		_reveal.kill()
	_reveal = null
	var nodes := _reveal_nodes
	for n: Control in nodes:
		if is_instance_valid(n) and n.modulate.a < 1.0:
			var tw := n.create_tween()
			tw.tween_property(n, "modulate:a", 1.0, 0.2)
	var cb := _after_reveal
	_after_reveal = Callable()
	if cb.is_valid():
		cb.call()
