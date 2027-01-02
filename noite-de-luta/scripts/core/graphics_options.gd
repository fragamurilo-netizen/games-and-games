class_name GraphicsOptions
extends RefCounted
## Os ajustes de imagem da luta, um por um, no celular e no computador. O nível geral (FightQuality) preenche
## todos; mexer num item guarda só aquele, e os outros continuam seguindo o nível. A tela de opções e a pausa
## só desenham `items()`; quem desenha a luta pergunta `current()`.
##
##   for item in GraphicsOptions.items(): item.key, item.title, item.hint, item.group, item.values, item.live
##   GraphicsOptions.value("sombras")          # o valor em uso
##   GraphicsOptions.choose("sombras", 2)      # guarda; com a luta aberta vale na hora quando item.live
##   GraphicsOptions.use_preset("alto")        # volta todos os itens ao nível
##   await GraphicsOptions.device_test(tela, func(nome, parte): ...)

const SECTION := {true: "grafico_celular", false: "grafico_pc"}
const MINE := "meu"
const PRESETS := [["auto", "Automático"], ["leve", "Desempenho"], ["equilibrado", "Equilibrado"], ["alto", "Alto"],
	["ultra", "Ultra"], ["maximo", "Máximo"]]

const _STEPS := [[0, "Baixo"], [1, "Normal"], [2, "Alto"], [3, "Ultra"]]
## chave: [grupo, título, dica, valores, padrão por nível no celular, padrão por nível no PC, vale com a luta aberta, onde,
## peso [placa de vídeo, processador, memória] de 0 a 3, queixas que ele resolve]
## onde: 0 nos dois, 1 só no PC, 2 só onde o aparelho informa a bateria, 3 só no PC com a placa de
## vídeo que abre o motor avançado (`ArenaRender.full`). Os valores vão do mais leve ao mais pesado.
const TABLE := {
	"resolucao": ["Desempenho", "Resolução da luta", "É o que mais pesa na placa de vídeo. Automática acompanha o aparelho.",
		[[0, "Automática"], [50, "50%"], [60, "60%"], [75, "75%"], [85, "85%"], [100, "100%"], [125, "125%"], [150, "150%"], [200, "200%"]],
		[0, 0, 0, 0], [0, 0, 0, 0], true, 0, [3, 0, 2], ["engasga", "esquenta", "borrado"]],
	"ampliacao": ["Desempenho", "Ampliar a imagem", "Desenha a luta menor e amplia com nitidez. Só age com a resolução abaixo de 100%.",
		[[0, "Simples"], [1, "FSR 1"], [2, "FSR 2"]], [0, 0, 0, 0], [0, 0, 0, 0], true, 3, [1, 0, 0], ["borrado"]],
	"quadros": ["Desempenho", "Quadros por segundo", "30 poupa bateria. Acima de 60 só aparece em tela mais rápida.",
		[[30, "30"], [40, "40"], [45, "45"], [60, "60"], [90, "90"], [120, "120"], [0, "Sem limite"]], [60, 60, 60, 60], [0, 0, 0, 0], true, 0,
		[2, 2, 0], ["esquenta"]],
	"sincronismo": ["Desempenho", "Sincronismo com a tela", "Desligado responde mais rápido, mas a imagem pode rasgar.",
		[[0, "Desligado"], [1, "Ligado"], [2, "Adaptável"]], [1, 1, 1, 1], [1, 1, 1, 1], true, 1, [0, 0, 0], []],
	"automatico": ["Desempenho", "Aliviar quando pesar", "Se os quadros caem ou o aparelho esquenta, a luta fica mais leve sozinha e depois volta.",
		[[2, "Resolução e detalhes"], [1, "Só a resolução"], [0, "Nunca"]], [2, 2, 2, 2], [1, 1, 1, 1], true, 0, [1, 0, 0], ["engasga", "esquenta"]],
	"piso": ["Desempenho", "Resolução mínima", "Até onde o alívio automático pode descer.",
		[[50, "50%"], [60, "60%"], [70, "70%"], [85, "85%"]], [70, 70, 70, 70], [70, 70, 70, 70], true, 0, [1, 0, 0], ["engasga", "borrado"]],
	"brilho": ["Imagem", "Brilho da luta", "Para tela escura ou com muito sol.",
		[[80, "80%"], [90, "90%"], [100, "100%"], [110, "110%"], [120, "120%"], [130, "130%"]], [100, 100, 100, 100], [100, 100, 100, 100], true, 0,
		[0, 0, 0], ["escuro"]],
	"contraste": ["Imagem", "Contraste", "Mais alto separa melhor o claro do escuro.",
		[[80, "80%"], [90, "90%"], [100, "100%"], [110, "110%"], [120, "120%"]], [100, 100, 100, 100], [100, 100, 100, 100], true, 0, [0, 0, 0], []],
	"saturacao": ["Imagem", "Cor", "Mais baixo deixa a imagem sóbria. Mais alto deixa a cor viva.",
		[[80, "80%"], [90, "90%"], [100, "100%"], [110, "110%"], [120, "120%"]], [100, 100, 100, 100], [100, 100, 100, 100], true, 0, [0, 0, 0], []],
	"nitidez": ["Imagem", "Nitidez", "Realça poro, fio e costura.",
		[[0, "Suave"], [1, "Normal"], [2, "Forte"]], [1, 1, 1, 1], [1, 1, 1, 1], true, 0, [0, 0, 0], ["borrado"]],
	"suavizacao": ["Imagem", "Suavização das bordas", "Tira o serrilhado do contorno, da grade e dos fios.",
		[[0, "Desligada"], [1, "Suave"], [2, "2×"], [3, "4×"], [4, "8×"]], [0, 2, 3, 3], [0, 2, 3, 3], true, 0, [2, 0, 1], ["engasga"]],
	"taa": ["Imagem", "Suavização pelo tempo", "Junta quadros seguidos. Acalma a grade, mas pode deixar rastro no golpe.",
		[[0, "Desligada"], [1, "Ligada"]], [0, 0, 0, 0], [0, 0, 0, 0], true, 3, [1, 0, 1], ["engasga", "borrado"]],
	"texturas": ["Imagem", "Texturas", "Pele, tatuagem e uniforme de perto. É o que mais ocupa memória.",
		[[0, "Leve"], [1, "Normal"], [2, "Alta"]], [0, 1, 2, 2], [0, 1, 2, 2], false, 0, [0, 0, 3], ["fecha"]],
	"filtro": ["Imagem", "Textura vista de lado", "Mantém a lona e as marcas dela nítidas ao longe.",
		[[1, "Desligado"], [2, "2×"], [4, "4×"], [8, "8×"], [16, "16×"]], [2, 4, 4, 8], [4, 4, 8, 16], true, 0, [1, 0, 0], ["engasga", "borrado"]],
	"sombras": ["Imagem", "Sombras", "Do corpo sobre ele mesmo e sobre a lona.",
		[[0, "Só no pé"], [1, "Baixo"], [2, "Alto"], [3, "Ultra"]], [0, 1, 2, 3], [0, 1, 2, 3], true, 0, [2, 1, 1], ["engasga", "esquenta"]],
	"oclusao": ["Imagem", "Sombra de contato", "Escurece onde um corpo encosta no outro.",
		[[0, "Desligada"], [1, "Normal"], [2, "Alto"]], [0, 0, 1, 2], [0, 1, 2, 2], true, 0, [2, 0, 0], ["engasga", "esquenta"]],
	"rebatida": ["Imagem", "Luz que volta da lona", "A lona clara ilumina a perna por baixo.",
		[[0, "Desligada"], [1, "Ligada"]], [0, 0, 0, 0], [0, 0, 1, 1], true, 3, [1, 0, 0], ["engasga"]],
	"reflexos": ["Imagem", "Reflexos", "A arena aparece no que brilha: couro, plástico e lona molhada.",
		[[0, "Desligados"], [1, "Normal"], [2, "Alto"]], [0, 0, 0, 0], [0, 0, 0, 0], true, 3, [2, 0, 1], ["engasga"]],
	"corpo": ["Atletas", "Corpo e pele", "Triângulos do corpo, poros, veias e suor.", _STEPS, [0, 1, 2, 3], [0, 1, 2, 3], false, 0, [2, 1, 2], ["engasga", "fecha"]],
	"cabelo": ["Atletas", "Cabelo e barba", "A partir de Alto, fio por fio.", _STEPS, [0, 1, 2, 3], [0, 1, 2, 3], false, 0, [2, 1, 1], ["engasga", "fecha"]],
	"fios": ["Atletas", "Cabelo balança", "Cabelo e barba acompanham a cabeça no golpe.",
		[[0, "Desligado"], [1, "Ligado"]], [1, 1, 1, 1], [1, 1, 1, 1], true, 0, [0, 1, 0], ["engasga"]],
	"pano": ["Atletas", "Movimento do pano", "O calção e a camiseta mexem com o corpo.",
		[[0, "Parado"], [1, "Simples"], [2, "Completo"]], [1, 2, 2, 2], [1, 2, 2, 2], true, 0, [0, 1, 0], ["engasga"]],
	"torcida": ["Arena", "Torcida", "Quantas pessoas aparecem.", _STEPS, [0, 1, 2, 3], [0, 1, 2, 3], false, 0, [2, 1, 2], ["engasga", "esquenta", "fecha"]],
	"publico_move": ["Arena", "Torcida se mexe", "",
		[[0, "Parada"], [1, "Só a de perto"], [2, "Toda"]], [1, 2, 2, 2], [2, 2, 2, 2], true, 0, [1, 0, 0], ["esquenta"]],
	"luzes": ["Arena", "Refletores e fachos", "Caixas de luz, fachos no ar e flashes.", _STEPS, [0, 1, 2, 3], [0, 1, 2, 3], false, 0, [2, 1, 0], ["engasga", "esquenta"]],
	"nevoa": ["Arena", "Névoa da arena", "O ar entre a jaula e a arquibancada.",
		[[0, "Desligada"], [1, "Leve"], [2, "Densa"]], [0, 1, 1, 1], [0, 1, 1, 1], true, 0, [0, 0, 0], []],
	"telao": ["Arena", "Luta no telão", "O telão mostra a luta ao vivo.",
		[[0, "Imagem parada"], [1, "Normal"], [2, "Todo quadro"]], [1, 1, 1, 2], [1, 1, 1, 2], true, 0, [1, 1, 0], ["engasga", "esquenta"]],
	"marcas": ["Arena", "Marcas na lona", "Suor e sangue que ficam no chão durante a luta.",
		[[0, "Nenhuma"], [1, "As mais novas"], [2, "Todas"]], [1, 2, 2, 2], [2, 2, 2, 2], true, 0, [1, 1, 0], ["engasga"]],
	"efeitos": ["Arena", "Efeitos da luta", "Suor, sangue e poeira que voam no golpe.", _STEPS, [0, 1, 2, 3], [0, 1, 2, 3], true, 0, [1, 2, 0], ["engasga"]],
	"foco": ["Câmera", "Desfoque do fundo", "Em Suave, só nos planos fechados, como na transmissão.",
		[[0, "Desligado"], [1, "Suave"], [2, "Cinema"]], [0, 0, 1, 1], [0, 0, 1, 1], true, 0, [2, 0, 0], ["engasga", "borrado"]],
	"rastro": ["Câmera", "Borrão de movimento", "Nos golpes rápidos.",
		[[0, "Desligado"], [1, "Suave"], [2, "Normal"]], [0, 0, 1, 1], [0, 0, 1, 1], true, 0, [1, 0, 0], ["borrado"]],
	"clarao": ["Câmera", "Brilho das luzes", "O halo em volta dos refletores e do telão.",
		[[0, "Desligado"], [1, "Suave"], [2, "Normal"]], [0, 0, 1, 1], [0, 1, 1, 1], true, 0, [1, 0, 0], ["engasga"]],
	"tremor": ["Câmera", "Tremor no impacto", "",
		[[0, "Desligado"], [1, "Suave"], [2, "Normal"]], [2, 2, 2, 2], [2, 2, 2, 2], true, 0, [0, 0, 0], []],
	"bateria": ["Aparelho", "Poupar bateria", "Segura a luta em 30 quadros.",
		[[1, "Fora da tomada"], [2, "Abaixo de 20%"], [0, "Nunca"]], [2, 2, 2, 2], [0, 0, 0, 0], true, 2, [1, 1, 0], ["esquenta"]],
}

