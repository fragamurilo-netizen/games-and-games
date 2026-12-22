class_name GentePraia
extends Node3D
## A praia viva: cada pessoa tem um roteiro. Anda na beira da água, corre, joga frescobol, conversa,
## toma sol, entra no mar, vende coisa, trabalha no quiosque, vigia da torre, e olha quando sai
## uma onda boa. Corpos e animações são os mesmos dos surfistas; longe da câmera custam menos.

const Bn = preload("res://scripts/actors/body/bones.gd")
const MOLHA := 0.55                      # fundura em que o banhista para (m)

class Pessoa extends RefCounted:
	var no: Node3D
	var an: HumanAnimator
	var papel := ""
	var p := Vector2.ZERO
	var y := 0.0
	var alto := 0.0                      # soma no chão (torre, deck)
	var rumo := 0.0
	var v := 0.0
	var roteiro: Array = []              # passos: {ir, vel} ou {pose, dura, rumo, ...}
	var i := -1
	var t := 0.0
	var passada := 0.0
	var esq := false
	var pose := "em_pe"
	var olha := 0.0
	var reage := 0.0
	var firme := false                   # não larga o que faz para aplaudir
	var par: Pessoa = null
	var coisas := {}                     # nome -> nó na mão
	var visto := true

var cen: Cenario
var mar: Mar
var mundo: Mundo
var gente: Array[Pessoa] = []
var bola: MeshInstance3D
var dupla: Array[Pessoa] = []
var _b_t := 0.0
var _b_de := 0
var _b_a := Vector3.ZERO
var _b_b := Vector3.ZERO
var _b_dur := 0.9
var rng := RandomNumberGenerator.new()
var _t := 0.0
var _n := 0
var meio := 0.0                          # x de onde a gente se junta


