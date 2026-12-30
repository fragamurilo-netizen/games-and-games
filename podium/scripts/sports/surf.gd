class_name Surfing
extends FieldEvent
## Surfe: bateria de dois no mar, com relógio, prioridade e as duas melhores ondas (0 a 10 cada, cinco juízes, sem a maior
## e a menor nota). As outras três baterias surfam o mesmo mar, com a mesma física (`surf_rider.gd`), fora de cena.
##
## Na espera: as direções remam, {a} segurado rema na onda e {a} de novo fica de pé. Na parede: {up}{down} põem o trilho
## para subir ou descer, para a frente ou para trás desloca o peso; {a} encolhe e, solto, bombeia; no alto {a} bate no
## lábio, {x} decola; {b} encolhe com a mão na parede (freia para o tubo). Ondas e praias em `surf_mar.gd`.

const Praia := preload("res://scripts/sports/surf_mar.gd")
const Surfista := preload("res://scripts/sports/surf_rider.gd")
const DUR := 185.0                 # 30 minutos de bateria, condensados


class Cena extends RefCounted:
	var r: Surfista
	var a: Athlete
	var board: Node3D
	var up := Vector3.UP
	var fw := Vector3.BACK
	var lean := 0.0
	var torce := 0.0
	var remada := 0.0                 # fase da remada, de onde a subida parte
	var sat := 0.9
	var queda := Transform3D.IDENTITY
	var queda_b := Transform3D.IDENTITY
	var modo := ""
	var reage := 0.0


const STANCE := {"hip": Vector3(0, 0.72, 0), "rot": Vector3(0, 78, 0), "spine": Vector3(22, -26, 0), "head": Vector3(-8, -40, 0), "hl": Vector3(0.30, 1.05, 0.62), "hr": Vector3(-0.30, 1.12, -0.52),
	"hlp": Vector3(0.26,-0.78,-0.55), "hrp": Vector3(-0.65,-0.64,0.30),
	"hlf": Vector3(0.56,-0.20,0.78), "hrf": Vector3(0.14,-0.22,-0.9),
	"hln": Vector3.DOWN, "hrn": Vector3.DOWN,
	"fl": Vector3(0.02, 0.10, 0.42), "fr": Vector3(0.0, 0.10, -0.42), "flf": Vector3(0.9, 0, 0.45), "frf": Vector3(1, 0, 0.05), "flp": Vector3(0.9, 0.2, 0.6), "frp": Vector3(0.9, 0.2, -0.3)}
var s: AguaSurf
var riders: Array[Surfista] = []
var cenas: Array[Cena] = []
var rival := -1
var rel := DUR                     # tempo de bateria que resta
var soou := false
var prio := {}                     # bateria -> índice de quem tem a prioridade, -1 = ninguém
var pun := {}                      # índice -> levou interferência
var foam: GPUParticles3D
var foam2: GPUParticles3D
var praia := "laje"
var mare := 0.0
var cartao := {}                   # nota que acabou de sair: {i, juizes, nota, t, txt}
var fila_cartao: Array = []
var corte := 0.0
var ultimo_plano := ""
var _tq := 0.0
var _acabou := false


func _setup() -> void:
	tries = 99
	sum_mode = true
	unit = "pontos"
	span = [5.2, 15.5]
	hype_base = 0.2
	intro_len = 6.0
	var sk := Stage.sky(self, str(ev["p"].get("ceu", "manha")), 150.0)
	(sk["env"] as Environment).fog_density = 0.0009
	var sorte := RandomNumberGenerator.new()
	sorte.seed = hash("praia|%s|%d" % [ev["id"], rng.seed])
	var u := sorte.randf()
	praia = str(ev["p"].get("praia", "laje" if u < 0.45 else ("ponta" if u < 0.75 else "praia")))
	mare = sorte.randf_range(-1.0, 1.0)
	var alt: Array = Praia.PRAIAS[praia]["alt"]
	# +Z é a areia: vento que sopra para o mar (-Z) é terral e segura a parede
	var terral := clampf(-Ar.base.z, -6.0, 6.0)
	s = Praia.bateria(self, {"sol": sk["sun"], "altura": sorte.randf_range(float(alt[0]), float(alt[1])), "periodo": 11.5, "semente": rng.randi() % 9999,
		"respingo": 1.0 if draw_anim else 0.0, "vento": terral, "praia": praia, "mare": mare})
	s.sozinho = false
	_scenery()
	foam = Fx.burst(self, "agua", 70)
	foam2 = Fx.burst(self, "agua", 40)
	# leva o mar até a primeira série aparecer no horizonte, a uns 14 s do pico
	for n in 80:
		var o := s.proxima()
		if o != null and o.chegada - s.mar.t < 15.0:
			break
		s.avancar(0.5)
	for i in people.size():
		var r := Surfista.new()
		r.nasce(self, i, s, rng.randi() % 100000)
		riders.append(r)
	# baterias de dois: você e o rival; os outros na ordem
	var resto: Array = []
	for i in people.size():
		if i != me and i != rival:
			resto.append(i)
	var pares: Array = [[me, rival]]
	for k in range(0, resto.size() - 1, 2):
		pares.append([resto[k], resto[k + 1]])
	for b in pares.size():
		riders[pares[b][0]].par = riders[pares[b][1]]
		riders[pares[b][1]].par = riders[pares[b][0]]
		prio[pares[b][0]] = -1
		prio[pares[b][1]] = -1
	riders[me].x = -3.0
	riders[rival].x = 5.0
	for k in 2:
		var c := Cena.new()
		c.r = riders[me if k == 0 else rival]
		c.a = ath[k]
		c.a.grip = [0.15, 0.15]
		c.board = _board(Person.col(P(c.r.i)["pais"], 0), Person.col(P(c.r.i)["pais"], 1))
		add_child(c.board)
		cenas.append(c)
		_place(c, 0.0)


## Os surfistas apontam uns para os outros: sem desfazer os pares, eles ficariam na memória depois da prova.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for r in riders:
			r.par = null
			r.g = null
			r.o = null


func _casting() -> Array:
	if rival < 0:
		# o rival da bateria: alguém de nível parecido
		var l: Array = []
		for i in people.size():
			if i != me:
				l.append([absf(float(people[i]["forca"]) - float(P()["forca"])) + rng.randf() * 0.25, i])
		l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		rival = int(l[0][1])
	return [[P(), str(ev["kit"])], [people[rival], str(ev["kit"])]]


func A(i := -1) -> Athlete:
	return ath[1] if i == rival and ath.size() > 1 else ath[0]


func athlete_of(i: int) -> Athlete:
	return ath[0] if i == me else (ath[1] if i == rival and ath.size() > 1 else null)