## Sobe a cada mudança: a luta aberta compara com o que já aplicou.
static var rev := 0
## {true: {chave: valor}, false: {...}}: só o que a pessoa mudou, por plataforma.
static var _mine := {true: {}, false: {}}


static func handheld() -> bool:
	return OS.has_feature("mobile")


## Os itens da plataforma, na ordem da tela, com os textos já no idioma do jogo.
static func items(phone: bool = handheld()) -> Array:
	var out := []
	for key: String in TABLE:
		var t: Array = TABLE[key]
		if not _fits(int(t[7]), phone):
			continue
		var values := []
		for v: Array in t[3]:
			# 8 amostras por ponto não cabem na memória de nenhum celular de hoje.
			if phone and key == "suavizacao" and int(v[0]) == 4:
				continue
			values.append([v[0], I18n.t(v[1])])
		out.append({"key": key, "group": I18n.t(t[0]), "title": I18n.t(t[1]), "hint": I18n.t(t[2]) if t[2] != "" else "",
			"values": values, "live": bool(t[6]), "value": value(key, phone), "mine": (_mine[phone] as Dictionary).has(key),
			"cost": (t[8] as Array).duplicate(), "symptom": (t[9] as Array).duplicate()})
	return out


static func _fits(where: int, phone: bool) -> bool:
	match where:
		1:
			return not phone
		2:
			return phone and DevicePower.known()
		3:
			return not phone and ArenaRender.full()
	return true


