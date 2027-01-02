class_name GraphicsPage
extends RefCounted
## A página de gráficos, a mesma nas Opções e na pausa da luta: o nível geral, o teste do aparelho, a ajuda por
## queixa ("a luta engasga") e cada item no seu assunto, com o peso dele em barras. Os itens e o que cada um liga
## são de GraphicsOptions; aqui só mora como eles se explicam e se acertam.

const FightQuality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const LEVEL_NAMES := ["Desempenho", "Equilibrado", "Alto", "Ultra"]
const WHERE := ["na placa de vídeo", "no processador", "na memória"]
## O que incomoda, com a frase de quem reclama. Mexe nos itens que trazem essa marca em `symptom`.
const GRIPES := [
	["engasga", "A luta engasga", "Deixa mais leve o que mais pesa. Aperte de novo se não bastar."],
	["esquenta", "O aparelho esquenta", "Segura os quadros e a placa de vídeo. Aperte de novo se não bastar."],
	["borrado", "A imagem está borrada", "Sobe a resolução e tira os desfoques."],
	["escuro", "Está escuro demais", "Clareia a luta."],
	["fecha", "O jogo fecha sozinho", "Solta memória: corpo, cabelo, torcida e texturas mais leves."],
]
## A luta de amostra se aproxima do assunto: o rosto nos atletas, a arena inteira na arena.
const SCENES := {"Atletas": "rosto", "Arena": "arena"}
## [placa de vídeo, processador, memória] de 0 a 3, e as queixas que o item resolve. Vale para o item que a tabela de
## GraphicsOptions não descreve.
const CARE := {
	"resolucao": [[3, 0, 2], ["engasga", "esquenta", "borrado"]],
	"quadros": [[2, 2, 0], ["esquenta"]],
	"brilho": [[0, 0, 0], ["escuro"]],
	"suavizacao": [[2, 0, 1], ["engasga"]],
	"sombras": [[2, 1, 1], ["engasga", "esquenta"]],
	"oclusao": [[2, 0, 0], ["engasga", "esquenta"]],
	"rebatida": [[1, 0, 0], ["engasga"]],
	"corpo": [[2, 1, 3], ["engasga", "fecha"]],
	"cabelo": [[2, 1, 1], ["engasga", "fecha"]],
	"torcida": [[2, 3, 2], ["engasga", "esquenta", "fecha"]],
	"luzes": [[2, 1, 0], ["engasga", "esquenta"]],
	"efeitos": [[1, 2, 0], ["engasga"]],
	"foco": [[2, 0, 0], ["engasga", "borrado"]],
	"rastro": [[1, 0, 0], ["borrado"]],
	"clarao": [[1, 0, 0], ["engasga"]],
	"tremor": [[0, 0, 0], []],
}

static var _open := {}
## Os ajustes de antes de cada ajuda, para desfazer uma por vez.
static var _undo: Array[Dictionary] = []


# --- Itens -------------------------------------------------------------------------------------

static func items() -> Array:
	var out := GraphicsOptions.items()
	for it: Dictionary in out:
		var plain: Array = CARE.get(it.key, [[0, 0, 0], []])
		it["cost"] = it.get("cost", plain[0])
		it["symptom"] = it.get("symptom", plain[1])
		it["part"] = String(GraphicsOptions.TABLE[it.key][0])
	return out


## Gosto de cada um, não peso de imagem: trocar o nível geral não mexe nestes.
static func taste(it: Dictionary) -> bool:
	return it.key == "quadros" or int((it.cost as Array).max()) == 0


## De 0 (o mais leve) a 1 (o mais pesado), com o valor de agora.
static func share(it: Dictionary) -> float:
	match String(it.key):
		"resolucao":
			return clampf(_ratio(int(it.value)) / 2.0, 0.05, 1.0)
		"quadros":
			return 1.0 if int(it.value) == 0 else clampf(int(it.value) / 120.0, 0.1, 1.0)
	var spots := _spots(it)
	return float(maxi(spots.find(int(it.value)), 0)) / maxi(spots.size() - 1, 1)


static func _spots(it: Dictionary) -> Array:
	return (it.values as Array).map(func(v: Array) -> int: return int(v[0]))


