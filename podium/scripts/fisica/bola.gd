class_name Bola
extends RefCounted
## Voo, quique e rolagem das bolas, com as medidas de cada uma. Serve à partida, à previsão e à mira: é a mesma conta.
##   acel()  gravidade + arrasto (com a queda brusca do arrasto na bola rápida) + efeito Magnus, no ar de `Ar`
##   passo() anda um passo; giro em rad/s no mundo
##   quica() choque com atrito: a bola escorrega ou agarra, troca giro por velocidade e sai mais baixa ou mais alta
##   mira()  a velocidade de saída que chega no alvo em T segundos, com vento, efeito e arrasto já contados
##
## Fontes: golfe, ajuste às médias TrackMan do PGA Tour e quique de Penner; tênis, Stepanek (Cl) e Cross (quique);
## beisebol, Nathan (Cl); futebol, Goff e Carré; vôlei e futebol, túnel de vento (queda do arrasto entre 1,1 e 3,3 x 10^5).

const G := 9.81
## m kg; r m; cd0 arrasto devagar, cd1 depressa, vc velocidade da troca, vw largura da troca; cds arrasto do giro;
## l0, l1: Cl = S / (l0 + l1 S), S = r w / v; i = I / (m r²); e0, e1: quique e = e0 - e1 (vn - 4); ex = agarre elástico
const K := {
	"golfe":     {"m": 0.04593, "r": 0.02135, "cd0": 0.21, "cd1": 0.21, "vc": 20.0, "vw": 5.0, "cds": 0.30, "l0": 0.0, "l1": 0.0, "i": 0.40, "e0": 0.45, "e1": 0.02, "ex": 0.0},
	"tenis":     {"m": 0.0577, "r": 0.0335, "cd0": 0.55, "cd1": 0.53, "vc": 30.0, "vw": 8.0, "cds": 0.10, "l0": 0.98, "l1": 2.20, "i": 0.55, "e0": 0.80, "e1": 0.009, "ex": 0.10},
	"mesa":      {"m": 0.0027, "r": 0.020, "cd0": 0.46, "cd1": 0.44, "vc": 20.0, "vw": 8.0, "cds": 0.04, "l0": 1.60, "l1": 1.60, "i": 0.667, "e0": 0.90, "e1": 0.012, "ex": 0.0},
	"squash":    {"m": 0.024, "r": 0.020, "cd0": 0.50, "cd1": 0.46, "vc": 30.0, "vw": 8.0, "cds": 0.05, "l0": 1.2, "l1": 2.2, "i": 0.55, "e0": 0.47, "e1": 0.004, "ex": 0.05},
	"futebol":   {"m": 0.430, "r": 0.110, "cd0": 0.46, "cd1": 0.17, "vc": 12.5, "vw": 2.6, "cds": 0.25, "l0": 0.70, "l1": 1.90, "i": 0.667, "e0": 0.80, "e1": 0.012, "ex": 0.05},
	"futsal":    {"m": 0.420, "r": 0.100, "cd0": 0.46, "cd1": 0.18, "vc": 13.5, "vw": 2.6, "cds": 0.25, "l0": 0.70, "l1": 1.90, "i": 0.667, "e0": 0.56, "e1": 0.012, "ex": 0.05},
	"volei":     {"m": 0.270, "r": 0.105, "cd0": 0.46, "cd1": 0.16, "vc": 13.0, "vw": 2.4, "cds": 0.25, "l0": 0.90, "l1": 2.10, "i": 0.667, "e0": 0.78, "e1": 0.012, "ex": 0.05},
	"praia":     {"m": 0.270, "r": 0.107, "cd0": 0.46, "cd1": 0.18, "vc": 12.0, "vw": 2.4, "cds": 0.25, "l0": 0.90, "l1": 2.10, "i": 0.667, "e0": 0.72, "e1": 0.012, "ex": 0.05},
	"basquete":  {"m": 0.624, "r": 0.1213, "cd0": 0.50, "cd1": 0.44, "vc": 15.0, "vw": 4.0, "cds": 0.15, "l0": 1.0, "l1": 2.0, "i": 0.667, "e0": 0.84, "e1": 0.012, "ex": 0.08},
	"handebol":  {"m": 0.450, "r": 0.0935, "cd0": 0.47, "cd1": 0.22, "vc": 16.0, "vw": 3.5, "cds": 0.2, "l0": 0.9, "l1": 2.0, "i": 0.667, "e0": 0.72, "e1": 0.012, "ex": 0.05},
	"polo":      {"m": 0.425, "r": 0.110, "cd0": 0.47, "cd1": 0.22, "vc": 13.0, "vw": 3.0, "cds": 0.2, "l0": 0.9, "l1": 2.0, "i": 0.667, "e0": 0.70, "e1": 0.012, "ex": 0.05},
	"hoquei":    {"m": 0.160, "r": 0.0366, "cd0": 0.50, "cd1": 0.40, "vc": 28.0, "vw": 6.0, "cds": 0.1, "l0": 1.0, "l1": 2.2, "i": 0.40, "e0": 0.42, "e1": 0.004, "ex": 0.0},
	"lacrosse":  {"m": 0.145, "r": 0.0325, "cd0": 0.48, "cd1": 0.40, "vc": 30.0, "vw": 6.0, "cds": 0.1, "l0": 1.0, "l1": 2.2, "i": 0.40, "e0": 0.64, "e1": 0.006, "ex": 0.1},
	"beisebol":  {"m": 0.1455, "r": 0.0366, "cd0": 0.48, "cd1": 0.32, "vc": 29.0, "vw": 5.0, "cds": 0.18, "l0": 0.40, "l1": 2.32, "i": 0.40, "e0": 0.50, "e1": 0.005, "ex": 0.05},
	"softbol":   {"m": 0.188, "r": 0.0485, "cd0": 0.46, "cd1": 0.32, "vc": 24.0, "vw": 5.0, "cds": 0.18, "l0": 0.45, "l1": 2.32, "i": 0.40, "e0": 0.46, "e1": 0.005, "ex": 0.05},
	"criquete":  {"m": 0.160, "r": 0.0360, "cd0": 0.50, "cd1": 0.42, "vc": 32.0, "vw": 6.0, "cds": 0.12, "l0": 0.60, "l1": 2.4, "i": 0.40, "e0": 0.56, "e1": 0.008, "ex": 0.05},
}