func montar(c: Cenario, m: Mundo, quantos: int, festa: bool) -> void:
	cen = c
	mundo = m
	mar = m.mar
	rng.seed = 4242
	var l := float(mar.lado)
	meio = l * (4.0 if not festa else 14.0)
	var la := mar.linha_alta
	var lista := ["vigia", "casal", "sol", "frescobol", "corre", "sol", "roda", "quiosque", "vende", "banho", "crianca", "sol", "foto", "surfista", "casal", "roda", "banho", "sol", "corre"]
	if festa:
		lista = ["vigia", "foto", "torce", "torce", "torce", "roda", "vende", "casal", "torce", "torce", "quiosque", "corre", "torce", "torce", "torce", "banho", "torce", "sol", "torce"]
	var sois := cen.sois.duplicate()
	sois.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return absf(a.origin.x - meio) < absf(b.origin.x - meio))
	for q: String in lista:
		if gente.size() >= quantos:
			break
		match q:
			"vigia":
				if cen.lugares.has("salva_vidas"):
					var o: Vector3 = cen.lugares["salva_vidas"]
					var g := _nova(q, Vector2(o.x + 0.75, o.z + 1.30), PI)
					g.alto = o.y + 2.31
					g.firme = true
					_na_mao(g, "binoculo", _binoculo())
					g.roteiro = [{"pose": "em_pe_vigia", "dura": 9.0, "rumo": PI + 0.4}, {"pose": "binoculo", "dura": 7.0, "rumo": PI - 0.3, "mao": "binoculo"}, {"pose": "bracos_cruzados", "dura": 8.0, "rumo": PI}, {"pose": "binoculo", "dura": 6.0, "rumo": PI + 0.6, "mao": "binoculo"}]
			"casal":
				var s := la - rng.randf_range(1.6, 3.2)
				var x := meio + rng.randf_range(-40.0, 20.0)
				var a := _nova(q, _na_praia(x, s), 0.0); var b := _nova(q, _na_praia(x + 0.1, s + 0.62), 0.0)
				a.par = b
				for g: Pessoa in [a, b]:
					var ds := s if g == a else s + 0.62
					g.roteiro = [{"ir": _na_praia(x + 45.0, ds), "vel": 1.05, "fala": g == a}, {"pose": "conversar", "dura": 7.0, "rumo": PI + (0.5 if g == a else -0.5)}, {"ir": _na_praia(x - 35.0, ds), "vel": 1.05, "fala": g == b}, {"pose": "em_pe", "dura": 5.0, "rumo": PI}]
			"corre":
				var s := la - 1.0 + rng.randf_range(-0.6, 0.6)
				var g := _nova(q, _na_praia(meio - 60.0, s), 0.0)
				g.roteiro = [{"ir": _na_praia(meio + 85.0, s), "vel": 3.1}, {"pose": "exercicio", "dura": 6.0, "rumo": PI}, {"ir": _na_praia(meio - 85.0, s), "vel": 3.2}, {"pose": "em_pe", "dura": 4.0, "rumo": PI}]
				g.firme = true
			"frescobol":
				var x := meio + 9.0 * l
				for k in 2:
					var g := _nova(q, _na_praia(x + (3.1 if k == 1 else -3.1), la - 0.7), (-PI * 0.5 if k == 1 else PI * 0.5))
					_na_mao(g, "raquete", _raquete())
					g.roteiro = [{"pose": "rebate", "dura": 60.0, "rumo": g.rumo, "mao": "raquete"}]
					g.firme = true
					dupla.append(g)
			"roda":
				var c0 := _na_praia(meio + rng.randf_range(-26.0, 26.0), la + rng.randf_range(4.0, 9.0))
				var qt := 3
				for k in qt:
					var a := TAU * k / qt + 0.4
					var g := _nova(q, c0 + Vector2(cos(a), sin(a)) * 0.85, 0.0)
					var ru := atan2(-cos(a), -sin(a))
					g.rumo = ru
					g.roteiro = [{"pose": ["conversar", "em_pe_falando", "beber"][k], "dura": rng.randf_range(6.0, 11.0), "rumo": ru, "mao": "copo" if k == 2 else ""}, {"pose": ["em_pe", "conversar", "bracos_cruzados"][k], "dura": rng.randf_range(5.0, 9.0), "rumo": ru}, {"pose": ["em_pe_falando", "celular", "conversar"][k], "dura": rng.randf_range(5.0, 9.0), "rumo": ru, "mao": "celular" if k == 1 else ""}]
					if k == 2:
						_na_mao(g, "copo", _copo())
					if k == 1:
						_na_mao(g, "celular", _celular())
			"sol":
				if sois.is_empty():
					continue
				var tf: Transform3D = sois.pop_front()
				var o := tf * Vector3(0.6, 0, 0.4)
				var ru := tf.basis.get_euler().y
				var g := _nova(q, Vector2(o.x, o.z), ru)
				var beira := _beira(o.x + rng.randf_range(-5.0, 5.0))
				var deita := {"pose": "deitado", "dura": rng.randf_range(30.0, 55.0), "rumo": ru, "lie": 0.045}
				var senta := {"pose": "sentar_celular" if rng.randf() < 0.5 else "sentado", "dura": rng.randf_range(18.0, 30.0), "rumo": ru, "seat": 0.12}
				g.roteiro = [deita if rng.randf() < 0.5 else senta, {"ir": beira, "vel": 1.15}, {"entra": true}, {"pose": "banho_mar", "dura": 12.0, "rumo": PI}, {"ir": beira, "vel": 1.0}, {"ir": Vector2(o.x, o.z), "vel": 1.1}, senta, deita]
			"banho":
				var x := meio + rng.randf_range(-30.0, 30.0)
				var b := _beira(x)
				var g := _nova(q, b, PI)
				g.roteiro = [{"entra": true}, {"pose": "banho_mar", "dura": 16.0, "rumo": PI}, {"ir": b, "vel": 0.9}, {"pose": "em_pe", "dura": 6.0, "rumo": PI}, {"ir": _na_praia(x + 8.0, la + 1.0), "vel": 1.0}, {"pose": "sentado", "dura": 14.0, "rumo": PI, "seat": 0.12}, {"ir": b, "vel": 1.1}]
			"crianca":
				var g := _nova(q, _na_praia(meio - 7.0 * l, la - 1.6), PI * 0.8)
				g.no.scale = Vector3.ONE * 0.70
				var o2 := _na_praia(meio - 7.0 * l, la - 1.6)
				g.roteiro = [{"pose": "agachado", "dura": 12.0, "rumo": PI * 0.8}, {"ir": _na_praia(meio - 4.0 * l, la - 3.4), "vel": 2.9}, {"pose": "pular", "dura": 3.0, "rumo": PI}, {"ir": o2, "vel": 2.8}, {"pose": "agachado", "dura": 9.0, "rumo": PI * 1.1}, {"pose": "acenar", "dura": 3.0, "rumo": 0.3}]
				g.firme = true
			"quiosque":
				if cen.lugares.has("quiosque"):
					var o: Vector3 = cen.lugares["quiosque"]
					var h := cen.quiosque.y
					var g := _nova(q, Vector2(cen.quiosque.x + 0.55, cen.quiosque.z - 0.45), PI)
					g.alto = h + 0.25
					g.firme = true
					g.roteiro = [{"pose": "em_pe_usando", "dura": 9.0, "rumo": PI}, {"pose": "conversar", "dura": 6.0, "rumo": PI}, {"pose": "em_pe", "dura": 4.0, "rumo": PI - 0.5}]
					var f := _nova("freguês", Vector2(o.x - 0.5, o.z + 1.35), 0.0)
					f.alto = h + 0.25
					_na_mao(f, "copo", _copo())
					f.roteiro = [{"pose": "beber", "dura": 10.0, "rumo": 0.2, "mao": "copo"}, {"pose": "conversar", "dura": 8.0, "rumo": 0.0, "mao": "copo"}]
			"vende":
				var s := la + 2.4
				var g := _nova(q, _na_praia(meio - 25.0, s), 0.0)
				var cx := _isopor(); cx.position = Vector3(-0.34, 0.98, 0.02) if g.an.H < 1.7 else Vector3(-0.36, 1.05, 0.02)
				g.no.add_child(cx)
				for k in 6:
					g.roteiro.append({"ir": _na_praia(meio - 25.0 + 11.0 * (k + 1 if k < 3 else 5 - k), s), "vel": 0.95})
					g.roteiro.append({"pose": "acenar" if k % 2 == 0 else "em_pe_falando", "dura": 3.6, "rumo": PI * (0.0 if k % 2 == 0 else 1.0)})
				g.firme = true
			"foto":
				var g := _nova(q, _na_praia(meio + 13.0 * l, la + 1.2), PI)
				_na_mao(g, "camera", _camera())
				g.roteiro = [{"pose": "binoculo", "dura": 14.0, "rumo": PI + 0.35 * l, "mao": "camera"}, {"pose": "em_pe", "dura": 4.0, "rumo": PI}, {"pose": "binoculo", "dura": 10.0, "rumo": PI - 0.25, "mao": "camera"}]
				g.firme = true
			"surfista":
				var x := meio - 14.0 * l
				var g := _nova(q, _na_praia(x, la + 9.0), PI)
				var pr := Prancha3D.new()
				g.no.add_child(pr)
				pr.montar((Dados.surfistas[3 % Dados.surfistas.size()] as Dictionary)["prancha"])
				pr.transform = Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)).rotated(Vector3.RIGHT, 0.10), Vector3(-0.25, 0.98, 0.10))
				g.coisas["prancha"] = pr
				var b := _na_praia(x, la - 0.5)
				g.roteiro = [{"ir": b, "vel": 1.3}, {"pose": "em_pe", "dura": 9.0, "rumo": PI}, {"ir": _na_praia(x + 16.0, la - 0.3), "vel": 1.2}, {"pose": "em_pe", "dura": 7.0, "rumo": PI + 0.3}, {"ir": _na_praia(x, la + 9.0), "vel": 1.2}]
				g.firme = true
			"torce":
				var g := _nova(q, _na_praia(meio + rng.randf_range(-13.0, 13.0), la + rng.randf_range(0.4, 3.6)), PI)
				var ru := PI + rng.randf_range(-0.35, 0.35)
				var ps := ["em_pe", "aplaudir", "conversar", "bracos_cruzados", "acenar", "celular"]
				for k in 5:
					var qual: String = ps[rng.randi() % ps.size()]
					g.roteiro.append({"pose": qual, "dura": rng.randf_range(4.0, 9.0), "rumo": ru + rng.randf_range(-0.3, 0.3), "mao": "celular" if qual == "celular" else ""})
				_na_mao(g, "celular", _celular())
	if dupla.size() == 2:
		bola = MeshInstance3D.new()
		var e := SphereMesh.new(); e.radius = 0.029; e.height = 0.058; e.radial_segments = 12; e.rings = 6
		bola.mesh = e
		var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.92, 0.35, 0.12); mt.roughness = 0.6
		bola.material_override = mt
		add_child(bola)
		_saque()
	for g in gente:
		# cada um começa num ponto diferente do seu roteiro
		g.i = -1
		_proximo(g)
		g.t *= rng.randf_range(0.2, 1.0)


