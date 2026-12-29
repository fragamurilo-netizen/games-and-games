extends FieldEvent
## Provas aéreas julgadas: saltos ornamentais (plataforma, trampolim de 3 m, plataforma sincronizada), ginástica de
## trampolim e salto sobre a mesa.
##
## O jogador monta a lista antes (saltos de grupos diferentes, série de dez elementos, dois saltos de famílias
## diferentes) e executa cada um: impulso no anel, {a} segurado gira na posição do salto, {x} segurado faz a pirueta,
## soltar abre, e {a} de novo perto do fim fecha a entrada na água / crava a chegada / para na lona.
## Os rivais jogam o mesmo jogo: cada apresentação (Act) roda a mesma simulação com uma mão de IA no lugar dos
## botões; os que saltam perto da vez do jogador aparecem em cena, os outros são simulados sem imagem.

# ------------------------------------------------------------------ catálogos

# Saltos ornamentais: código, nome, grupo, meias-voltas, meias-piruetas, posições, onde (p plataforma, t trampolim),
# sentido do giro (1 para a frente do corpo), de costas para a água
const DIVES := [
	["101", "Salto de frente", 1, 1, 0, "ABC", "pt", 1, false],
	["103", "Mortal e meio à frente", 1, 3, 0, "BC", "pt", 1, false],
	["105", "Duplo e meio à frente", 1, 5, 0, "BC", "pt", 1, false],
	["107", "Triplo e meio à frente", 1, 7, 0, "BC", "pt", 1, false],
	["109", "Quádruplo e meio à frente", 1, 9, 0, "C", "p", 1, false],
	["201", "Salto de costas", 2, 1, 0, "ABC", "pt", -1, true],
	["203", "Mortal e meio de costas", 2, 3, 0, "BC", "pt", -1, true],
	["205", "Duplo e meio de costas", 2, 5, 0, "BC", "pt", -1, true],
	["207", "Triplo e meio de costas", 2, 7, 0, "BC", "p", -1, true],
	["301", "Pontapé à lua", 3, 1, 0, "ABC", "pt", -1, false],
	["303", "Pontapé à lua com mortal e meio", 3, 3, 0, "BC", "pt", -1, false],
	["305", "Pontapé à lua com duplo e meio", 3, 5, 0, "BC", "pt", -1, false],
	["307", "Pontapé à lua com triplo e meio", 3, 7, 0, "C", "p", -1, false],
	["401", "Revirado", 4, 1, 0, "BC", "pt", 1, true],
	["403", "Revirado com mortal e meio", 4, 3, 0, "BC", "pt", 1, true],
	["405", "Revirado com duplo e meio", 4, 5, 0, "BC", "pt", 1, true],
	["407", "Revirado com triplo e meio", 4, 7, 0, "BC", "p", 1, true],
	["5132", "Mortal e meio à frente com uma pirueta", 5, 3, 2, "D", "pt", 1, false],
	["5152", "Duplo e meio à frente com uma pirueta", 5, 5, 2, "B", "pt", 1, false],
	["5154", "Duplo e meio à frente com duas piruetas", 5, 5, 4, "B", "pt", 1, false],
	["5233", "Mortal e meio de costas com pirueta e meia", 5, 3, 3, "D", "pt", -1, true],
	["5253", "Duplo e meio de costas com pirueta e meia", 5, 5, 3, "B", "pt", -1, true],
	["5255", "Duplo e meio de costas com duas piruetas e meia", 5, 5, 5, "B", "p", -1, true],
	["614", "Equilíbrio com duplo mortal à frente", 6, 4, 0, "BC", "p", 1, false],
	["624", "Equilíbrio com duplo mortal de costas", 6, 4, 0, "BC", "p", -1, true],
	["626", "Equilíbrio com triplo mortal de costas", 6, 6, 0, "BC", "p", -1, true],
]
const GRP := ["", "Frente", "Costas", "Pontapé à lua", "Revirado", "Parafuso", "Equilíbrio"]
const POSN := {"A": "estendido", "B": "carpado", "C": "grupado", "D": "livre"}

# Ginástica de trampolim: nome, meias-voltas, sentido, piruetas, posição, dificuldade
const BEDS := [
	["Mortal de costas grupado", 2, -1, 0.0, "C", 0.5],
	["Mortal de costas carpado", 2, -1, 0.0, "B", 0.6],
	["Mortal de costas estendido", 2, -1, 0.0, "A", 0.6],
	["Mortal à frente com meia pirueta", 2, 1, 0.5, "B", 0.6],
	["Mortal de costas com pirueta", 2, -1, 1.0, "A", 0.7],
	["Mortal à frente com pirueta e meia", 2, 1, 1.5, "A", 0.8],
	["Duplo de costas grupado", 4, -1, 0.0, "C", 1.0],
	["Duplo à frente com meia pirueta grupado", 4, 1, 0.5, "C", 1.1],
	["Duplo de costas carpado", 4, -1, 0.0, "B", 1.2],
	["Duplo de costas com pirueta", 4, -1, 1.0, "C", 1.2],
	["Duplo à frente com meia pirueta carpado", 4, 1, 0.5, "B", 1.3],
	["Duplo à frente com pirueta e meia", 4, 1, 1.5, "B", 1.4],
	["Duplo de costas com dupla pirueta", 4, -1, 2.0, "A", 1.5],
	["Triplo de costas grupado", 6, -1, 0.0, "C", 1.6],
	["Triplo à frente com meia pirueta", 6, 1, 0.5, "C", 1.7],
	["Duplo de costas com tripla pirueta", 4, -1, 3.0, "A", 1.8],
]
# Salto sobre a mesa: nome, família, graus até a chegada, meias-piruetas, posição, valor de dificuldade
const VAULTS := [
	["Reversão com mortal grupado", "rev", 720.0, 0, "C", 4.0],
	["Reversão com mortal carpado", "rev", 720.0, 0, "B", 4.4],
	["Reversão com mortal e pirueta e meia", "rev", 720.0, 3, "A", 5.4],
	["Tsukahara grupado", "tsu", 720.0, 0, "C", 3.4],
	["Tsukahara carpado", "tsu", 720.0, 0, "B", 3.8],
	["Tsukahara estendido com pirueta", "tsu", 720.0, 2, "A", 4.6],
	["Tsukahara estendido com dupla pirueta", "tsu", 720.0, 4, "A", 5.2],
	["Yurchenko grupado", "yur", 720.0, 0, "C", 3.2],
	["Yurchenko estendido", "yur", 720.0, 0, "A", 4.0],
	["Yurchenko com pirueta", "yur", 720.0, 2, "A", 4.4],
	["Yurchenko com dupla pirueta", "yur", 720.0, 4, "A", 5.0],
	["Yurchenko com duas piruetas e meia", "yur", 720.0, 5, "A", 5.4],
]
const FAM := {"rev": "Reversão", "tsu": "Tsukahara", "yur": "Yurchenko"}

