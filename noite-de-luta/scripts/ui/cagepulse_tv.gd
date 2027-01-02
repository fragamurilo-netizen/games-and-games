extends RefCounted
## Biblioteca pessoal da CagePulse TV. Os favoritos e o ponto de retomada
## pertencem ao aparelho. Não entram no save nem nos sorteios do mundo.

const Reel := preload("res://scripts/systems/fight_reel.gd")
const NAME := "CagePulse TV"
static var revision := 0
static var storage := "user://"
static var _owner := ""
static var _saved: Dictionary = {}
static var _continue: Dictionary = {}


static func key(w: GameWorld) -> String:
	return "%d_%d_%s_%d" % [GameManager.slot, w.seed, w.role, w.user_team_id]


static func _path() -> String:
	return storage.path_join("cagepulse_tv_%d.cfg" % GameManager.slot)


static func _load(w: GameWorld) -> void:
	if _owner == key(w):
		return
	_owner = key(w)
	var cfg := ConfigFile.new()
	var matching: bool = cfg.load(_path()) == OK and cfg.get_value("tv", "career", "") == _owner
	var saved_data: Variant = cfg.get_value("tv", "saved", {}) if matching else {}
	var resume_data: Variant = cfg.get_value("tv", "resume", {}) if matching else {}
	_saved = saved_data if saved_data is Dictionary else {}
	_continue = resume_data if resume_data is Dictionary and resume_data.get("queue") is Array else {}


static func _write() -> void:
	revision += 1
	var cfg := ConfigFile.new()
	cfg.set_value("tv", "career", _owner)
	cfg.set_value("tv", "saved", _saved)
	cfg.set_value("tv", "resume", _continue)
	if cfg.save(_path()) != OK:
		push_warning("CagePulse TV: biblioteca disponível apenas nesta sessão.")


## Um backup pode repetir o ID com outro confronto.
static func _signature(b: Bout) -> Array:
	return [b.a, b.b, b.event_id, b.week]


static func saved(w: GameWorld, b: Bout) -> bool:
	_load(w)
	return _saved.has(b.id) and _saved[b.id] == _signature(b)


static func _toggle(w: GameWorld, b: Bout) -> void:
	if saved(w, b):
		_saved.erase(b.id)
	else:
		_saved[b.id] = _signature(b)
	_write()


static func remember(w: GameWorld, b: Bout, index: int, queue: Array[int]) -> void:
	_load(w)
	var data := {"bout": b.id, "signature": _signature(b), "clip": index, "queue": queue.duplicate()}
	if _continue != data:
		_continue = data
		_write()


static func resume(w: GameWorld) -> Dictionary:
	_load(w)
	var b := w.bout(int(_continue.get("bout", -1)))
	if not Reel.playable(w, b) or _continue.get("signature", []) != _signature(b):
		return {}
	return {"bout": b.id, "clip": clampi(int(_continue.get("clip", 0)), 0, b.reel.size() - 1),
		"queue": _continue.get("queue", [])}


static func finished(w: GameWorld, b: Bout) -> void:
	_load(w)
	if int(_continue.get("bout", -1)) == b.id:
		_continue = {}
		_write()


## Voltar conserva a busca. A casinha retorna à capa mesmo vindo de um filtro.
## As trocas sucessivas de canal ocupam uma só posição acima da biblioteca.
static func browse(p: Dictionary = {}) -> void:
	var stack := UIManager.stack
	var from_player := UIManager.current().screen_name == "replay"
	if stack.size() >= 2:
		var prev: BaseScreen = stack[-2]
		if prev.screen_name == "highlights":
			var channel := prev.params.has("event") or prev.params.has("athlete")
			if p.is_empty():
				UIManager.back()
				if channel:
					browse()
				else:
					prev.call("_switch", "home")
				return
			if from_player and channel:
				UIManager.back()
				if prev.params.get("event") != p.get("event") or prev.params.get("athlete") != p.get("athlete"):
					UIManager.replace("highlights", p)
				return
	if from_player or (p.is_empty() and UIManager.current().screen_name == "highlights"):
		UIManager.replace("highlights", p)
	else:
		UIManager.push("highlights", p)


static func names(w: GameWorld, b: Bout) -> String:
	return "%s vs %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()]


static func favorite(w: GameWorld, b: Bout) -> Button:
	var btn := UIKit.icon_button("heart", Callable())
	btn.toggle_mode = true
	btn.button_pressed = saved(w, b)
	btn.add_theme_color_override(&"icon_pressed_color", UIColors.INK_ACCENT)
	btn.add_theme_color_override(&"icon_hover_pressed_color", UIColors.INK_ACCENT)
	btn.add_theme_color_override(&"icon_normal_color", UIColors.D_MUTED)
	var update := func(on: bool):
		btn.tooltip_text = I18n.t("Remover da minha lista") if on else I18n.t("Adicionar à minha lista")
	btn.toggled.connect(func(on: bool):
		Sfx.click()
		_toggle(w, b)
		update.call(on))
	update.call(btn.button_pressed)
	return btn


## Os dois rostos impressos em preto, um por cima do outro: a miniatura de uma luta nas listas da TV.
static func matchup(w: GameWorld, b: Bout, px: int) -> Control:
	var image := Control.new()
	image.clip_contents = true
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.custom_minimum_size = Vector2(px * 1.54, px)
	image.draw.connect(func(): image.draw_rect(Rect2(Vector2.ZERO, image.size), Color("#1B1B1D")))
	for i in 2:
		var face := FightKit.cutout(w, w.fighter(b.a if i == 0 else b.b), px, i == 1, 1.13)
		face.inked = true
		image.add_child(face)
		image.resized.connect(func(): face.position = Vector2(image.size.x * (0.28 if i == 0 else 0.72) - px * 0.5, 0))
	return image


## Uma luta numa lista: a miniatura, os nomes em letra de cartaz e uma linha de apoio.
static func listing(w: GameWorld, b: Bout, text: String, sub: String, play: Callable) -> PanelContainer:
	var pc := AppSettings.only_3d()
	var row := UIKit.hbox(UITokens.S2)
	row.add_child(matchup(w, b, 64 if pc else 80))
	var labels := UIKit.vbox(2)
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var plate := NamePlate.of(text, 24 if pc else 28)
	labels.add_child(plate)
	var info := UIKit.label(sub, "Small")
	info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	labels.add_child(info)
	row.add_child(labels)
	var panel := UIKit.tap_row(row, play)
	var tap := panel.find_child("Tap", true, false) as Button
	if tap != null:
		tap.accessibility_name = text
		tap.accessibility_description = sub
		plate.watch(tap)
	return panel
