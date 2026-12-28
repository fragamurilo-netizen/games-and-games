class_name Boxe
extends RefCounted
## O que só o boxe tem: queixo, desgaste do corpo, abalo, clinche, alcance e a cabeça do pugilista que a máquina joga.
## Nenhum número aqui cresce com a dificuldade além de leitura, reação e escolha: o soco vale o mesmo para os dois.

## Estilos, pela personalidade em `Rival`. dist: distância a mais que ele procura; jab, direto, gancho, uper: gosto por golpe; corpo: gosto
## por bater embaixo; guarda, sai: como se defende; contra: espera para responder; finta e clinche: quanto usa; roda: quanto gira.
const ESTILO := {
	"pressao": {"n": "PRESSÃO", "f": "encurta, bate no corpo e não deixa respirar", "dist": -0.10, "jab": 0.00, "direto": 0.04, "gancho": 0.16, "uper": 0.10, "corpo": 0.20, "sai": 0.30, "contra": 0.0, "finta": 0.10, "clinche": 0.10, "roda": 0.3, "ritmo": 1.25},
	"contra": {"n": "CONTRAGOLPE", "f": "faz você errar e responde com o direto", "dist": 0.16, "jab": 0.04, "direto": 0.16, "gancho": 0.04, "uper": 0.00, "corpo": 0.00, "sai": 0.62, "contra": 0.8, "finta": 0.24, "clinche": 0.25, "roda": 0.8, "ritmo": 0.75},
	"tecnico": {"n": "BOXEADOR DE DISTÂNCIA", "f": "jab, pernas e pontos: nunca fica parado", "dist": 0.20, "jab": 0.20, "direto": 0.06, "gancho": -0.02, "uper": -0.08, "corpo": 0.04, "sai": 0.55, "contra": 0.4, "finta": 0.30, "clinche": 0.30, "roda": 1.0, "ritmo": 1.0},
	"explosivo": {"n": "PEGADOR", "f": "procura o golpe que acaba a luta, e cansa", "dist": 0.0, "jab": -0.10, "direto": 0.16, "gancho": 0.16, "uper": 0.14, "corpo": -0.04, "sai": 0.35, "contra": 0.2, "finta": 0.12, "clinche": 0.20, "roda": 0.3, "ritmo": 1.0},
	"muralha": {"n": "GUARDA FECHADA", "f": "anda por trás da guarda e responde curto", "dist": -0.04, "jab": 0.04, "direto": 0.02, "gancho": 0.12, "uper": 0.08, "corpo": 0.14, "sai": 0.14, "contra": 0.6, "finta": 0.06, "clinche": 0.15, "roda": 0.2, "ritmo": 0.85},
	"estrategista": {"n": "ESTRATEGISTA", "f": "estuda o seu hábito e muda de plano a cada round", "dist": 0.08, "jab": 0.10, "direto": 0.08, "gancho": 0.04, "uper": 0.04, "corpo": 0.08, "sai": 0.45, "contra": 0.5, "finta": 0.36, "clinche": 0.30, "roda": 0.7, "ritmo": 0.95},
	"instavel": {"n": "IMPREVISÍVEL", "f": "ângulos estranhos e trocas de ritmo", "dist": 0.04, "jab": 0.02, "direto": 0.08, "gancho": 0.10, "uper": 0.12, "corpo": 0.06, "sai": 0.50, "contra": 0.3, "finta": 0.42, "clinche": 0.15, "roda": 0.9, "ritmo": 1.15},
}

var g                               # a prova (fight.gd)
var E: Dictionary = ESTILO["tecnico"]
var clinches := [0, 0]              # no round
var avisos := [0, 0]
var preso := 0.0
var quem := 0


func _init(game: Object) -> void:
	g = game


func nova_luta() -> void:
	E = ESTILO.get(g.reader.key, ESTILO["tecnico"])
	avisos = [0, 0]


func novo_round() -> void:
	clinches = [0, 0]
	for f: Dictionary in g.F:
		f["abal"] = 0.0
		# o intervalo devolve parte do corpo, nunca tudo
		f["corpo"] = float(f.get("corpo", 0.0)) * (0.62 if str(f["plan"]) == "recuperar" else 0.78)


func ficha(i: int) -> Dictionary:
	return g.P() if i == 0 else g.foe_p()


## Força do soco: a especialidade de quem bate em volta da média, igual para os dois lados.
func poder(i: int) -> float:
	return 1.12 * Atributos.k(ficha(i), "poder", 0.13)


## Alcance: braço de quem bate contra o tronco de quem leva. Vem da altura dos dois corpos.
func alcance(i: int) -> float:
	var a: float = (g.F[i]["a"] as Athlete).height()
	var b: float = (g.F[1 - i]["a"] as Athlete).height()
	return clampf(1.0 + 0.5 * (a / maxf(b, 1.0) - 1.0), 0.95, 1.05)


func pernas(i: int) -> float:
	var f: Dictionary = g.F[i]
	return Atributos.k(ficha(i), "pes", 0.10) * (0.55 if float(f.get("abal", 0.0)) > 0.0 else 1.0) * lerpf(1.0, 0.84, float(f.get("corpo", 0.0)) / 100.0)


