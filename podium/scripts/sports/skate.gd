class_name SkateRun
extends FieldEvent
## Pista de manobras: skate street, skate park e BMX freestyle. A pista é um relevo de verdade: a gravidade puxa,
## a rampa lança e a aterrissagem precisa estar alinhada. Notas de 0 a 100.
## Street: 2 voltas (vale a melhor) mais 3 manobras (valem as 2 melhores). Park: 3 voltas. BMX: 2 voltas.

const Trucks := preload("res://scripts/sports/skate_physics.gd")
const Rider = preload("res://scripts/sports/rider_pose.gd")
## Botão mais direção: meias voltas do shape em pé e voltas no eixo comprido. Com {l} vêm as difíceis ("+").
const TECLAS := {
	"": [0, 1], "l": [0, -1], "r": [1, 0], "u": [-1, 1], "d": [2, 1],
	"+": [0, 2], "l+": [1, -1], "r+": [1, 1], "u+": [-2, -1], "d+": [2, 0],
}
## BMX: nome, pontos, tempo, voltas do quadro (tailwhip), voltas do guidão, cambalhotas (+ para a frente).
const B_FLIPS := {
	"": ["Tailwhip", 9.0, 0.60, 1.0, 0.0, 0.0], "l": ["Barspin", 6.0, 0.42, 0.0, 1.0, 0.0], "r": ["Decade", 9.5, 0.70, 0.0, 0.0, 0.0],
	"u": ["Frontflip", 13.0, 0.92, 0.0, 0.0, 1.0], "d": ["Backflip", 11.0, 0.88, 0.0, 0.0, -1.0],
	"+": ["Double tailwhip", 16.0, 0.92, 2.0, 0.0, 0.0], "l+": ["Double barspin", 11.0, 0.66, 0.0, 2.0, 0.0],
	"r+": ["Whip ao contrário", 11.0, 0.64, -1.0, 0.0, 0.0], "u+": ["Backflip barspin", 18.0, 0.98, 0.0, 1.0, -1.0],
	"d+": ["Flipwhip", 22.0, 1.06, 1.0, 0.0, -1.0],
}
const GRABS := {"": "Indy", "l": "Melon", "r": "Mute", "u": "Nosegrab", "d": "Stalefish"}
const EXT_GRABS := {"":"Benihana","u":"Japan","d":"Tailgrab","l":"Method","r":"Crail"}
const HANDS := {
	"Indy":["hl",Vector3(0.12,0.15,-0.02)], "Melon":["hr",Vector3(-0.12,0.15,0.02)],
	"Mute":["hr",Vector3(0.12,0.15,0.10)], "Nosegrab":["hr",Vector3(0,0.20,0.40)],
	"Stalefish":["hl",Vector3(-0.12,0.15,-0.12)], "Tailgrab":["hl",Vector3(0,0.19,-0.37)],
	"Method":["hr",Vector3(-0.11,0.15,0.10)], "Crail":["hl",Vector3(0.04,0.17,0.35)],
	"Benihana":["hl",Vector3(0.01,0.17,-0.36)], "Japan":["hr",Vector3(0.10,0.16,0.25)]
}
const B_GRABS := {"": "No-hander", "l": "Can-can", "r": "Turndown", "u": "Superman", "d": "Tuck no-hander"}
const B_GRABS2 := {"": "No-footer", "l": "Can-can no-footer", "r": "X-up", "u": "Superman seat grab", "d": "Toboggan"}

var tipo := "rua"
var bmx := false
var p := Vector3.ZERO
var v := Vector3.ZERO
var n := Vector3.UP
var mode := "chao"                 # chao, ar, trilho, caiu, fim
var fall_fast := false             # queda em velocidade: rola com o embalo antes de parar
var fall_rola := false             # sai rolando sobre o ombro em vez de desabar
var fall_len := 1.35               # do tombo até estar de novo sobre a tábua
var fall_stage := 0                # 0 caindo, 1 se recompondo
var board_p := Vector3.ZERO        # o skate (ou a bicicleta) segue sozinho depois da queda
var board_v := Vector3.ZERO
var board_roll := 0.0
var mt := 0.0
var clock := 30.0
var run_len := 30.0
var best_trick := false            # tentativa de uma manobra só
var moves: Array = []
var total := 0.0
var charge := 0.0
var spin := 0.0                    # graus girados no ar
var spin_v := 0.0
var flip := {}                     # {nome, pts, dur, t, k}
var grab := {}                     # {nome, t}
var air_top := 0.0
var air_y0 := 0.0
var air_parts: Array = []          # partes já feitas neste voo
var vert := false                  # voo de quarter: volta para a mesma rampa
var rail := {}
var rail_t := 0.0
var rails: Array = []
var yaw := 0.0                     # direção no chão
var cam_yaw := 0.0
var fakie := 0.0
var roll_distance := 0.0
var roll_speed := 0.0
var board: Node3D
var dust: GPUParticles3D
var spark: GPUParticles3D
var up := Vector3.UP
var fw := Vector3.BACK
var spawn := Vector3.ZERO
var crouch := 0.0
var push_t := 0.0
var push_weight := 0.0
var lean := 0.0
var compression := 0.0
var rebound := 0.0
var pop_buffer := 0.0
var pop_key := ""
var ride_side := 0.0
var bound := Vector2(9, 20)
var man := {}                      # manual (empinada): {t, bal, dr, dt}
var bal := 0.0                     # equilíbrio no trilho
var bal_d := 0.0
var cb_h := 0.0                    # altura somada na sequência
var cb_err := 0.0
var zonas := {}                    # BMX: setores da pista em que saiu manobra
var used := {}                     # quantas vezes cada manobra já entrou na nota
var switch := false                # andando com o pé trocado
var pes := Manobras.new()          # leitura dos pés na alavanca direita
var nollie := false                # bateu com o bico
var pe_pop := ""                   # "", Nollie, Fakie ou Switch na saída do chão
var pop_flip: Array = []           # giro pedido junto com a batida
var feitos: Array = []             # giros completos neste voo: [índice em air_parts, meias, voltas]
var rev := {}                      # derrapada ou meia volta no chão: {t, s, ang}
var desvio := Vector3.ZERO         # a tábua apoia pelo bico, pelo tail ou por um eixo só
var guidao := 0.0                  # BMX: giro do guidão e do quadro
var pousou := 9.0                  # tempo desde o último pouso
var line_size := 0
var link_time := 0.0
var last_trick := ""
var landing := 0.0
var stick_time := 0.0
var clean_catch := false
var air_read := 0.0
var _leg := 0
var _bt := 0.0
var pista: Pista
var corpo := Skatista.new()
var trucks := Trucks.new()
var _loose_spin := 0.0
var _pickup := Vector3.ZERO
var _catching := false
var _fall_board := Basis.IDENTITY
var _fall_body := Basis.IDENTITY
var _solo := Vector3.UP
var _recover := 0.0
var _stance_frame := Quaternion.IDENTITY
var fechada := {}                  # última sequência que valeu nota: {nome, pts, t}
var lidas := {}                    # segundos em que cada legenda já apareceu
var _hud_t := 0.0
var cam_gira := 2.6
var estalo := false                # saiu do chão batendo o tail (e não só porque o chão acabou)


func _casting() -> Array:
	return [[P(), str(ev["kit"])]]


func A(_i := -1) -> Athlete:
	return ath[0]


func _setup() -> void:
	tipo = str(ev["p"]["tipo"])
	bmx = tipo == "bmx"
	unit = "pontos"
	dec = 2
	foul_chance = 0.0
	wait_len = 2.6
	span = [58.0, 93.0]
	tries = {"rua": 5, "park": 3, "bmx": 2}[tipo]
	run_len = {"rua": 30.0, "park": 32.0, "bmx": 36.0}[tipo]
	Stage.sky(self, "tarde" if tipo != "park" else "dia", 40.0)
	match tipo:
		"rua": _street()
		"park": _park()
		"bmx": _bmx()
	board = Gear.bike("bmx", Person.col(P()["pais"], 0)) if bmx else _deck(Person.col(P()["pais"], 0), Person.col(P()["pais"], 1))
	add_child(board)
	Gear.helmet(A(), "skate", Person.col(P()["pais"], 0))
	dust = Fx.burst(self, "poeira", 14)
	spark = Fx.burst(self, "faisca", 24)
	_spawn()
	_place(0.0)


# ------------------------------------------------------------------ pistas

func H(x: float, z: float) -> float:
	return pista.altura(x, z)


## Arredores comuns às três pistas: calçada, arquibancadas, árvores e prédios. `half` é a pista inteira, com os decks.
func _cerca(chao: Color) -> void:
	var half := pista.lim.size * 0.5
	pista.monta(self, chao)
	var fora := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = (half + Vector2(31, 33)) * 2.0
	fora.mesh = pl
	fora.material_override = Stage.floor_mat("concreto", {"col": Color("#a8a49b"), "col2": Color("#98948c"), "rel_k": 0.25})
	fora.position.y = -0.12
	add_child(fora)
	for sg: float in [-1.0, 1.0]:
		Stage.stand(self, Vector3(sg * (half.x + 3.5), 0, sg * half.y), Vector3(sg * (half.x + 3.5), 0, -sg * half.y), 12, {})
		Stage.stand(self, Vector3(-sg * half.x, 0, sg * (half.y + 4.0)), Vector3(sg * half.x, 0, sg * (half.y + 4.0)), 8, {})
	Entorno.cidade(self, Rect2(-half - Vector2(31, 33), (half + Vector2(31, 33)) * 2.0), {"sd": {"rua": 4, "park": 8, "bmx": 15}[tipo], "especie": "palmeira" if tipo == "park" else "arvore"})
	var pal: Array = []
	for i in 22:
		var a := TAU * i / 22.0
		pal.append(Vector3(cos(a) * (half.x + 26.0), 0, sin(a) * (half.y + 26.0)))
	Stage.trees(self, pal, "palmeira", 5)
	preload("res://scripts/venue/perimeter.gd").park(self, half, tipo)


## Cano de aço na borda da rampa.
func _coping(b: Build, pts: Array, closed := false) -> void:
	b.color(Color("#b3b8bd"), 0.38).mat("metal_pintado")
	b.tube(pts, 0.031, 14, closed)


## Cantoneira de aço nas duas quinas de uma borda reta (de `a` a `c`, largura `w`).
func _cantoneira(b: Build, a: Vector3, c: Vector3, w: float) -> void:
	var d := (c - a).normalized()
	var x := Vector3.UP.cross(d).normalized()
	var up_n := d.cross(x)
	b.color(Color("#9aa0a6"), 0.38).mat("metal_pintado")
	for sg: float in [-1.0, 1.0]:
		var q := (a + c) * 0.5 + x * sg * (w * 0.5 - 0.022)
		b.box(q + up_n * 0.001, Vector3(0.050, 0.008, a.distance_to(c)), Basis(x, up_n, d), 0.002)
		b.box((a + c) * 0.5 + x * sg * (w * 0.5 + 0.001) - up_n * 0.022, Vector3(0.008, 0.050, a.distance_to(c)), Basis(x, up_n, d), 0.002)


## Corrimão ou barra de aço com pés chumbados. `pe` curva a ponta para baixo.
func _rail(b: Build, a: Vector3, c: Vector3, nome: String, cor := Color("#d2a02c"), quadrado := false) -> void:
	rails.append({"a": a, "b": c, "nome": nome})
	var d := (c - a).normalized()
	var L := a.distance_to(c)
	var gasto := Color("#a7a9a8")
	if quadrado:
		var x := Vector3.UP.cross(d).normalized()
		b.color(cor, 0.42).mat("metal_pintado").box((a + c) * 0.5 - Vector3.UP * 0.026, Vector3(0.058, 0.052, L), Basis(x, d.cross(x), d), 0.006)
		b.color(gasto, 0.34).mat("metal_pintado").box((a + c) * 0.5 + d.cross(x) * 0.0005, Vector3(0.046, 0.004, L - 0.02), Basis(x, d.cross(x), d), 0.001)
	else:
		b.color(cor, 0.36).mat("metal_pintado").cyl(a - Vector3.UP * 0.027, c - Vector3.UP * 0.027, 0.028, 18)
		b.color(gasto, 0.34).mat("metal_pintado").cyl(a - Vector3.UP * 0.0215, c - Vector3.UP * 0.0215, 0.0235, 14)
	var np := maxi(1, int(roundf(L / 1.9)))
	for i in np + 1:
		var q := a.lerp(c, clampf((i * (L - 0.5) / np + 0.25) / L, 0, 1)) - Vector3.UP * 0.05
		var base := Vector3(q.x, H(q.x, q.z), q.z)
		b.color(cor, 0.40).mat("metal_pintado").cyl(base, q, 0.022, 14)
		b.color("#6d7277", 0.42).mat("galvanizado").box(base + Vector3.UP * 0.006, Vector3(0.15, 0.012, 0.15))
		for s: Vector3 in [Vector3(0.055, 0, 0.055), Vector3(-0.055, 0, 0.055), Vector3(0.055, 0, -0.055), Vector3(-0.055, 0, -0.055)]:
			b.cyl(base + s + Vector3.UP * 0.012, base + s + Vector3.UP * 0.024, 0.010, 6)


