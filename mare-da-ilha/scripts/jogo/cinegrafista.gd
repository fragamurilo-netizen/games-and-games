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
var tapado := false               # a água está na frente do surfista
var _off := Vector3(0, 1.8, 4.0)
var _olha := Vector3.ZERO
var _fov := 55.0
var _corte := true
var _fixo := Vector3.ZERO
var _t := 0.0
var _junto := false
var _cand := 0
var _t_cand := 0.0
var _caldo := false
var _olha_caldo := Vector3.ZERO
var _lado_caldo := 1.0
var _cego := 0.0                  # há quanto tempo a água tapa o surfista
var _t_corte := 0.0
var _dir := Vector3(0, 0, -1)
var _olho := Vector3(0, 0, -1)    # para onde a 1ª pessoa olha surfando, já suavizado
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


## Ponto de vista que não fica dentro da água. Debaixo do lábio, fica entre a parede e o teto do tubo.
func _livra(p: Vector3, folga := 0.45) -> Vector3:
	var v := mundo.mar.vao(p)
	var piso := maxf(v.x, mundo.mar.chao(p.x, p.z))
	if v.y == INF:
		p.y = maxf(p.y, piso + folga)
	else:
		var g := maxf(v.y - piso, 0.0)
		p.y = clampf(p.y, piso + minf(folga, g * 0.45), v.y - minf(0.35, g * 0.45))
	return p


