class_name Save
extends RefCounted
## Progresso, recordes e opções em user://podium.json.

const PATH := "user://podium.json"
static var dry := false            # testes não gravam o progresso
static var d := {"opcoes": {"dif": 1, "quality": 2, "fx": 0.9, "music": 0.6, "crowd": 0.8, "full": false, "mouse": 1.0, "vibra": 0.8, "stick": 1.0, "dead": 0.18, "invert": false, "icons": 0,
	"dur": 1, "cam": 0, "tremor": 1.0, "ritmo": 1.0, "janela": 0, "texto": 1.0, "cores": 0, "contraste": false, "alterna": false, "voz": false, "legenda": false, "corre": false}, "controles": {}, "recordes": {}, "jogos": {}, "total": {}}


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
	Stage.quality = int(opt("quality"))
	Sfx.vol_fx = float(opt("fx"))
	Sfx.vol_music = float(opt("music"))
	Sfx.vol_crowd = float(opt("crowd"))
	Ctl.mouse_sens = float(opt("mouse"))
	Ctl.vibra = float(opt("vibra"))
	Ctl.stick_sens = float(opt("stick"))
	Ctl.dead = float(opt("dead"))
	Ctl.invert = bool(opt("invert"))
	Ctl.icons = int(opt("icons"))
	Ctl.toggle = bool(opt("alterna"))
	Ctl.auto_run = bool(opt("corre"))
	TvCam.mode = clampi(int(opt("cam")), 0, TvCam.MODES.size() - 1)
	TvCam.shake_k = float(opt("tremor"))
	Hud.contrast = bool(opt("contraste"))
	Hud.voice = bool(opt("voz"))
	Sfx.captions = bool(opt("legenda"))
	Ctl.load_map(d["controles"])
	if DisplayServer.get_name() != "headless":
		# qualidade baixa e média desenham em resolução menor e esticam com nitidez (FSR)
		var vp := (Engine.get_main_loop() as SceneTree).root
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if Stage.quality < 2 else Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = [0.6, 0.77, 1.0][Stage.quality]
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][Stage.quality]
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(opt("full")) else DisplayServer.WINDOW_MODE_WINDOWED
		if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != bool(opt("full")):
			DisplayServer.window_set_mode(want)


## Guarda a marca do jogador se for a melhor dele. Devolve true se bateu.
static func record(ev: Dictionary, row: Dictionary) -> bool:
	if not ev.has("rm"):
		return false
	var v := float(row["valor"])
	if v <= 0.0 or str(row["txt"]) == "" or str(row["txt"]) == "sem marca":
		return false
	var old: Dictionary = d["recordes"].get(ev["id"], {})
	var low := bool(ev.get("menor", false))
	if old.is_empty() or (v < float(old["v"]) if low else v > float(old["v"])):
		d["recordes"][ev["id"]] = {"v": v, "txt": row["txt"], "nome": Person.full(row["p"]), "pais": row["p"]["pais"]}
		return true
	return false
