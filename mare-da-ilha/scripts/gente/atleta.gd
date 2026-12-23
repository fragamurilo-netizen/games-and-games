class_name Atleta
extends Node3D
## O que se vê do surfista: corpo, prancha, cordinha, água pulando da borda, pele molhando e suando.
## A física mora em Surfista; aqui ela vira imagem.

var s: Surfista
var corpo: Corpo
var prancha: Prancha3D
var anima := Anima.new()
var terra: HumanAnimator
var pes := Pes.new()
var ficha := {}
var molhado := 0.0
var suor := 0.0
var esforco := 0.0
var leque: Leque
var cordinha: MeshInstance3D
var _cp: Array[Vector3] = []
var _ca: Array[Vector3] = []
var _pp: Array[Vector3] = []        # prancha solta: bico, rabeta esquerda, rabeta direita
var _pa: Array[Vector3] = []
var _pl: Array = []
var _em_terra := false
var carona: Jipe = null            # dirigindo
var _y_terra := 0.0
var yaw_terra := 0.0
var _cor_fio: StandardMaterial3D
const NC := 12


func montar(su: Surfista, f: Dictionary, pr: Dictionary) -> void:
	s = su
	ficha = f
	corpo = Corpo.new()
	add_child(corpo)
	corpo.montar(f)
	prancha = Prancha3D.new()
	add_child(prancha)
	prancha.montar(pr)
	anima.montar(s, corpo, f.get("estilo", {}))
	leque = Leque.new()
	add_child(leque)
	leque.montar(s.mar)
	cordinha = MeshInstance3D.new()
	cordinha.mesh = ImmediateMesh.new()
	_cor_fio = StandardMaterial3D.new()
	_cor_fio.albedo_color = Color.html(str(f.get("cordinha", "#1a2a44")))
	_cor_fio.roughness = 0.3
	_cor_fio.cull_mode = BaseMaterial3D.CULL_DISABLED
	cordinha.material_override = _cor_fio
	cordinha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(cordinha)
	for i in NC:
		_cp.append(s.pos); _ca.append(s.pos)
	s.evento.connect(_evento)


func trocar_prancha(pr: Dictionary) -> void:
	prancha.montar(pr)


func _evento(nome: String, _d: Dictionary) -> void:
	match nome:
		"caiu":
			_derruba()
		"largou":
			_larga()


## Base da prancha na água (X esquerda, Y deck, Z bico) com borda e arfagem da pose.
func base_prancha() -> Transform3D:
	var n := s.normal.normalized()
	var f := (s.frente - n * s.frente.dot(n)).normalized()
	var b := Basis(n.cross(f), n, f)
	var ro := anima.rolagem_prancha * PI / 180.0
	var ar := -anima.arfagem_prancha * PI / 180.0
	b = b * Basis(Vector3.RIGHT, ar) * Basis(Vector3.BACK, ro)
	var o := s.pos - n * anima.afunda + n * absf(sin(ro)) * 0.10
	if s.estado == Surfista.FURANDO:
		o.y -= maxf(s.prof, 0.0)
	return Transform3D(b.orthonormalized(), o)


## O ar e a água em volta do corpo: vento do dia, plano da superfície e a velocidade da água.
func _em_volta() -> void:
	var a := corpo.ar
	a["vento"] = Vector3(1.4, 0, -s.mar.vento)
	if s.estado == Surfista.TERRA and s.pos.y > 0.6:
		a["p"] = Vector3(0, -1000, 0)
		a["n"] = Vector3.UP
		return
	a["n"] = Vector3.UP
	a["p"] = Vector3(0, s.mar.altura_em(s.pos.x, s.pos.z), 0) if s.estado in [Surfista.MERGULHO, Surfista.NADANDO, Surfista.CAINDO, Surfista.FURANDO] else Vector3.ZERO
	if s.estado in [Surfista.SURFANDO, Surfista.VOANDO, Surfista.REMANDO]:
		a["n"] = s.normal
		a["p"] = s.pos
	var c: Array = _corrente(s.pos)
	a["corrente"] = c[1] if s.estado not in [Surfista.SURFANDO, Surfista.REMANDO] else s.vel * 0.3


