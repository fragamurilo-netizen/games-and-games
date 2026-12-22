class_name Cinegrafista
extends Camera3D
## Câmeras do jogo. Cada modo diz onde ficar e para onde olhar; aqui o movimento é suavizado, evita
## entrar na água e o diretor escolhe os cortes nos replays e nas cenas do menu.

enum { ATRAS, CANAL, PRAIA, DRONE, PRIMEIRA, PRANCHA, AGUA, LIVRE }
const NOMES := ["Atrás", "Canal", "Praia", "Drone", "1ª pessoa", "Na prancha", "Fotógrafo na água", "Livre"]

var alvo: Atleta
var mundo: Mundo
var modo := ATRAS
var diretor := false
var giro := Vector2.ZERO          # ajuste do jogador (analógico direito ou mouse)
var tremor := 0.0
var zoom := 1.0
var submersa := 0.0
var _off := Vector3(0, 1.8, 4.0)
var _olha := Vector3.ZERO
var _fov := 55.0
var _corte := true
var _fixo := Vector3.ZERO
var _t := 0.0
var _t_corte := 0.0
var _dir := Vector3(0, 0, -1)
var _inc := -0.22                 # inclinação do olhar livre (rad, + para cima)
var _parado := 0.0                # há quanto tempo o jogador não mexe na câmera
var _rng := RandomNumberGenerator.new()


func ligar(m: Mundo, a: Atleta) -> void:
	mundo = m
	alvo = a
	near = 0.06
	far = 14000.0
	current = true
	_rng.randomize()
	cortar()


func cortar(m := -1) -> void:
	if m >= 0:
		modo = m
	_corte = true
	_t_corte = 0.0
	giro = Vector2.ZERO
	_inc = -0.22
	if alvo != null and alvo.s != null:
		_dir = Vector3(alvo.s.frente.x, 0, alvo.s.frente.z)


func proxima() -> void:
	cortar((modo + 1) % 7)


func _cabeca() -> Vector3:
	var c := alvo.corpo
	if c.solto and c.pts.size() > 2:
		return c.pts[2]
	return c.global_transform * c._p[4]


func _centro() -> Vector3:
	var c := alvo.corpo
	if c.solto and c.pts.size() > 2:
		return (c.pts[0] + c.pts[1]) * 0.5
	return c.global_transform * c._p[2]


## Ponto de vista ao lado da onda que não fica dentro da água nem atrás do lábio.
func _livra(p: Vector3, folga := 0.45) -> Vector3:
	var y := mundo.mar.altura_em(p.x, p.z)
	var ch := mundo.mar.chao(p.x, p.z)
	p.y = maxf(p.y, maxf(y, ch) + folga)
	return p


## Andando, nadando e remando a câmera é do jogador: ele olha para onde quer e vai para lá.
func orbita() -> bool:
	if diretor or alvo == null or not alvo.s.humano or modo not in [ATRAS, PRIMEIRA]:
		return false
	return alvo.s.estado in [Surfista.TERRA, Surfista.NADANDO, Surfista.MERGULHO] or (alvo.s.facil and not _remando_so() and alvo.s.estado in [Surfista.REMANDO, Surfista.SENTADO])


func _remando_so() -> bool:
	return alvo.s.cmd.tela.length() < 0.2 and alvo.s.cmd.remar > 0.3


func mira() -> Vector3:
	if orbita():
		return (_dir * cos(_inc) + Vector3.UP * sin(_inc)).normalized()
	return -global_transform.basis.z


func _orbitar(dt: float) -> void:
	var s := alvo.s
	_parado = 0.0 if giro.length() > 0.0005 else _parado + dt
	_dir.y = 0.0
	_dir = _dir.normalized() if _dir.length() > 0.05 else Vector3(0, 0, -1)
	_dir = _dir.rotated(Vector3.UP, giro.x)
	_inc = clampf(_inc + giro.y, -1.25, 1.15)
	giro = Vector2.ZERO
	# sem mouse nem analógico direito, andar de lado leva a câmera junto
	if _parado > 0.6:
		_dir = _dir.rotated(Vector3.UP, -s.cmd.tela.x * dt * 1.5)
		if s.estado != Surfista.MERGULHO:
			_inc = lerpf(_inc, -0.22, 1.0 - exp(-dt * 0.8))


