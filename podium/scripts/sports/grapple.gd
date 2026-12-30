extends Duel
## Judô, luta livre e greco-romana. Em pé: o direcional empurra e puxa o adversário, que reage com atraso; inverter a força de
## repente pega a reação dele e abre o golpe (ação e reação). Direção + {a} entra no golpe daquele lado.
## Na defesa, {b} bloqueia e direção + {b} contragolpeia. Depois da queda há luta de solo: imobilização,
## chave de braço e estrangulamento no judô, rolamento na luta. Passividade, saída da área, shidos e critérios de desempate seguem a regra de cada esporte.
## Os dois corpos são animados no mesmo referencial (quem ataca em z = -0.4 olhando para +Z).

# referencial: quem ataca em z = -0.38 olhando para +Z; quem defende em z = +0.38 olhando para -Z
const T0 := {"hip": Vector3(0, 0.87, -0.40), "rot": Vector3(0, 0, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.24, 1.18, 0.12), "hr": Vector3(-0.10, 1.30, 0.20), "fl": Vector3(0.20, 0.085, -0.28), "fr": Vector3(-0.18, 0.085, -0.50), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}
const U0 := {"hip": Vector3(0, 0.87, 0.40), "rot": Vector3(0, 180, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(-0.24, 1.18, -0.12), "hr": Vector3(0.10, 1.30, -0.20), "fl": Vector3(-0.20, 0.085, 0.28), "fr": Vector3(0.18, 0.085, 0.50), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.3, 0, -1)}
# luta: posição mais baixa, mãos na nuca e no braço
const T0L := {"hip": Vector3(0, 0.74, -0.46), "rot": Vector3(0, 0, 0), "spine": Vector3(38, 0, 0), "head": Vector3(-22, 0, 0), "hl": Vector3(0.22, 1.02, 0.16), "hr": Vector3(-0.08, 1.24, 0.26), "fl": Vector3(0.24, 0.085, -0.24), "fr": Vector3(-0.22, 0.085, -0.60), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}
const U0L := {"hip": Vector3(0, 0.74, 0.46), "rot": Vector3(0, 180, 0), "spine": Vector3(38, 0, 0), "head": Vector3(-22, 0, 0), "hl": Vector3(-0.22, 1.02, -0.16), "hr": Vector3(0.08, 1.24, -0.26), "fl": Vector3(-0.24, 0.085, 0.24), "fr": Vector3(0.22, 0.085, 0.60), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.3, 0, -1)}
# greco-romana: tronco ereto, braços por dentro (underhook) e cabeça no ombro; nada da cintura para baixo
const T0G := {"hip": Vector3(0, 0.83, -0.38), "rot": Vector3(0, 0, 0), "spine": Vector3(22, 0, 0), "head": Vector3(-6, 22, 0), "hl": Vector3(0.23, 1.08, 0.30), "hr": Vector3(-0.21, 1.22, 0.26), "fl": Vector3(0.22, 0.085, -0.22), "fr": Vector3(-0.20, 0.085, -0.56), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}
const U0G := {"hip": Vector3(0, 0.83, 0.38), "rot": Vector3(0, 180, 0), "spine": Vector3(22, 0, 0), "head": Vector3(-6, 22, 0), "hl": Vector3(-0.23, 1.08, -0.30), "hr": Vector3(0.21, 1.22, -0.26), "fl": Vector3(-0.22, 0.085, 0.22), "fr": Vector3(0.20, 0.085, 0.56), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.3, 0, -1)}
# solo do judô (imobilização lateral): quem segura deita atravessado sobre o peito de quem caiu de costas
const J_TOP := {"hip": Vector3(-0.50, 0.30, 1.10), "rot": Vector3(74, 90, 0), "spine": Vector3(8, 0, 0), "head": Vector3(-24, 0, 0), "hl": Vector3(0.34, 0.12, 0.84), "hr": Vector3(0.30, 0.12, 1.46), "tl": Vector3(64, 16, 0), "kl": 96.0, "tr": Vector3(30, 20, 0), "kr": 48.0}
const J_BOT := {"hip": Vector3(0, 0.14, 0.78), "rot": Vector3(-90, 180, 0), "spine": Vector3(10, 0, 0), "head": Vector3(16, 0, 0), "al": Vector3(24, 62, 0), "ar": Vector3(36, 50, 0), "el": 30.0, "er": 40.0, "tl": Vector3(34, 10, 0), "kl": 62.0, "tr": Vector3(20, 10, 0), "kr": 38.0}
# chave de braço: deitado de costas, atravessado, as pernas sobre o peito e o braço do outro esticado entre elas
const B_TOP := {"hip": Vector3(-0.34, 0.15, 1.24), "rot": Vector3(-74, 90, 0), "spine": Vector3(14, 0, 0), "head": Vector3(26, 0, 0), "hl": Vector3(-0.60, 0.42, 1.21), "hr": Vector3(-0.60, 0.42, 1.27), "tl": Vector3(38, 6, 0), "kl": 58.0, "tr": Vector3(38, 6, 0), "kr": 58.0}
const B_BOT := {"hip": Vector3(0, 0.14, 0.78), "rot": Vector3(-90, 180, 0), "spine": Vector3(6, 0, 0), "head": Vector3(10, 0, 0), "hl": Vector3(-0.62, 0.40, 1.24), "ar": Vector3(36, 50, 0), "er": 90.0, "tl": Vector3(44, 10, 0), "kl": 78.0, "tr": Vector3(30, 10, 0), "kr": 60.0}
# estrangulamento: montado, as duas mãos fundas na gola
const G_TOP := {"hip": Vector3(0, 0.42, 0.86), "rot": Vector3(52, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(-0.07, 0.27, 1.36), "hr": Vector3(0.07, 0.27, 1.36), "tl": Vector3(66, 24, 0), "kl": 122.0, "tr": Vector3(66, 24, 0), "kr": 122.0}
const G_BOT := {"hip": Vector3(0, 0.14, 0.78), "rot": Vector3(-90, 180, 0), "spine": Vector3(8, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(-0.16, 0.34, 1.30), "hr": Vector3(0.16, 0.34, 1.30), "tl": Vector3(40, 14, 0), "kl": 80.0, "tr": Vector3(34, 14, 0), "kr": 70.0}
# solo da luta (par terre): quem caiu fica de bruços, quem derrubou ajoelha por trás com os braços na cintura
const L_TOP := {"hip": Vector3(0, 0.40, 0.50), "rot": Vector3(58, 0, 0), "spine": Vector3(18, 0, 0), "head": Vector3(-30, 0, 0), "hl": Vector3(0.25, 0.15, 1.00), "hr": Vector3(-0.25, 0.15, 1.00), "tl": Vector3(72, 16, 0), "kl": 122.0, "tr": Vector3(72, 16, 0), "kr": 122.0}
const L_BOT := {"hip": Vector3(0, 0.17, 0.95), "rot": Vector3(90, 0, 0), "spine": Vector3(-8, 0, 0), "head": Vector3(-26, 0, 0), "al": Vector3(150, 26, 0), "ar": Vector3(150, 26, 0), "el": 56.0, "er": 56.0, "tl": Vector3(0, 12, 0), "kl": 8.0, "tr": Vector3(0, 12, 0), "kr": 8.0}

const DV := {"right": Vector2(1, 0), "left": Vector2(-1, 0), "up": Vector2(0, 1), "down": Vector2(0, -1)}
const ARROW := {"right": "▶", "left": "◀", "up": "▲", "down": "▼"}
const RED := Color("#d8303a")
const BLUE := Color("#2a5ad0")

var judo := true
var greco := false
var vivo := [1.0, 1.0]             # leves entram e reagem mais depressa; vem da massa de cada um, não da prova
var lift: Array = []               # greco: levantamento a partir do solo
var TH := {}                       # direção -> [nome, quadros, valor, qualidade mínima]
var H := 0.5                       # altura da plataforma
var AREA := 5.0                    # meia largura da área (judô) ou raio (luta)
var st := "espera"
var st_t := 0.0
var clock := 60.0
var ctr := Vector3.ZERO
var yaw := 90.0
var pf := Vector2.ZERO             # força do jogador (direita empurra, esquerda puxa, cima/baixo para os lados)
var rf := Vector2.ZERO             # reação do rival, que persegue o oposto de pf com atraso
var rp := Vector2.ZERO             # força própria do rival (anda com o par)
var rp_t := 0.0
var bal := Vector2.ZERO            # postura do rival: para onde ele está desequilibrado
var hold_d := Vector2.ZERO
var hold_t := 0.0                  # há quanto tempo o jogador força na mesma direção
const Reader := preload("res://scripts/sports/rival.gd")
const Physique := preload("res://scripts/core/physique.gd")
var reader := Reader.new()
var atk := 0                       # quem ataca
var mv: Array = []                 # golpe em curso
var mv_k := ""
var mv_t := 0.0
var ql := 0.0
var fake := false
var ring := -1.0
var grip_velocity := Vector2.ZERO
var previous_push := ""
var r_k := "right"
var r_ql := 0.0
var ring_len := 0.68               # o rival varia o tempo da entrada
var ai_t := 3.0
var sta := [100.0, 100.0]
var pas := [0.0, 0.0]              # medidor de passividade
var shido := [0, 0]                # judô: shidos; luta: avisos
var golden := false
var vt := {}                       # volta às marcas depois da parada
var waza := [0, 0]
var yuko := [0, 0]
var period := 1
var big := [0, 0]                  # luta: maior golpe de cada um
var last_pt := -1
var act := -1                      # luta: de quem é o relógio de atividade
var act_t := 0.0
var fx: GPUParticles3D
# solo
var top := 0
var can_solo := false
var osae := 0.0
var osae_w := false
var fin := ""                      # judô: "braco" ou "gola" enquanto alguém tenta finalizar
var fin_p := 0.0                   # quanto a finalização já entrou; em 1 o outro bate
var fin_n := 0                     # puxadas desta tentativa
var fin_ja := false                # o rival só tenta uma vez por ida ao solo
var osae_y := false
var esc := 0.0
var prm := ""
var prm_t := 0.0
var prm_gap := 0.6
var prm_last := ""
var side_last := ""
var rolls := 0
var roll_t := -1.0
var s_ring := -1.0
var s_off := Vector3.ZERO
var apos_solo := false
var reagarra := 0.0
var perfect := 0
# cenário
var ref_st := {}
var boards: Array = []
var faces: Array = []
var board_t := 0.0
var ref_p := {}


func _mk(d: Dictionary, o: Dictionary) -> Dictionary:
	var r := d.duplicate()
	r.merge(o, true)
	return r


func _build_moves() -> void:
	var seoi := [
		[0.0, T0, U0],
		[0.32, {"hip": Vector3(0, 0.66, 0.08), "rot": Vector3(0, 180, 0), "spine": Vector3(24, 0, 0), "head": Vector3(0, 0, 0), "hl": Vector3(-0.16, 1.18, -0.22), "hr": Vector3(0.10, 1.20, -0.20), "fl": Vector3(-0.18, 0.085, 0.0), "fr": Vector3(0.18, 0.085, 0.0), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.2, 0, -1)},
			{"hip": Vector3(0, 0.95, 0.36), "rot": Vector3(18, 180, 0), "spine": Vector3(16, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(80, 10, 0), "ar": Vector3(85, 5, 0), "el": 10.0, "er": 10.0, "tl": Vector3(6, 6, 0), "kl": 14.0, "tr": Vector3(6, 6, 0), "kr": 14.0}],
		[0.62, {"hip": Vector3(0, 0.66, 0.14), "rot": Vector3(16, 180, 0), "spine": Vector3(50, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(-0.14, 0.86, -0.50), "hr": Vector3(0.12, 0.84, -0.48), "fl": Vector3(-0.24, 0.085, 0.0), "fr": Vector3(0.24, 0.085, 0.0), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.2, 0, -1)},
			{"hip": Vector3(0, 1.36, 0.02), "rot": Vector3(112, 180, 0), "spine": Vector3(10, 0, 0), "head": Vector3(10, 0, 0), "al": Vector3(120, 10, 0), "ar": Vector3(120, 10, 0), "el": 10.0, "er": 10.0, "tl": Vector3(-6, 12, 0), "kl": 30.0, "tr": Vector3(10, 8, 0), "kr": 16.0}],
		[0.88, {"hip": Vector3(0, 0.64, 0.08), "rot": Vector3(18, 180, 0), "spine": Vector3(56, 0, 0), "head": Vector3(-4, 0, 0), "hl": Vector3(-0.12, 0.54, -0.64), "hr": Vector3(0.14, 0.56, -0.60), "fl": Vector3(-0.26, 0.085, 0.0), "fr": Vector3(0.26, 0.085, 0.0), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.2, 0, -1)},
			{"hip": Vector3(0, 0.72, -0.88), "rot": Vector3(218, 180, 0), "spine": Vector3(16, 0, 0), "head": Vector3(24, 0, 0), "al": Vector3(90, 20, 0), "ar": Vector3(90, 20, 0), "el": 10.0, "er": 10.0, "tl": Vector3(26, 10, 0), "kl": 20.0, "tr": Vector3(12, 8, 0), "kr": 20.0}],
		[1.06, {"hip": Vector3(0, 0.68, 0.04), "rot": Vector3(12, 180, 0), "spine": Vector3(50, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(-0.14, 0.56, -0.62), "hr": Vector3(0.14, 0.58, -0.58), "fl": Vector3(-0.26, 0.085, 0.0), "fr": Vector3(0.26, 0.085, 0.0), "flf": Vector3(-0.2, 0, -1), "frf": Vector3(0.2, 0, -1)},
			{"hip": Vector3(0, 0.14, -1.12), "rot": Vector3(270, 180, 0), "spine": Vector3(14, 0, 0), "head": Vector3(18, 0, 0), "al": Vector3(20, 70, 0), "ar": Vector3(40, 50, 0), "el": 8.0, "er": 10.0, "tl": Vector3(34, 10, 0), "kl": 46.0, "tr": Vector3(18, 8, 0), "kr": 26.0}],
	]
	var uchi: Array = []
	for k: Array in seoi:
		uchi.append([k[0], (k[1] as Dictionary).duplicate(), (k[2] as Dictionary).duplicate()])
	# uchi-mata: perna de trás varre para cima
	for i: int in [2, 3]:
		var d: Dictionary = uchi[i][1]
		d.erase("fr")
		d.erase("frf")
		d["tr"] = Vector3(-62 if i == 2 else -40, 14, 0)
		d["kr"] = 12.0
		uchi[i][2]["rot"] = Vector3(uchi[i][2]["rot"].x, 180, 34 if i == 2 else 16)
	# tai-otoshi: quem ataca gira menos fundo, fica mais alto e estica a perna direita na frente das canelas de quem
	# defende; quem defende tropeça por cima da perna, girando de lado, num arco mais baixo que o do seoi-nage
	var tai: Array = []
	for k: Array in seoi:
		tai.append([k[0], (k[1] as Dictionary).duplicate(), (k[2] as Dictionary).duplicate()])
	for i: int in [1, 2, 3, 4]:
		var d: Dictionary = tai[i][1]
		var hy := (d["hip"] as Vector3).y
		d["hip"] = Vector3(-0.12, hy + 0.04, (d["hip"] as Vector3).z)
		d["spine"] = Vector3(minf((d["spine"] as Vector3).x, 34.0), 0, -8.0)
		d["rot"] = Vector3(8, 180 + (10 if i > 1 else 4), 0)
		d["fr"] = Vector3(0.40 if i > 1 else 0.22, 0.12, 0.40 if i > 1 else 0.22)
		d["frf"] = Vector3(0.3, -0.3, 1)
		d["frp"] = Vector3(0.6, 0.6, -0.3)
		d["fl"] = Vector3(-0.30, 0.085, -0.02)
	var tu: Array = [null, null, {"hip": Vector3(0.10, 1.02, 0.10), "rot": Vector3(78, 205, -18)}, {"hip": Vector3(0.06, 0.62, -0.62), "rot": Vector3(170, 200, -24)}, null]
	for i: int in [2, 3]:
		var d: Dictionary = tai[i][2]
		d["hip"] = tu[i]["hip"]
		d["rot"] = tu[i]["rot"]
	var osoto := [
		[0.0, T0, U0],
		[0.30, {"hip": Vector3(-0.26, 0.90, -0.02), "rot": Vector3(0, 0, 0), "spine": Vector3(4, 0, 0), "head": Vector3(0, 0, 0), "hl": Vector3(0.20, 1.18, 0.30), "hr": Vector3(-0.02, 1.36, 0.36), "fl": Vector3(-0.10, 0.085, 0.10), "flf": Vector3(0, 0, 1), "tr": Vector3(62, 4, 0), "kr": 20.0},
			{"hip": Vector3(0.02, 0.90, 0.46), "rot": Vector3(-12, 180, 0), "spine": Vector3(-8, 0, 0), "head": Vector3(6, 0, 0), "al": Vector3(60, 14, 0), "ar": Vector3(60, 14, 0), "el": 30.0, "er": 30.0, "tl": Vector3(10, 5, 0), "kl": 14.0, "tr": Vector3(-4, 5, 0), "kr": 12.0}],
		[0.58, {"hip": Vector3(-0.22, 0.92, 0.10), "rot": Vector3(18, 0, 0), "spine": Vector3(38, 0, 0), "head": Vector3(0, 0, 0), "hl": Vector3(0.18, 0.90, 0.66), "hr": Vector3(0.0, 0.98, 0.74), "fl": Vector3(-0.10, 0.085, 0.10), "flf": Vector3(0, 0, 1), "tr": Vector3(-58, 4, 0), "kr": 16.0},
			{"hip": Vector3(0.02, 0.74, 0.72), "rot": Vector3(-58, 180, 0), "spine": Vector3(8, 0, 0), "head": Vector3(20, 0, 0), "al": Vector3(70, 24, 0), "ar": Vector3(70, 24, 0), "el": 20.0, "er": 20.0, "tl": Vector3(40, 10, 0), "kl": 30.0, "tr": Vector3(64, 8, 0), "kr": 20.0}],
		[0.84, {"hip": Vector3(-0.20, 0.82, 0.22), "rot": Vector3(16, 0, 0), "spine": Vector3(56, 0, 0), "head": Vector3(0, 0, 0), "hl": Vector3(0.18, 0.48, 0.92), "hr": Vector3(0.0, 0.52, 1.0), "fl": Vector3(-0.10, 0.085, 0.10), "flf": Vector3(0, 0, 1), "tr": Vector3(-24, 6, 0), "kr": 30.0},
			{"hip": Vector3(0.02, 0.14, 0.96), "rot": Vector3(-90, 180, 0), "spine": Vector3(14, 0, 0), "head": Vector3(18, 0, 0), "al": Vector3(20, 66, 0), "ar": Vector3(40, 50, 0), "el": 8.0, "er": 10.0, "tl": Vector3(46, 10, 0), "kl": 40.0, "tr": Vector3(62, 8, 0), "kr": 36.0}],
		[1.06, {"hip": Vector3(-0.20, 0.80, 0.20), "rot": Vector3(6, 0, 0), "spine": Vector3(58, 0, 0), "head": Vector3(0, 0, 0), "hl": Vector3(0.18, 0.44, 0.90), "hr": Vector3(0.0, 0.46, 0.96), "fl": Vector3(-0.10, 0.085, 0.16), "fr": Vector3(-0.36, 0.085, -0.10), "flf": Vector3(0, 0, 1), "frf": Vector3(-0.3, 0, 1)},
			{"hip": Vector3(0.02, 0.13, 0.98), "rot": Vector3(-90, 180, 0), "spine": Vector3(12, 0, 0), "head": Vector3(14, 0, 0), "al": Vector3(14, 70, 0), "ar": Vector3(30, 56, 0), "el": 8.0, "er": 10.0, "tl": Vector3(30, 12, 0), "kl": 46.0, "tr": Vector3(20, 8, 0), "kr": 26.0}],
	]
	var dupla := [
		[0.0, T0L, U0L],
		[0.24, {"hip": Vector3(0, 0.46, -0.10), "rot": Vector3(0, 0, 0), "spine": Vector3(34, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(0.20, 0.66, 0.42), "hr": Vector3(-0.20, 0.66, 0.42), "fl": Vector3(0.14, 0.085, 0.10), "fr": Vector3(-0.18, 0.12, -0.72), "flf": Vector3(0, 0, 1), "frf": Vector3(0, -0.6, 1)},
			{"hip": Vector3(0, 0.80, 0.42), "rot": Vector3(6, 180, 0), "spine": Vector3(36, 0, 0), "head": Vector3(-6, 0, 0), "al": Vector3(70, 20, 0), "ar": Vector3(70, 20, 0), "el": 40.0, "er": 40.0, "tl": Vector3(8, 8, 0), "kl": 20.0, "tr": Vector3(6, 8, 0), "kr": 20.0}],
		[0.55, {"hip": Vector3(0, 0.80, 0.14), "rot": Vector3(0, 0, 0), "spine": Vector3(12, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.20, 0.98, 0.48), "hr": Vector3(-0.20, 0.98, 0.48), "fl": Vector3(0.16, 0.085, 0.28), "fr": Vector3(-0.16, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)},
			{"hip": Vector3(0, 1.26, 0.42), "rot": Vector3(16, 180, 0), "spine": Vector3(44, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(50, 30, 0), "ar": Vector3(50, 30, 0), "el": 20.0, "er": 20.0, "tl": Vector3(46, 16, 0), "kl": 60.0, "tr": Vector3(46, 16, 0), "kr": 60.0}],
		[0.86, {"hip": Vector3(0, 0.44, 0.44), "rot": Vector3(10, 0, 0), "spine": Vector3(44, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.20, 0.34, 0.90), "hr": Vector3(-0.20, 0.34, 0.90), "fl": Vector3(0.20, 0.085, 0.36), "fr": Vector3(-0.20, 0.12, -0.20), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, -0.6, 1)},
			{"hip": Vector3(0, 0.30, 1.0), "rot": Vector3(-66, 180, 0), "spine": Vector3(20, 0, 0), "head": Vector3(22, 0, 0), "al": Vector3(30, 60, 0), "ar": Vector3(30, 60, 0), "el": 10.0, "er": 10.0, "tl": Vector3(58, 22, 0), "kl": 60.0, "tr": Vector3(58, 22, 0), "kr": 60.0}],
		[1.06, {"hip": Vector3(0, 0.40, 0.62), "rot": Vector3(30, 0, 0), "spine": Vector3(40, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.26, 0.24, 1.10), "hr": Vector3(-0.26, 0.24, 1.10), "fl": Vector3(0.24, 0.085, 0.10), "fr": Vector3(-0.24, 0.10, -0.26), "flf": Vector3(0.1, -0.5, 1), "frf": Vector3(-0.1, -0.6, 1)},
			{"hip": Vector3(0, 0.14, 1.12), "rot": Vector3(-90, 180, 0), "spine": Vector3(14, 0, 0), "head": Vector3(20, 0, 0), "al": Vector3(30, 60, 0), "ar": Vector3(30, 60, 0), "el": 20.0, "er": 20.0, "tl": Vector3(50, 26, 0), "kl": 70.0, "tr": Vector3(50, 26, 0), "kr": 70.0}],
	]
	var suplex := [
		[0.0, T0L, U0L],
		[0.28, {"hip": Vector3(0, 0.76, 0.0), "rot": Vector3(-4, 0, 0), "spine": Vector3(10, 0, 0), "head": Vector3(0, 30, 0), "hl": Vector3(0.16, 1.0, 0.50), "hr": Vector3(-0.16, 1.0, 0.50), "fl": Vector3(0.18, 0.085, 0.16), "fr": Vector3(-0.18, 0.085, 0.10), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)},
			{"hip": Vector3(0, 0.92, 0.32), "rot": Vector3(4, 180, 0), "spine": Vector3(12, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(60, 34, 0), "ar": Vector3(60, 34, 0), "el": 50.0, "er": 50.0, "tl": Vector3(6, 8, 0), "kl": 12.0, "tr": Vector3(6, 8, 0), "kr": 12.0}],
		[0.58, {"hip": Vector3(0, 0.80, 0.14), "rot": Vector3(-46, 0, 0), "spine": Vector3(-28, 0, 0), "head": Vector3(-16, 0, 0), "al": Vector3(96, -2, 0), "ar": Vector3(96, -2, 0), "el": 34.0, "er": 34.0, "fl": Vector3(0.20, 0.10, 0.22), "fr": Vector3(-0.20, 0.10, 0.18), "flf": Vector3(0.1, -0.2, 1), "frf": Vector3(-0.1, -0.2, 1)},
			{"hip": Vector3(0, 1.36, 0.06), "rot": Vector3(62, 180, 0), "spine": Vector3(8, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(60, 40, 0), "ar": Vector3(60, 40, 0), "el": 40.0, "er": 40.0, "tl": Vector3(6, 14, 0), "kl": 34.0, "tr": Vector3(-4, 14, 0), "kr": 40.0}],
		[0.86, {"hip": Vector3(0, 0.52, 0.02), "rot": Vector3(-84, 0, 0), "spine": Vector3(-30, 0, 0), "head": Vector3(-20, 0, 0), "al": Vector3(110, 0, 0), "ar": Vector3(110, 0, 0), "el": 30.0, "er": 30.0, "fl": Vector3(0.22, 0.12, 0.30), "fr": Vector3(-0.22, 0.12, 0.28), "flf": Vector3(0.1, -0.5, 1), "frf": Vector3(-0.1, -0.5, 1)},
			{"hip": Vector3(0, 0.92, -0.78), "rot": Vector3(168, 180, 0), "spine": Vector3(20, 0, 0), "head": Vector3(30, 0, 0), "al": Vector3(80, 40, 0), "ar": Vector3(80, 40, 0), "el": 30.0, "er": 30.0, "tl": Vector3(10, 18, 0), "kl": 20.0, "tr": Vector3(30, 14, 0), "kr": 30.0}],
		[1.10, {"hip": Vector3(0, 0.20, 0.0), "rot": Vector3(-96, 0, 0), "spine": Vector3(-4, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(120, 10, 0), "ar": Vector3(120, 10, 0), "el": 20.0, "er": 20.0, "tl": Vector3(40, 12, 0), "kl": 70.0, "tr": Vector3(40, 12, 0), "kr": 70.0},
			{"hip": Vector3(0, 0.16, -1.36), "rot": Vector3(270, 180, 0), "spine": Vector3(14, 0, 0), "head": Vector3(20, 0, 0), "al": Vector3(30, 66, 0), "ar": Vector3(30, 66, 0), "el": 10.0, "er": 10.0, "tl": Vector3(40, 12, 0), "kl": 50.0, "tr": Vector3(20, 12, 0), "kr": 40.0}],
	]
	if greco:
		# cintura: braços fechados no quadril, por cima do cinto; levanta e leva ao chão
		var cintura := dupla.duplicate(true)
		cintura[0] = [0.0, T0G, U0G]
		cintura[1] = [0.24, {"hip": Vector3(0, 0.72, -0.06), "rot": Vector3(0, 0, 0), "spine": Vector3(18, 0, 0), "head": Vector3(-6, 30, 0), "hl": Vector3(0.19, 1.00, 0.42), "hr": Vector3(-0.19, 1.00, 0.42), "fl": Vector3(0.18, 0.085, 0.12), "fr": Vector3(-0.18, 0.085, -0.30), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}, dupla[1][2]]
		# arremesso de quadril: braço e cabeça presos, o quadril entra por baixo
		var quadril := seoi.duplicate(true)
		quadril[0] = [0.0, T0G, U0G]
		# arrastão: puxa o braço, o rival gira e mostra as costas; termina atrás dele
		var arrasto := [
			[0.0, T0G, U0G],
			[0.28, {"hip": Vector3(-0.06, 0.76, -0.26), "rot": Vector3(0, 10, 0), "spine": Vector3(26, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.20, 1.02, 0.22), "hr": Vector3(-0.06, 1.06, 0.26), "fl": Vector3(0.18, 0.085, 0.0), "fr": Vector3(-0.26, 0.085, -0.42), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)},
				{"hip": Vector3(0.03, 0.82, 0.38), "rot": Vector3(6, 104, 0), "spine": Vector3(26, 0, 0), "head": Vector3(-4, 0, 0), "al": Vector3(64, 20, 0), "ar": Vector3(78, 10, 0), "el": 26.0, "er": 16.0, "tl": Vector3(14, 8, 0), "kl": 24.0, "tr": Vector3(-4, 8, 0), "kr": 22.0}],
			[0.55, {"hip": Vector3(0, 0.70, 0.02), "rot": Vector3(4, 0, 0), "spine": Vector3(24, 0, 0), "head": Vector3(-12, 24, 0), "hl": Vector3(0.18, 0.92, 0.46), "hr": Vector3(-0.18, 0.92, 0.46), "fl": Vector3(0.24, 0.085, 0.14), "fr": Vector3(-0.24, 0.085, -0.28), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)},
				{"hip": Vector3(0, 0.78, 0.46), "rot": Vector3(14, 6, 0), "spine": Vector3(30, 0, 0), "head": Vector3(-10, 0, 0), "al": Vector3(70, 20, 0), "ar": Vector3(70, 20, 0), "el": 40.0, "er": 40.0, "tl": Vector3(26, 10, 0), "kl": 40.0, "tr": Vector3(8, 10, 0), "kr": 34.0}],
			[0.84, {"hip": Vector3(0, 0.50, 0.30), "rot": Vector3(34, 0, 0), "spine": Vector3(24, 0, 0), "head": Vector3(-24, 0, 0), "hl": Vector3(0.22, 0.42, 0.84), "hr": Vector3(-0.22, 0.42, 0.84), "tl": Vector3(60, 16, 0), "kl": 96.0, "tr": Vector3(52, 16, 0), "kr": 100.0},
				{"hip": Vector3(0, 0.36, 0.80), "rot": Vector3(64, 0, 0), "spine": Vector3(8, 0, 0), "head": Vector3(-24, 0, 0), "al": Vector3(128, 24, 0), "ar": Vector3(128, 24, 0), "el": 40.0, "er": 40.0, "tl": Vector3(20, 12, 0), "kl": 40.0, "tr": Vector3(10, 12, 0), "kr": 34.0}],
			[1.06, L_TOP, L_BOT],
		]
		var alto := suplex.duplicate(true)
		alto[0] = [0.0, T0G, U0G]
		TH = {"right": ["Queda pela cintura", cintura, 2, 0.42, "Cintura"], "left": ["Suplê", alto, 4, 0.60, "Suplê"], "up": ["Arremesso de quadril", quadril, 4, 0.55, "Quadril"], "down": ["Arrastão de braço", arrasto, 2, 0.46, "Arrastão"]}
		# do solo: abraça por cima, arranca do tapete e projeta por trás da cabeça
		lift = ["Levantamento", [
			[0.0, L_TOP, L_BOT],
			[0.42, {"hip": Vector3(0, 0.64, 0.46), "rot": Vector3(14, 0, 0), "spine": Vector3(40, 0, 0), "head": Vector3(-18, 0, 0), "hl": Vector3(0.20, 0.52, 0.86), "hr": Vector3(-0.20, 0.52, 0.86), "fl": Vector3(0.28, 0.085, 0.62), "fr": Vector3(-0.28, 0.085, 0.30), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)},
				{"hip": Vector3(0, 0.56, 0.92), "rot": Vector3(116, 0, 0), "spine": Vector3(14, 0, 0), "head": Vector3(-10, 0, 0), "al": Vector3(140, 30, 0), "ar": Vector3(140, 30, 0), "el": 40.0, "er": 40.0, "tl": Vector3(24, 14, 0), "kl": 50.0, "tr": Vector3(10, 14, 0), "kr": 40.0}],
			[0.80, {"hip": Vector3(0, 0.90, 0.36), "rot": Vector3(-10, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.20, 1.12, 0.62), "hr": Vector3(-0.20, 1.12, 0.62), "fl": Vector3(0.26, 0.085, 0.56), "fr": Vector3(-0.26, 0.085, 0.34), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)},
				{"hip": Vector3(0, 1.22, 0.70), "rot": Vector3(166, 0, 0), "spine": Vector3(16, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(110, 40, 0), "ar": Vector3(110, 40, 0), "el": 30.0, "er": 30.0, "tl": Vector3(20, 16, 0), "kl": 40.0, "tr": Vector3(-6, 16, 0), "kr": 36.0}],
			[1.10, {"hip": Vector3(0, 0.62, 0.20), "rot": Vector3(-58, 0, 0), "spine": Vector3(-28, 0, 0), "head": Vector3(-20, 0, 0), "al": Vector3(110, 0, 0), "ar": Vector3(110, 0, 0), "el": 30.0, "er": 30.0, "fl": Vector3(0.24, 0.10, 0.52), "fr": Vector3(-0.24, 0.10, 0.44), "flf": Vector3(0.1, -0.3, 1), "frf": Vector3(-0.1, -0.3, 1)},
				{"hip": Vector3(0, 1.04, -0.36), "rot": Vector3(238, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(20, 0, 0), "al": Vector3(80, 44, 0), "ar": Vector3(80, 44, 0), "el": 30.0, "er": 30.0, "tl": Vector3(20, 18, 0), "kl": 30.0, "tr": Vector3(30, 14, 0), "kr": 30.0}],
			[1.36, {"hip": Vector3(0, 0.20, 0.16), "rot": Vector3(-96, 0, 0), "spine": Vector3(-4, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(120, 10, 0), "ar": Vector3(120, 10, 0), "el": 20.0, "er": 20.0, "tl": Vector3(40, 12, 0), "kl": 70.0, "tr": Vector3(40, 12, 0), "kr": 70.0},
				{"hip": Vector3(0, 0.16, -1.10), "rot": Vector3(270, 0, 0), "spine": Vector3(14, 0, 0), "head": Vector3(20, 0, 0), "al": Vector3(30, 66, 0), "ar": Vector3(30, 66, 0), "el": 10.0, "er": 10.0, "tl": Vector3(40, 12, 0), "kl": 50.0, "tr": Vector3(20, 12, 0), "kr": 40.0}],
		], 4, 0.0, "Levantamento"]
	elif judo:
		TH = {"right": ["O-soto-gari", osoto, 1, 0.45], "left": ["Seoi-nage", seoi, 1, 0.45], "up": ["Uchi-mata", uchi, 1, 0.45], "down": ["Tai-otoshi", tai, 1, 0.45]}
	else:
		TH = {"right": ["Queda de duas pernas", dupla, 2, 0.42, "Queda"], "left": ["Arremesso", suplex, 4, 0.60, "Arremesso"]}


func _extra() -> Array:
	if ref_p.is_empty():
		ref_p = PropsLutas.ref_person(int(rng.seed % 97), "paleta" if str(ev["p"]["tipo"]) == "judo" else "luta")
	return [[ref_p, "arbitro"]]


## Luta: malha vermelha para o jogador e azul para o rival, como manda a regra.
func _colors() -> void:
	if judo or Cast.stub:
		return
	for i in 2:
		var a := home[0] if i == 0 else away[0]
		var c := RED if i == 0 else BLUE
		var k := a.kit.duplicate()
		k.merge({"top_col": c, "bot_col": c, "top_col2": c.darkened(0.25), "bot_col2": c.darkened(0.25), "trim_col": Color("#f4f4f4"), "shoe_col": c.darkened(0.35), "text_col": Color.WHITE}, true)
		a.dress(k)


func _swapped() -> void:
	_colors()


func _setup() -> void:
	judo = str(ev["p"]["tipo"]) == "judo"
	greco = str(ev["p"]["tipo"]) == "greco"
	hype_base = 0.28
	intro_len = 5.0
	_split()
	_build_moves()
	_colors()
	H = 0.5 if judo else 0.8
	AREA = 5.0 if judo else 4.5
	ctr = Vector3(0, H, 0)
	Stage.sky(self, "interno", 60)
	var hw := 16.0
	var hd := 13.0
	Stage.arena(self, hw, hd, 16, {"seat": Color("#e8483c") if judo else Color("#2457c8"), "seat2": Color("#2a2f55") if judo else Color("#ffb52e")})
	Stage.ground(self, "concreto", Vector2(hw * 2.0 + 2.0, hd * 2.0 + 2.0), Vector3.ZERO, {"col": Color("#2b3150"), "col2": Color("#262c48")})
	var ph := 8.0 if judo else 7.0     # meia largura da plataforma
	if judo:
		# área de combate de 10 x 10 m (amarela) e área de segurança de 3 m (vermelha)
		PropsLutas.platform(self, ph, ph, H, {"col": Color("#1a2248"), "edge": Color("#f0c84a"), "steps": [[Vector3(-ph, 0, 2.5), -90.0], [Vector3(ph, 0, 2.5), 90.0], [Vector3(0, 0, -ph), 180.0, 2.4]]})
		Stage.ground(self, "tatame", Vector2(ph * 2.0, ph * 2.0), Vector3(0, H + 0.002, 0), {"col": Color("#c8402e"), "col2": Color("#c03a2a")})
		Stage.ground(self, "tatame", Vector2(10, 10), Vector3(0, H + 0.008, 0), {"col": Color("#f0c84a"), "col2": Color("#eac040")})
		# emendas dos tatames de 2 x 1 m
		var L: Array = []
		for k in range(-7, 8):
			L.append(["l", float(k), -ph, float(k), ph])
			if k % 2 == 0:
				L.append(["l", -ph, float(k), ph, float(k)])
		Stage.lines(self, L, 0.010, Color(0, 0, 0, 0.09), H + 0.011)
		# marcas de início: branca (quem é chamado primeiro) e azul
		Stage.lines(self, [["f", -2.0, -0.25, -1.9, 0.25]], 0.05, Color("#f4f4f4"), H + 0.013)
		Stage.lines(self, [["f", 1.9, -0.25, 2.0, 0.25]], 0.05, Color("#2457b8"), H + 0.013)
	else:
		# tapete de 12 x 12 m: círculo de 9 m, zona de passividade laranja de 1 m, área de proteção de 1,5 m
		PropsLutas.platform(self, ph, ph, H, {"col": Color("#1a2248"), "edge": Color("#d8dbe2"), "steps": [[Vector3(-ph, 0, 2.5), -90.0], [Vector3(ph, 0, 2.5), 90.0], [Vector3(0, 0, -ph), 180.0, 2.4]]})
		Stage.ground(self, "tatame", Vector2(ph * 2.0, ph * 2.0), Vector3(0, H + 0.002, 0), {"col": Color("#1c3a8c"), "col2": Color("#1a3684")})
		Stage.ground(self, "tatame", Vector2(12, 12), Vector3(0, H + 0.006, 0), {"col": Color("#2a56b8"), "col2": Color("#2850ae")})
		Stage.lines(self, [["d", 0, 0, 4.5]], 0.05, Color("#f0b83a"), H + 0.010)
		Stage.lines(self, [["c", 0, 0, 4.0, 0, 360]], 1.0, Color("#e2632c"), H + 0.013)
		Stage.lines(self, [["c", 0, 0, 0.5, 0, 360]], 0.10, Color("#e2632c"), H + 0.015)
		Stage.lines(self, [["l", -0.5, 0, 0.5, 0]], 0.06, Color("#e2632c"), H + 0.015)
		# cantos vermelho e azul (diagonais opostas)
		Stage.lines(self, [["f", -6.0, 4.6, -4.6, 6.0]], 0.05, RED, H + 0.012)
		Stage.lines(self, [["f", 4.6, -6.0, 6.0, -4.6]], 0.05, BLUE, H + 0.012)
	var nm := "JUDÔ" if judo else ("LUTA GRECO-ROMANA" if greco else "LUTA LIVRE")
	var sr := PropsLutas.surround(self, ph, ph, {"title": "%s · %s" % [nm, str(ev["prova"]).to_upper()], "ca": Color("#f4f4f4") if judo else RED, "cb": Color("#2457b8") if judo else BLUE, "mesa_txt": "ARBITRAGEM"})
	boards = sr["boards"]
	faces = Props.arena_kit(self, hw, hd, {"rows": 16})
	fx = Fx.burst(self, "poeira", 18)
	ref_st = PropsLutas.ref_new(ath[-1], Vector3(0, H, -2.4))
	_stance(0.0)
	_board(true)


func _hs(a: Athlete, r: Dictionary) -> Dictionary:
	var k := a.hip_h / 0.95
	for n: String in ["hip", "hl", "hr", "fl", "fr"]:
		if r.has(n):
			r[n] = (r[n] as Vector3) * Vector3(1, k, 1)
	return r


func _ax() -> Vector3:
	var y := deg_to_rad(yaw)
	return Vector3(sin(y), 0, cos(y))


## Põe o corpo no referencial do par. flip: é o corpo de quem está do lado de lá.
func _put(a: Athlete, flip: bool) -> void:
	a.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw + (180.0 if flip else 0.0))), ctr)


## Pegada: os dois se empurram; o corpo do rival mostra para onde ele perdeu a postura.
func _stance(bl := 0.12) -> void:
	var A0 := T0 if judo else (T0G if greco else T0L)
	var B0 := U0 if judo else (U0G if greco else U0L)
	for i in 2:
		var a := home[0] if i == 0 else away[0]
		_put(a, false)
		var r := (A0 if i == 0 else B0).duplicate()
		var s := t * 2.3 + i * 1.4
		var mvk := clampf((pf + rp).length(), 0.0, 1.0)
		var L := Vector3(bal.y, 0, bal.x) if i == 1 else Vector3(pf.y * 0.25, 0, pf.x * 0.45)
		r["hip"] = (r["hip"] as Vector3) + Vector3(sin(s) * 0.02 + L.x * 0.12, sin(s * 2.0) * 0.012 - (absf(L.x) + absf(L.z)) * (0.02 if i == 1 else 0.0), cos(s) * 0.02 + L.z * 0.13)
		var fw := -L.z if i == 1 else L.z
		r["spine"] = (r["spine"] as Vector3) + Vector3(fw * 19.0, sin(s * 0.7) * 6.0, L.x * (24.0 if i == 1 else -24.0))
		for f: String in ["fl", "fr"]:
			var ph := s * (1.0 + mvk) + (0.0 if f == "fl" else PI)
			r[f] = (r[f] as Vector3) + Vector3(sin(ph * 0.5) * 0.05, maxf(0.0, sin(ph)) * (0.04 + 0.05 * mvk), cos(ph * 0.5) * (0.05 + 0.06 * mvk))
		a.set_rig(_hs(a, r), bl)
		a.grip = [0.9, 0.9]
		a.strain = 0.35 + 0.35 * mvk


## A manga acompanha o braço que segura a lapela. Primeiro posicionamos
## as duas mãos direitas e só então medimos a manga de cada braço.
func _after_pose(dt: float) -> void:
	if not judo or home.is_empty() or away.is_empty():
		return
	var weight := 1.0 if st == "pega" or st == "espera" and phase == "intro" else 0.0
	if st == "golpe":
		weight = 1.0 - smoothstep(0.055, 0.29, mv_t)
	if reagarra > 0.0:
		reagarra = maxf(0.0, reagarra - dt)
		weight *= 1.0 - smoothstep(0.0, 0.16, reagarra)
	var force := clampf(0.25 + 0.52 * (pf - rf).length() + 0.3 * bal.length(), 0.25, 1.0)
	var actors := [home[0], away[0]]
	for side: int in [1, 0]:
		for i in 2:
			var a: Athlete = actors[i]
			var b: Athlete = actors[1 - i]
			if weight > 0.0:
				var forward := _ax() * (1.0 if i == 0 else -1.0)
				var lateral := Vector3.UP.cross(forward)
				var anchor := Cloth.lapel(b) if side == 1 else Cloth.sleeve(b)
				var pull := -forward * (0.020 + 0.025 * force)
				var normal := lateral * (0.76 if side == 1 else -0.84) + forward * 0.45
				var elbow := lateral * (-0.45 if side == 1 else 0.53) + Vector3.DOWN - forward * 0.14
				a.hand_contact(side, anchor + pull, elbow, normal, weight)
			if side == 0:
				Cloth.grip(b, a.palm(1), a.palm(0), weight * force)


func _intro_cam(u: float) -> void:
	_stance()
	cam.to(Vector3(-2.6 + u, H + 1.6, 4.0), Vector3(0, H + 0.95, 0), 40, 3.0)
	_ref(1.0 / 60.0)


func _match() -> void:
	for i in 2:
		var p := P() if i == 0 else foe_p()
		vivo[i] = clampf(pow(80.0 / maxf(40.0, Physique.weight_kg(p["spec"], p["sexo"] == "f")), 0.17), 0.90, 1.10)
	clock = 60.0 if judo else 45.0
	golden = false
	waza = [0, 0]
	yuko = [0, 0]
	shido = [0, 0]
	pas = [0.0, 0.0]
	sta = [100.0, 100.0]
	big = [0, 0]
	last_pt = -1
	act = -1
	period = 1
	reader = Reader.new(foe_p(), lv(), rng.seed)
	rp_t = 0.0
	_center()
	_hajime()
	_board(true)


func _center() -> void:
	grip_velocity = Vector2.ZERO
	ctr = Vector3(0, H, 0)
	yaw = 90.0
	pf = Vector2.ZERO
	rf = Vector2.ZERO
	rp = Vector2.ZERO
	bal = Vector2.ZERO
	hold_t = 0.0


func _hajime() -> void:
	grip_velocity = Vector2.ZERO
	previous_push = ""
	st = "pega"
	st_t = 0.0
	bal = Vector2.ZERO
	rf = Vector2.ZERO
	hold_t = 0.0
	ai_t = rng.randf_range(2.4, 4.6) * lerpf(1.25, 0.8, lv())
	ring = -1.0
	s_ring = -1.0
	roll_t = -1.0
	prm = ""
	hud.pop("HAJIME!" if judo else "LUTA!", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.33), 1.4)
	Sfx.play("apito", 0.3)
	PropsLutas.ref_sign(ref_st, "frente", 0.8)


