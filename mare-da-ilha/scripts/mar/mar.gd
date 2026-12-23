class_name Mar
extends Node3D
## O mar inteiro: ondas em série vindas do horizonte, que quebram onde o fundo manda e correm pela
## bancada. A mesma conta move a malha (mar.gdshaderinc) e responde à física (consultas abaixo).
## Eixos: X ao longo da praia, Z para a praia (a areia fica em +Z), Y para cima, metros.
## `lado` = +1 a onda corre para +X (esquerda), -1 para -X (direita), do ponto de vista do surfista.

const G := 9.81
const N := 512
const MAXO := 9
const SLOTS_FINOS := 5

class Onda extends RefCounted:
	var id := 0
	var chegada := 0.0        # instante em que passa em z_pico
	var zc := -9999.0
	var zc_ant := -9999.0
	var linha := 0
	var forca := 1.0          # multiplicador da altura
	var serie := false
	var tb := PackedFloat32Array()
	var h := PackedFloat32Array()
	var cam := PackedFloat32Array()
	var vao := 200.0
	var dono := -1            # surfista que está nela (prioridade)

var pico := {}
var altura := 2.0             # altura de face na quebra (m)
var periodo := 13.0
var vento := 3.0              # m/s; negativo = maral (do mar), positivo = terral
var mare := 0.0
var lado := 1
var z_pico := -120.0
var cb := 4.6
var x0 := -256.0
var dx := 1.0
var t := 0.0
var t_co := 2.4
var t_bo := 9.0
var ondas: Array[Onda] = []
var costa_z := PackedFloat32Array()
var quebra_z := PackedFloat32Array()
var recorte := PackedFloat32Array()
var prof_quebra := 2.0
var declive_fora := 0.05
var fundo_ondas: Array[Vector4] = []
var mat: ShaderMaterial
var malha: MeshInstance3D
var foco := Vector3.ZERO
var relevo: Relevo = null
var rng := RandomNumberGenerator.new()
var _prox_id := 0
var _prox_t := 0.0
var _serie_resta := 0
var so_serie := false         # escola: toda onda é boa, sem espera
var cavado := 0.0             # soma ao tipo das próximas ondas (mais tubo)
var _pausa := 0
var _img := PackedFloat32Array()
var _tex_linhas: ImageTexture
var _z_tab := PackedFloat32Array()   # z da crista por tempo relativo, passo 0,25 s
var _z_t0 := 0.0
var _livre: Array[int] = []
var _sujo := true
var varrido: Varrido = null    # água na areia (simulada na placa); null = conta balística
var areia_decl := 0.085
var areia_topo := 3.2
var linha_alta := 6.0          # até onde a maior onda costuma subir (m acima da linha d'água)
var areia_relevo := PackedFloat32Array()    # RG por célula: fofa, batida (Areia.gerar_relevo)
var aberto := false           # recife no meio do mar: depois da onda vem lagoa, não areia


func montar(p: Dictionary, cond := {}) -> void:
	Perfis.carregar()
	pico = p
	altura = float(cond.get("altura", p.get("altura", 2.0)))
	periodo = float(cond.get("periodo", p.get("periodo", 13.0)))
	vento = float(cond.get("vento", p.get("vento", 3.0)))
	mare = float(cond.get("mare", 0.0))
	lado = int(p.get("lado", 1))
	aberto = bool((p.get("cenario", {}) as Dictionary).get("sem_praia", false))
	z_pico = float(p.get("z_pico", -120.0))
	areia_decl = float(p.get("areia_declive", 0.085))
	areia_topo = float(p.get("areia_topo", 3.2))
	linha_alta = float(p.get("linha_alta", clampf((0.34 + 0.16 * minf(altura, 4.0)) / areia_decl, 4.0, 13.0)))
	t_co = float(p.get("tubo_dura", 2.4))
	rng.seed = int(cond.get("semente", 11))
	so_serie = bool(cond.get("so_serie", false))
	cb = 1.06 * sqrt(G * altura)
	prof_quebra = altura / float(p.get("gama", 0.95))
	declive_fora = float(p.get("declive", 0.05))
	dx = float(p.get("passo_x", 1.0))
	x0 = -N * dx * 0.5
	_costa()
	_tabela_z()
	var a := float(p.get("mexido", 0.08)) + maxf(-vento, 0.0) * 0.03 + absf(vento) * 0.004
	fundo_ondas = [_ondinha(46.0, 0.35, a), _ondinha(29.0, -0.5, a * 0.7), _ondinha(17.0, 1.0, a * 0.4)]
	_img.resize(N * MAXO * 4)
	for i in MAXO:
		_livre.append(i)
	_malha()
	t = 200.0
	_prox_t = t - 150.0
	while _prox_t < t + 40.0:
		_nova_onda()
	_atualiza(0.0)