## Pontos da luta por ponto da tela, em cada lado. Na resolução automática quem sabe é o nível.
static func _ratio(picked: int) -> float:
	if picked > 0:
		return picked / 100.0
	var phone := GraphicsOptions.handheld()
	var view := Vector2(DisplayServer.window_get_size()).max(Vector2(360, 360))
	var q := FightQuality.new(AppSettings.fight_quality, phone, AppSettings.graphics_profile(phone))
	# `resolution` responde pela escolha da pessoa, e aqui não há uma.
	return q.resolution(view, Vector2.ONE).x / view.x


## Quanto tudo junto pede de cada parte do aparelho: 1 é tudo no máximo.
static func load_of(list: Array) -> Array[float]:
	var now: Array[float] = [0.0, 0.0, 0.0]
	var top := [0.0, 0.0, 0.0]
	for it: Dictionary in list:
		var s := share(it)
		for i in 3:
			now[i] += float(it.cost[i]) * s
			top[i] += float(it.cost[i])
	for i in 3:
		now[i] = now[i] / maxf(top[i], 1.0)
	return now


static func _weight(it: Dictionary) -> int:
	var most := int((it.cost as Array).max())
	return -1 if most == 0 else clampi(ceili(most * share(it) - 0.05), 0, 3)


## "Pesa muito na placa de vídeo."
static func _said(it: Dictionary) -> String:
	var most := int((it.cost as Array).max())
	if most == 0:
		return ""
	var at := PackedStringArray()
	for i in 3:
		if int(it.cost[i]) == most:
			at.append(I18n.t(WHERE[i]))
	return I18n.t(["Pesa pouco %s.", "Pesa %s.", "Pesa muito %s."][most - 1]) % I18n.t(" e ").join(at)


# --- Página ------------------------------------------------------------------------------------

static func build(live := {}) -> OptionList:
	var list := OptionList.new()
	var in_fight := live.has("fight")
	list.foot = LoadBars.new()
	var general := list.add(OptionRow.pick(I18n.t("Qualidade"), _levels(), _level_now(), func(id: String):
		if id != GraphicsOptions.MINE:
			use_level(id)
			_changed(list, live),
		I18n.t("Muda todos os itens de uma vez. Para este aparelho, a automática usa o nível %s.") % I18n.t(LEVEL_NAMES[FightQuality.resolve(FightQuality.AUTO, GraphicsOptions.handheld())])))
	general.name = "Qualidade"
	if in_fight:
		var ran := FrameLog.stats()
		if not ran.is_empty():
			list.add_child(DuelSheet.facts([[I18n.t("Nesta luta"), I18n.t("%d quadros, %d nos lances pesados") % [ran.fps, ran.low]]]))
	else:
		list.add(OptionRow.go(I18n.t("Achar o melhor para este aparelho"), _find_best.bind(list),
			I18n.t("Roda uma luta em cada nível e fica com o mais alto que não engasga. Leva cerca de um minuto.")))
		list.add(OptionRow.go(I18n.t("Testar os ajustes de agora"), _try_now.bind(list),
			I18n.t("Roda uma luta do jeito que está e diz quantos quadros saem e o que está segurando.")))
	_help(list, live)
	_window(list)
	var group := ""
	for it: Dictionary in items():
		if it.group != group:
			if group != "":
				_close(list, live, group)
			group = it.group
			var f := list.fold(group, bool(_open.get(group, _open.is_empty() and it.part == "Desempenho")))
			f.set_meta(&"group", group)
			f.set_meta(&"scene", SCENES.get(it.part, "trocacao"))
			if it.part == "Imagem":
				_filter(list, live)
		_item(list, live, it)
	if group != "":
		_close(list, live, group)
	_old_switches(list)
	list.unfolded.connect(func(row: OptionRow):
		_open[row.title] = row.opened
		_sync(list))
	_sync(list)
	return list


static func _item(list: OptionList, live: Dictionary, it: Dictionary) -> void:
	var key := String(it.key)
	var pc := GameOptions._pc()
	var said := [String(it.hint), _said(it)]
	if not it.live and live.has("fight"):
		said.append(I18n.t("Vale quando a luta voltar."))
	var row := list.add(OptionRow.pick(it.title, it.values, int(it.value), func(v: int):
		GraphicsOptions.choose(key, v)
		if pc != null and key == "quadros":
			pc.apply_frame_limit()
		_changed(list, live), " ".join(said.filter(func(x: String) -> bool: return x != ""))))
	row.set_meta(&"item", key)
	row.set_meta(&"scene", SCENES.get(it.part, "trocacao"))


static func _changed(list: OptionList, live: Dictionary) -> void:
	_sync(list)
	GameOptions._tell(live, "graficos")