## Praça de street: patamar alto com quarter no fundo, escada de sete degraus entre duas muretas de granito, rampas de um
## lado e de outro, caixa central com trilho, borda de granito, barra redonda e quarter na outra ponta.
func _street() -> void:
	bound = Vector2(9.4, 18.6)
	pista = Pista.new(Rect2(-13, -22, 26, 44))
	var cinza := Color("#b4b1a9")
	var claro := Color("#c4c1b9")
	var azul := Color("#25425f")
	var barro := Color("#b0583c")
	var granito := Color("#8d8f93")
	var q := pista
	q.caixa(-13, 13, -22, -4, 1.2, {"cor": cinza})
	q.quarter(1, -13, 13, -18.6, -1.0, 2.1, 1.6, {"base": 1.2, "cor": claro})
	q.caixa(-13, 13, -22, -18.6, 2.8, {"mat": 1, "cor": azul})
	q.quarter(1, -13, 13, 18.6, 1.0, 2.3, 1.9, {"cor": claro})
	q.caixa(-13, 13, 18.6, 22, 1.9, {"mat": 1, "cor": azul})
	for sg: float in [-1.0, 1.0]:
		var pr := [Vector2(8.6, 0), Vector2(10.4, 1.5), Vector2(13, 1.5)] if sg > 0.0 else [Vector2(-13, 1.5), Vector2(-10.4, 1.5), Vector2(-8.6, 0)]
		q.perfil(0, -4, 22, pr, {"cor": claro})
		q.perfil(0, -22, -4, pr.map(func(e: Vector2) -> Vector2: return e + Vector2(0, 1.2)), {"cor": claro, "base": 1.2})
		# rampa ao lado da escada
		q.perfil(1, 3.1 if sg > 0.0 else -13.0, 13.0 if sg > 0.0 else -3.1, [Vector2(-4, 1.2), Vector2(-0.4, 0)], {"mat": 1 if sg > 0.0 else 0, "cor": barro if sg > 0.0 else claro})
		# mureta de granito que desce com a escada
		var mx := 2.8 * sg
		q.perfil(1, mx - 0.3, mx + 0.3, [Vector2(-4.7, 1.62), Vector2(-4.0, 1.62), Vector2(-1.55, 0.42), Vector2(-0.9, 0.42)], {"mat": 2, "cor": granito, "chanfro": 0.012})
	q.escada(-2.5, 2.5, -4, -1.55, 1.2, 0, 7, {"cor": claro, "faixa": Color("#c98a2e")})
	q.piramide(Rect2(-3.6, 2.8, 7.2, 8.4), Rect2(-2.2, 5.4, 4.4, 3.2), 0.85, {"mat": 1, "cor": azul, "fcor": claro})
	q.caixa(5.6, 6.4, 3.0, 9.5, 0.38, {"mat": 2, "cor": granito, "chanfro": 0.012})
	# no patamar: banco comprido de granito e plataforma baixa para empinar
	q.caixa(-6.35, -5.65, -13.0, -8.4, 1.62, {"mat": 2, "cor": granito, "chanfro": 0.012, "base": 1.2})
	q.caixa(4.4, 6.8, -13.2, -8.4, 1.38, {"mat": 1, "cor": barro, "base": 1.2})
	q.fecha()
	_cerca(cinza)
	var b := Build.new()
	_rail(b, Vector3(0, 1.94, -4.55), Vector3(0, 0.62, -1.0), "corrimão")
	_rail(b, Vector3(-6.0, 0.42, 3.0), Vector3(-6.0, 0.42, 9.5), "barra")
	_rail(b, Vector3(0, 1.22, 5.2), Vector3(0, 1.22, 8.8), "trilho da caixa", Color("#cfd2d2"), true)
	_rail(b, Vector3(6.0, 1.62, -4.4), Vector3(6.0, 0.42, -0.6), "corrimão da rampa", Color("#cfd2d2"), true)
	rails.append({"a": Vector3(6.0, 0.41, 3.0), "b": Vector3(6.0, 0.41, 9.5), "nome": "borda"})
	rails.append({"a": Vector3(-6.0, 1.65, -13.0), "b": Vector3(-6.0, 1.65, -8.4), "nome": "borda"})
	_cantoneira(b, Vector3(6.0, 0.38, 3.0), Vector3(6.0, 0.38, 9.5), 0.8)
	_cantoneira(b, Vector3(-6.0, 1.62, -13.0), Vector3(-6.0, 1.62, -8.4), 0.7)
	for sg: float in [-1.0, 1.0]:
		rails.append({"a": Vector3(2.8 * sg, 1.65, -4.3), "b": Vector3(2.8 * sg, 0.45, -1.4), "nome": "mureta"})
		_cantoneira(b, Vector3(2.8 * sg, 1.62, -4.0), Vector3(2.8 * sg, 0.42, -1.55), 0.6)
	_coping(b, [Vector3(-12.9, 1.9, 18.6), Vector3(12.9, 1.9, 18.6)])
	_coping(b, [Vector3(-12.9, 2.8, -18.6), Vector3(12.9, 2.8, -18.6)])
	add_child(b.node())
	var deita := Basis(Vector3.RIGHT, -PI * 0.5)
	Pista.letra(self, "PODIUM", Transform3D(deita, Vector3(0, 0.853, 7.0)), 0.9, Color(1, 1, 1, 0.70))
	Pista.letra(self, "JOGOS MUNDIAIS 2028", Transform3D(Basis(Vector3.UP, PI) * deita, Vector3(0, 0.003, 13.6)), 0.95, Color(0.10, 0.18, 0.28, 0.62))
	Pista.letra(self, "2028", Transform3D(deita, Vector3(0, 1.203, -8.6)), 1.5, Color(0.10, 0.18, 0.28, 0.55))
	spawn = Vector3(0, 0, -12)


## Bowl de park: piscina de cantos redondos com azulejo na borda, espinha no meio e vulcão.
func _park() -> void:
	bound = Vector2(9.0, 15.0)
	pista = Pista.new(Rect2(-11.5, -17.5, 23, 35))
	var claro := Color("#c3c5c2")
	var azul := Color("#2f5d78")
	pista.contorno(Vector2.ZERO, Vector2(9.0, 15.0), 5.0, 2.6, 2.1, true, {"cor": claro, "azulejo": Color("#2d7f9a"), "tmat": 1, "tcor": azul})
	pista.contorno(Vector2(0, -1.0), Vector2(3.4, 0.35), 0.3, 1.8, 1.45, false, {"cor": Color("#c2b7a4"), "tmat": 1, "tcor": azul})
	pista.contorno(Vector2(-4.6, 7.0), Vector2(0.7, 0.7), 0.7, 1.5, 1.0, false, {"cor": Color("#c2b7a4"), "tmat": 1, "tcor": Color("#b0583c")})
	pista.fecha()
	_cerca(claro)
	var b := Build.new()
	var o: Array = []
	for i in 72:
		var a := TAU * i / 72.0
		var dir := Vector2(cos(a), sin(a))
		var lo := 0.0
		var hi := 24.0
		for k in 22:
			var mid := (lo + hi) * 0.5
			if Terrain.rbox(dir * mid, Vector2(9, 15), 5.0) < 0.0:
				lo = mid
			else:
				hi = mid
		o.append(Vector3(dir.x * lo, 2.12, dir.y * lo))
	_coping(b, Pista.volta(Vector2.ZERO, Vector2(9, 15), 5.0, 20).slice(0, -1).map(func(e: Array) -> Vector3: return Vector3(e[0].x, 2.1, e[0].y)), true)
	_coping(b, Pista.volta(Vector2(0, -1.0), Vector2(3.4, 0.35), 0.3, 8).slice(0, -1).map(func(e: Array) -> Vector3: return Vector3(e[0].x, 1.45, e[0].y)), true)
	_coping(b, Pista.volta(Vector2(-4.6, 7.0), Vector2(0.7, 0.7), 0.7, 8).slice(0, -1).map(func(e: Array) -> Vector3: return Vector3(e[0].x, 1.0, e[0].y)), true)
	add_child(b.node())
	Pista.letra(self, "PODIUM", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.003, 7.4)), 1.7, Color(0.13, 0.32, 0.44, 0.75))
	Pista.letra(self, "JOGOS MUNDIAIS 2028", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.003, 9.1)), 0.62, Color(0.13, 0.32, 0.44, 0.70))
	for i in o.size():
		rails.append({"a": o[i], "b": o[(i + 1) % o.size()], "nome": "borda", "liga": true})
	rails.append({"a": Vector3(-3.4, 1.5, -1.0), "b": Vector3(3.4, 1.5, -1.0), "nome": "crista"})
	spawn = Vector3(0, 0, -11)


## Pista de BMX em chapa de madeira pintada: quarters nas pontas, caixa curva no meio, espinha à direita e parede à esquerda.
func _bmx() -> void:
	bound = Vector2(12.0, 21.0)
	pista = Pista.new(Rect2(-14, -23.6, 28, 47.2))
	var claro := Color("#c9b79a")
	var azul := Color("#25425f")
	var barro := Color("#b0583c")
	for sg: float in [-1.0, 1.0]:
		pista.quarter(1, -14, 14, 21.0 * sg, sg, 3.0, 2.5, {"cor": claro})
		pista.caixa(-14, 14, 21.0 if sg > 0.0 else -23.6, 23.6 if sg > 0.0 else -21.0, 2.5, {"mat": 1, "cor": azul})
	pista.quarter(0, -23.6, 23.6, -12.0, -1.0, 2.6, 2.0, {"cor": claro})
	pista.caixa(-14, -12, -23.6, 23.6, 2.0, {"mat": 1, "cor": azul})
	# caixa central: subida curva, vão plano e recepção
	var pts: Array = []
	for i in 33:
		var z := lerpf(-6.4, 6.4, i / 32.0)
		var k := Terrain.ramp(6.4 - absf(z), 0.0, 4.4)
		pts.append(Vector2(z, 1.75 * k * k * (1.6 - 0.6 * k)))
	pista.perfil(1, -3.2, 3.2, pts, {"cor": claro, "lcor": azul, "lmat": 1})
	pista.contorno(Vector2(8.5, 0), Vector2(3.2, 0.3), 0.3, 2.3, 1.8, false, {"cor": claro, "tmat": 1, "tcor": azul})
	# mureta de borda metálica e barra baixa para as pedaleiras
	pista.caixa(-7.9, -6.9, -11.5, -5.5, 0.44, {"mat": 1, "cor": barro})
	pista.fecha()
	_cerca(Color("#b8b3a8"))
	var b := Build.new()
	_rail(b, Vector3(-7.4, 0.52, 4.5), Vector3(-7.4, 0.52, 11.0), "barra", Color("#cfd2d2"), true)
	_rail(b, Vector3(7.6, 0.50, 7.0), Vector3(7.6, 0.50, 13.0), "barra", Color("#d2a02c"))
	for x: float in [-7.9, -6.9]:
		_cantoneira(b, Vector3(x, 0.44, -11.5), Vector3(x, 0.44, -5.5), 0.02)
		rails.append({"a": Vector3(x, 0.46, -11.5), "b": Vector3(x, 0.46, -5.5), "nome": "borda"})
	rails.append({"a": Vector3(5.6, 1.83, 0), "b": Vector3(11.4, 1.83, 0), "nome": "crista"})
	for sg: float in [-1.0, 1.0]:
		_coping(b, [Vector3(-12, 2.5, 21.0 * sg), Vector3(14, 2.5, 21.0 * sg)])
		b.color(barro, 0.6).mat("metal_pintado")
		b.box(Vector3(0, 1.752, 2.0 * sg), Vector3(6.4, 0.012, 0.10))
	_coping(b, Pista.volta(Vector2(8.5, 0), Vector2(3.2, 0.3), 0.3, 8).slice(0, -1).map(func(e: Array) -> Vector3: return Vector3(e[0].x, 1.8, e[0].y)), true)
	_coping(b, [Vector3(-12, 2.0, -21), Vector3(-12, 2.0, 21)])
	add_child(b.node())
	Pista.letra(self, "PODIUM", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 1.753, 0)), 1.5, Color(0.12, 0.20, 0.30, 0.75))
	spawn = Vector3(0, 0, -15)