## Barcos e a torre dos juízes.
func _scenery() -> void:
	Stage.paisagem("mar", deg_to_rad(-239.0), 0.0)
	var b := Build.new()
	for q: Array in [[Vector3(75, 0, -88), 0.4, "#f4f4f6"], [Vector3(98, 0, -100), -0.3, "#ff5a4e"], [Vector3(60, 0, -72), 1.2, "#ffc83d"], [Vector3(118, 0, -84), 0.1, "#17c3b2"]]:
		b.at(Transform3D(Basis(Vector3.UP, float(q[1])), q[0]))
		b.color(Color(q[2]), 0.4)
		Gear.hull(b, 7.5, 2.3, 1.0, true, 1.7)
		b.color(Color("#dfe6ee"), 0.4)
		b.box(Vector3(0, 1.7, -0.6), Vector3(1.6, 1.1, 2.0))
		b.color(Color("#26304a"), 0.2)
		b.box(Vector3(0, 1.8, 0.42), Vector3(1.4, 0.6, 0.06))
	b.at(Transform3D(Basis.IDENTITY, Vector3(88, 0, -64)))
	b.color(Color("#8a8f9c"), 0.5)
	for sx: float in [-2.5, 2.5]:
		for sz: float in [-2.0, 2.0]:
			b.cyl(Vector3(sx, -6, sz), Vector3(sx, 6, sz), 0.14, 8)
	b.color(Color("#f0f2f6"), 0.5)
	b.box(Vector3(0, 6.1, 0), Vector3(6.4, 0.25, 5.2))
	b.color(Hud.CORAL, 0.5)
	b.box(Vector3(0, 9.0, 0), Vector3(6.8, 0.2, 5.6))
	b.color(Color("#8a8f9c"), 0.5)
	for sx: float in [-2.9, 2.9]:
		for sz: float in [-2.3, 2.3]:
			b.cyl(Vector3(sx, 6, sz), Vector3(sx, 9, sz), 0.08, 6)
	add_child(b.node())


## Prancha de 1,85 m: proa em +Z, convés em y = 0,06.
func _board(c: Color, c2: Color) -> Node3D:
	var b := Build.new()
	var n := 18
	var ring := func(i: int, lift: float) -> Array:
		var u := i / float(n)
		var z := (u - 0.5) * 1.9
		var w := 0.245 * pow(maxf(sin(PI * pow(u, 0.86)), 0.0), 0.62)
		if i == 0:
			w = 0.09
		var rk := 0.10 * pow(maxf(u - 0.55, 0.0) / 0.45, 2.2) + 0.025 * pow(maxf(0.25 - u, 0.0) / 0.25, 2.0)
		return [Vector3(-w, rk + lift, z), Vector3(w, rk + lift, z), Vector3(0, rk + lift + (0.012 if lift > 0.03 else -0.008), z)]
	for i in n:
		var A0: Array = ring.call(i, 0.058)
		var B0: Array = ring.call(i + 1, 0.058)
		var A1: Array = ring.call(i, 0.0)
		var B1: Array = ring.call(i + 1, 0.0)
		b.color(Color("#fafafa") if i % 18 < 6 or i > 13 else c, 0.25)
		b.quad(A0[0], B0[0], B0[2], A0[2])
		b.quad(A0[2], B0[2], B0[1], A0[1])
		b.color(c2, 0.25)
		b.quad(A1[2], B1[2], B1[0], A1[0])
		b.quad(A1[1], B1[1], B1[2], A1[2])
		b.color(Color("#fafafa"), 0.25)
		b.quad(A1[0], B1[0], B0[0], A0[0])
		b.quad(A0[1], B0[1], B1[1], A1[1])
	b.color(Color("#20242f"), 0.4)
	for q: Array in [[-0.13, -0.62], [0.13, -0.62], [0.0, -0.80]]:
		b.tri(Vector3(q[0], 0.0, q[1] + 0.07), Vector3(q[0], -0.11, q[1] - 0.05), Vector3(q[0], 0.0, q[1] - 0.05))
		b.tri(Vector3(q[0], 0.0, q[1] - 0.05), Vector3(q[0], -0.11, q[1] - 0.05), Vector3(q[0], 0.0, q[1] + 0.07))
	return b.node()


# ------------------------------------------------------------------ bateria

func _play() -> void:
	for p: Dictionary in people:
		marks.append([])
	hud.say("BATERIA NO MAR", "%s contra %s  ·  %s, ondas de até %s m" % [P()["sobrenome"], people[rival]["sobrenome"], Praia.PRAIAS[praia]["nome"], num(s.mar.altura * 1.12, 1)], Hud.GOLD, 2.6)
	Sfx.play("buzina", 0.7)
	if OS.has_environment("DBG"):
		print("  %s altura %.1f vento %.1f mare %.1f rival %s" % [praia, s.mar.altura, s.mar.vento, mare, people[rival]["sobrenome"]])


func resta() -> float:
	return clampf(rel / DUR, 0.0, 1.0)


## 0 ninguém tem, 1 é dele, 2 é do outro.
func preferencia(r: Surfista) -> int:
	var q: int = prio[r.i]
	return 0 if q < 0 else (1 if q == r.i else 2)


func _da_prio(r: Surfista, quem: int) -> void:
	if prio[r.i] == quem:
		return
	prio[r.i] = quem
	prio[r.par.i] = quem
	if quem == me and not soou:
		hud.pop("PRIORIDADE É SUA", Hud.TEAL)
		Sfx.play("bipe_fino", 0.5, 1.3)


func _tick(dt: float) -> void:
	s.avancar(dt)
	if not soou:
		rel -= dt
		decisivo = clampf(1.0 - rel / 45.0, 0.0, 1.0)
		if rel <= 0.0:
			rel = 0.0
			soou = true
			hud.say("FIM DA BATERIA", "Quem está na onda termina" if riders[me].na_onda() or riders[rival].na_onda() else "", Hud.WHITE, 2.0)
			Sfx.play("buzina", 0.9)
	for r in riders:
		if soou and not r.na_onda():
			continue
		if r.i == me:
			if not Ctl.bot_on:
				r.inp["dir"] = Ctl.dir
				r.inp["a"] = Ctl.held("a") or Ctl.hit("a")
				r.inp["b"] = Ctl.held("b")
				r.inp["x"] = Ctl.held("x") or Ctl.hit("x")
		else:
			r.pensa_e_joga(dt)
		r.passo(dt)
	if soou and not _acabou:
		var livre := true
		for r in riders:
			livre = livre and not r.na_onda()
		if livre:
			_acabou = true
			after(3.0 if fila_cartao.is_empty() and cartao.is_empty() else 4.6, func() -> void: finish(standings(), 1.0))
	if not cartao.is_empty():
		cartao["t"] = float(cartao["t"]) + dt
		if float(cartao["t"]) > 3.6:
			cartao = {}
	if cartao.is_empty() and not fila_cartao.is_empty():
		cartao = fila_cartao.pop_front()
	for c in cenas:
		_place(c, dt)
	s.seguir(cam_alvo().a.global_position)
	Sfx.loop("mar", 0.95 if riders[me].na_onda() else 0.75, 1.0)



# ------------------------------------------------------------------ avisos dos surfistas

func aviso(r: Surfista, txt: String, tipo: int) -> void:
	if r.i == me:
		hud.pop(txt, [Hud.WHITE, Hud.TEAL, Hud.CORAL][tipo])