static func _close(list: OptionList, live: Dictionary, group: String) -> void:
	if group == I18n.t("Desempenho"):
		list.add(OptionRow.toggle(I18n.t("Contador de quadros"), AppSettings.fps_counter, func(on: bool):
			AppSettings.fps_counter = on
			GameOptions.save()
			PerfPanel.sync(UIManager.main), I18n.t("O número de quadros por segundo fica no canto da tela.")))
	_reset_row(list, live, group)


## Volta os itens de um assunto ao nível geral. Só aparece quando há o que voltar.
static func _reset_row(list: OptionList, live: Dictionary, group: String) -> void:
	var row := list.add(OptionRow.go(I18n.t("Voltar estes ao nível"), func():
		for it: Dictionary in items():
			if it.group == group:
				_forget(it.key)
		GraphicsOptions._changed()
		_changed(list, live), "", ""))
	row.set_meta(&"reset", group)


static func _forget(key: String) -> void:
	(GraphicsOptions._mine[GraphicsOptions.handheld()] as Dictionary).erase(key)


## O filtro de imagem do jogo ou um feito na Oficina.
static func _filter(list: OptionList, live: Dictionary) -> void:
	list.add(OptionRow.pick(I18n.t("Filtro"), ImageFilter.names(), ImageFilter.current(), func(k: String):
		ImageFilter.use(k)
		GameOptions._tell(live, "graficos"), I18n.t("A cor e a textura da luta inteira. Não pesa.")))
	if not live.has("fight"):
		list.add(OptionRow.go(I18n.t("Criar um filtro"), UIManager.push.bind("workshop", {"kind": "filtro"})))


## A janela do computador.
static func _window(list: OptionList) -> void:
	var pc := GameOptions._pc()
	if pc == null:
		return
	var f := list.fold(I18n.t("Tela"), bool(_open.get(I18n.t("Tela"), false)))
	f.set_meta(&"scene", "trocacao")
	list.add(OptionRow.toggle(I18n.t("Tela cheia"), pc.fullscreen(), func(_on: bool): pc.toggle_fullscreen(), I18n.t("F11 em qualquer lugar do jogo.")))
	list.add(OptionRow.pick(I18n.t("Tamanho da interface"), [[0, I18n.t("Compacto")], [1, I18n.t("Normal")], [2, I18n.t("Grande")]], pc.scale_index, func(i: int):
		pc.scale_index = i
		pc._save()
		UIManager.main._update_layout()))
	if OS.has_feature("cage_pc") or ArenaRender.advanced():
		list.add(OptionRow.pick(I18n.t("Motor de imagem"), [[false, I18n.t("Avançado")], [true, I18n.t("Compatível")]], pc.plain_image, func(plain: bool):
			pc.plain_image = plain
			pc._save(), I18n.t("Avançado pede placa com Vulkan ou DirectX 12. Vale na próxima vez que abrir o jogo.")))


## Chaves de versões antigas: só aparecem para quem as desligou e quer a luz de volta.
static func _old_switches(list: OptionList) -> void:
	if AppSettings.cinema and AppSettings.mat_shadows:
		return
	list.head(I18n.t("Desligado numa versão anterior"))
	if not AppSettings.cinema:
		list.add(OptionRow.toggle(I18n.t("Luz e câmera de cinema"), false, func(on: bool):
			AppSettings.cinema = on
			GameOptions.save()))
	if not AppSettings.mat_shadows:
		list.add(OptionRow.toggle(I18n.t("Sombras na lona"), false, func(on: bool):
			AppSettings.mat_shadows = on
			GameOptions.save()))


static func _sync(list: OptionList) -> void:
	var now := {}
	var own := {}
	for it: Dictionary in items():
		now[it.key] = it
		if it.mine:
			own[it.group] = int(own.get(it.group, 0)) + 1
	var lit := true
	for row in list.rows():
		if row.kind == OptionRow.Kind.FOLD:
			lit = row.opened
			if row.has_meta(&"group"):
				var n := int(own.get(row.get_meta(&"group"), 0))
				row.values = [[0, "" if n == 0 else (I18n.t("1 mudado") if n == 1 else I18n.t("%d mudados") % n)]]
				row.set_value(0)
		elif row.name == &"Qualidade":
			row.values = _levels()
			row.set_value(_level_now())
		elif row.has_meta(&"item"):
			var it: Dictionary = now.get(row.get_meta(&"item"), {})
			if not it.is_empty():
				row.set_value(_shown(it.key, int(it.value)))
				row.weight = _weight(it)
				row.own = it.mine
		elif row.has_meta(&"reset"):
			row.visible = lit and own.has(row.get_meta(&"reset"))
			row.values = [[0, I18n.t(LEVEL_NAMES[FightQuality.level_for(GraphicsOptions.handheld())])]]
			row.set_value(0)
		elif row.has_meta(&"undo"):
			row.visible = lit and not _undo.is_empty()
	if list.foot is LoadBars:
		(list.foot as LoadBars).show_load(load_of(now.values()))


