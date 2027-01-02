class_name GameOptions
extends RefCounted
## Os ajustes do jogo, página por página, escritos uma vez só: a tela de Opções e a pausa da luta mostram as
## mesmas linhas. `live` é o que a luta aberta oferece (velocidade, vista, trocar de comando sem sair dela).

const Booth := preload("res://scripts/ui/fight2d/broadcast_booth.gd")
const RivalLevel := preload("res://scripts/systems/fight_level.gd")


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
	return GraphicsPage.build(live)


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


## O rival de quem joga, de Fácil a Lenda. Muda o que ele percebe e como ataca; atributo, dano e fôlego ficam.
static func rival_level(then := Callable()) -> OptionRow:
	var names: Array = []
	for i in RivalLevel.NAMES.size():
		names.append([i, I18n.t(RivalLevel.NAMES[i])])
	return OptionRow.pick(I18n.t("Nível do rival"), names, AppSettings.fight_level, func(n: int):
		AppSettings.fight_level = n
		save()
		if then.is_valid():
			then.call(), I18n.t("Na luta que você joga: quanto ele avisa, lê e emenda. A força é a do atleta em qualquer nível."))


static func fight(live := {}) -> OptionList:
	var list := OptionList.new()
	var open := live.has("fight")
	var playing := bool(live.get("playing", false))
	# O Arcade e o sparring já dizem o nível; lá a linha não aparece.
	if not live.get("fixed_level", false):
		list.add(rival_level(func(): _tell(live, "nivel")))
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
	# Quem joga e assiste no 3D pode trocar a direção inteira: planos, cortes e lente, do jogo ou da Oficina.
	list.add(OptionRow.pick(I18n.t("Direção de câmera"), CameraKit.names(), CameraKit.current(), func(k: String):
		CameraKit.use(k)
		_tell(live, "graficos"), I18n.t("Os planos, o ritmo dos cortes e a lente na luta em 3D.")))
	if not open:
		list.add(OptionRow.go(I18n.t("Criar uma câmera"), UIManager.push.bind("workshop", {"kind": "camera"})))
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