const OPEN := {"hip": Vector3.ZERO, "spine": Vector3(-4, 0, 0), "head": Vector3(-6, 0, 0), "al": Vector3(176, 2, 0), "ar": Vector3(176, 2, 0), "el": 2.0, "er": 2.0, "tl": Vector3(0, 0, 0), "tr": Vector3(0, 0, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0}
const DOWN := {"hip": Vector3.ZERO, "spine": Vector3(-2, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(10, 6, 0), "ar": Vector3(10, 6, 0), "el": 6.0, "er": 6.0, "tl": Vector3(2, 0, 0), "tr": Vector3(2, 0, 0), "kl": 2.0, "kr": 2.0, "alk": 50.0, "ark": 50.0}
const TUCK := {"hip": Vector3.ZERO, "spine": Vector3(52, 0, 0), "head": Vector3(26, 0, 0), "al": Vector3(62, 8, 0), "ar": Vector3(62, 8, 0), "el": 58.0, "er": 58.0, "tl": Vector3(128, 5, 0), "tr": Vector3(128, 5, 0), "kl": 134.0, "kr": 134.0, "alk": 50.0, "ark": 50.0}
const PIKE := {"hip": Vector3.ZERO, "spine": Vector3(48, 0, 0), "head": Vector3(20, 0, 0), "al": Vector3(96, 2, 0), "ar": Vector3(96, 2, 0), "el": 14.0, "er": 14.0, "tl": Vector3(118, 1, 0), "tr": Vector3(118, 1, 0), "kl": 2.0, "kr": 2.0, "alk": 55.0, "ark": 55.0}
const LAYOUT := {"hip": Vector3.ZERO, "spine": Vector3(-10, 0, 0), "head": Vector3(-8, 0, 0), "al": Vector3(8, 84, 0), "ar": Vector3(8, 84, 0), "el": 3.0, "er": 3.0, "tl": Vector3(-6, 0, 0), "tr": Vector3(-6, 0, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0}
const TWIST := {"hip": Vector3.ZERO, "spine": Vector3(-2, 0, 0), "head": Vector3(4, 20, 0), "al": Vector3(70, -22, 0), "ar": Vector3(62, -18, 0), "el": 118.0, "er": 122.0, "tl": Vector3(2, 0, 0), "tr": Vector3(2, 0, 0), "kl": 2.0, "kr": 2.0, "alk": 55.0, "ark": 55.0}
const KSPIN := {"C": 3.2, "B": 2.5, "A": 1.8, "D": 2.5}
const KTW := 1.25                  # giro do mortal durante a pirueta (corpo reto, braços fechados)
const RIP_OK := 0.24               # janela (s de voo) do segundo {a}: entrada, cravada ou parada
const RIP_LATE := 0.42
const ZT := 2.0                    # mesa de salto: centro do tampo em z
const BED_HX := 1.15               # meia largura e meio comprimento da lona
const BED_HZ := 2.2
const ZONE_HX := 0.54              # zona de salto (quadro vermelho)
const ZONE_HZ := 1.08


## Um corpo no ar: só números. Quem manda são os botões (jogador) ou a IA; a pose é montada à parte.
class Fly:
	var a: Athlete
	var ox := 0.0                  # deslocamento lateral (dupla)
	var pos := "C"
	var sgn := 1.0
	var back := false
	var ang := 0.0
	var target := 540.0
	var ws := 100.0
	var K := 3.2
	var tuck := 0.0
	var timing := 0.0
	var tw := 0.0                  # meias-piruetas feitas
	var tw_goal := 0.0
	var tw_rate := 1.0
	var twk := 0.0                 # quanto do corpo está na pose de pirueta
	var auto_tw := false
	var roll0 := 0.0
	var T := 1.6
	var air_t := 0.0
	var org := Vector3.ZERO
	var v0 := Vector3.ZERO
	var com := Vector3.ZERO
	var q := 0.0
	var opened := false
	var tucked := false
	var rip := 0                   # 0 não apertou, 1 na hora, -1 cedo
	var rip_on := true
	var live := false              # já saiu
	var over := false              # já chegou
	var err := 0.0
	var twe := 0.0
	var t_go := 0.0
	var t_in := 0.0
	var plan := {"err": 0.0, "rip": true, "twe": 0.0, "dq": 0.0}
	var ai_open := false
	var lead := 1.0                # quadros de antecedência da IA (o robô de teste passa pelo controle: 2)
	var prev_a := false
	var award := 0.0
	var boia := false              # já voltou à superfície


## Uma apresentação: um salto ornamental (um ou dois atletas), uma série de trampolim ou um salto sobre a mesa.
class Act:
	var i := 0
	var ai := false
	var ghost := false             # simulado sem imagem
	var skill := 0.6
	var st := "pronto"
	var t := 0.0
	var clock := 0.0
	var fl: Array = []
	var tr: Dictionary = {}
	var list: Array = []
	var k := 0
	var ring := -1.0
	var over := false
	var reagiu := false
	var pts := 0.0
	var res: Dictionary = {}
	var pa := false                # botões no quadro anterior
	var pl := false
	var pr := false
	# saltos ornamentais
	var hq := 0.0
	var bal := 0.0
	var balv := 0.0
	var bal_sum := 0.0
	var bal_n := 0
	var qpress := -1.0
	var sync_sum := 0.0
	var sync_n := 0
	var cnt := 0
	# trampolim de ginástica
	var T := 1.0
	var bp := Vector2.ZERO
	var bv := Vector2.ZERO
	var D := 0.0
	var ded := 0.0
	var tof := 0.0
	var hd := 0.0
	var e_prev := 0.0
	var fell := false
	var warm := 0
	var stuck := false
	var last_pts := 0.0
	# mesa
	var z := 0.0
	var v := 0.0
	var side := 0
	var qa := 0.0
	var qr := 0.0
	var qb := -1.0
	var sv := 0.0


var kind := "plataforma"
var duo := false
var cat: Array = []                # catálogo desta prova
var my_rows: Array = []            # lista do jogador: [[índice no catálogo, posição], ...]
var lb_on := false
var lb_row := 0
var lb_t := 0.0
var preset := 0
var lists: Dictionary = {}         # listas dos rivais (por índice)
var cur: Act = null                # apresentação do jogador
var rv: Act = null                 # rival em cena
var view: Act = null               # quem a câmera segue
var p0 := Vector3.ZERO
var H0 := 10.0
var fx: Array = []                 # respingos (um por atleta)
var dust: GPUParticles3D
var board: Node3D
var collar: Node3D
var bend := 0.0
var bendv := 0.0
var bend_free := true
var water: AguaPiscina
var sb: Dictionary = {}            # placar físico
var faces: Array = []
var ticker: Array = []             # últimos resultados (texto do grafismo)
var finalists: Array = []
var spot := 0.0
var folga := 1.0                   # janelas do jogador: cansaço e aquecimento no individual geral
var bot_list := -1
var bot_mao := 0.8                 # mão do robô de teste, sorteada por prova
var listed := false
var _dq_key := ""
var _dq_val := 0.0


func A(i := -1) -> Athlete:
	if ath.is_empty():
		return null                # simulação sem cena (individual geral)
	var k := me if i < 0 else i
	return ath[k * 2] if duo else ath[k]


func mate(i: int) -> Athlete:
	return ath[i * 2 + 1] if duo else null


func _casting() -> Array:
	if not ev["p"].get("dupla", false):
		return super._casting()
	var out: Array = []
	for p: Dictionary in people:
		out.append([p, str(ev["kit"])])
		out.append([Roster.mates(p, 1, "ginasta")[0], str(ev["kit"])])
	return out


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	duo = bool(ev["p"].get("dupla", false))
	tries = int(ev["p"].get("rodadas", 4))
	span = ev["p"]["faixa"]
	sum_mode = kind in ["plataforma", "trampolim"]
	unit = "pontos"
	dec = 2 if kind != "mesa" else 3
	foul_chance = 0.0
	quiet = true
	wait_len = 0.9
	hype_base = 0.16
	final_fmt = true
	cut_on = kind == "cama"
	cut_at = 1
	cut_n = 5
	for a in ath:
		a.visible = false
	match kind:
		"plataforma", "trampolim":
			for e: Array in DIVES:
				if ("p" if kind == "plataforma" else "t") in str(e[6]):
					cat.append(e)
			_pool()
		"cama":
			cat = BEDS
			_gym_cama()
		"mesa":
			cat = VAULTS
			_gym_mesa()
	A().visible = true
	if duo:
		mate(me).visible = true
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%d" % [ev["id"], int(rng.seed)])
	bot_mao = 0.76 + 0.12 * r.randf()
	r.seed = int(P()["semente"]) + 5
	folga = float(ev["p"].get("folga", 1.0))
	preset = [2, 0, 1][clampi(int(ev["p"].get("plano", 1)), 0, 2)]
	my_rows = _auto_list([0.5, 0.85, 0.15][preset], r)
	_intro_pose()


## A lista é montada antes de a disputa começar (no trampolim, de novo antes da final).
func _play() -> void:
	if not listed:
		_lb_open()
		_intro_pose()
		return
	super._play()


# ------------------------------------------------------------------ listas

## Grau de dificuldade calculado: meias-voltas, posição, grupo, piruetas e altura (aproxima a tabela oficial).
func _dd(e: Array, pos: String) -> float:
	var h := int(e[3])
	var g := int(e[2])
	var d: float = {1: 1.0, 2: 1.3, 3: 1.5, 4: 1.9, 5: 2.1, 6: 2.5, 7: 2.7, 9: 3.7}[h]
	if pos == "B" or pos == "D":
		d += 0.1 if h <= 3 else (0.2 if h <= 5 else 0.3)
	elif pos == "A":
		d += 0.3
	var bk: bool = e[8]
	if g == 6:
		d += 0.8 if bk else 0.3
	elif g == 3:
		d += 0.2 if h <= 3 else 0.7
	elif g == 4:
		d += 0.1 if h <= 3 else (0.4 if h <= 5 else 0.5)
	elif bk:
		d += 0.1 if h <= 3 else 0.6
	if int(e[4]) > 0:
		d += 0.05 + 0.1 * int(e[4])
	if kind == "trampolim":
		d += 0.1 * maxi(0, h - 4)
	return snappedf(d, 0.1)


## Salto pronto para executar a partir de uma linha da lista.
func _trick(row: Array, fixed_dd := -1.0) -> Dictionary:
	var e: Array = cat[int(row[0])]
	match kind:
		"cama":
			return {"cod": "", "nome": str(e[0]), "g": int(row[0]), "rot": 180.0 * int(e[1]), "ang0": 0.0, "sgn": float(e[2]), "back": false, "tw": float(e[3]) * 2.0, "pos": str(e[4]), "dd": float(e[5]), "auto": true}
		"mesa":
			return {"cod": "", "nome": str(e[0]), "g": str(e[1]), "rot": float(e[2]) - 192.0, "ang0": 192.0, "sgn": 1.0, "back": false, "tw": float(e[3]), "pos": str(e[4]), "dd": float(e[5]), "auto": false}
	var pos := str(row[1])
	var arm := int(e[2]) == 6
	return {"cod": str(e[0]) + pos, "nome": str(e[1]), "g": int(e[2]), "rot": 180.0 * int(e[3]), "ang0": 180.0 if arm else 0.0, "sgn": float(e[7]), "back": bool(e[8]), "tw": float(e[4]), "pos": pos,
		"dd": fixed_dd if fixed_dd > 0.0 else _dd(e, pos), "auto": false, "arm": arm}


func _tricks(rows: Array) -> Array:
	var out: Array = []
	for k in rows.size():
		out.append(_trick(rows[k], 2.0 if duo and k == 0 else -1.0))
	return out


func _rows_n() -> int:
	return int(ev["p"].get("elementos", 10)) if kind == "cama" else int(ev["p"].get("rodadas", 2 if kind == "mesa" else 4))


## O que impede repetir: grupo (saltos ornamentais), família (mesa) ou o próprio elemento (trampolim).
func _key_of(idx: int) -> Variant:
	if kind == "cama":
		return idx
	return cat[idx][1] if kind == "mesa" else cat[idx][2]


func _row_ok(rows: Array, r: int, idx: int) -> bool:
	if duo and r == 0:
		return int(cat[idx][3]) <= 3 and int(cat[idx][4]) == 0 and int(cat[idx][2]) <= 4
	for k in rows.size():
		if k != r and not (duo and k == 0) and _key_of(int(rows[k][0])) == _key_of(idx):
			return false
	return true


func _row_dd(rows: Array, r: int) -> float:
	if kind == "cama" or kind == "mesa":
		return float(cat[int(rows[r][0])][5])
	return 2.0 if duo and r == 0 else _dd(cat[int(rows[r][0])], str(rows[r][1]))


## Lista automática: level 0 (segura) a 1 (a mais difícil). É a sugestão do jogador e a lista dos rivais.
func _auto_list(level: float, r: RandomNumberGenerator) -> Array:
	var n := _rows_n()
	var rows: Array = []
	level = clampf(level, 0.0, 1.0)
	if kind == "cama":
		# dez elementos seguidos do catálogo (em ordem de dificuldade), os mais difíceis primeiro, enquanto há altura
		var s0 := int(round(level * (cat.size() - n)))
		for k in n:
			rows.append([s0 + n - 1 - k, ""])
		return rows
	if kind == "mesa":
		var want_v := lerpf(3.3, 5.3, level)
		var scored: Array = []
		for f: String in ["rev", "tsu", "yur"]:
			var bi := -1
			for i in cat.size():
				if cat[i][1] == f and (bi < 0 or absf(float(cat[i][5]) - want_v) < absf(float(cat[bi][5]) - want_v)):
					bi = i
			scored.append([absf(float(cat[bi][5]) - want_v) + r.randf() * 0.25, bi])
		scored.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
		return [[scored[0][1], ""], [scored[1][1], ""]]
	var want := lerpf(2.3, 3.6, level) if kind == "plataforma" else lerpf(2.2, 3.3, level)
	var groups: Array = []
	for e: Array in cat:
		if not groups.has(e[2]):
			groups.append(e[2])
	for i in range(groups.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp: int = groups[i]
		groups[i] = groups[j]
		groups[j] = tmp
	var free := n - (1 if duo else 0)
	for gi in mini(free, groups.size()):
		var best_i := -1
		var best_p := "C"
		var best_d := 99.0
		for i in cat.size():
			if cat[i][2] != groups[gi]:
				continue
			for pch in str(cat[i][5]):
				var d := absf(_dd(cat[i], pch) - want)
				if d < best_d:
					best_d = d
					best_i = i
					best_p = pch
		rows.append([best_i, best_p])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return _dd(cat[int(x[0])], str(x[1])) < _dd(cat[int(y[0])], str(y[1])))
	if duo:
		rows.push_front([1, "B"])
	return rows


func _list_of(i: int) -> Array:
	if i == me and not lists.has(i):
		return _tricks(my_rows)
	if not lists.has(i):
		var r := RandomNumberGenerator.new()
		r.seed = int(people[i]["semente"]) + 9
		lists[i] = _tricks(_auto_list(clampf((power(i) - 0.3) / 0.7 + r.randf_range(-0.15, 0.15), 0.0, 1.0), r))
	return lists[i]


func _lb_open() -> void:
	lb_on = true
	lb_row = 0
	lb_t = 0.0


func _lb_step(dt: float) -> void:
	lb_t += dt
	var n := my_rows.size()
	if Ctl.hit("up"):
		lb_row = posmod(lb_row - 1, n)
		Sfx.play("bipe_fino", 0.4)
	if Ctl.hit("down"):
		lb_row = posmod(lb_row + 1, n)
		Sfx.play("bipe_fino", 0.4)
	var d := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	if Ctl.pad:
		d += int(Ctl.hit("r")) - int(Ctl.hit("l"))
	if d != 0:
		var idx := int(my_rows[lb_row][0])
		for k in cat.size():
			idx = posmod(idx + d, cat.size())
			if _row_ok(my_rows, lb_row, idx):
				break
		my_rows[lb_row][0] = idx
		if kind in ["plataforma", "trampolim"] and not str(my_rows[lb_row][1]) in str(cat[idx][5]):
			my_rows[lb_row][1] = str(cat[idx][5])[0]
		Sfx.play("ui_move", 0.5)
	if Ctl.hit("x"):
		if kind in ["plataforma", "trampolim"]:
			var ps := str(cat[int(my_rows[lb_row][0])][5])
			my_rows[lb_row][1] = ps[(ps.find(str(my_rows[lb_row][1])) + 1) % ps.length()]
		else:
			# troca a lista inteira por uma sugestão: média, ousada ou segura
			var r := RandomNumberGenerator.new()
			r.seed = int(P()["semente"]) + 5
			preset = (preset + 1) % 3
			my_rows = _auto_list([0.5, 0.85, 0.15][preset], r)
		Sfx.play("ui_move", 0.5, 1.2)
	if (Ctl.hit("a") and lb_t > 0.4) or lb_t > 60.0:
		lb_on = false
		Sfx.play("ok", 0.5)
		if not listed:
			listed = true
			_play()
		else:
			_act_begin()


# ------------------------------------------------------------------ cenário

func _pool() -> void:
	H0 = 10.0 if kind == "plataforma" else 3.0
	water = Venues.pool(self, 25.0, 21.0, 5.0, {"rows": 12, "agua": {"causticas": 0.4, "mexida": 0.3}})
	water.sozinha = false
	for k in 2:
		fx.append(Fx.burst(self, "agua", 160))
	var z := -10.5
	PropsSaltos.tower(self, z)
	for x: float in [-6.6, -8.8]:
		var n := PropsSaltos.springboard(self, Vector3(x, 0, z - 2.7), 3.0)
		if x == -6.6:
			board = n
	for x: float in [6.6, 8.8]:
		PropsSaltos.springboard(self, Vector3(x, 0, z - 2.7), 1.0)
	p0 = Vector3(0, 10.0, z + 1.55) if kind == "plataforma" else Vector3(-6.6, 2.97, z + 1.55)
	# borrifadores na borda, debaixo de onde se salta
	for s: float in [-1.5, 1.5]:
		PropsSaltos.spray(self, Vector3(p0.x + s, 0.12, z + 0.05), Vector3(-s * 0.12, 0.55, 1.0))
	var b := Build.new()
	# juízes dos dois lados da piscina, de frente para a entrada na água
	var nl := 6 if duo else 4
	var nr := 5 if duo else 3
	var t_l := Props.xf(Vector3(-14.6, 0, -6.2), 90.0)
	var t_r := Props.xf(Vector3(14.6, 0, -6.2), -90.0)
	var seats := PropsSaltos.judge_stand(b, t_l, nl)
	seats.append_array(PropsSaltos.judge_stand(b, t_r, nr, nl + 1))
	PropsSaltos.judge_numbers(self, t_l, nl)
	PropsSaltos.judge_numbers(self, t_r, nr, nl + 1)
	# chuveiros, banheira de aquecimento, banco e cestos dos saltadores
	PropsSaltos.showers(b, Props.xf(Vector3(10.5, 0, -17.6), 0.0), 5)
	PropsSaltos.hot_tub(b, Vector3(16.6, 0, -14.4))
	var bench := Props.bench(b, Props.xf(Vector3(-11.5, 0, -16.6), 0.0), 5.0, Stage.TEAL)
	for k in 4:
		PropsRaias.basket(b, Props.xf(Vector3(-13.4 + k * 1.2, 0, -15.2), 8.0 * k))
	Props.bucket(b, Props.xf(Vector3(-8.4, 0, -16.2), 0.0))
	add_child(b.node())
	Props.people(self, seats, true, 31)
	Props.people(self, [bench[0], bench[2], bench[3], bench[6]], true, 12)
	Props.officials(self, Props.xf(Vector3(15.0, 0, 3.4), -90.0), 4.0, {"txt": "ÁRBITRO", "mon": 2})
	Props.camera_crew(self, Props.facing(Vector3(13.2, 0, -12.2), Vector3(p0.x, 3, -8)))
	Props.camera_crew(self, Props.facing(Vector3(-12.8, 0, -1.0), Vector3(p0.x, 3, -8)))
	Props.camera_crew(self, Props.facing(Vector3(p0.x + 3.0, 0, 13.0), Vector3(p0.x, 4, -8)), 2.4)
	sb = Props.scoreboard(self, Props.xf(Vector3(-16.4, 0, 2.2), 78.0), 5.6, 3.0, 1.5, "SALTOS ORNAMENTAIS · " + str(ev["prova"]).to_upper())
	_sb_idle()


func _gym_cama() -> void:
	Stage.arena(self, 17, 12, 15, {"height": 15.0, "seat": Color("#e8483c"), "seat2": Color("#ffb52e")})
	Stage.sky(self, "interno", 30)
	Stage.ground(self, "lona", Vector2(36, 26), Vector3.ZERO, {"col": Color("#23408e"), "col2": Color("#1f3a82")})
	for x: float in [0.0, 7.5]:
		var b := Build.new()
		b.color(Color("#d8dce8"), 0.35)
		for s: float in [-1.0, 1.0]:
			b.cyl(Vector3(x - 1.55, 1.13, 2.6 * s), Vector3(x + 1.55, 1.13, 2.6 * s), 0.04, 10)
			b.cyl(Vector3(x + 1.52 * s, 1.13, -2.6), Vector3(x + 1.52 * s, 1.13, 2.6), 0.04, 10)
			for zz: float in [-1.6, 1.6]:
				b.cyl(Vector3(x + 1.52 * s, 1.13, zz), Vector3(x + 1.52 * s, 0.0, zz + 0.5), 0.035, 8)
				b.cyl(Vector3(x + 1.52 * s, 1.13, zz), Vector3(x + 1.52 * s, 0.0, zz - 0.5), 0.035, 8)
		b.color(Color("#2f6fe0"), 0.85)
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(x + 1.38 * s, 1.17, 0), Vector3(0.34, 0.05, 5.3))
			b.box(Vector3(x, 1.17, 2.42 * s), Vector3(3.1, 0.05, 0.36))
			b.box(Vector3(x, 1.1, 3.9 * s), Vector3(3.1, 0.22, 2.4))
			b.color(Color("#d8dce8"), 0.35)
			b.cyl(Vector3(x - 1.4, 0, 4.8 * s), Vector3(x - 1.4, 1.0, 4.8 * s), 0.035, 8)
			b.cyl(Vector3(x + 1.4, 0, 4.8 * s), Vector3(x + 1.4, 1.0, 4.8 * s), 0.035, 8)
			b.color(Color("#2f6fe0"), 0.85)
		var spots := PropsSaltos.tramp_surround(b, Vector3(x, 0, 0))
		add_child(b.node())
		if x == 0.0:
			Props.people(self, spots, false, 41)
		var bed := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(2.44, 4.5)
		pm.subdivide_width = 10
		pm.subdivide_depth = 16
		bed.mesh = pm
		var sm := ShaderMaterial.new()
		var sh := Shader.new()
		# malha da lona, zona de salto (quadro vermelho de 2,15 x 1,08 m) e cruz central
		sh.code = "shader_type spatial; render_mode cull_disabled; uniform vec3 hit; varying vec2 u; void vertex(){ float d = length(VERTEX.xz - hit.xz); vec2 e = 1.0 - abs(UV * 2.0 - 1.0); VERTEX.y += hit.y * exp(-d * 1.1) * smoothstep(0.0, 0.5, min(e.x, e.y)); u = VERTEX.xz; } void fragment(){ vec2 c = abs(u); float bx = max(c.x - 0.54, c.y - 1.08); float cr = step(abs(bx), 0.022) + step(min(c.x, c.y), 0.022) * step(c.x, 0.35) * step(c.y, 0.35); float w = step(0.25, fract(u.x * 26.0)) * step(0.25, fract(u.y * 26.0)); ALBEDO = mix(vec3(0.82, 0.86, 0.92) * (0.75 + 0.25 * w), vec3(0.85, 0.12, 0.12), clamp(cr, 0.0, 1.0)); ROUGHNESS = 0.8; }"
		sm.shader = sh
		bed.material_override = sm
		bed.position = Vector3(x, 1.155, 0)
		add_child(bed)
		if x == 0.0:
			board = bed
	var b2 := Build.new()
	PropsCampo.chalk(b2, Props.xf(Vector3(-4.6, 0, 5.4), 30.0))
	var bench := Props.bench(b2, Props.xf(Vector3(13.2, 0, 1.0), -90.0), 5.0, Stage.CORAL)
	Props.bag(b2, Props.xf(Vector3(12.4, 0, 4.4), 20.0))
	Props.cooler(b2, Props.xf(Vector3(13.4, 0, -2.6), -90.0))
	Props.rope_posts(b2, [Vector3(-9, 0, 8.4), Vector3(-5, 0, 8.4), Vector3(-1, 0, 8.4)])
	add_child(b2.node())
	Props.people(self, [bench[1], bench[3], bench[4], bench[7]], true, 17)
	# técnica ao lado da lona
	Props.people(self, [Props.facing(Vector3(3.1, 0.12, -3.4), Vector3.ZERO)], false, 5)
	PropsSaltos.judge_riser(self, Props.xf(Vector3(1.2, 0, -8.4), 0.0), 7.0, "JUÍZES")
	sb = Props.scoreboard(self, Props.xf(Vector3(13.4, 0, -7.2), -32.0), 4.6, 2.6, 1.3, "GINÁSTICA DE TRAMPOLIM")
	faces = Props.arena_kit(self, 17, 12, {"height": 15.0})
	_sb_idle()
	p0 = Vector3(0, 1.155, 0)
	H0 = 0.0


func _gym_mesa() -> void:
	Stage.arena(self, 12, 27, 14, {"height": 14.0, "seat": Color("#1fb8a8"), "seat2": Color("#2457c8")})
	Stage.sky(self, "interno", 30)
	Stage.ground(self, "lona", Vector2(26, 56), Vector3.ZERO, {"col": Color("#5a3fc0"), "col2": Color("#5238b4")})
	PropsSaltos.runway(self, ZT - 27.4, ZT - 2.4)
	PropsSaltos.vault_table(self, ZT)
	PropsSaltos.landing(self, ZT + 0.75)
	board = PropsSaltos.vault_board(self, Vector3(0, 0.04, ZT - 1.85))
	collar = PropsSaltos.collar(self, Vector3(0, 0.0, ZT - 1.85))
	collar.visible = false
	var b := Build.new()
	PropsSaltos.uneven_bars(b, Props.xf(Vector3(-7.6, 0, -9.0), 90.0))
	PropsSaltos.beam(b, Props.xf(Vector3(-7.4, 0, -19.5), 0.0))
	PropsSaltos.floor_area(b, Vector3(7.0, 0, -13.0), 8.0)
	PropsCampo.chalk(b, Props.xf(Vector3(1.7, 0, ZT - 26.6), -90.0))
	var bench := Props.bench(b, Props.xf(Vector3(-4.2, 0, ZT - 25.6), 60.0), 4.0, Stage.TEAL)
	Props.bag(b, Props.xf(Vector3(-2.6, 0, ZT - 24.6), 30.0))
	Props.rope_posts(b, [Vector3(2.4, 0, 12.6), Vector3(5.4, 0, 12.6), Vector3(8.4, 0, 12.6)])
	add_child(b.node())
	Props.people(self, [bench[1], bench[2], bench[5]], true, 19)
	# técnica perto da mesa e juízes de linha no fim do corredor
	Props.people(self, [Props.facing(Vector3(-1.9, 0.12, ZT - 0.9), Vector3(0, 0, ZT)), Props.facing(Vector3(-2.7, 0, ZT + 2.2), Vector3(0, 0, ZT + 3.0)), Props.facing(Vector3(-2.7, 0, ZT + 7.2), Vector3(0, 0, ZT + 5.0))], false, 6)
	PropsSaltos.judge_riser(self, Props.xf(Vector3(-6.4, 0, ZT + 3.6), 90.0), 6.0, "JUÍZES")
	sb = Props.scoreboard(self, Props.xf(Vector3(-7.4, 0, ZT - 3.2), 72.0), 4.6, 2.6, 1.3, "SALTO SOBRE A MESA")
	faces = Props.arena_kit(self, 12, 27, {"height": 14.0})
	_sb_idle()
	dust = Fx.burst(self, "magnesio", 24)
	H0 = 1.3


func _sb_idle() -> void:
	Props.board_text(sb, "nome", "JOGOS MUNDIAIS 2028", Vector2(0, 0.12), 0.16, Color.WHITE)
	Props.board_text(sb, "salto", "", Vector2(0, -0.04), 0.1, Hud.DIM)
	Props.board_text(sb, "notas", "", Vector2(0, -0.2), 0.13, Color.WHITE)
	Props.board_text(sb, "total", "", Vector2(0, -0.38), 0.16, Hud.GOLD)


## Placar físico: quem saltou, o salto, as notas e o total.
func _sb_show(i: int, line: String, notes: String, total: String) -> void:
	if not Sport.draw_anim:
		return
	Props.board_text(sb, "nome", "%s  %s" % [str(people[i]["pais"]), str(people[i]["nome"]).to_upper()], Vector2(0, 0.14), 0.15, Color.WHITE)
	Props.board_text(sb, "salto", line, Vector2(0, -0.03), 0.085, Hud.DIM)
	Props.board_text(sb, "notas", notes, Vector2(0, -0.19), 0.12, Color.WHITE)
	Props.board_text(sb, "total", total, Vector2(0, -0.37), 0.16, Hud.GOLD)
	if not faces.is_empty():
		Props.jumbo_text(faces, "nome", "%s %s" % [str(people[i]["pais"]), total], Vector2(0, -0.05), 0.2, Hud.GOLD)


# ------------------------------------------------------------------ fluxo

func _intro_pose() -> void:
	match kind:
		"plataforma", "trampolim":
			_pose_stand(A(), p0 + Vector3(-0.62 if duo else 0.0, 0, 0), 0.0, false)
			if duo:
				_pose_stand(mate(me), p0 + Vector3(0.62, 0, 0), 0.0, false)
		"cama":
			_pose_bounce(A(), p0, 0.0)
		_:
			A().position = Vector3(0, 0.045, ZT - 26.6)
			A().rotation = Vector3.ZERO
			A().play("parado")


func _intro_cam(u: float) -> void:
	match kind:
		"plataforma", "trampolim":
			cam.to(Vector3(13, 3.0 + u * 2, 9), Vector3(p0.x * 0.5, H0 * 0.5, -9), 50, 3.0)
		"cama":
			cam.to(Vector3(-6 + u, 2.0, 7), Vector3(0, 2.4, 0), 48, 3.0)
		_:
			cam.to(Vector3(5.5 - u, 1.9, ZT - 22.0), Vector3(0, 1.2, ZT - 26.0), 48, 3.0)


func _begin(_n: int) -> void:
	cur = null
	view = null
	if kind == "cama" and cut_done:
		_lb_open()
		A().visible = true
		if duo:
			mate(me).visible = true
		_intro_pose()
	else:
		_act_begin()


func _new_act(i: int, ai: bool) -> Act:
	var c := Act.new()
	c.i = i
	c.ai = ai
	c.skill = clampf(power(i), 0.15, 1.1) if ai else bot_mao
	c.list = _list_of(i)
	c.k = 0 if kind == "cama" else mini(round_n, c.list.size() - 1)
	c.tr = c.list[c.k]
	match kind:
		"cama":
			c.st = "aquece"
			c.T = 1.0
		"mesa":
			c.st = "pronto"
			c.z = ZT - 26.6
		_:
			c.st = "pronto"
			_dive_flies(c)
	return c


## Entre um salto e outro a imagem fica com quem acabou de saltar: o saltador boia e olha as notas, em vez de a câmera mostrar
## a plataforma vazia.
var eco: Act


func _after(dt: float) -> void:
	super._after(dt)
	if not Sport.draw_anim:
		return
	if water != null:
		water.avancar(dt)
	if eco != null:
		eco.t += dt
		for f: Fly in eco.fl:
			_volta_da_agua(eco, f, dt)


func _limpa_eco() -> void:
	if eco == null:
		return
	for f: Fly in eco.fl:
		f.a.visible = false
	eco = null


func _fica(c: Act) -> void:
	if kind in ["plataforma", "trampolim"] and not c.ghost and Sport.draw_anim:
		eco = c
		c.t = maxf(c.t, 1.36)


func _act_begin() -> void:
	_limpa_eco()
	cur = _new_act(me, false)
	view = cur
	A().visible = true
	if duo:
		mate(me).visible = true
	note("vez do jogador: %s" % str(cur.tr["nome"]))


## Quem aparece em cena: quem salta logo antes do jogador (ou logo depois, se o jogador abre a rodada) e,
## na última rodada, também quem salta logo depois. No trampolim, só na final.
func _shown(i: int) -> bool:
	var a := order.find(me)
	var b := order.find(i)
	if a < 0 or b < 0:
		return false
	if kind == "cama":
		return cut_done and (b == a - 1 or (a == 0 and b == 1))
	# alterna o vizinho de ordem a cada rodada, para não ser sempre o mesmo rival
	var d := -1 if round_n % 2 == 0 else 1
	if a + d < 0 or a + d >= order.size():
		d = -d
	return b == a + d or (kind != "mesa" and absi(b - a) == 1 and round_n == tries - 1)


func _rival_turn(i: int) -> void:
	var c := _new_act(i, true)
	if _shown(i):
		_limpa_eco()
		rv = c
		view = c
		A().visible = false
		if duo:
			mate(me).visible = false
		A(i).visible = true
		if duo:
			mate(i).visible = true
		if kind == "cama":
			# o rival entra em cena nos últimos saltos da série
			c.ghost = true
			c.st = "lona"
			c.T = 1.6
			var n := 0
			while not c.over and c.k < c.list.size() - 4 and n < 6000:
				_act_step(c, 1.0 / 60.0)
				n += 1
			c.ghost = false
		note("rival em cena: %s" % str(people[i]["pais"]))
		return
	_ghost(c)
	_tick_add(i, c)
	rival_done(i, c.pts, 0.55)


func rival_mark(i: int) -> float:
	var c := _new_act(i, true)
	_ghost(c)
	return c.pts


## Mesa sem cena, para o individual geral: prepara_seco uma vez, nota_seca por salto. nivel de 0 a 1 força a dificuldade.
func prepara_seco() -> void:
	kind = "mesa"
	cat = VAULTS
	dec = 3
	tries = 1


func nota_seca(i: int, nivel := -1.0) -> Dictionary:
	lists = {}
	_dq_key = ""
	if nivel >= 0.0:
		lists[i] = _tricks(_auto_list(nivel, rng))
	elif i == me:
		lists[i] = _tricks(_auto_list(clampf((power(i) - 0.3) / 0.7, 0.0, 1.0), rng))
	var c := _new_act(i, true)
	_ghost(c)
	return {"tot": c.pts, "D": float(c.tr["dd"]), "falls": int(str(c.res["como"]) == "queda")}


func _ghost(c: Act) -> void:
	c.ghost = true
	if kind == "cama":
		c.st = "lona"
		c.T = 1.6
	var n := 0
	while not c.over and n < 6000:
		_act_step(c, 1.0 / 60.0)
		n += 1


func _tick_add(i: int, c: Act) -> void:
	if i != me:
		ticker.push_front([str(people[i]["pais"]), str(people[i]["nome"]), str(c.res.get("cod", "")), Sport.num(c.pts, dec)])
		if ticker.size() > 4:
			ticker.pop_back()
	_sb_show(i, str(c.res.get("linha", "")), str(c.res.get("notas", "")), Sport.num(c.pts, dec))


func _cut(inside: bool) -> void:
	finalists = order.duplicate()
	ticker = []
	if inside:
		hud.say("NA FINAL", "As %d melhores repetem a série valendo do zero, da pior para a melhor" % cut_n, Hud.TEAL, 2.6)
	else:
		hud.say("FORA DA FINAL", "Só as %d melhores seguem" % cut_n, Hud.CORAL, 2.4)


func best(i: int, upto := 99) -> float:
	if kind == "mesa":
		# média dos dois saltos (regra da final por aparelho)
		var n := mini(upto, marks[i].size())
		if n == 0:
			return -1.0
		var s := 0.0
		for k in n:
			s += float(marks[i][k])
		return s / n
	if kind == "cama":
		var n := mini(upto, marks[i].size())
		return float(marks[i][n - 1]) if n > 0 else -1.0
	return super.best(i, upto)


func standings() -> Array:
	if kind != "cama" or finalists.is_empty():
		return super.standings()
	# final do trampolim: vale só a série da final; quem não entrou fica atrás, pela eliminatória
	var rows: Array = []
	for i in people.size():
		var fin: bool = finalists.has(i)
		var v := float(marks[i][-1]) if not marks[i].is_empty() else -1.0
		var did: bool = fin and marks[i].size() > 1
		rows.append({"p": people[i], "valor": v, "txt": Sport.num(v, dec) + ("" if did or not fin else " (elim.)"), "i": i, "v2": float(marks[i][0]) if not marks[i].is_empty() else -1.0, "ord": 2 if did else (1 if fin else 0)})
	rows.sort_custom(func(a: Dictionary, c: Dictionary) -> bool:
		if int(a["ord"]) != int(c["ord"]):
			return int(a["ord"]) > int(c["ord"])
		return float(a["valor"]) > float(c["valor"]))
	return rows


func _tick(dt: float) -> void:
	if water != null and Sport.draw_anim:
		water.avancar(dt)
		# a superfície fica sempre mexida debaixo de onde se salta
		spot += dt
		if spot > 0.3:
			spot = 0.0
			water.bate(Vector3(p0.x + sin(t * 7.0) * 1.4, -0.12, p0.z + 1.4 + fposmod(t * 3.1, 1.8)), 0.35, 0.22)
	if board != null and kind == "trampolim":
		if bend_free:
			bendv += (-bend * 340.0 - bendv * 5.0) * dt
			bend += bendv * dt
		board.rotation.x = -bend / 4.3
	if lb_on:
		_lb_step(dt)
		_cams(dt)
		return
	if cur != null and acting:
		_act_step(cur, dt)
		if cur.over:
			var c := cur
			_tick_add(me, c)
			slow = 1.0
			view = null
			_fica(c)
			done(c.pts)
	elif rv != null:
		_act_step(rv, dt)
		if rv.over:
			var c := rv
			rv = null
			view = null
			A(c.i).visible = false
			if duo:
				mate(c.i).visible = false
			_fica(c)
			_tick_add(c.i, c)
			rival_done(c.i, c.pts, 0.5)
	if eco != null and view == null:
		eco.t += dt
		for f: Fly in eco.fl:
			_volta_da_agua(eco, f, dt)
	_cams(dt)


func _act_step(c: Act, dt: float) -> void:
	c.t += dt
	c.clock += dt
	match kind:
		"cama":
			_bed_step(c, dt)
		"mesa":
			_vault_step(c, dt)
		_:
			_dive_step(c, dt)


## O jogador desta apresentação é quem está no controle (e não a IA).
func _mine(c: Act) -> bool:
	return not c.ai and not c.ghost


## Botões desta apresentação neste quadro: {a, x, dx, dz, l, r}. dz negativo = para longe da câmera.
func _inp(c: Act, f: Fly) -> Dictionary:
	if _mine(c) and (f == null or c.fl.is_empty() or f == c.fl[0]):
		return {"a": Ctl.held("a"), "x": Ctl.held("x"), "dx": Ctl.dir.x, "dz": -Ctl.dir.y, "l": Ctl.held("left"), "r": Ctl.held("right")}
	return _ai(c, f)


func _ringq(ring: float) -> float:
	var e := absf(ring - 1.0)
	return clampf(1.0 - (e - 0.03) / (byd(0.34, 0.26, 0.21) * Sport.ease_k() * folga), 0.0, 1.0)


func _pop_q(c: Act, qq: float) -> void:
	if not _mine(c):
		return
	if qq > 0.93:
		hud.pop("PERFEITO!", Hud.GOLD)
		Sfx.play("perfeito", 0.5)
	elif qq > 0.55:
		hud.pop("BOM", Hud.TEAL)
	else:
		hud.pop("FORA DE HORA", Hud.CORAL)


# ------------------------------------------------------------------ voo (comum)

func _fly_new(c: Act, a: Athlete) -> Fly:
	var f := Fly.new()
	f.a = a
	f.timing = athlete_plan(c.i)
	var tr := c.tr
	f.pos = str(tr["pos"])
	f.sgn = float(tr["sgn"])
	f.back = bool(tr["back"])
	f.K = KSPIN[f.pos]
	f.tw_goal = float(tr["tw"])
	f.auto_tw = bool(tr["auto"])
	f.ang = float(tr["ang0"])
	f.target = f.ang + float(tr["rot"])
	# plano da IA: erro de giro, de pirueta e a chance de cravar, pelo nível e pela dificuldade
	var s := minf(c.skill, 1.0)
	var hard := 1.0
	match kind:
		"cama":
			hard += 0.25 * (float(tr["dd"]) - 1.2)
		"mesa":
			hard += 0.65 * maxf(-0.6, float(tr["dd"]) - 4.4)
		_:
			hard += 0.12 * (float(tr["dd"]) - 3.0)
	f.plan = {"err": rng.randfn(0.0, lerpf(25.0, 5.5, s) * hard), "rip": rng.randf() < lerpf(0.2, 0.92, s), "twe": rng.randfn(0.0, lerpf(0.34, 0.05, s)), "dq": clampf(rng.randfn(0.0, lerpf(0.17, 0.035, s)), -0.3, 0.14)}
	return f


## Põe o corpo no ar. T = tempo até a altura floor_y; Tn = tempo de referência para o giro pedir a mesma mão.
func _fly_go(f: Fly, org: Vector3, v0: Vector3, floor_y: float, Tn: float) -> void:
	f.org = org
	f.v0 = v0
	f.com = org
	f.air_t = 0.0
	f.tuck = 0.0
	f.live = true
	f.T = (v0.y + sqrt(maxf(0.0, v0.y * v0.y + 19.6 * (org.y - floor_y)))) / 9.8
	var tn := lerpf(f.T, Tn, 0.6) if Tn > 0.0 else f.T
	var rot := f.target - f.ang
	if f.tw_goal > 0.0 and not f.auto_tw:
		f.ws = rot / (tn * (0.40 * KTW + 0.36 * f.K + 0.24))
		f.tw_rate = f.tw_goal / (0.40 * tn)
	else:
		f.ws = rot / (tn * (0.70 * f.K + 0.30))


## Um quadro de voo. Devolve true quando chega.
func _fly_step(f: Fly, dt: float, inp: Dictionary) -> bool:
	var left := maxf(0.0, f.T - f.air_t)
	var a_on: bool = inp["a"]
	var hit := a_on and not f.prev_a
	f.prev_a = a_on
	if f.rip_on and hit and f.rip == 0 and left < RIP_LATE * Sport.ease_k():
		f.rip = 1 if left < RIP_OK * Sport.ease_k() else -1
	var want := 1.0 if (a_on and f.rip == 0) else 0.0
	if want > 0.0:
		f.tucked = true
	var speed := 6.5 + (1.35 if want > 0.0 else -1.35) * f.timing
	f.tuck = move_toward(f.tuck, want, dt * speed)
	if f.tucked and want == 0.0 and f.tuck < 0.5:
		f.opened = true
	var twisting: bool = bool(inp["x"]) and f.tuck < 0.3 and f.tw_goal > 0.0 and not f.auto_tw and f.rip == 0
	f.twk = move_toward(f.twk, 1.0 if twisting else 0.0, dt * 8.0)
	if twisting:
		f.tw += f.tw_rate * dt
	if f.auto_tw:
		var tu := smoothstep(0.12, 0.80, f.air_t / f.T)
		f.tw = f.tw_goal * tu
		f.twk = sin(tu * PI) * (1.0 - f.tuck) if f.tw_goal > 0.0 else 0.0
	var k := lerpf(1.0, f.K, f.tuck)
	if twisting:
		k = maxf(k, KTW)
	f.ang += f.ws * k * dt
	f.air_t += dt
	f.com = f.org + f.v0 * f.air_t + Vector3(0, -4.9 * f.air_t * f.air_t, 0)
	if f.air_t >= f.T:
		f.over = true
		f.live = false
		f.err = wrapf(f.ang - f.target, -180.0, 180.0)
		if absf(f.ang - f.target) > 180.0:
			f.err = 180.0
		f.twe = 0.0
		if not f.auto_tw:
			var d := f.tw - f.tw_goal
			f.twe = signf(d) * maxf(0.0, absf(d) - 0.12)
		return true
	return false


## Erro de giro previsto na chegada se soltar agora (graus; negativo = falta girar).
func _fly_proj(f: Fly) -> float:
	var left := maxf(0.0, f.T - f.air_t)
	# A abertura pode terminar depois da entrada na água ou do pouso.
	var rate := 6.5 - 1.35 * f.timing
	var duration := minf(left, f.tuck / rate)
	var extra := duration * (f.tuck - 0.5 * rate * duration)
	return f.ang + f.ws * (left + (f.K - 1.0) * extra) - f.target


## Mão da IA no voo: pirueta primeiro, depois segura até o giro previsto bater no erro planejado, e crava.
func _fly_ai(f: Fly) -> Dictionary:
	var out := {"a": false, "x": false, "dx": 0.0, "dz": 0.0, "l": false, "r": false}
	var left := maxf(0.0, f.T - f.air_t)
	if f.tw_goal > 0.0 and not f.auto_tw and f.tw < f.tw_goal + float(f.plan["twe"]) - f.tw_rate * 0.017 * f.lead:
		out["x"] = true
		return out
	if not f.ai_open:
		if _fly_proj(f) < float(f.plan["err"]) - f.ws * (f.K - 1.0) * 0.017 * f.lead:
			out["a"] = true
		else:
			f.ai_open = true
	elif f.rip_on and bool(f.plan["rip"]) and left < 0.13:
		out["a"] = true
	return out


func _fly_pose(f: Fly, mode: String) -> void:
	var u := clampf(f.air_t / f.T, 0, 1)
	var shape: Dictionary = {"C": TUCK, "B": PIKE, "A": LAYOUT, "D": PIKE}[f.pos]
	var open: Dictionary = OPEN
	if mode == "cama":
		open = DOWN
	elif mode == "mesa":
		open = Moves.mix(OPEN, DOWN, smoothstep(0.05, 0.3, u))
	elif not f.opened:
		open = Moves.mix(OPEN, DOWN, smoothstep(0.02, 0.15, u) * (1.0 - smoothstep(0.7, 0.9, u)))
	var r := Moves.mix(open, shape, smoothstep(0, 1, f.tuck))
	if f.twk > 0.01:
		r = Moves.mix(r, TWIST, 0.85 * f.twk)
	r["rot"] = Vector3(f.ang * f.sgn, 0, 0)
	r["roll"] = f.roll0 + f.tw * 180.0
	f.a.rotation_degrees = Vector3(0, 180.0 if f.back else 0.0, 0)
	f.a.position = f.com
	f.a.set_rig(r, 0.08)


# ------------------------------------------------------------------ saltos ornamentais

func _dive_flies(c: Act) -> void:
	c.fl = [_fly_new(c, A(c.i))]
	if duo:
		c.fl[0].ox = -0.62
		var m := _fly_new(c, mate(c.i))
		m.ox = 0.62
		# a parceira tem o tempo dela: boa, mas não perfeita, e não espera ninguém. Nas duplas rivais, as duas
		# treinaram juntas: a segunda erra em volta do que a primeira faz
		var s := 0.85 if not c.ai else minf(c.skill, 1.0)
		var lead: Dictionary = c.fl[0].plan if c.ai else {"err": 0.0, "dq": 0.0}
		m.plan = {"err": float(lead["err"]) * 0.5 + rng.randfn(0.0, lerpf(18.0, 5.0, s)), "rip": rng.randf() < lerpf(0.3, 0.9, s), "twe": rng.randfn(0.0, 0.06),
			"dq": clampf(float(lead["dq"]) + rng.randfn(0.0, lerpf(0.11, 0.03, s)), -0.3, 0.14)}
		c.fl.append(m)


func _base(f: Fly) -> Vector3:
	return p0 + Vector3(f.ox, 0, 0)


## Parado na borda e o balanço dos braços antes do impulso (u 0..1).
func _pose_stand(a: Athlete, base: Vector3, u: float, back: bool, dy := 0.0) -> void:
	var c := sin(clampf(u, 0, 1) * PI) * 0.5 + 0.5 * smoothstep(0.35, 0.8, u) * (1.0 - smoothstep(0.85, 1.0, u))
	var arm := lerpf(172.0, -28.0, smoothstep(0.1, 0.6, u))
	arm = lerpf(arm, 165.0, smoothstep(0.68, 1.0, u))
	var k := a.hip_h
	var toe := 0.11 if back else -0.10
	a.rotation_degrees = Vector3(0, 180.0 if back else 0.0, 0)
	a.position = base + Vector3(0, dy, 0)
	var up := smoothstep(0.86, 1.0, u)
	a.set_rig({"hip": Vector3(0, k * (0.99 - 0.26 * c + 0.05 * up), toe - 0.12 * c), "spine": Vector3(28.0 * c, 0, 0), "head": Vector3(-10 * c, 0, 0),
		"al": Vector3(arm, 5, 0), "ar": Vector3(arm, 5, 0), "el": 4.0, "er": 4.0, "fl": Vector3(0.07, 0.085 + 0.08 * up, toe), "fr": Vector3(-0.07, 0.085 + 0.08 * up, toe), "flf": Vector3(0.1, -up, 1), "frf": Vector3(-0.1, -up, 1)}, 0.15)


## Parada de mãos na borda (grupo de equilíbrio). wob = balanço (-1..1); up 0..1 sobe para a parada.
func _pose_hand(a: Athlete, base: Vector3, wob: float, back: bool, up: float) -> void:
	a.rotation_degrees = Vector3(0, 180.0 if back else 0.0, 0)
	a.position = base
	var r := OPEN.duplicate()
	r["hip"] = Vector3(0, lerpf(a.hip_h * 0.75, _hand_h(a), up), 0.12 if back else -0.12)
	r["rot"] = Vector3(lerpf(60.0, 180.0, up) + wob * 9.0, 0, 0)
	r["tl"] = Vector3(lerpf(80.0, 0.0, up) - wob * 6.0, 0, 0)
	r["tr"] = r["tl"]
	a.set_rig(r, 0.12)


func _hand_h(a: Athlete) -> float:
	return a.hip_h * 1.12


## Passada no trampolim e o salto de preparação (hurdle). u 0..1 anda; hop 0..1 é o salto; hh a altura dele.
func _pose_walk(a: Athlete, base: Vector3, u: float, hop: float, hh: float, dy: float) -> void:
	a.rotation_degrees = Vector3.ZERO
	var k := a.hip_h
	if hop <= 0.0:
		var ph := u * 3.0
		var s := sin(ph * PI)
		a.position = base + Vector3(0, dy * (0.5 + 0.5 * u), lerpf(-2.5, -0.95, u))
		a.set_rig({"hip": Vector3(0, k * (0.98 - 0.02 * absf(s)), 0), "spine": Vector3(4, 0, 0), "al": Vector3(18 * s, 6, 0), "ar": Vector3(-18 * s, 6, 0), "el": 8.0, "er": 8.0,
			"fl": Vector3(0.07, 0.085 + 0.05 * maxf(0.0, s), 0.22 * cos(ph * PI)), "fr": Vector3(-0.07, 0.085 + 0.05 * maxf(0.0, -s), -0.22 * cos(ph * PI))}, 0.12)
		return
	var y := sin(hop * PI) * hh
	var kn := sin(hop * PI) * (1.0 - smoothstep(0.6, 1.0, hop))
	var arm := lerpf(20.0, 172.0, smoothstep(0.0, 0.5, hop))
	a.position = base + Vector3(0, dy + y, lerpf(-0.95, -0.10, hop))
	a.set_rig({"hip": Vector3(0, k * 0.99, 0), "spine": Vector3(-2, 0, 0), "al": Vector3(arm, 6, 0), "ar": Vector3(arm, 6, 0), "el": 5.0, "er": 5.0,
		"tl": Vector3(86.0 * kn, 0, 0), "kl": 92.0 * kn, "tr": Vector3(2, 0, 0), "kr": 4.0}, 0.10)


func _dive_step(c: Act, dt: float) -> void:
	var tr := c.tr
	var arm: bool = tr.get("arm", false)
	var walk: bool = kind == "trampolim" and not bool(tr["back"])
	var vis := not c.ghost
	var mine := _mine(c)
	var f0: Fly = c.fl[0]
	var inp0 := {"a": false, "dx": 0.0}
	if c.st in ["equilibrio", "passada", "tabua"]:
		inp0 = _inp(c, f0)
	var a_hit: bool = bool(inp0["a"]) and not c.pa
	c.pa = bool(inp0["a"])
	match c.st:
		"pronto":
			if vis:
				for f: Fly in c.fl:
					if arm:
						_pose_hand(f.a, _base(f), 0.0, f.back, smoothstep(0.1, 0.9, c.t / 0.8))
					elif walk:
						_pose_walk(f.a, _base(f), 0.0, 0.0, 0.0, bend)
					else:
						_pose_stand(f.a, _base(f), 0.0, f.back, bend)
			var go := mine and Ctl.hit("a") and c.t > 0.35
			if go or c.t > (6.0 if mine else 0.9) or c.ghost:
				c.t = 0.0
				c.ring = 0.0
				c.st = "equilibrio" if arm else ("passada" if walk else "impulso")
				if vis:
					bend_free = c.st != "impulso" or kind != "trampolim"
		"equilibrio":
			# parada de mãos: o corpo balança e esquerda/direita seguram no meio
			c.balv += (rng.randfn(0.0, 7.0) + c.bal * 2.2 + float(inp0["dx"]) * 6.5) * dt
			c.balv *= 1.0 - 1.5 * dt
			c.bal = clampf(c.bal + c.balv * dt, -1.0, 1.0)
			c.bal_sum += absf(c.bal)
			c.bal_n += 1
			if vis:
				for f: Fly in c.fl:
					_pose_hand(f.a, _base(f), c.bal, f.back, 1.0)
			if c.t > 1.7:
				c.hq = clampf(1.0 - (c.bal_sum / maxf(1.0, c.bal_n) - 0.08) * 2.4, 0.0, 1.0)
				c.t = 0.0
				c.ring = 0.0
				c.st = "impulso"
		"passada":
			c.ring = c.t / 1.05
			if vis:
				_pose_walk(f0.a, _base(f0), minf(c.ring, 1.0), 0.0, 0.0, bend)
			var go := a_hit and c.t > 0.3
			if go or c.ring > 1.2:
				c.hq = _ringq(c.ring) if go else 0.0
				_pop_q(c, c.hq)
				c.t = 0.0
				c.st = "hurdle"
				c.ring = -1.0
				if vis:
					Sfx.play("passo", 0.6)
				if mine:
					slow = byd(0.6, 0.7, 0.85)
		"hurdle":
			var L := 0.62
			if vis:
				_pose_walk(f0.a, _base(f0), 1.0, clampf(c.t / L, 0.001, 1.0), lerpf(0.22, 0.5, c.hq), bend)
			if c.t >= L:
				c.t = 0.0
				c.st = "tabua"
				c.qpress = -1.0
				if vis:
					bend_free = false
					Sfx.play("trampolim", 0.5)
		"tabua":
			# a tábua desce e devolve: {a} no fundo aproveita a mola inteira
			var L := 0.42
			var u := c.t / L
			var amp := lerpf(0.2, 0.42, c.hq)
			c.ring = u / 0.5
			if vis:
				bend = -amp * sin(clampf(u, 0, 1) * PI)
				bendv = 0.0
				_pose_stand(f0.a, _base(f0), lerpf(0.45, 1.0, clampf(u, 0, 1)), false, bend)
			if a_hit and c.qpress < 0.0:
				c.qpress = _ringq(c.ring)
				_pop_q(c, c.qpress)
			if u >= 1.0:
				f0.q = 0.4 * c.hq + 0.6 * maxf(0.0, c.qpress)
				_dive_launch(c, f0)
				c.st = "ar"
				c.t = 0.0
				if vis:
					bend_free = true
					bendv = 4.0
		"impulso":
			c.ring += dt / byd(1.25, 1.1, 0.95)
			if mine and duo:
				var n := int(c.ring * 3.0)
				if n > c.cnt and n <= 3:
					c.cnt = n
					hud.pop(["UM", "DOIS", "JÁ!"][n - 1], Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.3), 0.9)
			if vis and kind == "trampolim" and c.ring > 0.35 and c.ring < 1.0:
				bend = lerpf(bend, -0.42 * sin(clampf((c.ring - 0.35) / 0.65, 0, 1) * PI * 0.8), 0.2)
				bendv = 0.0
			var all := true
			for f: Fly in c.fl:
				if f.live or f.over:
					_dive_fly(c, f, dt)
					continue
				if vis:
					if arm:
						_pose_hand(f.a, _base(f), 0.0, f.back, 1.0)
					else:
						_pose_stand(f.a, _base(f), minf(c.ring, 1.0), f.back, bend)
				var go := false
				if mine and f == f0:
					go = (Ctl.hit("a") and c.t > 0.25) or c.ring > 1.2
				else:
					go = c.ring >= 1.0 + float(f.plan["dq"])
				if go:
					f.q = _ringq(c.ring)
					if arm:
						f.q = 0.5 * f.q + 0.5 * c.hq
					if f == f0:
						_pop_q(c, f.q)
					_dive_launch(c, f)
					if vis:
						bend_free = true
				else:
					all = false
			if all:
				c.st = "ar"
				c.t = 0.0
		"ar":
			var all := true
			for f: Fly in c.fl:
				_dive_fly(c, f, dt)
				all = all and f.over
			if all:
				_dive_score(c)
				c.st = "agua"
				c.t = 0.0
				if mine:
					slow = 1.0
		"agua":
			if vis:
				for f: Fly in c.fl:
					if c.t > 1.35:
						_volta_da_agua(c, f, dt)
						continue
					f.com.y -= maxf(1.5, 11.0 - c.t * 16.0) * dt
					f.com.z += 0.4 * dt
					f.a.position = f.com
					if f.com.y < -1.6:
						f.a.visible = false
			if c.ghost or c.t > (4.8 if mine else 3.6) or (mine and c.t > 2.2 and Ctl.hit("a")):
				c.over = true
	if duo and c.fl[0].live and c.fl[1].live:
		c.sync_sum += absf((c.fl[0].ang - c.fl[0].target) - (c.fl[1].ang - c.fl[1].target))
		c.sync_n += 1


## Volta à superfície à frente de onde entrou, virado para as câmeras, tira a água do rosto e reage às notas.
func _volta_da_agua(c: Act, f: Fly, _dt: float) -> void:
	var a := f.a
	var t0 := c.t - 1.35
	if not a.visible or not f.boia:
		f.boia = true
		a.visible = true
		a.ik = {}
		a.rotation = Vector3(0, atan2(8.0, 4.0), 0)
		water.bate(Vector3(f.com.x, -0.12, f.com.z + 0.9), 0.7, 0.3)
		Sfx.play("mergulho_limpo", 0.25, 1.3)
	var nota := 1.0 if f.award >= 8.8 else (0.6 if f.award >= 7.8 else (0.0 if f.award >= 6.0 else -0.7))
	a.position = Vector3(f.com.x, lerpf(-0.95, -0.12, smoothstep(0.0, 0.4, t0)), f.com.z + 0.9)
	a.set_rig(Moves.boia(maxf(0.0, t0 - 0.15), nota, a.hip_h / 0.95, 0.4 if f == c.fl[0] else 0.0), 0.12)
	a.grip = [0.2, 0.95 if nota >= 0.7 and t0 > 1.3 else 0.2]


func _dive_launch(c: Act, f: Fly) -> void:
	var arm: bool = c.tr.get("arm", false)
	var vy := lerpf(1.9, 2.9, f.q) if kind == "plataforma" else lerpf(4.4, 6.3, f.q)
	var vn := 2.75 if kind == "plataforma" else 6.0
	var org := _base(f) + Vector3(0, 1.0, 0)
	if arm:
		vy = lerpf(0.3, 1.3, f.q)
		vn = 1.15
		org = _base(f) + Vector3(0, _hand_h(f.a), 0)
	var tn := (vn + sqrt(vn * vn + 19.6 * (org.y - 1.15))) / 9.8
	_fly_go(f, org, Vector3(0, vy, 1.15), 1.15, tn)
	f.t_go = c.clock
	if not c.ghost:
		Sfx.play("trampolim" if kind == "trampolim" else "passo", 0.9)
	if _mine(c) and f == c.fl[0]:
		slow = byd(0.42, 0.5, 0.6)
		note("no ar")


func _dive_fly(c: Act, f: Fly, dt: float) -> void:
	if f.over:
		return
	var done_now := _fly_step(f, dt, _inp(c, f))
	if not c.ghost:
		# O salto troca o pivô dos pés pelo centro de massa sem deslocar a pose anterior.
		if f.air_t <= dt + 0.000001:
			f.a.muda_base(f.com, PI if f.back else 0.0)
		_fly_pose(f, "salto")
	if done_now:
		f.t_in = c.clock
		f.award = clampf(10.0 - absf(f.err) * 0.11 - (1.0 - f.q) * 1.5 - minf(absf(f.twe) * 2.2, 3.0) - (0.0 if f.rip == 1 else 0.5), 0.0, 10.0)
		if not c.ghost:
			_splash(c, f)


## Respingo proporcional ao erro: entrada reta e de mãos fechadas quase não levanta água.
func _splash(c: Act, f: Fly) -> void:
	var e := absf(f.err) + absf(f.twe) * 30.0 + (0.0 if f.rip == 1 else 9.0)
	var big := clampf(e / 45.0, 0.0, 1.0)
	var g: GPUParticles3D = fx[c.fl.find(f) % fx.size()]
	g.amount_ratio = lerpf(0.10, 1.0, big)
	var pm := g.process_material as ParticleProcessMaterial
	pm.initial_velocity_max = lerpf(2.0, 7.0, big)
	pm.spread = lerpf(10.0, 52.0, big)
	Fx.at(g, Vector3(f.com.x, -0.05, f.com.z))
	water.bate(Vector3(f.com.x, -0.12, f.com.z), lerpf(0.6, 3.2, big), lerpf(0.26, 0.62, big))
	Sfx.play("mergulho_limpo" if e < 9 else "mergulho", 0.9)
	if _mine(c) and f == c.fl[0]:
		note("entrada (erro %.0f)" % f.err)


## n notas de 0 a 10 em volta de base, em passos de `step`.
func _panel(base: float, n: int, sd := 0.28, step := 0.5) -> Array:
	var out: Array = []
	for i in n:
		out.append(clampf(snappedf(base + rng.randfn(0, sd), step), 0, 10))
	return out


## Marca quais notas valem: caem as `drop` maiores e as `drop` menores. Devolve [[[nota, vale], ...], soma].
func _keep(notes: Array, drop: int) -> Array:
	var idx: Array = []
	for i in notes.size():
		idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool: return float(notes[a]) < float(notes[b]))
	var out: Array = []
	for i in notes.size():
		out.append([notes[i], true])
	for k in drop:
		out[idx[k]][1] = false
		out[idx[notes.size() - 1 - k]][1] = false
	var s := 0.0
	for o: Array in out:
		if o[1]:
			s += float(o[0])
	return [out, s]