## Shape de 8,1 polegadas. Uma seção côncava dá apoio às bordas dos
## tênis. As pontas sobem antes de fechar, com o nose um pouco mais longo.
func _deck(c: Color, c2: Color) -> Node3D:
	var b := Build.new()
	var prev: Array = []
	var rows := 48 if Stage.quality > 0 else 26
	for i in rows+1:
		var z := lerpf(-0.406,0.419,float(i)/rows)
		var edge := absf(z) - (0.013 if z>0 else 0.0)
		var bend := clampf((edge-0.239)/0.167,0.0,1.0)
		var tip := clampf((edge-0.306)/0.100,0.0,1.0)
		var half := 0.103 * sqrt(maxf(0.001,1.0-tip*tip))
		var lift := bend*bend*(0.064 if z>0 else 0.055)
		var verts := []
		for j in 9:
			var u := float(j-4)/4.0
			verts.append(Vector3(half*u,0.103+lift+0.009*u*u*(1.0-tip),z))
		var drop := Vector3.DOWN * 0.011
		if i > 0:
			for j in 8:
				b.color("#23252a",0.90).mat("borracha")
				b.quad(prev[j],prev[j+1],verts[j+1],verts[j])
				b.color(c2 if j in [0,7] or absf(z+0.12)<0.026 else c,0.43).mat("vinil")
				b.quad(prev[j]+drop,verts[j]+drop,verts[j+1]+drop,prev[j+1]+drop)
			for j in [0,8]:
				var l: Vector3 = prev[j] if j==0 else verts[j]
				var r: Vector3 = verts[j] if j==0 else prev[j]
				for ply in 3:
					var h := drop*float(ply)/3.0
					b.color("#ad6938" if ply==1 else "#e3b778",0.58).mat("madeira")
					b.quad(l+h,r+h,r+h+drop/3.0,l+h+drop/3.0)
		if i==0 or i==rows:
			b.color("#bf8854")
			for j in 8:
				var q := j if i==0 else 7-j
				var l: Vector3 = verts[q if i==0 else q+1]
				var r: Vector3 = verts[q+1 if i==0 else q]
				b.quad(l,l+drop,r+drop,r)
		prev = verts
	var raiz := Node3D.new()
	var shape := b.node()
	shape.name = "Shape"
	raiz.add_child(shape)
	for i in 2:
		var z := 0.0
		var fora := -1.0 if i == 0 else 1.0
		b = Build.new()
		b.color("#9ba1a7",0.39).mat("metal_escovado")
		b.box(Vector3(0,0.087,z),Vector3(0.056,0.012,0.069))
		b.cyl(Vector3(0,0.085,z+0.023*fora),Vector3(0,0.030,z),0.011,12)
		b.tube([Vector3(-0.077,0.029,z),Vector3(0,0.034,z),Vector3(0.077,0.029,z)],[0.010,0.017,0.010],12)
		b.color(c2,0.57).mat("vinil")
		b.cyl(Vector3(0,0.046,z),Vector3(0,0.066,z),0.014,16)
		for x: float in [-1.0,1.0]:
			b.color("#5e646b",0.38).mat("metal_escovado")
			for d: float in [-0.024,0.024]:
				b.cyl(Vector3(x*0.021,0.09,z+d),Vector3(x*0.021,0.1045,z+d),0.0039,8)
			var hub := Vector3(x * Trucks.TRACK, Trucks.RADIUS, 0)
			var axle := Vector3(x,0,0)
			b.cyl(hub-axle*0.029,hub+axle*0.019,0.004,10)
			b.color("#b3b9ba",0.24).mat("metal_escovado")
			b.cyl(hub+axle*0.015,hub+axle*0.021,0.0065,6)
		var eixo := b.node()
		eixo.name = "Eixo%d" % i
		eixo.position.z = Trucks.AXLE * fora
		raiz.add_child(eixo)
		for j in 2:
			var x := 1.0 if j == 1 else -1.0
			var axle := Vector3(x,0,0)
			b = Build.new()
			b.color("#e3dbbf",0.61).mat("vinil")
			b.cyl(-axle*0.014,axle*0.014,Trucks.RADIUS,26)
			b.ring(axle*0.013,0.025,0.0035,axle,26,7)
			b.color(c,0.51)
			b.ring(axle*0.014,0.0185,0.0025,axle,26,6)
			b.color("#33373b",0.35).mat("metal_escovado")
			b.cyl(axle*0.014,axle*0.016,0.011,18)
			# Grafismo assimétrico revela o giro independente dos rolamentos.
			b.color(c2, 0.52).mat("vinil")
			b.box(axle * 0.016 + Vector3.UP * 0.021, Vector3(0.001, 0.008, 0.009))
			var wheel := b.node()
			wheel.name = "Roda%d" % j
			wheel.position = Vector3(x * Trucks.TRACK, Trucks.RADIUS, 0)
			eixo.add_child(wheel)
	return raiz


func _spawn() -> void:
	trucks = Trucks.new()
	p = Vector3(spawn.x, H(spawn.x, spawn.z), spawn.z)
	v = Vector3(0, 0, 3.4)
	yaw = 0.0
	cam_yaw = 0.0
	n = Vector3.UP
	up = Vector3.UP
	fw = Vector3.BACK
	_leg = 0


func _begin(i: int) -> void:
	mode = "chao"
	mt = 0.0
	moves = []
	total = 0.0
	line_size = 0
	link_time = 0.0
	last_trick = ""
	flip = {}
	grab = {}
	air_parts = []
	rail = {}
	man = {}
	used = {}
	zonas = {}
	cb_h = 0.0
	cb_err = 0.0
	switch = false
	push_t = 0.0
	push_weight = 0.0
	compression = 0.0
	rebound = 0.0
	pop_buffer = 0.0
	ride_side = 0.0
	crouch = 0.0
	charge = 0.0
	best_trick = tipo == "rua" and i >= 2
	clock = run_len if not best_trick else 13.0
	_spawn()
	_recover = 0.0
	spin = 0.0
	spin_v = 0.0
	pes.limpa()
	nollie = false
	pe_pop = ""
	pop_flip = []
	feitos = []
	rev = {}
	desvio = Vector3.ZERO
	pousou = 9.0
	if i > 0:
		# Nova volta, após a nota. A lente já abre sobre a largada e o
		# shape não herda a inclinação nem o impulso do último obstáculo.
		corpo = Skatista.new()
		lean = 0.0
		cam_gira = 0.0
		_place(0.0)
		cam.cut(p + Vector3(2.4, 2.0, -3.5), p + Vector3(0, 0.8, 0.8), 56.0)
	if best_trick:
		hud.say("MELHOR MANOBRA %d/3" % (i - 1), "Uma manobra só. Valem as duas melhores.", Hud.GOLD, 1.4)
	else:
		hud.say("VOLTA %d" % (i + 1), "%d segundos" % int(run_len), Hud.GOLD, 1.2)


func _tick(dt: float) -> void:
	mt += dt
	if mode == "chao" and man.is_empty():
		link_time = maxf(0.0, link_time - dt)
		if link_time <= 0.0:
			line_size = 0
	if acting:
		clock -= dt
		if clock <= 0.0 and mode in ["chao", "caiu"]:
			_close()
	match mode:
		"chao": _ground(dt)
		"ar": _air(dt)
		"trilho": _grind(dt)
		"caiu":
			# quem cai em velocidade não para na hora: rola ou escorrega com o embalo, desce a rampa e só depois se levanta
			var chao := H(p.x, p.z)
			var solto := p.y > chao + 0.03
			if solto:
				v.y -= 9.8 * dt
			else:
				var inclina := pista.normal(p.x, p.z)
				v += (Vector3.DOWN * 9.8).slide(inclina) * 0.75 * dt
				v = v.move_toward(Vector3.ZERO, dt * (3.4 if fall_rola and mt < 0.85 else (4.6 if mt < 0.7 else 8.0)))
			var next := p + v * dt
			if not bmx and H(next.x, next.z) - p.y > 0.20 and pista.normal(next.x, next.z).y > 0.92:
				# A quina que parou as rodas também detém o corpo.
				v = Vector3(0, minf(v.y, 0.0), 0)
			else:
				p.x = next.x
				p.z = next.z
			p.y = next.y if solto else H(p.x, p.z)
			if p.y <= H(p.x, p.z):
				if v.y < -2.2 and solto:
					Sfx.play("queda", clampf(-v.y * 0.12, 0.2, 0.8), 0.9)
					cam.shake = maxf(cam.shake, 0.2)
				p.y = H(p.x, p.z)
				v.y = maxf(v.y, 0.0) if solto else v.y
			if not bmx:
				_loose_board(dt)
			else:
				board_v = board_v.move_toward(Vector3.ZERO, dt * 2.6)
				board_p += board_v * dt
				board_p.y = move_toward(board_p.y, H(board_p.x, board_p.z) + 0.05, 7.0 * dt)
				board_roll += board_v.length() * dt * 3.4
			if fall_stage == 0 and mt > (0.90 if fall_rola else fall_len - 0.72):
				fall_stage = 1
				if draw_anim:
					if A().fallen():
						A().rise(0.58)
					else:
						A().play("agachado", {"blend": 0.35})
			if bmx and mt > fall_len - 0.45:
				board_v = Vector3.ZERO
				board_p = board_p.lerp(p, 1.0 - exp(-dt * 9.0))
			if mt > fall_len and acting and (bmx or board_p.distance_to(p) < 0.065):
				_levanta()
		"fim":
			_ground(dt)
	_bounds()
	_place(dt)
	var sp := v.length()
	Sfx.loop("rola_skate" if not bmx else "roda", (0.12 + 0.07 * sp) if mode in ["chao", "fim"] and sp > 0.6 else 0.0, 0.7 + sp * 0.05)
	Sfx.loop("corrimao", 0.8 if mode == "trilho" else 0.0, 1.0)


## A tábua solta conserva o impulso, rebate na rampa e raspa o chão
## com a borda ou com a lixa. O recolhimento não muda a posição do corpo.
func _loose_board(dt: float) -> void:
	var end := fall_len
	if mt >= end - 0.50:
		if not _catching:
			_catching = true
			_pickup = board_p
		var u := smoothstep(end - 0.50, end, mt)
		var target := _pickup.lerp(p, u) + Vector3.UP * (0.12 * sin(u * PI))
		var previous := board_p
		board_p = board_p.move_toward(target, 5.6 * dt)
		board_v = (board_p - previous) / maxf(0.001, dt)
		return
	var q := board_p + board_v * dt + Vector3.DOWN * (4.9 * dt * dt)
	board_v.y -= 9.8 * dt
	var ground := H(q.x, q.z)
	if ground - board_p.y > 0.21 or absf(q.x) > bound.x + 1.2 or absf(q.z) > bound.y + 1.2:
		q.x = board_p.x
		q.z = board_p.z
		ground = H(q.x, q.z)
		board_v.x *= -0.32
		board_v.z *= -0.32
	var plane := pista.normal(q.x, q.z)
	var axis := board.basis.transposed() * plane
	var underside := axis.y * Trucks.RADIUS - Trucks.RADIUS - absf(axis.x) * Trucks.TRACK - absf(axis.z) * Trucks.AXLE
	var edge := minf(axis.y * 0.092, axis.y * 0.16) - absf(axis.x) * 0.103 - absf(axis.z) * 0.39
	var floor_y := ground - minf(underside, edge) / maxf(plane.y, 0.55)
	if q.y <= floor_y:
		q.y = minf(floor_y, board_p.y + 6.0 * dt)
		var hit := maxf(0.0, -board_v.dot(plane))
		if hit > 0.0:
			var bounce := hit * 0.32 if hit > 0.80 else 0.0
			board_v = board_v.slide(plane).move_toward(Vector3.ZERO, dt * (2.9 if axis.y > 0.82 else 7.1)) + plane * bounce
			_loose_spin *= exp(-dt * 4.4)
			if hit > 1.25:
				Sfx.play("skate_bate", minf(0.48, hit * 0.1), 1.18)
	board_p = q
	board_roll += _loose_spin * dt