func dica(r: Surfista, txt: String) -> void:
	if r.i == me:
		hud.pop(txt, Hud.WHITE, Vector2(-1, -1), 0.7)


func perdeu_remada(r: Surfista) -> void:
	aviso(r, "A ONDA PASSOU", 2)
	if prio[r.i] == r.i:
		# remou e não pegou: a vez passa para o outro
		_da_prio(r, r.par.i if r.par.modo == "senta" else -1)


func pegou(r: Surfista) -> void:
	var q: Surfista = r.par
	if q.o != null and q.o == r.o and (q.modo == "entra" or q.na_onda()):
		# dois na mesma onda: vale a prioridade; sem ela, quem está mais perto do pico
		var dono := prio[r.i] as int
		if dono < 0:
			var pk := Praia.pico_de(r.o)
			dono = r.i if (r.x - pk) * r.d < (q.x - pk) * q.d else q.i
		var outro := q if dono == r.i else r
		outro.sai_t = 1.5
		aviso(outro, "A ONDA É DO RIVAL: SAIA POR CIMA", 2)
		if r.par.i == me and dono == me:
			hud.pop("RIVAL NA SUA ONDA", Hud.GOLD)
	if prio[r.i] == r.i or prio[r.i] < 0:
		_da_prio(r, q.i if q.modo == "senta" else -1)


func voltou(r: Surfista) -> void:
	if r.par.modo != "senta":
		_da_prio(r, r.i)
	elif prio[r.i] < 0:
		_da_prio(r, r.par.i)
	if r.i == me:
		corte = 1.0


func interferencia(r: Surfista) -> void:
	r.pen = true
	pun[r.i] = true
	aviso(r, "INTERFERÊNCIA", 2)
	if r.i == me:
		Sfx.aww(0.8)
	elif r.i == rival:
		hud.pop("INTERFERÊNCIA DO RIVAL", Hud.GOLD)


func ficou_de_pe(r: Surfista) -> void:
	efeito(r, 0.5)
	gesto_em(r.i, "salto", 0.6)
	if r.i == me:
		var bom := r.drop_q > 0.6
		hud.pop(("DROP NO CRÍTICO" if r.critico else "DROP PERFEITO") if bom else ("ATRASADO" if r.p > Surfista.POP else "ADIANTADO"), Hud.GOLD if bom else Hud.WHITE)
		Sfx.play("mergulho_limpo", 0.6)
		hype = maxf(hype, 0.5)
		note("drop %.2f fase %.2f" % [r.drop_q, r.p])


func entrou_no_tubo(r: Surfista) -> void:
	if OS.has_environment("RASTRO"):
		print("RASTRO %.1f %s TUBO" % [t, people[r.i]["pais"]])
	if r.i == me:
		hud.pop("NO TUBO", Hud.TEAL)
		Sfx.cheer(0.5)
		note("tubo")


func decolou(r: Surfista) -> void:
	efeito(r, 1.0)
	gesto_em(r.i, "salto", 0.9)
	if r.i == me or r.i == rival:
		Sfx.play("vento_passa", 0.8)
	if r.i == me:
		note("aereo")


func manobra(r: Surfista, m: Dictionary) -> void:
	var v := float(m["nota"])
	if r.i == me:
		note("%s %.1f" % [m["nome"], v])
		hud.pop("%s  %s" % [str(m["nome"]).to_upper(), num(v, 1)], Hud.GOLD if v > 6.5 else Hud.WHITE)
		hype = maxf(hype, 0.4 + v * 0.06)
		if v > 6.5:
			cheer(0.8)
	elif r.i == rival and v > 6.5:
		hype = maxf(hype, 0.6)


func efeito(r: Surfista, k: float) -> void:
	if not draw_anim:
		return
	for c in cenas:
		if c.r == r:
			c.sat = minf(1.0, c.sat + 0.22 * k)
			Fx.at(foam if r.i == me else foam2, c.a.global_position + c.up * 0.1, (c.up - c.fw * 0.5).normalized())
			Sfx.play("bracada", 0.5 * k)
			if r.i == me and k > 0.65:
				cam.shake = maxf(cam.shake, 0.12 * k)


## A onda acabou: os cinco juízes dão nota, a maior e a menor caem.
func terminou(r: Surfista, inteira: bool) -> void:
	var bruta := r.nota_crua(inteira)
	var notas: Array = []
	for j in 5:
		var gosto := sin(float(j) * 2.4 + float(hash(str(ev["id"])) % 7)) * 0.16
		notas.append(clampf(snappedf(bruta + gosto + r.rng.randfn(0.0, 0.17), 0.1), 0.1, 10.0))
	var ord := notas.duplicate()
	ord.sort()
	var nota := snappedf((float(ord[1]) + float(ord[2]) + float(ord[3])) / 3.0, 0.01)
	if r.pen:
		nota = 0.0
	r.ultima = nota
	marks[r.i].append(nota)
	if OS.has_environment("DBG"):
		print("  %5.1f %-12s %s %s %.2f  onda %.1fs v %.1f drop %.2f fase %.2f gap %.1f alto %.2f  %s" % [rel, str(people[r.i]["sobrenome"]).substr(0, 12), "ok " if inteira else "cai", Praia.tipo_de(r.o), nota, r.ride, r.vmax, r.drop_q, r.p, r.gap, r.alto,
			", ".join(PackedStringArray(r.moves.map(func(m: Dictionary) -> String: return "%s %.1f" % [m["nome"], m["nota"]])))])
	if r.i == me or r.i == rival:
		fila_cartao.append({"i": r.i, "juizes": notas, "nota": nota, "t": 0.0, "txt": "Interferência: onda anulada" if r.pen else r.fim_txt})
		for c in cenas:
			if c.r == r:
				c.reage = 0.9 if nota >= 7.0 else (0.4 if nota >= 4.5 else -0.4)
				if not inteira:
					c.queda = c.a.transform
					c.queda_b = c.board.transform
	if r.i == me:
		if not inteira:
			efeito(r, 1.4)
			Sfx.play("mergulho", 0.9)
			Ctl.rumble(0.8, 0.8, 0.4)
			Sfx.aww(0.5)
		elif nota >= 5.0:
			cheer(clampf(nota / 9.0, 0.5, 1.0))
		attempt = marks[me].size()


## Só as duas melhores ondas contam. Interferência corta a segunda pela metade.
func best(i: int, upto := 99) -> float:
	var v: Array = (marks[i] as Array).slice(0, mini(upto, marks[i].size()))
	v = v.duplicate()
	v.sort()
	v.reverse()
	return (float(v[0]) if v.size() > 0 else 0.0) + (float(v[1]) if v.size() > 1 else 0.0) * (0.5 if pun.has(i) else 1.0)


## Nota que `i` precisa para passar `j`.
func precisa(i: int, j: int) -> float:
	var v: Array = (marks[i] as Array).duplicate()
	v.sort()
	v.reverse()
	var a := float(v[0]) if v.size() > 0 else 0.0
	return best(j) + 0.01 - a