func _notes_txt(js: Array) -> String:
	var notes := ""
	for o: Array in js:
		notes += ("%s " if o[1] else "(%s) ") % Sport.num(float(o[0]), 1)
	return notes.strip_edges()


func _dive_score(c: Act) -> void:
	var dd := float(c.tr["dd"])
	var js: Array = []
	var sub := ""
	var f0: Fly = c.fl[0]
	if not duo:
		# sete juízes: caem as duas maiores e as duas menores, soma das três do meio x dificuldade
		var k := _keep(_panel(f0.award, 7), 2)
		js = k[0]
		c.pts = float(k[1]) * dd
	else:
		# onze juízes: três de execução para cada uma (vale a do meio) e cinco de sincronia (valem três)
		var f1: Fly = c.fl[1]
		var dgo := absf(f0.t_go - f1.t_go)
		var din := absf(f0.t_in - f1.t_in)
		var dang := c.sync_sum / maxf(1.0, c.sync_n)
		var sy := clampf(10.0 - dgo * 5.0 - din * 5.0 - dang / 50.0 - absf(f0.err - f1.err) / 25.0, 0.0, 10.0)
		var ka := _keep(_panel(f0.award, 3), 1)
		var kb := _keep(_panel(f1.award, 3), 1)
		var ks := _keep(_panel(sy, 5), 1)
		js = ka[0] + kb[0] + ks[0]
		c.pts = (float(ka[1]) + float(kb[1]) + float(ks[1])) * 0.6 * dd
		c.res["sync"] = sy
		if not c.ghost:
			note("sincronia %.1f: saída %.2f s, entrada %.2f s, giro %.0f graus, erro %.0f" % [sy, dgo, din, dang, absf(f0.err - f1.err)])
		sub = "Sincronia %s · " % Sport.num(sy, 1)
	var e := absf(f0.err)
	var ent := "entrada limpa" if e < 9 and f0.rip == 1 else ("entrada boa" if e < 20 else "entrada torta")
	if f0.rip != 1 and e < 20:
		ent += ", sem fechar as mãos"
	if absf(f0.twe) > 0.25:
		ent += ", pirueta " + ("passou" if f0.twe > 0 else "faltou")
	c.res["j"] = js
	c.res["cod"] = str(c.tr["cod"])
	c.res["linha"] = "%s  %s  GD %s" % [str(c.tr["cod"]), str(c.tr["nome"]), Sport.num(dd, 1)]
	c.res["notas"] = _notes_txt(js)
	if c.ghost:
		return
	_sb_show(c.i, str(c.res["linha"]), str(c.res["notas"]), Sport.num(c.pts, dec))
	if _mine(c):
		var good := f0.award >= 8.5
		hud.say("%s PONTOS" % Sport.num(c.pts, 2), "%s%s · dificuldade %s" % [sub, ent if sub != "" else ent.substr(0, 1).to_upper() + ent.substr(1), Sport.num(dd, 1)], Hud.GOLD if good else Hud.WHITE, 3.0)
		cheer(clampf(f0.award / 10.0, 0.2, 1.0))
		if f0.award < 5.0:
			Sfx.aww(0.6)
	else:
		cheer(clampf(f0.award / 10.0 - 0.15, 0.15, 0.8))


