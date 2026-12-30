extends Sport
## Tiro esportivo de carabina e pistola. Um só corpo de atirador (Marksman) para todos e um só programa de provas:
##  10 m (pistola e carabina de ar), equipes mistas, 50 m três posições (vento e bandeirolas), 25 m tiro rápido (cinco
##  alvos em 8, 6 e 4 s) e 25 m pistola feminina (precisão e alvos que ficam verdes por 3 s).
## A prova é uma fila de blocos: ensaio, classificação, final em série e tiros de eliminação, nos tempos e nos cortes da
## ISSF (edição 2026), encurtados conforme a duração escolhida. Cada atirador segue no seu ritmo dentro do bloco.
## Ninguém tem nota sorteada: rivais miram, respiram, apertam o gatilho e leem o vento com o mesmo modelo do jogador.

## Alvo: distância (m), passo dos anéis, raio do 10, dispersão da arma e clique da mira (mm), raio da face (m)
const TG := {
	"pistola": {"d": 10.0, "step": 8.0, "r10": 8.0, "disp": 0.6, "click": 1.6, "R": 0.0778},
	"carabina": {"d": 10.0, "step": 2.5, "r10": 2.5, "disp": 0.25, "click": 0.5, "R": 0.0228},
	"carabina50": {"d": 50.0, "step": 8.0, "r10": 8.0, "disp": 1.7, "click": 1.6, "R": 0.0772},
	"rapido": {"d": 25.0, "step": 40.0, "r10": 52.8, "disp": 6.0, "click": 8.0, "R": 0.25},
	"precisao25": {"d": 25.0, "step": 25.0, "r10": 27.8, "disp": 6.0, "click": 5.0, "R": 0.25},
}
const POSE_NAME := {"joelho": "AJOELHADO", "deitado": "DEITADO", "em_pe": "EM PÉ", "pistola": "EM PÉ", "carabina": "EM PÉ"}
const DRIFT := 5.5                 # mm de desvio a 50 m por m/s de vento de lado
const X0 := ShootRange.X0
const BAY := 0.75                  # distância entre os cinco alvos do tiro rápido
const HOLD_T := 50.0               # tempo oficial por tiro

var tipo := "pistola"              # pistola, carabina, tp50, rapido, pist25
var team_ev := false
var tkey := "pistola"              # alvo em uso (TG)
var S: Array = []                  # atiradores: ver _shooter()
var mine := {}
var unit := {}                     # por competidor: {alive, sum, out}
var blocks: Array = []
var bi := -1
var B := {}                        # bloco em andamento
var st := "espera"                 # espera, mira, voo, aguarda (o meu)
var st_t := 0.0
var bt := 0.0                      # tempo do bloco
var fase := "ENSAIO"
var final_on := false
var tie: Array = []                # competidores em desempate
var out: Array = []                # eliminados, na ordem em que saíram
var last_score := 0.0
var last_hit := Vector2.ZERO
var pend := false
var ff := 1                        # passos por quadro (os outros terminam depressa quando eu já atirei)
var place := {}                    # montagem do estande
var posts := 10
var tela: Array = []
var ecg: PackedFloat32Array = PackedFloat32Array()
var bot_b: Marksman.Brain
var easing := false
var bot_a := false
var low_t := 0.0
var wind := Vector2.ZERO           # m/s no mundo (x ao longo do tiro, y para a direita de quem atira)
var wbase := Vector2.ZERO
var wph: Array = []
var swt := 0.0
var trace: PackedVector2Array = PackedVector2Array()     # mira do último tiro, para estudar
var trace_hit := Vector2.ZERO
var hint_txt := ""
# tiro rápido
var Q := {}                        # série: {t, T, green, k, group, phase}
var group := 0


# ------------------------------------------------------------------ montagem

func _casting() -> Array:
	team_ev = bool(ev["p"].get("eq", false))
	var o: Array = []
	for p: Dictionary in people:
		o.append([p, str(ev["kit"])])
		if team_ev:
			var q: Dictionary = Roster.mates(p, 1, "tecnico", ["f" if str(p["sexo"]) == "m" else "m"])[0]
			o.append([q, str(ev["kit"])])
	return o


func _setup() -> void:
	cam.locked = true
	tipo = str(ev["p"]["tipo"])
	tkey = {"tp50": "carabina50", "pist25": "precisao25"}.get(tipo, tipo)
	hype_base = 0.10
	swt = rng.randf() * 100.0
	ecg.resize(90)
	var n := ath.size()
	posts = n if tipo != "rapido" else 5
	var R := float(TG[tkey]["R"])
	var title := str(ev["prova"]).to_upper()
	if tipo in ["pistola", "carabina"]:
		place = ShootRange.indoor(self, n, tipo, R, title)
	elif tipo == "tp50":
		place = ShootRange.outdoor(self, n, "carabina50", R, title, 50.0, 1, 1.6, true)
	elif tipo == "rapido":
		place = ShootRange.outdoor(self, posts, "rapido", R, title, 25.0, 5, 4.3, false)
	else:
		place = ShootRange.outdoor(self, n, "rapido", R, title, 25.0, 1, 1.6, false)
	tela = place["tela"]
	wbase = Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(0.5, 1.5) * (1.0 if rng.randf() < 0.5 else -1.0)) * (1.0 if tipo == "tp50" else 0.0)
	for k in 6:
		wph.append(rng.randf() * TAU)
	for i in people.size():
		unit[i] = {"alive": true, "sum": 0.0, "dec": 0.0, "shots": 0}
	var casts := _casting()
	for j in n:
		S.append(_shooter(j, casts[j][0]))
	mine = S[me * (2 if team_ev else 1)]
	bot_b = Marksman.Brain.new(mine["m"], Mente.new(mine["p"], 2, rng.seed))
	_seat(range(n))
	for s: Dictionary in S:
		s["m"].up = 0.0
		_rig(s)
	if OS.has_environment("RASTRO"):
		for s: Dictionary in S:
			print("  %s forca %.2f nível %.2f firmeza %.2f %s" % [people[s["i"]]["pais"], float(s["p"]["forca"]), (s["R"] as Mente).level, (s["m"] as Marksman).steady, (s["R"] as Mente).label])
	if OS.has_environment("TIRO_CAL"):
		_calibra()


func _shooter(j: int, p: Dictionary) -> Dictionary:
	var i := j / 2 if team_ev else j
	var R := Mente.new(p, dif if i != me else 1, rng.seed)
	var k := str({"tp50": "joelho", "rapido": "pistola", "pist25": "pistola"}.get(tipo, tipo))
	var m := Marksman.new(k, p, R, rng)
	var g := Gear.gun("pistola" if k == "pistola" else "carabina", Person.col(str(people[i]["pais"]), 0))
	ath[j].add_child(g)
	Protecao.tiro(ath[j], false, Person.col(str(people[i]["pais"]), 0))
	var stp := float(TG[tkey]["step"])
	var z := Vector2(rng.randfn(0.0, 0.8), rng.randfn(0.0, 0.8)).limit_length(1.7) * stp
	var s := {"i": i, "j": j, "p": p, "a": ath[j], "gun": g, "m": m, "R": R, "B": Marksman.Brain.new(m, R), "slot": j, "zero": z, "clk": Vector2.ZERO, "know": Vector2.ZERO,
		"st": "fim", "t": 0.0, "n": 0, "left": {}, "sc": 0.0, "hits": [], "dots": [], "rec": 0.0, "wread": 1.0, "hit_n": 0, "lay": 0.0, "ser": [], "warm": false}
	if i == me and j == me * (2 if team_ev else 1):
		m.ease = Sport.ease_k()
		m.plan = game_plan
	return s


## Lugar de cada um na linha de tiro. No tiro rápido, a linha tem cinco vagas e os grupos se alternam.
func _seat(order: Array) -> void:
	var ps: Array = place["postos"]
	if tipo == "rapido":
		return
	# quem está na prova ocupa o meio da linha, com o jogador perto do centro
	var line: Array = order.duplicate()
	var mj := int(mine["j"])
	if mj in line and not team_ev:
		line.erase(mj)
		line.insert(line.size() / 2, mj)
	elif mj in line:
		var ot := mj + 1 if mj % 2 == 0 else mj - 1
		line.erase(mj)
		line.erase(ot)
		var mid := (line.size() / 4) * 2
		line.insert(mid, mj)
		line.insert(mid + 1, ot)
	var off := (ps.size() - line.size()) / 2
	for k in line.size():
		var s: Dictionary = S[line[k]]
		s["slot"] = off + k
		var a: Athlete = s["a"]
		a.position = ps[off + k]["p"]
		a.visible = true
	_plates()


## Nome e país nas placas dos postos.
func _plates() -> void:
	var ps: Array = place["postos"]
	for k in ps.size():
		var who := {}
		for s: Dictionary in S:
			if int(s["slot"]) == k and bool(unit[s["i"]]["alive"]) and (tipo != "rapido" or _in_group(s)):
				who = s
		var d: Dictionary = ps[k]
		if not d.has("l1"):
			var l1 := Stage.label(self, "", (d["mon"] as Transform3D).origin, 0.085, Color("#9fe8ff"))
			l1.basis = (d["mon"] as Transform3D).basis
			var l2 := Stage.label(self, "", (d["placa"] as Transform3D).origin, 0.17, Color.WHITE)
			l2.basis = (d["placa"] as Transform3D).basis
			l2.double_sided = false
			d["l1"] = l1
			d["l2"] = l2
		(d["l2"] as Label3D).text = "" if who.is_empty() else char(65 + k) + "  " + str(people[who["i"]]["pais"])
		(d["l1"] as Label3D).text = ""


# ------------------------------------------------------------------ poses