func _ondinha(comp: float, ang: float, amp: float) -> Vector4:
	var k := TAU / comp
	return Vector4(sin(ang) * k, cos(ang) * k, sqrt(G * k), amp)


# ------------------------------------------------------------------ costa e fundo

func _costa() -> void:
	costa_z.resize(N); quebra_z.resize(N); recorte.resize(N)
	var obl := float(pico.get("obliquo", 0.0))
	var ru := FastNoiseLite.new()
	ru.seed = int(pico.get("semente", 3))
	ru.frequency = 0.008
	for i in N:
		var x := x0 + (i + 0.5) * dx
		var s := x * lado
		recorte[i] = ru.get_noise_1d(x * 6.0) * 0.5 + 0.5
		quebra_z[i] = z_pico + cb * _tb_base(x)
		costa_z[i] = obl * maxf(s, 0.0) + ru.get_noise_1d(x) * float(pico.get("recorte", 5.0))
		costa_z[i] = maxf(costa_z[i], minf(quebra_z[i], z_pico + 400.0) + 26.0)


## Tempo (s) até quebrar em x, contado da chegada ao pico: é o desenho da bancada.
func _tb_base(x: float) -> float:
	var s := x * lado
	var v: float = float(pico.get("corrida", 7.0)) if s > 0.0 else float(pico.get("corrida_tras", 14.0))
	var r := float(pico.get("arredonda", 6.0))
	var tb := (sqrt(x * x + r * r) - r) / v
	var sec: Array = pico.get("secoes", [])   # [[x, atraso_s, largura], ...] seções da bancada
	for q: Array in sec:
		tb += float(q[1]) * smoothstep(float(q[0]) - float(q[2]), float(q[0]) + float(q[2]), s)
	return tb


func _tabela_z() -> void:
	# integra dz/dt = c(z) para fora e para dentro
	var fora := PackedFloat32Array()
	var z := z_pico
	while z > -5200.0:
		fora.append(z)
		z -= _cel(z) * 0.25
	fora.reverse()
	_z_t0 = -(fora.size() - 1) * 0.25
	z = z_pico
	for i in 700:
		z += _cel(z) * 0.25
		fora.append(z)
	_z_tab = fora


func _cel(z: float) -> float:
	var q := z_pico - 12.0 - z
	if q <= 0.0:
		return cb
	return minf(cb * sqrt(1.0 + q * declive_fora / prof_quebra), 0.55 * G * periodo / TAU + cb * 0.3)


func z_da_crista(tr: float) -> float:
	var f := (tr - _z_t0) / 0.25
	if f <= 0.0:
		return _z_tab[0] + f * 0.25 * _cel(-5000.0)
	var i := mini(int(f), _z_tab.size() - 2)
	return lerpf(_z_tab[i], _z_tab[i + 1], minf(f - i, 1.0))


func _ix(x: float) -> float:
	return clampf((x - x0) / dx - 0.5, 0.0, N - 1.001)


func _am(a: PackedFloat32Array, x: float) -> float:
	var f := _ix(x)
	var i := int(f)
	return lerpf(a[i], a[i + 1], f - i)


func praia_z(x: float) -> float:
	return _am(costa_z, x)


## Areia sem o relevo miúdo, igual a praia.gdshaderinc: rampa, recortes da ressaca e berma.
func _areia(x: float, r: float) -> float:
	var h := areia_topo * (1.0 - exp(-r * areia_decl / areia_topo))
	h += 0.085 * (cos(x * 0.49) + 0.6 * cos(x * 0.213 + 1.3)) * smoothstep(0.0, 2.5, r) * smoothstep(linha_alta + 7.0, linha_alta, r)
	return h + 0.13 * exp(-pow((r - linha_alta - 1.4) / 1.5, 2.0))