func _tick(dt: float) -> void:
	st_t += dt
	match st:
		"pega":
			_grip(dt)
		"golpe":
			_move(dt)
		"chao":
			_floor(dt)
		"solo":
			if judo:
				_solo_judo(dt)
			else:
				_solo_luta(dt)
		"fora":
			_stance(0.3)
			if st_t > 0.55:
				_separa(Vector3(0, H, 0), 0.0)
		"pausa":
			_stance(0.3)
			if st_t > 0.5:
				period = 2
				clock = 45.0
				_separa(Vector3(0, H, 0), 2.4)
		"volta", "chega":
			_volta(dt)
		"fim":
			if vt.has("vencedor"):
				_volta(dt)
	_ref(dt)
	_cams()
	board_t -= dt
	if board_t <= 0.0:
		_board()


func _run_clock(dt: float) -> void:
	if golden:
		clock += dt
	else:
		clock -= dt


## Distância de um ponto até a borda da área (negativa: fora).
func _edge(p: Vector3) -> float:
	return AREA - maxf(absf(p.x), absf(p.z)) if judo else AREA - Vector2(p.x, p.z).length()


func _body(i: int) -> Vector3:
	return ctr + _ax() * (-0.4 if i == 0 else 0.4)


static func _dirkey(d: Vector2) -> String:
	if d.length() < 0.45:
		return ""
	if absf(d.x) > absf(d.y):
		return "right" if d.x > 0.0 else "left"
	return "up" if d.y > 0.0 else "down"