# ------------------------------------------------------------------ ginástica de trampolim

func _pose_bounce(a: Athlete, base: Vector3, d: float) -> void:
	a.rotation = Vector3.ZERO
	a.position = base + Vector3(0, -d, 0)
	(board.material_override as ShaderMaterial).set_shader_parameter("hit", Vector3(base.x - p0.x, -d, base.z - p0.z))
	var c := clampf(d / 0.75, 0, 1)
	a.set_rig({"hip": Vector3(0, a.hip_h * (0.99 - 0.12 * c), -0.02), "spine": Vector3(8 * c, 0, 0), "al": Vector3(20 + 130 * (1.0 - c), 14, 0), "ar": Vector3(20 + 130 * (1.0 - c), 14, 0), "el": 5.0, "er": 5.0, "fl": Vector3(0.09, 0.085, 0), "fr": Vector3(-0.09, 0.085, 0)}, 0.08)


func _bed_at(c: Act) -> Vector3:
	return p0 + Vector3(c.bp.x, 0, c.bp.y)


func _bed_step(c: Act, dt: float) -> void:
	var a := A(c.i)
	var vis := not c.ghost
	var mine := _mine(c)
	var n := c.list.size()
	match c.st:
		"aquece":
			# três saltos de preparação, cada um mais alto
			if c.t < c.T:
				if vis:
					var h := 4.9 * c.t * (c.T - c.t)
					a.rotation = Vector3.ZERO
					a.position = p0 + Vector3(0, h, 0)
					(board.material_override as ShaderMaterial).set_shader_parameter("hit", Vector3.ZERO)
					var r := DOWN.duplicate()
					r["hip"] = Vector3(0, a.hip_h, 0)
					r["al"] = Vector3(150 * sin(clampf(c.t / c.T, 0, 1) * PI) + 20, 10, 0)
					r["ar"] = r["al"]
					a.set_rig(r, 0.1)
			else:
				c.warm += 1
				c.st = "lona"
				c.t = 0.0
				c.ring = -1.0
				c.qpress = -1.0
				if vis:
					Sfx.play("trampolim", 0.4)
		"lona":
			var L := 0.44
			var d := sin(clampf(c.t / L, 0, 1) * PI) * lerpf(0.55, 0.85, clampf(c.T - 0.9, 0, 1))
			if vis:
				_pose_bounce(a, _bed_at(c), d)
			var live := c.warm >= 3 or c.ghost or c.ai
			if live:
				if mine:
					slow = byd(0.55, 0.65, 0.78)
				c.ring = 0.35 + 0.65 * c.t / (L * 0.62)
				var inp := _inp(c, null)
				if bool(inp["a"]) and not c.pa and c.ring > 0.5 and c.qpress < 0.0:
					c.qpress = _ringq(c.ring)
					_pop_q(c, c.qpress)
				c.pa = bool(inp["a"])
			if c.t >= L:
				if not live:
					c.T = [1.0, 1.25, 1.45, 1.55][c.warm]
					c.st = "aquece"
					c.t = 0.0
					c.ring = -1.0
					return
				var qq := maxf(0.0, c.qpress)
				c.qpress = -1.0
				c.ring = -1.0
				c.tr = c.list[c.k]
				# a altura vem do salto anterior: empurrão bom recupera, erro de giro e apoio fora do centro derrubam
				var dist := c.bp.length()
				c.T = clampf(lerpf(c.T, lerpf(1.35, 1.95, qq), 0.65) - 0.10 * clampf(absf(c.e_prev) / 40.0, 0, 1) - 0.10 * clampf(dist, 0, 1), 1.2, 1.95)
				var f := _fly_new(c, a)
				f.rip_on = c.k == n - 1
				f.q = qq
				c.fl = [f]
				_fly_go(f, _bed_at(c) + Vector3(0, 1.0, 0), Vector3(0, 4.9 * c.T, 0), p0.y + 1.0, 1.75)
				f.T = c.T
				# deriva: o erro do giro anterior empurra para a frente ou para trás, e todo apoio escorrega um pouco
				var dif := float(c.tr["dd"])
				var sd := 0.10 + 0.07 * dif + 0.18 * (1.0 - qq)
				c.bv = Vector2(rng.randfn(0.0, sd), rng.randfn(0.0, sd) + clampf(c.e_prev / 40.0, -1.0, 1.0) * 0.3)
				c.st = "ar"
				c.t = 0.0
				if vis:
					(board.material_override as ShaderMaterial).set_shader_parameter("hit", Vector3.ZERO)
					Sfx.play("trampolim", 0.8)
				if mine:
					note("elemento %d: %s" % [c.k + 1, str(c.tr["nome"])])
		"ar":
			var f: Fly = c.fl[0]
			var inp := _inp(c, f)
			c.bp += (c.bv + Vector2(float(inp["dx"]), float(inp["dz"])) * 0.5) * dt
			f.org = _bed_at(c) + Vector3(0, 1.0, 0)
			var land := _fly_step(f, dt, inp)
			if vis:
				_fly_pose(f, "cama")
			if land:
				_bed_land(c, f)
		"parada":
			if vis:
				if c.stuck:
					if c.t < 0.3:
						_pose_bounce(a, _bed_at(c), 0.25 * (1.0 - c.t / 0.3))
					elif c.t < 1.15:
						a.set_rig(_salute(a, 0.0), 0.3)
					elif not c.reagiu:
						c.reagiu = true
						a.play("parado", {"blend": 0.35})
						Reage.lance(a, 0.9 if float(c.res["E"]) >= 16.0 else 0.4)
				else:
					_pose_bounce(a, _bed_at(c) + Vector3(0, 0.6 * sin(clampf(c.t / 0.8, 0, 1) * PI), 0), 0.0)
			if c.t > (3.4 if mine else 2.4) or c.ghost:
				c.over = true
		"caiu":
			if vis and c.t > 0.9 and not c.reagiu:
				# senta na lona e lamenta: a série acabou ali
				c.reagiu = true
				a.set_rig({"hip": Vector3(0, 0.16, 0), "rot": Vector3(-8, 0, 0), "spine": Vector3(38, 0, 0), "head": Vector3(26, 0, 0), "hl": Vector3(0.19, 0.42, 0.38), "hr": Vector3(-0.19, 0.42, 0.38), "fl": Vector3(0.16, 0.06, 0.52), "fr": Vector3(-0.16, 0.06, 0.48), "flf": Vector3(0.2, 0.2, 1), "frf": Vector3(-0.2, 0.2, 1)}, 0.55)
				Reage.leve(a, -0.9)
			if c.t > (2.6 if mine else 1.6) or c.ghost:
				c.over = true


