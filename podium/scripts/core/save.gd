class_name Save
extends RefCounted
## Progresso, recordes e opções em user://podium.json.

const PATH := "user://podium.json"
static var dry := false            # testes não gravam o progresso
static var d := {"opcoes": {"dif": 1, "quality": 2, "fps": 3, "ajuste": 0, "placa": "", "fx": 0.9, "music": 0.6, "crowd": 0.8, "full": false, "mouse": 1.0, "vibra": 0.8, "stick": 1.0, "dead": 0.18, "curva": 1, "invert": false, "icons": 0,
	"dur": 1, "percurso": 0, "edicao": 0, "disputa": 0, "rival_livre": "ARG", "cam": 0, "tremor": 1.0, "ritmo": 1.0, "ajuda": 1, "aux_pos": 0, "aux_dir": 0, "aux_exec": 0, "aux_tempo": 0, "aux_eq": 0, "janela": 0, "texto": 1.0, "cores": 0, "contraste": false, "alterna": false, "voz": false, "legenda": false, "corre": false,
	"reconstrucao": 0, "perfil_cor": 0, "clima": 0, "gramado": 0, "estavel": false, "fov_pov": 1, "bola_visivel": false, "dicas": 1, "quadro": 0, "placas": 0.92, "calmo": false,
	"escala_3d": 0, "escala_min": 0, "nitidez_fsr": 0, "msaa": 0, "anisotropia": 0, "detalhe_3d": 0, "janela_px": 0,
	"sombra": 0, "luz": 0, "reflexo": 0, "ar": 0, "sinc": 0, "limite": 6, "imped": true, "vantagem": true, "cartoes": 1, "hora": 0, "piso_tenis": 0, "publico": 1, "alvo_passe": true, "radar": true, "tv_dist": 1, "tv_alt": 1,
	"replay": 0, "rastro": false, "cortes": true, "festa": 0, "arena": true, "locutor": 0.8,
	"borrao": 1, "sede_3d": 0, "ritmo_unico": false, "trilha": 0}, "elencos": {}, "colecoes": {}, "controles": {}, "recordes": {}, "marcas": {}, "atletas": {}, "elite": {}, "series": {}, "jogos": {}, "total": {}, "historico": {}, "vida": {}, "uniformes": {}, "escala": {}}


static var padrao: Dictionary = (d["opcoes"] as Dictionary).duplicate(true)      # para "Restaurar padrão"


## O jogo já se chamou Pódio e gravava em outra pasta: traz o progresso de lá na primeira vez.
static func _bring_old() -> void:
	if FileAccess.file_exists(PATH):
		return
	var old := OS.get_user_data_dir().get_base_dir().path_join("Pódio").path_join("podio.json")
	if FileAccess.file_exists(old):
		DirAccess.copy_absolute(old, ProjectSettings.globalize_path(PATH))


static func read() -> void:
	_bring_old()
	if FileAccess.file_exists(PATH):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if v is Dictionary:
			for k: String in v:
				if d.has(k) and d[k] is Dictionary and v[k] is Dictionary:
					(d[k] as Dictionary).merge(v[k], true)
	_atualiza(d["opcoes"])
	apply()


## Quem vem de versão anterior à 2.1 tinha a imagem presa a 60 quadros por padrão: passa para a meta de 120.
## A qualidade escolhida fica; `placa` recebe o nome da placa para que a primeira abertura não a troque.
static func _atualiza(o: Dictionary) -> void:
	if int(o.get("ajuste", 0)) >= 21:
		return
	if FileAccess.file_exists(PATH):
		if int(o["fps"]) == 2:
			o["fps"] = 3
		if int(o["limite"]) == 0:
			o["limite"] = 6
		if o.has("vsync") and not bool(o["vsync"]):
			o["sinc"] = 2
		if str(o.get("placa", "")) == "" and DisplayServer.get_name() != "headless":
			o["placa"] = RenderingServer.get_video_adapter_name()
	o.erase("vsync")
	o["ajuste"] = 21


## Primeira vez neste computador (ou placa trocada): escolhe a qualidade pela placa de vídeo e liga a resolução automática a
## 120 quadros. Depois disso só a pessoa muda.
static func conhece_placa() -> void:
	if dry or DisplayServer.get_name() == "headless":
		return
	var nome := RenderingServer.get_video_adapter_name()
	if nome == "" or str(d["opcoes"].get("placa", "")) == nome:
		return
	d["opcoes"]["placa"] = nome
	d["opcoes"]["quality"] = Gfx.sugere(nome, RenderingServer.get_video_adapter_type())
	if int(opt("fps")) == 0:
		d["opcoes"]["fps"] = 3
	write()
	apply()


static func write() -> void:
	if dry:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


## Regras transitórias de uma sala. Não entram na gravação de progresso.
static var session_rules := {}