## Pose de tiro. `up` do Marksman leva a arma da espera ao alvo; rec é o recuo.
func _rig(s: Dictionary) -> void:
	if not draw_anim and not Cast.stub:
		return
	var a: Athlete = s["a"]
	var g: Node3D = s["gun"]
	var m: Marksman = s["m"]
	var dr := smoothstep(0.0, 1.0, m.up)
	var rc := float(s["rec"])
	var h := a.hip_h / 0.95
	# o cano mostra de verdade para onde a mira vai (exagerado, senão não se vê)
	var o := m.off() * (0.004 if m.kind == "pistola" else 0.010) if m.up > 0.9 else Vector2.ZERO
	o = o.limit_length(0.05)
	match m.kind:
		"pistola":
			a.rotation.y = PI
			var low := 0.30 if tipo in ["rapido", "pist25"] and not Q.is_empty() else 0.52
			var hr := Vector3(-0.72 * h, (1.44 - low * (1.0 - dr) + o.y) * h, 0.08 - o.x)
			a.set_rig({"hip": Vector3(0, a.hip_h * 0.985, 0), "spine": Vector3(0, -8, -4), "head": Vector3(0, -66, 0), "fl": Vector3(0.17, 0.085, 0), "fr": Vector3(-0.17, 0.085, 0.03), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.4, 0, 1),
				"hr": hr, "hrp": Vector3(0, -1, 0), "hrf": Vector3(-1, -0.2, 0), "hrn": Vector3(0, -0.3, 1), "hl": Vector3(0.21, 0.93 * h, 0.1), "hlp": Vector3(1, 0, -0.5), "hlf": Vector3(-0.2, -0.8, 0.4), "hln": Vector3(-1, 0, 0)}, 0.25)
			a.grip = [0.4, 1.0]
			var d := Vector3(-1, -low * 1.45 * (1.0 - dr) + rc * 0.10, 0).normalized()
			var zb := Basis(Vector3.UP.cross(d).normalized(), d.cross(Vector3.UP.cross(d).normalized()), d)
			g.transform = Transform3D(zb * Basis(Vector3.RIGHT, -rc * 0.18), hr)
		"em_pe", "carabina":
			# de lado para o alvo: quadril à frente, tronco para trás e o cotovelo de apoio no quadril
			a.rotation.y = PI / 2
			var px := -0.55 * (1.0 - dr) + o.y
			var org := Vector3(-0.13 - o.x, 1.39 * h, 0.17)
			var f := Vector3(0, sin(px), cos(px))
			g.transform = Transform3D(Basis(Vector3.RIGHT, -px), org + f * (-0.03 * rc))
			var x := g.transform
			var twist := 30.0
			a.set_rig({"hip": Vector3(0.0, a.hip_h * 0.985, 0.05 * dr), "rot": Vector3(0, -twist, 0), "spine": Vector3(-6 * dr, 0, 6 * dr), "head": Vector3(8, twist, 10), "fl": Vector3(0.12, 0.085, 0.24), "fr": Vector3(-0.16, 0.085, -0.16), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.6, 0, 1),
				"hl": x * Vector3(0.0, -0.045, 0.27), "hlp": Vector3(0.2, -1, -0.3), "hlf": Vector3(-0.3, 0.2, 1), "hln": Vector3(0, 1, 0), "hr": x * Vector3(-0.01, -0.03, -0.05), "hrp": Vector3(-1, -0.5, -0.2), "hrf": Vector3(0.4, 0.2, 1), "hrn": Vector3(1, 0.3, 0)}, 0.2)
			a.grip = [0.5, 0.8]
		"joelho":
			# sentado no calcanhar direito, cotovelo esquerdo no joelho esquerdo, bandoleira no braço
			a.rotation.y = PI / 2
			var px := -0.42 * (1.0 - dr) + o.y
			var org := Vector3(-0.10 - o.x, 0.95 * h, 0.13)
			var f := Vector3(0, sin(px), cos(px))
			g.transform = Transform3D(Basis(Vector3.RIGHT, -px), org + f * (-0.03 * rc))
			var x := g.transform
			a.set_rig({"hip": Vector3(-0.02, 0.33 * h, -0.20), "rot": Vector3(4, -34, 0), "spine": Vector3(16, 6, 2), "head": Vector3(2, 28, 9),
				"fl": Vector3(0.13, 0.085, 0.34 * h), "flp": Vector3(0.25, 1, 0.5), "flf": Vector3(0.05, 0, 1), "fr": Vector3(-0.17, 0.13, -0.34), "frp": Vector3(-0.75, -0.55, 1.0), "frf": Vector3(-0.1, -0.9, 0.35),
				"hl": x * Vector3(0.0, -0.045, 0.32), "hlp": Vector3(0.25, -1, 0.1), "hlf": Vector3(-0.3, 0.2, 1), "hln": Vector3(0, 1, 0), "hr": x * Vector3(-0.01, -0.03, -0.05), "hrp": Vector3(-1, -0.55, -0.1), "hrf": Vector3(0.4, 0.2, 1), "hrn": Vector3(1, 0.3, 0)}, 0.35)
			a.grip = [0.5, 0.8]
		"deitado":
			# de bruços no colchonete, corpo um pouco aberto, os dois cotovelos no chão
			a.rotation.y = PI / 2
			var px := -0.10 * (1.0 - dr) + o.y
			var org := Vector3(-0.07 - o.x, 0.335 * h, 0.26)
			var f := Vector3(0, sin(px), cos(px))
			g.transform = Transform3D(Basis(Vector3.RIGHT, -px), org + f * (-0.02 * rc))
			var x := g.transform
			a.set_rig({"hip": Vector3(0.10, 0.125, -0.62 * h), "rot": Vector3(80, 10, 0), "spine": Vector3(-26, 0, 0), "head": Vector3(-46, -8, 6),
				"fl": Vector3(0.36, 0.09, -1.46 * h), "flp": Vector3(0.4, -1, 0.1), "flf": Vector3(0.5, -0.25, -1), "fr": Vector3(-0.08, 0.09, -1.42 * h), "frp": Vector3(-0.4, -1, 0.1), "frf": Vector3(-0.5, -0.25, -1),
				"hl": x * Vector3(0.0, -0.045, 0.34), "hlp": Vector3(0.45, -1, 0.1), "hlf": Vector3(-0.3, 0.2, 1), "hln": Vector3(0, 1, 0), "hr": x * Vector3(-0.01, -0.03, -0.05), "hrp": Vector3(-0.8, -1, 0.0), "hrf": Vector3(0.4, 0.2, 1), "hrn": Vector3(1, 0.3, 0)}, 0.45)
			a.grip = [0.5, 0.8]


# ------------------------------------------------------------------ programa da prova

func _intro_cam(u: float) -> void:
	cam.tele = 1.0
	var p := A(int(mine.get("j", me))).position
	cam.to(p + Vector3(lerpf(-6.5, -4.2, u), lerpf(3.4, 2.4, u), lerpf(7.5, 4.6, u)), p + Vector3(3.5, 1.2, -1.5), 46, 3.0)


## Fila de blocos: k tipo, n tiros, to = quantos ficam depois do bloco (0 = ninguém sai).
func _program() -> void:
	var d := clampi(int(Save.opt("dur")), 0, 2)
	var N := people.size()
	var F := 4 if team_ev else mini(8, N)
	blocks = []
	match tipo:
		"pistola", "carabina":
			blocks.append({"k": "tiros", "f": "ENSAIO", "n": [2, 3, 5][d], "ens": true})
			if d > 0:
				blocks.append({"k": "tiros", "f": "CLASSIFICAÇÃO", "n": ([4, 4, 8] if team_ev else [5, 5, 10])[d], "to": F})
			blocks.append({"k": "tiros", "f": "FINAL", "n": ([3, 3, 5] if team_ev else [3, 3, 5])[d], "ini": true, "to": F if d == 0 else 0})
			if d == 2:
				blocks.append({"k": "tiros", "f": "FINAL", "n": 5})
				if team_ev:
					blocks.append({"k": "tiros", "f": "FINAL", "n": 5})
			var per := 3 if team_ev and d == 2 else (1 if d == 0 else 2)
			for left in range(F - 1, 0, -1):
				for q in per:
					blocks.append({"k": "tiros", "f": "ELIMINAÇÃO", "n": 1, "to": left if q == per - 1 else 0})
		"tp50":
			blocks.append({"k": "tiros", "f": "ENSAIO", "n": [2, 3, 4][d], "ens": true, "pos": ["joelho"]})
			if d > 0:
				var e := [0, 2, 4][d] as int
				blocks.append({"k": "tiros", "f": "CLASSIFICAÇÃO", "n": e * 2, "each": e, "pos": ["joelho", "deitado"]})
				blocks.append({"k": "tiros", "f": "CLASSIFICAÇÃO", "n": e, "pos": ["em_pe"], "to": F})
			var g := [2, 3, 5][d] as int
			# desde 2026, ajoelhado e deitado dividem um só relógio e o atleta escolhe quando trocar
			blocks.append({"k": "tiros", "f": "FINAL", "n": g * 2, "each": g, "pos": ["joelho", "deitado"], "ini": true, "to": F if d == 0 else 0})
			blocks.append({"k": "tiros", "f": "FINAL", "n": [2, 3, 5][d], "pos": ["em_pe"], "to": F - 2 if d < 2 else 0})
			if d == 2:
				blocks.append({"k": "tiros", "f": "FINAL", "n": 5, "pos": ["em_pe"], "to": F - 2})
			for left in range(F - 3, 0, -1):
				blocks.append({"k": "tiros", "f": "ELIMINAÇÃO", "n": 1, "pos": ["em_pe"], "to": left})
		"rapido":
			blocks.append({"k": "rapido", "f": "ENSAIO", "T": 8.0, "ens": true})
			if d > 0:
				for q in (1 if d == 1 else 2):
					for T: float in [8.0, 6.0, 4.0]:
						blocks.append({"k": "rapido", "f": "CLASSIFICAÇÃO", "T": T, "to": F if T < 5.0 and q == (0 if d == 1 else 1) else 0})
			var lead := [1, 2, 3][d] as int
			for q in lead:
				blocks.append({"k": "rapido", "f": "FINAL", "T": 4.0, "ini": q == 0, "to": F - 2 if q == lead - 1 else 0, "pt": 9.7})
			for left in range(F - 3, 0, -1):
				blocks.append({"k": "rapido", "f": "ELIMINAÇÃO", "T": 4.0, "to": left, "pt": 9.7})
		"pist25":
			blocks.append({"k": "tiros", "f": "ENSAIO", "n": [2, 3, 5][d], "ens": true, "alvo": "precisao25"})
			if d > 0:
				blocks.append({"k": "tiros", "f": "PRECISÃO", "n": [0, 5, 10][d], "alvo": "precisao25"})
				blocks.append({"k": "duelo", "f": "RÁPIDA", "T": 3.0, "to": F})
			var ld := [1, 2, 4][d] as int
			for q in ld:
				blocks.append({"k": "duelo", "f": "FINAL", "T": 3.0, "ini": q == 0, "to": F - 1 if q == ld - 1 else 0, "pt": 10.2})
			for left in range(F - 2, 0, -1):
				blocks.append({"k": "duelo", "f": "ELIMINAÇÃO", "T": 3.0, "to": left, "pt": 10.2})