func _bed_land(c: Act, f: Fly) -> void:
	var e := absf(f.err)
	var vis := not c.ghost
	var mine := _mine(c)
	var n := c.list.size()
	var out := absf(c.bp.x) > BED_HX or absf(c.bp.y) > BED_HZ
	c.e_prev = f.err * f.sgn
	c.t = 0.0
	if mine:
		slow = 1.0
	if e > 62.0 or out:
		c.fell = true
		c.st = "caiu"
		_bed_total(c)
		if vis:
			var a := f.a
			a.rotation = Vector3.ZERO
			a.position = _bed_at(c) + Vector3(0, -0.2 if out else 0.0, 0)
			a.set_rig({"hip": Vector3(0, 0.3, 0), "rot": Vector3(-60, 0, 0), "spine": Vector3(30, 0, 0), "al": Vector3(30, 60, 0), "ar": Vector3(30, 60, 0), "tl": Vector3(70, 15, 0), "kl": 60.0, "tr": Vector3(60, 15, 0), "kr": 70.0}, 0.15)
			Sfx.play("queda", 0.9)
		if mine:
			hud.say("QUEDA FORA DA LONA" if out else "QUEDA", "A série acabou no elemento %d · %s pontos" % [c.k + 1, Sport.num(c.pts, 2)], Hud.CORAL, 2.6)
			Sfx.aww(0.8)
			note("queda")
		return
	var ded := clampf((e - 5.0) * 0.012, 0.0, 0.5)
	var hz := 0.0
	if absf(c.bp.x) > ZONE_HX or absf(c.bp.y) > ZONE_HZ:
		hz = 0.1 if absf(c.bp.x) < ZONE_HX * 1.5 and absf(c.bp.y) < ZONE_HZ * 1.5 else 0.2
	c.ded += ded
	c.hd += hz
	c.tof += c.T
	c.D += float(c.tr["dd"])
	c.k += 1
	c.last_pts = float(c.tr["dd"]) + 2.0 - 2.0 * ded + c.T + 1.0 - hz
	if mine:
		hud.pop("+%s" % Sport.num(c.last_pts, 2), Hud.GOLD if e < 9 else (Hud.TEAL if e < 22 else Hud.CORAL), Vector2(hud.W * 0.5, hud.H * 0.24), 1.3)
		if hz > 0.0:
			hud.pop("FORA DA ZONA  -%s" % Sport.num(hz, 1), Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.32), 0.8)
		if e < 9:
			cheer(0.35)
	if c.k >= n:
		# último elemento: {a} de novo ao tocar a lona amortece e a ginasta fica parada
		c.stuck = f.rip == 1 and e < 25.0
		if not c.stuck:
			c.ded += 0.1
		_bed_total(c)
		c.st = "parada"
		if vis:
			Sfx.play("trampolim", 0.5)
		if mine:
			hud.say(Sport.num(c.pts, 2) + " PONTOS", ("Parada firme" if c.stuck else "Sobrou um salto no fim (-0,2)") + " · D %s · E %s · voo %s · desloc. %s" % [Sport.num(c.D, 1), Sport.num(float(c.res["E"]), 1), Sport.num(c.tof, 2), Sport.num(float(c.res["H"]), 1)], Hud.GOLD, 3.2)
			cheer(0.9 if c.stuck else 0.6)
			note("fim da série")
		return
	c.st = "lona"
	c.qpress = -1.0
	c.ring = 0.3
	if vis:
		Sfx.play("trampolim", 0.5)