static func standard(key: String, level: int, phone: bool = handheld()) -> int:
	return int(TABLE[key][4 if phone else 5][clampi(level, 0, 3)])


## O valor em uso: o que a pessoa escolheu ou o do nível geral.
static func value(key: String, phone: bool = handheld()) -> int:
	var mine: Dictionary = _mine[phone]
	if mine.has(key):
		return int(mine[key])
	if key == "quadros":
		return AppSettings.frame_limit(phone)
	return _usual(key, _level(phone), phone)


## O nível escolhido à mão fica como a pessoa deixou: o alívio sozinho só nasce ligado no Automático.
static func _usual(key: String, level: int, phone: bool) -> int:
	if key == "automatico" and AppSettings.fight_quality >= 0 and AppSettings.graphics_profile(phone) == AppSettings.GraphicsProfile.AUTO:
		return 0
	return standard(key, level, phone)


## Para quem já sabe o nível desta luta (as ferramentas abrem lutas em níveis fixos).
static func current(key: String, level: int, phone: bool = handheld()) -> int:
	var mine: Dictionary = _mine[phone]
	return int(mine[key]) if mine.has(key) else _usual(key, level, phone)


static func picked(key: String, phone: bool = handheld()) -> bool:
	return (_mine[phone] as Dictionary).has(key)