func _na_praia(x: float, s: float) -> Vector2:
	return Vector2(x, mar.praia_z(x) + s)


func _beira(x: float) -> Vector2:
	return _na_praia(x, mar.linha_alta - 3.0)


func _nova(papel: String, p: Vector2, ru: float) -> Pessoa:
	var g := Pessoa.new()
	var ms := Cenario.moldes()
	var k := _n % ms.size()
	if papel in ["vigia", "vende", "surfista", "foto"]:       # estes ficam melhor sem repetir vizinho
		k = {"vigia": 2, "vende": 4, "surfista": 0, "foto": 8}[papel]
	_n += 1
	var m: Dictionary = ms[k]
	g.no = (m["no"] as Node3D).duplicate() as Node3D
	g.no.name = "%s_%d" % [papel.validate_node_name(), _n]
	add_child(g.no)
	var sk: Skeleton3D = null
	for c in g.no.get_children():
		if c is Skeleton3D:
			sk = c
	g.an = HumanAnimator.new()
	g.an.setup(sk, m["j"], 100 + _n * 37)
	g.an.snap_pose("em_pe")
	g.no.scale = Vector3.ONE * rng.randf_range(0.95, 1.04)
	g.papel = papel
	g.p = p; g.rumo = ru
	gente.append(g)
	return g