## Nota da série: dificuldade + execução (até 20) + tempo de voo (segundos) + deslocamento horizontal (até 10).
## Série interrompida vale pelos elementos feitos.
func _bed_total(c: Act) -> void:
	var n := float(c.list.size())
	var part := c.k / n
	var E := maxf(0.0, 20.0 * part - 2.0 * c.ded)
	var H := maxf(0.0, 10.0 * part - c.hd)
	c.pts = c.D + E + c.tof + H
	c.res = {"E": E, "H": H, "cod": "QUEDA" if c.fell else "D %s" % Sport.num(c.D, 1), "linha": "D %s   E %s   VOO %s   DESLOC. %s" % [Sport.num(c.D, 1), Sport.num(E, 1), Sport.num(c.tof, 2), Sport.num(H, 1)], "notas": "QUEDA" if c.fell else ""}
	if not c.ghost:
		_sb_show(c.i, str(c.res["linha"]), str(c.res["notas"]), Sport.num(c.pts, dec))


# ------------------------------------------------------------------ salto sobre a mesa

func _vault_step(c: Act, dt: float) -> void:
	var a := A(c.i)
	var vis := not c.ghost
	var mine := _mine(c)
	var fam := str(c.tr["g"])
	var zb := ZT - 1.85
	match c.st:
		"pronto":
			if vis:
				if collar != null:
					collar.visible = fam == "yur"
				a.position = Vector3(0, 0.045, c.z)
				a.rotation = Vector3.ZERO
				if c.t < 0.1:
					a.play("parado")
			if c.ghost or c.t > (6.0 if mine else 0.8) or (mine and c.t > 0.35 and (Ctl.hit("a") or Ctl.hit("left") or Ctl.hit("right"))):
				c.st = "corre"
				c.t = 0.0
				c.v = 2.5
				c.side = 0
		"corre":
			# corrida de 25 m: alternar esquerda e direita no ritmo ganha velocidade
			var inp := _inp(c, null)
			var tap := 0
			if bool(inp["l"]) and not c.pl:
				tap = -1
			if bool(inp["r"]) and not c.pr:
				tap = 1
			c.pl = bool(inp["l"])
			c.pr = bool(inp["r"])
			if tap != 0 and tap != c.side:
				c.side = tap
				c.v = minf(c.v + 0.62, 8.4)
			c.v = maxf(3.6, c.v - (0.9 + 0.22 * c.v) * dt)
			c.z += c.v * dt
			var goal := zb - (3.3 if fam == "yur" else 0.25)
			var left := (goal - c.z) / maxf(c.v, 3.0)
			if vis:
				a.rotation = Vector3.ZERO
				a.run_at(c.v)
				a.position = Vector3(0, 0.045, c.z)
			if left < 0.75:
				c.ring = 1.0 - left / 0.75
				if mine:
					slow = lerpf(1.0, byd(0.55, 0.65, 0.8), clampf(c.ring * 1.5, 0, 1))
				var hit: bool = bool(inp["a"]) and not c.pa
				if hit or left <= -0.12:
					var qq := _ringq(c.ring) if hit else 0.0
					_pop_q(c, qq)
					c.sv = clampf((c.v - 5.4) / 2.6, 0.0, 1.0)
					c.t = 0.0
					c.qpress = -1.0
					c.qb = -1.0
					if fam == "yur":
						c.qr = qq
						c.st = "rondada"
						if vis:
							Sfx.play("passo", 0.7)
					else:
						c.qa = qq
						c.st = "voo1"
						if vis:
							Sfx.play("trampolim", 0.8)
					c.ring = 0.0
					if mine:
						slow = byd(0.34, 0.42, 0.52)
						note("impulso (%.1f m/s)" % c.v)
			c.pa = bool(inp["a"])
		"rondada":
			# rondada no chão: mãos, meia-volta e os pés batem de costas no trampolim; {a} na batida
			var L := 0.5
			var u := clampf(c.t / L, 0, 1)
			var z0 := zb - 3.3
			c.ring = c.t / L
			if vis:
				var r := OPEN.duplicate()
				r["rot"] = Vector3(360.0 * (u * u * 0.3 + u * 0.7), 0, 0)
				r["roll"] = 180.0 * smoothstep(0.25, 0.8, u)
				a.rotation = Vector3.ZERO
				a.position = Vector3(0, 0.98 - 0.22 * sin(u * PI) + 0.2 * u, lerpf(z0, zb - 0.1, u))
				a.set_rig(r, 0.08)
			var inp := _inp(c, null)
			if bool(inp["a"]) and not c.pa and c.t > 0.15 and c.qpress < 0.0:
				c.qpress = _ringq(c.ring)
				_pop_q(c, c.qpress)
			c.pa = bool(inp["a"])
			if c.t >= L * 1.12:
				c.qa = 0.5 * c.qr + 0.5 * maxf(0.0, c.qpress)
				c.st = "voo1"
				c.t = 0.0
				c.qb = -1.0
				c.ring = 0.0
				if vis:
					Sfx.play("trampolim", 0.8)
		"voo1":
			# primeiro voo: do trampolim até as mãos na mesa; {a} na hora das mãos é a repulsão
			var L := 0.40
			var u := clampf(c.t / L, 0, 1)
			var com := Vector3(0, 1.0, zb + 0.3).lerp(Vector3(0, 2.25, ZT + 0.18), u) + Vector3(0, sin(u * PI) * 0.12, 0)
			var ang := lerpf(8.0, 178.0, u * u * 0.4 + u * 0.6)
			var roll := 0.0
			if fam == "tsu":
				roll = 180.0 * smoothstep(0.1, 0.95, u)
			elif fam == "yur":
				roll = 180.0
			if vis:
				var r := OPEN.duplicate()
				r["rot"] = Vector3(ang, 0, 0)
				r["roll"] = roll
				a.rotation = Vector3.ZERO
				a.position = com
				a.set_rig(r, 0.10)
			c.ring = c.t / L
			var inp := _inp(c, null)
			if bool(inp["a"]) and not c.pa and c.t > 0.1 and c.qb < 0.0:
				c.qb = _ringq(c.ring)
				_pop_q(c, c.qb)
			c.pa = bool(inp["a"])
			if c.t >= L * 1.15:
				var q := 0.25 * c.sv + 0.30 * c.qa + 0.45 * maxf(0.0, c.qb)
				var f := _fly_new(c, a)
				f.q = q
				f.roll0 = roll
				c.fl = [f]
				var drift := rng.randfn(0.0, 0.10 + 0.45 * (1.0 - maxf(0.0, c.qb)))
				_fly_go(f, Vector3(0, 2.25, ZT + 0.18), Vector3(drift, lerpf(2.7, 4.3, q), lerpf(2.6, 3.5, q)), 1.25, 1.05)
				c.st = "ar"
				c.t = 0.0
				c.ring = -1.0
				if vis:
					Sfx.play("passo", 0.8, 0.7)
					Fx.at(dust, Vector3(0, 1.4, ZT + 0.2))
				if mine:
					slow = byd(0.36, 0.44, 0.54)
					note("repulsão na mesa")
		"ar":
			var f: Fly = c.fl[0]
			var inp := _inp(c, f)
			f.org.x += float(inp["dx"]) * 0.8 * dt
			var land := _fly_step(f, dt, inp)
			if vis:
				_fly_pose(f, "mesa")
			if land:
				_vault_land(c, f)
		"chegada":
			if vis and c.t > 1.5 and not c.reagiu:
				# cumprimenta os juízes primeiro; a reação vem depois
				c.reagiu = true
				var E := float(c.res["E"])
				var como := str(c.res["como"])
				if como == "queda":
					a.muda_base(Vector3(a.position.x, 0.3, a.position.z), a.rotation.y)
					a.ergue(0.9)
				else:
					a.play("parado", {"blend": 0.35})
				Reage.lance(a, -0.95 if como == "queda" else (1.0 if como == "cravou" and E >= 9.0 else (0.5 if E >= 8.8 else (0.0 if E >= 8.2 else -0.5))))
			if c.ghost or c.t > (4.0 if mine else 3.0) or (mine and c.t > 1.5 and Ctl.hit("a")):
				c.over = true