## O fôlego que ainda cabe: o corpo castigado respira menos.
func teto(i: int) -> float:
	return 100.0 - 0.48 * float(g.F[i].get("corpo", 0.0))


## Um golpe limpo entrou. Devolve verdadeiro se derruba.
func entrou(i: int, dm: float, low: bool, seco: bool) -> bool:
	var o: Dictionary = g.F[1 - i]
	if low:
		o["corpo"] = minf(100.0, float(o.get("corpo", 0.0)) + dm * 1.7)
		return false
	var queixo := 9.4 * Atributos.k(ficha(1 - i), "queixo", 0.22) * lerpf(0.72, 1.0, float(o["hp"]) / 100.0)
	if dm < queixo or not seco:
		return false
	if float(o.get("abal", 0.0)) > 0.0 and float(o["hp"]) < 52.0:
		return true                        # abalado e leva outro golpe seco: vai à lona
	o["abal"] = 2.6
	o["gd"] = false
	g.hud.pop("ABALOU!" if i == 0 else "VOCÊ SENTIU!", Hud.GOLD if i == 0 else Hud.CORAL, Vector2(g.hud.W * 0.5, g.hud.H * 0.30), 1.4)
	g.cheer(0.9)
	g.note("abalo %d (%.1f)" % [1 - i, dm])
	return false


func passa(dt: float) -> void:
	for i in 2:
		var f: Dictionary = g.F[i]
		f["abal"] = maxf(0.0, float(f.get("abal", 0.0)) - dt)
		f["sta"] = minf(float(f["sta"]), teto(i))


## Corpo de quem está abalado: a cabeça pende e o quadril cede fora do ritmo das pernas.
func balanca(a: Athlete, f: Dictionary) -> void:
	var w := smoothstep(0.0, 0.5, float(f["abal"]))
	var u: float = g.t * 5.2
	a.layers = {1: Vector3(5.0 + 4.0 * sin(u), 0, 7.0 * sin(u * 0.71)) * w, 2: Vector3(4.0, 0, 6.0 * sin(u * 0.71 + 0.6)) * w, 4: Vector3(10.0, 0, 9.0 * sin(u * 0.63)) * w}


# ------------------------------------------------------------------ clinche

func pode_clinche(i: int) -> bool:
	var f: Dictionary = g.F[i]
	return g.st == "luta" and f["st"] == "livre" and (f["pos"] as Vector3).distance_to(g.F[1 - i]["pos"]) < 1.12 and not g.F[1 - i]["st"] in ["queda", "caido"]


## Agarra para respirar. O árbitro manda separar; a terceira vez no round vira advertência, e a advertência tira ponto.
func clinche(i: int) -> void:
	quem = i
	preso = 0.0
	clinches[i] += 1
	g.st = "clinche"
	g.st_t = 0.0
	g.note("clinche %d" % i)
	for f: Dictionary in g.F:
		f["st"] = "livre"
		f["buf"] = ""
		f["combo"] = 0
		f["vel"] = Vector3.ZERO
		f["gd"] = false
		f["contra"] = 0.0
		f["empurrao"] = Vector3.ZERO
		var a: Athlete = f["a"]
		a.layers = {}
		a.hip_offset = Vector3.ZERO
		a.play("guarda", {"blend": 0.15})


func passo_clinche(dt: float) -> void:
	var A: Dictionary = g.F[0]
	var B: Dictionary = g.F[1]
	var d: Vector3 = (B["pos"] as Vector3) - (A["pos"] as Vector3)
	d.y = 0.0
	var L := d.length()
	var u := d / maxf(L, 0.01)
	var tt: float = g.st_t
	var solta := 1.35
	var quer := 0.56 if tt < solta else 1.75
	var v := clampf((L - quer) * (6.0 if tt < solta else 3.2), -1.7, 1.7) * dt * 0.5
	var lim: float = g.lim
	for i in 2:
		var f: Dictionary = g.F[i]
		var s := 1.0 if i == 0 else -1.0
		var p: Vector3 = (f["pos"] as Vector3) + u * v * s
		f["pos"] = Vector3(clampf(p.x, -lim, lim), p.y, clampf(p.z, -lim, lim))
		f["vel"] = u * (v / maxf(dt, 0.001)) * s
		f["sta"] = minf(teto(i), float(f["sta"]) + dt * (15.0 if i == quem else 9.0))
		var a: Athlete = f["a"]
		var op: Athlete = g.F[1 - i]["a"]
		var w := smoothstep(0.0, 0.25, tt) * (1.0 - smoothstep(solta, solta + 0.25, tt))
		# os braços passam por cima dos ombros e a cabeça encosta ao lado da outra
		var o2 := op.to_global(Vector3(0.20, 0, -0.10))
		var o1 := op.to_global(Vector3(-0.20, 0, -0.10))
		var y := op.bone_pos(2).y + 0.10
		a.ik = {"mao_e": {"pos": a.to_local(Vector3(o1.x, y, o1.z)), "w": 0.9 * w}, "mao_d": {"pos": a.to_local(Vector3(o2.x, y - 0.14, o2.z)), "w": 0.9 * w}}
		a.layers = {1: Vector3(13.0, 0, 4.0) * w, 2: Vector3(9.0, 0, 5.0) * w, 4: Vector3(4.0, 22.0, 12.0) * w}
	if tt >= solta and preso == 0.0:
		preso = 1.0
		g.hud.pop("BREAK!", Hud.WHITE, Vector2(g.hud.W * 0.5, g.hud.H * 0.36), 0.8)
		Sfx.play("apito", 0.35)
		PropsLutas.ref_sign(g.ref_st, "frente", 0.8)
		if clinches[quem] >= 3:
			clinches[quem] = 0
			avisos[quem] += 1
			for j: Array in g.judges:
				j[quem] -= 1
			g.hud.say("ADVERTÊNCIA", "%s segura demais: menos um ponto em cada cartão" % g.name_of(ficha(quem)), Hud.CORAL if quem == 0 else Hud.TEAL, 1.6)
			g.note("advertencia %d" % quem)
	if tt > solta + 0.25 and (L > 1.6 or tt > solta + 1.0):
		for f: Dictionary in g.F:
			f["st"] = "livre"
			(f["a"] as Athlete).ik = {}
			(f["a"] as Athlete).layers = {}
			f["fase"] = "sai"
			f["fase_t"] = g.t + 0.5
		g.st = "luta"