# ------------------------------------------------------------------ em pé

func _grip(dt: float) -> void:
	_run_clock(dt)
	var L := lv()
	var inp := Vector2(Ctl.dir.x, Ctl.dir.y).limit_length(1.0)
	if ring >= 0.0:
		inp *= 0.25
	pf = pf.lerp(inp, 1.0 - exp(-dt * (12.0 - 4.5 * game_plan)))
	var pw0 := lerpf(0.55, 1.0, sta[0] / 100.0) * (1.0 + 0.13 * game_plan)
	var grip := side_plan(1)
	var pw1 := lerpf(0.55, 1.0, sta[1] / 100.0) * (1.0 + 0.13 * grip)
	# insistir na mesma direção: o rival passa a usar essa força
	if inp.length() > 0.5 and hold_d.dot(inp.normalized()) > 0.7:
		hold_t += dt
	else:
		hold_t = maxf(0.0, hold_t - dt * 3.0)
		if inp.length() > 0.5:
			hold_d = inp.normalized()
	# reação do rival: persegue o oposto da força com atraso (ação e reação)
	var res := lerpf(0.66, 0.92, L) * lerpf(0.5, 1.0, sta[1] / 100.0)
	var tau := lerpf(0.56, 0.30, L) / float(vivo[1]) * byd(1.25, 1.0, 0.85) * (1.0 + 0.23 * grip)
	# Sente a força que já chegou à pegada. Trocar o lado depois de
	# preparar a mesma entrada deixa o rival reagindo à força anterior.
	tau *= _grip_delay(_dirkey(pf))
	rf = rf.lerp(-pf * res, 1.0 - exp(-dt / tau))
	bal += ((pf + rf) * 0.95 * pw0 - bal) * (1.0 - exp(-3.5 * dt))
	bal = bal.limit_length(1.0)
	_ai_push(dt, L)
	sta[0] = clampf(sta[0] + dt * (6.5 - (10.5 + 1.8 * game_plan) * pf.length()), 0.0, 100.0)
	sta[1] = clampf(sta[1] + dt * (6.5 - (4.5 * pf.length() * res + 2.5 * rp.length()) * (1.0 + 0.17 * grip)), 0.0, 100.0)
	# o par anda pelo tapete com a soma das forças
	var net := pf * pw0 + rf * 0.55 * pw1 + rp * pw1
	_move_pair(net, dt)
	# passividade
	var pt_len := 11.0 if judo else 10.0
	for i in 2:
		pas[i] += dt / pt_len
		if pas[i] >= 1.0:
			pas[i] = 0.0
			_passive(i)
			if st != "pega":
				return
	if act >= 0:
		act_t -= dt
		if act_t <= 0.0:
			var w := 1 - act
			act = -1
			_score(w, 1, "Relógio de atividade")
			if st != "pega":
				return
	_stance()
	if st != "pega":
		return
	# saída da área
	for i in 2:
		if _edge(_body(i)) < 0.0:
			_out(i)
			return
	_try(dt, L)
	if st == "pega" and clock <= 0.0 and not golden and ring < 0.0:
		_time_up()