# ------------------------------------------------------------------ corpo

func _place(c: Cena, dt: float) -> void:
	var r := c.r
	var a := c.a
	var mar := s.mar
	var d := r.d
	if c.modo != r.modo:
		c.modo = r.modo
		if OS.has_environment("RASTRO"):
			print("RASTRO %.1f %s %s praia %s" % [t, people[r.i]["pais"], r.modo, praia])
		if r.modo == "senta":
			c.up = Vector3.UP
	c.sat = 1.0 if r.modo in ["caldo", "senta", "entra"] else maxf(0.28, c.sat - dt * 0.021)
	if draw_anim and absf(c.sat - float(a.body.get("cloth_water", 0.0))) > 0.025:
		a.set_wetness(c.sat)
	match r.modo:
		"senta", "entra":
			_na_agua(c, dt)
			return
		"caldo", "volta":
			_fora(c, dt)
			return
	a.visible = true
	c.board.visible = true
	# na parede: a prancha encosta na água e aponta para onde anda
	var e := mar.estado(r.o, r.x)
	var q := s.lugar(r.o, r.x, r.col)
	var n: Vector3 = q["normal"]
	if n.y < 0.0 and r.col > r.topo - 2.0:
		n = -n
	n = n.lerp(Vector3.UP, 0.30).normalized()
	if n.y < 0.52:
		# no alto da parede oca a borda entra na água e o corpo fica de pé: ninguém surfa deitado
		n = Vector3(n.x, 0.52 * Vector2(n.x, n.z).length() / 0.854, n.z).normalized()
	var pos: Vector3 = q["pos"]
	if r.modo == "ar":
		var u := clampf(r.ar_t / r.ar_dur, 0.0, 1.0)
		var sai := mar.ponto(r.o, r.x, r.ar_col, e)
		var cai_em := mar.ponto(r.o, r.x, r.topo + 20.0, e)
		pos = sai.lerp(cai_em, u * u) + Vector3.UP * r.h
		n = n.lerp(Vector3.UP, 0.7 * sin(PI * u)).normalized()
	var cima := mar.ponto(r.o, r.x, r.col - 4.0, e) - mar.ponto(r.o, r.x, r.col + 4.0, e)
	c.up = _vira(c.up, n, dt * 14.0) if dt > 0.0 else n
	cima = (cima - c.up * cima.dot(c.up)).normalized()
	var lado := Vector3(d, 0, 0)
	lado = (lado - c.up * lado.dot(c.up)).normalized()
	var dir := (lado * cos(r.psi) + cima * sin(r.psi)).normalized()
	if r.modo == "ar":
		dir = dir.rotated(c.up, deg_to_rad(r.rot) * -d)
	c.fw = _vira(c.fw, dir, dt * 16.0) if dt > 0.0 else dir
	# inclina no trilho conforme a força da curva
	var bank := atan2(r.v * r.om, maxf(r.carga, 8.0) * 1.1) if r.modo == "onda" else 0.25 * signf(r.vrot)
	c.lean = lerpf(c.lean, clampf(bank, -0.85, 0.85) * clampf(c.up.y * 1.5, 0.3, 1.0), 1.0 - exp(-dt * 10.0))
	c.torce = lerpf(c.torce, clampf(r.om * 0.35, -1.0, 1.0), 1.0 - exp(-dt * 9.0))
	_basis(c, pos, 0.02)
	if draw_anim:
		_stance(c)


func _na_agua(c: Cena, dt: float) -> void:
	var r := c.r
	var a := c.a
	var mar := s.mar
	a.visible = true
	c.board.visible = true
	var rema := r.modo == "entra" or r.remo > 0.12
	var pos: Vector3
	var n := Vector3.UP
	if r.modo == "entra":
		var q := s.lugar(r.o, r.x, r.col)
		pos = q["pos"]
		n = (q["normal"] as Vector3)
		n = (-n if n.y < 0.0 else n).lerp(Vector3.UP, 0.4).normalized()
	else:
		var y := mar.altura_em(r.x, r.z)
		pos = Vector3(r.x, y, r.z)
		n = Vector3(0, 1.0, (mar.altura_em(r.x, r.z - 0.7) - mar.altura_em(r.x, r.z + 0.7)) / 1.4).normalized()
	c.up = _vira(c.up, n, dt * 6.0) if dt > 0.0 else n
	var anda: Vector2 = r.inp["dir"]
	var alvo := Vector3(r.d * 0.25, 0, 1.0) if rema else Vector3(anda.x * 0.8, 0, -1.0 if anda.y >= -0.3 else 0.9)
	alvo = alvo.normalized()
	c.fw = _vira(c.fw, alvo, dt * (5.0 if rema else 2.2)) if dt > 0.0 else alvo
	c.lean = lerpf(c.lean, 0.0, 1.0 - exp(-dt * 5.0))
	var nada := not rema and anda.length() > 0.3
	var senta := not rema and not nada
	_basis(c, pos, -0.02 if rema or nada else -0.10)
	if senta:
		c.board.transform = c.board.transform * Transform3D(Basis(Vector3.RIGHT, -0.20), Vector3(0, 0.02, 0))
	if not draw_anim:
		return
	var k := a.hip_h / 0.95
	if senta:
		var w := sin(t * 1.3 + r.i) * 0.02
		var olha := clampf(rad_to_deg(sin(t * 0.37 + r.i * 2.0)) * 0.6, -35.0, 35.0)
		a.set_rig({"hip": Vector3(0, 0.20 * k, -0.30), "rot": Vector3(-6, 0, 0), "spine": Vector3(14, olha * 0.3, 0), "head": Vector3(-6, olha, 0),
			"hl": Vector3(0.20, 0.30 + w, 0.10) * k, "hr": Vector3(-0.20, 0.30 - w, 0.10) * k,
			"fl": Vector3(0.34 + w, -0.36, 0.02) * k, "fr": Vector3(-0.34 + w, -0.36, 0.02) * k, "flp": Vector3(0.7, 0.4, 1.0), "frp": Vector3(-0.7, 0.4, 1.0)}, 0.35)
	else:
		var ph := t * (1.25 if rema else 0.75) + r.i * 0.3
		c.remada = ph
		a.grip = [0.09, 0.09]
		a.set_rig(paddle_rig(ph, k), 0.25)