func passo(dt: float) -> void:
	if dt <= 0.0:
		return
	_agua_na_pele(dt)
	_em_volta()
	if s.estado == Surfista.TERRA:
		_terra(dt)
		return
	_em_terra = false
	if s.estado == Surfista.CAINDO:
		_solto(dt)
		_corda(dt)
		return
	if corpo.solto:
		corpo.prender()
		anima.reset()
		_pp.clear()
	var tr := base_prancha()
	if s.estado in [Surfista.NADANDO, Surfista.MERGULHO]:
		var up := s.normal
		if s.estado == Surfista.MERGULHO:
			up = Vector3.UP
		var lado := up.cross(s.frente).normalized()
		var fr := s.frente.rotated(lado, -s.inclina)
		var bb := Basis(lado, fr.cross(lado), fr).orthonormalized()
		corpo.global_transform = Transform3D(bb, s.pos)
		anima.passo(dt, bb)
		corpo.aplicar(dt)
		_prancha_solta(dt)
		_corda(dt)
		leque.passo(dt, s, tr, 0.0)
		return
	_pp.clear()
	prancha.visible = true
	prancha.global_transform = tr
	anima.passo(dt, tr.basis)
	corpo.global_transform = base_prancha()
	prancha.global_transform = corpo.global_transform
	corpo.aplicar(dt)
	leque.passo(dt, s, corpo.global_transform, s.leque())
	_corda(dt)


func _agua_na_pele(dt: float) -> void:
	var na_agua := s.estado != Surfista.TERRA
	var alvo := 0.0
	if na_agua:
		alvo = 1.0 if s.estado != Surfista.SURFANDO and s.estado != Surfista.VOANDO else 0.72
	if s.estado in [Surfista.CAINDO, Surfista.FURANDO, Surfista.MERGULHO, Surfista.NADANDO]:
		molhado = 1.0
	molhado = move_toward(molhado, maxf(alvo, chuva), dt * (0.35 if alvo > molhado else 0.012))
	esforco = lerpf(esforco, clampf(1.0 - s.energia, 0.0, 1.0), dt * 0.2)
	suor = move_toward(suor, clampf(calor * (0.25 + esforco), 0.0, 1.0), dt * 0.02)
	corpo.molhado(molhado, suor)
	prancha.molhar(1.0 if na_agua else maxf(molhado, chuva))

var chuva := 0.0
var calor := 0.5


# ------------------------------------------------------------------ queda

## Largou de propósito: a prancha para de mexer com ele e fica boiando.
func _larga() -> void:
	var t := prancha.global_transform
	_pp = [t * Vector3(0, 0.05, s.comp * 0.5), t * Vector3(0.24, 0.03, -s.comp * 0.5), t * Vector3(-0.24, 0.03, -s.comp * 0.5), t * Vector3(0, 0.26, 0)]
	_pa = _pp.duplicate()
	_pl.clear()
	for i in 4:
		for k in range(i + 1, 4):
			_pl.append([i, k, _pp[i].distance_to(_pp[k])])


func _derruba() -> void:
	var giro := Vector3.ZERO
	var fr := s.frente
	match randi() % 3:
		0: giro = s.direita() * -4.5          # de cara, por cima do bico
		1: giro = fr * (5.0 if randf() < 0.5 else -5.0)
		2: giro = s.direita() * 3.6
	corpo.soltar(s.vel + s.normal * 1.2, giro, 1.0 / 60.0)
	var t := prancha.global_transform
	_pp = [t * Vector3(0, 0.05, s.comp * 0.5), t * Vector3(0.24, 0.03, -s.comp * 0.5), t * Vector3(-0.24, 0.03, -s.comp * 0.5), t * Vector3(0, 0.26, 0)]
	_pa.clear()
	var v := s.vel * 0.9 + s.normal * 2.2 + Vector3(randf_range(-1.5, 1.5), 1.0, randf_range(-1, 1))
	for i in 4:
		_pa.append(_pp[i] - (v + Vector3(0, 1.8 if i == 0 else 0.0, 0)) / 60.0)
	_pl.clear()
	for i in 4:
		for k in range(i + 1, 4):
			_pl.append([i, k, _pp[i].distance_to(_pp[k])])
	corpo.pose.boca = 0.7
	corpo.pose.olhos = 0.9