## Passos do par e rotação da pegada conservam parte do impulso.
## Integra a velocidade do par durante o passo inteiro, inclusive nas inversões.
func _move_pair(net: Vector2, dt: float) -> void:
	var tau := 0.088 if judo else 0.112
	var old := grip_velocity
	grip_velocity = grip_velocity.lerp(net, 1.0 - exp(-dt / tau))
	var travel := net * dt + (old - grip_velocity) * tau
	var turn := travel.y * 42.0
	yaw += 0.5 * turn
	ctr += _ax() * travel.x * 1.15
	yaw += 0.5 * turn


func _grip_delay(direction: String) -> float:
	if direction.is_empty():
		return 1.0
	var known := reader.expects(direction)
	return 1.0 - 0.53 * known * (1.0 - 0.4 * reader.nerves())


func _read_mat() -> void:
	var margin := float(pts[1] - pts[0]) / 2.0
	if judo:
		margin = float(waza[1] - waza[0]) + 0.5 * float(yuko[1] - yuko[0])
	reader.situation(margin, 0.0 if golden else clock / (60.0 if judo else 45.0), golden or act >= 0)


## O rival também força: empurra o jogador para a borda, gira para sair dela, ou só disputa a pegada.
func _ai_push(dt: float, L: float) -> void:
	rp_t -= dt
	if rp_t > 0.0:
		return
	_read_mat()
	rp_t = rng.randf_range(0.7, 1.5)
	var er := _edge(_body(1))
	var ep := _edge(_body(0))
	var want := Vector2.ZERO
	if sta[1] < 15.0:
		want = Vector2.ZERO
	elif er < 1.7:
		# de costas para a borda: gira e empurra de volta
		want = Vector2(-0.8, (1.0 if rng.randf() < 0.5 else -1.0) * (0.5 + 0.5 * L))
	elif ep < 2.2 and rng.randf() < 0.45 + 0.4 * L:
		want = Vector2(-1.0, 0.0)
	else:
		var r := rng.randf() + 0.10 * reader.urgency + 0.10 * (reader.trait_of("agressivo") - 0.5)
		if r < 0.40:
			want = Vector2.ZERO
		elif r < 0.62:
			want = Vector2(-0.6, 0.0)
		elif r < 0.84:
			var side := reader.bias("up", "down")
			want = Vector2(0.0, 0.7 if rng.randf() < 0.5 - 0.36 * side else -0.7)
		else:
			want = Vector2(0.45, 0.0)
	rp = want * lerpf(0.6, 1.0, L)


func _passive(i: int) -> void:
	if judo:
		_shido(i, "Passividade")
		return
	var nm := name_of(P() if i == 0 else foe_p())
	if greco:
		# passividade: um ponto para o outro, que ainda escolhe recomeçar por cima, no solo
		shido[i] += 1
		Sfx.play("apito", 0.4)
		note("passividade %d" % i)
		_score(1 - i, 1, "Passividade de " + nm)
		if st == "pega":
			_par_terre(1 - i)
		return
	if shido[i] == 0:
		shido[i] = 1
		hud.say("AVISO DE PASSIVIDADE", nm, Hud.WHITE, 1.4)
		PropsLutas.ref_sign(ref_st, "lado_e" if i == 0 else "lado_d", 1.2)
		Sfx.play("apito", 0.4)
	elif act < 0:
		act = i
		act_t = 7.5
		hud.say("RELÓGIO DE ATIVIDADE", "%s tem 30 segundos para pontuar" % nm, Hud.CORAL if i == 0 else Hud.TEAL, 1.8)
		PropsLutas.ref_sign(ref_st, "alto_e" if i == 0 else "alto_d", 1.2)
		Sfx.play("apito", 0.4)
	note("passividade %d" % i)


func _shido(i: int, why: String) -> void:
	shido[i] += 1
	var nm := name_of(P() if i == 0 else foe_p())
	PropsLutas.ref_frase(ref_st, [["roda", 0.95], ["baixo_e" if i == 0 else "baixo_d", 1.0]])
	Sfx.play("apito", 0.4)
	note("shido %d %s" % [i, why])
	_board(true)
	if shido[i] >= 3:
		hud.say("HANSOKU-MAKE", "Terceiro shido de " + nm, Hud.CORAL if i == 0 else Hud.GOLD, 2.0)
		_finish_m(i == 1, "Hansoku-make (três shidos)")
	else:
		hud.say("SHIDO", "%s · %s" % [why, nm], Hud.CORAL if i == 0 else Hud.TEAL, 1.5)


func _out(i: int) -> void:
	note("fora %d" % i)
	st = "fora"
	st_t = 0.0
	ring = -1.0
	PropsLutas.ref_sign(ref_st, "frente", 1.0)
	if judo:
		hud.pop("MATTE!", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.3), 1.3)
		_shido(i, "Saiu da área")
	else:
		_score(1 - i, 1, "Saída da área")
		if st != "fim":
			st = "fora"
			st_t = 0.0


func _time_up() -> void:
	Sfx.play("buzina", 0.7)
	if judo:
		var a: int = waza[0] * 10 + yuko[0]
		var b: int = waza[1] * 10 + yuko[1]
		if a != b:
			_finish_m(a > b, ("Waza-ari" if waza[0] != waza[1] else "Yuko") + " no tempo normal")
		else:
			golden = true
			clock = 0.0
			hud.say("GOLDEN SCORE", "Quem pontuar vence", Hud.GOLD, 1.8)
		return
	if period == 1:
		st = "pausa"
		st_t = 0.0
		for i in 2:
			sta[i] = minf(100.0, sta[i] + 35.0)
		hud.say("INTERVALO", "%d a %d" % [pts[0], pts[1]], Hud.WHITE, 2.2)
		return
	# critérios da luta: pontos, maior golpe, menos avisos, último ponto
	var why := "%d a %d" % [pts[0], pts[1]]
	var win: bool = pts[0] > pts[1]
	if pts[0] == pts[1]:
		if big[0] != big[1]:
			win = big[0] > big[1]
			why += " · critério: golpe de maior valor"
		elif shido[0] != shido[1]:
			win = shido[0] < shido[1]
			why += " · critério: menos avisos"
		elif last_pt >= 0:
			win = last_pt == 0
			why += " · critério: último ponto"
		else:
			win = pas[0] <= pas[1]
			why += " · critério: mais ativo"
	_finish_m(win, why)


## Empurrar antes do ataque do rival não é escolher um contragolpe.
## Só uma direção nova transforma o bloqueio em resposta arriscada.
func _counter_side() -> String:
	var k := _dirkey(Ctl.dir)
	if not Ctl.bot_on and k == previous_push:
		return ""
	return k if TH.has(k) else ""


func _attack_side() -> String:
	var k := _dirkey(Ctl.intent_direction())
	if _dirkey(Ctl.dir).is_empty() and Ctl.aid(Ctl.Aid.ACTION) > 0.5:
		var best := 0.20
		for side: String in TH:
			var leverage := bal.dot(DV[side])
			if leverage > best:
				best = leverage
				k = side
	return k


