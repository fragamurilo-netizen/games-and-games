class_name AppSettings
extends RefCounted
## Preferências do aparelho (não fazem parte do save da carreira).

const PATH := "user://settings.cfg"
## Velocidade da luta ao vivo: segundos de luta por segundo de tela.
const FIGHT_SPEEDS: Array[float] = [1.0, 14.0, 40.0]
## Velocidade da animação. O relógio também inclui os períodos sem golpes.
const FIGHT_MOTION: Array[float] = [0.82, 1.4, 2.4]
const FIGHT_SPEED_NAMES: Array[String] = ["Normal", "Rápida", "Muito rápida"]

## Disponível antes dos autoloads, inclusive nas sondas de controle e câmera.
static var desktop_build := OS.has_feature("cage_pc") or (OS.has_feature("editor") and "--pc" in OS.get_cmdline_user_args())

static var sound: bool = true
static var vibration: bool = true
static var sfx_volume: int = 90
## Música dos menus e das telas da noite de luta (1.56.0). Na luta em si toca só a torcida.
static var music: bool = true
static var music_volume: int = 60
## Trecho oficial da música de cada atleta na entrada, pela internet.
static var real_music: bool = true
## Narração da luta: 0 desligada, 1 só voz, 2 voz e legenda.
static var booth: int = 1
static var booth_volume: int = 100
## Rosto na tela de confronto: 0 automático, 1 modelo 3D, 2 foto ou retrato.
static var versus_face: int = 0
static var fight_speed: int = 0
## Texto ou a mesma transmissão em 2D e 3D. O identificador legado "3d" continua migrando para 2D.
const FIGHT_VIEWS: Array[String] = ["2d", "texto", "octagon3d"]
const FIGHT_VIEW_NAMES: Array[String] = ["2D", "Texto", "3D"]
static var fight_view: String = "octagon3d"
## Enquadramento de quem controla a luta em 3D: a da transmissão, uma mais fechada no corpo e uma alta, que mostra o chão.
const PLAYER_CAMERAS: Array[String] = ["Transmissão", "Perto", "Alta"]
static var player_camera := 0
## Luta em tela cheia (a escolha fica para as próximas) e o placar pequeno por cima dela.
static var fight_theater: bool = false
static var theater_score: bool = true
## A luta abre com a imagem inteira. Ligado, abre na mesa com painéis, lances e números em volta.
static var fight_panels: bool = false
## Gráficos da transmissão: enxutos (placar e um aviso por vez) ou o pacote completo, com placas e abas de números.
static var tv_full: bool = false
## Luta jogada: "jogo" (cada botão é um membro, como nos consoles) ou "painel" (botões com nome).
static var fight_controls: String = "jogo"
const FIGHT_CONTROLS := ["jogo", "painel"]
## Transições no analógico direito: "amador" empurra, "pro" faz o quarto de volta.
static var pad_level: String = "amador"
const PAD_LEVELS := ["amador", "pro"]
## Em pé, o analógico direito agarra (clinch e queda) ou soca, com o ângulo escolhendo o golpe.
static var pad_right: String = "agarrar"
const PAD_RIGHTS := ["agarrar", "socar"]
static var pad_hints: bool = true
## Nível do rival na luta jogada (`fight_level.gd`). Muda leitura, aviso e série, nunca atributo, dano ou fôlego.
static var fight_level := 2
static var pad_size := 1
static var pad_position := 1
## Só apresentação: médico, estatísticas e resultado não dependem desta preferência.
static var injuries: int = 0 # normal, reduzido, desligado

