class_name Tecido
extends RefCounted
## Dobras de roupa pintadas por ponto: um relevo de vincos iluminado de lado, em preto e branco transparentes, que vai por cima
## de qualquer cor de pano. As folhas são feitas uma vez e servem a todas as roupas.

const W := 190
const H := 250
static var _folhas := {}
static var _tranca := Mutex.new()


## tipo: "mole" camiseta e vestido, "firme" paletó e couro, "manga" braço. lado: de onde vem a luz.
static func dobras(tipo: String, lado: float) -> Image:
	var k := "%s%d" % [tipo, int(lado)]
	_tranca.lock()
	if not _folhas.has(k):
		if lado > 0.0:
			_tranca.unlock()
			var e := dobras(tipo, -1.0).duplicate() as Image
			e.flip_x()
			_tranca.lock()
			_folhas[k] = e
		else:
			_folhas[k] = _faz(tipo)
	var im: Image = _folhas[k]
	_tranca.unlock()
	return im


## Dobra de pano: crista estreita de um lado e descida longa do outro.
static func _crista(d: float, l: float) -> float:
	var t := d / l
	return exp(-t * t * (1.7 if t > 0.0 else 0.55))


static func _faz(tipo: String) -> Image:
	var n := FastNoiseLite.new()
	n.seed = 5 if tipo == "mole" else 9 if tipo == "firme" else 13
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0
	var rn := RandomNumberGenerator.new()
	rn.seed = 31
	var z := PackedFloat32Array(); z.resize(W * H)
	var firme := tipo == "firme"
	# Pregas: onde o pano está preso, para onde ele puxa, quanto dura, largura e altura.
	var pregas := []
	if tipo != "manga":
		for l in [-1.0, 1.0]:
			for f in 5: pregas.append([Vector2(l * (0.86 - 0.02 * f), 0.24 + 0.03 * f), Vector2(-l * cos(deg_to_rad(20.0 + 14.0 * f)), sin(deg_to_rad(20.0 + 14.0 * f)) * 0.72), rn.randf_range(0.42, 0.75), 0.02 + 0.004 * f, 0.055])
			for f in 4: pregas.append([Vector2(l * 0.98, 0.54 + 0.07 * f), Vector2(-l * 0.96, 0.05 + 0.07 * f), rn.randf_range(0.4, 0.75), 0.02, 0.042])
			for f in 3: pregas.append([Vector2(l * (0.42 + 0.14 * f), 0.03 + 0.03 * f), Vector2(l * 0.14, 0.99), rn.randf_range(0.3, 0.5), 0.03, 0.022 if firme else 0.034])
	for j in H:
		var v := float(j) / (H - 1)
		for i in W:
			var u := float(i) / (W - 1) * 2.0 - 1.0
			var h := 0.0
			var wx := n.get_noise_2d(u * 1.3, v * 1.6) * 0.16
			var wy := n.get_noise_2d(u * 1.3 + 9.0, v * 1.6) * 0.1
			if tipo == "manga":
				# Vincos atravessados, mais fundos no cotovelo, cada um com a sua curva.
				var a := (v + wy * 1.3 + (u * u - 0.3) * 0.05 + u * 0.12) * 9.0
				var k := floorf(a)
				var t := a - k
				var forca := 0.35 + 0.65 * absf(sin(k * 12.9898))
				h = (_crista(t - 0.4, 0.2) * forca) * (0.3 + 1.1 * exp(-pow((v - 0.52) / 0.17, 2.0))) * 0.06
				h += n.get_noise_2d(u * 0.5, v * 2.0) * 0.05
			else:
				for q in pregas:
					var d := Vector2(u + wx, v + wy) - (q[0] as Vector2)
					var eixo: Vector2 = q[1]
					var ao := d.dot(eixo)
					if ao <= 0.0 or ao > q[2]: continue
					var de := d.x * -eixo.y + d.y * eixo.x
					var lg: float = q[3] + ao * 0.075
					if absf(de) > lg * 3.0: continue
					var t: float = ao / q[2]
					h += float(q[4]) * _crista(de, lg) * smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.45, 1.0, t))
				h += n.get_noise_2d(u * 0.55 + 3.0, v * 0.6) * 0.1
				if tipo == "mole": h += (0.5 + 0.5 * sin((u + wx * 1.8) * 15.0)) * 0.035 * smoothstep(0.62, 1.0, v)
				if firme: h *= 0.68
			z[j * W + i] = h
	for k in 3: z = Relevo._alisa(z, W, H)
	var volta := Relevo._borra(z, W, H, 2, 2)
	var b := PackedByteArray(); b.resize(W * H * 4)
	for j in H:
		for i in W:
			var q := j * W + i
			var gx := z[q + 1 if i < W - 1 else q] - z[q - 1 if i > 0 else q]
			var gy := z[q + W if j < H - 1 else q] - z[q - W if j > 0 else q]
			var s := clampf((gx * 0.75 + gy * 0.8) * 30.0, -1.2, 1.0)      # luz do alto, à esquerda
			s -= clampf((volta[q] - z[q]) * 9.0, 0.0, 0.5)                     # o fundo da dobra recebe menos luz
			s += rn.randf_range(-0.012, 0.012)                                 # o grão do fio
			var a := clampf(s * 0.36 if s > 0.0 else -s * 0.6, 0.0, 0.8)
			b[q * 4] = 255 if s > 0.0 else 10
			b[q * 4 + 1] = 252 if s > 0.0 else 8
			b[q * 4 + 2] = 244 if s > 0.0 else 18
			b[q * 4 + 3] = int(a * 255.0)
	var im := Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, b)
	im.fix_alpha_edges()
	im.resize(W * 2, H * 2, Image.INTERPOLATE_CUBIC)
	return im