func _try(dt: float, L: float) -> void:
	# ataque do jogador: direção junto com o botão
	if ring < 0.0 and Ctl.hit("a"):
		var k := _attack_side()
		if k == "" or not TH.has(k):
			hud.pop("ESCOLHA O LADO DO GOLPE", Hud.WHITE, Vector2(hud.W * 0.5, hud.H - 330), 0.9)
		elif sta[0] < 12.0:
			hud.pop("SEM FÔLEGO", Hud.CORAL, Vector2(hud.W * 0.5, hud.H - 330), 0.9)
		else:
			sta[0] = maxf(0.0, sta[0] - 16.0)
			ql = _quality(k, L) + rng.randfn(0.0, 0.035)
			fake = bal.dot(DV[k]) < 0.10
			if fake:
				pas[0] += 0.55 if judo else 0.3
				hud.pop("ATAQUE FALSO", Hud.CORAL, Vector2(hud.W * 0.5, hud.H - 330), 1.0)
			else:
				pas[0] = maxf(0.0, pas[0] - 0.8)
			_begin_move(0, k)
			return
	# ataque do adversário
	if ring >= 0.0:
		ring += dt / ring_len
		if _dirkey(Ctl.dir) != previous_push:
			previous_push = ""
		var hit := Ctl.hit("b")
		if hit or ring > maxf(1.20, 1.0 + 0.22 * Sport.ease_k()):
			var e := absf(ring - 1.0)
			var k := _counter_side()
			ring = -1.0
			ai_t = rng.randf_range(2.2, 4.6) * lerpf(1.3, 0.75, L)
			if hit and k != "" and TH.has(k):
				# contragolpe: janela estreita; errou, cai pior
				if e < 0.11 * Sport.ease_k():
					hud.pop("CONTRAGOLPE!", Hud.GOLD)
					Ctl.rumble(0.40, 0.20, 0.11)
					Sfx.play("ok", 0.7)
					ql = clampf(0.56 + 0.22 * float(P()["forca"]) - 0.14 * L + rng.randf() * 0.2 + (0.11 - e) * 1.5, float(TH[k][3]) + 0.03, 0.97)
					fake = false
					pas[0] = 0.0
					_begin_move(0, k)
				else:
					hud.pop("CONTRAGOLPE FORA DO TEMPO", Hud.CORAL)
					ql = clampf(r_ql + 0.15, 0.0, 0.99)
					fake = false
					_begin_move(1, r_k)
			elif hit and e < 0.22 * Sport.ease_k():
				hud.pop("BLOQUEOU!", Hud.TEAL)
				Ctl.rumble(0.26, 0.06, 0.08)
				note("bloqueou")
				Sfx.play("ok", 0.6)
				sta[1] = maxf(0.0, sta[1] - 12.0)
				sta[0] = maxf(0.0, sta[0] - 5.0)
				bal = bal * 0.3
			else:
				ql = r_ql
				fake = false
				_begin_move(1, r_k)
		return
	var commit := clampf((hold_t - 1.0) / 1.5, 0.0, 1.0)
	ai_t -= dt * (1.0 + 1.5 * commit)
	if ai_t <= 0.0:
		ai_t = rng.randf_range(2.2, 4.6) * lerpf(1.3, 0.75, L)
		if sta[1] < 18.0:
			return
		sta[1] -= 16.0
		r_ql = clampf((0.43 if judo else 0.47) + 0.24 * L + 0.18 * commit - 0.25 * (1.0 - sta[1] / 100.0) + 0.12 * (1.0 - sta[0] / 100.0) + rng.randfn(0.0, 0.07), 0.2, 0.98)
		var ks: Array = TH.keys()
		r_k = ks[rng.randi() % ks.size()]
		if greco:
			# grande amplitude quando sobra preparo ou falta tempo; arrastão e cintura para somar aos poucos
			var folga := r_ql - 0.60
			r_k = reader.choose({
				"right": 0.50 + 0.12 * reader.trait_of("agressivo") - 0.20 * reader.expects("left"),
				"down": 0.48 + 0.16 * reader.trait_of("tecnica") + 0.25 * reader.expects("right"),
				"left": 0.36 + 1.1 * folga + (0.15 if hold_d.x > 0.3 else 0.0),
				"up": 0.36 + 1.0 * folga + 0.10 * reader.trait_of("tecnica"),
			}, {"left": 1.0, "up": 0.7})
		elif not judo:
			var throw_chance := 0.30 + 0.18 * reader.urgency + 0.14 * (reader.trait_of("risco") - 0.5)
			r_k = "left" if r_ql > 0.66 and rng.randf() < throw_chance else "right"
		elif commit > 0.3:
			# usa a força do jogador: se ele empurra, entra girando; se puxa, varre para trás
			r_k = "left" if hold_d.x > 0.3 else ("right" if hold_d.x < -0.3 else r_k)
		if r_ql < float(TH[r_k][3]):
			# ataque sem preparo: entra e não derruba (e conta como falso)
			pas[1] += 0.4
			ql = r_ql
			fake = true
			_begin_move(1, r_k)
		else:
			pas[1] = 0.0
			ring = 0.0
			previous_push = _dirkey(Ctl.dir)
			Ctl.rumble(0.14, 0.10, 0.055)
			ring_len = byd(0.85, 0.68, 0.56) * rng.randf_range(0.8, 1.25)
			if commit > 0.5:
				hud.pop("ELE USOU A SUA FORÇA!", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.27), 1.0)


## Qualidade do golpe do jogador para o lado k: vem da postura do rival naquela direção.
func _quality(k: String, L: float) -> float:
	var proj := bal.dot(DV[k])
	return (0.20 + 0.78 * proj) * lerpf(0.8, 1.0, sta[0] / 100.0) * lerpf(1.05, 0.92, L) * lerpf(0.95, 1.05, float(P()["forca"]))


func _begin_move(i: int, k: String) -> void:
	if i == 0:
		reader.saw(k)
	report.tally("Ataques iniciados", i)
	atk = i
	mv = TH[k]
	mv_k = k
	mv_t = 0.0
	st = "golpe"
	st_t = 0.0
	ring = -1.0
	Sfx.play("vento_passa", 0.5)
	note("golpe %d %s %.2f" % [i, mv[0], ql])


func _pose_pair(ks: Array, tt: float, bl := 0.06) -> void:
	var ta: Array = []
	var ua: Array = []
	for k: Array in ks:
		ta.append([k[0], k[1]])
		ua.append([k[0], k[2]])
	var T := home[0] if atk == 0 else away[0]
	var U := away[0] if atk == 0 else home[0]
	_put(T, atk == 1)
	_put(U, atk == 1)
	T.set_rig(_hs(T, Athlete.sample_keys(ta, tt)), bl)
	U.set_rig(_hs(U, Athlete.sample_keys(ua, tt)), bl)
	T.strain = 0.9
	U.strain = 0.7


func _move(dt: float) -> void:
	var good := ql >= float(mv[3])
	mv_t += dt * (1.0 if good else 1.1) * vivo[atk]
	var ks: Array = mv[1]
	var tt := mv_t
	if not good:
		# entra, não derruba e volta
		tt = 0.30 * sin(clampf(mv_t / 0.8, 0, 1) * PI)
	elif mv_t > 0.32 and mv_t < 0.95 and ql > 0.8:
		slow = 0.55
	else:
		slow = 1.0
	_pose_pair(ks, tt)
	if not good:
		if mv_t > 0.8:
			st = "pega"
			bal = Vector2.ZERO
			rf = Vector2.ZERO
			if atk == 0 and not fake:
				hud.pop("FALTOU DESEQUILÍBRIO", Hud.CORAL)
			if not judo and (mv_k == "left" or greco and mv_k == "up"):
				# arremesso que não sai: o outro passa para as costas
				hud.pop("PASSOU PARA AS COSTAS", Hud.CORAL if atk == 0 else Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.3), 1.2)
				_score(1 - atk, 2, "Passagem para as costas")
		return
	var end := float(ks[-1][0])
	if mv_t - dt < end - 0.10 and mv_t >= end - 0.10:
		Sfx.play("queda", 1.0)
		cam.shake = 0.5
		Fx.at(fx, ctr + Vector3(0, 0.1, 0))
	if mv_t >= end + 0.12:
		slow = 1.0
		_award()


func _award() -> void:
	apos_solo = false
	st = "chao"
	st_t = 0.0
	var i := atk
	var col := Hud.GOLD if i == 0 else Hud.CORAL
	var nm := str(mv[0])
	can_solo = false
	if judo:
		pas[i] = 0.0
		if ql > 0.88:
			_ippon(i, nm, "Ippon de " + nm.to_lower())
			return
		var wz := ql >= 0.66
		if wz:
			waza[i] += 1
			PropsLutas.ref_sign(ref_st, "lado_e" if i == 0 else "lado_d", 1.6)
			if waza[i] >= 2:
				hud.say("WAZA-ARI AWASETE IPPON", nm, col, 2.0)
				cheer(1.0)
				_finish_m(i == 0, "Dois waza-ari")
				return
			hud.say("WAZA-ARI", nm, col, 1.6)
			cheer(0.7)
		else:
			if not bool(Regulamento.r("judo", "yuko", true)):
				hud.say("SEM PONTO", "Queda de lado: nesta edição não vale yuko", Hud.DIM, 1.4)
				_board(true)
				return
			yuko[i] += 1
			PropsLutas.ref_sign(ref_st, "yuko_e" if i == 0 else "yuko_d", 1.6)
			hud.say("YUKO", nm, col, 1.4)
			cheer(0.5)
		_board(true)
		if golden:
			_finish_m(i == 0, "Pontuou no golden score")
			return
		# só a queda limpa deixa seguir para o solo; na outra o rival se fecha de bruços
		can_solo = wz
	else:
		var g := int(mv[2])
		var alto: bool = mv_k in ["left", "lift"] or greco and mv_k == "up"
		if alto and ql > 0.95:
			hud.say("ENCOSTAMENTO!", nm, col, 2.0)
			cheer(1.0)
			PropsLutas.ref_sign(ref_st, "alto_e" if i == 0 else "alto_d", 2.0)
			pts[i] += 5
			_finish_m(i == 0, "Encostamento")
			return
		if alto and ql > 0.88:
			g = 5
			nm += " de grande amplitude"
		_score(i, g, nm)
		can_solo = st != "fim" and mv_k in ["right", "down"]


func _ippon(i: int, nm: String, txt: String) -> void:
	hud.say("IPPON!", nm, Hud.GOLD if i == 0 else Hud.CORAL, 2.0)
	cheer(1.0)
	PropsLutas.ref_sign(ref_st, "alto_e" if i == 0 else "alto_d", 2.2)
	waza[i] = 2
	_board(true)
	_finish_m(i == 0, txt)


## Pontos da luta, com os critérios de desempate guardados.
func _score(i: int, g: int, why: String) -> void:
	pts[i] += g
	big[i] = maxi(big[i], g)
	last_pt = i
	pas[i] = 0.0
	if act == i:
		act = -1
	hud.say("%d PONTO%s" % [g, "S" if g > 1 else ""], why, Hud.GOLD if i == 0 else Hud.CORAL, 1.5)
	cheer(0.4 + 0.12 * g)
	PropsLutas.ref_sign(ref_st, "alto_e" if i == 0 else "alto_d", 1.5)
	note("pontos %d +%d %s" % [i, g, why])
	_board(true)
	if absi(pts[0] - pts[1]) >= (8 if greco else 10):
		_finish_m(pts[0] > pts[1], "Superioridade técnica, %d a %d" % [pts[0], pts[1]])


# ------------------------------------------------------------------ solo

## O instante depois da queda não é parado: quem caiu perde o ar, encolhe as pernas e protege o pescoço; quem derrubou
## respira, ajeita a pegada e joga o peso por cima.
func _no_chao() -> void:
	if mv.is_empty() or st_t <= 0.0:
		return
	var k: Array = (mv[1] as Array)[-1]
	var T := home[0] if atk == 0 else away[0]
	var U := away[0] if atk == 0 else home[0]
	var a := (k[1] as Dictionary).duplicate()
	var b := (k[2] as Dictionary).duplicate()
	var e := smoothstep(0.05, 0.5, st_t)
	var f := sin(t * 5.2)                       # respiração curta de quem acabou de fazer força
	a["spine"] = (a.get("spine", Vector3.ZERO) as Vector3) + Vector3(3.5 * f + 5.0 * e, 3.0 * sin(t * 2.3) * e, 0)
	a["hip"] = (a["hip"] as Vector3) + Vector3(0.018 * sin(t * 2.9) * e, -0.012 * e + 0.008 * f, 0.03 * e)
	for h: String in ["hl", "hr"]:
		if a.has(h):
			a[h] = (a[h] as Vector3) + Vector3(0.02 * sin(t * 3.7 + (0.0 if h == "hl" else 2.0)), 0.015 * f, 0.02 * e) * e
	b["spine"] = (b.get("spine", Vector3.ZERO) as Vector3) + Vector3(7.0 * e + 3.0 * f, 5.0 * sin(t * 3.1) * e, 0)
	b["head"] = (b.get("head", Vector3.ZERO) as Vector3) + Vector3(12.0 * e, 10.0 * sin(t * 2.1) * e, 0)
	for l: Array in [["tl", "kl", 0.0], ["tr", "kr", 2.2]]:
		if b.has(l[0]):
			var w := sin(t * 4.1 + float(l[2]))
			b[l[0]] = (b[l[0]] as Vector3) + Vector3((13.0 + 9.0 * w) * e, 3.0 * w * e, 0)
			b[l[1]] = float(b.get(l[1], 20.0)) + (20.0 + 13.0 * w) * e
	for m: Array in [["al", "el", 0.7], ["ar", "er", 2.6]]:
		if b.has(m[0]):
			var w := sin(t * 3.3 + float(m[2]))
			b[m[0]] = (b[m[0]] as Vector3) + Vector3((22.0 + 10.0 * w) * e, (-14.0 + 5.0 * w) * e, 0)
			b[m[1]] = float(b.get(m[1], 20.0)) + (32.0 + 12.0 * w) * e
	_put(T, atk == 1)
	_put(U, atk == 1)
	T.set_rig(_hs(T, a), 0.1)
	U.set_rig(_hs(U, b), 0.1)


