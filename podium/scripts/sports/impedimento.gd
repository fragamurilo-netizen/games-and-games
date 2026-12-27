class_name Impedimento
## Impedimento no futebol de campo. Vale a posição no instante em que o companheiro toca a bola, e só há infração se quem
## estava adiantado é o primeiro do time a jogar. Lance claro para na hora. No ajustado o assistente deixa seguir, e o
## vídeo confere se sair gol.

const AJUSTADO := 0.42             # m: até aqui a olho nu não dá para garantir
const PERTO := 0.55                # m atrás da linha que ainda merecem conferência depois do gol
const DUR := 6.0                   # s de conferência


static func vale(s: TeamSport) -> bool:
	return s.kind == "futebol" and s.pitch == "campo" and bool(Save.opt("imped"))


## Linha de impedimento de quem ataca do lado dado, medida na direção do ataque: a mais avançada entre o penúltimo
## adversário, a bola e o meio do campo. Devolve [distância, penúltimo adversário].
static func linha(s: TeamSport, lado: int) -> Array:
	var d := s.dz(lado)
	var a := -INF
	var b := -INF
	var qa: Mover = null
	var qb: Mover = null
	for o: Mover in s.M[1 - lado]:
		if o.data.has("fora"):
			continue
		var z := _ponta(o) * d
		if z > a:
			b = a
			qb = qa
			a = z
			qa = o
		elif z > b:
			b = z
			qb = o
	var L := maxf(0.0, s.bp.z * d)
	return [maxf(L, b), qb if b >= L else null]


## Parte do corpo mais perto do gol: quem corre leva o tronco e o joelho à frente do quadril.
static func _ponta(m: Mover) -> float:
	return m.p.z + clampf(m.v.z * 0.035, -0.25, 0.25)


## Quantos metros m está adiante da linha (negativo: em condição).
static func margem(s: TeamSport, m: Mover, L: Array = []) -> float:
	var lado := int(m.data["s"])
	if L.is_empty():
		L = linha(s, lado)
	var z := _ponta(m) * s.dz(lado)
	return z - float(L[0]) if z > 0.0 else -99.0


## A bola acabou de sair de m: guarda quem do time dele estava adiantado.
static func marca(s: TeamSport, m: Mover) -> void:
	s.imp = {}
	if not vale(s) or s.st != "jogo":
		return
	if s.fixo > 0.0 and str(s.kick.get("tipo", "")) in ["lateral", "tiro", "escanteio"]:
		return
	var lado := int(m.data["s"])
	var L := linha(s, lado)
	var quem := {}
	for o: Mover in s.M[lado]:
		if o == m or o.data.has("fora"):
			continue
		var x := margem(s, o, L)
		if x > -PERTO:
			quem[o] = [x, o.p, o.a.position]
	s.imp = {"lado": lado, "L": float(L[0]) * s.dz(lado), "zaga": L[1], "quem": quem, "t": s.t, "rel": Replay.rec.clock if Replay.rec != null else -1.0}
	if L[1] != null:
		s.imp["zaga_p"] = (L[1] as Mover).p


## m jogou a bola. Devolve quem deve ser punido agora, ou vazio.
static func toca(s: TeamSport, m: Mover) -> void:
	var lado := int(m.data["s"])
	if not s.imp_rev.is_empty() and int(s.imp_rev["lado"]) != lado:
		s.imp_rev = {}
	var g := s.imp
	s.imp = {}
	if g.is_empty() or int(g["lado"]) != lado or not (g["quem"] as Dictionary).has(m):
		return
	var q: Array = g["quem"][m]
	var x := float(q[0])
	if x > AJUSTADO:
		s.imp_falta = {"m": m, "margem": x, "pos": q[1]}
		return
	var r := {"lado": lado, "m": m, "margem": x, "pos": q[1], "L": g["L"], "zaga": g.get("zaga"), "zaga_p": g.get("zaga_p", Vector3(0, 0, g["L"])), "t": s.t, "rel": g["rel"]}
	if Replay.rec != null and float(g["rel"]) >= 0.0:
		r["c"] = Replay.rec.cut(float(g["rel"]) - 0.35, float(g["rel"]) + 0.35)
	# de dois lances ajustados na mesma jogada fica o mais apertado para o lado do impedimento
	if s.imp_rev.is_empty() or x > float(s.imp_rev["margem"]):
		s.imp_rev = r


## Bandeira levantada: tiro livre indireto onde estava o jogador.
static func apita(s: TeamSport) -> void:
	var g := s.imp_falta
	s.imp_falta = {}
	var m: Mover = g["m"]
	var lado := int(m.data["s"])
	s._stat("impedimentos", lado)
	s.note("impedimento de %d por %.2f m" % [lado, float(g["margem"])])
	Sfx.play("apito")
	s.hud.pop("IMPEDIMENTO", Hud.CORAL if lado == 0 else Hud.TEAL)
	if s.juizes != null:
		s.juizes.bandeira(g["pos"])
	if lado == 0:
		Sfx.aww(0.35)
	m.a.feel("frustrado", 0.7, 2.0)
	s._restart(1 - lado, g["pos"], "falta")
	s.kick["indireto"] = true


# ------------------------------------------------------------------ vídeo depois do gol