func _vault_land(c: Act, f: Fly) -> void:
	c.st = "chegada"
	c.t = 0.0
	var vis := not c.ghost
	var mine := _mine(c)
	if mine:
		slow = 1.0
	var e := absf(f.err)
	var a := f.a
	var x := f.com.x + f.twe * 0.45
	var d := f.com.z - (ZT + 0.75)
	var half := PropsSaltos.corridor_half(d)
	var fell := e > 38.0
	var stuck := not fell and e < 9.0 and f.rip == 1
	# descontos de execução (de 10): chegada, giro, altura, pirueta e linhas do corredor
	var ded := 0.0
	var how := "cravou"
	if fell:
		ded += 1.0 + clampf((e - 38.0) * 0.02, 0.0, 0.6)
		how = "queda"
	elif stuck:
		how = "cravou"
	elif e < 9.0:
		ded += 0.1
		how = "saltito"
	elif e < 20.0:
		ded += 0.3
		how = "passo"
	else:
		ded += 0.5
		how = "passo grande"
	ded += clampf((e - 4.0) * 0.012, 0.0, 0.5)
	ded += (1.0 - f.q) * 0.9
	ded += minf(absf(f.twe) * 0.8, 0.8)
	var line := 0.0
	if absf(x) + 0.12 > half:
		line = 0.1 if absf(x) < half + 0.25 else 0.3
	if d < 1.2:
		line = maxf(line, 0.1)
	ded += line
	# cinco juízes de execução: caem a maior e a menor, média das três
	var k := _keep(_panel(10.0 - ded, 5, 0.08, 0.1), 1)
	var js: Array = k[0]
	var E := clampf(float(k[1]) / 3.0, 0.0, 10.0)
	c.pts = float(c.tr["dd"]) + E
	c.res = {"E": E, "como": how, "linha_d": line, "cod": FAM[str(c.tr["g"])], "linha": "%s  D %s" % [str(c.tr["nome"]), Sport.num(float(c.tr["dd"]), 1)], "notas": _notes_txt(js), "j": js}
	if vis:
		_sb_show(c.i, str(c.res["linha"]), str(c.res["notas"]), Sport.num(c.pts, dec))
		var g := Vector3(x, 0.3, f.com.z)
		Sfx.play("queda", 0.6 if e < 25 else 1.0)
		Fx.at(dust, g + Vector3(0, 0.1, 0))
		var yaw := fposmod(f.roll0 + f.tw * 180.0, 360.0)
		a.rotation_degrees = Vector3(0, yaw, 0)
		var s := signf(f.err) * (1.0 if yaw < 90.0 or yaw > 270.0 else -1.0)
		a.position = g
		if fell:
			a.play_keys([[0.0, {"hip": Vector3(0, 0.62, 0), "rot": Vector3(12 * s, 0, 0), "spine": Vector3(30, 0, 0), "al": Vector3(60, 40, 0), "ar": Vector3(60, 40, 0), "tl": Vector3(70, 10, 0), "kl": 80.0, "tr": Vector3(70, 10, 0), "kr": 80.0}],
				[0.35, {"hip": Vector3(0, 0.20, 0.35 * s), "rot": Vector3(50 * s, 0, 0), "spine": Vector3(20, 0, 0), "al": Vector3(90 * s, 30, 0), "ar": Vector3(90 * s, 30, 0), "tl": Vector3(60, 12, 0), "kl": 70.0, "tr": Vector3(50, 12, 0), "kr": 60.0}],
				[1.0, {"hip": Vector3(0, 0.16, 0.45 * s), "rot": Vector3(35 * s, 0, 0), "spine": Vector3(20, 0, 0), "al": Vector3(60 * s, 30, 0), "ar": Vector3(60 * s, 30, 0), "tl": Vector3(70, 12, 0), "kl": 80.0, "tr": Vector3(60, 12, 0), "kr": 90.0}]], {"blend": 0.08})
		else:
			var st_z: float = float({"cravou": 0.0, "saltito": 0.12, "passo": 0.34, "passo grande": 0.7}[how]) * s
			a.play_keys([[0.0, _crouch(a, 0.62, 0.0)], [0.14, _crouch(a, 0.52, 0.0)], [0.55, _crouch(a, 0.72, st_z)], [1.0, _salute(a, st_z)], [3.0, _salute(a, st_z)]], {"blend": 0.08})
	if mine:
		var sub := "%s · D %s + E %s" % [str(c.tr["nome"]), Sport.num(float(c.tr["dd"]), 1), Sport.num(E, 3)]
		if line > 0.0:
			sub += " · fora do corredor -%s" % Sport.num(line, 1)
		if stuck:
			hud.say("CRAVOU! %s" % Sport.num(c.pts, 3), sub, Hud.GOLD, 3.0)
		else:
			hud.say(Sport.num(c.pts, 3), how.to_upper() + " · " + sub, Hud.CORAL if fell else Hud.WHITE, 3.0)
		if fell:
			Sfx.aww(0.8)
		else:
			cheer(clampf((E - 7.0) / 2.6, 0.3, 1.0))
		note("chegada: %s" % how)
	elif vis and not fell:
		cheer(clampf((E - 7.5) / 2.6, 0.2, 0.7))


func _crouch(a: Athlete, h: float, z: float) -> Dictionary:
	var f := a.hip_h
	return {"hip": Vector3(0, h * f, -0.10 + z), "spine": Vector3(34 * (1.0 - h) * 2.0, 0, 0), "head": Vector3(-8, 0, 0), "al": Vector3(75, 28, 0), "ar": Vector3(75, 28, 0), "el": 10.0, "er": 10.0, "fl": Vector3(0.10, 0.085, z), "fr": Vector3(-0.10, 0.085, z if absf(z) < 0.5 else z * 0.6), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}


func _salute(a: Athlete, z: float) -> Dictionary:
	return {"hip": Vector3(0, a.hip_h, z), "spine": Vector3(-6, 0, 0), "head": Vector3(-6, 0, 0), "al": Vector3(168, 16, 0), "ar": Vector3(168, 16, 0), "el": 4.0, "er": 4.0, "fl": Vector3(0.05, 0.085, z), "fr": Vector3(-0.05, 0.085, z), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}


# ------------------------------------------------------------------ IA (rivais, parceira e robô de teste)

## Botões da IA para esta apresentação neste quadro. É o mesmo jogo do jogador, com erro conforme o nível.
func _ai(c: Act, f: Fly) -> Dictionary:
	var out := {"a": false, "x": false, "dx": 0.0, "dz": 0.0, "l": false, "r": false}
	var s := minf(c.skill, 1.0)
	if f != null and f.live:
		out = _fly_ai(f)
		if kind == "cama":
			# volta para o centro da lona (os mais fracos corrigem menos)
			var pred := c.bp + c.bv * maxf(0.0, f.T - f.air_t)
			var dead := lerpf(0.5, 0.12, s)
			out["dx"] = -signf(pred.x) if absf(pred.x) > dead else 0.0
			out["dz"] = -signf(pred.y) if absf(pred.y) > dead else 0.0
		elif kind == "mesa":
			var px := f.com.x + f.v0.x * maxf(0.0, f.T - f.air_t)
			out["dx"] = -signf(px) if absf(px) > lerpf(0.5, 0.15, s) else 0.0
		return out
	var dq := _ai_dq(c)
	match c.st:
		"equilibrio":
			out["dx"] = -signf(c.bal + c.balv * lerpf(0.0, 0.25, s)) if absf(c.bal) > lerpf(0.3, 0.06, s) else 0.0
		"passada", "tabua", "rondada", "voo1", "lona":
			out["a"] = c.ring >= 1.0 + dq and c.ring < 1.0 + dq + 0.2
		"corre":
			# passadas: os melhores mantêm o ritmo mais rápido
			var per := lerpf(0.30, 0.19, s)
			var ph := fposmod(c.t, per * 2.0)
			out["l"] = ph < per * 0.5
			out["r"] = ph >= per and ph < per * 1.5
			out["a"] = c.ring >= 1.0 + dq and c.ring < 1.0 + dq + 0.2
	return out


## Erro de tempo da IA no anel atual: sorteado uma vez por anel.
func _ai_dq(c: Act) -> float:
	var key := "%d/%d/%s/%d/%d" % [c.i, c.k, c.st, round_n, int(c.ghost)]
	if key != _dq_key:
		_dq_key = key
		_dq_val = clampf(rng.randfn(0.0, lerpf(0.17, 0.035, minf(c.skill, 1.0))), -0.3, 0.1)
	return _dq_val


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if lb_on:
		# o robô monta uma lista mais segura ou mais ousada a cada vez
		if bot_list != round_n + int(listed):
			bot_list = round_n + int(listed)
			var r := RandomNumberGenerator.new()
			r.seed = int(P()["semente"]) + 5
			my_rows = _auto_list(rng.randf_range(0.25, 0.85) if kind != "mesa" else rng.randf_range(0.45, 0.9), r)
		Ctl.bot_btn["a"] = lb_t > 0.9
		return
	if cur == null or not acting or cur.over:
		return
	var c := cur
	var f: Fly = c.fl[0] if not c.fl.is_empty() else null
	var out: Dictionary
	if f != null and f.live:
		f.lead = 2.0
		out = _ai(c, f)
	elif kind in ["plataforma", "trampolim"] and c.st == "impulso":
		out = {"a": c.ring >= 1.0 + _ai_dq(c), "x": false, "dx": 0.0, "dz": 0.0}
	elif c.st in ["pronto", "agua", "chegada", "parada", "caiu"]:
		out = {"a": c.t > 0.5 and int(c.t * 60.0) % 20 == 0, "x": false, "dx": 0.0, "dz": 0.0}
	else:
		out = _ai(c, null)
	Ctl.bot_btn["a"] = bool(out["a"])
	Ctl.bot_btn["x"] = bool(out["x"])
	Ctl.bot_dir = Vector2(float(out["dx"]), -float(out["dz"]))
	if bool(out.get("l", false)):
		Ctl.bot_dir.x = -1.0
	elif bool(out.get("r", false)):
		Ctl.bot_dir.x = 1.0


# ------------------------------------------------------------------ câmera e grafismo

func _cams(_dt: float) -> void:
	var c := view
	match kind:
		"plataforma", "trampolim":
			if c == null and eco != null and not lb_on:
				c = eco
			if c != null and c.st == "pronto" and c.t < 0.03:
				# quem vai saltar já está lá em cima: corte seco, sem a câmera subir da água até a plataforma
				cam.cut(p0 + (Vector3(2.6, 1.6, 5.4) if duo else Vector3(4.2, 1.5, 2.6)), p0 + Vector3(0.0 if duo else -0.35, 0.95, 0), 40)
			if c == null or lb_on:
				cam.to(p0 + Vector3(4.6, 1.7, 3.0), p0 + Vector3(-0.35, 0.95, 0), 42, 3.0)
				return
			var f0: Fly = c.fl[0]
			var com: Vector3 = f0.com if (f0.live or f0.over) else p0 + Vector3(0, 1, 0)
			if duo:
				com.x = p0.x
			if c.st in ["pronto", "equilibrio", "impulso", "passada", "hurdle", "tabua"] and not f0.live:
				if duo:
					cam.to(p0 + Vector3(2.6, 1.6, 5.4), p0 + Vector3(0, 0.95, 0), 40, 3.0)
				else:
					cam.to(p0 + Vector3(4.2, 1.5, 2.6), p0 + Vector3(-0.35, 0.95, -0.6 if kind == "trampolim" else 0.0), 40, 3.0)
			elif c.st != "agua":
				if duo:
					cam.to(Vector3(p0.x + 1.2, lerpf(com.y, H0 * 0.5, 0.35) + 0.4, p0.z + 10.5), com - Vector3(0, 0.7, 0), 25, 9.0)
				else:
					cam.to(Vector3(p0.x + 7.0, lerpf(com.y, H0 * 0.5, 0.35) + 0.4, p0.z + 6.8), com - Vector3(0, 0.7, 0), 25, 9.0)
			else:
				if c.t > 1.5:
					var q := Vector3(com.x, 0.22, f0.com.z + 0.9)
					cam.to(q + Vector3(5.2, 0.9, 2.6), q, 27 if not duo else 33, 5.0)
				else:
					cam.to(Vector3(p0.x + 8.5, 2.4, p0.z + 5.2), Vector3(p0.x - 1.5, 0.6, f0.org.z + 1.6), 34, 6.0)
		"cama":
			var a := A(c.i) if c != null else A()
			var y := a.position.y
			cam.to(Vector3(-3.4, 1.8 + (y - 1.0) * 0.5, 7.2), Vector3(0.0, 1.75 + maxf(0, y - 1.2) * 0.85, 0), 38, 9.0)
		_:
			var a := A(c.i) if c != null else A()
			var p := a.position
			if c != null and c.st == "pronto" and c.t < 0.03:
				cam.cut(p + Vector3(1.7, 1.4, 3.2), p + Vector3(-0.3, 1.1, 0), 38)
			if c == null or lb_on or c.st == "pronto":
				cam.to(p + Vector3(1.7, 1.4, 3.2), p + Vector3(-0.3, 1.1, 0), 38, 3.0)
			elif c.st == "corre":
				cam.to(Vector3(4.2, 1.5, c.z + 3.6), Vector3(0, 1.1, c.z + 0.8), 44, 5.0)
			elif c.st in ["rondada", "voo1", "ar"]:
				cam.to(Vector3(5.8, 1.9, ZT + 2.4), Vector3(0, p.y * 0.6 + 0.5, clampf(p.z, ZT - 3.0, ZT + 5.0) + 0.2), 46, 8.0)
			else:
				cam.to(Vector3(2.8, 1.4, p.z + 4.4), p + Vector3(0, 0.95, 0), 40, 3.0)


func _judges_hud(h: Hud, js: Array, y: float) -> void:
	var n := js.size()
	var w := 74.0 if n > 7 else 88.0
	var x0 := h.W * 0.5 - n * w * 0.5
	for i in n:
		var o: Array = js[i]
		var gap := 0.0
		var col := Hud.NAVY
		if duo:
			gap = 16.0 * (int(i >= 3) + int(i >= 6)) - 16.0
			col = Hud.NAVY if i < 6 else Hud.NAVY2
		var r := Rect2(x0 + i * w + gap, y, w - 8, 54)
		h.rect(r, Color(col, 0.95 if o[1] else 0.55), 10)
		h.text(r.get_center(), Sport.num(float(o[0]), 1), 30, Hud.WHITE if o[1] else Hud.DIM, "numero")
	if duo:
		h.text(Vector2(x0 + 3 * w - 16, y - 16), "EXECUÇÃO", 18, Hud.DIM, "texto_forte")
		h.text(Vector2(x0 + 8.5 * w + 16, y - 16), "SINCRONIA", 18, Hud.DIM, "texto_forte")


func _list_hud(h: Hud) -> void:
	var n := my_rows.size()
	var rh := 46.0 if n <= 5 else 37.0
	var w := 980.0
	var x := h.W * 0.5 - w * 0.5
	var y := h.H - 120.0 - rh * n
	var title := "LISTA DE SALTOS: UM GRUPO POR SALTO"
	if kind == "cama":
		title = "FINAL: MONTE A SÉRIE (PODE ARRISCAR MAIS)" if cut_done else "MONTE A SÉRIE: DEZ ELEMENTOS SEM REPETIR"
	elif kind == "mesa":
		title = "DOIS SALTOS DE FAMÍLIAS DIFERENTES: VALE A MÉDIA"
	h.slab(Rect2(x, y - 50, w, 44), Hud.CORAL, 12)
	h.text(Vector2(h.W * 0.5, y - 28), title, 24, Hud.WHITE, "destaque")
	var tot := 0.0
	for k in n:
		var on := k == lb_row
		var yy := y + k * rh
		var e: Array = cat[int(my_rows[k][0])]
		h.slab(Rect2(x, yy, w, rh - 4), Color(Hud.NAVY2 if on else Hud.NAVY, 0.94), 10)
		if on:
			h.slab(Rect2(x - 6, yy, 10, rh - 4), Hud.GOLD, 10)
		var cy := yy + (rh - 4) * 0.5
		var dd := _row_dd(my_rows, k)
		tot += dd
		var left := ""
		var nm := ""
		match kind:
			"cama":
				left = "%d" % (k + 1)
				nm = str(e[0])
				if not str(POSN[str(e[4])]) in nm:
					nm += " (%s)" % str(POSN[str(e[4])])
			"mesa":
				left = str(FAM[str(e[1])])
				nm = str(e[0])
			_:
				left = "%s%s  %s" % [str(e[0]), str(my_rows[k][1]), "OBRIGATÓRIO" if duo and k == 0 else str(GRP[int(e[2])]).to_upper()]
				nm = "%s, %s" % [str(e[1]), str(POSN[str(my_rows[k][1])])]
		var nx := 70.0 if kind == "cama" else 290.0
		h.text(Vector2(x + 24, cy), left, 19, Hud.GOLD if on else Hud.DIM, "texto_forte", -1)
		h.text(Vector2(x + nx, cy), ("◀ " if on else "") + nm + (" ▶" if on else ""), 22 if n <= 5 else 20, Hud.WHITE, "texto_forte", -1, 0, w - nx - 120)
		h.text(Vector2(x + w - 28, cy), Sport.num(dd, 1), 24, Hud.GOLD, "numero", 1)
	h.text(Vector2(x + w - 28, y + n * rh + 14), ("MÉDIA DE D %s" % Sport.num(tot * 0.5, 2)) if kind == "mesa" else ("DIFICULDADE %s" % Sport.num(tot, 1)), 22, Hud.TEAL, "destaque", 1, 5)
	if kind in ["plataforma", "trampolim"]:
		h.hint("{up}{down} rodada  ·  {left}{right} troca o salto  ·  {x} posição  ·  {a} confirma", h.H - 50, 22)
	else:
		h.hint("{up}{down} linha  ·  {left}{right} troca  ·  {x} sugestão média, ousada ou segura  ·  {a} confirma", h.H - 50, 22)


