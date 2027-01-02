class_name GameOptions
extends RefCounted
## Os ajustes do jogo, página por página, escritos uma vez só: a tela de Opções e a pausa da luta mostram as
## mesmas linhas. `live` é o que a luta aberta oferece (velocidade, vista, trocar de comando sem sair dela).

const FightQuality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Booth := preload("res://scripts/ui/fight2d/broadcast_booth.gd")
## Gosto de cada um, não peso de imagem: trocar o nível geral não mexe nestes.
const KEEP := ["quadros", "brilho", "tremor"]
const LEVEL_NAMES := ["Desempenho", "Equilibrado", "Alto", "Ultra"]


static func save() -> void:
	AppSettings.save_settings()


static func _pc() -> Node:
	return UIManager.main.get("desktop") if UIManager.main != null else null


static func _tell(live: Dictionary, key: String) -> void:
	var heard: Callable = live.get("changed", Callable())
	if heard.is_valid():
		heard.call(key)


# --- Gráficos --------------------------------------------------------------------------------

static func graphics(live := {}) -> OptionList:
	var list := OptionList.new()
	var phone := GraphicsOptions.handheld()
	var general := list.add(OptionRow.pick(I18n.t("Qualidade"), _levels(), _level_now(), func(id: String):
		if id != GraphicsOptions.MINE:
			_use_level(id)
			_sync_graphics(list)
			_tell(live, "graficos"), I18n.t("Muda todos os itens de uma vez.")))
	general.name = "Qualidade"
	if not live.has("fight"):
		list.add(OptionRow.go(I18n.t("Achar o melhor para este aparelho"), _measure.bind(list),
			I18n.t("Roda uma luta em cada nível e fica com o mais alto que não engasga. Leva cerca de um minuto.")))
	var pc := _pc()
	if pc != null:
		list.head(I18n.t("Tela"))
		list.add(OptionRow.toggle(I18n.t("Tela cheia"), pc.fullscreen(), func(_on: bool): pc.toggle_fullscreen(), I18n.t("F11 em qualquer lugar do jogo.")))
		list.add(OptionRow.pick(I18n.t("Tamanho da interface"), [[0, I18n.t("Compacto")], [1, I18n.t("Normal")], [2, I18n.t("Grande")]], pc.scale_index, func(i: int):
			pc.scale_index = i
			pc._save()
			UIManager.main._update_layout()))
		if OS.has_feature("cage_pc") or ArenaRender.advanced():
			list.add(OptionRow.pick(I18n.t("Motor de imagem"), [[false, I18n.t("Avançado")], [true, I18n.t("Compatível")]], pc.plain_image, func(plain: bool):
				pc.plain_image = plain
				pc._save(), I18n.t("Avançado pede placa com Vulkan ou DirectX 12. Vale na próxima vez que abrir o jogo.")))
	var group := ""
	for it: Dictionary in GraphicsOptions.items(phone):
		if it.group != group:
			group = it.group
			list.head(group)
		var key := String(it.key)
		var note := String(it.hint)
		if not it.live and live.has("fight"):
			note += (" " if note != "" else "") + I18n.t("Vale quando a luta voltar.")
		var row := list.add(OptionRow.pick(it.title, it.values, _shown(key, it.value), func(v: int):
			GraphicsOptions.choose(key, v)
			if pc != null and key == "quadros":
				pc.apply_frame_limit()
			_sync_graphics(list)
			_tell(live, "graficos"), note))
		row.set_meta(&"item", key)
	# Chaves de versões antigas: só aparecem para quem as desligou e quer a luz de volta.
	if not AppSettings.cinema or not AppSettings.mat_shadows:
		list.head(I18n.t("Desligado numa versão anterior"))
		if not AppSettings.cinema:
			list.add(OptionRow.toggle(I18n.t("Luz e câmera de cinema"), false, func(on: bool):
				AppSettings.cinema = on
				save()))
		if not AppSettings.mat_shadows:
			list.add(OptionRow.toggle(I18n.t("Sombras na lona"), false, func(on: bool):
				AppSettings.mat_shadows = on
				save()))
	return list