func _areia_miuda(x: float, z: float, r: float) -> float:
	if areia_relevo.is_empty() or r > 60.0:
		return 0.0
	var k := Areia.RT
	var u := fposmod(x / Areia.TILE, 1.0) * k - 0.5
	var v := fposmod(z / Areia.TILE, 1.0) * k - 0.5
	var i := int(floorf(u)); var j := int(floorf(v))
	var fu := u - i; var fv := v - j
	var f := smoothstep(linha_alta - 0.4, linha_alta + 2.6, r)
	var g := 0.35 * (1.0 - f) * smoothstep(0.0, 2.0, r)
	var a := (posmod(j, k) * k + posmod(i, k)) * 2; var b := (posmod(j, k) * k + posmod(i + 1, k)) * 2
	var c := (posmod(j + 1, k) * k + posmod(i, k)) * 2; var d := (posmod(j + 1, k) * k + posmod(i + 1, k)) * 2
	var q := areia_relevo
	return lerpf(lerpf(q[a], q[b], fu), lerpf(q[c], q[d], fu), fv) * f + lerpf(lerpf(q[a + 1], q[b + 1], fu), lerpf(q[c + 1], q[d + 1], fu), fv) * g


## Altura do chão (fundo do mar ou areia) em relação ao nível médio.
func chao(x: float, z: float) -> float:
	var zs := praia_z(x)
	var r := z - zs
	if r >= 0.0 and aberto:
		return -prof_quebra * lerpf(0.42, 2.6, smoothstep(0.0, 160.0, r))
	if r >= 0.0:
		var h := _areia(x, r) + _areia_miuda(x, z, r)
		if relevo != null and (r > 44.0 or absf(x) > 200.0):
			return maxf(relevo.solo(x, z), 0.0)
		return h
	var plato := float(pico.get("plato", 0.5))          # 0 = praia lisa, 1 = laje rasa com degrau
	# a laje de coral termina em dedos e canais, não numa linha reta (só o fundo que se vê; a onda lê quebra_z)
	var zb := _am(quebra_z, x) - (sin(x * 0.17 + 0.4) + 1.3 * sin(x * 0.071 + 1.7) + 0.55 * sin(x * 0.43 + sin(x * 0.05) * 2.0)) * 3.6 * plato
	var larg := maxf(zs - zb, 8.0)
	var q := -r / larg
	if q < 1.0:
		var liso := pow(q, 0.8)
		var laje := minf(q * 5.0, 1.0) * 0.55 + 0.45 * smoothstep(0.55, 1.0, q)
		if aberto:
			return -prof_quebra * lerpf(0.42, 1.0, smoothstep(0.35, 1.0, q))
		return -prof_quebra * lerpf(liso, laje, plato)
	# depois da bancada o fundo despenca: é onde se mergulha (a onda não muda, ela lê a bancada)
	var fora := zb - z
	var queda := lerpf(4.0, 8.5, plato)
	return -minf(prof_quebra + fora * declive_fora + queda * smoothstep(3.0, 30.0, fora), 28.0)


# ------------------------------------------------------------------ séries de ondas

func _nova_onda() -> void:
	var o := Onda.new()
	o.id = _prox_id
	_prox_id += 1
	o.chegada = _prox_t
	if so_serie:
		o.serie = true
		o.forca = rng.randf_range(0.95, 1.05)
	elif _serie_resta > 0:
		_serie_resta -= 1
		o.serie = true
		o.forca = rng.randf_range(0.9, 1.12)
	else:
		o.forca = rng.randf_range(0.45, 0.72)
		_pausa -= 1
		if _pausa <= 0:
			_serie_resta = rng.randi_range(3, 5)
			_pausa = rng.randi_range(2, 4)
	_prox_t += periodo * rng.randf_range(0.93, 1.08)
	_preenche(o)
	ondas.append(o)