## Primeiro lugar da lista de onde dá para ver o surfista. Só troca quando a água tapa a vista, e
## volta para o preferido assim que ele abre.
func _escolhe(lista: Array[Vector3], c: Vector3, dt: float) -> Vector3:
	var rosto := c + Vector3(0, 0.25, 0)
	_t_cand += dt
	_cand = mini(_cand, lista.size() - 1)
	if _corte or _t_cand > 0.12:
		var fim := lista.size()
		if not _corte and mundo.mar.livre_entre(_livra(lista[_cand], 0.3), rosto):
			fim = _cand if _t_cand > 0.5 else 0
		else:
			_t_cand = 0.0
		for i in fim:
			if mundo.mar.livre_entre(_livra(lista[i], 0.3), rosto):
				_cand = i
				_t_cand = 0.0
				break
	return lista[_cand]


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
	if s.estado == Surfista.CAINDO and modo in [ATRAS, CANAL, AGUA] and s.t_estado > 0.12:
		# caldo: sobe para ver por cima da espuma onde ele some e onde a prancha e a cabeça voltam
		var topo := Vector3(c.x, maxf(mar.altura_em(c.x, c.z), c.y) + 0.35, c.z)
		var lista: Array[Vector3] = []
		if not _caldo:
			_lado_caldo = signf(global_position.x - c.x)       # fica do lado em que já estava
		for q: Vector3 in [Vector3(5.5, 2.4, 3.5), Vector3(5.5, 3.6, 2.5), Vector3(4.0, 4.6, 2.5), Vector3(2.0, 5.6, 3.0), Vector3(3.0, 4.6, -4.0)]:
			lista.append(topo + Vector3(_lado_caldo * q.x, q.y, q.z))
		pos = _escolhe(lista, topo, dt)
		_caldo = true
		_olha_caldo = topo
	elif _caldo and s.t_estado > 0.6:
		_caldo = false
		_corte = modo == AGUA
	match modo if not (_caldo and s.estado == Surfista.CAINDO) else -1:
		-1:
			olha = _olha_caldo
			fv = 52.0
			k = 5.0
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
				var alto := lerpf(1.75, 0.95, s.no_tubo)
				var fora := lerpf(1.7, 0.25, s.no_tubo)
				var col := s.col + lerpf(6.0, 0.0, s.no_tubo)
				var cima := s.normal.lerp(Vector3.UP, 0.55).normalized()
				var lista: Array[Vector3] = []
				for q: Array in [[1.0, 1.0, 0.0], [0.7, 0.8, 0.3], [0.5, 0.7, 0.7], [0.7, 0.45, 0.0], [0.5, 0.45, 0.0], [0.35, 0.5, 0.3], [0.55, 0.6, 2.0]]:
					var pe := mar.ponto(s.onda, c.x - sent * d * float(q[0]), clampf(col + float(q[2]) * 14.0, 60.0, 210.0))
					lista.append(pe + cima * alto * float(q[1]) + Vector3(0, 0, fora * float(q[1])))
				pos = _escolhe(lista, c, dt)
				if s.estado == Surfista.VOANDO:
					pos.y = maxf(pos.y, c.y - 0.3)
				olha = c + Vector3(sent * 1.6, 0.05, 0.1)
				_dir = Vector3(sent, 0, -0.2).normalized()
				fv = lerpf(62.0, 82.0, s.no_tubo) + clampf(s.vel_rel - 8.0, 0.0, 8.0) * 1.2
				k = 7.0
			elif s.estado == Surfista.MERGULHO:
				pos = c - fr * 3.0 + Vector3(0, 0.7, 0)
				olha = c + fr * 1.0
				livra = false
				fv = 68.0
			else:
				_dir = _dir.lerp(fr, 1.0 - exp(-dt * 2.2)).normalized() if _dir.dot(fr) > -0.95 else (_dir + Vector3(0.05, 0, 0.02)).normalized()
				var d := 4.6 if s.estado != Surfista.TERRA else 3.6
				pos = c - _dir * d + Vector3(0, 1.45 if s.estado != Surfista.TERRA else 0.75, 0)
				olha = c + _dir * 2.0 + Vector3(0, 0.25, 0)
				fv = 58.0
				if s.onda == null and s.estado in [Surfista.REMANDO, Surfista.SENTADO]:
					k = 3.5
		CANAL:
			var sent := l
			var lista: Array[Vector3] = []
			for q: Vector3 in [Vector3(7.5, 1.15, 7.0), Vector3(9.5, 0.85, 4.8), Vector3(10.0, 0.6, 2.8), Vector3(10.0, 0.45, 1.7), Vector3(8.0, 0.4, 0.8), Vector3(6.0, 0.35, 0.3), Vector3(4.0, 0.35, 0.2)]:
				lista.append(_livra(Vector3(c.x + sent * q.x, -50.0, c.z + q.z), q.y))
			pos = _escolhe(lista, c, dt)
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
			var lista: Array[Vector3] = []
			for q: Vector3 in [Vector3(9.0, 9.5, 11.0), Vector3(11.0, 6.0, 12.0), Vector3(13.0, 3.6, 9.5), Vector3(12.0, 2.2, 5.0), Vector3(14.0, 1.4, 3.2), Vector3(12.0, 0.8, 1.5), Vector3(8.0, 0.4, 0.5)]:
				lista.append(c + Vector3(l * q.x, q.y, q.z))
			pos = _escolhe(lista, c, dt)
			olha = c + Vector3(l * 1.5, 0, -1.0)
			fv = 52.0
			k = 2.2 if _cand < 3 else 4.0
		PRIMEIRA:
			var co := alvo.corpo
			var g := co.global_transform.basis * Basis(co._g[4]) if not co.solto else co.global_transform.basis * Basis(co._g[4])
			var cab := co.global_transform * co._p[4]
			var dirv := (g * Vector3(0, -0.06, 1)).normalized()
			if surf and not co.solto:
				# a cabeça da pose mergulha com o corpo na cavada; o olho não: procura a linha à frente, com o
				# bico da prancha e a mão da frente na parte de baixo da imagem
				var bico := Vector3(s.frente.x, s.frente.y * 0.6, s.frente.z).normalized()
				var para := (bico + Vector3(signf(s.vel.x) if absf(s.vel.x) > 1.0 else l, 0, 0) * (0.35 + 0.65 * s.no_tubo) + dirv * 0.25).normalized()
				para.y = clampf(para.y - 0.26, -0.58, 0.30)
				_olho = para if _corte else _olho.lerp(para, 1.0 - exp(-dt * 7.0))
				dirv = _olho.normalized()
			else:
				_olho = dirv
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
			# boia onde o surfista vai passar daqui a dois segundos; quando ele passa, espera mais à frente
			# e, quando o tubo fecha, nada na frente dele, olhando para dentro
			var vh := Vector3(s.vel.x, 0.0, s.vel.z)
			var antes := _junto
			_junto = surf and s.no_tubo > (0.05 if _junto else 0.35)
			if antes != _junto:
				_corte = true
			var passou := surf and vh.length() > 1.0 and (c - _fixo).dot(vh.normalized()) > 1.2
			if _corte or passou or _cego > 0.2 or _fixo.distance_to(c) > 30.0:
				_fixo = c + Vector3(l * 5.0, 0, 3.2)
				if surf:
					var lista: Array[Vector3] = []
					for q: Vector2 in [Vector2(2.0, 3.0), Vector2(1.6, 1.8), Vector2(1.2, 1.0), Vector2(0.8, 2.0), Vector2(0.5, 1.0)]:
						lista.append(_livra(c + vh * q.x + Vector3(0, -50.0, q.y), 0.28))
					_cand = 0
					_t_cand = 9.0
					_fixo = _escolhe(lista, c, dt)
				_cego = 0.0
			pos = _livra(_fixo, 0.28)
			if _junto:
				var lista: Array[Vector3] = []
				for q: Vector3 in [Vector3(6.0, 0.35, 1.6), Vector3(5.5, 0.35, 0.7), Vector3(4.0, 0.35, 0.3), Vector3(2.8, 0.35, 0.2)]:
					lista.append(_livra(Vector3(c.x + signf(s.vel.x) * q.x, -50.0, c.z + q.z), q.y))
				pos = _escolhe(lista, c, dt)
			olha = c
			fv = clampf(rad_to_deg(2.0 * atan(2.4 / maxf(c.distance_to(pos), 1.5))), 13.0, 78.0)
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
		livra = true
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
	if modo == PRAIA or (modo == AGUA and not _junto and not (_caldo and s.estado == Surfista.CAINDO)):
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
			up = Vector3.UP.lerp(alvo.corpo.global_transform.basis * (Basis(alvo.corpo._g[4]) * Vector3.UP), 0.30).normalized()
		look_at(o, up)
	fov = clampf(_fov / zoom, 3.0, 120.0)
	if Engine.get_process_frames() % 3 == 0 or not is_inside_tree():
		tapado = surf and not (modo in [PRIMEIRA, PRANCHA]) and not mar.livre_entre(p, c + Vector3(0, 0.25, 0))
	_cego = _cego + dt if tapado else 0.0
	var ag := mar.vao(p).x
	submersa = 1.0 if p.y < ag - 0.02 and s.no_tubo < 0.2 and not (surf and modo == ATRAS) else 0.0


## Corte de transmissão: segura cada plano alguns segundos e muda quando a ação muda.
func _dirigir() -> void:
	var s := alvo.s
	var surf := s.estado in [Surfista.SURFANDO, Surfista.VOANDO, Surfista.SUBINDO]
	var minimo := 2.6 if surf else 4.5
	if _t_corte < minimo and not (_cego > 0.25 and _t_corte > 0.5):
		return
	var quer := modo
	if s.no_tubo > 0.6:
		quer = [CANAL, ATRAS, PRIMEIRA, AGUA][_rng.randi() % 4]
	elif surf:
		quer = [CANAL, PRAIA, ATRAS, DRONE, AGUA, CANAL][_rng.randi() % 6]
	else:
		quer = [ATRAS, DRONE, AGUA, PRAIA][_rng.randi() % 4]
	if _cego > 0.25 and quer == modo:
		quer = CANAL if modo != CANAL else DRONE
	if quer != modo or _t_corte > minimo * 1.6:
		cortar(quer)


func tremer(q: float) -> void:
	tremor = maxf(tremor, clampf(q, 0.0, 1.0))