## ½ A / m: vezes a densidade e o coeficiente dá a aceleração por (m/s)².
static func fator(b: Dictionary) -> float:
	var r := float(b["r"])
	return 0.5 * PI * r * r / float(b["m"])


static func cd(b: Dictionary, v: float, S: float) -> float:
	var u := clampf((v - float(b["vc"])) / float(b["vw"]) * 0.5 + 0.5, 0.0, 1.0)
	return lerpf(float(b["cd0"]), float(b["cd1"]), u * u * (3.0 - 2.0 * u)) + float(b["cds"]) * minf(S, 1.0)


static func cl(b: Dictionary, S: float) -> float:
	if S < 0.0005:
		return 0.0
	var l0 := float(b["l0"])
	if l0 <= 0.0:
		return minf(0.45 * pow(S, 0.4), 0.42)      # golfe: as covinhas dão sustentação já com pouco giro
	return S / (l0 + float(b["l1"]) * S)


## Aceleração (m/s²). `giro` em rad/s; `vento` no mundo.
static func acel(tipo: String, v: Vector3, giro := Vector3.ZERO, vento := Vector3.ZERO, rho := -1.0) -> Vector3:
	var b: Dictionary = K[tipo]
	return air_acceleration(b, v - vento, giro, fator(b) * (Ar.rho if rho < 0.0 else rho))


## Mesmo cálculo nos dois caminhos, com e sem tabela de voo.
static func air_acceleration(b: Dictionary, u: Vector3, giro: Vector3, kd: float) -> Vector3:
	var s := u.length()
	if s < 0.05:
		return Vector3(0, -G, 0)
	var w := giro.length()
	var S := w * float(b["r"]) / s
	var q := kd * s
	var a := u * (-q * cd(b, s, S))
	if w > 0.5:
		a += giro.cross(u) * (q * cl(b, S) / w)
	a.y -= G
	return a


## A dissipação depende da distância percorrida em relação ao ar.
static func spin_drag(tipo: String, rho: float) -> float:
	return (2.0e-5 if tipo == "golfe" else 1.2e-4) * rho / (Ar.RHO0 * float(K[tipo]["r"]))


## Um passo de h segundos por ponto médio. Devolve [posição, velocidade, giro].
static func passo(tipo: String, p: Vector3, v: Vector3, giro: Vector3, vento: Vector3, h: float, rho := -1.0) -> Array:
	var b: Dictionary = K[tipo]
	var density := Ar.rho if rho < 0.0 else rho
	var kd := fator(b) * density
	var relative := v - vento
	var a := air_acceleration(b, relative, giro, kd)
	var mid := relative + a * (h * 0.5)
	var decay := 1.0 if giro.is_zero_approx() else exp(-spin_drag(tipo, density) * mid.length() * h * 0.5)
	var m := air_acceleration(b, mid, giro * decay, kd)
	return [p + v * h + m * (h * h * 0.5), v + m * h, giro * (decay * decay)]


