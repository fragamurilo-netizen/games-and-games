class_name GraphicsQuality
extends RefCounted
## Níveis de qualidade gráfica (baixa, média, alta, ultra) de `data/graficos.json`. O nível fica nas
## opções do jogador (GameOptions "qualidade") e vale na hora: resolução 3D, anti-serrilhado, sombras,
## oclusão de ambiente (SSAO), luz indireta (SSIL), reflexos na tela (SSR), brilho, raios de luz
## pela janela, detalhe das malhas e até onde os NPCs animam rosto e corpo em cheio.

const ORDER := ["baixa", "media", "alta", "ultra", "cinema"]


static func levels() -> Dictionary:
	return DB.graphics.get("niveis", {})


static func current_id() -> String:
	var id := str(GameOptions.get_value("qualidade"))
	if not levels().has(id):
		id = str(DB.graphics.get("padrao", "alta"))
	return id


static func current() -> Dictionary:
	return levels().get(current_id(), {})


static func label(id: String) -> String:
	return str((levels().get(id, {}) as Dictionary).get("nome", id))


static func set_level(id: String) -> void:
	if levels().has(id):
		GameOptions.set_value("qualidade", id)


static func next_id(id: String) -> String:
	var i := ORDER.find(id)
	return ORDER[(i + 1) % ORDER.size()]


## Aplica o nível na janela (resolução, AA, malhas) e, se houver, no escritório (ambiente e luzes).
static func apply(vp: Viewport, builder: Node = null, q: Dictionary = {}) -> void:
	if q.is_empty():
		q = current()
	if q.is_empty():
		return
	var renderer := RenderingServer.get_current_rendering_method()
	var scale := float(q.get("escala", 1.0))
	vp.scaling_3d_scale = scale
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if scale >= 0.999 or renderer != "forward_plus" else Viewport.SCALING_3D_MODE_FSR
	vp.fsr_sharpness = 1.1      # 0 = muito nítido: no cabelo e na roupa virava serrilhado
	var aa := str(q.get("aa", "taa"))
	vp.use_taa = renderer == "forward_plus" and aa in ["taa", "msaa4_taa"]
	# Recupera contraste da trama distante após a filtragem temporal.
	vp.texture_mipmap_bias = -0.32 if vp.use_taa else 0.0
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == "fxaa" and renderer != "gl_compatibility" else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.msaa_3d = Viewport.MSAA_4X if aa.begins_with("msaa4") else (Viewport.MSAA_2X if aa == "msaa2" else Viewport.MSAA_DISABLED)
	vp.mesh_lod_threshold = 1.0 / maxf(float(q.get("lod_bias", 1.0)), 0.1)
	RenderingServer.directional_shadow_atlas_set_size(int(q.get("sombra", 4096)), true)
	# Sem spots com sombra, o andar dispensa o atlas de luzes locais.
	var local_size := int(q.get("atlas_local", 2048)) if q.get("sombra_luminarias", false) else 0
	if vp.positional_shadow_atlas_size != local_size:
		vp.positional_shadow_atlas_size = local_size
	var soft := clampi(int(q.get("sombra_suave", 3)), 0, 5)
	RenderingServer.directional_soft_shadow_filter_set_quality(soft as RenderingServer.ShadowQuality)
	RenderingServer.positional_soft_shadow_filter_set_quality(mini(soft, 4) as RenderingServer.ShadowQuality)
	if builder != null and builder.has_method("apply_quality"):
		builder.apply_quality(q)