# ------------------------------------------------------------------ cabeça do rival

## Qual soco e em que altura, pelo que está aberto agora e pelo hábito de quem joga. Devolve [botão, embaixo].
func escolhe(d: float, estuda: bool) -> Array:
	var f: Dictionary = g.F[1]
	var o: Dictionary = g.F[0]
	var rd: Rival = g.reader
	var op := {}
	var risco := {}
	var nomes := {"a": "jab", "b": "direto", "x": "gancho", "y": "uper"}
	var sta := float(f["sta"])
	for k: String in nomes:
		var m: Dictionary = g.AT[k]
		if d > float(m["reach"]) * alcance(1) + 0.24:
			continue
		for low: bool in [false, true]:
			var v: float = 0.30 + float(E[nomes[k]]) + 0.018 * float(m["dmg"]) + (float(E["corpo"]) if low else 0.0)
			# onde a guarda está, ou costuma estar
			if o["gd"]:
				v += -0.42 if bool(o["gl"]) == low else 0.30
			else:
				v += 0.24 * (rd.expects("high", "guard") - rd.expects("low", "guard")) * (1.0 if low else -1.0)
			# esquiva preferida: o mergulho morre no uper, o pêndulo no gancho e o recuo no golpe ao corpo com passo
			v += 0.34 * rd.expects("mergulho", "dodge") * (1.0 if k == "y" or low else -0.7)
			v += 0.30 * rd.expects("pendulo", "dodge") * (1.0 if k == "x" or low else -0.6)
			v += 0.22 * rd.expects("recuo", "dodge") * (0.6 if k == "a" else -0.4)
			if o["st"] == "golpe":
				v += 0.20 if o["hit"] else (0.10 if k == "a" else -0.16)
			if o["st"] == "dor" or float(o.get("abal", 0.0)) > 0.0:
				v += 0.022 * float(m["dmg"]) * (0.4 if low else 1.0)
			if int(o["rope"]) > 0 and k in ["x", "y"]:
				v += 0.14
			if float(f["contra"]) > 0.0:
				v += 0.20 if k == "b" else (0.10 if k == "x" else -0.10)
			if estuda:
				v += 0.45 if k == "a" and not low else -0.25
			v -= float(m["sta"]) / (sta + 12.0) * 1.1
			if float(o.get("corpo", 0.0)) > 45.0 and low:
				v += 0.10
			var id := k + ("v" if low else "")
			op[id] = v
			risco[id] = {"a": 0.0, "b": 0.4, "x": 0.7, "y": 0.9}[k]
	if op.is_empty():
		return []
	var r := rd.choose(op, risco)
	return [r.left(1), r.ends_with("v")]


## Continua a combinação? Olha o que abriu: guarda em cima, corpo embaixo.
func emenda() -> Array:
	var f: Dictionary = g.F[1]
	var L: float = g.lv()
	var p := (0.22 + 0.48 * L) * float(E["ritmo"]) * (1.0 if int(f["landed"]) > 0 else 0.55)
	if float(g.F[0].get("abal", 0.0)) > 0.0:
		p += 0.35
	if g.rng.randf() > p or float(f["sta"]) < 26.0:
		return []
	return escolhe((f["pos"] as Vector3).distance_to(g.F[0]["pos"]) + 0.05, false)


## Quer agarrar agora?
func quer_clinche() -> bool:
	var f: Dictionary = g.F[1]
	if clinches[1] >= 2 or not pode_clinche(1):
		return false
	var ruim := 0.0
	if float(f.get("abal", 0.0)) > 0.0:
		ruim = 0.70
	elif float(f["sta"]) < 18.0:
		ruim = 0.22
	return g.rng.randf() < ruim * (0.4 + 2.0 * float(E["clinche"])) * (0.4 + 0.6 * g.lv())