## Depois da queda: segue para o solo ou o árbitro manda levantar.
func _floor(dt: float) -> void:
	_run_clock(dt)
	if draw_anim:
		# Ao escapar, o par permanece onde terminou a imobilização.
		# Repetir o fim da projeção aqui arrastava o atacante de volta.
		if apos_solo:
			_solo_pose()
		else:
			_no_chao()
	if can_solo:
		if judo:
			if atk == 0:
				if st_t > 0.25 and Ctl.hit("a"):
					_solo_begin()
					return
			elif st_t > 0.6:
				if rng.randf() < 0.30 + 0.35 * lv():
					_solo_begin()
					return
				can_solo = false
		elif st_t > 0.7:
			_solo_begin()
			return
	if st_t > (1.5 if can_solo else 1.3):
		if judo:
			hud.pop("MATTE!", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.3), 1.2)
		_stand()


func _stand() -> void:
	# levantam, voltam para as marcas perto de onde estão e recomeçam
	var alvo := Vector3(clampf(ctr.x, -AREA + 1.2, AREA - 1.2), H, clampf(ctr.z, -AREA + 1.2, AREA - 1.2))
	if not judo:
		var p2 := Vector2(ctr.x, ctr.z).limit_length(AREA - 1.4)
		alvo = Vector3(p2.x, H, p2.y)
	if clock <= 0.0 and not golden:
		_time_up()
		if st != "chao":
			return
	_separa(alvo * Vector3(0.55, 1, 0.55), 0.0)


## O árbitro parou: cada um se levanta como caiu, solta a pegada e anda até a sua marca.
func _separa(alvo: Vector3, espera: float, vencedor := -1) -> void:
	st = "volta" if vencedor < 0 else "fim"
	st_t = 0.0
	pf = Vector2.ZERO
	rp = Vector2.ZERO
	bal = Vector2.ZERO
	vt = {"alvo": alvo, "espera": espera, "l": []}
	if vencedor >= 0:
		vt["vencedor"] = vencedor
	for i in 2:
		var a := home[0] if i == 0 else away[0]
		var h := a.bone_pos(0)
		var outro := (away[0] if i == 0 else home[0]).bone_pos(0)
		var no_chao := h.y - H < 0.62 * a.hip_h
		a.ik = {}
		a.strain = 0.1
		a.grip = [0.25, 0.25]
		a.muda_base(Vector3(h.x, H, h.z), atan2(outro.x - h.x, outro.z - h.z))
		if no_chao:
			a.ergue(1.15 + 0.15 * (1.0 - float(sta[i]) / 100.0))
		else:
			# O rig anterior ainda contém deslocamentos no referencial
			# compartilhado. Solta-o no mesmo quadro da troca de base.
			a.play("parado", {"blend": 0.32})
		vt["l"].append({"v": Vector3.ZERO, "chao": 1.05 if no_chao else 0.12, "ok": false})


func _volta(dt: float) -> void:
	var alvo: Vector3 = vt["alvo"]
	ctr = ctr.move_toward(alvo, dt * 2.0)
	var ax := _ax()
	var n := Vector3(-ax.z, 0, ax.x)
	var longe := 0.42 if st == "chega" else 1.05
	var prontos := 0
	for i in 2:
		var a := home[0] if i == 0 else away[0]
		var o := away[0] if i == 0 else home[0]
		var L: Dictionary = vt["l"][i]
		L["chao"] = float(L["chao"]) - dt
		var marca := alvo + ax * (longe * (-1.0 if i == 0 else 1.0))
		var d := marca - a.position
		d.y = 0.0
		if float(L["chao"]) > 0.0:
			continue
		var want := Vector3.ZERO
		if d.length() > 0.07:
			want = d.normalized() * minf(clampf(d.length() / maxf(0.4, 1.7 - st_t), 1.35, 2.7), 0.3 + d.length() * 3.2)
			# dá a volta por fora do outro, cada um pelo seu lado
			var e := a.position - o.position
			e.y = 0.0
			if st != "chega" and d.length() > 0.8 and e.length() < 1.15 and e.dot(d) < 0.0:
				want = (want + n * (1.4 if i == 0 else -1.4) * (1.15 - e.length() * 0.6)).limit_length(2.4)
		else:
			prontos += 1
		L["v"] = (L["v"] as Vector3).move_toward(want, dt * 7.0)
		var v: Vector3 = L["v"]
		a.position += v * dt
		var f := (o.position - a.position) if d.length() < 0.9 or v.length() < 0.5 else v
		if st == "fim" and d.length() < 0.55:
			f = Vector3(0.6, 0.0, 3.8) + ctr - a.position
		var y := lerp_angle(a.rotation.y, atan2(f.x, f.z), 1.0 - exp(-dt * 6.0))
		var turn := wrapf(y - a.rotation.y, -PI, PI) / maxf(dt, 0.001)
		a.rotation.y = y
		a.guard_w = 0.0
		a.drive(v, want, turn)
	if st == "fim" and (prontos == 2 or st_t > 1.95):
		var win := int(vt["vencedor"]) == 0
		vt.clear()
		var w := home[0] if win else away[0]
		var l := away[0] if win else home[0]
		w.play("parado", {"blend": 0.4})
		w.celebrate(1, 2, 0.8)
		l.play("parado", {"blend": 0.5})
		l.celebrate(2, 2, 0.8)
		l.feel("frustrado", 1.0, 6.0)
		PropsLutas.ref_sign(ref_st, "vence_d" if win else "vence_e", 2.2)
	elif st == "volta" and (prontos == 2 and st_t > float(vt["espera"]) or st_t > 6.0):
		ctr = alvo
		_hajime()
		if period == 2 and float(vt["espera"]) > 0.0:
			hud.pop("2º PERÍODO", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.26), 1.4)
		st = "chega"
	elif st == "chega" and (prontos == 2 or st_t > 1.0):
		st = "pega"
		st_t = 0.0
		reagarra = 0.16
		_stance(0.3)


func _par_terre(i: int) -> void:
	atk = i
	mv = TH["down"]
	mv_k = "down"
	bal = Vector2.ZERO
	can_solo = true
	hud.say("PAR TERRE", "%s recomeça por cima" % name_of(P() if i == 0 else foe_p()), Hud.GOLD if i == 0 else Hud.CORAL, 1.4)
	_solo_begin()


## Greco: do solo, em vez de girar, arranca o rival do tapete. Vale 4, ou 5 na grande amplitude.
func _lift(i: int, q: float) -> void:
	report.tally("Levantamentos", i)
	atk = i
	mv = lift
	mv_k = "lift"
	mv_t = 0.0
	ql = q
	fake = false
	st = "golpe"
	st_t = 0.0
	s_ring = -1.0
	Sfx.play("vento_passa", 0.5)
	note("levantamento %d %.2f" % [i, q])


func _solo_begin() -> void:
	st = "solo"
	apos_solo = true
	st_t = 0.0
	top = atk
	osae = 0.0
	fin = ""
	fin_ja = false
	osae_w = false
	osae_y = false
	esc = 0.0
	prm = ""
	prm_last = ""
	prm_gap = 0.8
	side_last = ""
	rolls = 0
	roll_t = -1.0
	s_ring = -0.45
	perfect = 0
	# o solo acontece onde o corpo caiu
	var ue: Vector3 = (mv[1][-1][2] as Dictionary)["hip"]
	s_off = Vector3(0, 0, ue.z - (0.78 if judo else 0.95))
	if judo:
		hud.say("OSAEKOMI!", "Imobilização", Hud.GOLD if top == 0 else Hud.CORAL, 1.2)
		PropsLutas.ref_sign(ref_st, "osae", 1.6)
	else:
		hud.pop("LUTA NO SOLO", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.3), 1.2)
	note("solo top=%d" % top)
	# As duas poses usam o mesmo modo de rig. Marcar a troca explicitamente
	# dá tempo de passar o peso do quadril aos joelhos e aos braços.
	_solo_pose()
	home[0]._snap(0.46)
	away[0]._snap(0.46)


func _solo_pose(roll := 0.0) -> void:
	var T := home[0] if top == 0 else away[0]
	var U := away[0] if top == 0 else home[0]
	var a := (J_TOP if judo else L_TOP).duplicate()
	var b := (J_BOT if judo else L_BOT).duplicate()
	var w := sin(t * 7.0)
	var e := clampf(esc, 0.0, 1.0)
	if fin != "":
		a = (B_TOP if fin == "braco" else G_TOP).duplicate()
		b = (B_BOT if fin == "braco" else G_BOT).duplicate()
		var f := clampf(fin_p, 0.0, 1.0)
		if fin == "braco":
			# o quadril sobe e o braço vai esticando conforme a chave entra
			a["hip"] = (a["hip"] as Vector3) + Vector3(0, 0.05 * f + 0.01 * w, 0)
			for h: String in ["hl", "hr"]:
				a[h] = (a[h] as Vector3) + Vector3(-0.10 * f, -0.03 * f + 0.01 * w, 0)
			b["hl"] = (b["hl"] as Vector3) + Vector3(-0.10 * f + 0.16 * (1.0 - f), -0.03 * f, 0)
		else:
			a["spine"] = Vector3(20 + 12.0 * f + 2.0 * w, 0, 0)
			b["head"] = Vector3(-14 - 12.0 * f, 8.0 * sin(t * 3.0), 0)
		b["spine"] = Vector3(8 + 7.0 * w * (0.4 + 0.6 * f), 10.0 * sin(t * 5.0) * (1.0 - 0.5 * f), 0)
		b["kl"] = float(b["kl"]) + 20.0 * w
		b["kr"] = float(b["kr"]) - 16.0 * w
	elif judo:
		# quem está por baixo se debate: ponte e pernas
		b["spine"] = Vector3(10 + 8.0 * w * (0.4 + e), 12.0 * sin(t * 5.0) * (0.3 + e), 0)
		b["tl"] = Vector3(34 + 22.0 * w * (0.3 + e), 10, 0)
		b["kl"] = 62.0 + 26.0 * w * (0.3 + e)
		b["tr"] = Vector3(20 - 18.0 * w * (0.3 + e), 10, 0)
		a["hip"] = (a["hip"] as Vector3) + Vector3(0, 0.02 * w * (0.3 + e), 0)
	else:
		b["spine"] = Vector3(-8, 8.0 * sin(t * 4.0), 0)
		a["spine"] = Vector3(18 + 6.0 * w, 0, 0)
	for d: Dictionary in [a, b]:
		for n: String in ["hip", "hl", "hr", "fl", "fr"]:
			if d.has(n):
				d[n] = (d[n] as Vector3) + s_off
	_put(T, top == 1)
	_put(U, top == 1)
	if roll != 0.0:
		# rolamento: os dois giram juntos em volta do eixo do corpo de quem está por baixo
		var base := T.transform
		var piv := base * (Vector3(0, 0.24, 0.9) + s_off)
		var rx := Transform3D(Basis(base.basis.z.normalized(), roll), piv) * Transform3D(Basis.IDENTITY, -piv)
		T.transform = rx * base
		U.transform = rx * base
	T.set_rig(_hs(T, a), 0.45)
	U.set_rig(_hs(U, b), 0.45)


## Sai da imobilização para finalizar: o relógio do osaekomi para e fica o que já foi marcado. A chave entra depressa,
## mas quem erra é virado; o estrangulamento entra aos poucos, gasta o fôlego de quem está embaixo e é mais seguro.
func _fin_begin(k: String) -> void:
	fin = k
	fin_ja = true
	fin_n = 0
	fin_p = 0.26 + 0.10 * (100.0 - sta[1 - top]) / 100.0
	prm = ""
	s_ring = -0.55
	hud.say("CHAVE DE BRAÇO" if k == "braco" else "ESTRANGULAMENTO", "Puxe no tempo até ele bater" if top == 0 else "Defenda no tempo", Hud.GOLD if top == 0 else Hud.CORAL, 1.2)
	PropsLutas.ref_sign(ref_st, "abana", 1.0)
	note("finalização %s top=%d" % [k, top])
	home[0]._snap(0.40)
	away[0]._snap(0.40)


func _fin(dt: float) -> void:
	_run_clock(dt * 0.5)
	_solo_pose()
	s_ring += dt / ((0.74 if fin == "braco" else 0.92) * (1.0 if top == 0 else lerpf(1.08, 0.92, lv())))
	if s_ring < 0.0:
		return
	var L := lv()
	var hit := Ctl.hit("a" if top == 0 else "b")
	var win := (0.17 if top == 0 else 0.15) * Sport.ease_k()
	if not hit and s_ring <= 1.0 + maxf(0.2, win):
		return
	var e := absf(s_ring - 1.0)
	var ok := hit and e < win
	var forca := 0.38 if fin == "braco" else 0.29
	var antes := fin_p
	fin_n += 1
	s_ring = -0.30
	sta[top] = maxf(0.0, sta[top] - 5.0)
	sta[1 - top] = maxf(0.0, sta[1 - top] - (4.0 if fin == "braco" else 8.0))
	var virou := false
	if top == 0:
		if ok:
			# o rival esconde o braço ou segura a gola pelo que ele lê e pelo fôlego que ainda tem
			var firme := rng.randf() < (0.18 + 0.42 * L) * lerpf(0.5, 1.0, sta[1] / 100.0)
			fin_p += forca * (1.05 - 0.55 * e / win) * (0.15 if firme else 1.0)
		else:
			fin_p -= 0.30
			virou = fin == "braco" and rng.randf() < 0.20 + 0.45 * L
	else:
		var k := _dirkey(Vector2(Ctl.dir.x, Ctl.dir.y))
		if hit and k != "" and e < 0.08 * Sport.ease_k():
			virou = true
		elif ok and k == "":
			fin_p -= 0.08
			hud.pop("DEFENDEU!", Hud.TEAL)
		else:
			fin_p += forca * lerpf(0.75, 1.10, L) * lerpf(0.85, 1.10, sta[1] / 100.0)
	if fin_p >= 1.0:
		var nm := "Chave de braço" if fin == "braco" else "Estrangulamento"
		note("bateu %d" % top)
		_ippon(top, nm + ": bateu!", "Ippon por " + nm.to_lower())
	elif virou:
		_vira()
	elif fin_p <= 0.0 or fin_n >= 5:
		note("finalização defendida")
		hud.say("MATTE!", "Finalização defendida", Hud.CORAL if top == 0 else Hud.TEAL, 1.2)
		fin = "" if fin_p <= 0.0 else fin
		_up()
	elif top == 0:
		hud.pop("ENTROU" if fin_p > antes else "ELE ESCAPOU UM POUCO", Hud.GOLD if fin_p > antes else Hud.CORAL)