## Transições mais curtas.
static var reduce_motion: bool = false
## A abertura animada ao abrir o app (ferramentas e passeios de telas desligam; não é salvo).
static var intro: bool = true
## Idioma do jogo (I18n.LANGS). Vazio: o do aparelho na primeira abertura do app instalado;
## rodando do editor ou das ferramentas, português. `--lang=xx` na linha de comando vale antes.
static var lang: String = ""
## Nome real da organização de topo (UFC, licenciado). Desligado: a Liga Global de Combate.
static var real_ufc: bool = true
## Define o editor e as novas carreiras. Os saves guardam seu próprio universo.
static var world_real := not Edition.store
## Painel de medição no alto da tela (PerfPanel): quadros, memória e tempos da semana e do save.
static var perf_panel: bool = false
## Só os quadros por segundo, num canto da tela, para quem está acertando os gráficos.
static var fps_counter: bool = false
## Luta 2D com imagem de cinema (foco do fundo, luz de cima, suor, cor e cortes de câmera).
## Desligado fica o desenho simples, mais leve para celulares fracos.
static var cinema: bool = true
## Sombras dos lutadores na lona (4.39): a sombra do corpo no nível Desempenho e as sombras cruzadas das
## lâmpadas laterais nos outros. Desligado, a lona fica como era até a 4.38.
static var mat_shadows: bool = true
## Imagem da luta 3D: automática (limpa ao controlar o lutador, de transmissão ao assistir), sempre limpa ou
## sempre de transmissão.
enum FightImage { AUTO, CLEAN, BROADCAST }
static var fight_image := FightImage.AUTO
## Os perfis substituem temporariamente a qualidade e o teto manuais.
## As duas plataformas mantêm escolhas independentes se settings.cfg for copiado.
enum GraphicsProfile { AUTO, DETAIL, SPEED, MAXIMUM }
static var pc_profile := GraphicsProfile.AUTO
static var mobile_profile := GraphicsProfile.AUTO
static var fight_quality: int = -1 # automático, desempenho, equilibrado, alto, ultra
static var cover_filter := 1 # original, arena, preto e branco
## Listas de lutadores (ranking, equipe): "lista" ou "cards" (grade de cards com o busto).
static var roster_view: String = "lista"
## Sem os bonecos 2D: menus mostram retrato ou foto, e a luta corre só em texto.
static var no_rigs: bool = false
## 3.45: tirar o fundo de cena das fotos reais ao salvar (BackgroundCut). Fundo liso de estúdio
## já saía antes, com ou sem esta opção.
static var photo_cutout: bool = true
static var portrait_style := "realista"
## Arte dos cartazes: "leve" (foto ou retrato do atleta), "3d" (boneco posado, mais pesado) ou "sem".
static var poster_art := "leve"
## Mundo fictício: o que se troca num atleta vale em todas as carreiras (vai para "Meu pacote") ou só na aberta.
static var edit_everywhere := true
## Espaço de carreira jogado por último (1 a 3): o "Continuar" do menu abre este.
static var last_slot: int = 1
## Aparência dos menus: "claro", "escuro" ou "auto" (segue o modo do celular). A luta, a gala e a
## abertura ficam sempre no escuro. 3.36: o escuro é o padrão (o visual de jogo novo); quem já
## tinha o claro salvo passa para o escuro uma vez e pode voltar em Opções > Aparência.
static var appearance: String = "escuro"
const APPEARANCES := ["claro", "escuro", "auto"]
static var _loaded := false


static func graphics_profile(handheld: bool = OS.has_feature("mobile")) -> GraphicsProfile:
	return mobile_profile if handheld else pc_profile


## Gráficos da TV: 0 enxutos, 1 pacote completo, 2 nenhum.
static func tv_graphics() -> int:
	return 2 if not theater_score else int(tv_full)


static func set_tv_graphics(k: int) -> void:
	theater_score = k != 2
	if k < 2:
		tv_full = k == 1
	save_settings()


## A edição de computador é só em 3D: sem o desenho 2D, sem luta em texto e sem retrato desenhado.
static func only_3d() -> bool:
	return desktop_build


static func set_player_camera(i: int) -> void:
	player_camera = posmod(i, PLAYER_CAMERAS.size())
	save_settings()


static func frame_limit(handheld: bool, automatic_pc: int = 0) -> int:
	if GraphicsOptions.picked("quadros", handheld):
		return GraphicsOptions.value("quadros", handheld)
	match graphics_profile(handheld):
		GraphicsProfile.MAXIMUM:
			return 60
		GraphicsProfile.DETAIL:
			return 30 if handheld else 60
		GraphicsProfile.SPEED:
			return 60 if handheld else 120
	return 60 if handheld else automatic_pc


static func _read_profile(cfg: ConfigFile, key: String) -> GraphicsProfile:
	var value: Variant = cfg.get_value("jogo", key, GraphicsProfile.AUTO)
	if value is int and value in GraphicsProfile.values():
		return value as GraphicsProfile
	return GraphicsProfile.AUTO


static func damage_scale() -> float:
	return [1.0, 0.3, 0.0][clampi(injuries, 0, 2)]


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	_read()
	apply_lang()


