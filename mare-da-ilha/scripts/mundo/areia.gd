class_name Areia
extends Node3D
## Areia que cede: mapa de deformação em volta de quem anda. Pegada afunda, a areia deslocada sobe na
## borda, e o monte desliza até o ângulo de repouso (seca ~33 graus; úmida segura quase a pino).
## A lâmina d'água apaga as marcas.

const T := 384
const CEL := 0.05                       # m por célula
var h := PackedFloat32Array()           # deformação em metros
var centro := Vector2.ZERO
var tex: ImageTexture
var mundo: Mundo
var _sujo := false
var _t := 0.0
var _agitado := {}                      # blocos que ainda escorregam


func montar(m: Mundo) -> void:
	mundo = m
	h.resize(T * T)
	h.fill(0.0)
	tex = ImageTexture.create_from_image(_imagem())
	_envia()


func _imagem() -> Image:
	var b := PackedFloat32Array(); b.resize(T * T)
	for i in T * T:
		b[i] = h[i] * 2.0 + 0.5
	return Image.create_from_data(T, T, false, Image.FORMAT_RF, b.to_byte_array())


func _envia() -> void:
	mundo.fundo_mat.set_shader_parameter("marca", tex)
	mundo.fundo_mat.set_shader_parameter("marca_area", Vector4(centro.x, centro.y, 1.0 / (T * CEL), 0.0))


## Recentra quando quem anda chega perto da borda (as marcas que saem se perdem).
func seguir(p: Vector3) -> void:
	var q := Vector2(p.x, p.z)
	if (q - centro).length() < T * CEL * 0.3:
		return
	var novo := (q / CEL).round() * CEL
	var d := ((novo - centro) / CEL).round()
	var n := PackedFloat32Array(); n.resize(T * T); n.fill(0.0)
	for j in T:
		var sj := j + int(d.y)
		if sj < 0 or sj >= T:
			continue
		for i in T:
			var si := i + int(d.x)
			if si >= 0 and si < T:
				n[j * T + i] = h[sj * T + si]
	h = n
	centro = novo
	_sujo = true


## Pressiona a areia: elipse girada (rumo `ang`), meia-largura `a` e meio-comprimento `b`, carga em kN/m2.
func pisar(p: Vector3, ang: float, a: float, b: float, carga: float) -> void:
	var s := p.z - mundo.mar.praia_z(p.x)
	var umida := clampf(smoothstep(9.0, 4.0, s), 0.0, 1.0)
	var fundo := clampf(carga / lerpf(420.0, 1500.0, umida), 0.004, 0.09)
	var c := (Vector2(p.x, p.z) - centro) / CEL + Vector2(T, T) * 0.5
	var ra := int(ceil((b * 1.9) / CEL)) + 1
	var fr := Vector2(sin(ang), cos(ang)); var la := Vector2(fr.y, -fr.x)
	var tirado := 0.0
	var borda: Array[int] = []
	var ci := int(c.x); var cj := int(c.y)
	if ci < ra + 1 or cj < ra + 1 or ci >= T - ra - 1 or cj >= T - ra - 1:
		return
	for j in range(cj - ra, cj + ra + 1):
		for i in range(ci - ra, ci + ra + 1):
			var d := (Vector2(i + 0.5, j + 0.5) - c) * CEL
			var u := d.dot(la) / a; var v := d.dot(fr) / b
			var wa := 1.0 + 0.25 * v - 0.35 * exp(-pow((v + 0.15) / 0.3, 2.0)) * signf(u) * 0.6   # arco do pé
			var r := sqrt(u * u / (wa * wa) + v * v)
			if r < 1.0:
				var k := fundo * (1.0 - pow(r, 4.0)) * (1.0 + 0.35 * v)
				var novo := minf(h[j * T + i], -k)
				tirado += h[j * T + i] - novo
				h[j * T + i] = novo
			elif r < 1.65:
				borda.append(j * T + i)
	if not borda.is_empty():
		var sobe := tirado / borda.size() * lerpf(1.0, 0.55, umida)
		for q in borda:
			h[q] += sobe
	_agitado[Vector2i(ci, cj)] = [ra + 4, 10, lerpf(0.62, 1.9, umida)]
	_sujo = true


func _process(delta: float) -> void:
	# avalanche: onde a inclinação passa do ângulo de repouso, escorrega para o vizinho mais baixo
	for k: Vector2i in _agitado.keys():
		var q: Array = _agitado[k]
		var lim: float = float(q[2]) * CEL
		for j in range(maxi(k.y - q[0], 1), mini(k.y + q[0], T - 1)):
			for i in range(maxi(k.x - q[0], 1), mini(k.x + q[0], T - 1)):
				var o := j * T + i
				for n: int in [o + 1, o + T]:
					var df := h[o] - h[n]
					if absf(df) > lim:
						var m := (absf(df) - lim) * 0.25 * signf(df)
						h[o] -= m
						h[n] += m
		q[1] -= 1
		if q[1] <= 0:
			_agitado.erase(k)
		_sujo = true
	_t += delta
	if _t > 0.25:
		_t = 0.0
		_lavar()
	if _sujo:
		_sujo = false
		tex.update(_imagem())
		_envia()


func _lavar() -> void:
	var f := mundo.mar.frente_varrido(centro.x)
	var j1 := int((f - centro.y) / CEL + T * 0.5)
	if j1 <= 0:
		return
	for j in mini(j1, T):
		for i in T:
			var o := j * T + i
			if h[o] != 0.0:
				h[o] = 0.0 if absf(h[o]) < 0.001 else h[o] * 0.62
				_sujo = true