func _preenche(o: Onda) -> void:
	o.tb.resize(N); o.h.resize(N); o.cam.resize(N)
	var ru := FastNoiseLite.new()
	ru.seed = o.id * 31 + int(pico.get("semente", 3))
	ru.frequency = 0.02
	var var_s := float(pico.get("variacao", 0.5))
	var base_cam := float(pico.get("tipo", 1.6)) + cavado
	var alc := float(pico.get("alcance", 160.0))
	var alc2 := float(pico.get("alcance_tras", 60.0))
	var sec_h: Array = pico.get("tubos", [])    # [[x, largura, camada], ...] trechos mais cavados
	var terral := clampf(vento * 0.03, -0.35, 0.2)
	for i in N:
		var x := x0 + (i + 0.5) * dx
		var s := x * lado
		var fim := smoothstep(alc * 0.72, alc, s) if s > 0.0 else smoothstep(alc2 * 0.6, alc2, -s)
		var n1 := ru.get_noise_1d(x)
		var n2 := ru.get_noise_1d(x * 1.7 + 900.0)
		# onda menor demora mais a quebrar (precisa de menos fundo)
		o.tb[i] = _tb_base(x) + (1.0 - o.forca) * 2.2 + n1 * var_s * minf(absf(s) / 25.0, 1.0) + fim * fim * 26.0
		o.h[i] = altura * o.forca * (1.0 - 0.16 * clampf(absf(s) / alc, 0.0, 1.0)) * (1.0 + 0.08 * n2) * lerpf(1.0, 0.42, fim)
		var c := base_cam + n2 * 0.35 + terral
		for q: Array in sec_h:
			var w := exp(-pow((s - float(q[0])) / float(q[1]), 2.0))
			c = lerpf(c, float(q[2]), w)
		c *= lerpf(1.0, 0.55, smoothstep(0.8, 0.5, o.forca))
		o.cam[i] = clampf(c * (1.0 - fim * 0.7), 0.0, 2.99)


func _grava(o: Onda) -> void:
	if _livre.is_empty():
		return
	o.linha = _livre.pop_back()
	o.set_meta("ok", true)
	var b := o.linha * N * 4
	for i in N:
		_img[b + i * 4] = o.tb[i]
		_img[b + i * 4 + 1] = o.h[i]
		_img[b + i * 4 + 2] = o.cam[i]
		_img[b + i * 4 + 3] = float(o.id % 97) / 97.0
	_sujo = true


func _process(delta: float) -> void:
	_atualiza(0.0)


func avancar(delta: float) -> void:
	_atualiza(delta)


## Leva o mar para um instante gravado (replay) ou de volta para o presente.
func ir_para(quando_: float, lista: Array) -> void:
	for o in ondas:
		if o not in lista and _tem_linha(o):
			_livre.append(o.linha)
			o.remove_meta("ok")
	if quando_ < t:
		for o: Onda in lista:
			o.remove_meta("toque")
	ondas.assign(lista)
	t = quando_
	var pt := _prox_t
	_prox_t = 1e12               # no passado não nasce onda nova
	_atualiza(0.0)
	_prox_t = pt


func _atualiza(delta: float) -> void:
	t += delta
	while _prox_t < t + 160.0:
		_nova_onda()
	var vivos: Array[Onda] = []
	for o in ondas:
		o.zc_ant = o.zc
		o.zc = z_da_crista(t - o.chegada)
		var fim := praia_z(foco.x) + cb * 7.0 + 30.0
		if o.zc > fim:
			if _tem_linha(o):       # onda que nasceu já passada nunca teve linha
				_livre.append(o.linha)
				o.remove_meta("ok")
		else:
			vivos.append(o)
	ondas = vivos
	# as MAXO mais próximas da praia têm linha na textura (a lista já está em ordem de chegada)
	# no replay voltam ondas que já tinham morrido: as que sobram no fundo da fila devolvem a linha delas
	for i in range(MAXO, ondas.size()):
		if _tem_linha(ondas[i]):
			_livre.append(ondas[i].linha)
			ondas[i].remove_meta("ok")
	for i in mini(ondas.size(), MAXO):
		if not _tem_linha(ondas[i]):
			_grava(ondas[i])
		var esp := 400.0
		if i > 0:
			esp = minf(esp, ondas[i - 1].zc - ondas[i].zc)
		if i + 1 < ondas.size():
			esp = minf(esp, ondas[i].zc - ondas[i + 1].zc)
		ondas[i].vao = maxf(esp * 0.94, 8.0)
	if mat == null:
		return
	if _sujo:
		_sujo = false
		var im := Image.create_from_data(N, MAXO, false, Image.FORMAT_RGBAF, _img.to_byte_array())
		if _tex_linhas == null:
			_tex_linhas = ImageTexture.create_from_image(im)
		else:
			_tex_linhas.update(im)
		mat.set_shader_parameter("linhas", _tex_linhas)
	var arr: Array = []
	for i in MAXO:
		if i < ondas.size() and _tem_linha(ondas[i]):
			var o := ondas[i]
			arr.append(Vector4(o.zc, t - o.chegada, o.linha, o.vao))
		else:
			arr.append(Vector4(-6000.0 - i * 300.0, -900.0, 0, 200.0))
	mat.set_shader_parameter("ondas", arr)
	mat.set_shader_parameter("n_ondas", mini(ondas.size(), MAXO))
	mat.set_shader_parameter("t_mar", t)
	var cel := 0.34   # mesmo passo da malha perto do foco: os vértices não escorregam
	mat.set_shader_parameter("centro_x", roundf(foco.x / cel) * cel)
	mat.set_shader_parameter("centro", foco)