## Fora da onda: saindo de pé, embolado no caldo e voltando.
func _fora(c: Cena, dt: float) -> void:
	var r := c.r
	var a := c.a
	var mar := s.mar
	var d := r.d
	var some := r.fora_t < 1.4 and r.mt > 3.4
	a.visible = not some
	c.board.visible = not some
	if some:
		return
	if r.modo == "volta":
		# termina em pé, perdendo velocidade no ombro da onda
		var z := r.z + r.mt * 1.2
		var y := mar.altura_em(r.x, z)
		r.x += d * maxf(3.0 - r.mt * 1.6, 0.0) * dt
		c.up = _vira(c.up, Vector3.UP, dt * 5.0)
		c.lean = lerpf(c.lean, 0.0, 1.0 - exp(-dt * 5.0))
		c.fw = _vira(c.fw, Vector3(d, 0, 0.35).normalized(), dt * 3.0)
		_basis(c, Vector3(r.x, y, z), 0.02 - 0.05 * smoothstep(1.0, 2.6, r.mt))
		if draw_anim:
			_stance(c)
		return
	if r.mt > 1.5 and draw_anim:
		# volta à tona ao lado da prancha, tira a água do rosto e fica boiando
		var tona := r.mt - 1.5
		var pz := r.z + 1.6
		var y := mar.altura_em(r.x, pz)
		a.transform = Transform3D(Basis(Vector3.UP, d * 0.7), Vector3(r.x, y - 0.75 * (1.0 - smoothstep(0.0, 0.4, tona)), pz))
		a.set_rig(Moves.boia(tona, -0.6, a.hip_h / 0.95), 0.3 if tona < 0.3 else 0.1)
		var by := mar.altura_em(r.x + d * 1.3, pz + 0.5)
		c.board.transform = c.board.transform.interpolate_with(Transform3D(Basis(Vector3.UP, d * 1.2) * Basis(Vector3.BACK, 0.05 * sin(r.mt * 2.0)), Vector3(r.x + d * 1.3, by + 0.03, pz + 0.5)), 0.08)
		return
	var yb := mar.altura_em(r.x, r.z + 1.0)
	var fundo := Vector3(r.x, yb - 0.3 - 0.4 * minf(r.mt, 1.0), r.z + 1.0)
	var cai_ := Transform3D(c.queda.basis * Basis(Vector3.RIGHT, r.mt * 2.6) * Basis(Vector3.UP, r.mt * 1.3), fundo)
	var solta := Transform3D(Basis.from_euler(Vector3(0.6, r.mt, 1.2 + sin(r.mt * 3.0) * 0.3)), fundo + Vector3(d * 1.2, 0.5 + 0.8 * sin(minf(r.mt * 2.6, PI)), 0.8))
	a.transform = c.queda.interpolate_with(cai_, smoothstep(0.0, 0.46, r.mt))
	c.board.transform = c.queda_b.interpolate_with(solta, smoothstep(0.0, 0.54, r.mt))
	if draw_anim:
		var m := r.mt
		a.set_rig({"hip": Vector3(0, 0.6, 0), "spine": Vector3(30 + 12 * sin(m * 5.0), 0, 0), "al": Vector3(120, 50, 0), "ar": Vector3(80, 70, 0), "el": 40.0, "er": 30.0, "tl": Vector3(50, 20, 0), "tr": Vector3(20, 20, 0), "kl": 60.0, "kr": 30.0}, 0.25)


## Leva uma direção até a outra sem depender do ângulo entre elas (opostas não têm eixo de giro).
static func _vira(de: Vector3, para: Vector3, k: float) -> Vector3:
	var a := de.normalized()
	if a.dot(para) < -0.92:
		a = (a + Vector3(a.z, 0.02, -a.x) * 0.3).normalized()
	var r := a.lerp(para, 1.0 - exp(-k))
	return r.normalized() if r.length() > 0.01 else para


func _basis(c: Cena, p: Vector3, lift: float) -> void:
	var z := (c.fw - c.up * c.fw.dot(c.up)).normalized()
	var b := Basis(c.up.cross(z).normalized(), c.up, z).orthonormalized()
	if c.r.modo in ["onda", "ar", "volta"]:
		# parede inclinada mais a inclinação da curva não podem somar um corpo deitado
		var q := c.lean
		for _k in 8:
			if c.r.modo != "onda" or (b * Basis(Vector3.BACK, -q * c.r.d)).y.y > 0.46:
				break
			q -= 0.16 * signf(q) if absf(q) > 0.16 else q
		b = b * Basis(Vector3(0, 0, 1), -q * c.r.d)
	c.board.transform = Transform3D(b, p + c.up * lift)
	c.a.transform = Transform3D(b, p + c.up * (lift + 0.05))


## Postura do surfista: base lateral, joelhos e tronco pela carga da curva, braço da frente mostrando o caminho.
## Ancoragem no convés. O tronco fica apoiado e os braços contornam
## as bordas, sem a rotação do corpo nem a pernada do nado livre.
static func paddle_rig(phase: float, k: float) -> Dictionary:
	var r := {"hip":Vector3(0,0.145,-0.22)*k, "rot":Vector3(85,0,0),
		"spine":Vector3(-18,0,6.0*sin(TAU*phase)), "head":Vector3(-37,0,0)}
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var h := "hl" if i == 0 else "hr"
		var f := "fl" if i == 0 else "fr"
		var u := TAU * (phase + i*0.5)
		var pull := sin(u)
		var reach := cos(u)
		var over := maxf(0.0,-pull)
		r[h] = Vector3(side*(0.305+0.10*over),0.015-0.32*pull,(0.29+0.46*reach)*k)
		r[h+"p"] = Vector3(side*0.80,0.32 + 0.80*over,-0.42)
		r[h+"f"] = Vector3(0.15*side,-0.6-0.42*pull,0.70+0.22*reach)
		r[h+"n"] = Vector3(0.0,-1.0,-0.35)
		r[f] = Vector3(0.09*side,0.10,-1.15)*k
		r[f+"p"] = Vector3(0.14,-0.86,side*0.12)
		r[f+"f"] = Vector3(0,-0.50,-1.0)
		r[f+"n"] = Vector3(0,1.0,-0.50)
	return r