## Tira alguém da praia para dirigir: o corpo vai para quem chamou e o roteiro acaba.
func motorista() -> Pessoa:
	var g := _nova("motorista", Vector2.ZERO, 0.0)
	gente.erase(g)
	return g


func _na_mao(g: Pessoa, nome: String, n: Node3D) -> void:
	var ba := BoneAttachment3D.new()
	ba.bone_name = "mao_d"
	g.an.sk.add_child(ba)
	ba.add_child(n)
	n.visible = false
	g.coisas[nome] = n


func _proximo(g: Pessoa) -> void:
	g.i = (g.i + 1) % g.roteiro.size()
	var q: Dictionary = g.roteiro[g.i]
	g.t = float(q.get("dura", 999.0))
	for k: String in g.coisas:
		if k != "prancha":
			(g.coisas[k] as Node3D).visible = str(q.get("mao", "")) == k
	if q.has("seat"):
		g.an.seat_h = q["seat"]
	if q.has("lie"):
		g.an.lie_h = q["lie"]


func passo(dt: float, olho: Transform3D) -> void:
	if dt <= 0.0:
		return
	_t += dt
	var fr := -olho.basis.z
	for g in gente:
		_vive(g, dt)
		var d := g.no.global_position - olho.origin
		var L := d.length()
		var atras := d.dot(fr) < -3.0 or (L > 6.0 and d.dot(fr) / L < 0.35)
		g.an.lod = 4 if atras else (0 if L < 11.0 else (1 if L < 26.0 else (2 if L < 60.0 else 3)))
		g.no.visible = L < 260.0
		# repara em quem chega perto
		var vira := wrapf(atan2(-d.x, -d.z) - g.rumo, -PI, PI)
		g.olha = lerpf(g.olha, clampf(vira, -1.0, 1.0) if L < 5.0 and absf(vira) < 1.6 and not g.pose in ["deitado", "binoculo"] else 0.0, 1.0 - exp(-dt * 3.0))
		g.an.look = g.olha
		if g.no.visible:
			g.an.update(dt)
			if g.papel == "frescobol":
				_braco_que_bate(g)
	if bola != null:
		_joga(dt)


