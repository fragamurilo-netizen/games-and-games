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


## Retratos com a mesma composição nos cartazes e nas miniaturas de cada luta.
static func matchup(w: GameWorld, b: Bout, px: int) -> Control:
	var image := Control.new()
	image.clip_contents = true
	image.custom_minimum_size = Vector2(px * 1.54, px)
	var large := px > 120
	var a := FightKit.cutout(w, w.fighter(b.a), px, false, 1.04 if large else 1.13)
	var d := FightKit.cutout(w, w.fighter(b.b), px, true, 1.04 if large else 1.13)
	image.add_child(a)
	image.add_child(d)
	if large:
		for i in 2:
			var side := UIKit.flag(w.fighter(b.a if i == 0 else b.b).nation, 42)
			image.add_child(side)
			side.set_anchors_preset(Control.PRESET_TOP_LEFT if i == 0 else Control.PRESET_TOP_RIGHT)
			side.offset_left = 12 if i == 0 else -54
			side.offset_right = 54 if i == 0 else -12
			side.offset_top = 12
			side.offset_bottom = 40
	image.resized.connect(func():
		a.position = Vector2(image.size.x * 0.28 - px * 0.5, 0)
		d.position = Vector2(image.size.x * 0.72 - px * 0.5, 0))
	image.draw.connect(func():
		var x := image.size.x
		var y := image.size.y
		image.draw_rect(Rect2(0, 0, x, y), Color("#172437"))
		image.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(x * 0.55, 0),
			Vector2(x * 0.45, y), Vector2(0, y)]), Color("#550e18"))
		if large:
			Ringside.mesh(image, 0.05)
			Ringside.slash(image, x * 0.19, 0, x * 0.32, y, Color("#58060d"), x / y * 0.1)
			Ringside.slash(image, x * 0.59, 0, x * 0.32, y, Color("#101c2c"), x / y * 0.1)
		Ringside.slash(image, x * 0.55, 0, 3, y, Color("#888997"), x / y * 0.1))
	return image


static func listing(w: GameWorld, b: Bout, text: String, sub: String, play: Callable, icon := "play") -> PanelContainer:
	var row := UIKit.hbox(UITokens.S2)
	row.add_child(matchup(w, b, 80))
	var labels := UIKit.vbox(0)
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var heading := UIKit.fit_font(UIKit.label(text, "H3"), UITokens.F_META)
	heading.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	labels.add_child(heading)
	labels.add_child(UIKit.fit_font(UIKit.label(sub, "Meta"), UITokens.F_CAPTION))
	row.add_child(labels)
	row.add_child(UIKit.icon_rect(icon, 28, UIColors.INK_ACCENT))
	return UIKit.tap_row(row, play)