## De pé onde caiu, embalando no rumo em que vinha; perto do fim da pista, de volta para o meio.
func _levanta() -> void:
	_recover = 0.30
	_fall_body = A().basis
	var rumo := Vector3(sin(yaw), 0, cos(yaw))
	if absf(p.z) > bound.y - 5.5 or absf(p.x) > bound.x - 1.0:
		rumo = Vector3(-p.x * 0.5, 0, -signf(p.z) * 6.0).normalized()
	v = rumo * (2.8 if bmx else clampf(v.length(), 0.8, 1.7))
	yaw = atan2(v.x, v.z)
	fw = rumo
	up = pista.normal(p.x, p.z)
	n = up
	if not bmx:
		trucks = Trucks.new()
		corpo = Skatista.new()
	p.y = H(p.x, p.z)
	crouch = 0.75
	switch = false
	mode = "chao"
	mt = 0.0


func _bounds() -> void:
	var lx := bound.x + 1.0
	var lz := bound.y + 1.0
	if absf(p.x) > lx:
		p.x = signf(p.x) * lx
		v.x = -v.x * 0.4
	if absf(p.z) > lz:
		p.z = signf(p.z) * lz
		v.z = -v.z * 0.4


var _dbg_fall := float(OS.get_environment("QUEDA")) if OS.has_environment("QUEDA") else -1.0   # teste: cai aos N segundos de chão

func _ground(dt: float) -> void:
	var stop := mode == "fim"
	if _dbg_fall >= 0.0 and acting:
		_dbg_fall -= dt
		if _dbg_fall < 0.0 and v.length() > 3.4:
			_wipe("TESTE")
			return
		_dbg_fall = maxf(_dbg_fall, 0.0)
	if bmx:
		n = pista.normal(p.x, p.z)
	else:
		trucks.sample(pista, p, yaw)
		n = trucks.normal
	var sp := v.length()
	pousou += dt
	var gesto := {} if stop else pes.ler(Ctl.pes, dt)
	var carrega := not stop and (Ctl.held("a") or not pes.carga.is_empty())
	var steer := 0.0 if stop else -Ctl.dir.x
	# Curva pelo peso nos eixos. A velocidade limita o quanto dá para
	# fechar sem escorregar. A transferência de lado leva alguns quadros.
	var grip := 1.0 - 0.23*smoothstep(6.0,11.5,sp)
	ride_side = move_toward(ride_side,steer,dt*(10.8 if bmx else 14.0)*grip)
	steer = ride_side
	if not bmx and Ctl.hit("x") and (charge>0.04 or Ctl.up("a")):
		pop_buffer = 0.16
		pop_key = _key()+("+" if Ctl.held("l") else "")
	else:
		pop_buffer = maxf(0.0,pop_buffer-dt)
	var flat := n.y > 0.94
	if not man.is_empty():
		_manual(dt, sp, flat)
		if mode != "chao":
			return
	if bmx:
		if sp > 0.3:
			v = v.rotated(n, steer * dt * (1.0 - 0.17 * game_plan) * 2.6 * lerpf(1.12, 0.80, clampf((sp - 3.0) / 7.0, 0.0, 1.0)))
			v *= 1.0 - absf(steer) * (0.07 - 0.029 * game_plan) * dt
	else:
		var retained := trucks.carve(sp, steer, game_plan, dt)
		v = v.rotated(n, trucks.turn_rate * dt) * retained
	if not bmx and not stop:
		_derrapa(dt, sp, steer)
	if man.is_empty() and rev.is_empty() and not stop and flat and sp > 2.0 and mt > 0.05 and Ctl.hit("b"):
		_man_start()
	if bmx:
		lean = lerpf(lean, -steer, 1.0 - exp(-dt * 8.0))
	else:
		lean = -trucks.side_load * (-1.0 if switch else 1.0)
	# remada ou pedalada: sozinho até a velocidade de cruzeiro; para cima força mais
	var top := (6.4 if not bmx else 7.8) + (1.5 if Ctl.dir.y > 0.3 else 0.0) - (4.0 if Ctl.dir.y < -0.4 else 0.0)
	if stop:
		top = 0.0
	var drive := 0.0
	if not bmx:
		var can_push := not stop and flat and man.is_empty() and rev.is_empty() and not carrega and crouch < 0.29 and _recover <= 0.0
		drive = trucks.push(sp, top, can_push, dt)
	if not man.is_empty():
		push_t = 0.0
		v *= 1.0 - 0.10 * dt
	elif flat:
		var d := v.normalized() if sp > 0.2 else Vector3(sin(yaw), 0, cos(yaw))
		if not bmx:
			v += d * drive
			push_t = trucks.stroke if trucks.stroke > 0.0 else 0.0
			if sp > top and (stop or Ctl.dir.y < -0.4):
				v = v.move_toward(Vector3.ZERO, dt * (4.0 if stop else 3.15))
		elif sp < top:
			v += d * dt * (3.6 if not carrega else 1.2)
			push_t += dt
		else:
			v -= d * dt * (0.9 if not stop else 4.0) * minf(1.0, sp)
			push_t = 0.0
	else:
		push_t = 0.0
		# Flexão na descida e extensão na subida, sem ganhar velocidade
		# mantendo uma tecla presa durante a volta inteira.
		var grade := clampf(v.y / maxf(1.0, sp), -1.0, 1.0)
		var loaded := maxf(0.0,-grade) * crouch
		var release := maxf(0.0,grade) * (1.0-crouch)
		v *= 1.0 + dt * (0.04 + 0.23 * (loaded + release) - 0.045*crouch*maxf(grade,0.0))
	v += (Vector3.DOWN * 9.8 - n * (Vector3.DOWN * 9.8).dot(n)) * dt
	v *= 1.0 - 0.035 * dt
	v = v.limit_length(11.5)
	crouch = lerpf(crouch, 1.0 if carrega else 0.0, 1.0 - exp(-dt * 11.0))
	if carrega:
		charge = minf(charge + dt * 2.2, 1.0)
	var q := p + v * dt
	var h := H(q.x, q.z)
	var obstacle := false
	if not bmx:
		var angle := atan2(v.x, v.z) if Vector2(v.x, v.z).length() > 0.25 else yaw
		trucks.sample(pista, q, angle)
		h = trucks.height
		obstacle = trucks.blocked or (h - q.y > 0.095 and n.y > 0.96 and trucks.normal.y > 0.96)
	if obstacle or (h - q.y > 0.30 and h - p.y > 0.24):
		# bateu num degrau
		if sp > 5.0 and not stop:
			_wipe("BATEU NO OBSTÁCULO")
			return
		v = Vector3(-v.x, 0, -v.z) * 0.35
		if not bmx:
			trucks.stroke = -1.0
			if v.length() < 0.4:
				v = -Vector3(sin(yaw), 0, cos(yaw)) * 0.42
			yaw = atan2(v.x, v.z)
			switch = not switch
		return
	if not gesto.is_empty():
		# o chute na alavanca bate e já diz a manobra; chutar mais depressa gira o shape mais depressa
		nollie = bool(gesto["nollie"])
		pop_flip = gesto["flip"]
		charge = maxf(charge, 0.35)
		_launch(true, float(gesto["forca"]))
		return
	if Ctl.up("a") and not stop:
		nollie = not bmx and Ctl.held("l") and pop_buffer <= 0.0
		_launch(true)
		return
	charge = charge if carrega else 0.0
	# Se o piso se afasta mais rápido do que a gravidade traz as
	# rodas de volta, conserva a tangente de saída em voo livre.
	var crest := not bmx and not stop and v.dot(trucks.normal) > 1.15 and v.y > -0.25
	if crest or h < q.y - 0.05 - 0.02 * sp:
		p = q
		_launch(false)
		return
	p = Vector3(q.x, h, q.z)
	var n2 := pista.normal(p.x, p.z) if bmx else trucks.normal
	if not bmx:
		var load := n2.y - v.dot(n2) / (9.8 * maxf(dt, 0.001))
		trucks.normal_load = lerpf(trucks.normal_load, clampf(load, 0.0, 3.2), 1.0 - exp(-dt * 13.0))
		n = n2
	var s2 := v.length()
	v = v - n2 * v.dot(n2)
	if v.length() > 0.05:
		v = v.normalized() * lerpf(v.length(), s2, 0.985)
	if Vector2(v.x, v.z).length() > 0.25:
		yaw = atan2(v.x, v.z)


## Meia volta escorregando as rodas ({y} num toque) ou derrapada para frear (segurar {y}). Logo depois do pouso a meia
## volta vira "revert" e emenda a linha.
func _derrapa(dt: float, sp: float, steer: float) -> void:
	if rev.is_empty():
		if not Ctl.hit("y") or sp < 1.4 or not man.is_empty() or n.y < 0.80:
			return
		rev = {"t": 0.0, "s": -1.0 if steer < 0.0 else 1.0, "ang": 0.0, "volta": false}
		trucks.stroke = -1.0
		Sfx.play("guincho", clampf(sp * 0.05, 0.1, 0.4), 1.5)
		if pousou < 0.45 and link_time > 0.0:
			air_parts.append(["Revert", 3.0])
			_bank()
		return
	rev["t"] = float(rev["t"]) + dt
	var ang := float(rev["ang"])
	var segura := Ctl.held("y") and float(rev["t"]) > 0.16
	if segura or bool(rev["volta"]):
		rev["volta"] = true
		ang = move_toward(ang, 84.0 if segura else 0.0, dt * 420.0)
		v = v.move_toward(Vector3.ZERO, dt * 7.4 * sin(deg_to_rad(ang)))
		if not segura and ang < 2.0 or v.length() < 0.8:
			rev = {}
			return
	else:
		ang = move_toward(ang, 180.0, dt * 560.0)
		v *= exp(-0.55 * dt)
		if ang >= 180.0:
			switch = not switch
			rev = {}
			return
	rev["ang"] = ang
	if fmod(float(rev["t"]), 0.10) < dt and ang > 25.0:
		Fx.at(dust, p)


func _man_start() -> void:
	trucks.stroke = -1.0
	man = {"nose": Ctl.held("l"), "t": 0.0, "bal": rng.randf_range(-0.25, 0.25), "dr": 0.0, "dt": 0.0}
	Sfx.play("skate_bate", 0.3, 1.3)


## Empinada: o corpo se equilibra nas rodas de trás e a sequência continua valendo.
func _manual(dt: float, sp: float, flat: bool) -> void:
	man["t"] = float(man["t"]) + dt
	man["dt"] = float(man["dt"]) - dt
	if float(man["dt"]) <= 0.0:
		man["dt"] = rng.randf_range(0.3, 0.6)
		man["dr"] = rng.randf_range(-0.9, 0.9) * byd(0.6, 1.0, 1.35) / ease_k()
	var b := float(man["bal"])
	b += (b * (1.5 - 1.25 * Ctl.aid(Ctl.Aid.BALANCE)) + float(man["dr"]) - Ctl.dir.y * 3.0) * dt
	man["bal"] = b
	if b > 1.0 and mode == "chao":
		_wipe("CAIU PARA A FRENTE" if man.get("nose", false) else "CAIU PARA TRÁS")
		return
	if b < -1.0 or not Ctl.held("b") or not flat or sp < 1.2 or not rev.is_empty():
		_man_end()
		_bank()


func _man_end() -> void:
	var tt := float(man["t"])
	var nose := bool(man.get("nose", false))
	man = {}
	if tt > 0.25:
		air_parts.append(["Nose manual" if nose else "Manual", (2.75 if nose else 2.0) + 5.0 * minf(tt, 2.0)])


func _launch(jump: bool, forca := 0.5) -> void:
	rev = {}
	if not bmx:
		trucks.stroke = -1.0
		trucks.turn_rate = 0.0
		trucks.slip = 0.0
	if not man.is_empty():
		_man_end()
	var steep := n.y < 0.62 and v.y > 1.2
	vert = steep
	if jump:
		v += (n if not steep else Vector3.UP) * (2.75 + 1.55 * charge) * (1.0 if not steep else 0.7) * (1.0 if not bmx else 0.95)
		Sfx.play("skate_bate", 0.8)
	charge = 0.0
	if steep:
		# sai para cima e volta para a mesma rampa
		var out := Vector3(-n.x, 0, -n.z).normalized()
		v -= out * (v.dot(out) + 0.55)
		p -= out * 0.10
	estalo = jump and not steep
	nollie = nollie and estalo
	pe_pop = "" if not estalo or bmx else (("Switch" if nollie else "Fakie") if switch else ("Nollie" if nollie else ""))
	pes.limpa()
	mode = "ar"
	mt = 0.0
	feitos = []
	spin = 0.0
	spin_v = 0.0
	flip = {}
	grab = {}
	air_y0 = p.y
	air_top = p.y
	clean_catch = false
	stick_time = 0.0
	landing = 0.0
	air_read = 0.0
	if not pop_flip.is_empty():
		if bmx:
			if int(pop_flip[1]) != 0:
				_gira_bmx("l" if absi(int(pop_flip[0])) < 2 else "l+", signf(int(pop_flip[1])))
			elif int(pop_flip[0]) != 0:
				_gira_bmx("" if int(pop_flip[0]) > 0 else "r+")
		elif pop_flip != [0, 0]:
			_gira(int(pop_flip[0]), int(pop_flip[1]), forca)
	pop_flip = []