## No programa completo (Percurso) a classificação e a final são provas separadas: cada uma roda só os seus blocos.
func _fase() -> void:
	var f: Dictionary = ev.get("fase", {})
	if f.is_empty():
		return
	if bool(f.get("final", false)):
		blocks = blocks.filter(func(b: Dictionary) -> bool: return str(b["f"]) in ["ENSAIO", "FINAL", "ELIMINAÇÃO"])
		return
	so_marca = true
	blocks = blocks.filter(func(b: Dictionary) -> bool: return not str(b["f"]) in ["FINAL", "ELIMINAÇÃO"])
	for b: Dictionary in blocks:
		b.erase("to")


var so_marca := false              # bateria de classificação: vale a soma, ninguém é cortado aqui


func _play() -> void:
	cam.tele = 1.0
	_program()
	_fase()
	bi = -1
	_screens()
	_next_block()


func _alive_n() -> int:
	var c := 0
	for i: int in unit:
		c += 1 if unit[i]["alive"] else 0
	return c


func _shooting(s: Dictionary) -> bool:
	return bool(unit[s["i"]]["alive"]) and (tie.is_empty() or int(s["i"]) in tie)


func _next_block() -> void:
	if phase != "play":
		return
	bi += 1
	if bi >= blocks.size():
		_end()
		return
	B = blocks[bi]
	_open_block()


func _open_block() -> void:
	bt = 0.0
	ff = 1
	var f := str(B["f"])
	var was := fase
	fase = f
	tkey = str(B.get("alvo", {"tp50": "carabina50", "pist25": "rapido"}.get(tipo, tipo)))
	if bool(B.get("ini", false)) and tie.is_empty():
		# a final começa do zero
		final_on = true
		for i: int in unit:
			if unit[i]["alive"]:
				unit[i]["sum"] = 0.0
				unit[i]["dec"] = 0.0
				unit[i]["shots"] = 0
		for s: Dictionary in S:
			s["ser"] = []
		_screens()
	if tie.is_empty() and was != f:
		match f:
			"ENSAIO": hud.say("ENSAIO", "Os tiros não valem: ache o grupo e regule a mira", Hud.TEAL, 2.4)
			"CLASSIFICAÇÃO", "PRECISÃO": hud.say(f, ("Os %d melhores vão à final" % (4 if team_ev else 8)) if not so_marca else str(ev["fase"].get("regra", "")), Hud.GOLD, 2.2)
			"RÁPIDA": hud.say("SÉRIE RÁPIDA", "Alvo verde por 3 segundos, um tiro por vez", Hud.GOLD, 2.2)
			"FINAL": hud.say("FINAL", _final_txt(), Hud.GOLD, 2.6)
			"ELIMINAÇÃO": hud.say("ELIMINAÇÃO", "Daqui em diante sai sempre o último", Hud.CORAL, 2.0)
	if B["k"] == "tiros":
		_open_shots()
	else:
		_open_rapid()
	note("bloco %s %s" % [f, str(B)])


func _final_txt() -> String:
	match tipo:
		"rapido": return "Cinco tiros em 4 s · só conta quem acerta 9,7 ou mais"
		"pist25": return "Cinco tiros por série · só conta 10,2 ou mais"
		"tp50": return "Ajoelhado e deitado no mesmo relógio, depois em pé"
	return "Quatro duplas, os dois atiram" if team_ev else "Oito finalistas, todos do zero"


func _open_shots() -> void:
	var ps: Array = B.get("pos", [])
	for s: Dictionary in S:
		if not _shooting(s):
			s["st"] = "fim"
			continue
		s["n"] = int(B["n"])
		s["left"] = {}
		for q: String in ps:
			(s["left"] as Dictionary)[q] = int(B.get("each", B["n"]))
		if not ps.is_empty():
			var first := str(ps[0])
			if ps.size() > 1 and s != mine and (s["R"] as Mente).trait_of("risco") > 0.75:
				first = str(ps[1])          # há quem prefira abrir deitado, com a pulsação baixa
			_pose(s, first)
		s["st"] = "pausa"
		s["t"] = (s["R"] as Mente).rng.randf_range(0.6, 2.2) if s != mine else 1.0
	st = "espera"
	st_t = 0.0


func _pose(s: Dictionary, k: String) -> void:
	var m: Marksman = s["m"]
	if m.kind != k:
		m.pose(k)
		if s == mine:
			hud.pop(str(POSE_NAME.get(k, "")), Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.30), 1.2)


## Quanto aperta: distância do corte, o que falta e o tamanho do tiro.
func _stress(s: Dictionary) -> float:
	if bool(B.get("ens", false)):
		return 0.05
	var i := int(s["i"])
	var line := INF
	var cut := int(B.get("to", 0))
	if cut <= 0:
		cut = 8 if not final_on else maxi(1, _alive_n() - 1)
	var o := _order()
	for k in o.size():
		if k == mini(cut, o.size() - 1) and int(o[k]) != i:
			line = float(unit[o[k]]["sum"])
		elif int(o[k]) == i and k >= cut:
			line = float(unit[o[maxi(0, cut - 1)]]["sum"])
	var diff := 0.0 if line == INF else float(unit[i]["sum"]) - line
	var left := 1.0 - float(bi) / maxf(1.0, blocks.size() - 1)
	return clampf(0.12 + Mente.pressure(diff * (0.8 if _hits_mode() else 1.0), left, _alive_n() <= 3 or not tie.is_empty()) * (0.95 if final_on else 0.6), 0.0, 1.0)


func _hits_mode() -> bool:
	return B.has("pt")


# ------------------------------------------------------------------ laço

func _tick(dt: float) -> void:
	st_t += dt
	var steps := ff
	for k in steps:
		_step(dt, k == steps - 1)
		if phase != "play":
			break
	_cams()


func _step(dt: float, last: bool) -> void:
	bt += dt
	swt += dt
	_wind_step()
	var busy := false
	if B.is_empty():
		return
	if B["k"] == "tiros":
		for s: Dictionary in S:
			if s["st"] != "fim":
				_run_shots(s, dt)
				busy = busy or s["st"] != "fim"
			elif _shooting(s):
				(s["m"] as Marksman).tick(dt, Vector2.ZERO, false, 0, false)
		if bt > float(int(B["n"])) * HOLD_T:
			for s: Dictionary in S:
				while s["st"] != "fim":
					if s == mine:
						hud.pop("TEMPO!", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.4), 1.4)
					_record(s, Vector2(400, 400), 0.0)
			busy = false
	elif not Q.is_empty():
		busy = _run_rapid(dt)
	else:
		busy = false
	if last:
		for s: Dictionary in S:
			s["rec"] = maxf(0.0, float(s["rec"]) - dt * 4.0)
			if _shooting(s) and (s["a"] as Athlete).visible and (tipo != "rapido" or _in_group(s)):
				_rig(s)
	if not busy and not bool(B.get("done", false)):
		B["done"] = true
		ff = 1
		after(0.9 if unit[me]["alive"] else 0.05, _close_block)
	# quem já terminou espera pouco: os outros aceleram
	if B.get("done", false):
		return
	if not bool(unit[me]["alive"]):
		ff = 24
	elif B["k"] == "tiros" and mine["st"] == "fim" and st_t > 1.4:
		ff = 5


func _wind_step() -> void:
	if tipo != "tp50":
		return
	var g := Vector2(sin(swt * 0.23 + float(wph[0])) + 0.5 * sin(swt * 0.61 + float(wph[1])), sin(swt * 0.19 + float(wph[2])) + 0.55 * sin(swt * 0.47 + float(wph[3])) + 0.3 * sin(swt * 1.3 + float(wph[4])))
	wind = wbase * (0.7 + 0.5 * sin(swt * 0.071 + float(wph[5]))) + g * 0.55
	if ff == 1:
		for f: Node3D in place["flags"]:
			PropsPrecisao.wind_flag_set(f, wind * 1.6, swt)


## Quanto o vento empurra o tiro agora, em mm no alvo.
func _drift() -> Vector2:
	return Vector2(wind.y * DRIFT, -wind.x * 0.6)


func _dist() -> float:
	return float(TG[tkey]["d"])


static func score_mm(r: float, k: String) -> float:
	var g: Dictionary = TG[k]
	var r10 := float(g["r10"])
	var v := 11.0 - r / r10 if r <= r10 else 10.0 - (r - r10) / float(g["step"])
	v = floorf(minf(v, 10.9) * 10.0 + 0.0001) / 10.0
	return v if v >= (5.0 if k == "rapido" else 1.0) else 0.0


## Um atirador dentro de um bloco de tiros livres.
func _run_shots(s: Dictionary, dt: float) -> void:
	var m: Marksman = s["m"]
	var b: Marksman.Brain = s["B"]
	s["t"] = float(s["t"]) - dt
	match str(s["st"]):
		"pausa":
			m.tick(dt, Vector2.ZERO, false, 0, false)
			if s == mine and _free_choice() and Ctl.hit("l"):
				_swap_pose(s)
				return
			if float(s["t"]) <= 0.0:
				_begin(s)
		"troca":
			m.tick(dt, Vector2.ZERO, false, 0, false)
			if float(s["t"]) <= 0.0:
				s["st"] = "pausa"
				s["t"] = 0.6
		"tiro":
			if s == mine:
				_my_hand(dt)
			else:
				var rush := clampf((bt - float(int(B["n"])) * HOLD_T + 14.0) / 10.0, 0.0, 1.0)
				# o vento muda enquanto ele segura: reavalia de vez em quando
				if tipo == "tp50" and int(bt * 60.0) % 40 == 0:
					b.err = b.err.lerp(_aim_for(s), 0.6)
				b.step(dt, rush)
				m.tick(dt, b.want, b.breath, b.finger, b.raise)
			if m.fired:
				_shot(s)


func _free_choice() -> bool:
	return (B.get("pos", []) as Array).size() > 1 and st != "mira"


func _swap_pose(s: Dictionary) -> void:
	var L: Dictionary = s["left"]
	for q: String in L:
		if q != (s["m"] as Marksman).kind and int(L[q]) > 0:
			_pose(s, q)
			s["st"] = "troca"
			s["t"] = 4.5
			return


func _begin(s: Dictionary) -> void:
	var m: Marksman = s["m"]
	s["st"] = "tiro"
	m.stress = _stress(s)
	(s["R"] as Mente).stress = m.stress
	m.ready()
	if s == mine:
		st = "mira"
		st_t = 0.0
		easing = false
		low_t = 0.0
		bot_b.R.stress = m.stress
		bot_b.start(_aim_for(s))
		note("tiro")
	else:
		s["wread"] = clampf((s["R"] as Mente).rng.randfn(1.0, lerpf(0.55, 0.14, (s["R"] as Mente).level)), -0.2, 2.0)
		(s["B"] as Marksman.Brain).start(_aim_for(s))


