extends SceneTree
## Ajustes de imagem item por item: cada valor do menu muda de verdade a luta aberta, e tirar tudo volta ao nível.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --script res://tools/ajustes_imagem_probe.gd

const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")

var _bad := 0
var _seen := 0


func _ok(good: bool, what: String) -> void:
	_seen += 1
	if not good:
		_bad += 1
		printerr("FALHA: ", what)


func _init() -> void:
	_run.call_deferred()


## Tudo o que um ajuste pode mexer, num retrato comparável.
static func state(view: FightView3D) -> Dictionary:
	var out := {"msaa": view._vp.msaa_3d, "aa": view._vp.screen_space_aa, "lado": view._vp.size, "sol": view._sun.shadow_enabled,
		"modo": view._sun.directional_shadow_mode, "borrao": view._sun.shadow_blur, "ssao": view._env.ssao_enabled, "ssil": view._env.ssil_enabled,
		"halo": snappedf(view._env.glow_intensity, 0.001) if view._env.glow_enabled else 0.0, "lente": view._lens != null,
		"abre": snappedf(view.tune.aperture(1.0), 0.001) if view._lens != null else 0.0, "rastro": view.tune.trail if view._lens != null else 0.0,
		"tremor": view.tune.shake, "gotas": view._effects._air._count, "brilho": view._grade.get_shader_parameter(&"bright"),
		"degrau": view._grade.get_shader_parameter(&"soft_edge"), "tom": view._grade.get_shader_parameter(&"own_tone"), "fio": view._grade.get_shader_parameter(&"crisp"),
		"nevoa": snappedf(view._env.fog_density, 0.01) if view._env.fog_enabled else 0.0, "parada": view._fans.get_shader_parameter(&"still"),
		"perto": view._people.mat.get_shader_parameter(&"still") if view._people != null else null, "telao": view._jumbo._every, "marcas": view._effects.keep,
		"filtro": view._vp.anisotropic_filtering_level, "taa": view._vp.use_taa, "ssr": [view._env.ssr_enabled, view._env.ssr_max_steps],
		"amplia": [view._vp.scaling_3d_mode, snappedf(view._vp.scaling_3d_scale, 0.01)], "fios": Quality.of("fios"), "pano": Quality.of("pano"),
		"alivio": [GraphicsOptions.value("automatico"), GraphicsOptions.value("piso"), GraphicsOptions.value("sincronismo")],
		"contato": view._lens.get_shader_parameter(&"contact") if view._lens != null else 0}
	return out


func _run() -> void:
	var was := [AppSettings.fight_quality, AppSettings.mobile_profile, AppSettings.pc_profile]
	var phone := GraphicsOptions.handheld()
	var kept: Dictionary = GraphicsOptions._mine[phone].duplicate()
	AppSettings.cinema = true
	AppSettings.mobile_profile = AppSettings.GraphicsProfile.AUTO
	AppSettings.pc_profile = AppSettings.GraphicsProfile.AUTO
	GraphicsOptions._mine[phone].clear()
	root.size = Vector2i(640, 360)
	RenderingServer.render_loop_enabled = false
	for level in [0, 2]:
		AppSettings.fight_quality = level
		var bench := FightBench.new()
		root.add_child(bench)
		bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await bench.meet()
		bench.mount("trocacao")
		for i in 3:
			bench.advance()
			await process_frame
		var view := bench.view
		var home := state(view)
		for item: Dictionary in GraphicsOptions.items(phone):
			var faces := {}
			for v: Array in item.values:
				GraphicsOptions._mine[phone][item.key] = int(v[0])
				GraphicsOptions.rev += 1
				var stale := view.retune()
				bench.advance()
				faces[str(state(view))] = true
				_ok(stale == (not item.live and int(v[0]) != GraphicsOptions.standard(item.key, level, phone)),
					"%s=%s no nível %d: remontar %s" % [item.key, v[0], level, stale])
			if item.live and item.key != "quadros":
				# No computador a sombra de contato é do motor, e a qualidade dela é global: só ligar e desligar aparece na vista.
				# Num nível com resolução livre, valores vizinhos podem cair no mesmo tamanho.
				var least: int = {"resolucao": 2, "rebatida": 2 if ArenaRender.full() else 1,
					"oclusao": 2 if ArenaRender.full() else 3,
					"publico_move": 2 if view._people == null else 3, "ampliacao": 1, "taa": 2 if ArenaRender.full() else 1, "reflexos": 3 if ArenaRender.full() else 1,
					"telao": 2}.get(item.key, item.values.size())
				_ok(faces.size() >= least, "%s no nível %d: %d imagens para %d valores" % [item.key, level, faces.size(), item.values.size()])
			GraphicsOptions._mine[phone].erase(item.key)
			GraphicsOptions.rev += 1
			_ok(not view.retune(), "%s não voltou ao nível %d" % [item.key, level])
			bench.advance()
			_ok(state(view) == home, "%s deixou resto no nível %d: %s / %s" % [item.key, level, state(view), home])
		bench.clear()
		bench.queue_free()
		await process_frame
	var names := {}
	for item: Dictionary in GraphicsOptions.items(true) + GraphicsOptions.items(false):
		names[item.key] = true
		_ok(item.title != "" and item.values.size() > 1, item.key + " sem título ou sem escolha")
	# A bateria só aparece onde o aparelho responde, e o que é do motor avançado só com ele.
	_ok(names.size() == GraphicsOptions.TABLE.size() - GraphicsOptions.TABLE.values().filter(func(t: Array) -> bool: return int(t[7]) == 2 and not DevicePower.known() or int(t[7]) == 3 and not ArenaRender.full()).size(), "algum item não aparece em plataforma nenhuma")
	var groups := []
	for item: Dictionary in GraphicsOptions.items(false):
		if groups.is_empty() or groups.back() != item.group:
			_ok(item.group not in groups, "grupo repartido: " + String(item.group))
			groups.append(item.group)
	AppSettings.fight_quality = was[0]
	AppSettings.mobile_profile = was[1]
	AppSettings.pc_profile = was[2]
	GraphicsOptions._mine[phone] = kept
	print("Ajustes de imagem: %d verificações, %d falhas." % [_seen, _bad])
	quit(1 if _bad > 0 else 0)