## Pontos onde o lábio está tocando a água nas ondas mais próximas: x do lado direito e do esquerdo
## do pico, por onda. 9999 = ainda não quebrou. Os respingos nascem em volta deles.
func quebras() -> PackedVector2Array:
	var r := PackedVector2Array()
	for k in 4:
		var v := Vector2(9999, 9999)
		if k < ondas.size() and t - ondas[k].chegada > -4.0:
			var o := ondas[k]
			if not o.has_meta("toque"):
				if estado(o, 0.0).p >= 1.0:
					o.set_meta("toque", Vector2(-0.5, 0.5))
			if o.has_meta("toque"):
				v = o.get_meta("toque")
				var n := 0
				while n < 60 and v.y < 300.0 and estado(o, v.y).p > 1.0:
					v.y += 0.5; n += 1
				n = 0
				while n < 60 and v.x > -300.0 and estado(o, v.x).p > 1.0:
					v.x -= 0.5; n += 1
				o.set_meta("toque", v)
		r.append(v)
	return r


func _tem_linha(o: Onda) -> bool:
	return o.has_meta("ok")


# ------------------------------------------------------------------ malha

func _malha() -> void:
	# x: passo fino perto do foco, crescendo até o horizonte
	var xs := PackedFloat32Array()
	var x := 0.0
	var p := 0.34
	while x < 7000.0:
		xs.append(x)
		if x > 40.0:
			p *= 1.055
		x += p
	var X := PackedFloat32Array()
	for i in range(xs.size() - 1, 0, -1):
		X.append(-xs[i])
	X.append_array(xs)
	# linhas: (tipo/slot, parâmetro). y = slot; z = coluna do perfil, ou -1-g no vão depois da onda
	var L: Array[Vector2] = []
	# praia -> frente da onda 0. 2..1: a faixa onde a água corre na areia (36 m, passo de 36 cm);
	# 1..0: dali até o pé da onda
	for g in 101:
		L.append(Vector2(-1.0, 2.0 - g / 100.0))
	for g in range(1, 23):
		L.append(Vector2(-1.0, 1.0 - pow(g / 22.0, 0.8)))
	for s in MAXO:
		var fino := s < SLOTS_FINOS
		var c := 223.0
		while c >= 0.0:
			L.append(Vector2(s, c))
			var passo := 1.0
			if not fino:
				passo = 5.0
			elif c < 70.0:
				passo = 2.0 if c > 40.0 else 3.0
			elif c > 200.0:
				passo = 2.0
			c -= passo
		L.append(Vector2(s, 0.0))
		var ng := 8 if fino else 5
		if s < MAXO - 1:
			for g in range(1, ng):
				L.append(Vector2(s + 100.0, float(g) / ng))
	for g in range(1, 26):
		L.append(Vector2(200.0, pow(g / 25.0, 3.0)))
	var nx := X.size()
	var nl := L.size()
	var v := PackedVector3Array()
	v.resize(nx * nl)
	for j in nl:
		for i in nx:
			v[j * nx + i] = Vector3(X[i], L[j].x, L[j].y)
	var idx := PackedInt32Array()
	idx.resize((nx - 1) * (nl - 1) * 6)
	var k := 0
	for j in nl - 1:
		for i in nx - 1:
			var a := j * nx + i
			idx[k] = a; idx[k + 1] = a + nx; idx[k + 2] = a + 1
			idx[k + 3] = a + 1; idx[k + 4] = a + nx; idx[k + 5] = a + nx + 1
			k += 6
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v
	ar[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar, [], {}, 0)
	m.custom_aabb = AABB(Vector3(-8000, -60, -8000), Vector3(16000, 120, 16000))
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/agua.gdshader")
	mat.set_shader_parameter("perfis", Perfis.tex)
	mat.set_shader_parameter("cb", cb)
	mat.set_shader_parameter("x0", x0)
	mat.set_shader_parameter("dx", dx)
	mat.set_shader_parameter("t_co", t_co)
	mat.set_shader_parameter("t_bo", t_bo)
	mat.set_shader_parameter("mare", mare)
	mat.set_shader_parameter("vento", vento)
	mat.set_shader_parameter("altura", altura)
	mat.set_shader_parameter("fundo_ondas", fundo_ondas)
	mat.set_shader_parameter("decl_areia", float(pico.get("areia_declive", 0.085)))
	mat.set_shader_parameter("mar_aberto", 1.0 if aberto else 0.0)
	mat.set_shader_parameter("costa_tex", _tex_costa())
	mat.set_shader_parameter("rolo_t", Texturas.mar("rolo"))
	for n: String in ["marola", "espuma", "espuma_n", "ruido"]:
		mat.set_shader_parameter(n, Texturas.mar(n))
	var cor: Dictionary = pico.get("agua", {})
	mat.set_shader_parameter("absorve", _v3(cor.get("absorve", [0.42, 0.075, 0.05])))
	mat.set_shader_parameter("espalha", _v3(cor.get("espalha", [0.004, 0.030, 0.036])))
	malha = MeshInstance3D.new()
	malha.mesh = m
	malha.material_override = mat
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	malha.layers = 2
	add_child(malha)