## Quem estava embaixo aproveita o erro, inverte e passa a imobilizar no mesmo lugar do tapete.
func _vira() -> void:
	ctr += _ax() * 2.0 * (1.0 + s_off.z) * (1.0 if top == 0 else -1.0)
	top = 1 - top
	fin = ""
	osae = 0.0
	osae_w = false
	osae_y = false
	esc = 0.0
	prm = ""
	prm_gap = 0.7
	side_last = ""
	st_t = 0.0
	hud.say("VIRADA!", "Osaekomi", Hud.GOLD if top == 0 else Hud.CORAL, 1.3)
	PropsLutas.ref_sign(ref_st, "osae", 1.4)
	note("virada top=%d" % top)
	_solo_pose()
	home[0]._snap(0.5)
	away[0]._snap(0.5)


func _solo_judo(dt: float) -> void:
	if fin != "":
		_fin(dt)
		return
	_run_clock(dt * 0.5)
	_solo_pose()
	if st_t < 0.5:
		return
	var L := lv()
	osae += dt * 0.5
	if top == 0 and (Ctl.hit("x") or Ctl.hit("y")):
		_fin_begin("braco" if Ctl.hit("x") else "gola")
		return
	if top == 1 and not fin_ja and osae * 4.0 > 2.5:
		# larga a imobilização quando ela está escapando, quando precisa do ippon ou quando gosta do risco
		var quer := 0.10 + 0.35 * reader.trait_of("risco") + 0.6 * maxf(0.0, reader.urgency) + 0.9 * smoothstep(0.45, 0.85, esc)
		if waza[1] > waza[0]:
			quer *= 0.3
		if rng.randf() < quer * dt * 0.5:
			_fin_begin("braco" if rng.randf() < 0.25 + 0.5 * reader.trait_of("agressivo") else "gola")
			return
	if top == 0:
		# ele se debate o tempo todo; cada resposta certa esfria a fuga
		esc += dt * 0.05 * (0.5 + L)
		# o rival tenta escapar: responda com a direção certa
		if prm == "":
			prm_gap -= dt
			if prm_gap <= 0.0:
				var ks := ["left", "right", "up", "down"]
				ks.erase(prm_last)
				prm = ks[rng.randi() % ks.size()]
				prm_t = 0.0
		else:
			prm_t += dt
			if _dirkey(Vector2(Ctl.dir.x, Ctl.dir.y)) == prm:
				hud.pop("SEGUROU", Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.36), 0.8)
				sta[1] = maxf(0.0, sta[1] - 5.0)
				esc = maxf(0.0, esc - 0.06)
				prm_last = prm
				prm = ""
				prm_gap = rng.randf_range(0.30, 0.65)
			elif prm_t > lerpf(0.78, 0.50, L) * byd(1.2, 1.0, 0.85) * Sport.ease_k() * lerpf(1.0, 0.8, clampf(osae * 4.0 / 20.0, 0.0, 1.0)):
				esc += 0.42
				hud.pop("ELE ESTÁ SAINDO!", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.36), 0.8)
				prm_last = prm
				prm = ""
				prm_gap = rng.randf_range(0.30, 0.65)
	else:
		# por baixo: alterna esquerda e direita para escapar
		var k := _dirkey(Vector2(Ctl.dir.x, Ctl.dir.y))
		if Rhythm.one_button():
			k = ("left" if side_last == "right" else "right") if Rhythm.pulse() else ""
		if k in ["left", "right"] and k != side_last:
			side_last = k
			esc += 0.075 * lerpf(1.25, 0.8, L) * byd(1.2, 1.0, 0.85) * lerpf(0.7, 1.0, sta[0] / 100.0)
		esc = maxf(0.0, esc - dt * 0.08)
	if esc >= 1.0:
		hud.say("TOKETA!", "Escapou da imobilização", Hud.TEAL if top == 1 else Hud.CORAL, 1.3)
		PropsLutas.ref_sign(ref_st, "abana", 1.2)
		note("toketa")
		can_solo = false
		st = "chao"
		st_t = 0.6
		return
	# o relógio do jogo corre 4x: 5 s valem yuko, 10 s waza-ari, 20 s ippon
	if osae * 4.0 >= 5.0 and not osae_y:
		osae_y = true
		yuko[top] += 1
		note("osaekomi yuko")
		hud.pop("YUKO · 5 SEGUNDOS", Hud.GOLD if top == 0 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.30), 1.0)
		PropsLutas.ref_sign(ref_st, "yuko_e" if top == 0 else "yuko_d", 1.0)
		_board(true)
		if golden:
			_finish_m(top == 0, "Imobilização no golden score")
			return
	if osae * 4.0 >= 10.0 and not osae_w:
		osae_w = true
		yuko[top] -= 1                 # a imobilização vale a maior marca, não a soma
		waza[top] += 1
		note("osaekomi waza-ari")
		if waza[top] >= 2 or golden:
			hud.say("IPPON!", "Waza-ari por imobilização", Hud.GOLD if top == 0 else Hud.CORAL, 2.0)
			cheer(1.0)
			PropsLutas.ref_sign(ref_st, "alto_e" if top == 0 else "alto_d", 2.0)
			_board(true)
			_finish_m(top == 0, "Imobilização (waza-ari awasete ippon)" if not golden else "Imobilização no golden score")
			return
		hud.say("WAZA-ARI", "10 segundos de imobilização", Hud.GOLD if top == 0 else Hud.CORAL, 1.2)
		PropsLutas.ref_sign(ref_st, "lado_e" if top == 0 else "lado_d", 1.2)
		_board(true)
	if osae * 4.0 >= 20.0:
		_ippon(top, "Imobilização de 20 segundos", "Ippon por imobilização")


func _solo_luta(dt: float) -> void:
	_run_clock(dt)
	var L := lv()
	if roll_t >= 0.0:
		roll_t += dt / 0.85
		_solo_pose(-TAU * smoothstep(0.0, 1.0, clampf(roll_t, 0.0, 1.0)))
		if roll_t >= 1.0:
			roll_t = -1.0
			s_ring = -0.35
			if st == "solo" and rolls >= 2:
				_up()
		return
	_solo_pose()
	if st_t < 0.5:
		return
	s_ring += dt / 0.8
	if s_ring < 0.0:
		return
	var who_top := top
	if top == 0:
		var hit := Ctl.hit("a")
		if hit or s_ring > maxf(1.2, 1.0 + 0.20 * Sport.ease_k()):
			var e := absf(s_ring - 1.0)
			s_ring = -1.0
			rolls += 1
			sta[0] = maxf(0.0, sta[0] - 8.0)
			if greco and hit and Ctl.dir.y > 0.45:
				# o levantamento pede mais tempo e mais fôlego: errou, perde a vez no solo
				sta[0] = maxf(0.0, sta[0] - 12.0)
				if e < 0.12 * Sport.ease_k() and rng.randf() > 0.10 + 0.40 * L * (sta[1] / 100.0):
					_lift(0, clampf(0.96 - 2.2 * e + rng.randfn(0.0, 0.03), 0.55, 0.94))
				else:
					hud.pop("ELE COLOU NO TAPETE", Hud.CORAL)
					_up()
				return
			# o rival firma a base: só o tempo perfeito passa sempre
			if hit and e < 0.20 * Sport.ease_k() and (e < 0.07 or rng.randf() > 0.12 + 0.42 * L * (sta[1] / 100.0)):
				perfect = perfect + 1 if e < 0.07 else 0
				_roll(who_top)
			else:
				hud.pop("ELE SEGUROU A BASE" if hit and e < 0.20 * Sport.ease_k() else "FORA DO TEMPO", Hud.CORAL)
				_up()
	else:
		var hit := Ctl.hit("b")
		if hit or s_ring > maxf(1.2, 1.0 + 0.24 * Sport.ease_k()):
			var e := absf(s_ring - 1.0)
			var k := _dirkey(Vector2(Ctl.dir.x, Ctl.dir.y))
			s_ring = -1.0
			rolls += 1
			sta[1] = maxf(0.0, sta[1] - 8.0)
			if hit and k != "" and e < 0.10 * Sport.ease_k():
				hud.pop("REVERSÃO!", Hud.GOLD)
				_score(0, 1, "Reversão")
				if st == "solo":
					_up()
			elif hit and k == "" and e < 0.24 * Sport.ease_k():
				hud.pop("DEFENDEU!", Hud.TEAL)
				Sfx.play("ok", 0.6)
				if rolls >= 2:
					_up()
				else:
					s_ring = -0.5
			elif rng.randf() < 0.55 + 0.4 * L:
				if greco and rng.randf() < 0.18 + 0.30 * reader.trait_of("risco") + 0.20 * maxf(0.0, reader.urgency):
					_lift(1, clampf(0.62 + 0.28 * L + rng.randfn(0.0, 0.05), 0.55, 0.94))
				else:
					_roll(who_top)
			else:
				hud.pop("ELE NÃO CONSEGUIU GIRAR", Hud.TEAL)
				_up()


func _roll(i: int) -> void:
	roll_t = 0.0
	Sfx.play("vento_passa", 0.5)
	note("rolamento %d" % i)
	if perfect >= 2 and i == 0:
		hud.say("ENCOSTAMENTO!", "Dois rolamentos perfeitos", Hud.GOLD, 2.0)
		cheer(1.0)
		pts[0] += 2
		_finish_m(true, "Encostamento")
		return
	_score(i, 2, "Rolamento")


## O árbitro manda levantar.
func _up() -> void:
	if st != "solo":
		return
	can_solo = false
	st = "chao"
	st_t = 0.7


func _finish_m(win: bool, txt: String) -> void:
	st = "fim"
	slow = 1.0
	ring = -1.0
	_board(true)
	# Inclusive após ippon, o anúncio parte da posição real da queda.
	# Dá tempo de apoiar e levantar antes de saudar o público.
	after(0.22, func() -> void: _separa(ctr, 0.0, 0 if win else 1))
	over(win, txt)


# ------------------------------------------------------------------ árbitro, placar, câmera

func _ref(dt: float) -> void:
	var ax := _ax()
	var n := Vector3(-ax.z, 0, ax.x)
	var goal := ctr - n * (2.1 if st in ["pega", "fora", "pausa", "volta", "chega"] else 1.7) + ax * (0.5 * sin(t * 0.23))
	if st == "fim":
		goal = ctr + Vector3(0, 0, -1.6)
	goal.y = H
	PropsLutas.ref_step(ath[-1], ref_st, dt, goal, ctr)


func _clock_txt() -> String:
	var m := maxf(0.0, clock) * 4.0
	return "%d:%02d" % [int(m) / 60, int(m) % 60]


func _board(now := false) -> void:
	if boards.is_empty() and faces.is_empty():
		return
	board_t = 0.25
	if not now and st == "fim":
		return
	var sa := str(pts[0])
	var sb := str(pts[1])
	var sub: String = NAMES[stage]
	if judo:
		sa = "%d%d" % [waza[0], yuko[0]]
		sb = "%d%d" % [waza[1], yuko[1]]
		sub = "SHIDO %d · %d" % [shido[0], shido[1]] if not golden else "GOLDEN SCORE"
		if st == "solo":
			sub = "OSAEKOMI %02d" % int(osae * 4.0)
	else:
		sub = "%s · %dº PERÍODO" % [NAMES[stage], period]
		if act >= 0:
			sub = "ATIVIDADE 0:%02d" % int(maxf(0.0, act_t) * 4.0)
	PropsLutas.score(boards, faces, str(P()["pais"]), sa, str(foe_p()["pais"]), sb, _clock_txt(), sub, Color("#f4f4f4") if judo else Color("#ff6a5e"))


func _cams() -> void:
	var ax := _ax()
	var n := Vector3(-ax.z, 0, ax.x)
	if st == "fim":
		cam.to(ctr + Vector3(0.6, 1.5, 3.8), ctr + Vector3(0, 0.95, 0), 40, 2.5)
	elif st == "solo":
		var c := ctr + ax * ((s_off.z + 0.9) * (1.0 if top == 0 else -1.0))
		if fin == "braco":
			# por cima e pelo lado da cabeça: o braço preso aparece entre os dois
			cam.to(c + n * 1.5 + ax * (2.3 if top == 0 else -2.3) + Vector3(0, 1.85, 0), c + Vector3(0, 0.30, 0), 40, 3.0)
			return
		cam.to(c + n * 3.0 + Vector3(0, 1.25, 0), c + Vector3(0, 0.35, 0), 40, 3.5)
	elif st in ["golpe", "chao"]:
		cam.to(ctr + n * 3.3 + Vector3(0, 1.15, 0), ctr + Vector3(0, 0.72, 0), 42, 4.0)
	elif st == "volta":
		cam.to(ctr + n * 4.1 + Vector3(0, 1.6, 0), ctr + Vector3(0, 0.85, 0), 42, 2.4)
	else:
		cam.to(ctr + n * 3.2 + Vector3(0, 1.45, 0), ctr + Vector3(0, 0.95, 0), 40, 3.0)


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	var sub: String = ("GOLDEN SCORE" if golden else NAMES[stage]) if judo else "%s · %dº PERÍODO" % [NAMES[stage], period]
	if judo:
		h.score(P(), foe_p(), str(waza[0]), str(waza[1]), _clock_txt(), sub, [["Y%d" % yuko[0], "Y%d" % yuko[1]], ["S%d" % shido[0], "S%d" % shido[1]]])
	else:
		h.score(P(), foe_p(), str(pts[0]), str(pts[1]), _clock_txt(), sub, [["A" if shido[0] > 0 else "", "A" if shido[1] > 0 else ""]] if shido[0] + shido[1] > 0 else [])
	for i in 2:
		var x := h.W * 0.5 - 470 if i == 0 else h.W * 0.5 + 110
		# fôlego
		h.rect(Rect2(x, 130, 360, 12), Color(Hud.NAVY, 0.85), 5)
		var w2 := 354.0 * clampf(sta[i] / 100.0, 0, 1)
		h.rect(Rect2(x + 3 + (354 - w2 if i == 0 else 0.0), 132, w2, 8), Hud.TEAL if sta[i] > 25 else Hud.CORAL, 3)
		# passividade
		h.rect(Rect2(x + 120 if i == 0 else x, 146, 240, 8), Color(Hud.NAVY, 0.85), 4)
		var w3 := 236.0 * clampf(pas[i], 0, 1)
		h.rect(Rect2((x + 122 + (236 - w3)) if i == 0 else x + 2, 148, w3, 4), Hud.GOLD if pas[i] < 0.7 else Hud.CORAL, 2)
		h.text(Vector2(x + 112 if i == 0 else x + 248, 150), "PASSIVIDADE", 14, Hud.CORAL if pas[i] > 0.7 else Hud.DIM, "texto_forte", 1 if i == 0 else -1, 4)
		if act == i:
			h.text(Vector2(x + 180, 176), "RELÓGIO DE ATIVIDADE 0:%02d" % int(maxf(0.0, act_t) * 4.0), 22, Hud.CORAL, "texto_forte", 0, 5)
	if st == "pega":
		_hud_grip(h)
	elif st == "chao" and can_solo and judo and atk == 0:
		h.hint("{a} segue para a imobilização", h.H - 120, 30)
	elif st == "solo":
		_hud_solo(h)