## Água em volta de um ponto: quanto está submerso e para onde a corrente puxa. Dentro da onda
## quebrando o fluxo gira em rolo; é ele que faz o corpo dar cambalhota.
func _corrente(p: Vector3) -> Array:
	var m := s.mar
	var y := m.altura_em(p.x, p.z)
	var o := m.onda_em(p.x, p.z)
	var v := Vector3.ZERO
	var sub := clampf((y - p.y) / 0.22 + 0.5, 0.0, 1.0)
	if o != null:
		var e2 := m.estado(o, p.x)
		var f := smoothstep(0.7, 1.4, e2.p) * smoothstep(3.4, 2.0, e2.p)
		if f > 0.01:
			var H := e2.H * e2.A
			var cen := Vector3(p.x, 0.32 * H + m.mare, o.zc + H * 0.55)
			var d := p - cen
			var raio := maxf(d.length(), 0.3)
			var w := (m.cb * 0.95) * f * exp(-pow(raio / (H * 0.75), 2.0))
			v = Vector3(0, -d.z, d.y) / raio * w * 1.0
			v.z += m.cb * 0.85 * f * exp(-pow(d.z / (H * 1.1), 2.0))
			v += Vector3(sin(p.z * 3.0 + m.t * 7.0), sin(p.x * 2.7 + m.t * 6.1), sin(p.y * 3.3 + m.t * 5.2)) * 1.6 * f
			sub = maxf(sub, 0.75 * f * exp(-pow(d.length() / (H * 0.7), 4.0)))
	return [sub, v]


func _solto(dt: float) -> void:
	if not corpo.solto:
		_derruba()
	var n := clampi(ceili(dt / 0.0125), 1, 4)
	for i in n:
		corpo.passo_solto(dt / n, _corrente, s.mar.chao)
	# a física do caldo manda no centro: puxa devagar o boneco para onde o surfista vai emergir
	var alvo := Vector3(s.pos.x, s.pos.y + (0.1 if s.prof < 0.2 else 0.0), s.pos.z)
	var d := alvo - corpo.pts[0]
	var k := (1.0 - exp(-dt * lerpf(0.6, 5.0, smoothstep(0.4, 2.4, s.t_estado))))
	for i in Corpo.NJ:
		corpo.pts[i] += d * k
		corpo.ant[i] += d * k
	corpo.aplicar(dt)
	_prancha_solta(dt)


func _prancha_solta(dt: float) -> void:
	if _pp.size() < 4:
		return
	if s.dano != null and s.dano.solta and s.estado != Surfista.CAINDO:
		pass
	var n := clampi(ceili(dt / 0.0125), 1, 4)
	var h := dt / n
	for it in n:
		for i in 4:
			var w: Array = _corrente(_pp[i])
			var sub: float = w[0]
			var v := (_pp[i] - _pa[i]) / h
			v += Vector3(0, -9.81 + sub * 27.0, 0) * h
			v += ((w[1] as Vector3) - v) * (1.0 - exp(-lerpf(0.05, 3.4, sub) * h))
			if s.longe:
				# presa num fio até o fundo: a onda leva, mas ela volta para perto
				v += Vector3(s.boia.x - _pp[i].x, 0, s.boia.z - _pp[i].z).limit_length(6.0) * 0.55 * h
			_pa[i] = _pp[i]
			_pp[i] += v.limit_length(15.0) * h
		for q in 4:
			for l: Array in _pl:
				var d := _pp[l[1]] - _pp[l[0]]
				var m := maxf(d.length(), 1e-4)
				var c := d * (0.5 * (m - float(l[2])) / m)
				_pp[l[0]] += c
				_pp[l[1]] -= c
		if not s.longe and not (s.dano != null and s.dano.solta):
			# cordinha puxa a rabeta quando estica (1,8 m)
			var tor := _tornozelo()
			var rab := (_pp[1] + _pp[2]) * 0.5
			var dd := tor - rab
			if dd.length() > 1.95:
				var c := dd.normalized() * (dd.length() - 1.95) * 0.5
				_pp[1] += c
				_pp[2] += c
		for i in 3:
			var y := s.mar.chao(_pp[i].x, _pp[i].z) + 0.04
			if _pp[i].y < y:
				_pp[i].y = y
	var ra := (_pp[1] + _pp[2]) * 0.5
	var z := (_pp[0] - ra).normalized()
	var x := (_pp[1] - _pp[2]).normalized()
	var yv := z.cross(x).normalized()
	x = yv.cross(z)
	prancha.global_transform = Transform3D(Basis(x, yv, z), (ra + _pp[0]) * 0.5 - yv * 0.04)
	s.pos_prancha = prancha.global_position