func _tex_costa() -> ImageTexture:
	var a := PackedFloat32Array()
	a.resize(N * 4)
	for i in N:
		a[i * 4] = costa_z[i]; a[i * 4 + 1] = quebra_z[i]; a[i * 4 + 2] = recorte[i]
	return ImageTexture.create_from_image(Image.create_from_data(N, 1, false, Image.FORMAT_RGBAF, a.to_byte_array()))


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ------------------------------------------------------------------ consultas da física

## Estado da onda `o` em x: p (fase), H, cam, st (esticado), A (amplitude).
class Est extends RefCounted:
	var p := -3.0
	var H := 1.0
	var A := 1.0
	var st := 1.0
	var cam := 1.0

func fase_p(tr: float, H: float, cam: float) -> float:
	var u := sqrt(maxf(H, 0.15) / G)
	var tp := Perfis.por_camada(Perfis.T_PRE, cam) * u * 1.25
	var to := Perfis.por_camada(Perfis.T_OV, cam) * u
	var tc := t_co * u
	if tr < 0.0:
		return maxf(tr / tp, -3.0)
	if tr < to:
		return tr / to
	if tr < to + tc:
		return 1.0 + (tr - to) / tc
	return minf(2.0 + (tr - to - tc) / t_bo, 3.0)


## Instante em que a onda chega à fase `p` (negativa = armando) no ponto x, e onde a crista estará.
func quando(o: Onda, x: float, p: float) -> float:
	var f := _ix(x)
	var i := int(f)
	f -= i
	var H := maxf(lerpf(o.h[i], o.h[i + 1], f), 0.05)
	var cam := lerpf(o.cam[i], o.cam[i + 1], f)
	var tp := Perfis.por_camada(Perfis.T_PRE, cam) * sqrt(maxf(H, 0.15) / G) * 1.25
	return o.chegada + lerpf(o.tb[i], o.tb[i + 1], f) + p * tp


func estado(o: Onda, x: float) -> Est:
	var e := Est.new()
	var f := _ix(x)
	var i := int(f)
	f -= i
	e.H = maxf(lerpf(o.h[i], o.h[i + 1], f), 0.05)
	e.cam = lerpf(o.cam[i], o.cam[i + 1], f)
	e.p = fase_p(t - o.chegada - lerpf(o.tb[i], o.tb[i + 1], f), e.H, e.cam)
	var s := smoothstep(-0.55, -3.0, e.p)
	e.st = minf(1.0 + 3.0 * s, o.vao / (e.H * (Perfis.WB + Perfis.WF)))
	var zs := lerpf(costa_z[i], costa_z[i + 1], f)
	e.A = lerpf(1.0, 0.55, s) * smoothstep(zs + 2.0, zs - 45.0, o.zc)
	e.A *= smoothstep(-1500.0, -700.0, o.zc) * 0.35 + 0.65
	return e


