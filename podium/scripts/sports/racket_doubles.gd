class_name RacketDoubles
extends RefCounted
## Duplas nos esportes de raquete: ordem de saque, de recepção e de golpe, formações, quem fica com a bola, rodízio e a escolha de quem a
## máquina joga (os dois rivais e o parceiro).
## Tênis: sacador e recebedor na diagonal, parceiros na rede; formação padrão, em I e australiana; quem está na rede cruza para cortar.
## Badminton: quem ataca joga um na frente e outro no fundo; quem levanta a peteca defende lado a lado.
## Mesa: os quatro batem sempre na mesma ordem, o saque vai da metade direita à metade direita e quem bate abre caminho para o parceiro.
## Índices em `F`: 0 jogador, 2 parceiro dele, 1 e 3 a dupla rival. Lado = índice % 2.

const FORMS := ["FORMAÇÃO PADRÃO", "FORMAÇÃO EM I", "AUSTRALIANA"]
const PEDIDO := {
	"tenis": ["PARCEIRO LIVRE", "PARCEIRO NA REDE", "PARCEIRO NO FUNDO"],
	"badminton": ["PARCEIRO LIVRE", "PARCEIRO NA FRENTE", "PARCEIRO ATRÁS"],
	"mesa": ["PARCEIRO LIVRE", "PARCEIRO ATACA", "PARCEIRO SEGURA"],
}
## Golpes que a máquina compara: botão, direcional para cima ou para baixo, profundidade, segundos até o outro bater, risco.
const OPC := {
	"voleio": ["a", 0.0, 0.72, 0.85, 0.14], "voleio_curto": ["b", 0.0, 0.15, 1.2, 0.34], "smash": ["x", 0.0, 0.62, 0.62, 0.20],
	"top": ["a", 0.0, 0.80, 1.35, 0.08], "chapada": ["x", 0.0, 0.82, 0.98, 0.30], "slice": ["b", 0.0, 0.74, 1.6, 0.06], "deixada": ["b", -1.0, 0.17, 1.6, 0.36],
	"lob": ["y", 0.0, 0.86, 2.1, 0.18],
	"drive": ["a", 0.0, 0.70, 0.56, 0.12], "loop": ["x", 0.0, 0.80, 0.48, 0.24], "flick": ["x", 0.0, 0.74, 0.46, 0.26], "cortada": ["b", 0.0, 0.36, 0.76, 0.08],
	"longa": ["b", 1.0, 0.80, 0.76, 0.12], "lateral": ["y", 0.0, 0.68, 0.62, 0.18],
	"clear": ["a", 0.0, 0.90, 1.35, 0.06], "drop": ["b", 0.0, 0.24, 1.0, 0.18], "lift": ["a", 0.0, 0.88, 1.45, 0.06], "net": ["b", 0.0, 0.10, 0.95, 0.20],
	"reta": ["x", 0.0, 0.62, 0.58, 0.16], "finta": ["y", 0.0, 0.20, 1.05, 0.24],
}

var g                                      # a prova (racket.gd)
var kind := "tenis"
var sx := [1.0, -1.0, -1.0, 1.0]           # metade (sinal de x no mundo) que cada um cobre
var form := [0, 0]                         # formação de saque de cada lado (tênis)
var ask := 0                               # pedido do jogador ao parceiro
var vez := [1, 1]                          # tênis: qual dos dois saca neste game (0 ou 1)
var order := [0, 1, 2, 3]                  # mesa: ordem dos golpes, a partir de quem saca
var opening := [0, 1, 2, 3]                # mesa: ordem do começo do game, para montar a do próximo
var flipped := false                       # mesa: já trocou a ordem de recepção no game decisivo
var court := [[0, 2], [1, 3]]              # badminton: quem está na área direita e na esquerda
var attack := [true, true]                 # badminton: frente e fundo (verdadeiro) ou lado a lado
var front := [0, 1]                        # badminton: quem joga na frente
var poach := [false, false]                # tênis: quem está na rede vai cruzar nesta bola
var cortes := 0                            # quantas vezes a rede cortou (para o relato)


func _init(game: Object) -> void:
	g = game
	kind = str(g.kind)


static func mate(i: int) -> int:
	return i ^ 2


func new_match() -> void:
	var s: int = g.server
	order = [s, 1 - s, s + 2, 3 - s]
	opening = order.duplicate()
	flipped = false
	form = [0, 0]
	court = [[0, 2], [1, 3]]
	vez = [1, 1]
	if kind == "tenis":
		# saca primeiro quem tem o melhor saque
		for k in 2:
			vez[k] = 0 if Atributos.v(g.ficha(k + 2), "saque") > Atributos.v(g.ficha(k), "saque") else 1
		novo_saque()