# --- Nível geral -------------------------------------------------------------------------------

## No computador, sem escolha própria, quem manda no limite de quadros é o ajuste da janela.
static func _shown(key: String, now: int) -> int:
	var pc := GameOptions._pc()
	if key == "quadros" and pc != null and not GraphicsOptions.picked(key):
		return AppSettings.frame_limit(false, pc.FRAME_LIMITS[pc.frame_index])
	return now


static func _levels() -> Array:
	var out := GraphicsOptions.presets()
	out[0] = ["auto", I18n.t("Automática")]
	if _level_now() == GraphicsOptions.MINE:
		out.append([GraphicsOptions.MINE, I18n.t("Do seu jeito")])
	return out


static func _level_now() -> String:
	var phone := GraphicsOptions.handheld()
	for it: Dictionary in items():
		if it.mine and not taste(it):
			return GraphicsOptions.MINE
	match AppSettings.graphics_profile(phone):
		AppSettings.GraphicsProfile.MAXIMUM:
			return "maximo"
		AppSettings.GraphicsProfile.DETAIL:
			return "equilibrado" if phone else "ultra"
		AppSettings.GraphicsProfile.SPEED:
			return "leve" if phone else "alto"
	return "auto" if AppSettings.fight_quality < 0 else String(GraphicsOptions.PRESETS[clampi(AppSettings.fight_quality, 0, 3) + 1][0])


static func use_level(id: String) -> void:
	var kept := {}
	for it: Dictionary in items():
		if it.mine and taste(it):
			kept[it.key] = int(it.value)
	GraphicsOptions.use_preset(id)
	for key: String in kept:
		GraphicsOptions.choose(key, kept[key])


# --- O que está incomodando --------------------------------------------------------------------

static func _help(list: OptionList, live: Dictionary) -> void:
	var words := I18n.t("O que está incomodando?")
	var f := list.fold(words, bool(_open.get(words, false)))
	f.set_meta(&"scene", "trocacao")
	for g: Array in GRIPES:
		var row := list.add(OptionRow.go(I18n.t(g[1]), Callable(), I18n.t(g[2])))
		row.set_meta(&"gripe", g[0])
		row._act = _ease.bind(list, live, row)
	var back := list.add(OptionRow.go(I18n.t("Desfazer"), func():
		if not _undo.is_empty():
			GraphicsOptions._mine[GraphicsOptions.handheld()] = _undo.pop_back()
			GraphicsOptions._changed()
			_quiet(list)
			_changed(list, live), I18n.t("Volta os ajustes de antes da última ajuda.")))
	back.set_meta(&"undo", true)


static func _quiet(list: OptionList) -> void:
	for row in list.rows():
		if row.has_meta(&"gripe"):
			row.values = [[0, ""]]
			row.set_value(0)


static func _ease(list: OptionList, live: Dictionary, row: OptionRow) -> void:
	var before: Dictionary = (GraphicsOptions._mine[GraphicsOptions.handheld()] as Dictionary).duplicate()
	var done := relieve(row.get_meta(&"gripe"))
	_quiet(list)
	if done.is_empty():
		row.values = [[0, I18n.t("No limite")]]
		row.hint = I18n.t("Estes ajustes já estão no fim do caminho.")
	else:
		_undo.append(before)
		row.values = [[0, I18n.t("1 mudado") if done.size() == 1 else I18n.t("%d mudados") % done.size()]]
		row.hint = ". ".join(done.map(func(d: Array) -> String: return "%s: %s" % [d[0], d[2]])) + "."
	row.set_value(0)
	_changed(list, live)
	list.hinted.emit(row.hint)