## No computador, sem escolha própria, quem manda no limite de quadros é o ajuste da janela.
static func _shown(key: String, now: int) -> int:
	var pc := _pc()
	if key == "quadros" and pc != null and not GraphicsOptions.picked(key):
		return AppSettings.frame_limit(false, pc.FRAME_LIMITS[pc.frame_index])
	return now


static func _levels() -> Array:
	var out := GraphicsOptions.presets()
	var auto := FightQuality.resolve(FightQuality.AUTO, GraphicsOptions.handheld())
	out[0] = ["auto", "%s (%s)" % [I18n.t("Automática"), I18n.t(LEVEL_NAMES[auto])]]
	if _level_now() == GraphicsOptions.MINE:
		out.append([GraphicsOptions.MINE, I18n.t("Do seu jeito")])
	return out


static func _level_now() -> String:
	var phone := GraphicsOptions.handheld()
	for key: String in GraphicsOptions.TABLE:
		if key not in KEEP and GraphicsOptions.picked(key, phone):
			return GraphicsOptions.MINE
	match AppSettings.graphics_profile(phone):
		AppSettings.GraphicsProfile.MAXIMUM:
			return "maximo"
		AppSettings.GraphicsProfile.DETAIL:
			return "equilibrado" if phone else "ultra"
		AppSettings.GraphicsProfile.SPEED:
			return "leve" if phone else "alto"
	return "auto" if AppSettings.fight_quality < 0 else String(GraphicsOptions.PRESETS[clampi(AppSettings.fight_quality, 0, 3) + 1][0])


static func _use_level(id: String) -> void:
	var kept := {}
	for key: String in KEEP:
		if GraphicsOptions.picked(key):
			kept[key] = GraphicsOptions.value(key)
	GraphicsOptions.use_preset(id)
	for key: String in kept:
		GraphicsOptions.choose(key, kept[key])


static func _sync_graphics(list: OptionList) -> void:
	for row in list.rows():
		if row.name == &"Qualidade":
			row.values = _levels()
			row.set_value(_level_now())
		elif row.has_meta(&"item"):
			var key := String(row.get_meta(&"item"))
			row.set_value(_shown(key, GraphicsOptions.value(key)))