static func choose(key: String, to: int, phone: bool = handheld()) -> void:
	assert(TABLE.has(key))
	_mine[phone][key] = to
	_changed()


static func preset(phone: bool = handheld()) -> String:
	if not (_mine[phone] as Dictionary).is_empty():
		return MINE
	match AppSettings.graphics_profile(phone):
		AppSettings.GraphicsProfile.MAXIMUM:
			return "maximo"
		AppSettings.GraphicsProfile.DETAIL:
			return "equilibrado" if phone else "ultra"
		AppSettings.GraphicsProfile.SPEED:
			return "leve" if phone else "alto"
	return "auto" if AppSettings.fight_quality < 0 else String(PRESETS[clampi(AppSettings.fight_quality, 0, 3) + 1][0])


static func presets() -> Array:
	return PRESETS.map(func(p: Array) -> Array: return [p[0], I18n.t(p[1])])


static func use_preset(id: String, phone: bool = handheld()) -> void:
	(_mine[phone] as Dictionary).clear()
	var profile := AppSettings.GraphicsProfile.MAXIMUM if id == "maximo" else AppSettings.GraphicsProfile.AUTO
	if phone:
		AppSettings.mobile_profile = profile
	else:
		AppSettings.pc_profile = profile
	AppSettings.fight_quality = clampi(["leve", "equilibrado", "alto", "ultra"].find(id), -1, 3)
	_changed()