func swell_fundo(x: float, z: float) -> float:
	var h := 0.0
	for f in fundo_ondas:
		h += f.w * cos(f.x * x + f.y * z - f.z * t)
	return h


## Ponto da superfície da onda `o` em (x, coluna): Vector3 mundial.
func ponto(o: Onda, x: float, col: float, e: Est = null) -> Vector3:
	if e == null:
		e = estado(o, x)
	var q := Perfis.ponto(e.cam, e.p, col)
	var z := o.zc + q.x * e.H * e.st
	return Vector3(x, q.y * e.H * e.A + swell_fundo(x, z) * 0.6 + mare, z)


## Velocidade da água no ponto (x, coluna), no referencial do mundo.
func vel_agua(o: Onda, x: float, col: float, e: Est = null) -> Vector3:
	if e == null:
		e = estado(o, x)
	var q := Perfis.ponto(e.cam, e.p, col)
	var k := cb / Perfis.por_camada(Perfis.C_W, e.cam)
	# antes de quebrar a água anda bem menos que a onda; atrás da crista também
	k *= lerpf(0.5, 1.0, smoothstep(-1.1, 0.05, e.p)) * lerpf(0.55, 1.0, smoothstep(Perfis.C_A - 22.0, Perfis.C_A - 2.0, col))
	return Vector3(0.0, q.w * k * e.A, q.z * k * e.A / maxf(e.st, 1.0))


## Onda cuja janela contém (x, z); null no mar aberto entre ondas.
func onda_em(x: float, z: float) -> Onda:
	for i in mini(ondas.size(), MAXO):
		var o := ondas[i]
		if absf(z - o.zc) < 90.0:
			var e := estado(o, x)
			if z < o.zc + Perfis.WF * e.H * e.st and z > o.zc - Perfis.WB * e.H * e.st:
				return o
	return null


## Altura mais alta da água em (x, z) (ignora a parte de baixo do lábio).
func altura_em(x: float, z: float) -> float:
	var o := onda_em(x, z)
	if o == null:
		return maxf(swell_fundo(x, z) * 0.6 + mare, _varrido(x, z))
	var e := estado(o, x)
	var melhor := -1e9
	var ant := Perfis.ponto(e.cam, e.p, 0.0)
	var alvo := (z - o.zc) / (e.H * e.st)
	var c := 0
	while c < Perfis.COL - 1:
		var passo := 6
		c = mini(c + passo, Perfis.COL - 1)
		var q := Perfis.ponto(e.cam, e.p, c)
		if (ant.x - alvo) * (q.x - alvo) <= 0.0 and absf(q.x - ant.x) > 1e-5:
			melhor = maxf(melhor, lerpf(ant.y, q.y, (alvo - ant.x) / (q.x - ant.x)))
		ant = q
	if melhor < -1e8:
		melhor = 0.0
	return maxf(melhor * e.H * e.A + swell_fundo(x, z) * 0.6 + mare, _varrido(x, z))


## Ar em volta do ponto: x = água logo abaixo, y = lábio logo acima (INF quando o céu está livre).
## Dentro do tubo a conta de `altura_em` daria o alto do lábio; aqui vale a parede.
func vao(p: Vector3) -> Vector2:
	var o := onda_em(p.x, p.z)
	if o == null:
		return Vector2(altura_em(p.x, p.z), INF)
	var e := estado(o, p.x)
	var ha := e.H * e.A
	var ys := Perfis.cortes(e.cam, e.p, (p.z - o.zc) / (e.H * e.st))
	if ys.is_empty():
		return Vector2(altura_em(p.x, p.z), INF)
	var base := swell_fundo(p.x, p.z) * 0.6 + mare
	var y0 := (p.y - base) / maxf(ha, 0.02)
	var i := 0
	while i + 2 < ys.size():
		if y0 <= (ys[i + 1] + ys[i + 2]) * 0.5:
			return Vector2(maxf(ys[i] * ha + base, _varrido(p.x, p.z)), ys[i + 1] * ha + base)
		i += 2
	return Vector2(maxf(ys[i] * ha + base, _varrido(p.x, p.z)), INF)