# ------------------------------------------------------------------ quem saca, quem recebe, quem bate

func server_of() -> int:
	match kind:
		"tenis": return int(g.server) + 2 * int(vez[g.server])
		"mesa": return order[0]
	return court[g.server][int(g.pts2[g.server]) % 2]


func receiver_of() -> int:
	var o := 1 - int(g.server)
	match kind:
		"tenis": return o + 2 * ((int(g.pts2[0]) + int(g.pts2[1])) % 2)      # um recebe no lado do 0 a 0, o outro no da vantagem
		"mesa": return order[1]
	return court[o][int(g.pts2[g.server]) % 2]


## Tênis: o saque passou para o lado `g.server`; agora saca quem não sacou da última vez.
func novo_saque() -> void:
	vez[g.server] = 1 - int(vez[g.server])


## Mesa: quem tem de bater depois de i.
func next_after(i: int) -> int:
	return order[(order.find(i) + 1) % 4]


## Mesa: quem recebia passa a sacar, e quem recebe é o parceiro de quem sacava.
func table_shift() -> void:
	order = [order[1], order[2], order[3], order[0]]


## Mesa: no game seguinte saca o outro lado, e quem recebe é quem tinha sacado para ele.
func table_next_game() -> void:
	opening = [opening[1], opening[0], opening[3], opening[2]]
	order = opening.duplicate()
	flipped = false


## Mesa: no game decisivo, quando alguém chega à metade, a dupla que recebe inverte a ordem.
func table_flip() -> void:
	flipped = true
	order = [order[0], order[3], order[2], order[1]]


## Badminton: quem sacou e fez o ponto troca de área com o parceiro e saca de novo.
func rally_won(w: int, was_server: bool) -> void:
	if kind == "badminton" and was_server:
		court[w] = [court[w][1], court[w][0]]


# ------------------------------------------------------------------ lugar de cada um no saque

## b: lado do sacador no mundo (sinal de x). Devolve a marca dos quatro.
func lugares(b: float) -> Array:
	var si: int = g.srv_i
	var ri: int = g.rcv_i
	var sm := mate(si)
	var rm := mate(ri)
	var s: float = g._sgn(si)
	var team := si % 2
	var F: Array = g.F
	var r := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	poach = [false, false]
	match kind:
		"tenis":
			_forma(team)
			var vai := -b
			r[si] = Vector3(b * 1.7, 0, 12.1 * s)
			r[sm] = Vector3(-b * 1.9, 0, 2.7 * s)
			if form[team] == 1:
				vai = b if g.rng.randf() < 0.5 else -b
				r[si] = Vector3(b * 0.55, 0, 12.1 * s)
				r[sm] = Vector3(-b * 0.12, 0, 2.5 * s)
			elif form[team] == 2:
				vai = b
				r[si] = Vector3(b * 0.55, 0, 12.1 * s)
				r[sm] = Vector3(b * 1.9, 0, 2.7 * s)
			sx[sm] = vai
			sx[si] = -vai
			r[ri] = Vector3(-b * 3.5, 0, -12.4 * s)
			r[rm] = Vector3(b * 1.9, 0, -5.9 * s)
			sx[ri] = -b
			sx[rm] = b
			for j: int in [si, ri]:
				F[j]["posz"] = 0
			for j: int in [sm, rm]:
				F[j]["posz"] = 1
			if ask == 2:
				F[2]["posz"] = 0 if not 2 in [si] else F[2]["posz"]
				if sm == 2 or rm == 2:
					r[2].z = 11.8
		"badminton":
			r[si] = Vector3(b * 0.55, 0, 2.55 * s)
			r[sm] = Vector3(-b * 0.15, 0, 4.7 * s)
			r[ri] = Vector3(-b * 1.2, 0, -2.75 * s)
			r[rm] = Vector3(b * 0.35, 0, -4.9 * s)
			attack = [true, true]
			front[si % 2] = si
			front[ri % 2] = ri
			for j in 4:
				sx[j] = signf(r[j].x)
				F[j]["posz"] = 0
		"mesa":
			r[si] = Vector3(s * 0.45, 0, 2.05 * s)
			r[sm] = Vector3(-s * 0.85, 0, 2.75 * s)
			r[ri] = Vector3(-s * 0.35, 0, -2.10 * s)
			r[rm] = Vector3(s * 0.95, 0, -2.80 * s)
	return r


