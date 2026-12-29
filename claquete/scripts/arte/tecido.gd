class_name Tecido
extends RefCounted
## Dobras de roupa pintadas por ponto: um relevo de vincos iluminado de lado, em preto e branco transparentes, que vai por cima
## de qualquer cor de pano. As folhas são feitas uma vez e servem a todas as roupas.

const W := 150
const H := 200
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


static func _crista(d: float, l: float) -> float:
	return exp(-pow(d / l, 2.0))


static func _faz(tipo: String) -> Image:
	var n := FastNoiseLite.new()
	n.seed = 5 if tipo == "mole" else 9 if tipo == "firme" else 13
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0
	var z := PackedFloat32Array(); z.resize(W * H)
	var firme := tipo == "firme"
	for j in H:
		var v := float(j) / (H - 1)
		for i in W:
			var u := float(i) / (W - 1) * 2.0 - 1.0
			var h := 0.0
			var wx := n.get_noise_2d(u * 1.3, v * 1.6) * 0.22
			var wy := n.get_noise_2d(u * 1.3 + 9.0, v * 1.6) * 0.12
			if tipo == "manga":
				# Vincos atravessados, mais fundos no cotovelo.
				var a := (v + wy + u * 0.13) * 21.0
				h = (0.5 + 0.5 * sin(a + n.get_noise_2d(u * 2.0, v * 5.0) * 4.0)) * (0.25 + _crista(v - 0.52, 0.16)) * 0.07
				h += n.get_noise_2d(u * 0.5, v * 2.0) * 0.04
			else:
				for l in [-1.0, 1.0]:
					# Da axila para o meio do peito e da cintura para o quadril: onde o pano puxa.
					for f in 4:
						var ax: float = l * (0.84 - 0.02 * f)
						var ay := 0.25 + 0.035 * f
						var an := deg_to_rad(28.0 + 17.0 * f)
						var dx: float = (u + wx * 0.6 - ax) * -l
						var dy := v + wy * 0.6 - ay
						var ao := dx * cos(an) + dy * sin(an) * 1.6
						var de := -dx * sin(an) + dy * cos(an) * 1.6
						if ao > 0.0: h += 0.05 * _crista(de, 0.034 + ao * 0.085) * smoothstep(0.0, 0.3, ao) * (1.0 - smoothstep(0.3, 0.75 - 0.08 * f, ao))
					for f in 3:
						var cy := 0.6 + 0.075 * f
						var dx: float = (l * 0.95 - (u + wx)) * l
						var de := v + wy - cy + dx * (0.1 + 0.09 * f)
						h += 0.04 * smoothstep(0.0, 0.2, dx) * _crista(de, 0.022 + dx * 0.024) * (1.0 - smoothstep(0.25, 0.85, dx))
				h += n.get_noise_2d(u * 0.55 + 3.0, v * 0.6) * 0.09
				if tipo == "mole": h += (0.5 + 0.5 * sin((u + wx * 1.4) * 15.0)) * 0.03 * smoothstep(0.62, 1.0, v)
				if firme: h *= 0.72
			z[j * W + i] = h
	for k in 5: z = Relevo._alisa(z, W, H)
	var b := PackedByteArray(); b.resize(W * H * 4)
	for j in H:
		for i in W:
			var q := j * W + i
			var gx := z[q + 1 if i < W - 1 else q] - z[q - 1 if i > 0 else q]
			var gy := z[q + W if j < H - 1 else q] - z[q - W if j > 0 else q]
			var s := clampf((gx * 0.75 + gy * 0.8) * 26.0, -1.0, 1.0)      # luz do alto, à esquerda
			var a := (s * 0.34 if s > 0.0 else -s * 0.62)
			b[q * 4] = 255 if s > 0.0 else 8
			b[q * 4 + 1] = 252 if s > 0.0 else 8
			b[q * 4 + 2] = 244 if s > 0.0 else 18
			b[q * 4 + 3] = int(a * 255.0)
	var im := Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, b)
	im.resize(W * 2, H * 2, Image.INTERPOLATE_CUBIC)
	return im