## Para onde mirar (mrad) descontando o que ele sabe da mira torta e o vento que ele lê.
func _aim_for(s: Dictionary) -> Vector2:
	var w := _drift() * float(s["wread"]) if tipo == "tp50" else Vector2.ZERO
	return -((s["know"] as Vector2) + w) / _dist()


func _my_hand(dt: float) -> void:
	var m: Marksman = mine["m"]
	m.plan = game_plan
	# {x} alivia o gatilho; sem o dedo no gatilho, baixa a arma para descansar
	if Ctl.hit("x"):
		if m.trig > 0.02:
			easing = true
		else:
			low_t = 1.4
			Sfx.play("bipe_fino", 0.3, 0.8)
	low_t = maxf(0.0, low_t - dt)
	var finger := 0
	if easing:
		easing = Ctl.held("a")
	elif Ctl.held("a"):
		finger = 1
	elif Ctl.up("a") and m.trig > 0.02:
		finger = 2
	var want := Vector2.ZERO
	if Ctl.held("y"):
		_clicks()
	else:
		var ring := float(TG[tkey]["step"]) / _dist()
		want = Vector2(Ctl.aim.x, -Ctl.aim.y) * (9.0 if Ctl.human() else 1.0) * ring
	var bh := m.beat_t
	m.tick(dt, want, Ctl.held("b"), finger, low_t <= 0.0 and not Ctl.held("x") or m.trig > 0.02)
	m.aim = m.aim.limit_length(14.0 * float(TG[tkey]["step"]) / _dist())
	if m.beat_t < bh and m.up > 0.9:
		Sfx.play("coracao", clampf((m.bpm - 60.0) / 60.0, 0.12, 0.8), 1.0)
		Ctl.rumble(clampf((m.bpm - 60.0) / 90.0, 0.0, 0.5), 0.0, 0.06)
	ecg.remove_at(0)
	ecg.append(m.beat)


## Mira regulável: {y} com a direção muda a mira em cliques.
func _clicks() -> void:
	var d := Vector2(float(Ctl.hit("right")) - float(Ctl.hit("left")), float(Ctl.hit("up")) - float(Ctl.hit("down")))
	if d != Vector2.ZERO:
		mine["clk"] = (mine["clk"] as Vector2) + d * float(TG[tkey]["click"])
		mine["know"] = (mine["know"] as Vector2) + d * float(TG[tkey]["click"])
		Sfx.play("clique", 0.7, 1.2)


func _shot(s: Dictionary) -> void:
	var m: Marksman = s["m"]
	var d := _dist()
	var g: Dictionary = TG[tkey]
	var disp := float(g["disp"])
	var hit := m.shot * d + (s["zero"] as Vector2) * (d / float(TG[{"tp50": "carabina50", "pist25": "precisao25"}.get(tipo, tipo)]["d"])) + (s["clk"] as Vector2) + Vector2(rng.randfn(0.0, disp), rng.randfn(0.0, disp))
	if tipo == "tp50":
		hit += _drift()
	var sc := score_mm(hit.length(), tkey)
	s["rec"] = 1.0
	Sfx.play("pistola" if m.kind in ["pistola", "carabina"] or tipo == "tp50" else "tiro", 0.6 if s == mine else (0.2 if ff == 1 else 0.0), {"pistola": 1.0, "carabina": 0.9}.get(m.kind, 0.72) as float)
	# aprende com o que vê no monitor: onde o tiro caiu contra onde ele chamou
	var seen := hit - m.call * d
	s["know"] = (s["know"] as Vector2).lerp(seen - (_drift() * float(s["wread"]) if tipo == "tp50" and s != mine else Vector2.ZERO), 0.45 if not s["warm"] else 0.22)
	s["warm"] = true
	if s == mine:
		trace = m.trace.duplicate()
		trace_hit = hit
		last_hit = hit
	_record(s, hit, sc)


## Anota o tiro: valor conforme a fase, marca no alvo, próxima posição.
func _record(s: Dictionary, hit: Vector2, sc: float) -> void:
	var v := _worth(sc)
	var u: Dictionary = unit[s["i"]]
	s["sc"] = sc
	(s["ser"] as Array).append(sc)
	if (s["hits"] as Array).size() > 9:
		(s["hits"] as Array).pop_front()
	(s["hits"] as Array).append(hit)
	if not bool(B.get("ens", false)):
		if tie.is_empty():
			u["sum"] = float(u["sum"]) + v
			u["dec"] = float(u["dec"]) + sc
			u["shots"] = int(u["shots"]) + 1
		s["tb"] = float(s.get("tb", 0.0)) + v + sc * 0.0001
	if ff == 1 or s == mine:
		_dot(s, hit, sc, 0)
	if s == mine:
		st = "aguarda"
		st_t = 0.0
		pend = true
		last_score = sc
		_say_shot(sc, v)
	if B["k"] != "tiros":
		return
	s["n"] = int(s["n"]) - 1
	var L: Dictionary = s["left"]
	var k := (s["m"] as Marksman).kind
	if L.has(k):
		L[k] = int(L[k]) - 1
	var R: Mente = s["R"]
	if bool(B.get("ens", false)) and s != mine:
		# corrige a mira pelo grupo, com o erro de leitura dele
		var c := float(TG[tkey]["click"])
		var e: Vector2 = (s["know"] as Vector2) * R.rng.randf_range(lerpf(0.4, 0.85, R.level), 1.15)
		var stp := Vector2(roundf(e.x / c), roundf(e.y / c)) * c
		s["clk"] = (s["clk"] as Vector2) - stp
		s["know"] = (s["know"] as Vector2) - stp
	if int(s["n"]) <= 0:
		s["st"] = "fim"
		return
	s["st"] = "pausa"
	s["t"] = 1.7 if s == mine else R.rng.randf_range(1.6, 3.0) + 2.6 * R.trait_of("paciencia")
	if L.has(k) and int(L[k]) <= 0:
		_swap_pose(s)


func _worth(sc: float) -> float:
	if B.has("pt"):
		return 1.0 if sc >= float(B["pt"]) else 0.0
	# na classificação só a carabina de ar conta décimos
	if not final_on and tipo != "carabina":
		return floorf(sc)
	return sc


func _say_shot(sc: float, v: float) -> void:
	var m: Marksman = mine["m"]
	var at := Vector2(hud.W * 0.5, hud.H * 0.4)
	if B.has("pt"):
		hud.pop("ACERTO" if v > 0.0 else "FORA", Hud.GOLD if v > 0.0 else Hud.CORAL, at, 1.2)
	else:
		hud.pop(Sport.num(sc, 1), Hud.GOLD if sc >= 10.3 else (Hud.CORAL if sc < 9.0 else Hud.WHITE), at, 1.8)
	if m.yank > 0.30:
		hud.pop("TRANCO NO GATILHO", Hud.CORAL, at + Vector2(0, 90), 1.0)
	elif m.loose * _dist() > float(TG[tkey]["step"]) * 0.75:
		hud.pop("MEXEU ANTES DE O TIRO SAIR", Hud.CORAL, at + Vector2(0, 90), 0.9)
	if sc >= 10.3:
		cheer(0.4)
		Sfx.play("ok", 0.5)
	Sfx.play("alvo", 0.8)
	note("meu tiro %s  mira (%.1f, %.1f) mm tranco %.2f solto %.1f bpm %d saber (%.1f, %.1f)" % [Sport.num(sc, 1), m.call.x * _dist(), m.call.y * _dist(), m.yank, m.loose * _dist(), int(m.bpm), mine["know"].x, mine["know"].y])


## Marca no alvo da cena e no monitor do posto.
func _dot(s: Dictionary, hit: Vector2, sc: float, k: int) -> void:
	var al: Array = place["postos"][s["slot"]]["alvo"]
	if draw_anim and hit.length() < float(TG[tkey]["R"]) * 1300.0:
		var b := Build.new()
		b.color(Hud.CORAL if s == mine else Color("#ffb020"), 0.5)
		b.glow = 0.8
		PropsPrecisao.disc(b, {"pistola": 0.004, "carabina": 0.0022, "carabina50": 0.006}.get(tkey, 0.012) as float, 0.0, 10)
		var nd := b.node(null, false)
		add_child(nd)
		nd.transform = Props.xf((al[mini(k, al.size() - 1)] as Vector3) + Vector3(-0.012, hit.y * 0.001, hit.x * 0.001), -90.0)
		(s["dots"] as Array).append(nd)
		if (s["dots"] as Array).size() > 5:
			((s["dots"] as Array).pop_front() as Node3D).queue_free()
	var l: Label3D = place["postos"][s["slot"]].get("l1")
	if l != null:
		l.text = Sport.num(sc, 1)


# ------------------------------------------------------------------ fim de bloco, corte e desempate

func _order() -> Array:
	var o: Array = []
	for i: int in unit:
		if unit[i]["alive"]:
			o.append(i)
	o.sort_custom(func(a: int, b: int) -> bool:
		var x: Dictionary = unit[a]
		var y: Dictionary = unit[b]
		if absf(float(x["sum"]) - float(y["sum"])) > 0.04:
			return float(x["sum"]) > float(y["sum"])
		if not final_on and absf(float(x["dec"]) - float(y["dec"])) > 0.04:
			return float(x["dec"]) > float(y["dec"])
		return a < b)
	return o


func _close_block() -> void:
	if phase != "play":
		return
	_screens()
	if not tie.is_empty():
		_close_tie()
		return
	var to := int(B.get("to", 0))
	if to <= 0 or _alive_n() <= to:
		after(0.4, _next_block)
		return
	var o := _order()
	# empate em cima do corte: desempate (na classificação já vale a soma dos décimos)
	if final_on:
		var a := float(unit[o[to - 1]]["sum"])
		var z := float(unit[o[to]]["sum"])
		if absf(a - z) <= 0.04:
			tie = []
			for i: int in o:
				if absf(float(unit[i]["sum"]) - a) <= 0.04:
					tie.append(i)
			set_meta("seguros", o.filter(func(i: int) -> bool: return float(unit[i]["sum"]) > a + 0.04).size())
			_open_tie()
			return
	_cut_to(o, to)