## A remada termina com as palmas nos bordos. A perna de trás
## encurta antes da dianteira. O relógio é o da onda, sem atrasar
## o controle da prancha nem repetir a subida na volta de um aéreo.
static func pop_rig(phase: float, k: float, u: float, standing: Dictionary) -> Dictionary:
	if u >= 1.0:
		return standing
	var r := paddle_rig(phase,k)
	# Levantar primeiro o peito. A rotação lateral espera até que
	# a mão de trás esteja prestes a perder o apoio.
	var press := smoothstep(0.23,0.78,u)
	var turn := smoothstep(0.46,0.91,u)
	var rise := smoothstep(0.63,1.0,u)
	var hip := Vector3(0.0,0.145+0.34*press,-0.22+0.18*press)*k
	r.hip = hip.lerp(standing.hip,rise)
	r.rot = Vector3(85.0-30.0*press,0,0).lerp(standing.rot,turn)
	r.spine = (r.spine as Vector3).lerp(standing.spine,turn)
	r.head = (r.head as Vector3).lerp(standing.head,turn)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var h := "hl" if i == 0 else "hr"
		var f := "fl" if i == 0 else "fr"
		var plant := smoothstep(0.0,0.27,u)
		var release := smoothstep(0.49+0.015*i,0.82+0.025*i,u)
		var palm := Vector3(0.181*side,0.034,0.165*k)
		var arm: Vector3 = r[h]
		# Retirar a mão da água antes de atravessar a borda da prancha.
		arm.y = lerpf(arm.y,palm.y,smoothstep(0.0,0.16,u)) + 0.09*sin(PI*plant)
		arm.x = lerpf(arm.x,palm.x,smoothstep(0.11,0.27,u))
		arm.z = lerpf(arm.z,palm.z,plant)
		r[h] = arm.lerp(standing[h],release) + Vector3(side*0.16,0,0)*sin(PI*release)
		r[h+"p"] = (r[h+"p"] as Vector3).lerp(Vector3(side*0.86,0.08,-0.8),plant).lerp(standing[h+"p"],release)
		var fingers := (r[h+"f"] as Vector3).lerp(Vector3(side*0.10,0,1),plant)
		var end: Vector3 = standing[h+"f"]
		# Ao abrir os braços a mão traseira gira pela lateral, evitando
		# atravessar a prancha com os dedos ou inverter o punho.
		var angle := lerpf(atan2(fingers.x,fingers.z),atan2(end.x,end.z)-TAU*i,release)
		r[h+"f"] = Vector3(sin(angle),lerpf(fingers.y/Vector2(fingers.x,fingers.z).length(),end.y/Vector2(end.x,end.z).length(),release),cos(angle))
		r[h+"n"] = (r[h+"n"] as Vector3).lerp(Vector3.DOWN,plant)
		var step := smoothstep(0.38-0.075*i,0.78-0.14*i,u)
		var foot: Vector3 = r[f]
		var swing := sin(PI*step)
		foot = foot.lerp(standing[f],step) + Vector3(0.08*side,0.16,0)*swing*k
		r[f] = foot
		r[f+"p"] = (r[f+"p"] as Vector3).lerp(standing[f+"p"],smoothstep(0.24,0.61,u))
		var yaw := (standing[f+"f"] as Vector3).signed_angle_to(Vector3.BACK,Vector3.UP)
		var orientation := Basis(Vector3.UP,-yaw*step) * Basis(Vector3.RIGHT,2.678*(1.0-step))
		r[f+"f"] = orientation.z
		r[f+"n"] = -orientation.y
	return r


func _stance(c: Cena) -> void:
	var r := c.r
	var a := c.a
	var k := a.hip_h / 0.95
	# de frente para a parede ou de costas, conforme a base de cada um
	var goofy := r.i % 3 == 1
	var sg := -1.0 if goofy else 1.0
	var enc := r.perna
	if r.modo == "ar":
		enc = lerpf(0.35, 1.0, sin(PI * clampf(r.ar_t / r.ar_dur, 0.0, 1.0)))
	elif r.modo == "volta":
		enc = 0.15
	elif r.ride < 0.7:
		enc = maxf(enc, 1.0 - r.ride / 0.7)
	enc = clampf(enc + 0.35 * clampf((r.carga - 12.0) / 16.0, 0.0, 1.0) * float(r.modo == "onda"), 0.0, 1.0)
	var tz := c.torce            # + sobe, - desce
	var w := sin(t * 3.1 + r.i) * 0.025
	var peso: float = clampf((r.inp["dir"] as Vector2).x * r.d, -1.0, 1.0) if r.modo == "onda" else 0.0
	var alt := lerpf(0.76, 0.43, enc)
	var m := {}
	m["rot"] = Vector3(0, 78.0 * sg, 0)
	m["hip"] = Vector3(-0.03 * sg - 0.05 * absf(tz) * sg, alt + w * 0.4, 0.07 * peso - 0.04 * enc)
	m["spine"] = Vector3(lerpf(18, 40, enc), (-26.0 + 24.0 * tz * r.d * sg) * sg, 6.0 * peso)
	m["head"] = Vector3(-10, (-42.0 + 16.0 * tz * r.d * sg) * sg, 0)
	# braço da frente e de trás: abrem para equilibrar, sobem na curva, descem encolhidos
	var fr := Vector3(0.24 + 0.10 * tz * r.d * sg, lerpf(1.08, 0.70, enc) + w + 0.12 * absf(tz), lerpf(0.62, 0.56, enc))
	var tr := Vector3(-0.22 - 0.16 * tz * r.d * sg, lerpf(1.10, 0.78, enc) - w + 0.10 * absf(tz), -0.56)
	if r.modo == "onda" and (r.tubo > 0.0 or bool(r.inp["b"])):
		# no tubo: mão de trás na parede, a da frente baixa, apontando a saída
		var par := r.d            # lado da parede no eixo x da prancha
		fr = Vector3(0.10, 0.62, 0.70)
		tr = Vector3(0.62 * par, 0.66, -0.28)
	elif r.modo == "ar" and r.garra > 0.0:
		tr = Vector3(0.24 * sg, 0.10, -0.06)      # pegada na borda
		m["spine"] = Vector3(52, -10.0 * sg, 0)
	var pe_f := Vector3(0.02, 0.10, 0.40)
	var pe_t := Vector3(0.0, 0.10, -0.44)
	var f := "l" if not goofy else "r"
	var b := "r" if not goofy else "l"
	m["h" + f] = Vector3(fr.x * sg, fr.y, fr.z)
	m["h" + b] = Vector3(tr.x if r.tubo > 0.0 or bool(r.inp["b"]) else tr.x * sg, tr.y, tr.z)
	m["f" + f] = pe_f
	m["f" + b] = pe_t
	m["f" + f + "f"] = Vector3(0.9 * sg, 0, 0.45)
	m["f" + b + "f"] = Vector3(1.0 * sg, 0, 0.05)
	m["f" + f + "p"] = Vector3(0.9 * sg, 0.2, 0.6)
	m["f" + b + "p"] = Vector3(0.9 * sg, 0.2, -0.3)
	for n: String in ["hip", "hl", "hr"]:
		m[n] = (m[n] as Vector3) * k
	if r.modo == "volta":
		if c.reage >= 0.8:
			Reage.punho_no_ar(a, m, 0, r.mt, 0.15, 2.2, true)
			Reage.punho_no_ar(a, m, 1, r.mt, 0.15, 2.2, true)
		elif c.reage > 0.0:
			Reage.punho_no_ar(a, m, 1, r.mt, 0.2, 1.3)
		else:
			Reage.desanimo(m, r.mt)
	else:
		a.grip = [0.2, 0.2]
	if r.modo == "onda" and not goofy and r.ride < 0.7:
		# subida na prancha: palmas nas bordas, peito, pé de trás e pé da frente
		for q: String in STANCE:
			if not m.has(q):
				m[q] = STANCE[q]
		var u := r.ride / 0.7
		m = pop_rig(c.remada, k, u, m)
		var pega := 0.20 * smoothstep(0.55, 0.9, u)
		a.grip = [pega, pega]
	a.set_rig(m, 0.14)


# ------------------------------------------------------------------ câmera

## Quem a transmissão segue: você; enquanto você volta ao pico, o rival se ele estiver na onda.
func cam_alvo() -> Cena:
	var eu := cenas[0]
	if eu.r.modo in ["volta", "caldo"] and eu.r.mt > 2.8 and cenas[1].r.modo in ["onda", "ar", "entra", "senta"] and eu.r.fora_t > 0.0:
		return cenas[1]
	return eu