## Tênis: o sinal nas costas antes do saque. A máquina varia mais quando está atrás no placar.
func _forma(team: int) -> void:
	if team == 0 and not Ctl.bot_on:
		return
	var rd = g.F[int(g.srv_i)].get("reader")
	var ad: float = rd.trait_of("adapta") if rd != null else 0.5
	var u: float = g.rng.randf()
	form[team] = 1 if u < 0.10 + 0.18 * ad else (2 if u < 0.18 + 0.26 * ad else 0)


# ------------------------------------------------------------------ cobertura

## Para onde vai quem não é da vez.
func target(j: int) -> Vector3:
	var s: float = g._sgn(j)
	var m := mate(j)
	var F: Array = g.F
	var ours: bool = int(g.hitter) % 2 == j % 2       # nosso lado acabou de bater
	var ball_x: float = g.tr[g.ih].x if int(g.ih) >= 0 and int(g.ih) < g.tr.size() else 0.0
	match kind:
		"tenis":
			var net := int(F[j]["posz"]) > 0
			var both: bool = net and int(F[m]["posz"]) > 0
			if net:
				if poach[j % 2] and ours and not both:
					return Vector3(-sx[j] * 0.9, 0, 2.3 * s)
				if ours:
					var line: bool = signf(ball_x) == sx[j] and absf(ball_x) > 1.4
					return Vector3(sx[j] * (2.7 if line else 1.35) + ball_x * 0.10, 0, (2.8 if line or not both else 3.7) * s)
				return Vector3(sx[j] * 1.9, 0, 4.2 * s)
			var back := 12.5 if int(F[j]["posz"]) == 0 else 13.9
			if int(F[m]["posz"]) > 0:
				return Vector3(sx[j] * 2.3 + ball_x * 0.22, 0, back * s)
			return Vector3(sx[j] * 2.5 + ball_x * 0.14, 0, back * s)
		"badminton":
			if attack[j % 2]:
				if front[j % 2] == j:
					return Vector3(ball_x * 0.34, 0, 2.35 * s)
				return Vector3(ball_x * 0.24, 0, 4.9 * s)
			return Vector3(sx[j] * 1.35 + ball_x * 0.18, 0, 3.9 * s)
	# mesa: quem acabou de bater abre caminho; o próximo do lado entra no centro
	var out := signf(F[j]["p"].x - F[m]["p"].x)
	if out == 0.0:
		out = 1.0 if j < 2 else -1.0
	var depois := next_after(int(g.hitter))
	var meu: int = depois if depois % 2 == j % 2 else next_after(depois)      # quem do meu lado bate a próxima
	if meu != j:
		return Vector3(clampf(F[m]["p"].x + out * 1.25, -1.75, 1.75), 0, 2.75 * s)
	return Vector3(0.0, 0, float([2.6, 2.05, 1.75][clampi(int(F[j]["posz"]) + 1, 0, 2)]) * s)


## Escolhe quem fica com a bola. c: [[índice, amostra, custo, voleio], ...]. Devolve a linha escolhida.
func pick(c: Array) -> Array:
	var best: Array = []
	var top := INF
	for q: Array in c:
		if int(q[1]) < 0:
			continue
		var j := int(q[0])
		var p: Vector3 = g.tr[int(q[1])]
		var v := float(q[2])
		match kind:
			"tenis":
				if not bool(q[3]):
					v += 0.55
				if signf(p.x) != sx[j] and absf(p.x) > 0.5 and not poach[j % 2]:
					v += 0.65
			"badminton":
				if not attack[j % 2]:
					v += 0.9 if signf(p.x) != sx[j] and absf(p.x) > 0.35 else 0.0
				elif front[j % 2] != j and absf(p.z) < 3.2:
					v += 0.5
				elif front[j % 2] == j and absf(p.z) > 4.0:
					v += 0.6
		if v < top:
			top = v
			best = q
	return best


## Depois que alguém fica com a bola: se ela é na metade do outro, os dois trocam de lado.
func assigned(j: int) -> void:
	var m := mate(j)
	var hp: Vector3 = g.tr[g.ih]
	if kind == "tenis" and int(g.rally) > 1:
		if signf(hp.x) != sx[j] and absf(hp.x) > 0.9:
			sx[j] = -sx[j]
			sx[m] = -sx[j]
		if str(g.last_name[int(g.hitter)]) == "lob" and absf(hp.z) > 9.0:
			# lob por cima: quem estava na rede recua junto, a não ser que o jogador mande
			if int(g.F[m]["posz"]) > 0 and m != 0:
				g.F[m]["posz"] = 0
		if absf(hp.z) > 9.0:
			g.F[j]["posz"] = mini(0, int(g.F[j]["posz"]))
	elif kind == "badminton" and attack[j % 2] and absf(hp.z) > 4.4 and front[j % 2] == j:
		front[j % 2] = m                # quem estava na frente recua para bater: o outro sobe