func _vive(g: Pessoa, dt: float) -> void:
	var q: Dictionary = g.roteiro[g.i]
	var quer := 0.0
	var pose := str(q.get("pose", "em_pe"))
	if g.reage > 0.0:
		g.reage -= dt
		_vira(g, PI, dt, 4.0)
		pose = "aplaudir" if g.reage < 3.4 else "em_pe"
	elif q.has("ir"):
		var alvo: Vector2 = q["ir"]
		var d := alvo - g.p
		if d.length() < 0.35:
			_proximo(g)
		else:
			var w := _desvia(g, d.normalized())
			_vira(g, atan2(w.x, w.y), dt, 3.2)
			quer = float(q["vel"]) * smoothstep(0.1, 0.9, d.length()) * maxf(cos(wrapf(atan2(w.x, w.y) - g.rumo, -PI, PI)), 0.15)
			quer = maxf(quer, 0.35)
		pose = "correr" if g.v > 2.6 else "andar"
		g.an.talking = bool(q.get("fala", false))
	elif q.has("entra"):
		# entra na água até a cintura, no ritmo que a água deixa
		var w := Vector2(0.1, -1).normalized()
		_vira(g, atan2(w.x, w.y), dt, 2.5)
		quer = 0.8
		pose = "andar"
		var h := _agua(g.p)
		if h > MOLHA or g.p.y < mar.praia_z(g.p.x) - 7.0:
			_proximo(g)
	else:
		g.t -= dt
		_vira(g, float(q.get("rumo", g.rumo)), dt, 3.0)
		g.an.talking = pose in ["conversar", "em_pe_falando"] and fposmod(_t * 0.23 + g.p.x, 1.0) < 0.55
		if pose == "banho_mar":
			pose = "em_pe" if fposmod(_t + g.p.x, 9.0) < 5.0 else "conversar"
		elif pose == "rebate":
			pose = "em_pe"
		if g.t <= 0.0:
			_proximo(g)
	var fundo := _agua(g.p) if g.alto == 0.0 else 0.0
	quer *= lerpf(1.0, 0.45, clampf(fundo / 0.6, 0.0, 1.0))
	g.v = lerpf(g.v, quer, 1.0 - exp(-dt * 4.0))
	if g.v < 0.08 and pose in ["andar", "correr"]:
		pose = "em_pe"
	g.pose = pose
	g.an.speed = g.v / g.no.scale.y
	g.an.set_pose(pose, 0.7 if pose in ["deitado", "sentado", "sentar_celular"] or g.an.pose in ["deitado", "sentado", "sentar_celular"] else 0.3)
	var a := Vector2(sin(g.rumo), cos(g.rumo)) * g.v * dt
	g.p += a
	var ch := g.alto if g.alto != 0.0 else _chao(g.p)
	g.y = ch if absf(ch - g.y) > 0.8 else lerpf(g.y, ch, 1.0 - exp(-dt * 9.0))
	g.no.position = Vector3(g.p.x, g.y, g.p.y)
	g.no.rotation.y = g.rumo
	# pegada a cada passo, e a água abre em volta da canela
	g.passada += a.length()
	var meio_passo := (0.95 if g.v > 2.6 else 0.62) * g.no.scale.y
	if g.passada > meio_passo and g.alto == 0.0:
		g.passada = 0.0
		g.esq = not g.esq
		var ar := mundo.areia
		if ar != null and ar.ligado and (g.p - ar.centro).length() < 9.5 and fundo < 0.03:
			var la := Vector3(cos(g.rumo), 0, -sin(g.rumo)) * (0.09 if g.esq else -0.09)
			ar.pisar(Vector3(g.p.x, 0, g.p.y) + la, g.rumo + (0.12 if g.esq else -0.12), g.esq, 0.045 * g.no.scale.y, 0.122 * g.no.scale.y, 1.0 + g.v * 0.12)
	if fundo > 0.02 and g.v > 0.2 and mar.varrido != null and mar.varrido.ligado and mar.varrido.corpos.size() < 7:
		mar.varrido.corpos.append(Vector4(g.p.x, g.p.y, sin(g.rumo) * g.v * 1.6, cos(g.rumo) * g.v * 1.6))


func _vira(g: Pessoa, para: float, dt: float, vel: float) -> void:
	var d := wrapf(para - g.rumo, -PI, PI)
	var passo_ := clampf(d, -vel * dt, vel * dt)
	g.rumo = wrapf(g.rumo + passo_, -PI, PI)
	g.an.yaw_rate = passo_ / dt


