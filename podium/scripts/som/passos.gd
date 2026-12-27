class_name Passos
extends Node
## Sons do corpo: o passo no instante em que o pé trava no chão, no lugar dele e com o som do piso, o guincho do tênis na
## freada e a respiração de quem está perto da câmera. Só escuta a animação; não manda em nada.

const LONGE := 26.0
var piso := "passo"
var _pe := {}                      # atleta -> [pé esquerdo no chão, pé direito, velocidade, tempo até respirar, última posição]
var _n := 0
var _random := RandomNumberGenerator.new()


## Um passo de jogo para os atletas da prova.
func passo(sport: Sport, dt: float) -> void:
	if dt <= 0.0 or piso == "":
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# lente longa ouve de perto o que mostra de perto (microfone de campo)
	var zoom := clampf(40.0 / maxf(cam.fov, 6.0), 0.8, 4.0)
	_n = 0
	for a in sport.ath:
		if not is_instance_valid(a) or not a.is_visible_in_tree():
			continue
		var id := a.get_instance_id()
		var p := a.global_position
		if not _pe.has(id):
			_pe[id] = [true, true, 0.0, _random.randf() * 2.0, p, 0.0, Vector3.ZERO]
			continue
		var s: Array = _pe[id]
		var v := (p - (s[4] as Vector3)) / dt
		v.y = 0.0
		s[4] = p
		var sp := minf(v.length(), 14.0)
		var d := p.distance_to(cam.global_position) / zoom
		var on: Variant = a.get("_lk_on")
		if on is Array and (on as Array).size() == 2:
			for k in 2:
				if on[k] and not s[k] and d < LONGE and sp > 0.7 and _n < 4:
					_n += 1
					var k2 := clampf(0.16 + sp * 0.075, 0.0, 0.95) * (1.0 - smoothstep(LONGE * 0.45, LONGE, d))
					var foot := a.bone_pos(Athlete.Bn.PE_E if k == 0 else Athlete.Bn.PE_D)
					var pace := (1.0 + sp * 0.008) * (0.985 if k == 0 else 1.015)
					Sfx.em(piso, foot, k2 * (1.25 if a == sport.athlete_of(sport.me) else 0.8), _random.randf_range(0.96, 1.04) * pace)
				s[k] = on[k]
		# Frenagem e mudança de direção. A passada lateral também força a borracha.
		var freio := float(s[2]) - sp
		s[2] = lerpf(float(s[2]), sp, 1.0 - exp(-9.0 * dt))
		var prev: Vector3 = s[6]
		var turn := (v - prev).length() if prev.length() > 1.8 and sp > 1.2 else 0.0
		s[6] = prev.lerp(v.limit_length(14.0), 1.0 - exp(-14.0 * dt))
		s[5] = maxf(0.0, float(s[5]) - dt)
		var effort := maxf(freio, 0.84 * turn)
		var hard := piso == "passo_madeira" or str(sport.ev["id"]).begins_with("tenis_")
		if hard and (s[0] or s[1]) and float(s[5]) <= 0.0 and effort > 2.1 and effort < 7.0 and d < 18.0:
			s[5] = 0.34
			Sfx.em("guincho", p, clampf(effort * 0.085, 0.15, 0.43), _random.randf_range(0.93, 1.09))
		# respiração: mais funda e mais frequente com o cansaço
		var ar := float(a.get("arfar"))
		if ar > 0.25 and d < 7.0:
			s[3] = float(s[3]) - dt * lerpf(0.55, 1.15, ar)
			if float(s[3]) <= 0.0:
				s[3] = 1.0
				var breath := "folego_f" if str(a.info.get("sexo", "m")) == "f" else "folego_m"
				Sfx.em(breath if ar > 0.68 else "respira", a.bone_pos(Athlete.Bn.CABECA), clampf(ar * 0.51, 0.0, 0.48), _random.randf_range(0.96, 1.04))


func limpa() -> void:
	_pe.clear()