## Põe a tábua para girar. A força do chute muda o tempo da volta.
func _gira(meias: int, voltas: int, forca := 0.5, tarde := false) -> void:
	if Ctl.held("l") and voltas != 0 and not tarde and not Ctl.hit("x") and pop_buffer <= 0.0:
		voltas += signi(voltas)          # chute com {l}: uma volta a mais
	var f := Manobras.flip(meias, voltas)
	flip = {"nome": ("Late " if tarde else "") + str(f[0]), "pts": float(f[1]) + (2.5 if tarde else 0.0), "dur": float(f[2]) * lerpf(1.10, 0.86, forca),
		"t": 0.0, "k": "", "g": Vector2(meias * 0.5, voltas), "m": meias, "f": voltas}
	Sfx.play("vento_passa", 0.4, 1.3)


func _gira_bmx(k: String, lado := 1.0) -> void:
	var f: Array = B_FLIPS[k]
	flip = {"nome": f[0], "pts": f[1], "dur": float(f[2]), "t": 0.0, "k": k, "quadro": f[3], "barra": float(f[4]) * lado, "mortal": f[5], "g": Vector2.ZERO, "m": 0, "f": 0}
	Sfx.play("vento_passa", 0.4, 1.1)


## Terminou a volta: entra na sequência, e o pouso ainda pode juntar o giro do corpo no nome.
func _completa() -> void:
	feitos.append([air_parts.size(), int(flip["m"]), int(flip["f"]), str(flip["nome"]).begins_with("Late")])
	air_parts.append([str(flip["nome"]), float(flip["pts"])])
	flip = {}


func _key() -> String:
	if Ctl.dir.y > 0.5:
		return "u"
	if Ctl.dir.y < -0.5:
		return "d"
	return "l" if Ctl.dir.x < -0.5 else ("r" if Ctl.dir.x > 0.5 else "")


func _air(dt: float) -> void:
	var previous := p
	# Arco balístico com passo central, resistência maior com os braços abertos.
	var drag := (0.002 if bmx else 0.0032) * (1.0 - 0.32*crouch)
	v *= exp(-drag*v.length()*dt)
	p += v * dt + Vector3.DOWN * 4.9 * dt*dt
	v.y -= 9.8 * dt
	air_top = maxf(air_top, p.y)
	crouch = lerpf(crouch, 0.55, 1.0 - exp(-dt * 8.0))
	stick_time = maxf(0.0,stick_time-dt)
	air_read -= dt
	if air_read <= 0.0:
		landing = _time_left()
		air_read = 0.065
	else:
		landing = maxf(0.0,landing-dt)
	if Ctl.hit("r") and stick_time <= 0.0:
		stick_time = 0.45
		clean_catch = landing <= byd(0.32,0.24,0.17) and landing > 0.02 and grab.is_empty() and (flip.is_empty() or float(flip["t"]) > float(flip["dur"])*0.8)
		if clean_catch:
			Ctl.rumble(0.18,0.07,0.06)
	if clean_catch:
		# Abre os braços e nivela o conjunto sem anular uma rotação incompleta.
		spin_v = move_toward(spin_v, 0.0, 2300.0 * dt)
		crouch = lerpf(crouch,0.86,1.0-exp(-12.0*dt))
	else:
		var pede := -Ctl.dir.x * (430.0 if not bmx else 360.0)
		if absf(Ctl.dir.x) < 0.2:
			# soltou: o corpo assenta na meia volta mais próxima em vez de parar de lado
			var meia := roundf((spin + spin_v * 0.10) / 180.0) * 180.0
			pede = clampf((meia - spin) * 7.0, -240.0, 240.0)
		spin_v = lerpf(spin_v, pede, 1.0 - exp(-dt * 9.0))
	spin += spin_v * dt
	if not clean_catch and flip.is_empty() and (Ctl.hit("x") or pop_buffer>0.0):
		var trick := pop_key if pop_buffer>0.0 else _key()+("+" if Ctl.held("l") else "")
		if not grab.is_empty():
			_end_grab()
		if bmx:
			_gira_bmx(trick)
		else:
			_gira(int(TECLAS[trick][0]), int(TECLAS[trick][1]))
		pop_buffer = 0.0
	elif not clean_catch and flip.is_empty() and mt > 0.10 and not Ctl.flick.is_zero_approx() and landing > 0.30:
		# chute no meio do voo: manobra tardia; na bicicleta, a direção escolhe guidão ou mortal
		if not grab.is_empty():
			_end_grab()
		var q := Ctl.flick
		if bmx:
			if absf(q.x) > absf(q.y):
				_gira_bmx("l", -signf(q.x))
			else:
				_gira_bmx("u" if q.y > 0.0 else "d")
		elif absf(q.x) > absf(q.y) * 0.8:
			_gira(0, 1 if q.x < 0.0 else -1, 0.8, true)
		else:
			_gira(1 if q.y < 0.0 else -1, 0, 0.8, true)
	if not flip.is_empty():
		flip["t"] = float(flip["t"]) + dt
		if float(flip["t"]) >= float(flip["dur"]):
			_completa()
	if not clean_catch and Ctl.held("y") and flip.is_empty():
		if grab.is_empty():
			var options := (B_GRABS2 if Ctl.held("l") else B_GRABS) if bmx else (EXT_GRABS if Ctl.held("l") else GRABS)
			grab = {"nome": options[_key()], "t": 0.0}
		grab["t"] = float(grab["t"]) + dt
	elif not grab.is_empty():
		_end_grab()
	# trilho
	if Ctl.held("b") and v.y < 1.5 and _snap_rail():
		return
	var h := H(p.x, p.z)
	if not bmx:
		var angle := atan2(v.x, v.z) if Vector2(v.x, v.z).length() > 0.25 else yaw
		trucks.sample(pista, p, angle)
		h = trucks.height
	if p.y <= h:
		if h - p.y > 0.45:
			if not bmx and H(previous.x, previous.z) < h - 0.25:
				p = previous
			_wipe("BATEU NO OBSTÁCULO")
			return
		p.y = h
		_land()


func _end_grab() -> void:
	if float(grab["t"]) > 0.16:
		air_parts.append([str(grab["nome"]), 3.0 + 6.0 * minf(float(grab["t"]), 1.0)])
	grab = {}


func _snap_rail() -> bool:
	for r: Dictionary in rails:
		var a: Vector3 = r["a"]
		var b: Vector3 = r["b"]
		var d := b - a
		var u := clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0)
		var q := a + d * u
		var gap := Vector2(p.x - q.x, p.z - q.z).length()
		if gap > 0.62 * ease_k() or p.y < q.y - 0.25 or p.y > q.y + 0.42:
			continue
		var s := v.dot(d.normalized())
		var para: bool = r.has("liga") and not bmx and absf(s) < 1.9 and v.length() < 4.6
		if absf(s) < 1.4 or (s > 0.0 and u > 0.96) or (s < 0.0 and u < 0.04):
			if not r.has("liga"):
				continue
		if absf(s) < 1.4:
			s = 2.6 * (1.0 if s >= 0.0 else -1.0)
		if not flip.is_empty() and float(flip["t"]) < float(flip["dur"]) * 0.75:
			return false
		if not flip.is_empty():
			_completa()
		var volta := spin
		var turned := int(round(absf(spin) / 90.0)) % 2 == 1
		if absf(spin) > 60.0:
			air_parts.append(["%d" % (int(round(absf(spin) / 90.0)) * 90), absf(spin) / 45.0])
		_batiza(0)
		# os pés escolhem o encaixe: a alavanca direita ou a direção, com {l} para os de lado
		var k := _key() + ("+" if Ctl.held("l") else "")
		if Ctl.pes.length() > 0.5:
			k = ("u" if Ctl.pes.y > 0.0 else "d") if absf(Ctl.pes.y) > absf(Ctl.pes.x) else ("l" if Ctl.pes.x < 0.0 else "r")
			k += "+" if Ctl.held("l") else ""
		# Converge para o apoio a partir da posição real do ollie. A margem
		# de assistência continua a mesma, inclusive na janela ampliada.
		var offset := p - q
		var capture := clampf(0.07 + offset.length() / 7.0, 0.09, 0.24)
		rail = {"r": r, "u": u, "s": s, "offset": offset, "capture": capture, "yaw": 0.0, "dz": 0.0, "tomba": 0.0, "giro0": spin, "giro1": snappedf(spin, 180.0)}
		if para:
			var gb: Array = Manobras.BORDAS[k.trim_suffix("+")]
			var fora := Vector3(p.x, 0, p.z).normalized()
			rail.merge({"nome": gb[0], "pts": gb[1], "inc": gb[2], "dz": gb[4], "para": true, "s": 0.0,
				"dir": atan2(d.x, d.z) if int(gb[3]) == 0 else atan2(fora.x * int(gb[3]), fora.z * int(gb[3]))}, true)
		elif bmx:
			var gp: Array = Manobras.PEDALEIRAS[k.trim_suffix("+")]
			rail.merge({"nome": gp[0], "pts": gp[1], "inc": gp[2], "yaw": gp[3]}, true)
		else:
			if turned and not k.ends_with("+"):
				k += "+"
			var gk: Array = Manobras.TRILHOS[k]
			rail.merge({"nome": gk[0], "pts": gk[1], "inc": gk[2], "yaw": gk[3], "dz": gk[4], "tomba": gk[5]}, true)
			if float(gk[3]) > 1.0:
				# de lado: o corpo vira junto com a tábua, para o lado em que já vinha girando
				var lado := signf(volta) if absf(volta) > 25.0 else (1.0 if rng.randf() < 0.5 else -1.0)
				rail["giro1"] = snappedf(volta - lado * 90.0, 180.0) + lado * 90.0
				rail["yaw"] = 0.0
				var direita := Vector3.UP.cross(d) * signf(s)
				if str(gk[0]) == "Boardslide" and offset.dot(direita) * lado < 0.0:
					rail["nome"] = "Lipslide"
					rail["pts"] = float(gk[1]) + 1.5
		bal = rng.randf_range(-0.2, 0.2)
		bal_d = 0.0
		mode = "trilho"
		mt = 0.0
		rail_t = 0.0
		crouch = 0.4
		Sfx.play("ferro", 0.35)
		cheer(0.45)
		return true
	return false