func _chao(p: Vector2) -> float:
	return mar.chao(p.x, p.y)


func _agua(p: Vector2) -> float:
	var s := p.y - mar.praia_z(p.x)
	return 0.0 if s > mar.linha_alta + 4.0 else maxf(mar.altura_em(p.x, p.y) - mar.chao(p.x, p.y), 0.0)


## Contorna guarda-sol, tenda e gente parada no caminho.
func _desvia(g: Pessoa, d: Vector2) -> Vector2:
	var w := d
	for o: Vector3 in cen.postes:
		var q := Vector2(o.x, o.y) - g.p
		var L := q.length()
		if L < o.z + 1.6 and q.dot(d) > 0.0:
			var lado := signf(d.x * q.y - d.y * q.x)
			w += Vector2(d.y, -d.x) * lado * (o.z + 1.6 - L) * 0.9
	for j in cen.jipes:
		var q := Vector2(j.pos.x, j.pos.z) - g.p
		var L := q.length()
		if L < 4.2 and q.dot(d) > 0.0:
			var lado := signf(d.x * q.y - d.y * q.x)
			w += Vector2(d.y, -d.x) * (lado if lado != 0.0 else 1.0) * (4.2 - L) * 0.9
	for o in gente:
		if o != g and o != g.par and o.par != g:
			var q := o.p - g.p
			var L := q.length()
			if L < 1.7 and q.dot(d) > 0.0:
				var lado := signf(d.x * q.y - d.y * q.x)
				w += Vector2(d.y, -d.x) * (lado if lado != 0.0 else 1.0) * (1.7 - L) * 1.2
	return w.normalized()


## Saiu uma onda boa: quem está à toa vira para o mar e aplaude.
func reagir(forca: float) -> void:
	for g in gente:
		if not g.firme and not g.pose in ["deitado", "sentado", "sentar_celular"] and rng.randf() < 0.35 + forca * 0.6:
			g.reage = rng.randf_range(3.2, 4.6)


# ------------------------------------------------------------------ frescobol

func _saque() -> void:
	_b_t = 0.0
	var a := dupla[_b_de]; var b := dupla[1 - _b_de]
	_b_a = _raq(a)
	_b_b = _raq(b)
	_b_dur = rng.randf_range(0.62, 0.95)


func _raq(g: Pessoa) -> Vector3:
	return Vector3(g.p.x + sin(g.rumo) * 0.62 - cos(g.rumo) * 0.42, g.y + 1.05, g.p.y + cos(g.rumo) * 0.62 + sin(g.rumo) * 0.42)


func _joga(dt: float) -> void:
	_b_t += dt
	var k := _b_t / _b_dur
	if k >= 1.0:
		_b_de = 1 - _b_de
		_saque()
		k = 0.0
	bola.position = _b_a.lerp(_b_b, k) + Vector3(0, 4.9 * _b_dur * _b_dur * k * (1.0 - k), 0)


## Braço direito arma quando a bola vem e bate quando ela chega; os joelhos cedem junto.
func _braco_que_bate(g: Pessoa) -> void:
	var meu := dupla.find(g)
	var k := _b_t / _b_dur
	var arma := smoothstep(0.25, 0.8, k) if meu != _b_de else 0.0
	var bate := (1.0 - smoothstep(0.0, 0.45, k)) if meu == _b_de else smoothstep(0.88, 1.0, k)
	var sk := g.an.sk
	sk.set_bone_pose_rotation(Bn.BRACO_D, HumanAnimator.qx(-28.0 + 42.0 * arma - 62.0 * bate) * HumanAnimator.qz(-24.0 - 20.0 * arma))
	sk.set_bone_pose_rotation(Bn.ANTEBRACO_D, HumanAnimator.qx(-74.0 + 26.0 * bate - 14.0 * arma))
	sk.set_bone_pose_rotation(Bn.PEITO, HumanAnimator.qy(-20.0 * arma + 24.0 * bate) * HumanAnimator.qx(9.0))
	for c: int in [Bn.COXA_E, Bn.COXA_D]:
		var f := 22.0 + 7.0 * arma
		sk.set_bone_pose_rotation(c, HumanAnimator.qx(-f) * HumanAnimator.qz(9.0 if c == Bn.COXA_E else -9.0))
		sk.set_bone_pose_rotation(c + 1, HumanAnimator.qx(f * 1.8))
		sk.set_bone_pose_rotation(c + 2, HumanAnimator.qx(-f * 0.8))
	var L := float(g.an.j.get("hip", 0.9))
	sk.set_bone_pose_position(Bn.RAIZ, g.an._rest_root + Vector3(0, -L * (0.055 + 0.03 * arma), 0))


