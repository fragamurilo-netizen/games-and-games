class_name Passos
extends Node
## Sons do corpo: o passo no instante em que o pé trava no chão, no lugar dele e com o som do piso, o guincho do tênis na
## freada e a respiração de quem está perto da câmera. Só escuta a animação; não manda em nada.

const LONGE := 26.0
var piso := "passo"
var _pe := {}                      # atleta -> [pé esquerdo no chão, pé direito, velocidade, tempo até respirar, última posição]
var _n := 0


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
			_pe[id] = [true, true, 0.0, randf() * 2.0, p]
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
					Sfx.em(piso, p, k2 * (1.25 if a == sport.athlete_of(sport.me) else 0.8), randf_range(0.92, 1.08) * (1.0 + sp * 0.008))
				s[k] = on[k]
		# freada brusca na quadra: a sola canta
		var freio := float(s[2]) - sp
		s[2] = lerpf(float(s[2]), sp, 1.0 - exp(-9.0 * dt))
		if piso == "passo_madeira" and freio > 2.1 and freio < 7.0 and d < 18.0 and randf() < dt * 7.0:
			Sfx.em("guincho", p, clampf(freio * 0.12, 0.2, 0.55), randf_range(0.9, 1.12))
		# respiração: mais funda e mais frequente com o cansaço
		var ar := float(a.get("arfar"))
		if ar > 0.25 and d < 7.0:
			s[3] = float(s[3]) - dt * lerpf(0.55, 1.15, ar)
			if float(s[3]) <= 0.0:
				s[3] = 1.0
				Sfx.em("respira", a.bone_pos(4), clampf(ar * 0.55, 0.0, 0.5), 1.12 if str(a.info.get("sexo", "m")) == "f" else 0.95)


func limpa() -> void:
	_pe.clear()