func _open_tie() -> void:
	for s: Dictionary in S:
		s["tb"] = 0.0
	hud.say("DESEMPATE", "Um tiro cada" if B["k"] == "tiros" else "Mais uma série", Hud.CORAL, 1.8)
	var nb := B.duplicate()
	nb.erase("done")
	nb.erase("ini")
	nb["n"] = 1
	if nb.has("each"):
		nb["each"] = 1
		nb["pos"] = [(mine["m"] as Marksman).kind]
	B = nb
	bt = 0.0
	ff = 1
	if B["k"] == "tiros":
		_open_shots()
	else:
		_open_rapid()


func _close_tie() -> void:
	var to := int(B["to"])
	var val := {}
	for i: int in tie:
		val[i] = 0.0
	for s: Dictionary in S:
		if int(s["i"]) in tie:
			val[s["i"]] = float(val[s["i"]]) + float(s.get("tb", 0.0))
	var o := tie.duplicate()
	o.sort_custom(func(a: int, b: int) -> bool: return float(val[a]) > float(val[b]))
	var keep := to - int(get_meta("seguros", 0))
	if keep > 0 and keep < o.size() and floorf(float(val[o[keep - 1]]) * 10.0) == floorf(float(val[o[keep]]) * 10.0):
		var v := floorf(float(val[o[keep]]) * 10.0)
		var again: Array = o.filter(func(i: int) -> bool: return floorf(float(val[i]) * 10.0) == v)
		set_meta("seguros", int(get_meta("seguros", 0)) + o.filter(func(i: int) -> bool: return floorf(float(val[i]) * 10.0) > v).size())
		# quem perdeu o desempate fica atrás dos que seguem empatados
		for i: int in o:
			if not i in again and floorf(float(val[i]) * 10.0) < v:
				unit[i]["dec"] = -1.0
		tie = again
		_open_tie()
		return
	var alive_o := _order().filter(func(i: int) -> bool: return not i in tie)
	var full: Array = []
	var sg := int(get_meta("seguros", 0))
	var lost: Array = alive_o.filter(func(i: int) -> bool: return float(unit[i]["dec"]) < 0.0)
	alive_o = alive_o.filter(func(i: int) -> bool: return float(unit[i]["dec"]) >= 0.0)
	full.append_array(alive_o.slice(0, sg))
	full.append_array(o)
	full.append_array(lost)
	full.append_array(alive_o.slice(sg))
	if me in tie:
		hud.pop("DESEMPATE %s" % ("GANHO" if full.find(me) < to else "PERDIDO"), Hud.GOLD if full.find(me) < to else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.3), 1.6)
	tie = []
	_cut_to(full, to)


func _cut_to(o: Array, to: int) -> void:
	var gone := o.slice(to)
	var i_am: bool = me in gone
	for k in range(gone.size() - 1, -1, -1):
		var i: int = gone[k]
		unit[i]["txt"] = _fmt(i)
		unit[i]["alive"] = false
		out.append(i)
		for s: Dictionary in S:
			if int(s["i"]) == i:
				_leave(s)
	_plates()
	_screens()
	if i_am:
		var pl := o.find(me) + 1
		hud.say("ELIMINADO" if final_on else "FORA DA FINAL", "%dº lugar" % pl, Hud.CORAL, 2.4)
		Sfx.aww(0.6)
	elif not final_on:
		hud.say("NA FINAL!", "%dº na classificação" % (o.find(me) + 1), Hud.GOLD, 2.2)
		cheer(0.6)
	else:
		var i2: int = gone[0]
		hud.say("%s ELIMINADO" % _nm(i2).to_upper() if gone.size() == 1 else "DOIS ELIMINADOS", "%dº lugar · %s" % [to + 1, "restam %d" % to if to > 2 else ("decisão do ouro" if to == 2 else "fim")], Hud.WHITE, 1.8)
		if to <= 3:
			cheer(0.6)
	if to <= 1:
		_end(1.4 if not i_am else 2.2)
		return
	var next_ini := bi + 1 < blocks.size() and bool(blocks[bi + 1].get("ini", false))
	after(0.05 if not unit[me]["alive"] and not i_am else (2.2 if next_ini or i_am else 1.5), func() -> void:
		if next_ini and bool(unit[me]["alive"]):
			var js: Array = []
			for s: Dictionary in S:
				if unit[s["i"]]["alive"]:
					js.append(int(s["j"]))
			_seat(js)
		_next_block())


func _nm(i: int) -> String:
	return str(people[i]["time"]) if people[i].has("time") else str(people[i]["sobrenome"])


func _leave(s: Dictionary) -> void:
	s["st"] = "fim"
	var a: Athlete = s["a"]
	(s["gun"] as Node3D).visible = false
	if final_on:
		after(0.5, func() -> void: Reage.lance(a, 0.8 if _alive_n() < 3 else -0.6))
	if tipo == "rapido":
		a.visible = false
		return
	a.position = Vector3(X0 - 3.0, 0, a.position.z + 0.4)
	a.rotation = Vector3(0, PI / 2, 0)
	a.play("parado", {"blend": 0.4, "from": int(s["j"]) * 0.7})


func _end(wait := 1.2) -> void:
	if phase != "play":
		return
	_screens()
	var rows := standings()
	if bool(rows[0]["p"].get("eu", false)):
		cheer(1.0)
	for s: Dictionary in S:
		(s["gun"] as Node3D).visible = false
	finish(rows, wait)


func _fmt(i: int) -> String:
	var v := float(unit[i]["sum"])
	return "%d" % int(roundf(v)) if (B.has("pt") if final_on else tipo != "carabina") else Sport.num(v, 1)


func standings() -> Array:
	var rows: Array = []
	var o := _order()
	for k in range(out.size() - 1, -1, -1):
		o.append(out[k])
	# quem caiu na classificação continua atrás de todos os finalistas
	for i: int in unit:
		if not i in o:
			o.append(i)
	for k in o.size():
		var i: int = o[k]
		var t2 := str(unit[i].get("txt", _fmt(i))) if int(unit[i]["shots"]) > 0 else "–"
		rows.append({"p": people[i], "valor": 100.0 - k if not so_marca else float(unit[i]["sum"]), "txt": t2 if unit[i]["alive"] or phase == "fim" else "(%s)" % t2, "i": i})
	return rows


## Classificação nos telões.
func _screens() -> void:
	var rows := standings()
	for d: Dictionary in tela:
		for k in mini(rows.size(), 10):
			var r: Dictionary = rows[k]
			var gone: bool = not unit[int(r["i"])]["alive"]
			var col := Color("#8088a8") if gone else (Hud.GOLD if int(r["i"]) == me else Color.WHITE)
			var x := -0.26 if k < 5 else 0.24
			var y := 0.22 - (k % 5) * 0.135
			Props.board_text(d, "n%d" % k, "%d  %s" % [k + 1, r["p"]["pais"]], Vector2(x - 0.12, y), 0.095, col)
			Props.board_text(d, "s%d" % k, str(r["txt"]), Vector2(x + 0.12, y), 0.095, col)


# ------------------------------------------------------------------ séries rápidas de 25 m

func _in_group(s: Dictionary) -> bool:
	return int(s.get("grp", 0)) == group


## Prepara a série: no tiro rápido os atiradores entram em grupos de cinco; na pistola feminina atiram todos juntos.
func _open_rapid() -> void:
	var live: Array = []
	for s: Dictionary in S:
		s["st"] = "fim"
		if _shooting(s):
			live.append(s)
	if tipo == "rapido":
		# o grupo do jogador atira por último em cada série
		live.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a != mine and (b == mine or int(a["j"]) < int(b["j"])))
		var g := ceili(live.size() / 5.0)
		for k in live.size():
			live[k]["grp"] = g - 1 - ((live.size() - 1 - k) / 5)
		set_meta("grupos", g)
		group = 0
	else:
		for s: Dictionary in live:
			s["grp"] = 0
		set_meta("grupos", 1)
		group = 0
	_open_group()


func _open_group() -> void:
	var line: Array = S.filter(func(s: Dictionary) -> bool: return _shooting(s) and _in_group(s))
	if tipo == "rapido":
		var ps: Array = place["postos"]
		if mine in line:
			line.erase(mine)
			line.insert(line.size() / 2, mine)
		var off := (ps.size() - line.size()) / 2
		for s: Dictionary in S:
			(s["a"] as Athlete).visible = false
			(s["gun"] as Node3D).visible = false
		for k in line.size():
			line[k]["slot"] = off + k
			var a: Athlete = line[k]["a"]
			a.position = ps[off + k]["p"]
			a.visible = true
			(line[k]["gun"] as Node3D).visible = true
		_plates()
	Q = {"t": 0.0, "T": float(B["T"]), "go": 1.2 + rng.randf_range(1.6, 3.0), "on": false, "exp": 0, "exps": 5 if B["k"] == "duelo" else 1, "fim": -1.0}
	for s: Dictionary in line:
		var m: Marksman = s["m"]
		m.pose("pistola")
		m.P["squeeze"] = 0.11
		m.P["rise"] = 0.55
		m.P["quick"] = true
		m.stress = _stress(s)
		(s["R"] as Mente).stress = m.stress
		_arm_target(s, 0)
	ff = 3 if not mine in line or not _shooting(mine) else 1
	if mine in line:
		bot_b.R.stress = (mine["m"] as Marksman).stress
	_lamps(false)
	st = "espera"
	st_t = 0.0


func _arm_target(s: Dictionary, k: int) -> void:
	var m: Marksman = s["m"]
	var R: Mente = s["R"] if s != mine else bot_b.R
	s["k"] = k
	s["shot"] = false
	s["see"] = R.react(0.24)
	s["early"] = 0.0
	s["sw"] = Vector2.ZERO
	s["t_k"] = 0.0
	if k == 0:
		m.ready(1.6)
		m.up = 0.0
	(s["B"] as Marksman.Brain).start(_aim_for(s))
	if s == mine:
		bot_b.start(_aim_for(s))


func _lamps(green: bool) -> void:
	for l: Array in place["luz"]:
		(l[0] as Node3D).visible = not green
		(l[1] as Node3D).visible = green