static func _read(path: String = PATH) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	sound = bool(cfg.get_value("audio", "sound", sound))
	vibration = bool(cfg.get_value("audio", "vibration", vibration))
	sfx_volume = int(cfg.get_value("audio", "sfx_volume", sfx_volume))
	music = bool(cfg.get_value("audio", "music", music))
	music_volume = clampi(int(cfg.get_value("audio", "music_volume", music_volume)), 0, 100)
	booth = clampi(int(cfg.get_value("audio", "narracao", booth)), 0, 2)
	versus_face = clampi(int(cfg.get_value("luta", "rosto_confronto", versus_face)), 0, 2)
	booth_volume = clampi(int(cfg.get_value("audio", "narracao_volume", booth_volume)), 0, 100)
	real_music = bool(cfg.get_value("audio", "real_music", real_music))
	fight_speed = clampi(int(cfg.get_value("jogo", "fight_speed", fight_speed)), 0, FIGHT_SPEEDS.size() - 1)
	injuries = clampi(int(cfg.get_value("jogo", "injuries", injuries)), 0, 2)
	reduce_motion = bool(cfg.get_value("jogo", "reduce_motion", reduce_motion))
	fight_theater = bool(cfg.get_value("jogo", "luta_tela_cheia", fight_theater))
	theater_score = bool(cfg.get_value("jogo", "placar_tela_cheia", theater_score))
	fight_panels = bool(cfg.get_value("jogo", "luta_paineis", fight_panels))
	tv_full = bool(cfg.get_value("jogo", "graficos_tv_completos", tv_full))
	if not bool(cfg.get_value("jogo", "tela_limpa_463", false)) and booth == 2:
		# A legenda era o padrão. Com a tela limpa ela passa a ser escolha: a voz já conta a luta.
		booth = 1
	fight_controls = String(cfg.get_value("jogo", "controles_luta", fight_controls))
	if fight_controls not in FIGHT_CONTROLS:
		fight_controls = "jogo"
	pad_level = String(cfg.get_value("jogo", "controles_nivel", pad_level))
	if pad_level not in PAD_LEVELS:
		pad_level = "amador"
	pad_right = String(cfg.get_value("jogo", "controles_direito", pad_right))
	if pad_right not in PAD_RIGHTS:
		pad_right = "agarrar"
	pad_hints = bool(cfg.get_value("jogo", "controles_dicas", pad_hints))
	fight_level = clampi(int(cfg.get_value("jogo", "nivel_rival", 2)), 0, 4)
	pad_size = clampi(int(cfg.get_value("jogo", "toque_tamanho", 1)), 0, 2)
	pad_position = clampi(int(cfg.get_value("jogo", "toque_posicao", 1)), 0, 2)
	fight_view = String(cfg.get_value("jogo", "fight_view", fight_view))
	if fight_view not in FIGHT_VIEWS:
		fight_view = "2d"
	player_camera = clampi(int(cfg.get_value("jogo", "camera_jogador", 0)), 0, PLAYER_CAMERAS.size() - 1)
	lang = String(cfg.get_value("jogo", "lang", lang))
	world_real = bool(cfg.get_value("jogo", "mundo_real", world_real)) and not Edition.store
	real_ufc = true
	perf_panel = bool(cfg.get_value("jogo", "perf_panel", perf_panel))
	fps_counter = bool(cfg.get_value("jogo", "fps_counter", fps_counter))
	roster_view = String(cfg.get_value("jogo", "roster_view", roster_view))
	no_rigs = bool(cfg.get_value("jogo", "no_rigs", no_rigs))
	poster_art = String(cfg.get_value("jogo", "arte_cartazes", poster_art))
	if poster_art not in ["leve", "3d", "sem"]:
		poster_art = "leve"
	portrait_style = "2d" if cfg.get_value("jogo", "estilo_retratos", "realista") == "2d" else "realista"
	if only_3d():
		# Preferência antiga de 2D ou de texto, de quando o PC ainda oferecia os dois.
		fight_view = "octagon3d"
		portrait_style = "realista"
		no_rigs = false
	photo_cutout = bool(cfg.get_value("jogo", "photo_cutout", photo_cutout))
	pc_profile = _read_profile(cfg, "perfil_pc")
	mobile_profile = _read_profile(cfg, "perfil_celular")
	fight_quality = clampi(int(cfg.get_value("jogo", "qualidade_lutas", -1)), -1, 3)
	GraphicsOptions.read(cfg)
	cover_filter = clampi(int(cfg.get_value("jogo", "filtro_capa", 1)), 0, 2)
	cinema = bool(cfg.get_value("jogo", "cinema", cinema))
	mat_shadows = bool(cfg.get_value("jogo", "sombras_lona", mat_shadows))
	fight_image = clampi(int(cfg.get_value("jogo", "imagem_luta", 0)), 0, 2) as FightImage
	edit_everywhere = bool(cfg.get_value("jogo", "edicao_em_todas", edit_everywhere))
	last_slot = clampi(int(cfg.get_value("jogo", "last_slot", last_slot)), 1, 3)
	appearance = String(cfg.get_value("jogo", "appearance", appearance))
	if appearance not in APPEARANCES:
		appearance = "escuro"
	if not bool(cfg.get_value("jogo", "visual_336", false)):
		appearance = "escuro"