## Quique numa superfície de normal n. `piso` vem de Piso.de(). Devolve [velocidade, giro].
static func quica(tipo: String, v: Vector3, giro: Vector3, n: Vector3, piso: Dictionary) -> Array:
	var b: Dictionary = K[tipo]
	if v.dot(n) >= 0.0:
		return [v, giro]
	var nn := n
	var cede := float(piso["cede"])
	if cede > 0.0:
		# chão macio: a bola abre uma marca e sai de uma "parede" inclinada (Penner, ângulo cresce com a força e a entrada)
		var hv := v - n * v.dot(n)
		var hl := hv.length()
		if hl > 0.05:
			var fi := atan2(hl, maxf(-v.dot(n), 0.01))
			var tc := deg_to_rad(15.4) * cede * minf(v.length() / 18.6, 1.5) * (fi / deg_to_rad(44.3))
			nn = n.rotated(n.cross(-hv / hl).normalized(), minf(tc, deg_to_rad(26.0)))
	var vn := -v.dot(nn)
	if vn <= 0.0:
		return [v, giro]
	var e := clampf(float(b["e0"]) - float(b["e1"]) * (vn - 4.0), 0.12, 0.95) * float(piso["e"])
	if tipo == "golfe":
		e = (0.51 - 0.0375 * vn + 0.000903 * vn * vn if vn < 20.0 else 0.12) * float(piso["e"])
	var r := float(b["r"])
	var i := float(b["i"])
	var vt := v + nn * vn
	var desliza := vt - giro.cross(nn) * r          # velocidade do ponto que toca o chão
	var s := desliza.length()
	var out := nn * (vn * e)
	if s < 0.001:
		return [vt + out, giro]
	# impulso (por massa) para parar o ponto de contato, limitado pelo atrito
	var j := minf((1.0 + float(b["ex"])) * s * i / (1.0 + i), float(piso["mu"]) * (1.0 + e) * vn)
	var d := desliza / s
	return [vt - d * j + out, giro + nn.cross(d) * (j / (i * r))]


## Freia a bola que rola. Devolve a nova velocidade no plano.
static func rola(v: Vector3, piso: Dictionary, h: float) -> Vector3:
	if h <= 0.0:
		return v
	var s := v.length()
	if s < 0.001:
		return Vector3.ZERO
	# Integra dv/dt = -a - b v até parar, sem inversão em passos longos.
	var a := float(piso["rola"])
	var b := float(piso["visc"])
	var speed := (s + a / b) * exp(-b * h) - a / b if b > 1e-7 else s - a * h
	return v * (maxf(0.0, speed) / s)


## Velocidade de saída para ir de `de` até `ate` em T segundos.
static func mira(tipo: String, de: Vector3, ate: Vector3, T: float, giro := Vector3.ZERO, vento := Vector3.ZERO, voltas := 5) -> Vector3:
	var v := (ate - de) / T + Vector3.UP * (0.5 * G * T)
	var n := clampi(ceili(T * 60.0), 6, 240)
	var h := T / n
	for k in voltas:
		var p := de
		var u := v
		var w := giro
		for i in n:
			var q := passo(tipo, p, u, w, vento, h)
			p = q[0]
			u = q[1]
			w = q[2]
		var falta := ate - p
		v += falta / T
		if falta.length_squared() < 0.00001:
			break
	return v


## Voo completo até a altura y (descendo). Devolve {p, v, w, t, topo}.
static func voo(tipo: String, p: Vector3, v: Vector3, giro := Vector3.ZERO, vento := Vector3.ZERO, y := 0.0, h := 1.0 / 60.0, rho := -1.0) -> Dictionary:
	var q := [p, v, giro]
	var t := 0.0
	var topo := p.y
	while t < 14.0:
		var antes: Vector3 = q[0]
		var prev := q
		q = passo(tipo, q[0], q[1], q[2], vento, h, rho)
		t += h
		var o: Vector3 = q[0]
		topo = maxf(topo, o.y)
		if o.y <= y and (q[1] as Vector3).y < 0.0:
			var k := clampf((antes.y - y) / maxf(antes.y - o.y, 0.00001), 0.0, 1.0)
			return {"p": antes.lerp(o, k), "v": (prev[1] as Vector3).lerp(q[1], k), "w": (prev[2] as Vector3).lerp(q[2], k), "t": t - h * (1.0 - k), "topo": topo}
	return {"p": q[0], "v": q[1], "w": q[2], "t": t, "topo": topo}