func _fly_hud(h: Hud, c: Act, f: Fly, hint_y: float) -> void:
	var v := clampf(_fly_proj(f) / 200.0, -1, 1)
	var r := Rect2(h.W * 0.5 - 330, h.H - 128, 660, 28)
	h.rect(r.grow(6), Color(Hud.NAVY, 0.92), 12)
	h.rect(Rect2(r.position.x + 330 - 66, r.position.y, 132, 28), Color(Hud.TEAL, 0.55), 5)
	h.rect(Rect2(r.position.x + 330 - 26, r.position.y, 52, 28), Hud.GOLD, 5)
	h.rect(Rect2(r.position.x + 330 + v * 320 - 5, r.position.y - 9, 10, 46), Color.WHITE, 4)
	h.text(Vector2(r.position.x - 14, r.position.y + 14), "GIRO", 19, Hud.DIM, "texto_forte", 1, 5)
	var cod := str(c.tr["cod"])
	h.text(Vector2(h.W * 0.5, h.H - 152), (cod + "  " if cod != "" else "") + str(c.tr["nome"]), 24, Hud.WHITE, "destaque", 0, 6)
	var s := "Segure {a} para girar e solte quando a marca chegar no dourado"
	if f.tw_goal > 0.0 and not f.auto_tw:
		# pirueta: enche até a marca
		var tb := Rect2(h.W * 0.5 - 330, h.H - 200, 660, 20)
		var g := f.tw_goal / (f.tw_goal + 1.0)
		h.bar(tb, clampf(f.tw / (f.tw_goal + 1.0), 0, 1), Hud.TEAL, Vector2(g - 0.035, g + 0.035))
		h.text(Vector2(tb.position.x - 14, tb.position.y + 10), "PIRUETA", 19, Hud.DIM, "texto_forte", 1, 5)
		s = "Segure {x} até a pirueta chegar na marca, depois {a} para girar e solte no dourado"
	if f.rip_on and f.opened and f.rip == 0:
		var left := maxf(0.0, f.T - f.air_t)
		var u := 1.0 - (left - RIP_OK * 0.4) / 0.9
		var lbl := "ENTRADA!"
		if kind == "cama":
			lbl = "PARA!"
		elif kind == "mesa":
			lbl = "CRAVA!"
		h.ring(clampf(u, 0.0, 1.3), left < RIP_OK, "a", lbl, Vector2(h.W * 0.72, h.H * 0.5))
		s = "{a} de novo quando o anel fechar"
	h.hint(s, hint_y, 22)


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play":
		return
	var c := view
	var busy := c != null and _mine(c) and kind == "cama"
	if not busy and not lb_on:
		h.board(str(ev["prova"]), standings())
	if kind == "cama":
		h.clock("FINAL" if cut_done else "ELIMINATÓRIA", "SÉRIE")
	else:
		h.clock("%d/%d" % [mini(round_n + 1, tries), tries], "SALTO" if kind == "mesa" else "RODADA")
	# últimos resultados dos rivais
	for k in ticker.size():
		var tk: Array = ticker[k]
		var yy := 182.0 + k * 34.0
		h.slab(Rect2(h.W - 438, yy, 390, 30), Color(Hud.NAVY, 0.88 - 0.18 * k), 10)
		h.text(Vector2(h.W - 424, yy + 15), "%s  %s" % [tk[0], str(tk[1]).get_slice(" ", 0)], 19, Hud.WHITE, "texto_forte", -1, 0, 170)
		h.text(Vector2(h.W - 232, yy + 15), str(tk[2]), 18, Hud.DIM, "texto_forte", -1, 0, 100)
		h.text(Vector2(h.W - 60, yy + 15), str(tk[3]), 20, Hud.GOLD, "numero", 1)
	if lb_on:
		_list_hud(h)
		return
	if c == null:
		return
	if not _mine(c):
		# rival em cena: quem é e o que vai fazer
		var p: Dictionary = people[c.i]
		var sub := str(c.tr["nome"])
		if kind == "cama":
			sub = "Série da final · elemento %d de %d" % [mini(c.k + 1, c.list.size()), c.list.size()]
		elif str(c.tr["cod"]) != "":
			sub = "%s  %s" % [str(c.tr["cod"]), sub]
		h.name_card(p, Sport.num(float(c.tr["dd"]), 1), sub)
		if c.st in ["agua", "chegada"] and c.res.has("j"):
			_judges_hud(h, c.res["j"], h.H - 150)
			h.text(Vector2(h.W * 0.5, h.H - 66), "%s PONTOS" % Sport.num(c.pts, dec), 34, Hud.GOLD, "destaque", 0, 6)
		elif c.st in ["parada", "caiu"]:
			h.text(Vector2(h.W * 0.5, h.H - 66), "%s PONTOS" % Sport.num(c.pts, dec), 34, Hud.GOLD, "destaque", 0, 6)
		return
	var f: Fly = c.fl[0] if not c.fl.is_empty() else null
	match kind:
		"cama":
			_bed_hud(h, c, f)
		"mesa":
			_vault_hud(h, c, f)
		_:
			_dive_hud(h, c, f)


func _dive_hud(h: Hud, c: Act, f: Fly) -> void:
	match c.st:
		"pronto":
			var r := Rect2(h.W * 0.5 - 420, h.H - 210, 840, 118)
			h.rect(r, Color(Hud.NAVY, 0.92), 14)
			h.text(Vector2(h.W * 0.5, h.H - 172), "%s  ·  %s" % [str(c.tr["cod"]), str(c.tr["nome"])], 28, Hud.WHITE, "destaque", 0, 0, 800)
			h.text(Vector2(h.W * 0.5, h.H - 130), "%s  ·  %s  ·  dificuldade %s" % [str(GRP[int(c.tr["g"])]), str(POSN[str(c.tr["pos"])]), Sport.num(float(c.tr["dd"]), 1)], 23, Hud.GOLD, "destaque")
			if round_n > 0:
				var pl := place_of(me)
				var lead := float(standings()[0]["valor"])
				var s := "Você está em %dº" % pl
				if pl > 1:
					s += " · %s atrás da liderança" % Sport.num(lead - best(me), 2)
				h.text(Vector2(h.W * 0.5, h.H - 232), s, 22, Hud.WHITE, "texto_forte", 0, 6)
			h.hint("{a} começa", h.H - 50, 24)
		"equilibrio":
			var r := Rect2(h.W * 0.5 - 260, h.H - 128, 520, 26)
			h.bar(r, 0.5 + c.bal * 0.5, Hud.TEAL, Vector2(0.42, 0.58))
			h.text(Vector2(h.W * 0.5, h.H - 156), "EQUILÍBRIO", 24, Hud.WHITE, "destaque", 0, 6)
			h.hint("{left}{right} seguram a parada de mãos no meio", h.H - 50, 24)
		"passada":
			h.ring(c.ring, absf(c.ring - 1.0) < 0.08, "a", "SALTO DE PREPARAÇÃO!", Vector2(h.W * 0.72, h.H * 0.5))
			h.hint("{a} no fim da passada, e {a} de novo no fundo da tábua", h.H - 50, 24)
		"hurdle", "tabua":
			if c.st == "tabua" and c.qpress < 0.0:
				h.ring(c.ring, absf(c.ring - 1.0) < 0.1, "a", "FUNDO DA TÁBUA!", Vector2(h.W * 0.72, h.H * 0.5))
			h.hint("{a} quando a tábua chegar ao fundo", h.H - 50, 24)
		"impulso", "ar":
			if not f.live and not f.over:
				h.ring(c.ring, absf(c.ring - 1.0) < 0.08, "a", "JUNTAS!" if duo else "PULA!", Vector2(h.W * 0.72, h.H * 0.5))
				h.hint("{a} quando o anel fechar" + (": a parceira salta no tempo dela" if duo else " e continue segurando"), h.H - 50, 24)
			elif f.live:
				_fly_hud(h, c, f, h.H - 50)
			if duo and c.fl[1].live and f.live:
				# sincronia: a marca mostra quem está adiantada no giro
				var d := clampf(((f.ang - f.target) - (c.fl[1].ang - c.fl[1].target)) / 90.0, -1.0, 1.0)
				var r := Rect2(h.W * 0.5 - 200, h.H - 250, 400, 18)
				h.bar(r, 0.5 + d * 0.5, Hud.TEAL, Vector2(0.44, 0.56))
				h.text(Vector2(r.position.x - 14, r.position.y + 9), "VOCÊ ATRÁS", 17, Hud.DIM, "texto_forte", 1, 5)
				h.text(Vector2(r.end.x + 14, r.position.y + 9), "VOCÊ NA FRENTE", 17, Hud.DIM, "texto_forte", -1, 5)
				h.text(Vector2(h.W * 0.5, r.position.y - 16), "SINCRONIA", 19, Hud.WHITE, "destaque", 0, 5)
		"agua":
			if c.res.has("j"):
				_judges_hud(h, c.res["j"], h.H - 150)


func _bed_hud(h: Hud, c: Act, f: Fly) -> void:
	var n := c.list.size()
	# parciais da série
	var x := 48.0
	h.slab(Rect2(x, 48, 330, 40), Hud.CORAL, 12)
	h.text(Vector2(x + 165, 68), "ELEMENTO %d/%d" % [mini(c.k + 1, n), n], 24, Hud.WHITE, "destaque")
	var rows := [["DIFICULDADE", Sport.num(c.D, 1)], ["EXECUÇÃO", ("-%s" % Sport.num(2.0 * c.ded, 1)) if c.ded > 0.004 else "0,0"], ["TEMPO DE VOO", Sport.num(c.tof, 2)], ["DESLOCAMENTO", ("-%s" % Sport.num(c.hd, 1)) if c.hd > 0.004 else "0,0"], ["ALTURA AGORA", "%s s" % Sport.num(c.T, 2)]]
	for k in rows.size():
		h.slab(Rect2(x, 92 + k * 36, 330, 33), Color(Hud.NAVY, 0.88), 10)
		h.text(Vector2(x + 16, 108 + k * 36), str(rows[k][0]), 18, Hud.DIM, "texto_forte", -1)
		h.text(Vector2(x + 312, 108 + k * 36), str(rows[k][1]), 22, Hud.WHITE if k < 4 else Hud.TEAL, "numero", 1)
	# próximos elementos
	for k in range(c.k, mini(c.k + 3, n)):
		var yy := 290.0 + (k - c.k) * 30.0
		h.text(Vector2(x + 8, yy), "%d. %s" % [k + 1, str(c.list[k]["nome"])], 21 if k == c.k else 19, Hud.WHITE if k == c.k else Hud.DIM, "texto_forte", -1, 5, 420)
	# lona vista de cima: zona de salto, onde está e onde vai cair
	var m := Rect2(h.W - 250, h.H - 420, 150, 290)
	h.rect(m.grow(8), Color(Hud.NAVY, 0.9), 10)
	h.rect(m, Color(0.82, 0.86, 0.92, 0.9), 4)
	var sx := m.size.x / (BED_HX * 2.0)
	var sz := m.size.y / (BED_HZ * 2.0)
	var ctr := m.get_center()
	h.frame(Rect2(ctr.x - ZONE_HX * sx, ctr.y - ZONE_HZ * sz, ZONE_HX * 2.0 * sx, ZONE_HZ * 2.0 * sz), Hud.CORAL, 3.0, 2.0)
	h.rect(Rect2(ctr.x - 14, ctr.y - 1.5, 28, 3), Hud.CORAL, 0)
	h.rect(Rect2(ctr.x - 1.5, ctr.y - 14, 3, 28), Hud.CORAL, 0)
	var pp := ctr + Vector2(c.bp.x * sx, c.bp.y * sz)
	if f != null and f.live:
		var pred := c.bp + c.bv * maxf(0.0, f.T - f.air_t)
		var pq := ctr + Vector2(clampf(pred.x, -BED_HX * 1.15, BED_HX * 1.15) * sx, clampf(pred.y, -BED_HZ * 1.1, BED_HZ * 1.1) * sz)
		h.frame(Rect2(pq - Vector2(9, 9), Vector2(18, 18)), Hud.GOLD, 3.0, 9.0)
	h.rect(Rect2(pp - Vector2(6, 6), Vector2(12, 12)), Hud.NAVY, 6)
	h.text(Vector2(ctr.x, m.position.y - 22), "LONA", 18, Hud.WHITE, "texto_forte", 0, 5)
	match c.st:
		"aquece":
			h.hint("Preparação: {a} no fundo da lona dá altura. As setas trazem de volta para o centro.", h.H - 50, 22)
		"lona":
			if c.ring >= 0.0 and c.qpress < 0.0:
				h.ring(c.ring, absf(c.ring - 1.0) < 0.08, "a", "EMPURRA!", Vector2(h.W * 0.72, h.H * 0.5))
			h.hint("{a} quando o anel fechar e continue segurando para girar", h.H - 50, 22)
		"ar":
			if f != null and f.live:
				_fly_hud(h, c, f, h.H - 50)
				if not (f.rip_on and f.opened):
					h.hint("Setas: o círculo dourado mostra onde vai cair", h.H - 84, 20)


func _vault_hud(h: Hud, c: Act, f: Fly) -> void:
	match c.st:
		"pronto":
			var r := Rect2(h.W * 0.5 - 420, h.H - 210, 840, 118)
			h.rect(r, Color(Hud.NAVY, 0.92), 14)
			h.text(Vector2(h.W * 0.5, h.H - 172), "%dº SALTO  ·  %s" % [round_n + 1, str(c.tr["nome"])], 28, Hud.WHITE, "destaque", 0, 0, 800)
			h.text(Vector2(h.W * 0.5, h.H - 130), "Família %s  ·  dificuldade %s" % [str(FAM[str(c.tr["g"])]), Sport.num(float(c.tr["dd"]), 1)], 23, Hud.GOLD, "destaque")
			h.hint("Alterne {left} {right} para correr", h.H - 50, 24)
		"corre":
			h.bar(Rect2(h.W * 0.5 - 260, h.H - 128, 520, 26), clampf((c.v - 3.6) / 4.8, 0, 1), Hud.TEAL if c.v > 7.2 else Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "VELOCIDADE  %s m/s" % Sport.num(c.v, 1))
			if c.ring >= 0.0:
				h.ring(c.ring, absf(c.ring - 1.0) < 0.08, "a", "RONDADA!" if str(c.tr["g"]) == "yur" else "IMPULSO!", Vector2(h.W * 0.72, h.H * 0.5))
			h.hint("Alterne {left} {right} no ritmo das passadas  ·  {a} quando o anel fechar", h.H - 50, 24)
		"rondada":
			if c.qpress < 0.0:
				h.ring(c.ring, absf(c.ring - 1.0) < 0.08, "a", "TRAMPOLIM!", Vector2(h.W * 0.72, h.H * 0.5))
			h.hint("{a} quando os pés baterem no trampolim", h.H - 50, 24)
		"voo1":
			if c.qb < 0.0:
				h.ring(c.ring, absf(c.ring - 1.0) < 0.08, "a", "MÃOS!", Vector2(h.W * 0.72, h.H * 0.5))
			h.hint("{a} com as mãos na mesa: a repulsão dá a altura", h.H - 50, 24)
		"ar":
			if f != null and f.live:
				_fly_hud(h, c, f, h.H - 50)
				if not f.opened and f.rip == 0:
					h.hint("{left}{right} corrigem o desvio para chegar dentro do corredor", h.H - 84, 20)
		"chegada":
			if c.res.has("j"):
				_judges_hud(h, c.res["j"], h.H - 150)