func _grind(dt: float) -> void:
	rail_t += dt
	var r: Dictionary = rail["r"]
	var a: Vector3 = r["a"]
	var b: Vector3 = r["b"]
	var L := a.distance_to(b)
	var s := float(rail["s"])
	var d := (b - a) / L
	s += (-9.8 * d.y * 0.8 - signf(s) * 0.7) * dt
	var para: bool = rail.get("para", false)
	if para:
		s = 0.0
	rail["s"] = s
	rail["u"] = float(rail["u"]) + s * dt / L
	spin = lerpf(float(rail["giro0"]), float(rail["giro1"]), smoothstep(0.0, 0.17, rail_t))
	p = a.lerp(b, clampf(float(rail["u"]), 0, 1))
	if rail_t < float(rail.get("capture", 0.0)):
		p += (rail["offset"] as Vector3) * (1.0 - smoothstep(0.0, float(rail["capture"]), rail_t))
	v = d * s
	yaw = atan2(v.x, v.z) if not para else float(rail["dir"])
	n = Vector3.UP
	# equilíbrio: a tábua tomba para um lado e o corpo corrige
	if fmod(rail_t, 0.35) < dt:
		bal_d = rng.randf_range(-1.1, 1.1) * byd(0.6, 1.0, 1.35) / ease_k()
	bal += (bal * (1.8 - 1.4 * Ctl.aid(Ctl.Aid.BALANCE)) + bal_d + Ctl.dir.x * 3.2) * dt
	if absf(bal) > 1.0 and rail_t > 0.2:
		_wipe("ESCAPOU DO TRILHO")
		return
	if fmod(rail_t, 0.12) < dt and not para and not str(rail["nome"]) in ["Boardslide", "Lipslide", "Noseslide", "Tailslide"]:
		Fx.at(spark, p, -v.normalized() + Vector3.UP * 0.5)
	var off := float(rail["u"]) > 1.0 or float(rail["u"]) < 0.0
	if off and r.has("liga") and rail_t < 2.0:
		# a borda do bowl é contínua: passa para o próximo trecho
		var i := rails.find(r)
		var m := 72
		rail["r"] = rails[(i + (1 if s > 0.0 else m - 1)) % m]
		rail["u"] = 0.0 if s > 0.0 else 1.0
		return
	var bate := Ctl.hit("a")
	var gesto := pes.ler(Ctl.pes, dt)
	if not gesto.is_empty():
		bate = true
		pop_flip = gesto["flip"]
	if para and rail_t > 0.32 and not Ctl.held("b"):
		off = true
	if off or bate or (absf(s) < 0.6 and not para) or rail_t > (2.2 if not para else 1.3):
		if para:
			air_parts.append([rail["nome"], float(rail["pts"]) + 4.0 * minf(rail_t, 1.0)])
		else:
			air_parts.append(["%s na %s" % [rail["nome"], r["nome"]] if str(r["nome"]) in ["barra", "borda", "mureta", "crista"] else "%s no %s" % [rail["nome"], r["nome"]], float(rail["pts"]) + 7.0 * minf(rail_t, 1.4)])
		var jumped := bate
		estalo = jumped
		nollie = false
		v.y = (2.3 if pop_flip.is_empty() or pop_flip == [0, 0] else 3.1) if jumped else 0.9
		var sobra := spin
		if r.has("liga"):
			var c := Vector3(-p.x, 0, -p.z).normalized()
			v += c * 1.3
			p += c * 0.12
		mode = "ar"
		vert = false
		mt = 0.0
		# sai de lado e o corpo termina de virar no ar, para o lado mais curto
		spin = wrapf(sobra, -180.0, 180.0)
		spin = spin if absf(spin) > 5.0 else 0.0
		spin_v = 0.0
		flip = {}
		grab = {}
		feitos = []
		air_y0 = p.y
		air_top = p.y
		landing = _time_left()
		if not pop_flip.is_empty() and pop_flip != [0, 0] and not bmx:
			_gira(int(pop_flip[0]), int(pop_flip[1]), float(gesto.get("forca", 0.6)))
			flip["nome"] = "%s out" % flip["nome"]
		pop_flip = []


## Junta o giro do corpo ao da tábua num nome só e põe a base na frente: "Fakie bigspin flip", "Nollie heelflip".
func _batiza(meia: int) -> bool:
	var junto := false
	if meia != 0 and feitos.size() == 1 and not bmx and not feitos[0][3]:
		var f: Array = feitos[0]
		var i: int = f[0]
		var antes := str(air_parts[i][0])
		if not antes.ends_with("out"):
			air_parts[i][0] = Manobras.com_corpo(antes, f[1], f[2], meia)
			air_parts[i][1] = (float(air_parts[i][1]) + 2.5 + 3.0 * absi(meia)) * 1.12
			junto = true
	elif meia != 0 and feitos.size() == 1 and bmx:
		var i: int = feitos[0][0]
		var nome := str(air_parts[i][0])
		var g := absi(meia) * 180
		var novo: String = {"Backflip180": "Flair", "Barspin360": "Truckdriver"}.get(nome + str(g), "%d %s" % [g, nome])
		air_parts[i] = [novo, (float(air_parts[i][1]) + 2.5 + 3.0 * absi(meia)) * (1.35 if novo == "Flair" else 1.1)]
		junto = true
	if not pe_pop.is_empty() and not air_parts.is_empty():
		var bonus: float = {"Nollie": 1.12, "Fakie": 1.08, "Switch": 1.22}[pe_pop]
		air_parts[0] = ["%s %s" % [pe_pop, str(air_parts[0][0])], float(air_parts[0][1]) * bonus]
	pe_pop = ""
	feitos = []
	return junto


func _land() -> void:
	if bmx:
		n = pista.normal(p.x, p.z)
	else:
		if Vector2(v.x, v.z).length() > 0.25:
			yaw = atan2(v.x, v.z)
		trucks.sample(pista, p, yaw)
		n = trucks.normal
		trucks.stroke = -1.0
	var hit := -v.dot(n)
	if clean_catch:
		hit *= 0.89
	if not grab.is_empty():
		if float(grab["t"]) > 0.1 and Ctl.held("y") and dif > 0 and hit > 3.0:
			_wipe("NÃO SOLTOU A TEMPO")
			return
		_end_grab()
	if not flip.is_empty():
		if float(flip["t"]) < float(flip["dur"]) * (0.86 - 0.12 * (ease_k() - 1.0)):
			_wipe("FALTOU COMPLETAR O GIRO")
			return
		_completa()
	var half := roundf(spin / 180.0)
	var err := absf(spin - half * 180.0)
	if err > byd(72.0, 60.0, 48.0) * lerpf(1.0, ease_k(), 0.4):
		_wipe("ATERRISSOU DE LADO")
		return
	if hit > 8.6:
		_wipe("QUEDA PESADA")
		return
	var turn := int(absf(half)) * 180
	# de costas é +; andando trocado o mesmo giro muda de nome
	var meia := int(half) * (-1 if switch else 1)
	if not _batiza(meia) and turn >= 180:
		air_parts.append([str(turn) if bmx or vert else ("BS %d" if meia > 0 else "FS %d") % turn, 2.5 + turn / 60.0])
	if int(absf(half)) % 2 == 1:
		switch = not switch
	pousou = 0.0
	var hgt := maxf(air_top - maxf(air_y0, p.y), 0.0)
	var flown := mt
	mode = "chao"
	mt = 0.0
	spin = 0.0
	Sfx.play("skate_bate", clampf(0.4 + hit * 0.08, 0.4, 1.0), 0.8)
	Fx.at(dust, p)
	if hit > 5.0:
		cam.shake = 0.18
	rebound = minf(3.2,maxf(hit,0.0)*0.52)
	crouch = maxf(crouch,lerpf(0.38,0.93,smoothstep(1.5,7.2,hit)))
	# velocidade segue a rampa
	var s := v.length()
	v = v - n * v.dot(n)
	if v.length() > 0.1 and n.y < 0.75:
		v = v.normalized() * lerpf(v.length(), s, 0.9)
	if air_parts.is_empty() and hgt > 0.9 and flown > 0.6:
		air_parts.append(["Aéreo", 3.0])
	# Dissipa energia ao pousar atravessado ou fora da inclinação da pista.
	v *= 1.0 - (0.026 if clean_catch else 0.075) * smoothstep(2.0,7.0,hit) - 0.085 * smoothstep(8.0,57.0,err)
	if clean_catch and not air_parts.is_empty() and err < 20.0:
		air_parts[-1][1] *= 1.12
		if acting:
			hud.pop("RECEPÇÃO LIMPA", Hud.TEAL, Vector2(hud.W*0.5,hud.H*0.37))
	cb_h += hgt if not air_parts.is_empty() else 0.0
	cb_err = maxf(cb_err, err)
	# segurou para empinar: a sequência continua
	if Ctl.held("b") and n.y > 0.94 and v.length() > 2.0 and acting:
		_man_start()
		return
	_bank()


## Fecha a sequência e dá a nota: soma das manobras, altura, limpeza e variedade.
func _bank() -> void:
	var hgt := cb_h
	var err := cb_err
	cb_h = 0.0
	cb_err = 0.0
	if air_parts.is_empty():
		return
	var name := " + ".join(air_parts.map(func(q: Array) -> String: return q[0]))
	var pts := 0.0
	for q: Array in air_parts:
		# repetir a mesma manobra vale cada vez menos
		var c := int(used.get(q[0], 0))
		used[q[0]] = c + 1
		pts += float(q[1]) * pow(0.72, c)
	if not best_trick:
		var continue_line := link_time > 0.0 and last_trick != name and err < 33.0
		line_size = mini(line_size + 1, 5) if continue_line else 1
		pts *= 1.0 + 0.055 * (line_size-1)
		last_trick = name
		link_time = 2.4
	pts *= 1.0 + 0.16 * (air_parts.size() - 1)
	pts += hgt * 4.0
	pts *= lerpf(1.08, 0.72, clampf(err / 60.0, 0.0, 1.0))
	if err < 10.0 and air_parts.size() > 1 and acting:
		Sfx.play("skate_bate", 0.5, 1.2)
	air_parts = []
	if bmx and pts > 4.0:
		zonas[int(p.x > 0.0) * 3 + clampi(int((p.z + bound.y) / maxf(bound.y * 2.0, 1.0) * 3.0), 0, 2)] = true
	moves.append({"nome": name, "nota": pts})
	total += pts
	note("%s %.1f" % [name, pts])
	if acting:
		fechada = {"nome": name, "pts": pts, "t": t}
		if pts > 14.0:
			Ctl.rumble(0.35, 0.0, 0.09)
		if pts > 12.0:
			cheer(clampf(pts / 26.0, 0.5, 0.95))
		if best_trick:
			_close()


## Quanto a sequência aberta já vale, antes de altura e limpeza.
func parcial() -> float:
	var pts := 0.0
	for q: Array in air_parts:
		pts += float(q[1]) * pow(0.72, int(used.get(q[0], 0)))
	var n_p := air_parts.size()
	if mode == "trilho":
		pts += float(rail["pts"]) + 7.0 * minf(rail_t, 1.4)
		n_p += 1
	elif not man.is_empty():
		pts += 2.0 + 5.0 * minf(float(man["t"]), 2.0)
		n_p += 1
	elif not flip.is_empty():
		pts += float(flip["pts"]) * clampf(float(flip["t"]) / float(flip["dur"]), 0.0, 1.0)
		n_p += 1
	elif not grab.is_empty():
		pts += 3.0 + 6.0 * minf(float(grab["t"]), 1.0)
		n_p += 1
	if mode == "ar" and absf(spin) > 60.0:
		pts += absf(spin) / 60.0
	return pts * (1.0 + 0.16 * maxi(0, n_p - 1))


func score() -> float:
	# No BMX livre os juízes contam dificuldade, altura, execução, variedade e uso da pista: ficar num canto só custa nota.
	var uso := lerpf(0.84, 1.05, clampf(zonas.size() / 5.0, 0.0, 1.0)) if bmx else 1.0
	return clampf(100.0 * (1.0 - exp(-total * uso / (24.0 if best_trick else float({"rua": 140.0, "park": 182.0, "bmx": 158.0}[tipo])))), 0.0, 99.5)


var fim_t := -1.0                   # hora em que a volta acabou, para a reação
var fim_nota := 0.0


## Fim da volta ainda em cima do skate ou da bicicleta: braços para cima numa volta boa, cabeça baixa numa fraca.
func reage_volta(a: Athlete, r: Dictionary) -> void:
	if fim_t < 0.0 or mode != "fim" or acting:
		return
	var t0 := t - fim_t
	if fim_nota >= 0.7:
		Reage.punho_no_ar(a, r, 0, t0, 0.35, 2.4, true)
		Reage.punho_no_ar(a, r, 1, t0, 0.25, 2.6)
	elif fim_nota >= 0.3:
		Reage.punho_no_ar(a, r, 1, t0, 0.35, 1.2)
	elif fim_nota <= -0.3:
		Reage.desanimo(r, t0)


func _close() -> void:
	if not acting:
		return
	if mode == "chao":
		mode = "fim"
	var antes := best(me)
	var marca := snappedf(clampf(score() + rng.randfn(0.0, 1.1), 0.0, 99.0), 0.01)
	fim_t = t
	fim_nota = Reage.nota_marca(inverse_lerp(35.0, 88.0, marca), marca > antes and antes > 0.0, false)
	done(marca, "Melhor manobra" if best_trick else "Fim da volta")