static func opt(k: String) -> Variant:
	if session_rules.has(k):
		return session_rules[k]
	return d["opcoes"][k]


static func set_session(rules: Dictionary) -> void:
	session_rules = rules
	_surface()
	Regulamento.pela_opcao(int(opt("edicao")))


static func end_session() -> void:
	if not session_rules.is_empty():
		set_session({})


static func _surface() -> void:
	FieldWeather.mode = int(opt("clima"))
	Grass.mowing = int(opt("gramado"))


static func apply() -> void:
	Gfx.configure(d["opcoes"])
	TvCam.perto_k = [0.84, 1.0, 1.22][clampi(int(opt("tv_dist")), 0, 2)]
	TvCam.alto_k = [0.76, 1.0, 1.30][clampi(int(opt("tv_alt")), 0, 2)]
	Stage.publico = [1.14, 1.0, 0.5, 0.0][clampi(int(opt("publico")), 0, 3)]
	Sfx.vol_fx = float(opt("fx"))
	Sfx.vol_music = float(opt("music"))
	Sfx.vol_crowd = float(opt("crowd"))
	Locutor.volume = float(opt("locutor"))
	Ctl.mouse_sens = float(opt("mouse"))
	Ctl.vibra = float(opt("vibra"))
	Ctl.stick_sens = float(opt("stick"))
	Ctl.dead = clampf(float(opt("dead")), 0.0, 0.70)
	Ctl.curve = clampi(int(opt("curva")), 0, Ctl.CURVES.size() - 1)
	Ctl.invert = bool(opt("invert"))
	Ctl.icons = int(opt("icons"))
	Ctl.configure_aids(d["opcoes"])
	Ctl.toggle = bool(opt("alterna"))
	Ctl.auto_run = bool(opt("corre"))
	TvCam.mode = clampi(int(opt("cam")), 0, TvCam.MODES.size() - 1)
	Gfx.bounce = clampi(int(opt("luz")), 0, Gfx.LIGHTS.size() - 1)
	Gfx.mirror = clampi(int(opt("reflexo")), 0, Gfx.MIRRORS.size() - 1)
	Gfx.air = clampi(int(opt("ar")), 0, Gfx.AIRS.size() - 1)
	Gfx.profile = clampi(int(opt("perfil_cor")),0,Gfx.GRADES.size()-1)
	Borrao.nivel = clampi(int(opt("borrao")), 0, Borrao.NAMES.size() - 1)
	_surface()
	TvCam.steady = bool(opt("estavel"))
	TvCam.eye_angle = [62.0, 76.0, 89.0][clampi(int(opt("fov_pov")),0,2)]
	TvCam.track_ball = bool(opt("bola_visivel"))
	TvCam.shake_k = 0.0 if TvCam.steady else float(opt("tremor"))
	Hud.contrast = bool(opt("contraste"))
	Hud.voice = bool(opt("voz"))
	Hud.tips = int(opt("dicas"))
	Hud.board_mode = int(opt("quadro"))
	Hud.plate = float(opt("placas"))
	Hud.calm = bool(opt("calmo"))
	Sfx.captions = bool(opt("legenda"))
	Locutor.announcements = bool(opt("arena"))
	Ctl.load_map(d["controles"])
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode([DisplayServer.VSYNC_MAILBOX, DisplayServer.VSYNC_ENABLED, DisplayServer.VSYNC_DISABLED][clampi(int(opt("sinc")), 0, 2)])
		Engine.max_fps = Gfx.LIMITS[clampi(int(opt("limite")), 0, Gfx.LIMITS.size() - 1)]
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(opt("full")) else DisplayServer.WINDOW_MODE_WINDOWED
		if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != bool(opt("full")):
			DisplayServer.window_set_mode(want)
		Gfx.set_window(int(opt("janela_px")), bool(opt("full")))


## Algumas provas ordenam desclassificados com um valor alto de desempate.
static func valid_mark(row: Dictionary) -> bool:
	return float(row.get("valor", 0.0)) > 0.0 and str(row["txt"]) not in ["", "sem marca", "sem tempo", "DQ", "DESCL."]


## Guarda a marca do jogador se for a melhor dele. Devolve true se bateu.
static func record(ev: Dictionary, row: Dictionary) -> bool:
	if not ev.has("rm") or not valid_mark(row):
		return false
	var v := float(row["valor"])
	var old: Dictionary = d["recordes"].get(ev["id"], {})
	var low := bool(ev.get("menor", false))
	if old.is_empty() or (v < float(old["v"]) if low else v > float(old["v"])):
		d["recordes"][ev["id"]] = {"v": v, "txt": row["txt"], "nome": Person.full(row["p"]), "pais": row["p"]["pais"]}
		return true
	return false
