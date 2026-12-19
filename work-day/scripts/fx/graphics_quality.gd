class_name GraphicsQuality
extends RefCounted
## Preferências de vídeo independentes de empresa, papel, progresso e campanha.
## Orçamento dos quatro perfis em data/graficos.json (base c8dca6a).
const ORDER := ["baixa", "media", "alta", "ultra"]
const SETTINGS := "user://work_day_video_v1.cfg"
static var _active := "alta"

static func levels() -> Dictionary:
	return DB.graphics.get("niveis", {})

static func current_id() -> String:
	return _active

static func current() -> Dictionary:
	return levels().get(_active, {})

static func label(id: String) -> String:
	return str((levels().get(id, {}) as Dictionary).get("nome", id))

static func next_id(id: String) -> String:
	return ORDER[(ORDER.find(id) + 1) % ORDER.size()]

static func load_preference() -> void:
	_active = "alta"
	var cfg := ConfigFile.new()
	var result := cfg.load(SETTINGS)
	if result != OK:
		result = cfg.load(SETTINGS + ".bak")
	if result != OK:
		return
	var id := str(cfg.get_value("video", "perfil", ""))
	if id in ORDER and levels().has(id):
		_active = id

static func select(id: String) -> bool:
	if not id in ORDER or not levels().has(id):
		return false
	if _active == id:
		return true
	var cfg := ConfigFile.new()
	cfg.set_value("video", "perfil", id)
	if cfg.save(SETTINGS + ".tmp") != OK:
		return false
	var rotated := false
	if FileAccess.file_exists(SETTINGS):
		if FileAccess.file_exists(SETTINGS + ".bak") and DirAccess.remove_absolute(SETTINGS + ".bak") != OK:
			return false
		if DirAccess.rename_absolute(SETTINGS, SETTINGS + ".bak") != OK:
			return false
		rotated = true
	if DirAccess.rename_absolute(SETTINGS + ".tmp", SETTINGS) != OK:
		if rotated:
			DirAccess.rename_absolute(SETTINGS + ".bak", SETTINGS)
		return false
	_active = id
	return true

static func apply(vp: Viewport, builder: Node = null, visual_only := false) -> void:
	var q := current()
	if q.is_empty():
		return
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	var compatibility := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var scale := float(q.get("escala", 1.0))
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if scale >= 0.999 or compatibility else Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = scale
	vp.mesh_lod_threshold = 1.0 / maxf(float(q.get("lod_bias", 1.0)), 0.1)
	var aa := str(q.get("aa", "taa"))
	vp.use_taa = forward and (aa == "taa" or aa == "msaa4_taa")
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if not compatibility and (aa == "fxaa" or (aa == "taa" and not forward)) else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.msaa_3d = Viewport.MSAA_4X if aa.begins_with("msaa4") else (Viewport.MSAA_2X if aa.begins_with("msaa2") else Viewport.MSAA_DISABLED)
	if visual_only:
		return
	Worker.face_m = float(q["npc_rosto_m"])
	Worker.lod_m = (q["npc_lod_m"] as Array).duplicate()
	RenderingServer.directional_shadow_atlas_set_size(int(q.get("sombra", 4096)), true)
	var soft := clampi(int(q.get("sombra_suave", 3)), 0, 5)
	RenderingServer.directional_soft_shadow_filter_set_quality(soft as RenderingServer.ShadowQuality)
	RenderingServer.positional_soft_shadow_filter_set_quality(mini(soft, 4) as RenderingServer.ShadowQuality)
	if builder != null and builder.has_method("apply_quality"):
		builder.apply_quality(q, forward)