static func _level(phone: bool) -> int:
	return preload("res://scripts/ui/fight2d/fight_quality.gd").level_for(phone)


static func _changed() -> void:
	rev += 1
	pace()
	AppSettings.save_settings()


## Quadros e sincronismo, que valem para o jogo inteiro. Poupando bateria a conta para em 30.
static func pace() -> void:
	var limit := value("quadros")
	if saving():
		limit = 30 if limit <= 0 else mini(limit, 30)
	Engine.max_fps = limit
	if not handheld() and DisplayServer.get_name() != "headless":
		var mode: DisplayServer.VSyncMode = [DisplayServer.VSYNC_DISABLED, DisplayServer.VSYNC_ENABLED, DisplayServer.VSYNC_ADAPTIVE][value("sincronismo")]
		if DisplayServer.window_get_vsync_mode() != mode:
			DisplayServer.window_set_vsync_mode(mode)


static func saving() -> bool:
	if not handheld() or not DevicePower.known() or DevicePower.plugged:
		return false
	match value("bateria"):
		1:
			return true
		2:
			return DevicePower.charge < 20
	return false


static func read(cfg: ConfigFile) -> void:
	for phone: bool in SECTION:
		var got := {}
		for key: String in TABLE:
			if not cfg.has_section_key(SECTION[phone], key):
				continue
			var v: Variant = cfg.get_value(SECTION[phone], key)
			if v is int and (TABLE[key][3] as Array).any(func(o: Array) -> bool: return int(o[0]) == v):
				got[key] = v
		_mine[phone] = got


static func write(cfg: ConfigFile) -> void:
	for phone: bool in SECTION:
		for key: String in _mine[phone]:
			cfg.set_value(SECTION[phone], key, _mine[phone][key])


## Mede a luta de verdade em cada nível, na própria tela, e escolhe o mais alto que segura 60 quadros por
## segundo (ou 30 no aparelho que não chega lá). `host` recebe o palco por cima e `progress` ouve (nome, 0 a 1).
static func device_test(host: Node, progress := Callable()) -> Dictionary:
	var bench: Node = preload("res://scripts/lab/fight_bench.gd").new()
	host.add_child(bench)
	if progress.is_valid():
		bench.connect("progress", progress)
	# Sem soltar o limite de quadros a medição bate no teto da tela e todo nível parece igual.
	bench.call("unleash")
	# O rosto e o cabelo dos dois atletas da medição ficam prontos antes, para não pesarem só no primeiro nível.
	await bench.call("meet")
	var got: Dictionary = await bench.call("levels")
	bench.call("settle")
	bench.queue_free()
	var best := maxi(int(got.para_60), 0)
	var fps := 60
	if int(got.para_60) < 0:
		fps = 30
		best = maxi(int(got.para_30), 0)
	var phone := handheld()
	use_preset(String(PRESETS[best + 1][0]), phone)
	if fps == 30:
		choose("quadros", 30, phone)
	var name := I18n.t(PRESETS[best + 1][1])
	return {"preset": PRESETS[best + 1][0], "fps": fps, "niveis": got.niveis,
		"text": I18n.t("Este aparelho segura %d quadros por segundo no nível %s.") % [fps, name]}