## Texto sobre uma plaqueta escura (legível em cima do tatame claro).
func _chip(h: Hud, p: Vector2, txt: String, sz: float, col: Color, al := 0) -> void:
	var w := h.text_w(txt, sz, "texto_forte") + 20.0
	var x := p.x - w * 0.5 if al == 0 else (p.x - 10.0 if al < 0 else p.x - w + 10.0)
	h.rect(Rect2(x, p.y - sz * 0.75, w, sz * 1.5), Color(Hud.NAVY, 0.88), 6)
	h.text(p, txt, sz, col, "texto_forte", al)


func _hud_grip(h: Hud) -> void:
	var L := lv()
	# disco de postura do rival, com um golpe em cada lado
	var c := Vector2(h.W - 330, h.H * 0.60)
	var R := 92.0
	h.draw_circle(c, R + 10, Color(Hud.NAVY, 0.92), true, -1, true)
	h.draw_arc(c, R, 0, TAU, 48, Color(1, 1, 1, 0.35), 2, true)
	h.draw_arc(c, R * 0.38, 0, TAU, 32, Color(1, 1, 1, 0.18), 2, true)
	h.draw_line(c - Vector2(R, 0), c + Vector2(R, 0), Color(1, 1, 1, 0.12), 2)
	h.draw_line(c - Vector2(0, R), c + Vector2(0, R), Color(1, 1, 1, 0.12), 2)
	for k: String in TH:
		var d: Vector2 = DV[k]
		var sd := Vector2(d.x, -d.y)
		var q := _quality(k, L)
		var thr := float(TH[k][3])
		var col := Color(1, 1, 1, 0.8)
		if q >= 0.88:
			col = Hud.TEAL
		elif q >= thr:
			col = Hud.GOLD
		var a0 := sd.angle()
		h.draw_arc(c, R + 4, a0 - 0.6, a0 + 0.6, 16, col if q >= thr else Color(1, 1, 1, 0.22), 10 if q >= thr else 4, true)
		var nm := str(TH[k][0]) if judo else "%s (%d)" % [TH[k][4], int(TH[k][2])]
		if absf(sd.x) > 0.5:
			# golpes da esquerda e da direita: nome em cima e embaixo do lado, com a seta
			_chip(h, c + Vector2(sd.x * (R + 26), 0), nm, 21, col, -1 if sd.x > 0 else 1)
		else:
			_chip(h, c + Vector2(0, sd.y * (R + 34)), nm, 21, col)
		h.arrow(c + sd * (R - 16), ARROW[k], 9, col)
	# força do jogador (linha) e ponto da postura
	h.draw_line(c, c + Vector2(pf.x, -pf.y) * R * 0.5, Color(1, 1, 1, 0.55), 5, true)
	var bp := c + Vector2(bal.x, -bal.y) * R
	h.draw_circle(bp, 13, Hud.NAVY, true, -1, true)
	h.draw_circle(bp, 10, Hud.CORAL if bal.length() > 0.35 else Hud.WHITE, true, -1, true)
	_chip(h, c + Vector2(0, -R - (76 if TH.has("up") else 40)), "POSTURA DO RIVAL", 17, Hud.DIM)
	# mapa da área: a borda chegando. O mapa gira com a câmera: a direita da tela é a direita do mapa
	var mc := Vector2(250, h.H * 0.60)
	var ms := 70.0
	var e0 := _edge(_body(0))
	var e1 := _edge(_body(1))
	var warn := minf(e0, e1) < 1.3
	var fc := Hud.CORAL if warn and int(t * 6.0) % 2 == 0 else Color(1, 1, 1, 0.7)
	h.draw_circle(mc, ms * (1.45 if judo else 1.0) + 8, Color(Hud.NAVY, 0.92), true, -1, true)
	var ax := _ax()
	var n := Vector3(-ax.z, 0, ax.x)
	if judo:
		var pts4 := PackedVector2Array()
		for v: Vector3 in [Vector3(-AREA, 0, -AREA), Vector3(AREA, 0, -AREA), Vector3(AREA, 0, AREA), Vector3(-AREA, 0, AREA), Vector3(-AREA, 0, -AREA)]:
			pts4.append(mc + Vector2(v.dot(ax), -v.dot(n)) / AREA * ms)
		h.draw_polyline(pts4, fc, 3, true)
	else:
		h.draw_arc(mc, ms, 0, TAU, 40, fc, 3, true)
		h.draw_arc(mc, ms * 0.84, 0, TAU, 40, Color("#e2632c", 0.7), 6, true)
	for i in 2:
		var b := _body(i)
		var q := Vector2(b.dot(ax), -b.dot(n)) / AREA * ms
		var dc := (RED if i == 0 else BLUE) if not judo else (Color("#f4f4f4") if i == 0 else Color("#3a6ad8"))
		h.draw_circle(mc + q, 8, dc, true, -1, true)
	_chip(h, mc + Vector2(0, -ms * (1.45 if judo else 1.0) - 26), "BORDA PERTO!" if warn else "ÁREA", 17, Hud.CORAL if warn else Hud.DIM)
	if ring >= 0.0:
		var counter := not _counter_side().is_empty()
		var window := (0.11 if counter else 0.22) * Sport.ease_k()
		h.ring(ring, absf(ring - 1.0) < window, "b", "CONTRAGOLPE" if counter else "BLOQUEIO", Vector2(h.W * 0.5, h.H * 0.40))
		h.hint("{b} bloqueia  ·  nova direção + {b} contragolpeia (arriscado)", h.H - 46, 24)
	elif greco:
		h.hint("Direcional empurra e puxa: inverta de repente  ·  lado + {a}: cintura, suplê, quadril ou arrastão  ·  {b} defende", h.H - 46, 22)
	elif Ctl.aid(Ctl.Aid.ACTION) > 0.5:
		h.hint("Inverta a direção para desequilibrar  ·  solte e toque {a} para atacar o lado aberto  ·  {b} defende", h.H - 46, 22)
	elif judo:
		h.hint("Direcional empurra e puxa: inverta de repente  ·  lado + {a} golpe  ·  {b} defende", h.H - 46, 24)
	else:
		h.hint("{right} empurra, {left} puxa: inverta de repente  ·  {right}+{a} queda  ·  {left}+{a} arremesso  ·  {b} defende", h.H - 46, 22)


func _hud_solo(h: Hud) -> void:
	var c := Vector2(h.W - 300, h.H * 0.58)
	if fin != "":
		h.bar(Rect2(h.W * 0.5 - 220, h.H - 130, 440, 22), fin_p, Hud.GOLD if top == 0 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "")
		_chip(h, Vector2(h.W * 0.5, h.H - 160), "CHAVE DE BRAÇO" if fin == "braco" else "ESTRANGULAMENTO", 20, Hud.WHITE)
		if s_ring >= 0.0:
			var vira := top == 1 and not _dirkey(Ctl.dir).is_empty()
			var win := (0.17 if top == 0 else (0.08 if vira else 0.15)) * Sport.ease_k()
			h.ring(s_ring, absf(s_ring - 1.0) < win, "a" if top == 0 else "b", "PUXE!" if top == 0 else ("VIRE!" if vira else "DEFENDA!"), c)
		h.hint("{a} no fechar do anel aperta  ·  barra cheia: ele bate" if top == 0 else "{b} no anel defende  ·  direção + {b} no tempo exato vira a luta", h.H - 46, 24)
	elif judo:
		var sec := osae * 4.0
		h.bar(Rect2(h.W * 0.5 - 220, h.H - 150, 440, 22), sec / 20.0, Hud.GOLD if top == 0 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "")
		_chip(h, Vector2(h.W * 0.5, h.H - 180), "OSAEKOMI  %02d s   ·   5 s yuko   ·   10 s waza-ari   ·   20 s ippon" % int(sec), 20, Hud.WHITE)
		h.draw_rect(Rect2(h.W * 0.5 - 2, h.H - 156, 4, 34), Hud.WHITE)
		h.draw_rect(Rect2(h.W * 0.5 - 112, h.H - 152, 4, 26), Hud.WHITE)
		h.bar(Rect2(h.W * 0.5 - 220, h.H - 100, 440, 12), esc, Hud.TEAL if top == 1 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "")
		_chip(h, Vector2(h.W * 0.5 - 270, h.H - 94), "FUGA", 17, Hud.WHITE)
		if top == 0:
			if prm != "":
				h.draw_circle(c, 46, Color(Hud.NAVY, 0.9), true, -1, true)
				h.arrow(c, ARROW[prm], 30, Hud.GOLD)
				h.text(c + Vector2(0, -66), "ELE TENTA SAIR!", 24, Hud.WHITE, "destaque", 0, 6)
			h.hint("Siga a seta para segurar  ·  {x} chave de braço  ·  {y} estrangulamento", h.H - 46, 24)
		else:
			h.hint("Toque {r} várias vezes para escapar" if Rhythm.one_button() else "Alterne {left} e {right} sem parar para escapar", h.H - 46, 26)
	else:
		if roll_t < 0.0 and s_ring >= 0.0:
			if top == 0:
				h.ring(s_ring, absf(s_ring - 1.0) < 0.07, "a", "ROLAMENTO!", c)
			else:
				var reverse := not _dirkey(Ctl.dir).is_empty()
				var window := (0.10 if reverse else 0.24) * Sport.ease_k()
				h.ring(s_ring, absf(s_ring - 1.0) < window, "b", "REVERSÃO" if reverse else "FIRME A BASE!", c)
		if top == 0:
			h.hint("{a} no fechar do anel: rolamento vale 2 pontos (até dois por queda)" if not greco else "{a} no anel: rolamento (2)  ·  {up} + {a} no tempo exato: levantamento (4 ou 5)", h.H - 46, 24)
		else:
			h.hint("{b} no anel defende  ·  direção + {b} no tempo exato reverte (1 ponto)", h.H - 46, 24)


## Robô de teste: puxa, inverte e entra quando a postura abre; bloqueia quase sempre e às vezes contragolpeia.
var bot := {"ph": 0, "t": 0.0, "k": "right", "n": 0}

func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	var z := fposmod(t * 1.37 + float(bot["n"]) * 0.31, 1.0)
	if st == "chao":
		Ctl.bot_btn["a"] = st_t > 0.4 and int(t * 20.0) % 2 == 0
		return
	if st == "solo":
		if fin != "":
			if s_ring >= 0.78 + 0.44 * z:
				Ctl.bot_btn["a" if top == 0 else "b"] = true
				if top == 1 and z > 0.75:
					Ctl.bot_dir = Vector2(1, 0)
		elif judo:
			if top == 0:
				if not fin_ja and osae * 4.0 > 6.0 and int(clock) % 3 != 0:
					Ctl.bot_btn["x" if int(clock) % 3 == 1 else "y"] = true
				# às vezes demora demais
				if prm != "" and prm_t > 0.22 + 0.5 * fposmod(t * 0.77, 1.0):
					Ctl.bot_dir = DV[prm]
			else:
				Ctl.bot_dir = Vector2(1 if int(t * 9.0) % 2 == 0 else -1, 0)
		elif roll_t < 0.0 and s_ring >= 0.0:
			var aim := 0.84 + 0.36 * z
			if top == 0:
				Ctl.bot_btn["a"] = s_ring >= aim
				if greco and fposmod(t * 0.37, 1.0) > 0.7:
					Ctl.bot_dir = Vector2(0, 1)
			else:
				Ctl.bot_btn["b"] = s_ring >= aim
				if z > 0.8:
					Ctl.bot_dir = Vector2(1, 0)
		return
	if st != "pega":
		return
	if ring >= 0.0:
		# bloqueia perto do tempo certo, com erro; de vez em quando arrisca o contragolpe
		if ring > 0.77 + 0.43 * z:
			Ctl.bot_btn["b"] = true
			if fposmod(t * 0.53, 1.0) > 0.78:
				Ctl.bot_dir = DV[bot["k"]]
		return
	bot["t"] = float(bot["t"]) + dt
	var k: String = bot["k"]
	var d: Vector2 = DV[k]
	# perto da borda: empurra para o centro
	if _edge(_body(0)) < 1.6 and int(bot["ph"]) == 0:
		Ctl.bot_dir = Vector2(1, 0)
		return
	match int(bot["ph"]):
		0:
			# prepara: força para o lado contrário do golpe
			Ctl.bot_dir = -d
			if float(bot["t"]) > 0.9 + 0.5 * z:
				bot["ph"] = 1
				bot["t"] = 0.0
		1:
			# inverte e entra quando a postura abre
			Ctl.bot_dir = d
			if sta[0] > 30.0 and bal.dot(d) > 0.42 + 0.25 * z:
				Ctl.bot_btn["a"] = true
				bot["ph"] = 2
				bot["t"] = 0.0
			elif float(bot["t"]) > 0.9:
				# não abriu: entra assim mesmo algumas vezes, ou recomeça
				if sta[0] > 45.0 and z > 0.6:
					Ctl.bot_btn["a"] = true
				bot["ph"] = 2
				bot["t"] = 0.0
		_:
			if float(bot["t"]) > 0.5 + (2.0 if sta[0] < 35.0 else 0.0):
				bot["ph"] = 0
				bot["t"] = 0.0
				bot["n"] = int(bot["n"]) + 1
				var ks: Array = TH.keys()
				bot["k"] = ks[(int(bot["n"]) * 3 + int(t)) % ks.size()]