func _intro_cam(u: float) -> void:
	if s != null:
		s.seguir(Vector3(10, 0, s.mar.z_pico))
	var z := s.mar.z_pico if s != null else -150.0
	cam.to(Vector3(lerpf(46, 18, u), lerpf(8, 3.4, u), z + lerpf(44, 20, u)), Vector3(0, 1.2, z - 6.0), 42, 2.0)


func _tick_cam() -> void:
	var c := cam_alvo()
	var r := c.r
	var p := c.a.global_position
	var d := r.d
	var plano := "%d%s" % [r.i, "agua" if r.modo == "senta" else "onda"]
	var pos: Vector3
	var olha: Vector3
	var zoom := 44.0
	var vel := 3.6
	if r.modo == "senta":
		# por trás, de olho no horizonte: as séries chegam de frente
		pos = p + Vector3(-d * 2.2, 2.7, 7.4)
		olha = p + Vector3(d * 1.2, 1.0, -9.0)
		zoom = 50.0
		vel = 2.6
	elif r.modo == "entra":
		pos = p + Vector3(d * 7.6, 2.4, 9.0)
		olha = p + Vector3(d * 0.4, 0.8, -0.6)
	elif r.tubo > 0.25 and r.modo == "onda":
		pos = p + Vector3(d * 6.2, 0.7, 3.0)
		olha = p + Vector3(-d * 0.8, 0.8, 0)
		zoom = 50.0
		vel = 4.2
	else:
		pos = p + Vector3(d * 6.4, 2.0 + r.h * 0.3, 9.0)
		olha = p + Vector3(d * 0.7, 0.9, -0.6)
	pos.y = maxf(pos.y, s.mar.altura_em(pos.x, pos.z) + 0.8)
	cam.to(pos, olha, zoom, vel)
	if plano != ultimo_plano and (ultimo_plano == "" or plano[0] != ultimo_plano[0] or r.modo == "senta"):
		cam.cut(pos, olha, zoom)
	ultimo_plano = plano


func step(dt: float) -> void:
	if phase == "play" and s != null:
		_tick_cam()
	if phase == "fim":
		s.avancar(dt)
		for c in cenas:
			_place(c, dt)
	super.step(dt)


func _chase() -> Array:
	if phase == "intro" or cenas.is_empty():
		return []
	var c := cam_alvo()
	return [c.a.global_position, PI * 0.5 * c.r.d if c.r.na_onda() else PI, 4.8, 1.9]


# ------------------------------------------------------------------ placar

func _hud(h: Hud) -> void:
	if phase == "intro" or marks.is_empty():
		return
	var eu := riders[me]
	h.board("GERAL", standings())
	# bateria: você, relógio, rival
	var m := int(ceilf(rel))
	var falta := ""
	if best(me) >= best(rival):
		falta = "Você lidera por %s" % num(best(me) - best(rival)) if best(me) > 0.0 else "Valem as duas melhores ondas"
	else:
		var q := precisa(me, rival)
		falta = "Precisa de %s" % num(q) if q <= 10.0 else "Precisa de duas ondas"
	h.score(P(), people[rival], num(best(me)), num(best(rival)), "%d:%02d" % [m / 60, m % 60], falta)
	var qp: int = prio.get(me, -1)
	for lado in 2:
		var quem := me if lado == 0 else rival
		var cx := h.W * 0.5 + (-62.0 if lado == 0 else 62.0) - 0.0
		if qp == quem:
			h.slab(Rect2(cx + (-250 if lado == 0 else 90), 96, 160, 28), Hud.TEAL, 8)
			h.text(Vector2(cx + (-170 if lado == 0 else 170), 111), "PRIORIDADE", 18, Hud.NAVY, "texto_forte")
	_hud_cartao(h)
	if phase != "play" or soou and not eu.na_onda():
		return
	match eu.modo:
		"senta": _hud_espera(h, eu)
		"entra":
			var left := (Surfista.POP - eu.p) * 2.0
			h.ring(clampf(1.0 - left / 1.1, 0.0, 1.0), absf(eu.p - Surfista.POP) < 0.2 * ease_k(), "a", "Fica de pé")
			h.hint("{a} quando o anel fechar  ·  para a frente: drop na diagonal", h.H - 52, 24)
		"onda", "ar": _hud_onda(h, eu)
		_:
			h.hint("Voltando para o pico: %d s" % maxi(1, ceili(eu.fora_t)), h.H - 52, 24)
	if marks[me].size() > 0:
		var ondas: Array = marks[me]
		var y := h.H * 0.40
		var ord := ondas.duplicate()
		ord.sort()
		ord.reverse()
		for k in mini(ord.size(), 5):
			h.text(Vector2(h.W - 52, y + k * 30), num(float(ord[k])), 25 if k < 2 else 21, Hud.GOLD if k < 2 else Hud.DIM, "numero", 1, 5)


func _hud_cartao(h: Hud) -> void:
	if cartao.is_empty():
		return
	var u := float(cartao["t"])
	var w := 470.0
	var x := h.W * 0.5 - w * 0.5
	var y := 142.0
	var p: Dictionary = people[int(cartao["i"])]
	h.slab(Rect2(x, y, w, 92), Color(Hud.NAVY, 0.92), 14)
	h.flag(p["pais"], Rect2(x + 16, y + 12, 36, 26))
	h.text(Vector2(x + 62, y + 25), str(p["sobrenome"]), 23, Hud.WHITE, "texto_forte", -1, 0, 190)
	h.text(Vector2(x + 16, y + 68), str(cartao["txt"]), 19, Hud.DIM.lightened(0.3), "texto", -1, 0, 270)
	var l: Array = cartao["juizes"]
	var ord := l.duplicate()
	ord.sort()
	var alto_i := l.find(ord[4])
	var baixo_i := l.rfind(ord[0])
	for j in 5:
		if u < 0.25 + 0.22 * j:
			break
		var fora := j == alto_i or j == baixo_i
		var c := Vector2(x + 262 + j * 0.0, y + 24)
		c.x = x + 256 + j * 30.0
		h.text(c, num(float(l[j]), 1), 19, Hud.DIM if fora else Hud.WHITE, "numero")
		if fora and u > 1.5:
			h.draw_line(c + Vector2(-13, 0), c + Vector2(13, 0), Hud.CORAL, 2.0)
	if u > 1.5:
		h.text(Vector2(x + w - 20, y + 60), num(float(cartao["nota"])), 44, Hud.GOLD if float(cartao["nota"]) >= 6.5 else Hud.WHITE, "numero", 1)


