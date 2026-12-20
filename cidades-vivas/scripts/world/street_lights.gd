extends RefCounted
## O brilho da lâmpada e a mancha no chão usam o mesmo circuito.
## Até seis vitrines próximas dividem o conjunto de luzes com os postes.
## Nada é instanciado ao anoitecer. Só os postes recebem mapas de sombra.


static func circuit(point: Vector3) -> int:
	return posmod(floori(point.x / 124.0) + floori(point.z / 124.0) * 3, 5)


static func photocell(night: float, altitude: float, rain: float, mist: float) -> float:
	# A sombra dos prédios já cobre a rua antes de o sol cruzar o horizonte.
	var low_sun := 1.0 - smoothstep(-0.065, 0.165, altitude)
	return maxf(maxf(night, low_sun), maxf(rain * 0.66, mist * 0.60))


static func window_lights(hour: float) -> Vector3:
	# Fachadas distantes simulam o ritmo do bairro sem revelar moradores.
	# Os escritórios apagam primeiro. Vitrines mantêm luz de segurança.
	var h := fposmod(hour - 12.0, 24.0) + 12.0
	var homes := smoothstep(21.0, 26.0, h) * (1.0 - smoothstep(28.0, 31.5, h))
	var offices := smoothstep(19.0, 23.0, h) * (1.0 - smoothstep(30.0, 33.0, h))
	var shops := smoothstep(21.0, 24.0, h) * (1.0 - smoothstep(29.0, 32.0, h))
	return Vector3(0.50 - 0.41 * homes, 0.45 - 0.39 * offices, 1.0 - 0.75 * shops)


static func apply(pool: Array, focus: Vector3, local: Array, world: CostaVerde, night: float) -> void:
	var weather := Weather.current
	var rain := weather.rain if weather else 0.0
	var mist := weather.fog if weather else 0.0
	var reach := 94.0
	var lamps: Array = []
	var shops: Array = []
	var at := Atmosphere.current
	var max_shadows := int(at.q("postes_com_sombra", 4)) if at else 0
	var sensor := photocell(night, at.sun_dir.y if at else 1.0, rain, mist)
	var hour := at.sky.fixed_hour if at and at.sky.fixed_hour >= 0.0 else Clock.hour_f()
	var windows := window_lights(hour)
	RenderingServer.global_shader_parameter_set("cv_lamp_sensor", sensor)
	RenderingServer.global_shader_parameter_set("cv_window_lights", windows)
	if sensor > 0.06:
		# A cidade inicial continua carregada quando o jogador cruza a serra.
		for pos: Vector3 in local:
			if pos.distance_squared_to(focus) < reach * reach:
				lamps.append(pos)
		if world:
			lamps.append_array(world.lights_near(focus, reach, shops))
			var cam := world.get_viewport().get_camera_3d() if world.is_inside_tree() else null
			var rig := cam.get_parent() as CameraRig if cam else null
			if rig and rig.indoor:
				shops.clear()
		lamps.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(focus) < b.distance_squared_to(focus))
	var shop_count := _storefronts(pool, shops, focus, sensor, rain, windows.z)
	var active := 0
	for p: Vector3 in lamps:
		if active == pool.size() - shop_count:
			break
		var zone := circuit(p)
		var start := 0.06 + 0.055 * zone
		var on := smoothstep(start, start + 0.60, sensor)
		var falloff := 1.0 - smoothstep(45.0, reach, p.distance_to(focus))
		if falloff * on < 0.01:
			continue
		var lamp: OmniLight3D = pool[active]
		var led := zone == 1 or zone == 4
		lamp.global_position = p - Vector3.UP * 0.3
		lamp.light_color = Color(0.88, 0.94, 1.0) if led else Color(1.0, 0.77, 0.48)
		# Faz as bordas das áreas iluminadas se encontrarem no asfalto.
		lamp.omni_range = 20.5
		lamp.omni_attenuation = 1.19
		lamp.light_energy = (4.0 if led else 4.6) * on * falloff
		lamp.light_specular = 0.72 + 0.30 * rain
		lamp.light_volumetric_fog_energy = 0.32 + 0.56 * mist
		lamp.shadow_enabled = active < max_shadows
		lamp.visible = true
		active += 1
	for i in range(active, pool.size() - shop_count):
		var lamp: OmniLight3D = pool[i]
		if lamp.visible:
			lamp.visible = false


static func _storefronts(pool: Array, shops: Array, focus: Vector3, sensor: float, rain: float, level: float) -> int:
	# Cor do vidro e luz da entrada partilham a semente do prédio (facade.gdshader).
	var on := smoothstep(0.12, 0.78, sensor) * level
	if shops.is_empty() or on < 0.01:
		return 0
	var center := Vector4(focus.x, focus.y, focus.z, 0.0)
	shops.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.distance_squared_to(center) < b.distance_squared_to(center))
	var count := 0
	for shop: Vector4 in shops:
		if count >= mini(6, pool.size() / 3):
			break
		var point := Vector3(shop.x, shop.y, shop.z)
		var falloff := 1.0 - smoothstep(22.0, 45.0, point.distance_to(focus))
		if falloff * on < 0.01:
			continue
		var lamp: OmniLight3D = pool[pool.size() - 1 - count]
		lamp.global_position = point
		lamp.light_color = Color(1.0, 0.73, 0.48).lerp(Color(0.82, 0.93, 1.0), smoothstep(0.32, 0.86, shop.w))
		lamp.omni_range = 6.8
		lamp.omni_attenuation = 1.10
		lamp.light_energy = 1.62 * on * falloff
		lamp.light_specular = 0.40 + 0.25 * rain
		lamp.light_volumetric_fog_energy = 0.12
		lamp.shadow_enabled = false
		lamp.visible = true
		count += 1
	return count