func _wipe(why: String) -> void:
	_solo = n
	_fall_body = A().basis
	_fall_board = board.basis
	_recover = 0.0
	line_size = 0
	link_time = 0.0
	mode = "caiu"
	mt = 0.0
	flip = {}
	grab = {}
	air_parts = []
	feitos = []
	pop_flip = []
	pe_pop = ""
	rail = {}
	man = {}
	rev = {}
	desvio = Vector3.ZERO
	pes.limpa()
	cb_h = 0.0
	cb_err = 0.0
	spin = 0.0
	total *= 0.9
	p.y = maxf(p.y, H(p.x, p.z))
	var hv := Vector3(v.x, 0, v.z)
	fall_fast = hv.length() > 3.4
	# em velocidade e perto do chão, quem tem prática às vezes rola sobre o ombro; nos outros tombos o corpo desaba com o embalo
	fall_rola = fall_fast and p.y - H(p.x, p.z) < 0.35 and n.y > 0.9 and (moves.size() + attempt) % 5 < 2
	fall_len = 1.35 if fall_rola else 2.15
	fall_stage = 0
	# o skate sai para o lado e continua rolando; o corpo vai na direção em que vinha
	var side := hv.normalized().cross(Vector3.UP) * (1.0 if rng.randf() < 0.5 else -1.0)
	board_p = board.position
	board_v = hv * 0.85 + side * (1.2 + hv.length() * 0.15)
	board_roll = 0.0
	if not bmx:
		trucks.stroke = -1.0
		_catching = false
		_loose_spin = clampf(3.6 + hv.length() * 1.7, 4.6, 13.5)
		board_v.y = clampf(0.35 - minf(v.y, 0.0) * 0.22, 0.35, 1.50)
	v = hv * (0.72 if fall_fast else 0.5) + Vector3.UP * minf(v.y, 0.0)
	if fall_fast:
		yaw = atan2(hv.x, hv.z)
	Sfx.play("queda", 0.9)
	Sfx.aww(0.5)
	cam.shake = 0.35
	if draw_anim:
		if fall_rola:
			A().play("rolar", {"blend": 0.06, "speed": 1.15})
		else:
			A().tumble(hv * 0.42 + side * -0.7 + Vector3.UP * 0.25, 1.0)
	if acting:
		hud.pop(why, Hud.CORAL)
		if best_trick:
			total = 0.0
			after(0.6, _close)


## Street: melhor volta mais as duas melhores manobras. Park e BMX: melhor volta.
func best(i: int, upto := 99) -> float:
	var m: Array = (marks[i] as Array).slice(0, mini(upto, marks[i].size()))
	if m.is_empty():
		return -1.0
	if tipo != "rua":
		return float(m.max())
	var t2: Array = m.slice(2)
	t2.sort()
	t2.reverse()
	return float(m.slice(0, 2).max()) + (float(t2[0]) if t2.size() > 0 else 0.0) + (float(t2[1]) if t2.size() > 1 else 0.0)


func rival_mark(i: int) -> float:
	var u := clampf((power(i) - 0.35) / 0.65, 0.0, 1.05)
	# Quem já guardou uma volta limpa arrisca mais amplitude na
	# próxima. No street a primeira manobra isolada recomeça a série.
	var first := 2 if tipo == "rua" and attempt >= 2 else 0
	var prior: Array = marks[i].slice(first)
	var insured := not prior.is_empty() and float(prior.max()) >= 58.0
	var risk := 0.6 * athlete_plan(i) + (0.4 if insured else -0.4)
	if rng.randf() < 0.24 + 0.10 * risk:
		return rng.randf_range(0.0, 30.0) if tipo == "rua" and attempt >= 2 else rng.randf_range(32.0, 55.0)
	return clampf(lerpf(float(span[0]), float(span[1]), u) + rng.randfn(-3.0 + 2.4 * risk, 4.5 + 1.1 * risk), 20.0, 98.0)


# ------------------------------------------------------------------ corpo

func _place(dt: float) -> void:
	var a := A()
	var step := minf(dt,1.0/30.0)
	rebound -= (205.0*compression + 21.0*rebound)*step
	compression = clampf(compression + rebound*step,0.0,0.116)
	var k := 1.0 - exp(-dt * 16.0) if dt > 0.0 else 1.0
	var tup := n
	if bmx and mode=="chao" and n.y>0.45:
		# O apoio na transição passa pelas rodas da frente e de trás.
		var wheel := 0.49
		var front := Vector3(sin(yaw),0,cos(yaw))
		var ray := front*wheel
		var dh := H(p.x+ray.x,p.z+ray.z)-H(p.x-ray.x,p.z-ray.z)
		if absf(dh) < 2.8*wheel:
			var slope := front*2.0*wheel+Vector3.UP*dh
			tup = n.slide(slope.normalized()).normalized()
	if mode == "ar":
		tup = up.lerp(Vector3.UP if not vert else up, 0.04 if bmx else 1.0 - exp(-2.45 * dt)).normalized()
		if vert:
			# no quarter o corpo acompanha: sobe de costas, desce de frente para a rampa
			var d := v.normalized()
			tup = (up - d * up.dot(d))
			tup = tup.normalized() if tup.length() > 0.05 else up
	elif mode == "trilho":
		tup = Vector3.UP
	up = up.lerp(tup, k).normalized() if up.dot(tup) > -0.9 else tup
	var grounded := mode in ["chao", "fim"]
	if not bmx and grounded:
		up = n
	var hd := v if v.length() > 0.4 else Vector3(sin(yaw), 0, cos(yaw))
	if mode == "ar" and not vert:
		hd = Vector3(v.x, 0, v.z)
	hd = hd - up * hd.dot(up)
	if hd.length() > 0.05:
		hd = hd.normalized()
		if fw.dot(hd) < -0.6 and mode in ["ar", "chao"]:
			fw = -fw       # voltou de costas: continua andando para o outro lado
		fw = fw.lerp(hd, k).normalized() if fw.dot(hd) > -0.9 else hd
	var f := (fw - up * fw.dot(up)).normalized()
	var B := Basis(up.cross(f).normalized(), up, f).orthonormalized()
	if not bmx and grounded:
		B = B * Basis(Vector3.UP, trucks.slip + deg_to_rad(float(rev.get("ang", 0.0))) * float(rev.get("s", 1.0)))
	if switch and not bmx:
		B = B * Basis(Vector3.UP,PI)
	if spin != 0.0:
		B = B * Basis(Vector3.UP, deg_to_rad(spin))
	if not bmx:
		var speed := board_v.dot(board.basis.z) if mode == "caiu" else v.dot(B.z)
		var axle := -1 if man.is_empty() else (1 if bool(man.get("nose", false)) != switch else 0)
		trucks.roll(speed, grounded, axle, dt)
		for i in 4:
			var wheel := board.get_node("Eixo%d/Roda%d" % [i / 2, i % 2]) as Node3D
			wheel.rotation.x = trucks.wheel_angle[i]
	if mode == "caiu":
		# O corpo conserva o giro da manobra no início da queda. O
		# equipamento tomba, perde o embalo e apoia de novo nas rodas.
		var roll := (1.4 if bmx else PI) + sin(board_roll * 2.0) * 1.2 * clampf(board_v.length() / 2.0, 0.0, 1.0)
		var end := fall_len
		var righting := smoothstep(end - 0.40, end, mt)
		var flat := Basis(Vector3.UP, yaw)
		var tip := smoothstep(0.0, 0.27, mt)
		var twist := wrapf(board_roll * 0.6, -PI, PI) if bmx else board_roll * 0.24
		if not bmx:
			roll = PI * (1.0 - exp(-mt * 6.0)) + sin(board_roll) * 0.68 * exp(-mt * 2.1)
		var loose := _fall_board.slerp(flat, tip) * Basis(Vector3.UP, twist * tip * (1.0 - righting)) * Basis(Vector3.BACK, roll * tip * (1.0 - righting))
		# o corpo caído acompanha a inclinação da rampa
		var solo := pista.normal(p.x, p.z).lerp(Vector3.UP, 0.15).normalized()
		_solo = _solo.lerp(solo, 1.0 - exp(-dt * 10.0)).normalized()
		var deitado := Basis(Quaternion(Vector3.UP, _solo)) * flat
		a.transform = Transform3D(_fall_body.slerp(deitado, smoothstep(0.0, 0.21, mt)), p)
		board.transform = Transform3D(loose, board_p)
		_stance_frame = a.basis.get_rotation_quaternion()
		return
	if _recover > 0.0:
		_recover = maxf(0.0, _recover - dt)
		B = _fall_body.slerp(B, 1.0 - smoothstep(0.0, 0.30, _recover))
	# O sentido do deslocamento pode inverter ao descer de costas ou
	# ao sair do trilho. Os pés e o equipamento viram como um conjunto.
	# Flips, barspins e tailwhips têm o próprio giro depois desta base.
	var target := B.get_rotation_quaternion()
	var angle := _stance_frame.angle_to(target)
	var limit := dt * (19.0 if mode == "ar" or not rev.is_empty() else 13.5)
	if dt > 0.0 and angle > limit:
		target = _stance_frame.slerp(target, limit / angle).normalized()
		B = Basis(target)
	_stance_frame = target
	if mode == "trilho":
		desvio = desvio.lerp(-B.z * float(rail.get("dz", 0.0)), 1.0 - exp(-dt * 20.0))
	else:
		desvio = desvio.move_toward(Vector3.ZERO, dt * 2.6)
	if not bmx:
		board.transform = corpo.tabua(self, B)
		# o corpo cai para dentro da curva; as rodas ficam no chão e é o eixo que esterça
		var cai := lean * (0.12 + 0.022 * minf(v.length(), 9.0)) if mode in ["chao", "fim"] else 0.0
		if mode == "trilho":
			cai = -bal * 0.30
		a.transform = Transform3D(B * Basis(Vector3.BACK, cai), p + desvio)
		_molas(lean if grounded else 0.0)
		if draw_anim:
			_skate_pose(a, dt)
		return
	B = B * Basis(Vector3.BACK, lean * 0.16 * (1.0 if mode == "chao" else 0.0))
	var bb := B
	var bp := p
	var rider := B
	var hop := 0.0
	var quadro := 0.0
	guidao = lerpf(guidao, clampf(-lean * 0.34, -0.4, 0.4) if mode in ["chao", "fim"] else 0.0, 1.0 - exp(-dt * 9.0))
	var barra := guidao
	if not man.is_empty():
		# empinada: gira em torno do eixo de trás (ou da frente, no nose manual)
		var nose := bool(man.get("nose", false))
		var inc := (0.36 + 0.16 * float(man["bal"])) * smoothstep(0.0, 0.20, float(man["t"]))
		var pivo := Vector3(0, 0, 0.56 if nose else -0.36)
		var R := Basis(Vector3.RIGHT, inc if nose else -inc)
		bb = B * R
		rider = bb
		bp = p + B * (pivo - R * pivo)
	elif mode == "trilho":
		# as pedaleiras de um lado mordem o cano: a bicicleta fica ao lado dele, um pouco tombada
		var ent := smoothstep(0.0, 0.14, rail_t)
		var inc := float(rail["inc"]) * ent
		bb = B * Basis(Vector3.UP, float(rail["yaw"]) * ent) * Basis(Vector3.RIGHT, -inc) * Basis(Vector3.BACK, (0.10 + 0.16 * bal) * ent)
		rider = bb
		bp = p + B * Vector3(-0.115, -0.231 + absf(sin(inc)) * 0.40, 0.0) * ent
	if not flip.is_empty():
		var u := clampf(float(flip["t"]) / float(flip["dur"]), 0, 1)
		var e := smoothstep(0.0, 1.0, u)
		hop = sin(PI * u)
		if float(flip["mortal"]) != 0.0:
			var R := Basis(Vector3.RIGHT, TAU * e * float(flip["mortal"]))
			bb = B * R
			rider = bb
			bp = p + B * (Vector3(0, 0.75, 0) - R * Vector3(0, 0.75, 0))
		barra += TAU * e * float(flip["barra"])
		quadro = TAU * smoothstep(0.04, 0.94, u) * float(flip["quadro"])
		if str(flip["nome"]) == "Decade":
			# o corpo dá a volta em torno da mesa enquanto a bicicleta fica
			rider = bb * Basis(Vector3.UP, TAU * e)
	elif not grab.is_empty() and str(grab["nome"]) == "X-up":
		barra += PI * smoothstep(0.0, 0.24, float(grab["t"]))
	if quadro != 0.0:
		# tailwhip: o quadro varre em torno do tubo da direção e o guidão fica nas mãos
		var eixo := Gear.eixo_direcao("bmx")
		var W := Basis(eixo[1] as Vector3, quadro)
		a.transform = Transform3D(rider, bp)
		board.transform = Transform3D(bb * W, bp + bb * ((eixo[0] as Vector3) - W * (eixo[0] as Vector3)))
		if draw_anim:
			_bike_pose(a, dt, hop)
		Gear.steer(board, "bmx", barra - quadro)
		return
	board.transform = Transform3D(bb, bp)
	a.transform = Transform3D(rider, bp)
	if draw_anim:
		_bike_pose(a, dt, hop)
	Gear.steer(board, "bmx", barra)


## Tábua inclina sobre as borrachas e os eixos esterçam para lados opostos.
func _molas(l: float) -> void:
	(board.get_node("Shape") as Node3D).rotation.z = l * 0.15
	for i in 2:
		var axle := board.get_node("Eixo%d" % i) as Node3D
		axle.rotation.y = trucks.steer * (1.0 if i == 1 else -1.0) * (-1.0 if switch else 1.0) if mode in ["chao", "fim"] else 0.0