## Mapa do mar visto de cima: cada linha é uma onda (grossa = grande), a seta marca o pico dela, a cruz o lugar de esperar.
func _hud_espera(h: Hud, eu: Surfista) -> void:
	var w := 330.0
	var ht := 236.0
	var o := Vector2(h.W - 48.0 - w, h.H - 60.0 - ht)
	h.slab(Rect2(o, Vector2(w, ht)), Color(Hud.NAVY, 0.80), 16)
	h.text(o + Vector2(16, 20), "LEITURA DO MAR", 18, Hud.DIM.lightened(0.3), "texto_forte", -1)
	var zq := s.mar.z_pico
	var perto := zq + 16.0
	var longe := zq - 125.0
	var px := func(x: float) -> float: return o.x + w * 0.5 + clampf(x / 46.0, -1.0, 1.0) * (w * 0.5 - 14.0)
	var py := func(z: float) -> float: return o.y + 36.0 + (ht - 50.0) * clampf((z - longe) / (perto - longe), 0.0, 1.0)
	# quem lê bem o mar enxerga o desenho da onda mais cedo
	var ve := lerpf(45.0, 120.0, clampf(dom(me, "onda") * 0.8 + 0.25 * Ctl.aid(Ctl.Aid.POSITION), 0.0, 1.0))
	var proxima: AguaMar.Onda = null
	for k in mini(s.mar.ondas.size(), 8):
		var q := s.mar.ondas[k]
		if q.zc < longe or q.zc > perto:
			continue
		var tam: float = s.tamanho(q)
		var y: float = py.call(q.zc)
		var visto := absf(zq - q.zc) < ve
		var tipo := Praia.tipo_de(q)
		var cor: Color = Hud.WHITE
		if visto:
			cor = {"abre": Hud.TEAL, "cava": Hud.GOLD, "secao": Hud.WHITE, "gorda": Hud.DIM, "fecha": Hud.CORAL}[tipo]
		h.draw_line(Vector2(o.x + 14, y), Vector2(o.x + w - 14, y), Color(cor, 0.85), clampf(tam * 2.4 - 1.0, 1.5, 8.0), true)
		if eu.passou.has(q.id):
			continue
		if visto:
			var c := Vector2(px.call(Praia.pico_de(q)), y - 9.0)
			h.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -8), c + Vector2(7, -8), c + Vector2(0, 3)]), cor)
			var dir_txt := c.x > o.x + w * 0.62
			h.text(c + Vector2(-14 if dir_txt else 14, -5), "%s m, %s" % [num(tam, 1), Praia.NOMES[tipo]], 17, Hud.WHITE, "texto_forte", 1 if dir_txt else -1, 4)
			if proxima == null and s.promessa(q) > 0.5:
				proxima = q
	for c in cenas:
		if c.r.modo == "senta":
			var pt := Vector2(px.call(c.r.x), py.call(c.r.z))
			h.draw_circle(pt, 7.0 if c.r.i == me else 5.5, Hud.GOLD if c.r.i == me else Hud.CORAL, true, -1, true)
	var dica_txt := "{dir} rema no pico  ·  {b} joelhinho"
	if proxima != null:
		var lx := Praia.pico_de(proxima) + eu.d * Praia.ENTRADA
		var lz: float = s.espera_z(proxima, lx)
		var pt := Vector2(px.call(lx), py.call(lz))
		h.draw_line(pt + Vector2(-8, 0), pt + Vector2(8, 0), Hud.TEAL, 3.0)
		h.draw_line(pt + Vector2(0, -8), pt + Vector2(0, 8), Hud.TEAL, 3.0)
		var eta := s.mar.quando(proxima, eu.x, -0.52) - s.mar.t
		var ruim := absf(lx - eu.x) > 6.0
		if preferencia(eu) == 2 and riders[rival].remo > 0.25 and eta < 3.0:
			dica_txt = "O rival rema com a prioridade: deixe passar"
		elif eta < 1.9:
			dica_txt = "Segure {a}: reme!" if not ruim else "Longe do pico"
			h.ring(clampf(1.0 - (eta - 1.0) / 1.0, 0.0, 1.0), eta < 1.75 and eta > 0.6, "a", "Reme na onda")
		else:
			dica_txt = ("Reme %s: o pico é ali  ·  " % ("{right}" if lx > eu.x else "{left}") if ruim else "No lugar certo  ·  ") + "onda em %d s" % ceili(eta)
	h.hint(dica_txt, h.H - 52, 25)
	if remando(eu):
		h.bar(Rect2(h.W * 0.5 - 130, h.H - 108, 260, 14), eu.remo, Hud.TEAL, Vector2(-1, -1), Vector2(-1, -1), "Remada")


func remando(r: Surfista) -> bool:
	return r.remo > 0.05


func _hud_onda(h: Hud, eu: Surfista) -> void:
	h.bar(Rect2(h.W * 0.5 - 300, h.H - 108, 270, 14), eu.bal, Hud.TEAL if eu.bal > 0.4 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Equilíbrio")
	h.bar(Rect2(h.W * 0.5 + 30, h.H - 108, 270, 14), (eu.v - 2.0) / 10.0, Hud.GOLD if eu.v > 7.0 else Hud.WHITE, Vector2(-1, -1), Vector2(-1, -1), "Velocidade")
	var txt := ""
	if eu.sai_t >= 0.0:
		txt = "Onda do rival: {up} e saia por cima"
	elif eu.modo == "ar":
		txt = "{left}{right} giram  ·  {b} segura a borda  ·  pernas encolhidas no pouso"
	elif eu.tubo > 0.0:
		txt = "Fundo demais: {dir} para a frente!" if eu.p > 1.4 else ("{b} freia e fica no tubo" if eu.p < 0.9 else "No ponto: segure a linha")
		var bx := Rect2(h.W * 0.5 - 150, h.H - 160, 300, 12)
		h.bar(bx, clampf((eu.p - 0.42) / 1.46, 0.0, 1.0), Hud.TEAL, Vector2(0.18, 0.72), Vector2(0.36, 0.66), "Saída  ·  fundo")
	elif eu.gap > 12.0:
		txt = "Ombro fraco: {down} e para trás, cutback até a espuma"
	elif eu.alto > 0.62 and eu.psi > 0.12:
		txt = "{a} bate no lábio  ·  {x} aéreo  ·  {a} para a frente: floater"
	elif eu.alto < 0.35:
		txt = "Na base: segure {a}, vire com {up} e solte para bombear"
	elif eu.gap < 5.0 and eu.mar.estado(eu.o, eu.x).cam > 1.7:
		txt = "Vai tubular: segure {b}"
	else:
		txt = "{up} sobe  ·  {down} desce  ·  para a frente acelera, para trás freia"
	h.hint(txt, h.H - 52, 24)
	for i in mini(eu.moves.size(), 7):
		var mv: Dictionary = eu.moves[-1 - i]
		h.text(Vector2(h.W - 60, h.H * 0.62 + i * 30), "%s  %s" % [mv["nome"], num(float(mv["nota"]), 1)], 23, Hud.WHITE if i > 0 else Hud.GOLD, "texto_forte", 1, 5)


func _bot(dt: float) -> void:
	var r := riders[me]
	r.pensa_e_joga(dt)
	Ctl.bot_dir = r.inp["dir"]
	Ctl.bot_btn = {"a": r.inp["a"], "b": r.inp["b"], "x": r.inp["x"]}


func rival_mark(_i: int) -> float:
	return 0.0