func _run_rapid(dt: float) -> bool:
	Q["t"] = float(Q["t"]) + dt
	var t0 := float(Q["go"])
	var u := float(Q["t"]) - t0
	var line: Array = S.filter(func(s: Dictionary) -> bool: return _shooting(s) and _in_group(s))
	if not bool(Q["on"]) and u >= 0.0 and float(Q["fim"]) < 0.0:
		Q["on"] = true
		_lamps(true)
		if ff == 1:
			Sfx.play("bipe_fino", 0.8, 1.3)
		st = "mira"
		st_t = 0.0
		note("verde")
	var on := bool(Q["on"])
	for s: Dictionary in line:
		_fast_hand(s, dt, on, u)
	if on:
		var all := true
		for s: Dictionary in line:
			all = all and (int(s["k"]) >= 5 if B["k"] == "rapido" else bool(s["shot"]))
		if u >= float(Q["T"]) or all and u > 0.5:
			# luz vermelha: quem não atirou perde o tiro
			for s: Dictionary in line:
				var miss: int = 5 - int(s["k"]) if B["k"] == "rapido" else (0 if s["shot"] else 1)
				for q in miss:
					if s == mine and q == 0:
						hud.pop("TEMPO!", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.5), 1.3)
					_record(s, Vector2(900, 900), 0.0)
				s["k"] = 5 if B["k"] == "rapido" else s["k"]
			Q["on"] = false
			_lamps(false)
			Q["exp"] = int(Q["exp"]) + 1
			if int(Q["exp"]) >= int(Q["exps"]):
				Q["fim"] = 1.0
				_say_series(line)
			else:
				Q["t"] = 0.0
				Q["go"] = 2.4           # o intervalo oficial é de 7 s
				for s: Dictionary in line:
					_arm_target(s, 0)
	if float(Q["fim"]) > 0.0:
		Q["fim"] = float(Q["fim"]) - dt
		if float(Q["fim"]) <= 0.0:
			group += 1
			if group >= int(get_meta("grupos", 1)):
				group = 0
				Q = {}
				return false
			_open_group()
	return true


func _say_series(line: Array) -> void:
	for s: Dictionary in line:
		var a: Array = (s["ser"] as Array).slice(-5)
		var v := 0.0
		for x: float in a:
			v += _worth(x)
		if s == mine:
			hud.say("%d DE 5" % int(v) if B.has("pt") else "%d PONTOS" % int(v), "Série de %d s" % int(B["T"]), Hud.GOLD if v >= (4.0 if B.has("pt") else 46.0) else Hud.WHITE, 1.3)
			if B.has("pt") and v >= 5.0:
				cheer(0.8)


## A mão nas séries rápidas: sobe a arma na luz verde, atira e gira para o próximo alvo.
func _fast_hand(s: Dictionary, dt: float, on: bool, u: float) -> void:
	var m: Marksman = s["m"]
	var is_me: bool = s == mine
	var rapid: bool = B["k"] == "rapido"
	var done: bool = int(s["k"]) >= 5 or (bool(s["shot"]) and not rapid)
	var raise := on and not done
	var want := Vector2.ZERO
	var finger := 0
	if is_me:
		if Ctl.held("y") and not on:
			_clicks()
		var up_btn := Ctl.held("b") or Ctl.held("l")
		if not on and (Ctl.hit("b") or Ctl.hit("l")) and float(Q["fim"]) < 0.0 and float(Q["t"]) > 0.8:
			s["early"] = 0.45
			hud.pop("ARMA BAIXA ATÉ A LUZ VERDE", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.5), 0.8)
		if on:
			s["early"] = maxf(0.0, float(s["early"]) - dt)
		raise = raise and up_btn and float(s["early"]) <= 0.0
		want = Vector2(Ctl.aim.x, -Ctl.aim.y) * (9.0 if Ctl.human() else 1.0) * float(TG["rapido"]["step"]) / 25.0
		# um toque por tiro: segurar o botão não dispara no alvo seguinte
		if bool(s.get("rep", false)):
			s["rep"] = Ctl.held("a")
		elif Ctl.held("a"):
			finger = 1
		elif Ctl.up("a") and m.trig > 0.02:
			finger = 2
	elif on:
		var b: Marksman.Brain = s["B"]
		_fast_brain(s, b, dt, u)
		raise = raise and u > float(s["see"])
		want = b.want
		finger = b.finger
	# giro do tronco entre um alvo e outro: sai rápido e chega com o erro da pressa
	var sw: Vector2 = s["sw"]
	if sw != Vector2.ZERO:
		s["t_k"] = float(s["t_k"]) + dt
		var T := 0.25
		var a0 := smoothstep(0.0, T, float(s["t_k"]) - dt)
		var a1 := smoothstep(0.0, T, float(s["t_k"]))
		m.aim += sw * (a1 - a0)
		if a1 >= 1.0:
			s["sw"] = Vector2.ZERO
	var bh := m.beat_t
	m.tick(dt, want, true if on else false, finger, raise)
	if is_me:
		ecg.remove_at(0)
		ecg.append(m.beat)
		if m.beat_t < bh:
			Sfx.play("coracao", clampf((m.bpm - 60.0) / 60.0, 0.12, 0.8), 1.0)
	if m.fired and not done:
		var k := int(s["k"])
		var d := 25.0
		var disp := float(TG["rapido"]["disp"])
		var hit := m.shot * d + (s["zero"] as Vector2) * (1.0 if tipo == "rapido" else 1.0) + (s["clk"] as Vector2) + Vector2(rng.randfn(0.0, disp), rng.randfn(0.0, disp))
		var sc := score_mm(hit.length(), "rapido")
		s["rec"] = 1.0
		s["rep"] = true
		s["know"] = (s["know"] as Vector2).lerp(hit - m.call * d, 0.30)
		if ff == 1:
			Sfx.play("pistola", 0.7 if is_me else 0.25, 0.78)
		if is_me:
			trace = m.trace.duplicate()
			trace_hit = hit
			last_hit = hit
		_record(s, hit, sc)
		if draw_anim and ff == 1 and rapid:
			# o ponto vai para o alvo certo dos cinco
			var dots: Array = s["dots"]
			if not dots.is_empty():
				(dots[-1] as Node3D).position.z += (k - 2) * BAY - 0.0
				(dots[-1] as Node3D).position.z -= ((place["postos"][s["slot"]]["alvo"][0] as Vector3).z - (place["postos"][s["slot"]]["alvo"][2] as Vector3).z)
		if bool(B.get("ens", false)) and not is_me and k == 4:
			var c := float(TG["rapido"]["click"])
			var e: Vector2 = s["know"]
			var stp := Vector2(roundf(e.x / c), roundf(e.y / c)) * c
			s["clk"] = (s["clk"] as Vector2) - stp
			s["know"] = (s["know"] as Vector2) - stp
		if rapid:
			s["k"] = k + 1
			m.next_shot()
			if k + 1 < 5:
				var R: Mente = s["R"] if not is_me else bot_b.R
				var jump := Vector2(BAY * 1000.0 / d, 0)
				m.aim -= jump
				# o giro erra um pouco: menos em quem tem técnica
				var er := (0.9 + 0.8 * (1.0 - R.trait_of("tecnica"))) * (1.0 + 0.8 * m.nerves()) * m.steady
				s["sw"] = jump * R.rng.randfn(1.0, 0.022) + Vector2(R.rng.randfn(0.0, er), R.rng.randfn(0.0, er * 0.7))
				s["t_k"] = 0.0
		else:
			s["shot"] = true


## Decisão do rival nas séries rápidas: divide o tempo entre os alvos e aceita mais erro quando a luz vai apagar.
func _fast_brain(s: Dictionary, b: Marksman.Brain, dt: float, u: float) -> void:
	var m := b.m
	var R := b.R
	if s["sw"] != Vector2.ZERO:
		# enquanto gira ele não corrige: a leitura recomeça quando o cano chega
		b.hist.clear()
		b._slow = Vector2.ZERO
		b.want = Vector2.ZERO
		b.finger = 0
		return
	b.hist.append(m.off())
	var lag := maxi(5, int(b.lag * 0.70))
	while b.hist.size() > lag:
		b.hist.remove_at(0)
	var seen: Vector2 = (b.hist[0] as Vector2) - b.err
	var sway := float(m.P["sway"])
	b._slow = b._slow.lerp(seen, 1.0 - exp(-dt * 16.0))
	b.want = -b._slow * lerpf(4.0, 7.0, R.level) * dt + Vector2(R.rng.randfn(0.0, 1.0), R.rng.randfn(0.0, 1.0)) * R.sigma(0.035) * sway
	var left := float(Q["T"]) - u
	var need := (5 - int(s["k"])) * 0.58 if B["k"] == "rapido" else 0.4
	var hurry := clampf(1.0 - (left - need) / 1.2, 0.0, 1.0)
	var ok := (2.0 + 3.4 * hurry) * lerpf(1.35, 0.9, R.trait_of("paciencia"))        # mrad aceitos
	var saw := b.hist.size() >= lag
	if not saw:
		b.want = Vector2.ZERO
	if m.up >= 0.97 and (b.finger == 1 or saw and seen.length() < ok or hurry > 0.97):
		b.finger = 1
		if hurry > 0.95 and m.trig > 0.5:
			b.finger = 2
	else:
		b.finger = 0
	if m.fired or not (m.up >= 0.95):
		b.finger = 0


# ------------------------------------------------------------------ câmera e tela

func _cams() -> void:
	var p: Vector3 = (mine["a"] as Athlete).position
	var pistol: bool = (mine["m"] as Marksman).kind == "pistola"
	var sz := -1.0 if pistol else 1.0
	if not bool(unit[me]["alive"]):
		cam.to(Vector3(X0 - 6.0, 3.0, 5.5), Vector3(X0 + 6.0, 1.2, 0.0), 46, 2.0)
		return
	if not Q.is_empty() or tipo == "rapido":
		if not _in_group(mine) and not Q.is_empty():
			cam.to(Vector3(X0 - 5.2, 2.7, 6.0), Vector3(X0 + 8.0, 1.2, -1.0), 46, 2.4)
			return
		cam.to(p + Vector3(-2.7, 2.0, 1.15 * sz), p + Vector3(9.0, 1.30, 0.0), 44, 5.0)
		return
	var k: String = (mine["m"] as Marksman).kind
	var hh: float = {"joelho": 1.35, "deitado": 0.95}.get(k, 2.1)
	if st in ["aguarda", "espera"] and st_t < 1.5 and pend:
		cam.to(Vector3(X0 - 3.4, 2.5, p.z + 5.4 * sz), Vector3(X0 + 2.0, 1.1, p.z - 1.2 * sz), 46, 3.5)
	else:
		var c := p + Vector3(-2.5 if k != "deitado" else -2.9, hh, 1.25 * sz)
		var l := p + Vector3(6.0, 1.15 if k != "deitado" else 0.7, -0.5 * sz)
		if st == "mira" and st_t < 0.05 and cam.pos.distance_to(c) > 2.0:
			cam.cut(c, l, 46)
		cam.to(c, l, 46, 4.0)


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results, 48.0, 48.0, 10)
	if phase != "play":
		return
	h.board(str(ev["prova"]) if final_on or bool(B.get("ens", false)) else "CLASSIFICAÇÃO", standings(), 48.0, 48.0, 10)
	if B.is_empty():
		return
	var ens := bool(B.get("ens", false))
	if B["k"] == "tiros":
		var T := float(int(B["n"])) * HOLD_T
		h.clock(Sport.fmt_time(maxf(0.0, T - bt), 0) if T - bt >= 60.0 else "%d s" % int(maxf(0.0, T - bt)), "DESEMPATE" if not tie.is_empty() else "%s · tiro %d de %d" % [fase, mini(int(B["n"]) - int(mine["n"]) + 1, int(B["n"])), int(B["n"])])
	elif not Q.is_empty():
		var u := float(Q["t"]) - float(Q["go"])
		h.clock(Sport.num(clampf(float(Q["T"]) - maxf(u, 0.0), 0.0, 9.0), 1) if bool(Q["on"]) else "—", "%s · %d s%s" % [fase, int(B["T"]), " · alvo %d de 5" % (int(Q["exp"]) + 1) if B["k"] == "duelo" else ""])
	if not bool(unit[me]["alive"]):
		h.hint("A final continua sem você", h.H - 50, 24)
		return
	_cut_msg(h, ens)
	if B["k"] == "rapido" and not Q.is_empty():
		if _in_group(mine):
			_strip(h)
		else:
			h.hint("O outro grupo está na linha: o seu é o próximo", h.H - 50, 24)
		return
	_scope(h)
	if tipo == "tp50":
		_flag_box(h)


