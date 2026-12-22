class_name AguaPerfis
extends RefCounted
## Tabela de perfis da onda, saída da simulação de escoamento potencial (tools/ondas/bem.py).
## Camada = tipo de onda (0 gorda, 1 cavada, 2 tubular, 3 laje); linha = fase; coluna = ponto do perfil.
## Cada ponto traz x, y (em alturas de onda) e a velocidade real da água u, v (em raiz de g vezes H).
## Fase p: -1..0 armando, 0 = parede em pé, 1 = lábio toca a água, 1..2 tubo fechando, 2..3 espumeiro.

static var CAM := 4
static var LIN := 160
static var COL := 224
static var PRE := 48
static var OV := 56
static var CO := 40
static var BO := 16
static var C_A := 88      # coluna da crista / ponta do lábio
static var C_B := 200     # coluna do cavado (pé da onda)
static var WB := 5.0
static var WF := 4.6
static var T_PRE := PackedFloat32Array([3.2, 3.2, 4.0, 3.1])
static var T_OV := PackedFloat32Array([1.5, 1.48, 1.52, 1.77])
static var C_W := PackedFloat32Array([0.74, 0.74, 0.84, 0.72])
static var d := PackedFloat32Array()
static var tex: Texture2DArray


static func carregar() -> void:
	if not d.is_empty():
		return
	d = FileAccess.get_file_as_bytes("res://agua/dados/perfis.bin").to_float32_array()
	var imgs: Array[Image] = []
	for c in CAM:
		var a := PackedFloat32Array()
		a.resize(LIN * COL * 4)
		for l in LIN:
			var o := (c * LIN + l) * COL * 4
			# S: comprimento de arco assinado. Do lábio para a frente mede da borda da frente; das costas, da de trás
			var s := PackedFloat32Array()
			s.resize(COL)
			s[0] = -WB
			for j in range(1, C_A):
				s[j] = s[j - 1] + Vector2(d[o + j * 4] - d[o + j * 4 - 4], d[o + j * 4 + 1] - d[o + j * 4 - 3]).length()
			s[COL - 1] = WF
			for j in range(COL - 2, C_A - 1, -1):
				s[j] = s[j + 1] - Vector2(d[o + j * 4] - d[o + j * 4 + 4], d[o + j * 4 + 1] - d[o + j * 4 + 5]).length()
			var q := l * COL * 4
			for j in COL:
				a[q + j * 4] = d[o + j * 4]
				a[q + j * 4 + 1] = d[o + j * 4 + 1]
				a[q + j * 4 + 2] = s[j]
				a[q + j * 4 + 3] = d[o + j * 4 + 3]
		var im := Image.create_from_data(COL, LIN, false, Image.FORMAT_RGBAF, a.to_byte_array())
		im.convert(Image.FORMAT_RGBAH)
		imgs.append(im)
	tex = Texture2DArray.new()
	tex.create_from_images(imgs)


static func linha(p: float) -> float:
	if p <= 0.0:
		return maxf(p + 1.0, 0.0) * PRE
	if p <= 1.0:
		return PRE + p * (OV - 1)
	if p <= 2.0:
		return PRE + OV - 1 + (p - 1.0) * CO
	return PRE + OV - 1 + CO + minf(p - 2.0, 1.0) * BO


## Ponto (x, y, u, v) da camada fracionária `cam`, fase `p`, coluna fracionária `col`.
static func ponto(cam: float, p: float, col: float) -> Vector4:
	var l := linha(p)
	var l0 := mini(int(l), LIN - 2)
	var fl := l - l0
	var c0 := clampi(int(col), 0, COL - 2)
	var fc := clampf(col - c0, 0.0, 1.0)
	var k0 := clampi(int(cam), 0, CAM - 2)
	var fk := clampf(cam - k0, 0.0, 1.0)
	var r := Vector4.ZERO
	for i in 2:
		var wk := fk if i == 1 else 1.0 - fk
		if wk < 0.001:
			continue
		var o := (((k0 + i) * LIN + l0) * COL + c0) * 4
		var o2 := o + COL * 4
		var a := Vector4(d[o], d[o + 1], d[o + 2], d[o + 3])
		var b := Vector4(d[o + 4], d[o + 5], d[o + 6], d[o + 7])
		var e := Vector4(d[o2], d[o2 + 1], d[o2 + 2], d[o2 + 3])
		var f := Vector4(d[o2 + 4], d[o2 + 5], d[o2 + 6], d[o2 + 7])
		r += (a.lerp(b, fc)).lerp(e.lerp(f, fc), fl) * wk
	return r


## Alturas em que o perfil passa pela posição `x`, em ordem crescente (três ou mais = lábio por cima).
static func cortes(cam: float, p: float, x: float, passo := 3) -> PackedFloat32Array:
	var l := linha(p)
	var l0 := mini(int(l), LIN - 2)
	var fl := l - l0
	var k0 := clampi(int(cam), 0, CAM - 2)
	var fk := clampf(cam - k0, 0.0, 1.0)
	var a := (k0 * LIN + l0) * COL * 4
	var b := a + COL * 4
	var c := a + LIN * COL * 4
	var e := c + COL * 4
	var wa := (1.0 - fk) * (1.0 - fl)
	var wb := (1.0 - fk) * fl
	var wc := fk * (1.0 - fl)
	var we := fk * fl
	var r := PackedFloat32Array()
	var x0 := 0.0
	var i0 := 0
	var i := 0
	while true:
		var o := i * 4
		var x1 := d[a + o] * wa + d[b + o] * wb + d[c + o] * wc + d[e + o] * we - x
		if i > 0 and x0 * x1 <= 0.0 and absf(x1 - x0) > 1e-5:
			var q := i0 * 4 + 1
			var y0 := d[a + q] * wa + d[b + q] * wb + d[c + q] * wc + d[e + q] * we
			q = o + 1
			var y1 := d[a + q] * wa + d[b + q] * wb + d[c + q] * wc + d[e + q] * we
			var y := lerpf(y0, y1, x0 / (x0 - x1))
			if r.is_empty() or absf(r[-1] - y) > 0.004:
				r.append(y)
		if i == COL - 1:
			break
		x0 = x1
		i0 = i
		i = mini(i + passo, COL - 1)
	r.sort()
	return r


static func por_camada(t: PackedFloat32Array, cam: float) -> float:
	var k := clampi(int(cam), 0, CAM - 2)
	return lerpf(t[k], t[k + 1], clampf(cam - k, 0.0, 1.0))