## Mexe um passo nos itens que mais contam para a queixa e devolve [[título, antes, agora], ...].
static func relieve(what: String) -> Array:
	var most := 1 if what == "escuro" else 3
	var able: Array = items().filter(func(it: Dictionary) -> bool: return what in it.symptom and _next(it, what) >= 0)
	able.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _worth(x, what) > _worth(y, what))
	var out: Array = []
	for it: Dictionary in able.slice(0, most):
		var to := _next(it, what)
		GraphicsOptions.choose(it.key, to)
		var pc := GameOptions._pc()
		if pc != null and it.key == "quadros":
			pc.apply_frame_limit()
		out.append([it.title, _name_of(it, int(it.value)), _name_of(it, to)])
	return out


static func _name_of(it: Dictionary, v: int) -> String:
	for o: Array in it.values:
		if int(o[0]) == v:
			return String(o[1])
	return str(v)


## Sobe a imagem ou alivia o aparelho? Desfoque (o assunto da câmera) é o que se tira de uma imagem borrada.
static func _raises(it: Dictionary, what: String) -> bool:
	return what == "escuro" or (what == "borrado" and it.part != "Câmera")


static func _worth(it: Dictionary, what: String) -> float:
	var s := share(it)
	match what:
		"engasga":
			return maxf(float(it.cost[0]), float(it.cost[1])) * s
		"esquenta":
			return (float(it.cost[0]) + float(it.cost[1])) * s + (2.0 if it.key == "quadros" else 0.0)
		"fecha":
			return float(it.cost[2]) * s
		"borrado":
			return 4.0 if it.key == "resolucao" else (2.0 + s if it.part == "Câmera" else 1.0 - s)
	return 2.0 if it.key == "brilho" else 1.0


## O valor um passo adiante para esta queixa, ou -1 quando o item já deu o que podia.
static func _next(it: Dictionary, what: String) -> int:
	var spots := _spots(it)
	var now := int(it.value)
	var up := _raises(it, what)
	match String(it.key):
		"resolucao":
			var r := _ratio(now) * 100.0
			var near := spots.filter(func(v: int) -> bool: return v > 0 and (v > r * 1.08 and v <= 150 if up else v < r * 0.94))
			return -1 if near.is_empty() else int(near.min() if up else near.max())
		"quadros":
			# Só para valores que a tela divide por inteiro: 45 numa tela de 60 anda aos trancos.
			var hz := DisplayServer.screen_get_refresh_rate()
			if not is_finite(hz) or hz < 30.0:
				hz = 60.0
			var top := now if now > 0 else 1000
			var even := spots.filter(func(v: int) -> bool: return v > 0 and v < top and absf(hz / v - roundf(hz / v)) < 0.04)
			return -1 if even.is_empty() else int(even.max())
	var i := spots.find(now) + (1 if up else -1)
	if what == "escuro" and now >= 120:
		return -1
	return int(spots[i]) if i >= 0 and i < spots.size() else -1


# --- Testes ------------------------------------------------------------------------------------

## A tela inteira vira a luta que está sendo medida, com a fita de espera no pé.
static func _stand(words: String) -> Dictionary:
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
	var line := PosterLabel.make(words, 46, UIColors.D_TEXT, 104.0)
	foot.add_child(line)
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
	return {"host": host, "line": line, "tape": tape, "layer": layer}


static func _leave(stand: Dictionary) -> void:
	var layer: Control = stand.layer
	layer.remove_meta(&"hold")
	if UIManager.top_modal() == layer:
		UIManager.close_modal()


static func _find_best(list: OptionList) -> void:
	var stand := _stand(I18n.t("Medindo"))
	var got: Dictionary = await GraphicsOptions.device_test(stand.host, func(what: String, part: float):
		stand.line.text = I18n.t("Medindo") + " · " + I18n.t(what)
		stand.tape.fixed = part)
	_leave(stand)
	if is_instance_valid(list):
		_sync(list)
	_found(list, got)