# ------------------------------------------------------------------ cordinha

func _tornozelo() -> Vector3:
	var k := 0 if s.goofy else 1
	return corpo.global_transform * (corpo._p[15 if k == 0 else 18] + Vector3(0, 0.05, 0))


func _corda(dt: float) -> void:
	var solta := s.longe or (s.dano != null and s.dano.solta)
	cordinha.visible = not solta
	if solta:
		return
	var a := _tornozelo()
	var b := prancha.global_transform * Vector3(0, Prancha3D.rocker_em(s.prancha, 0.03) + Prancha3D.espessura_em(s.prancha, 0.03) + 0.004, -s.comp * 0.47)
	var L := 1.8 / (NC - 1)
	if _cp[0].distance_to(a) > 6.0:
		for i in NC:
			_cp[i] = a.lerp(b, float(i) / (NC - 1)); _ca[i] = _cp[i]
	var h := minf(dt, 0.033)
	for i in range(1, NC - 1):
		var v := (_cp[i] - _ca[i]) * 0.94
		_ca[i] = _cp[i]
		_cp[i] += v + Vector3(0, -4.0, 0) * h * h
	for it in 10:
		_cp[0] = a
		_cp[NC - 1] = b
		for i in NC - 1:
			var d := _cp[i + 1] - _cp[i]
			var m := maxf(d.length(), 1e-4)
			if m > L:
				var c := d * (0.5 * (m - L) / m)
				if i > 0: _cp[i] += c
				if i < NC - 2: _cp[i + 1] -= c
	if s.estado in [Surfista.SURFANDO, Surfista.SUBINDO, Surfista.REMANDO, Surfista.SENTADO, Surfista.VOANDO]:
		var inv := prancha.global_transform.affine_inverse()
		for i in range(1, NC - 1):
			var q := inv * _cp[i]
			if absf(q.x) < 0.24 and absf(q.z) < s.comp * 0.5 and q.y < 0.09:
				q.y = 0.09
				_cp[i] = prancha.global_transform * q
	var im := cordinha.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var K := 5
	var aneis: Array = []
	for i in NC:
		var t := (_cp[mini(i + 1, NC - 1)] - _cp[maxi(i - 1, 0)]).normalized()
		var u := t.cross(Vector3(0.3, 1, 0.2)).normalized()
		var w := t.cross(u)
		var an := PackedVector3Array()
		for k in K + 1:
			var g := TAU * k / K
			an.append(u * cos(g) + w * sin(g))
		aneis.append(an)
	const R := 0.0034
	for i in NC - 1:
		for k in K:
			for q: Array in [[i, k], [i + 1, k], [i, k + 1], [i, k + 1], [i + 1, k], [i + 1, k + 1]]:
				var n: Vector3 = aneis[q[0]][q[1]]
				im.surface_set_normal(n)
				im.surface_add_vertex(_cp[q[0]] + n * R)
	im.surface_end()


# ------------------------------------------------------------------ em terra