func _skate_pose(a: Athlete, dt: float, _hop := 0.0) -> void:
	corpo.pose(self, a, dt)


func _bike_pose(a: Athlete, dt: float, hop: float) -> void:
	if mode == "ar":
		roll_speed *= exp(-dt * 0.085)
	else:
		roll_speed = v.length()
	roll_distance += roll_speed * dt
	if push_t > 0.1 and mode == "chao":
		fakie += v.length() * dt * 0.28
	else:
		fakie = Rider.coast(fakie, dt)
	var r := Rider.cycle(a, fakie, "bmx", 1.0, 0.0)
	var k := a.hip_h / 0.95
	var lo := clampf(crouch, 0, 1)
	r["hip"] = (r["hip"] as Vector3) + Vector3(0, -0.16 * lo * k - compression, -0.10 * lo)
	if hop > 0.0 and (float(flip["mortal"]) == 0.0 or float(flip["barra"]) != 0.0 or float(flip["quadro"]) != 0.0):
		# a bicicleta gira debaixo do corpo encolhido
		var tuck := smoothstep(0.02, 0.56, hop)
		if float(flip["barra"]) != 0.0:
			# Barspin. Os pés ficam nos pedais e as mãos dão espaço à barra.
			for i in 2:
				var hand := "hl" if i == 0 else "hr"
				var sign_x := 1.0 if i == 0 else -1.0
				r[hand] += Vector3(0.14 * sign_x, 0.16, -0.07) * tuck
				a.grip[i] *= 1.0 - 0.88 * tuck
		else:
			r.fl = r.fl.lerp(Vector3(0.23, 0.72, 0.05), tuck)
			r.fr = r.fr.lerp(Vector3(-0.23, 0.72, -0.05), tuck)
			r.hip = r.hip.lerp(Vector3(0, 1.08 * k, -0.18), tuck)
	if not grab.is_empty():
		var u := smoothstep(0.0, 0.22, float(grab["t"]))
		match str(grab["nome"]):
			"No-hander", "Tuck no-hander":
				a.grip = [0.82 - 0.76*u, 0.82 - 0.76*u]
				r["hl"] = (r["hl"] as Vector3).lerp(Vector3(0.78, 1.35, 0.0) * k, u)
				r["hr"] = (r["hr"] as Vector3).lerp(Vector3(-0.78, 1.35, 0.0) * k, u)
			"Can-can":
				r["fl"] = (r["fl"] as Vector3).lerp(Vector3(-0.55, 0.62, 0.45), u)
			"Superman":
				r["hip"] = (r["hip"] as Vector3).lerp(Vector3(0, 1.18, -0.62) * k, u)
				r["rot"] = Vector3(78, 0, 0)
				r["fl"] = (r["fl"] as Vector3).lerp(Vector3(0.12, 1.22, -1.42) * k, u)
				r["fr"] = (r["fr"] as Vector3).lerp(Vector3(-0.12, 1.22, -1.42) * k, u)
			"Turndown":
				r["rot"] = Vector3(20, 40 * u, 0)
			"No-footer", "Can-can no-footer":
				var lado := 1.0 if str(grab["nome"]) == "No-footer" else -1.0
				r["fl"] = (r["fl"] as Vector3).lerp(Vector3(0.62 * lado, 0.72, 0.10 + 0.25 * float(lado < 0.0)) * k, u)
				r["fr"] = (r["fr"] as Vector3).lerp(Vector3(-0.62, 0.72, 0.10) * k, u)
			"X-up":
				# os braços cruzam com o guidão virado
				var troca: Vector3 = r["hl"]
				r["hl"] = troca.lerp(Vector3(-troca.x * 0.75, troca.y + 0.03, troca.z + 0.05), u)
				r["hr"] = (r["hr"] as Vector3).lerp(Vector3(troca.x * 0.75, troca.y, troca.z - 0.05), u)
				r["spine"] = (r["spine"] as Vector3) + Vector3(12, 0, 0) * u
			"Superman seat grab":
				a.grip = [0.82, 0.82 - 0.4 * u]
				r["hip"] = (r["hip"] as Vector3).lerp(Vector3(0, 1.22, -0.66) * k, u)
				r["rot"] = Vector3(82, 0, 0)
				r["hr"] = (r["hr"] as Vector3).lerp(Vector3(-0.05, 0.66, -0.22), u)
				r["fl"] = (r["fl"] as Vector3).lerp(Vector3(0.14, 1.26, -1.46) * k, u)
				r["fr"] = (r["fr"] as Vector3).lerp(Vector3(-0.14, 1.26, -1.46) * k, u)
			"Toboggan":
				a.grip = [0.82, 0.7]
				r["hr"] = (r["hr"] as Vector3).lerp(Vector3(-0.06, 0.66, -0.26), u)
				r["spine"] = (r["spine"] as Vector3) + Vector3(14, -26, 0) * u
	reage_volta(a, r)
	a.set_rig(r, 0.14)
	Gear.spin(board, "bmx", roll_distance, fakie)


# ------------------------------------------------------------------ câmera, placar e robô

func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(12, 7, u), lerpf(8, 3.6, u), lerpf(bound.y, 2.0, u)), Vector3(0, 0.9, lerpf(0, -8, u)), 46, 2.5)


## Câmera de perseguição: baixa, perto e aberta, um pouco de lado para mostrar a tábua. Abre com a velocidade, abaixa na
## rampa para o voo crescer na tela e só dá a volta quando o atleta volta.
func step(dt: float) -> void:
	if phase != "intro":
		var h := Vector2(v.x, v.z)
		var sp := v.length()
		if h.length() > 1.4 and mode != "caiu":
			var alvo := atan2(h.x, h.y)
			var volta := absf(angle_difference(cam_yaw, alvo))
			var taxa := 3.0 if mode != "ar" else (0.5 if not vert else (4.0 if v.y < 0.5 else 0.3))
			if mode == "chao" and volta > 1.7:
				taxa = 4.6
			cam_gira = lerpf(cam_gira, taxa, 1.0 - exp(-dt * 6.0))
			cam_yaw = lerp_angle(cam_yaw, alvo, 1.0 - exp(-dt * cam_gira))
		var d := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
		var x := Vector3.UP.cross(d)
		var longe := (2.55 if not bmx else 3.3) + (0.5 if mode == "ar" else 0.0)
		var alt := 1.45 if not bmx else 1.75
		if mode == "ar":
			alt = 1.15
		var c := p - d * longe + x * 0.42 + Vector3.UP * alt
		var lx := pista.lim.end.x + 0.6
		var lz := pista.lim.end.y + 0.6
		c.x = clampf(c.x, -lx, lx)
		c.z = clampf(c.z, -lz, lz)
		var chao := maxf(H(c.x, c.z), maxf(H(c.x + d.x * 0.7, c.z + d.z * 0.7), H(c.x - d.x * 0.5, c.z - d.z * 0.5)))
		c.y = maxf(c.y, chao + 0.62)
		# nada da pista entre a lente e o peito do atleta: na volta do quarter a câmera sobe por cima da borda. Vale para onde
		# ela quer ir e para onde ela ainda está, que vem um pouco atrás
		c.y = minf(maxf(c.y, maxf(_vista(c), _vista(cam.position))), maxf(c.y, p.y + 4.6))
		var lente := (62.0 if not bmx else 58.0) + 7.0 * smoothstep(4.0, 10.0, sp)
		cam.to(c, p + d * (1.5 if mode != "ar" else 0.7) + x * 0.10 + Vector3.UP * (0.78 if mode != "ar" else 0.70), lente, 6.5)
	super.step(dt)


## Altura mínima da câmera neste ponto da pista para enxergar o atleta.
func _vista(c: Vector3) -> float:
	var peito := p + Vector3.UP * 0.9
	var alto := -1.0
	for i in 8:
		var f := 0.12 * i
		var x := lerpf(c.x, peito.x, f)
		var z := lerpf(c.z, peito.z, f)
		alto = maxf(alto, (H(x, z) + (0.55 if i < 2 else 0.24) - peito.y * f) / (1.0 - f))
	return alto


func _chase() -> Array:
	return [] if phase == "intro" else [p, cam_yaw, 3.2, 1.7]


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	if phase != "play" or not acting:
		# entre as voltas: classificação e o que entrou na nota
		draw_board(h)
		for i in mini(moves.size(), 6):
			var m: Dictionary = moves[moves.size() - 1 - i]
			h.text(Vector2(h.W - 60, h.H * 0.46 + i * 32), "%s  %s" % [m["nome"], Sport.num(float(m["nota"]), 1)], 23, Color(Hud.WHITE, 1.0 - i * 0.12), "texto_forte", 1, 5)
		return
	h.clock("%d" % int(ceilf(maxf(clock, 0.0))), "%d de 6 setores" % zonas.size() if bmx else "", h.W * 0.5 + (90.0 if bmx else 55.0))
	PlacarSkate.desenha(h, self, clampf(t - _hud_t, 0.0, 0.1))
	_hud_t = t


func _time_left() -> float:
	var tt := 0.0
	var q := p
	var w := v
	while tt < 2.5:
		tt += 0.05
		w.y -= 9.8 * 0.05
		q += w * 0.05
		if q.y <= H(q.x, q.z):
			break
	return tt


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	_bt += dt
	if not acting:
		return
	if mode == "ar":
		var left := _time_left()
		var skill := 0.55 + 0.45 * float(P()["forca"])
		if spin_v == 0.0 and mt < 0.05:
			_leg += 1
		if mt < dt * 2.5 and left > 0.55 and _leg % 3 != 1:
			var ks := ["", "l", "d", "r", "u"]
			var kk: String = ks[_leg % 5]
			var dificil := _leg % 4 == 2 and left > 0.85
			var need := float(B_FLIPS[kk + ("+" if dificil else "")][2]) if bmx else float(Manobras.flip(TECLAS[kk + ("+" if dificil else "")][0], TECLAS[kk + ("+" if dificil else "")][1])[2])
			if need < left * (0.75 + 0.2 * skill):
				Ctl.bot_dir = {"": Vector2.ZERO, "l": Vector2(-1, 0), "r": Vector2(1, 0), "u": Vector2(0, 1), "d": Vector2(0, -1)}[kk]
				Ctl.bot_btn["x"] = true
				Ctl.bot_btn["l"] = dificil
				return
		var goal := 180.0 if left + mt > 0.7 else 0.0
		if left + mt > 1.0 and _leg % 2 == 0:
			goal = 360.0
		if spin + spin_v * 0.1 > -goal + 20.0:
			Ctl.bot_dir.x = 1.0
		elif flip.is_empty() and left > 0.32 and _leg % 3 == 1:
			Ctl.bot_btn["y"] = true
		Ctl.bot_btn["b"] = left < 0.4
		return
	if mode == "trilho":
		Ctl.bot_dir.x = clampf(-bal * 2.4, -1, 1)
		return
	if not man.is_empty():
		Ctl.bot_dir.y = clampf(float(man["bal"]) * 2.4, -1, 1)
		Ctl.bot_btn["b"] = float(man["t"]) < 0.9
		return
	if mode != "chao":
		return
	# rota: vai e volta pela pista, passando pelos obstáculos
	var d := Vector2(v.x, v.z).normalized()
	var tx: float = ([0.0, 6.0, 0.0, -6.0] if tipo == "rua" else ([0.0, 3.0, -3.0] if tipo == "park" else [0.0, 0.0, 8.0]))[_leg % (4 if tipo == "rua" else 3)]
	if n.y > 0.9 and d != Vector2.ZERO:
		var look := Vector2(tx - p.x, 5.0 * signf(v.z if absf(v.z) > 0.3 else 1.0)).normalized()
		Ctl.bot_dir.x = clampf(d.angle_to(look) * 2.6, -1, 1)
	Ctl.bot_dir.y = 1.0
	var q := p + Vector3(v.x, 0, v.z) * 0.28
	var want := false
	for r: Dictionary in rails:
		if r.has("liga"):
			continue
		for e: String in ["a", "b"]:
			var c: Vector3 = r[e]
			if Vector2(q.x - c.x, q.z - c.z).length() < 0.9:
				want = true
	if n.y < 0.62 and v.y > 0.0 and H(q.x, q.z) - p.y < 0.9:
		want = true
	if absf(p.x) < 2.4 and tipo == "rua" and v.z > 0.0 and p.z > -4.9 and p.z < -4.2:
		want = true
	Ctl.bot_btn["a"] = not want and (fmod(_bt, 1.6) > 0.5)