## Dirigindo: atrás do jipe, com o mouse girando em volta, ou nos olhos do motorista.
var _livre := Vector2.ZERO
var _t_livre := 9.0
var _alvo_j := Vector3.ZERO

func _no_volante(dt: float) -> void:
	var j := alvo.carona
	_t_livre = 0.0 if giro.length() > 0.0005 else _t_livre + dt
	_livre += giro
	giro = Vector2.ZERO
	_livre = Vector2(wrapf(_livre.x, -PI, PI), clampf(_livre.y, -0.9, 0.45))
	if _t_livre > 1.6 and j.vel.length() > 1.0:
		_livre = _livre.lerp(Vector2.ZERO, 1.0 - exp(-dt * 2.0))
	tremor = move_toward(tremor, 0.0, dt * 1.6)
	var tr := Vector3(sin(_t * 47.0), sin(_t * 39.0 + 1.0), sin(_t * 43.0 + 2.0)) * tremor * tremor * 0.10
	submersa = 0.0
	if modo == PRIMEIRA:
		var b := j.global_basis * Basis(Vector3.UP, _livre.x) * Basis(Vector3.RIGHT, -_livre.y + 0.05)
		global_position = j.global_transform * (Jipe.BANCO + Vector3(0, 1.12, 0.10)) + tr * 0.5
		look_at(global_position + b.z * 5.0, j.global_basis.y.lerp(Vector3.UP, 0.4).normalized())
		fov = 74.0
		_corte = true
		return
	var v := j.vel.length()
	var fr := Vector3(sin(j.rumo), 0, cos(j.rumo))
	if j.vel.dot(j.frente()) < -1.5:
		fr = -fr                                 # de ré, olha para trás
	if _corte:
		_dir = fr; _alvo_j = j.pos; _corte = false
	_dir = (_dir.slerp(fr, 1.0 - exp(-dt * 3.2)) if _dir.dot(fr) > -0.98 else (_dir + Vector3(0.05, 0, 0.03))).normalized()
	_alvo_j = Vector3(j.pos.x, lerpf(_alvo_j.y, j.pos.y, 1.0 - exp(-dt * 6.0)), j.pos.z)
	var d := _dir.rotated(Vector3.UP, _livre.x)
	var foco := _alvo_j + Vector3(0, 1.35, 0)
	var p := foco - d * (6.0 + minf(v, 16.0) * 0.09) * cos(_livre.y - 0.2) + Vector3(0, 6.0 * sin(0.2 - _livre.y), 0)
	p.y = maxf(p.y, maxf(mundo.mar.chao(p.x, p.z), mundo.mar.altura_em(p.x, p.z)) + 0.45)
	global_position = p + tr
	look_at(foco + d * 2.5, Vector3.UP)
	fov = lerpf(fov, 60.0 + minf(v, 18.0) * 0.7, 1.0 - exp(-dt * 3.0))