func _terra(dt: float) -> void:
	if terra == null:
		terra = HumanAnimator.new()
		terra.setup(corpo.sk, corpo.medidas, hash(str(ficha.get("nome", "x"))) & 0xffff)
	if not _em_terra:
		_em_terra = true
		corpo.prender()
		yaw_terra = atan2(s.frente.x, s.frente.z)
		terra.snap_pose("em_pe")
		pes.soltar()
		_cp[0] = Vector3(1e6, 0, 0)
	if carona != null:
		corpo.global_transform = carona.global_transform * Transform3D(Basis.IDENTITY, Jipe.BANCO)
		terra.speed = 0.0
		terra.seat_h = Jipe.ASSENTO
		terra.set_pose("dirigir")
		terra.update(dt)
		_le_ossos()
		corpo.ventar(dt)
		prancha.visible = true
		prancha.global_transform = carona.global_transform * Jipe.no_teto(-0.3)
		cordinha.visible = false
		return
	var v := Vector2(s.vel.x, s.vel.z).length()
	if v > 0.15:
		yaw_terra = lerp_angle(yaw_terra, atan2(s.vel.x, s.vel.z), 1.0 - exp(-dt * 8.0))
	# o corpo passa por cima do relevo miúdo; quem segue cada monte é o pé
	_y_terra = lerpf(_y_terra, s.pos.y, 1.0 - exp(-dt * 6.0)) if absf(_y_terra - s.pos.y) < 0.6 else s.pos.y
	corpo.global_transform = Transform3D(Basis(Vector3.UP, yaw_terra), Vector3(s.pos.x, _y_terra, s.pos.z))
	terra.speed = v
	terra.set_pose("correr" if v > 2.6 else ("andar" if v > 0.12 else "em_pe"))     # uma vez só: trocar de pose recomeça a transição
	terra.bracos_quietos = s.na_mao
	terra.update(dt)
	_le_ossos()
	pes.passo(dt, corpo, s.mar, v)
	_le_ossos()
	corpo.ventar(dt)
	if s.na_mao:
		_debaixo_do_braco()
	elif s.longe:
		_prancha_solta(dt)
	prancha.visible = true
	cordinha.visible = false
	leque.passo(dt, s, corpo.global_transform, 0.0)

## Posição e giro de cada osso no espaço do corpo, para quem calcula por cima do clipe.
func _le_ossos() -> void:
	for i in Bones.MAIN:
		var q := corpo.sk.get_bone_global_pose(i)
		corpo._p[i] = q.origin
		corpo._g[i] = q.basis.get_rotation_quaternion()


const Bones = preload("res://scripts/actors/body/bones.gd")


## Prancha no braço direito, bico para a frente, deck para fora.
func _debaixo_do_braco() -> void:
	var sk := corpo.sk
	var gq := corpo._g[Bones.COLUNA]
	var alvo := corpo._p[0] + gq * Vector3(-0.300, -0.03, 0.04)
	var ik := corpo._dois_ossos(Bones.BRACO_D, Bones.ANTEBRACO_D, Bones.MAO_D, corpo._p[Bones.BRACO_D], alvo, gq * Vector3(-1.5, 0, -0.7), Vector3(0, 0, -1))
	var gp := corpo._g[Bones.OMBRO_D]
	sk.set_bone_pose_rotation(Bones.BRACO_D, gp.inverse() * (ik[0] as Quaternion))
	sk.set_bone_pose_rotation(Bones.ANTEBRACO_D, (ik[0] as Quaternion).inverse() * (ik[1] as Quaternion))
	sk.set_bone_pose_rotation(Bones.MAO_D, Quaternion.IDENTITY)
	for f in range(1, 5):
		for g in 3:
			sk.set_bone_pose_rotation(Bones.finger(-1, f, g), Quaternion(corpo._eixo_dedo[1], deg_to_rad([30.0, 38.0, 24.0][g])))
	var b := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))      # deck para fora
	var loc := Transform3D(Basis(gq) * Basis(Vector3.RIGHT, 0.10) * Basis(Vector3.BACK, -0.24) * b, corpo._p[0] + gq * Vector3(-0.212, 0.07, 0.10))      # borda de cima encostada na costela
	prancha.global_transform = corpo.global_transform * loc