## A medição ocupa a tela: o que aparece é a luta de verdade, em cada nível.
static func _measure(list: OptionList) -> void:
	var cover := Control.new()
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var black := ColorRect.new()
	black.color = UIColors.D_BG
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(black)
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(host)
	var foot := UIKit.vbox(8)
	var words := PosterLabel.make(I18n.t("Medindo"), 46, UIColors.D_TEXT, 104.0)
	foot.add_child(words)
	var tape := WaitTape.new()
	tape.fixed = 0.0
	foot.add_child(tape)
	var strip := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = UIColors.D_BG
	bg.content_margin_left = 24
	bg.content_margin_right = 24
	bg.content_margin_top = 16
	bg.content_margin_bottom = 20 + UIManager.main.safe_margins().size.y
	strip.add_theme_stylebox_override(&"panel", bg)
	strip.add_child(foot)
	cover.add_child(strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var layer := UIManager.show_cover(cover)
	layer.set_meta(&"hold", true)
	var got: Dictionary = await GraphicsOptions.device_test(host, func(what: String, part: float):
		words.text = I18n.t("Medindo") + " · " + I18n.t(what)
		tape.fixed = part)
	layer.remove_meta(&"hold")
	if UIManager.top_modal() == layer:
		UIManager.close_modal()
	if is_instance_valid(list):
		_sync_graphics(list)
	UIManager.toast(String(got.text))


# --- Som -------------------------------------------------------------------------------------

static func sound(live := {}) -> OptionList:
	var list := OptionList.new()
	list.add(OptionRow.gauge(I18n.t("Efeitos e torcida"), AppSettings.sfx_volume if AppSettings.sound else 0, func(v: int):
		AppSettings.sound = v > 0
		if v > 0:
			AppSettings.sfx_volume = v
		save()
		Sfx.apply_volumes()
		Sfx.play("score")))
	list.add(OptionRow.gauge(I18n.t("Música"), AppSettings.music_volume if AppSettings.music else 0, func(v: int):
		AppSettings.music = v > 0
		if v > 0:
			AppSettings.music_volume = v
		save()
		Sfx.apply_volumes()))
	list.add(OptionRow.gauge(I18n.t("Voz da transmissão"), AppSettings.booth_volume, func(v: int):
		AppSettings.booth_volume = v
		save()
		Sfx.apply_volumes()))
	list.add(OptionRow.pick(I18n.t("Narração"), _typed(Booth.modes()), AppSettings.booth, func(v: int): Booth.pick(str(v))))
	if not Edition.store:
		list.add(OptionRow.toggle(I18n.t("Música de verdade nas entradas"), AppSettings.real_music, func(on: bool):
			AppSettings.real_music = on
			save(), I18n.t("Busca na internet a música de entrada do atleta.")))
	if not live.has("fight"):
		list.add(_rumble())
	return list


static func _rumble() -> OptionRow:
	return OptionRow.toggle(I18n.t("Vibração"), AppSettings.vibration, func(on: bool):
		AppSettings.vibration = on
		save()
		if on:
			Sfx.vibrate(30)
		for id in Input.get_connected_joypads():
			if on:
				Input.start_joy_vibration(id, 0.24, 0.34, 0.1)
			else:
				Input.stop_joy_vibration(id))


## As listas antigas guardam a chave como texto; aqui o valor é número.
static func _typed(items: Array) -> Array:
	return items.map(func(it: Array) -> Array: return [int(it[0]), it[1]])


# --- Controles -------------------------------------------------------------------------------

static func controls(live := {}) -> OptionList:
	var list := OptionList.new()
	var done := func(key: String):
		save()
		_tell(live, key)
	list.add(OptionRow.pick(I18n.t("Comandos"), [["jogo", I18n.t("Jogo de luta")], ["painel", I18n.t("Painel de golpes")]], AppSettings.fight_controls, func(k: String):
		AppSettings.fight_controls = k
		done.call("comandos"), I18n.t("Jogo de luta: cada botão é um braço ou uma perna. Painel: os golpes aparecem por nome.")))
	list.add(OptionRow.pick(I18n.t("Analógico direito em pé"), [["agarrar", I18n.t("Agarrar")], ["socar", I18n.t("Socar")]], AppSettings.pad_right, func(k: String):
		AppSettings.pad_right = k
		done.call("direito"), I18n.t("Agarrar: clinch e queda. Socar: cada direção é um soco.")))
	list.add(OptionRow.pick(I18n.t("Transição no chão"), [["amador", I18n.t("Empurrar")], ["pro", I18n.t("Quarto de volta")]], AppSettings.pad_level, func(k: String):
		AppSettings.pad_level = k
		done.call("transicao"), I18n.t("O movimento do analógico direito para trocar de posição.")))
	list.add(OptionRow.toggle(I18n.t("Dicas de botão"), AppSettings.pad_hints, func(on: bool):
		AppSettings.pad_hints = on
		done.call("dicas"), I18n.t("Mostra na luta o botão certo para o momento.")))
	if DisplayServer.is_touchscreen_available() or not AppSettings.only_3d():
		list.add(OptionRow.pick(I18n.t("Tamanho dos botões"), [[0, "85%"], [1, "100%"], [2, "105%"]], AppSettings.pad_size, func(v: int):
			AppSettings.pad_size = v
			done.call("botoes")))
		list.add(OptionRow.pick(I18n.t("Altura dos botões"), [[0, I18n.t("Mais alto")], [1, I18n.t("Normal")], [2, I18n.t("Mais baixo")]], AppSettings.pad_position, func(v: int):
			AppSettings.pad_position = v
			done.call("botoes")))
	list.add(_rumble())
	if not live.has("fight"):
		list.add(OptionRow.go(I18n.t("Ver todos os golpes"), ControlGuide.open))
	return list


# --- Luta ------------------------------------------------------------------------------------

## A imagem inteira, a imagem inteira com o celular sempre deitado, ou a mesa com lances e números em volta.
static func _watch_modes() -> Array:
	var out: Array = [["imagem", I18n.t("Só a imagem")]]
	if not AppSettings.only_3d():
		out.append(["deitada", I18n.t("Sempre deitada")])
	out.append(["paineis", I18n.t("Com números ao lado")])
	return out


static func _watch_now() -> String:
	if AppSettings.fight_theater and not AppSettings.only_3d():
		return "deitada"
	return "paineis" if AppSettings.fight_panels else "imagem"


static func fight(live := {}) -> OptionList:
	var list := OptionList.new()
	var open := live.has("fight")
	var playing := bool(live.get("playing", false))
	if AppSettings.only_3d():
		var cameras: Array = []
		for i in AppSettings.PLAYER_CAMERAS.size():
			cameras.append([i, I18n.t(AppSettings.PLAYER_CAMERAS[i])])
		list.add(OptionRow.pick(I18n.t("Câmera"), cameras, AppSettings.player_camera, AppSettings.set_player_camera, I18n.t("A tecla V troca a câmera durante a luta.")))
	elif not open or live.has("view"):
		var views: Array = []
		for i in AppSettings.FIGHT_VIEWS.size():
			if not (playing and AppSettings.FIGHT_VIEWS[i] == "texto"):
				views.append([AppSettings.FIGHT_VIEWS[i], I18n.t(AppSettings.FIGHT_VIEW_NAMES[i])])
		var seen: Callable = live.get("set_view", func(k: String):
			AppSettings.fight_view = k
			save())
		list.add(OptionRow.pick(I18n.t("Vista"), views, String(live.get("view", AppSettings.fight_view)), seen))
	if not playing:
		var speeds: Array = live.get("speeds", [])
		if speeds.is_empty():
			for i in AppSettings.FIGHT_SPEED_NAMES.size():
				speeds.append([i, I18n.t(AppSettings.FIGHT_SPEED_NAMES[i])])
		var pace: Callable = live.get("set_speed", func(i: int):
			AppSettings.fight_speed = i
			save())
		list.add(OptionRow.pick(I18n.t("Velocidade"), speeds, int(live.get("speed", AppSettings.fight_speed)), pace, I18n.t("Só nas lutas que você assiste ou comanda do córner.")))
		list.add(OptionRow.pick(I18n.t("Ao assistir"), _watch_modes(), _watch_now(), func(k: String):
			AppSettings.fight_theater = k == "deitada"
			AppSettings.fight_panels = k == "paineis"
			save()
			_tell(live, "assistir")))
		list.add(OptionRow.pick(I18n.t("Gráficos da TV"), [[0, I18n.t("Enxutos")], [1, I18n.t("Completos")], [2, I18n.t("Nenhum")]], AppSettings.tv_graphics(), func(k: int):
			AppSettings.set_tv_graphics(k)
			_tell(live, "placar"), I18n.t("Enxutos: o placar e um aviso por vez. Completos: placas e números da transmissão.")))
	list.add(OptionRow.pick(I18n.t("Ferimentos"), [[0, I18n.t("Normal")], [1, I18n.t("Reduzido")], [2, I18n.t("Desligado")]], AppSettings.injuries, func(v: int):
		AppSettings.injuries = v
		save(), I18n.t("Cortes, inchaços e sangue.")))
	list.add(OptionRow.pick(I18n.t("Cor da imagem"), [[0, I18n.t("Automática")], [1, I18n.t("Limpa")], [2, I18n.t("De TV")]], int(AppSettings.fight_image), func(v: int):
		AppSettings.fight_image = v as AppSettings.FightImage
		save()))
	if not open:
		list.add(OptionRow.pick(I18n.t("Atletas no confronto"), _typed(VersusCard.faces()), AppSettings.versus_face, func(v: int): VersusCard.pick(str(v)),
			I18n.t("A tela dos dois, antes da entrada.")))
	StudioRows.add(list, open, func(): _tell(live, "placar"))
	return list