# ------------------------------------------------------------------ coisas na mão

func _peca(p: Cenario.Peca) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = p.malha()
	return mi


func _raquete() -> Node3D:
	var p := Cenario.Peca.new()
	var m := Color(0.72, 0.50, 0.28)
	p.bloco("tinta", Vector3(0, -0.10, 0.03), Vector3(0.030, 0.13, 0.026), Color(0.12, 0.12, 0.14))
	for k in 14:
		var a0 := TAU * k / 14.0; var a1 := TAU * (k + 1) / 14.0
		var c := Vector3(0, -0.275, 0.03)
		for s: float in [-1.0, 1.0]:
			var z := Vector3(0, 0, 0.007 * s)
			var a := c + Vector3(cos(a0) * 0.095, sin(a0) * 0.125, 0) + z; var b := c + Vector3(cos(a1) * 0.095, sin(a1) * 0.125, 0) + z
			if s > 0.0:
				p.quad("tinta", b, a, c + z, c + z, m)
			else:
				p.quad("tinta", a, b, c + z, c + z, m)
	return _peca(p)


func _binoculo() -> Node3D:
	var p := Cenario.Peca.new()
	for s: float in [-0.032, 0.032]:
		p.bloco("tinta", Vector3(0.05 + s, -0.09, 0.07), Vector3(0.045, 0.045, 0.13), Color(0.06, 0.06, 0.07))
	return _peca(p)


func _camera() -> Node3D:
	var p := Cenario.Peca.new()
	p.bloco("tinta", Vector3(0.05, -0.09, 0.05), Vector3(0.14, 0.10, 0.07), Color(0.05, 0.05, 0.055))
	p.bloco("tinta", Vector3(0.05, -0.09, 0.22), Vector3(0.085, 0.085, 0.30), Color(0.88, 0.87, 0.84))
	p.bloco("vidro", Vector3(0.05, -0.09, 0.372), Vector3(0.07, 0.07, 0.006), Color.WHITE)
	return _peca(p)


func _copo() -> Node3D:
	var p := Cenario.Peca.new()
	# coco verde com canudo
	for k in 10:
		var a0 := TAU * k / 10.0; var a1 := TAU * (k + 1) / 10.0
		for j in 4:
			var b0 := PI * j / 4.0; var b1 := PI * (j + 1) / 4.0
			var f := func(a: float, b: float) -> Vector3: return Vector3(sin(b) * cos(a) * 0.068, cos(b) * 0.078, sin(b) * sin(a) * 0.068) + Vector3(0.02, -0.09, 0.06)
			p.quad("tinta", f.call(a0, b0), f.call(a1, b0), f.call(a1, b1), f.call(a0, b1), Color(0.30, 0.46, 0.14))
	p.barra("tinta", Vector3(0.02, -0.03, 0.06), Vector3(0.04, 0.09, 0.05), 0.004, Color(0.9, 0.2, 0.3))
	return _peca(p)


func _celular() -> Node3D:
	var p := Cenario.Peca.new()
	p.bloco("vidro", Vector3(0.015, -0.09, 0.03), Vector3(0.075, 0.15, 0.009), Color.WHITE)
	return _peca(p)


func _isopor() -> Node3D:
	var p := Cenario.Peca.new()
	p.bloco("tinta", Vector3.ZERO, Vector3(0.28, 0.32, 0.44), Color(0.93, 0.94, 0.95))
	p.bloco("tinta", Vector3(0, 0.18, 0), Vector3(0.30, 0.05, 0.46), Color(0.10, 0.42, 0.68))
	p.bloco("tinta", Vector3(-0.145, 0, 0), Vector3(0.005, 0.16, 0.34), Color(0.95, 0.35, 0.15))
	return _peca(p)