## O nível escolhido e quantos quadros cada um deu. Tocar num deles troca.
static func _found(list: OptionList, got: Dictionary) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 480
	var names := GraphicsOptions.presets()
	var of := func(id: String) -> String:
		for p: Array in names:
			if p[0] == id:
				return p[1]
		return id
	v.add_child(PosterLabel.make(of.call(String(got.preset)), 86, UIColors.TEXT, 118.0))
	v.add_child(UIKit.label(String(got.text), "", true))
	var rows := OptionList.new()
	for level: int in got.niveis:
		var t: Dictionary = got.niveis[level]
		if t.is_empty():
			continue
		var id := String(GraphicsOptions.PRESETS[level + 1][0])
		var said := I18n.t("%d quadros") % roundi(1000.0 / maxf(float(t.media), 0.001))
		var row := rows.add(OptionRow.go(of.call(id), func():
			use_level(id)
			if is_instance_valid(list):
				_sync(list)
			UIManager.close_modal(), "", said + ", " + I18n.t("em uso") if id == got.preset else said))
		if id == got.preset:
			row.name = "PCDefault"
	v.add_child(rows)
	v.add_child(UIKit.button(I18n.t("Pronto"), "PrimaryButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


static func _try_now(list: OptionList) -> void:
	var stand := _stand(I18n.t("Testando"))
	var bench := FightBench.new()
	bench.frames = 75
	(stand.host as Control).add_child(bench)
	bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bench.unleash()
	stand.tape.fixed = 0.08
	await bench.meet()
	stand.tape.fixed = 0.3
	var full: Dictionary = await bench._scene("trocacao")
	# A mesma luta com metade dos pontos: se quase não muda, quem segura é o processador.
	stand.tape.fixed = 0.66
	bench._half = true
	var half: Dictionary = await bench._scene("trocacao")
	bench._half = false
	stand.tape.fixed = 1.0
	bench.settle()
	bench.queue_free()
	_leave(stand)
	verdict(list, read(full, half, GraphicsOptions.value("quadros")))


## O que a medição quer dizer. `want` é o limite de quadros escolhido (0 é sem limite).
static func read(full: Dictionary, half: Dictionary, want: int) -> Dictionary:
	if full.quadro_ms.is_empty():
		return {}
	var hz := DisplayServer.screen_get_refresh_rate()
	if not is_finite(hz) or hz < 30.0:
		hz = 60.0
	var goal := minf(hz, want) if want > 0 else hz
	var ms := float(full.quadro_ms.media)
	var one := {"cenas": {"trocacao": full}}
	var holds := 0
	for n: int in [120, 90, 60, 45, 40, 30]:
		if n <= roundi(goal) and FightBench.holds(one, n):
			holds = n
			break
	var guilty := -1
	if not half.quadro_ms.is_empty():
		guilty = 0 if float(half.quadro_ms.media) < ms * 0.8 else 1
	return {"fps": roundi(1000.0 / maxf(ms, 0.001)), "low": roundi(1000.0 / maxf(float(full.quadro_ms.p95), 0.001)), "goal": roundi(goal),
		"holds": holds, "ok": FightBench.holds(one, goal), "guilty": guilty, "size": full.resolucao}


static func verdict(list: OptionList, got: Dictionary) -> void:
	if got.is_empty():
		return
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 480
	v.add_child(PosterLabel.make(I18n.t("%d quadros") % got.fps, 86, UIColors.TEXT, 118.0))
	var words := I18n.t("Segura os %d quadros por segundo pedidos.") % got.goal
	if not got.ok:
		words = I18n.t("Não segura 30 quadros por segundo.") if got.holds == 0 else I18n.t("Segura %d quadros por segundo, e o ajuste pede %d.") % [got.holds, got.goal]
	v.add_child(UIKit.label(words, "", true))
	var box := FightBench.machine()
	var who := PackedStringArray()
	for part: String in [String(box.aparelho), String(box.video)]:
		if part != "" and part != "GenericDevice":
			who.append(part)
	v.add_child(DuelSheet.facts([
		[I18n.t("Nos lances pesados"), I18n.t("%d quadros") % got.low],
		[I18n.t("Quem está segurando"), "" if got.ok or got.guilty < 0 else I18n.t(LoadBars.PARTS[got.guilty])],
		[I18n.t("Resolução da luta"), "%d × %d" % [got.size[0], got.size[1]]],
		[I18n.t("Este aparelho"), ", ".join(who)],
		[I18n.t("Tela"), "%d Hz" % roundi(float(box.hz)) if float(box.hz) > 0.0 else ""]]))
	if got.ok:
		v.add_child(UIKit.button(I18n.t("Pronto"), "PrimaryButton", UIManager.close_modal))
	else:
		v.add_child(UIKit.button(I18n.t("Aliviar e testar de novo"), "PrimaryButton", func():
			var before: Dictionary = (GraphicsOptions._mine[GraphicsOptions.handheld()] as Dictionary).duplicate()
			if not relieve("engasga").is_empty():
				_undo.append(before)
			if is_instance_valid(list):
				_sync(list)
			UIManager.close_modal()
			_try_now(list)))
		v.add_child(UIKit.button(I18n.t("Deixar assim"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)