## Rodízio depois da batida de i.
func after_hit(i: int, sk: String) -> void:
	var t := i % 2
	var m := mate(i)
	var F: Array = g.F
	match kind:
		"badminton":
			if sk in ["lift", "clear", "s_longo"]:
				attack[t] = false
				attack[1 - t] = true
				sx[i] = 1.0 if F[i]["p"].x >= F[m]["p"].x else -1.0
				sx[m] = -sx[i]
			else:
				attack[t] = true
				var zi := absf(F[i]["p"].z)
				var zm := absf(F[m]["p"].z)
				front[t] = i if zi < zm else m
				var a := str(g.ficha(i)["sexo"])
				if absf(zi - zm) < 0.7 and a != str(g.ficha(m)["sexo"]):
					front[t] = i if a == "f" else m      # mistas: na dúvida, a mulher fecha a rede, a formação mais comum
				if sk == "smash" or sk == "drive":
					attack[1 - t] = false
			if t == 0 and ask > 0 and attack[0]:
				front[0] = 2 if ask == 1 else 0
		"tenis":
			poach[t] = false
			if i != 0 and int(g.rally) > 1:
				_sobe(i, sk)
			if t == 0 and ask > 0:
				F[2]["posz"] = 1 if ask == 1 else 0
			# quem está na rede decide se cruza na próxima
			var man := -1
			for j: int in [i, m]:
				if j != 0 and int(F[j]["posz"]) > 0 and int(F[mate(j)]["posz"]) <= 0:
					man = j
			if man >= 0:
				var rd = F[man]["reader"]
				var p: float = 0.08 + 0.20 * rd.trait_of("agressivo") + 0.12 * rd.trait_of("risco")
				p += (0.20 if form[t] > 0 else 0.08) if int(g.rally) == 1 else 0.0
				poach[t] = g.rng.randf() < p
				if poach[t]:
					cortes += 1


## Tênis: a máquina decide se sobe depois do golpe.
func _sobe(i: int, sk: String) -> void:
	var f: Dictionary = g.F[i]
	var hp: Vector3 = g.tr[0]
	if sk.begins_with("voleio") or sk == "smash":
		f["posz"] = 1
	elif int(f["posz"]) <= 0:
		var rd = f["reader"]
		var p: float = 0.05 + 0.30 * rd.trait_of("agressivo") + (0.15 if sk in ["slice", "chapada"] else 0.0) + (0.35 if absf(hp.z) < 9.0 else 0.0)
		f["posz"] = 1 if g.rng.randf() < p and sk != "lob" else 0


## Empurra um para fora do caminho do outro: quem vai bater tem preferência.
func apart(j: int, p: Vector3) -> Vector3:
	var o: Vector3 = g.F[mate(j)]["p"]
	var r: float = {"tenis": 0.95, "badminton": 0.85, "mesa": 0.72}[kind]
	var d := Vector3(p.x - o.x, 0, p.z - o.z)
	var l := d.length()
	if l >= r:
		return p
	if l < 0.02:
		d = Vector3(0.02 if j < 2 else -0.02, 0, 0)
		l = 0.02
	var share := 0.5
	if int(g.rcv) == j:
		share = 0.12
	elif int(g.rcv) == mate(j):
		share = 0.88
	return p + d / l * minf(r - l, 0.06) * share


# ------------------------------------------------------------------ escolha do golpe

func _opcoes(hp: Vector3) -> Array:
	match kind:
		"tenis":
			if g._e_voleio():
				return ["smash"] if hp.y > 2.0 else ["voleio", "voleio_curto"]
			return ["smash", "top"] if hp.y > 2.1 else ["top", "chapada", "slice", "deixada", "lob"]
		"mesa":
			return ["drive", "smash" if hp.y > float(g.TY) + 0.42 else ("flick" if absf(hp.z) < 1.37 else "loop"), "cortada", "longa", "lateral"]
	if hp.y >= 1.85:
		return ["clear", "smash", "drop", "finta"]
	return ["lift", "reta", "drop" if absf(hp.z) > 3.2 else "net"]