## Depois do gol: há lance ajustado na jogada que o vídeo precise conferir?
static func pende(s: TeamSport, lado: int) -> bool:
	return not s.imp_rev.is_empty() and int(s.imp_rev["lado"]) == lado and s.t - float(s.imp_rev["t"]) < 16.0


static func comeca(s: TeamSport) -> void:
	s.st = "var"
	s.st_t = 0.0
	s.hud.say("VÍDEO", "Conferência de impedimento", Hud.WHITE, 1.4)
	Sfx.play("apito", 0.5)
	for m: Mover in s.all:
		m.go(m.p)
	if s.juizes != null:
		s.juizes.sinal("frente", 1.6)


static func passo(s: TeamSport) -> void:
	var r := s.imp_rev
	if s.st_t > 3.3 and not r.has("saiu"):
		r["saiu"] = true
		var x := float(r["margem"])
		var fora := x > 0.0
		var lado := int(r["lado"])
		var bom := fora == (lado == 1)
		s.hud.say("IMPEDIMENTO" if fora else "GOL CONFIRMADO", "%s cm %s" % [Sport.num(maxf(1.0, absf(x) * 100.0), 0), "adiantado" if fora else "em condição"],
			Hud.TEAL if bom else Hud.CORAL, 2.2)
		s.note("vídeo: %s por %.2f m" % ["impedido" if fora else "legal", absf(x)])
		s._stat("impedimentos" if fora else "conferidos", lado)
		if bom:
			s.cheer(0.9)
		else:
			Sfx.aww(0.8)
	if s.st_t < DUR:
		return
	_fecha(s)
	s.imp_rev = {}
	var lado := int(r["lado"])
	if float(r["margem"]) > 0.0:
		s.pts[lado] -= 1
		s.arte.tira_gol(lado)
		s.shot = {}
		s.st = "jogo"
		s._restart(1 - lado, r["pos"], "falta")
		s.kick["indireto"] = true
		if s.tm >= s.T_all and not s.golden:
			s.st = "jogo"                 # o tempo já tinha acabado: quem decide é _live
		return
	s.shot = {"s": lado}
	if s.pts[0] != s.pts[1] and (s.golden or s.tm >= s.T_all):
		s._end()
		return
	s._kickoff(1 - lado)
	s._volta_ao_lugar()


static func _fecha(s: TeamSport) -> void:
	var r := s.imp_rev
	if r.has("risco") and is_instance_valid(r["risco"]):
		(r["risco"] as Node3D).queue_free()
	if r.get("mostra", false) and Replay.rec != null:
		Replay.rec.restore()


## Imagem: a cena volta ao instante do passe, parada, vista de lado na altura da linha, e os riscos entram um de cada vez.
static func mostra(s: TeamSport) -> void:
	var r := s.imp_rev
	if s.st_t < 1.0 or r.is_empty():
		return
	var zl := float(r["L"])
	var p: Vector3 = r["pos"]
	var q: Vector3 = r["zaga_p"]
	if not r.has("mostra"):
		r["mostra"] = r.has("c") and Replay.usable(r["c"]) and Replay.rec != null
		if r["mostra"]:
			Replay.rec.begin(r["c"])
		var xs := maxf(p.x, q.x)
		var meio := (p.x + q.x) * 0.5
		var larg := absf(p.x - q.x)
		s.cam.cut(Vector3(minf(xs + 15.0 + larg * 0.25, s.HW + 5.5), 6.6, zl), Vector3(meio, 0.6, zl), clampf(17.0 + larg * 0.85, 20.0, 46.0))
		r["risco"] = _riscos(s, r)
	if r["mostra"]:
		Replay.rec.seek(r["c"], float(r["rel"]), 0.0, false)
	var n: Node3D = r["risco"]
	if is_instance_valid(n) and n.get_child_count() > 1:
		for i in 2:
			var u := smoothstep(0.0, 1.0, clampf((s.st_t - 1.5 - 0.7 * i) / 0.45, 0.0, 1.0))
			var c := n.get_child(i) as Node3D
			c.visible = u > 0.01
			c.scale = Vector3(maxf(u, 0.01), 1, 1)


static func _riscos(s: TeamSport, r: Dictionary) -> Node3D:
	var n := Node3D.new()
	s.add_child(n)
	var d := s.dz(int(r["lado"]))
	var L := float(r["L"])
	var a := L + float(r["margem"]) * d
	var fora := float(r["margem"]) > 0.0
	for q: Array in [[L, Color("#3fb4ff"), r["zaga_p"]], [a, Color("#ff5a4e") if fora else Color("#38e08a"), r["pos"]]]:
		var g := Node3D.new()
		n.add_child(g)
		g.visible = false
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(q[1], 0.92)
		m.no_depth_test = false
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var faixa := MeshInstance3D.new()
		var pl := PlaneMesh.new()
		pl.size = Vector2(s.HW * 2.0, 0.09)
		faixa.mesh = pl
		faixa.material_override = m
		faixa.position = Vector3(0, 0.045, q[0])
		faixa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(faixa)
		# prumo do corpo até o chão
		var prumo := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.035, 1.35, 0.035)
		prumo.mesh = bx
		prumo.material_override = m
		prumo.position = Vector3((q[2] as Vector3).x, 0.70, q[0])
		prumo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(prumo)
	return n
