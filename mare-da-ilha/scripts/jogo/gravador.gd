class_name Gravador
extends RefCounted
## Grava a sessão em quadros leves (pose por pontos + mar) para replay, câmera lenta e melhores momentos.

const HZ := 40.0

class Quadro extends RefCounted:
	var t := 0.0
	var ondas: Array = []
	var gente: Array = []        # um dicionário por atleta

var quadros: Array[Quadro] = []
var limite := 60.0               # segundos guardados
var _acum := 0.0
var marcos: Array = []           # {t, nome, valor}


func gravar(dt: float, mar: Mar, atletas: Array) -> void:
	_acum += dt
	if _acum < 1.0 / HZ:
		return
	_acum = 0.0
	var q := Quadro.new()
	q.t = mar.t
	q.ondas = mar.ondas.duplicate()
	for a: Atleta in atletas:
		q.gente.append(fotografa(a))
	quadros.append(q)
	while quadros.size() > 2 and quadros[0].t < mar.t - limite:
		quadros.pop_front()


static func fotografa(a: Atleta) -> Dictionary:
	var s := a.s
	var p := Pose.new()
	var d := {"e": s.estado, "te": s.t_estado, "pos": s.pos, "vel": s.vel, "fr": s.frente, "n": s.normal, "col": s.col, "onda": s.onda, "rol": s.rolagem,
		"tubo": s.no_tubo, "vr": s.vel_rel, "ap": s.altura_parede, "des": s.deslize, "leque": s.leque(), "rem": s.remando_forca, "br": s.bracada, "acel": s.acel,
		"ct": a.corpo.global_transform, "pt": a.prancha.global_transform, "solto": a.corpo.solto, "molha": a.molhado, "terra": s.estado == Surfista.TERRA}
	if a.corpo.solto:
		d["pts"] = a.corpo.pts.duplicate()
	else:
		p.rumo(a.corpo.pose, 1.0, 1.0, 1.0)
		d["pose"] = p
	return d


static func aplica(a: Atleta, f0: Dictionary, f1: Dictionary, k: float, dt: float, mar: Mar) -> void:
	var s := a.s
	s.estado = f0["e"]; s.t_estado = f0["te"]
	s.pos = (f0["pos"] as Vector3).lerp(f1["pos"], k)
	s.vel = (f0["vel"] as Vector3).lerp(f1["vel"], k)
	s.frente = (f0["fr"] as Vector3).slerp((f1["fr"] as Vector3).normalized(), k) if (f0["fr"] as Vector3).dot(f1["fr"]) > -0.9 else f1["fr"]
	s.normal = (f0["n"] as Vector3).lerp(f1["n"], k).normalized()
	s.col = lerpf(f0["col"], f1["col"], k) if f0["onda"] == f1["onda"] else f1["col"]
	s.onda = f1["onda"]
	s.est = mar.estado(s.onda, s.pos.x) if s.onda != null else null
	for q: Array in [["rol", "rolagem"], ["tubo", "no_tubo"], ["vr", "vel_rel"], ["ap", "altura_parede"], ["des", "deslize"], ["rem", "remando_forca"], ["br", "bracada"], ["leque", "_ult_borda"]]:
		s.set(q[1], lerpf(f0[q[0]], f1[q[0]], k))
	a.molhado = f0["molha"]
	var ct := (f0["ct"] as Transform3D).interpolate_with(f1["ct"], k)
	a.prancha.global_transform = (f0["pt"] as Transform3D).interpolate_with(f1["pt"], k)
	if f0["terra"]:
		a.passo(dt)
		return
	if f0["solto"] and f1["solto"]:
		a.corpo.solto = true
		var p0: Array = f0["pts"]
		var p1: Array = f1["pts"]
		a.corpo.pts.resize(p0.size())
		for i in p0.size():
			a.corpo.pts[i] = (p0[i] as Vector3).lerp(p1[i], k)
	else:
		a.corpo.solto = false
		if f0.has("pose"):
			var p := Pose.new()
			p.rumo(f0["pose"], 1.0, 1.0, 1.0)
			if f1.has("pose"):
				p.rumo(f1["pose"], k, k, k)
			a.corpo.pose = p
		a.corpo.global_transform = ct
	a.corpo.aplicar(dt)
	a.corpo.molhado(a.molhado, a.suor)
	a.leque.passo(dt, s, a.prancha.global_transform, s._ult_borda if s.estado == Surfista.SURFANDO else 0.0)
	a._corda(dt)


func indice(t: float) -> int:
	var lo := 0
	var hi := quadros.size() - 1
	while lo < hi:
		var m := (lo + hi + 1) >> 1
		if quadros[m].t <= t:
			lo = m
		else:
			hi = m - 1
	return lo


## Recorte de um trecho para guardar (melhores momentos).
func recorte(t0: float, t1: float) -> Gravador:
	var g := Gravador.new()
	for q in quadros:
		if q.t >= t0 and q.t <= t1:
			g.quadros.append(q)
	for m: Dictionary in marcos:
		if float(m["t"]) >= t0 and float(m["t"]) <= t1:
			g.marcos.append(m)
	return g


func ir(t: float, dt: float, mar: Mar, atletas: Array) -> void:
	if quadros.size() < 2:
		return
	var i := mini(indice(t), quadros.size() - 2)
	var a := quadros[i]
	var b := quadros[i + 1]
	var k := clampf((t - a.t) / maxf(b.t - a.t, 1e-4), 0.0, 1.0)
	mar.ir_para(t, b.ondas)
	for j in mini(atletas.size(), a.gente.size()):
		aplica(atletas[j], a.gente[j], b.gente[mini(j, b.gente.size() - 1)], k, dt, mar)