func passo(dt: float) -> void:
	if alvo == null or alvo.corpo == null or alvo.corpo.sk == null:
		return
	_t += dt
	if alvo.carona != null:
		_no_volante(dt)
		return
	_t_corte += dt
	var s := alvo.s
	var mar := mundo.mar
	var c := _centro()
	var l := float(mar.lado)
	if diretor:
		_dirigir()
	var surf := s.estado in [Surfista.SURFANDO, Surfista.VOANDO, Surfista.SUBINDO]
	var fr := s.frente
	fr.y = 0.0
	fr = fr.normalized() if fr.length() > 0.05 else Vector3(0, 0, -1)
	var pos := global_position
	var olha := c
	var fv := 55.0
	var k := 5.0
	var livra := true
	var livre := orbita()
	if livre:
		_orbitar(dt)
	match modo:
		ATRAS:
			if livre:
				var md := mira()
				var em := s.estado == Surfista.MERGULHO
				var d := 3.4 if em or s.estado == Surfista.TERRA else 4.8
				var foco := c + Vector3(0, 0.45 if not em else 0.25, 0)
				pos = foco - md * d
				var ch := mar.chao(pos.x, pos.z) + 0.35
				if pos.y < ch:
					pos.y = ch
				if em:
					# a lente fica sempre do mesmo lado da superfície que o mergulhador
					pos.y = minf(pos.y, maxf(mar.altura_em(pos.x, pos.z) - 0.22, ch))
				olha = foco + md * 2.0
				livra = not em
				fv = 68.0 if em else 60.0
				k = 9.0
			elif surf and s.onda != null and s.est != null:
				# anda na mesma linha da onda, alguns metros atrás; no tubo chega mais perto e fica lá dentro
				var sent := signf(s.vel.x) if absf(s.vel.x) > 1.0 else l
				var d := lerpf(4.8, 2.5, s.no_tubo)
				for i in 6:
					var e2 := mar.estado(s.onda, c.x - sent * d)
					if e2.p < 1.12 or sent != l:
						break
					d *= 0.8
				var xx := c.x - sent * d
				var col := clampf(s.col + lerpf(6.0, 0.0, s.no_tubo), 60.0, 210.0)
				var q := mar.ponto(s.onda, xx, col)
				var alto := lerpf(1.75, 0.95, s.no_tubo)
				pos = q + s.normal.lerp(Vector3.UP, 0.55).normalized() * alto + Vector3(0, 0, lerpf(1.7, 0.25, s.no_tubo))
				if s.estado == Surfista.VOANDO:
					pos.y = maxf(pos.y, c.y - 0.3)
				olha = c + Vector3(sent * 1.6, 0.05, 0.1)
				_dir = Vector3(sent, 0, -0.2).normalized()
				fv = lerpf(62.0, 82.0, s.no_tubo) + clampf(s.vel_rel - 8.0, 0.0, 8.0) * 1.2
				livra = s.no_tubo < 0.3
				k = 7.0
			elif s.estado == Surfista.MERGULHO:
				pos = c - fr * 3.0 + Vector3(0, 0.7, 0)
				olha = c + fr * 1.0
				livra = false
				fv = 68.0
			else:
				_dir = _dir.slerp(fr, 1.0 - exp(-dt * 2.2)).normalized() if _dir.dot(fr) > -0.95 else (_dir + Vector3(0.05, 0, 0.02)).normalized()
				var d := 4.6 if s.estado != Surfista.TERRA else 3.6
				pos = c - _dir * d + Vector3(0, 1.45 if s.estado != Surfista.TERRA else 0.75, 0)
				olha = c + _dir * 2.0 + Vector3(0, 0.25, 0)
				fv = 58.0
				if s.onda == null and s.estado in [Surfista.REMANDO, Surfista.SENTADO]:
					k = 3.5
		CANAL:
			var sent := l
			pos = Vector3(c.x + sent * 7.5, 0.0, c.z + 7.0)
			pos = _livra(pos, 1.15)
			olha = c + Vector3(-sent * 0.8, 0.15, -0.6)
			fv = 48.0
			k = 4.0
		PRAIA:
			var x := clampf(c.x * 0.75, -160.0, 160.0)
			var z := mar.praia_z(x) + 22.0
			pos = Vector3(x, mar.chao(x, z) + 2.4, z)
			olha = c + Vector3(0, 0.1, 0)
			fv = clampf(rad_to_deg(2.0 * atan(3.6 / maxf(c.distance_to(pos), 6.0))), 3.5, 40.0)
			k = 2.0
		DRONE:
			pos = c + Vector3(l * 9.0, 9.5, 11.0)
			olha = c + Vector3(l * 1.5, 0, -1.0)
			fv = 52.0
			k = 2.2
		PRIMEIRA:
			var co := alvo.corpo
			var g := co.global_transform.basis * Basis(co._g[4]) if not co.solto else co.global_transform.basis * Basis(co._g[4])
			var cab := co.global_transform * co._p[4]
			var dirv := g * Vector3(0, -0.34 if surf else -0.06, 1)
			pos = cab + g * Vector3(0, 0.085, 0.115)
			olha = pos + dirv.normalized() * 4.0
			fv = 88.0
			livra = false
			k = 60.0
		PRANCHA:
			var t := alvo.prancha.global_transform
			pos = t * Vector3(0, 0.34, s.comp * 0.52)
			olha = t * Vector3(0, 0.85, -0.6)
			fv = 96.0
			livra = false
			k = 40.0
		AGUA:
			if _corte or _fixo.distance_to(c) > 22.0:
				_fixo = c + Vector3(signf(s.vel.x) * 11.0 if surf else l * 5.0, 0, 3.2)
			pos = _livra(_fixo, 0.28)
			olha = c
			fv = clampf(rad_to_deg(2.0 * atan(2.6 / maxf(c.distance_to(pos), 1.5))), 22.0, 78.0)
			k = 9.0
		LIVRE:
			return
	# analógico direito: gira em volta do surfista
	if giro.length() > 0.01 and modo != PRIMEIRA and modo != PRANCHA:
		var v := pos - olha
		v = v.rotated(Vector3.UP, giro.x)
		var ex := Vector3.UP.cross(v).normalized()
		v = v.rotated(ex, clampf(giro.y, -0.7, 0.9))
		pos = olha + v
		livra = livra or s.no_tubo < 0.3
	if modo == PRIMEIRA and livre:
		olha = pos + mira() * 4.0
	elif modo == PRIMEIRA:
		var b := Basis.looking_at(olha - pos, Vector3.UP).rotated(Vector3.UP, giro.x)
		olha = pos - b.z * 4.0 + Vector3(0, -giro.y * 3.0, 0)
	if livra:
		pos = _livra(pos)
	var off := pos - c
	if _corte:
		_off = off
		_olha = olha - c
		_fov = fv
		_corte = false
	else:
		var a := 1.0 - exp(-dt * k)
		_off = _off.lerp(off, a)
		_olha = _olha.lerp(olha - c, 1.0 - exp(-dt * k * 1.4))
		_fov = lerpf(_fov, fv, 1.0 - exp(-dt * 3.0))
	var p := c + _off
	if modo in [PRAIA, AGUA]:
		p = pos                       # tripé: a câmera fica, só o olhar acompanha
	if livra:
		p = _livra(p, 0.30)
	tremor = move_toward(tremor, 0.0, dt * 1.6)
	var tr := tremor * tremor * 0.10
	var jit := Vector3(sin(_t * 47.0), sin(_t * 39.0 + 1.0), sin(_t * 43.0 + 2.0)) * tr
	# mão do cinegrafista: respira de leve
	if modo in [CANAL, PRAIA, AGUA]:
		jit += Vector3(sin(_t * 1.3), sin(_t * 1.7 + 2.0), 0) * 0.012 * p.distance_to(c) * 0.25
	global_position = p
	var o := c + _olha + jit
	if o.distance_to(p) > 0.05:
		var up := Vector3.UP
		if modo == PRIMEIRA and surf:
			up = Vector3.UP.lerp(alvo.corpo.global_transform.basis * (Basis(alvo.corpo._g[4]) * Vector3.UP), 0.55).normalized()
		look_at(o, up)
	fov = clampf(_fov / zoom, 3.0, 120.0)
	var ag := mar.altura_em(p.x, p.z)
	submersa = 1.0 if p.y < ag - 0.02 and s.no_tubo < 0.2 and not (surf and modo == ATRAS) else 0.0


## Corte de transmissão: segura cada plano alguns segundos e muda quando a ação muda.
func _dirigir() -> void:
	var s := alvo.s
	var surf := s.estado in [Surfista.SURFANDO, Surfista.VOANDO, Surfista.SUBINDO]
	var minimo := 2.6 if surf else 4.5
	if _t_corte < minimo:
		return
	var quer := modo
	if s.no_tubo > 0.6:
		quer = [CANAL, ATRAS, PRIMEIRA][_rng.randi() % 3]
	elif surf:
		quer = [CANAL, PRAIA, ATRAS, DRONE, AGUA, CANAL][_rng.randi() % 6]
	else:
		quer = [ATRAS, DRONE, AGUA, PRAIA][_rng.randi() % 4]
	if quer != modo or _t_corte > minimo * 1.6:
		cortar(quer)


func tremer(q: float) -> void:
	tremor = maxf(tremor, clampf(q, 0.0, 1.0))