func _cut_msg(h: Hud, ens: bool) -> void:
	var msg := ""
	var o := _order()
	var pl := o.find(me) + 1
	var bad := false
	if ens:
		msg = "Tiros de ensaio: não contam"
	else:
		var to := 0
		var n := 0
		for k in range(bi, blocks.size()):
			n += int(blocks[k].get("n", 1))
			if int(blocks[k].get("to", 0)) > 0:
				to = int(blocks[k]["to"])
				break
		if B["k"] == "tiros":
			n -= int(B["n"]) - int(mine["n"])
		msg = "Você: %dº de %d  ·  ficam %d" % [pl, o.size(), to]
		if int(unit[me]["shots"]) > 0 and to > 0 and to < o.size():
			var ref: int = o[to] if pl <= to else o[to - 1]
			var g := float(unit[me]["sum"]) - float(unit[ref]["sum"])
			msg += "  ·  %s do corte" % (("+" if g >= 0.0 else "−") + (Sport.num(absf(g), 1) if absf(g - roundf(g)) > 0.01 or tipo in ["carabina", "pistola"] and final_on else "%d" % int(absf(g))))
			bad = pl > to
	var w := h.text_w(msg, 22, "texto_forte") + 44
	var by := 48.0 + 50.0 + 41.0 * mini(people.size(), 10) + 6.0
	h.slab(Rect2(48, by, w, 36), Color(Hud.CORAL if bad else Hud.NAVY, 0.92), 10)
	h.text(Vector2(70, by + 18), msg, 22, Hud.WHITE, "texto_forte", -1)


## Bandeirola do vento como o atirador a vê: para onde aponta e quanto se estica. Só no fácil aparece o número.
func _flag_box(h: Hud) -> void:
	var c := Vector2(h.W - 560, 250)
	h.slab(Rect2(c.x - 82, c.y - 92, 164, 178), Color(Hud.NAVY, 0.88), 12)
	h.text(Vector2(c.x, c.y - 72), "BANDEIROLA", 18, Hud.WHITE, "destaque")
	var s := clampf(wind.y / 3.0, -1.0, 1.0)
	var p0 := c + Vector2(0, -44)
	h.draw_line(p0, p0 + Vector2(0, 104), Color("#d8dbe2"), 3, true)
	var L := 62.0
	var lift := absf(s)
	var wob := sin(swt * 7.0) * 3.0 * (0.4 + lift)
	var d := Vector2(signf(s) * L * maxf(lift, 0.12), L * (1.0 - lift) * 0.85 + wob)
	h.draw_colored_polygon(PackedVector2Array([p0, p0 + d, p0 + d + Vector2(0, 26), p0 + Vector2(0, 26)]), Hud.GOLD)
	h.text(Vector2(c.x, c.y + 72), "%s m/s" % Sport.num(absf(wind.y), 1) if dif == 0 else ("fraco" if lift < 0.22 else ("médio" if lift < 0.5 else "forte")), 17, Hud.GOLD, "texto_forte")


## Luneta: o alvo ampliado com a massa de mira, o rastro do último tiro e o grupo.
func _scope(h: Hud) -> void:
	var g: Dictionary = TG[tkey]
	var stp := float(g["step"])
	var Rp := 200.0
	var px := Rp / (float(g["r10"]) + stp * (4.2 if tkey != "carabina" else 5.2))
	var c := Vector2(h.W - 290, h.H * 0.5 - 6)
	var m: Marksman = mine["m"]
	h.draw_circle(c, Rp + 44, Color(Hud.NAVY, 0.92), true, -1, true)
	h.draw_circle(c, Rp + 34, Color("#e8eaf2"), true, -1, true)
	for ring in range(4, 11):
		var rr := (float(g["r10"]) + (10 - ring) * stp) * px
		if rr > Rp + 34:
			continue
		var col := PropsPrecisao.ring_color({"carabina50": "carabina50", "rapido": "rapido", "precisao25": "precisao25"}.get(tkey, tkey), ring)
		if tkey == "carabina" and ring == 10:
			col = Color("#16181e")
		h.draw_circle(c, rr, col, true, -1, true)
		h.draw_arc(c, rr, 0, TAU, 72, Color(1, 1, 1, 0.42) if col.get_luminance() < 0.3 else Color(0, 0, 0, 0.4), 1.4, true)
	h.draw_circle(c, 0.12 * float(g["r10"]) * px + 1.0, Color(1, 1, 1, 0.8), true, -1, true)
	var hits: Array = mine["hits"]
	for k in hits.size():
		var q: Vector2 = c + Vector2(hits[k].x, -hits[k].y) * px
		if q.distance_to(c) < Rp + 30:
			h.draw_circle(q, 8, Hud.NAVY, true, -1, true)
			h.draw_circle(q, 6, Hud.TEAL if k < hits.size() - 1 else Hud.CORAL, true, -1, true)
	var d := _dist()
	if st == "aguarda" and trace.size() > 4:
		# estudo do tiro: verde a aproximação, dourado o último segundo, vermelho o gatilho
		var n := trace.size()
		for k in range(1, n):
			var a := c + (Vector2(trace[k - 1].x, -trace[k - 1].y) * d * px).limit_length(Rp + 30)
			var b := c + (Vector2(trace[k].x, -trace[k].y) * d * px).limit_length(Rp + 30)
			h.draw_line(a, b, Hud.TEAL if k < n - 60 else (Hud.GOLD if k < n - 12 else Hud.CORAL), 3.0, true)
	if st == "mira":
		var o := m.off() * d
		var q := c + (Vector2(o.x, -o.y) * px).limit_length(Rp + 26)
		if m.up > 0.9:
			var bt2 := m.beat_t < 0.22
			var col := Hud.CORAL if bt2 else (Hud.TEAL if m.trig >= 0.45 else Color.WHITE)
			if m.kind == "pistola":
				# alça e massa: o topo da massa é o ponto de mira
				h.draw_rect(Rect2(q + Vector2(-8, 0), Vector2(16, 40)), Color("#0c0d12"))
				h.draw_rect(Rect2(q + Vector2(-44, 0), Vector2(29, 40)), Color("#0c0d12", 0.92))
				h.draw_rect(Rect2(q + Vector2(15, 0), Vector2(29, 40)), Color("#0c0d12", 0.92))
				h.draw_rect(Rect2(q + Vector2(-44, -3), Vector2(88, 3)), Color(col, 0.9))
			else:
				h.draw_arc(q, 34, 0, TAU, 48, Color("#0c0d12"), 9, true)
				h.draw_arc(q, 34, 0, TAU, 48, Color(col, 0.95), 2.5, true)
			h.draw_circle(q, 4.0, Color.BLACK, true, -1, true)
			h.draw_circle(q, 2.6, col, true, -1, true)
		else:
			h.text(c + Vector2(0, Rp + 4), "ARMA BAIXA", 22, Hud.GOLD, "destaque", 0, 5)
	_panel(h, Vector2(c.x - 210.0, c.y + Rp + 62.0))
	# cliques da mira e o grupo
	var clk: Vector2 = mine["clk"]
	var cv := float(g["click"])
	var tx := "MIRA  %s %d   %s %d" % ["▲" if clk.y >= 0.0 else "▼", int(absf(roundf(clk.y / cv))), "▶" if clk.x >= 0.0 else "◀", int(absf(roundf(clk.x / cv)))]
	h.slab(Rect2(c.x - 210, c.y - Rp - 88, 420, 34), Color(Hud.NAVY, 0.9), 10)
	h.text(Vector2(c.x - 192, c.y - Rp - 71), tx, 19, Hud.GOLD if Ctl.held("y") else Hud.WHITE, "destaque", -1)
	if POSE_NAME.has(m.kind) and tipo == "tp50":
		h.text(Vector2(c.x + 192, c.y - Rp - 71), str(POSE_NAME[m.kind]), 19, Hud.GOLD, "destaque", 1)
	elif hits.size() >= 2:
		var mm := Vector2.ZERO
		var nn := mini(hits.size(), 5)
		for k in nn:
			mm += (hits[hits.size() - 1 - k] as Vector2) / nn
		var rg := mm / stp
		if rg.length() > 0.35 and rg.length() < 9.0:
			h.text(Vector2(c.x + 192, c.y - Rp - 71), "grupo %s%s" % [("%s à %s " % [Sport.num(absf(rg.x), 1), "dir" if rg.x > 0 else "esq"]) if absf(rg.x) > 0.25 else "", ("%s %s" % [Sport.num(absf(rg.y), 1), "alto" if rg.y > 0 else "baixo"]) if absf(rg.y) > 0.25 else ""], 17, Hud.DIM.lightened(0.3), "texto_forte", 1)
	if Ctl.held("y"):
		h.hint("{y} com {dir}: cada clique move o tiro %s mm" % Sport.num(cv, 1), h.H - 50, 22)
	elif B["k"] == "duelo":
		h.hint("Arma baixa até a luz verde  ·  {b} sobe a arma  ·  {mouse} mira  ·  segure {a} para apertar o gatilho", h.H - 50, 22)
	elif st != "mira" and _free_choice() and mine["st"] in ["pausa", "troca"]:
		h.hint("{l} troca entre ajoelhado e deitado: o relógio é um só", h.H - 50, 22)
	else:
		h.hint("{mouse} mira  ·  {b} prende o ar  ·  segure {a} até o tiro sair  ·  {x} alivia ou descansa  ·  {y}+{dir} regula a mira", h.H - 50, 22)


