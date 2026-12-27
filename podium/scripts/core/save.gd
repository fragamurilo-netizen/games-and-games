class_name Save
extends RefCounted
## Progresso, recordes e opções em user://podium.json.

const PATH := "user://podium.json"
static var dry := false            # testes não gravam o progresso
static var d := {"opcoes": {"dif": 1, "quality": 2, "fps": 0, "fx": 0.9, "music": 0.6, "crowd": 0.8, "full": false, "mouse": 1.0, "vibra": 0.8, "stick": 1.0, "dead": 0.18, "curva": 1, "invert": false, "icons": 0,
	"dur": 1, "torneio": 0, "cam": 0, "tremor": 1.0, "ritmo": 1.0, "ajuda": 1, "aux_pos": 0, "aux_dir": 0, "aux_exec": 0, "aux_tempo": 0, "aux_eq": 0, "janela": 0, "texto": 1.0, "cores": 0, "contraste": false, "alterna": false, "voz": false, "legenda": false, "corre": false,
	"reconstrucao": 0, "perfil_cor": 0, "clima": 0, "gramado": 0, "estavel": false, "fov_pov": 1, "bola_visivel": false, "dicas": 1, "quadro": 0, "placas": 0.92, "calmo": false,
	"replay": 0, "rastro": true, "cortes": true, "festa": 0, "arena": true, "locutor": 0.8,
	"borrao": 1}, "controles": {}, "recordes": {}, "atletas": {}, "elite": {}, "series": {}, "jogos": {}, "total": {}, "historico": {}}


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
	apply()


static func write() -> void:
	if dry:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


static func opt(k: String) -> Variant:
	return d["opcoes"][k]


static func apply() -> void:
	Gfx.apply(int(opt("quality")), Gfx.FPS[clampi(int(opt("fps")), 0, Gfx.FPS.size() - 1)],int(opt("reconstrucao")))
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
	Gfx.profile = clampi(int(opt("perfil_cor")),0,Gfx.GRADES.size()-1)
	Borrao.nivel = clampi(int(opt("borrao")), 0, Borrao.NAMES.size() - 1)
	FieldWeather.mode = int(opt("clima"))
	Grass.mowing = int(opt("gramado"))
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
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(opt("full")) else DisplayServer.WINDOW_MODE_WINDOWED
		if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != bool(opt("full")):
			DisplayServer.window_set_mode(want)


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