## Idioma salvo, o da linha de comando ou o do aparelho; aplica no TranslationServer.
static func apply_lang() -> void:
	var code := lang
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			code = a.substr(7)
	if code == "" and not OS.has_feature("template"):
		code = I18n.DEFAULT
	I18n.apply(code)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--i18n-miss="):
			I18n.log_misses = true
			I18n.miss_path = a.substr(12)


static func save_settings(path: String = PATH) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "sound", sound)
	cfg.set_value("audio", "vibration", vibration)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "narracao", booth)
	cfg.set_value("luta", "rosto_confronto", versus_face)
	cfg.set_value("audio", "narracao_volume", booth_volume)
	cfg.set_value("audio", "real_music", real_music)
	cfg.set_value("jogo", "fight_speed", fight_speed)
	cfg.set_value("jogo", "injuries", injuries)
	cfg.set_value("jogo", "reduce_motion", reduce_motion)
	cfg.set_value("jogo", "luta_tela_cheia", fight_theater)
	cfg.set_value("jogo", "placar_tela_cheia", theater_score)
	cfg.set_value("jogo", "luta_paineis", fight_panels)
	cfg.set_value("jogo", "graficos_tv_completos", tv_full)
	cfg.set_value("jogo", "tela_limpa_463", true)
	cfg.set_value("jogo", "controles_luta", fight_controls)
	cfg.set_value("jogo", "controles_nivel", pad_level)
	cfg.set_value("jogo", "controles_direito", pad_right)
	cfg.set_value("jogo", "controles_dicas", pad_hints)
	cfg.set_value("jogo", "nivel_rival", fight_level)
	cfg.set_value("jogo", "toque_tamanho", pad_size)
	cfg.set_value("jogo", "toque_posicao", pad_position)
	cfg.set_value("jogo", "fight_view", fight_view)
	cfg.set_value("jogo", "camera_jogador", player_camera)
	cfg.set_value("jogo", "lang", lang)
	cfg.set_value("jogo", "mundo_real", world_real)
	cfg.set_value("jogo", "perf_panel", perf_panel)
	cfg.set_value("jogo", "fps_counter", fps_counter)
	cfg.set_value("jogo", "roster_view", roster_view)
	cfg.set_value("jogo", "no_rigs", no_rigs)
	cfg.set_value("jogo", "photo_cutout", photo_cutout)
	cfg.set_value("jogo", "estilo_retratos", portrait_style)
	cfg.set_value("jogo", "arte_cartazes", poster_art)
	cfg.set_value("jogo", "cinema", cinema)
	cfg.set_value("jogo", "sombras_lona", mat_shadows)
	cfg.set_value("jogo", "imagem_luta", int(fight_image))
	cfg.set_value("jogo", "perfil_pc", pc_profile)
	cfg.set_value("jogo", "perfil_celular", mobile_profile)
	cfg.set_value("jogo", "qualidade_lutas", fight_quality)
	GraphicsOptions.write(cfg)
	cfg.set_value("jogo", "filtro_capa", cover_filter)
	cfg.set_value("jogo", "edicao_em_todas", edit_everywhere)
	cfg.set_value("jogo", "last_slot", last_slot)
	cfg.set_value("jogo", "appearance", appearance)
	cfg.set_value("jogo", "visual_336", true)
	cfg.save(path)


## Menus no escuro? (opção "Aparência"; "auto" pergunta ao sistema, quando ele sabe dizer.)
static func dark_ui() -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--escuro":
			return true
		if a == "--claro":
			return false
	if appearance == "escuro":
		return true
	if appearance == "auto" and DisplayServer.is_dark_mode_supported():
		return DisplayServer.is_dark_mode()
	return false