## Compara golpe e direção: quanto tira tempo de quem vai buscar, se passa ao alcance de quem está na rede, o risco e o jeito de quem bate.
## L regula só o olho: quem lê pior erra mais a conta. Devolve [botão, direcional].
func escolhe(j: int, hp: Vector3, q: float, L: float) -> Array:
	var c: Dictionary = g.c
	var hw := float(c["hw"])
	var hl := float(c["hl"])
	var s: float = -float(g._sgn(j))
	var foes := [1 - j % 2, 3 - j % 2]
	if kind == "mesa":
		foes = [next_after(j)]
	var f: Dictionary = g.F[j]
	var rd = f.get("reader")
	var agr: float = rd.trait_of("agressivo") if rd != null else 0.5
	var ris: float = rd.trait_of("risco") if rd != null else 0.5
	var urg: float = rd.urgency if rd != null else 0.0
	var blur := lerpf(0.34, 0.07, clampf(L, 0.0, 1.0))
	var s_in: float = g.spin_now.x if kind == "mesa" else 0.0
	var ultimo := str(g.last_name[j])
	var best := ["a", Vector2.ZERO]
	var top := -INF
	for n: String in _opcoes(hp):
		var o: Array = OPC[n]
		for u: float in [-0.95, -0.5, 0.0, 0.5, 0.95]:
			var land := Vector3(u * 0.84 * hw, 0, s * float(o[2]) * hl)
			var folga := 9.0
			var corta := false
			for k: int in foes:
				var op: Vector3 = g.F[k]["p"] + g.F[k]["v"] * 0.16
				var z := land.z
				if kind == "tenis" and absf(z) > 6.0:
					z = s * maxf(absf(z) + 1.5, minf(absf(op.z), 14.0))
				elif kind == "mesa":
					z = s * maxf(1.6, minf(absf(op.z), 3.0))
				var d := maxf(0.0, Vector2(land.x - op.x, (z - op.z) * 0.85).length() - float(c["reach"]))
				folga = minf(folga, d / float(c["run"]) + 0.22 - float(o[3]))
				if kind == "tenis" and n != "lob" and absf(op.z) < 6.0:
					var x := lerpf(hp.x, land.x, clampf((op.z - hp.z) / (land.z - hp.z), 0.0, 1.0))
					corta = corta or absf(x - op.x) < 1.25
				elif kind == "badminton" and n in ["clear", "lift", "reta"] and absf(op.z) < 3.0:
					corta = corta or n == "reta" and absf(lerpf(hp.x, land.x, 0.4) - op.x) < 0.8
			var v := clampf(folga * (1.0 if kind != "mesa" else 1.7), -0.7, 0.8)
			v -= float(o[4]) * (1.5 - 1.1 * q) * (1.25 - 0.7 * ris - 0.25 * urg) + 0.09 * absf(u) * (1.3 - q)
			if corta:
				v -= 0.55
			if n == ultimo:
				v -= 0.10                          # quem repete o golpe fica fácil de ler
			match kind:
				"tenis":
					if n == "lob" and minf(absf(g.F[foes[0]]["p"].z), absf(g.F[foes[1]]["p"].z)) > 6.0:
						v -= 0.4
					if n == "chapada":
						v -= 0.10 + 0.05 * maxf(0.0, absf(hp.z) - 9.0) * (1.2 - agr) + 0.25 * maxf(0.0, 0.9 - hp.y)
					elif n == "top" and int(g.rally) > 0:
						v += 0.05
				"badminton":
					if n in ["clear", "lift"]:
						v -= 0.04 + 0.16 * agr                     # levantar entrega o ataque
						v += 0.10 + 0.30 * maxf(0.0, 1.4 - hp.y) + (0.16 if absf(g.F[foes[0]]["p"].z) < 3.6 and absf(g.F[foes[1]]["p"].z) < 4.2 else 0.0)
					elif n == "reta":
						v -= 0.10 + 0.55 * maxf(0.0, 1.8 - hp.y)          # peteca abaixo da fita: reta sobe na mão do outro
					elif n == "net":
						v += 0.10
					elif n == "smash":
						v += 0.30 * agr + 0.12 - 0.12 * maxf(0.0, absf(hp.z) - 4.6)
						v += 0.10 if absf(u) < 0.6 else 0.0         # no meio dos dois, os dois hesitam
				"mesa":
					if s_in < -0.4:
						v += {"cortada": 0.18, "longa": 0.12, "drive": -0.34, "loop": 0.10}.get(n, 0.0)
					elif s_in > 0.4:
						v += {"cortada": -0.36, "longa": -0.36, "drive": 0.14, "loop": 0.10}.get(n, 0.0)
					v += (0.12 if n in ["loop", "smash", "flick"] else 0.0) * agr
					if j == 2 and ask > 0:
						v += (0.18 if ask == 1 else -0.18) * (1.0 if n in ["loop", "smash", "flick"] else -0.6)
			v += g.rng.randfn(0.0, blur)
			if v > top:
				top = v
				best = [o[0], Vector2(u, float(o[1]))]
	return best