## Painel do atirador: ar, pulso e gatilho.
func _panel(h: Hud, p: Vector2) -> void:
	var m: Marksman = mine["m"]
	var px := p.x
	var py := p.y
	h.slab(Rect2(px - 14, py - 16, 448, 104), Color(Hud.NAVY, 0.9), 12)
	h.text(Vector2(px, py + 4), "AR", 19, Hud.WHITE, "destaque", -1)
	h.bar(Rect2(px + 100, py - 3, 150, 14), m.br if not m.holding else m.air, Hud.TEAL if m.air > 0.3 else Hud.CORAL)
	h.text(Vector2(px + 268, py + 4), "PRESO" if m.holding else ("OFEGANTE" if m.gasp > 0.35 else ("PAUSA" if m.resting_breath() else "respirando")), 18, Hud.TEAL if m.holding or m.resting_breath() else (Hud.CORAL if m.gasp > 0.35 else Hud.DIM), "texto_forte", -1)
	h.text(Vector2(px, py + 36), "PULSO", 19, Hud.WHITE, "destaque", -1)
	var pts := PackedVector2Array()
	for k in ecg.size():
		pts.append(Vector2(px + 100 + k * 150.0 / ecg.size(), py + 36 - ecg[k] * 11.0))
	h.draw_polyline(pts, Hud.CORAL, 2.0, true)
	h.text(Vector2(px + 268, py + 36), "%d bpm" % int(m.bpm), 18, Hud.WHITE if m.bpm < 90.0 else Hud.CORAL, "numero", -1)
	h.text(Vector2(px, py + 68), "GATILHO", 19, Hud.WHITE, "destaque", -1)
	h.bar(Rect2(px + 100, py + 61, 150, 14), clampf(m.trig, 0, 1), Hud.TEAL, Vector2(0.45, 1.0))
	h.text(Vector2(px + 268, py + 68), "" if m.trig <= 0.0 else ("1º estágio" if m.trig < 0.45 else "apertando"), 18, Hud.TEAL if m.trig >= 0.45 else Hud.WHITE, "texto_forte", -1)


## Tiro rápido: os cinco alvos lado a lado, com a mira correndo de um para o outro.
func _strip(h: Hud) -> void:
	var c0 := Vector2(h.W * 0.5, h.H - 330)
	var gap := 205.0
	var px := gap / (BAY * 1000.0)
	var g: Dictionary = TG["rapido"]
	h.slab(Rect2(c0.x - gap * 2.5 - 20, c0.y - 122, gap * 5 + 40, 244), Color(Hud.NAVY, 0.90), 16)
	var on := bool(Q["on"])
	var ser: Array = (mine["ser"] as Array)
	var k := int(mine["k"])
	var lim := 1.0e9 if not B.has("pt") else float(B["pt"])
	for q in 5:
		var c := c0 + Vector2((q - 2) * gap, 0)
		h.draw_circle(c, 250.0 * px + 10, Color("#e8eaf2") if q != k or not on else Hud.GOLD, true, -1, true)
		for ring: int in [5, 6, 7, 8, 9, 10]:
			var rr := (float(g["r10"]) + (10 - ring) * float(g["step"])) * px
			h.draw_circle(c, rr, Color("#16181e"), true, -1, true)
			h.draw_arc(c, rr, 0, TAU, 48, Color(1, 1, 1, 0.42), 1.2, true)
		h.draw_arc(c, 64.8 * px, 0, TAU, 32, Hud.TEAL, 1.6, true)
		h.draw_circle(c + Vector2(0, -96), 9, Color("#30ff50") if on else Color("#ff4030"), true, -1, true)
		if q < k and float(Q["fim"]) != 0.0 and ser.size() >= k - q:
			var sc := float(ser[ser.size() - k + q])
			var hv: Vector2 = (mine["hits"] as Array)[(mine["hits"] as Array).size() - k + q] if (mine["hits"] as Array).size() >= k - q else Vector2(900, 900)
			if hv.length() < 280.0:
				h.draw_circle(c + Vector2(hv.x, -hv.y) * px, 6, Hud.CORAL if sc < 9.7 else Hud.TEAL, true, -1, true)
			h.text(c + Vector2(0, 100), ("●" if sc >= lim else "✕") if B.has("pt") else Sport.num(sc, 1), 24, Hud.GOLD if sc >= 9.7 else Hud.CORAL, "numero")
	var m: Marksman = mine["m"]
	if on and k < 5:
		var o := m.off() * 25.0
		var q := c0 + Vector2((k - 2) * gap, 0) + Vector2(o.x, -o.y) * px
		q.x = clampf(q.x, c0.x - gap * 2.5 - 10, c0.x + gap * 2.5 + 10)
		q.y = clampf(q.y + (1.0 - m.up) * 90.0, c0.y - 110, c0.y + 115)
		var col := Hud.TEAL if m.trig >= 0.45 else Color.WHITE
		h.draw_rect(Rect2(q + Vector2(-5, 0), Vector2(10, 26)), Color("#0c0d12"))
		h.draw_rect(Rect2(q + Vector2(-28, 0), Vector2(18, 26)), Color("#0c0d12", 0.92))
		h.draw_rect(Rect2(q + Vector2(10, 0), Vector2(18, 26)), Color("#0c0d12", 0.92))
		h.draw_rect(Rect2(q + Vector2(-28, -3), Vector2(56, 3)), col)
	h.hint("Espere a luz verde  ·  {b} sobe a arma  ·  {mouse} ajusta  ·  {a} em cada alvo: aperte e segure até sair" if not Ctl.held("y") else "{y} com {dir} regula a mira", h.H - 50, 22)


# ------------------------------------------------------------------ robô

func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	Ctl.bot_aim = Vector2.ZERO
	if not bool(unit[me]["alive"]) or B.is_empty():
		return
	var m: Marksman = mine["m"]
	if B["k"] != "tiros":
		if Q.is_empty() or not bool(Q["on"]) or not _in_group(mine) or int(mine["k"]) >= 5 or (bool(mine["shot"]) and B["k"] == "duelo"):
			_bot_clicks()
			return
		var u := float(Q["t"]) - float(Q["go"])
		if u < float(mine["see"]):
			return
		Ctl.bot_btn["b"] = true
		_fast_brain(mine, bot_b, dt, u)
		Ctl.bot_aim = Vector2(bot_b.want.x, -bot_b.want.y) * 25.0 / float(TG["rapido"]["step"])
		# depois de encostar no gatilho, vai até o fim
		if bool(mine.get("rep", false)):
			bot_a = false
		elif bot_b.finger > 0 or bot_a:
			bot_a = true
			Ctl.bot_btn["a"] = true
		return
	if mine["st"] != "tiro":
		return
	if bool(B.get("ens", false)) or m.up < 0.9:
		if m.trig <= 0.0 and not bot_a:
			_bot_clicks()
			if Ctl.bot_btn.has("y"):
				return
	bot_b.err = bot_b.err.lerp(_aim_for(mine), 0.02)
	bot_b.step(dt, clampf((bt - float(int(B["n"])) * HOLD_T + 14.0) / 10.0, 0.0, 1.0))
	Ctl.bot_btn["b"] = bot_b.breath
	if not bot_b.raise and m.trig <= 0.02:
		Ctl.bot_btn["x"] = true
	_bot_out(m, float(TG[tkey]["step"]) / _dist())


func _bot_out(m: Marksman, ring: float) -> void:
	Ctl.bot_aim = Vector2(bot_b.want.x, -bot_b.want.y) / ring
	# o comando chega um quadro depois: o dedo só sai do gatilho com o alívio já valendo
	if easing or m.trig <= 0.0 and bot_b.finger == 0 and not Ctl.held("a"):
		bot_a = false
		return
	if bot_b.finger == 1:
		Ctl.bot_btn["a"] = true
		bot_a = true
	elif bot_a:
		Ctl.bot_btn["a"] = true
		if m.trig > 0.06:
			Ctl.bot_btn["x"] = true


## Corrige o grupo com os cliques, um por vez.
func _bot_clicks() -> void:
	if (mine["hits"] as Array).size() < 2:
		return
	var e: Vector2 = mine["know"]
	var c := float(TG[tkey]["click"])
	var on := int(t * 60.0) % 8 < 4
	if absf(e.x) > c * 0.75:
		Ctl.bot_btn["y"] = true
		Ctl.bot_dir.x = -signf(e.x) if on else 0.0
	elif absf(e.y) > c * 0.75:
		Ctl.bot_btn["y"] = true
		Ctl.bot_dir.y = -signf(e.y) if on else 0.0


# ------------------------------------------------------------------ medida

## TIRO_CAL=1: média de tiros por força da ficha e postura, para acertar o corpo sem jogar a prova.
func _calibra() -> void:
	for k: String in ["pistola", "carabina", "joelho", "deitado", "em_pe"]:
		var key := {"pistola": "pistola", "carabina": "carabina"}.get(k, "carabina50") as String
		for f: float in [0.5, 0.7, 0.9]:
			for str2: float in [0.0, 0.8]:
				var p := P().duplicate()
				p["forca"] = f
				var R := Mente.new(p, 1, rng.seed)
				R.stress = str2
				var m := Marksman.new(k, p, R, rng)
				m.stress = str2
				var b := Marksman.Brain.new(m, R)
				var sum := 0.0
				var tm := 0.0
				var lo := 99.0
				for q in 30:
					m.ready()
					b.start()
					var u := 0.0
					while u < 60.0:
						b.step(1.0 / 60.0)
						m.tick(1.0 / 60.0, b.want, b.breath, b.finger, b.raise)
						u += 1.0 / 60.0
						if m.fired:
							break
					var d := float(TG[key]["d"])
					var sc := score_mm((m.shot * d + Vector2(rng.randfn(0, 1), rng.randfn(0, 1)) * float(TG[key]["disp"])).length(), key)
					sum += sc
					lo = minf(lo, sc)
					tm += u
					for w in 150:
						m.tick(1.0 / 60.0, Vector2.ZERO, false, 0, false)
				print("CAL %s forca %.1f aperto %.1f: media %.2f pior %.1f tempo %.1f s bpm %d" % [k, f, str2, sum / 30.0, lo, tm / 30.0, int(m.bpm)])