## Dá para ver `b` a partir de `a` sem atravessar água nem areia? Confere mais pontos perto de `b`,
## onde o lábio, que é fino, passa por cima.
func livre_entre(a: Vector3, b: Vector3, n := 9) -> bool:
	for i in n:
		var p := b.lerp(a, pow(float(i + 1) / float(n), 1.7))
		var v := vao(p)
		if p.y < v.x - 0.04 or p.y > v.y + 0.04 or p.y < chao(p.x, p.z):
			return false
	return true


## Coluna do perfil mais próxima do ponto (z, y), procurando perto de `col0` (ou em tudo se < 0).
func coluna_perto(o: Onda, x: float, z: float, y: float, col0 := -1.0, e: Est = null) -> float:
	if e == null:
		e = estado(o, x)
	var a := (z - o.zc) / (e.H * e.st)
	var b := (y - mare - swell_fundo(x, z) * 0.6) / maxf(e.H * e.A, 0.02)
	var ex := e.st        # distância em metros: pesa x e y pela escala de verdade
	var ey := e.A
	var ini := 0.0
	var fim := float(Perfis.COL - 1)
	var passo := 4.0
	if col0 >= 0.0:
		ini = maxf(col0 - 9.0, 0.0)
		fim = minf(col0 + 9.0, fim)
		passo = 1.5
	var mc := ini
	var md := 1e18
	var c := ini
	while c <= fim:
		var q := Perfis.ponto(e.cam, e.p, c)
		var dd := pow((q.x - a) * ex, 2.0) + pow((q.y - b) * ey, 2.0)
		if dd < md:
			md = dd; mc = c
		c += passo
	for it in 10:
		passo *= 0.5
		for s: float in [-passo, passo]:
			var cc := clampf(mc + s, 0.0, Perfis.COL - 1)
			var q := Perfis.ponto(e.cam, e.p, cc)
			var dd := pow((q.x - a) * ex, 2.0) + pow((q.y - b) * ey, 2.0)
			if dd < md:
				md = dd; mc = cc
	return mc


## Lâmina que sobe a areia depois que a onda morre (lançamento balístico na rampa).
func frente_varrido(x: float) -> float:
	var zs := praia_z(x)
	var b := float(pico.get("areia_declive", 0.085))
	var r := 0.0
	for i in mini(ondas.size(), 4):
		var o := ondas[i]
		var ta := (o.zc - (zs - 3.0)) / cb
		if ta > 0.0:
			var e_h := o.h[int(_ix(x))]
			var u := 1.25 * sqrt(G * minf(e_h, 2.2) * 0.42) * (0.85 + 0.3 * _am(recorte, x))
			r = maxf(r, u * ta - 0.5 * G * b * 0.62 * ta * ta)
	return zs + r


func _varrido(x: float, z: float) -> float:
	if aberto:
		return -1e9
	var zs := praia_z(x)
	if varrido != null and not varrido.resumo.is_empty():
		if z < zs - 9.0:
			return -1e9
		var q := varrido.em(x, z - zs)
		return chao(x, z) + q.x if q.x > 0.004 else -1e9
	if z < zs - 1.0:
		return -1e9
	if z < frente_varrido(x):
		return chao(x, z) + 0.05
	return -1e9


## Espuma/turbulência em (x, z): 0 limpo, 1 dentro do espumeiro.
func turbulencia(x: float, z: float) -> float:
	for i in mini(ondas.size(), 5):
		var o := ondas[i]
		var d := z - o.zc
		if d < 3.0 and d > -60.0:
			var e := estado(o, x)
			if e.p > 1.0:
				return clampf(1.0 - maxf(-d, 0.0) / 30.0, 0.0, 1.0)
	return 0.0


## Passa a forma da água para outro material que inclua mar.gdshaderinc.
func copiar_para(m: ShaderMaterial) -> void:
	for k: String in ["linhas", "costa_tex", "ondas", "n_ondas", "t_mar", "cb", "x0", "dx", "t_co", "t_bo", "mare", "fundo_ondas"]:
		m.set_shader_parameter(k, mat.get_shader_parameter(k))
