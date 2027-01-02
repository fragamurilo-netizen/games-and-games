class_name Belt3D
extends MeshInstance3D
## Um cinturão de campeão em 3D: couro que dobra e placas rígidas, com a marca da casa em relevo.
## Serve ao estúdio das imagens de menu, ao palco da tela de cinturões e à luta.
##
## A forma do couro é uma linha com 33 pontos (`path`, `front`, `up`), do lado esquerdo de quem olha
## para o direito. Cada jeito de segurar devolve essa linha; `pose` aplica e `blend` passa de um ao outro.

const N := 33
const SHADER := preload("res://scripts/ui/belts/belt_3d.gdshader")

var design := ""
var meta := {}
var mat: ShaderMaterial
## Metade do couro e meia altura da placa do meio, em mm.
var half := 600.0
var curve := 250.0
var ink: BeltEngrave


class Line:
	var path := PackedVector3Array()
	var front := PackedVector3Array()
	var up := PackedVector3Array()

	func _init() -> void:
		path.resize(N)
		front.resize(N)
		up.resize(N)


static func make(id: String, small := false) -> Belt3D:
	var d := BeltForge.design(id, small)
	if d.is_empty():
		return null
	var b := Belt3D.new()
	b.design = id
	b.meta = d.meta
	b.half = float(d.meta.meia)
	b.curve = float(d.meta.curva)
	b.mesh = d.mesh
	b.mat = ShaderMaterial.new()
	b.mat.shader = SHADER
	b.mat.set_shader_parameter("atlas", d.atlas)
	for t: String in ["couro", "riscos"]:
		b.mat.set_shader_parameter(t, BeltForge.common(t))
	b.mat.set_shader_parameter("meia", b.half)
	b.mat.set_shader_parameter("curva", b.curve)
	b.material_override = b.mat
	b.environment("estudio")
	return b


## Veste o desenho com o que a casa escolheu (BeltDesigns.of).
func dress(style: Dictionary) -> Belt3D:
	mat.set_shader_parameter("metal_a", style.a)
	mat.set_shader_parameter("metal_b", style.b)
	mat.set_shader_parameter("esmalte", _linear(style.enamel))
	# Pedra clara é diamante; colorida ganha corpo para a luz atravessar.
	var stone: Color = style.stone
	var body := Color.from_hsv(stone.h, minf(1.0, stone.s * 1.1), maxf(stone.v, .8)) if stone.s > .12 else stone
	mat.set_shader_parameter("pedra", _linear(body))
	# O couro tingido nunca fica mais claro que um couro de verdade.
	var strap: Color = style.strap
	var dyed := Color.from_hsv(strap.h, strap.s, minf(strap.v, .36))
	var skin := _linear(dyed)
	mat.set_shader_parameter("pele", Vector3(maxf(skin.x, .0065), maxf(skin.y, .006), maxf(skin.z, .0065)))
	mat.set_shader_parameter("linha", _linear(dyed.lightened(.22)) * .8 + Vector3.ONE * .018)
	return self


static func _linear(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


## Grava a marca da casa e os nomes. `info`: name, division, nation, countries e wins (pedras trocadas). A placa fica lisa
## por alguns quadros, até a gravação sair (`inked`); trocar os nomes não apaga os de antes.
func engrave(look: Dictionary, info: Dictionary, width := 1536) -> void:
	if ink == null:
		ink = BeltEngrave.make(meta, look, info, width)
		ink.inked.connect(func(tex: Texture2D) -> void:
			mat.set_shader_parameter("gravura", tex)
			mat.set_shader_parameter("tem_gravura", 1.0))
		add_child(ink)
	else:
		ink.refresh(look, info)
	mat.set_shader_parameter("conquistas", float(info.get("wins", 0)))


func environment(id: String) -> void:
	mat.set_shader_parameter("amb", BeltForge.common(id))


## Aplica a linha. `unit` = quanto vale 1 mm na cena.
func pose(l: Line, unit := 0.001) -> void:
	mat.set_shader_parameter("eixo", l.path)
	mat.set_shader_parameter("frente", l.front)
	mat.set_shader_parameter("cima", l.up)
	mat.set_shader_parameter("escala", unit)
	# O couro vai aonde a linha for; o que a câmera descarta tem de ir junto.
	var box := AABB(l.path[0], Vector3.ZERO)
	for p: Vector3 in l.path:
		box = box.expand(p)
	custom_aabb = box.grow(190.0 * unit)


static func at(i: int) -> float:
	return float(i) / float(N - 1) * 2.0 - 1.0


## Passa de um jeito de segurar para outro (`k` de 0 a 1).
static func blend(a: Line, b: Line, k: float) -> Line:
	if k <= 0.0:
		return a
	if k >= 1.0:
		return b
	var l := Line.new()
	for i in N:
		l.path[i] = a.path[i].lerp(b.path[i], k)
		l.front[i] = a.front[i].lerp(b.front[i], k).normalized()
		l.up[i] = a.up[i].lerp(b.up[i], k).normalized()
	return l


## De frente, com as pontas recuando: a foto de produto. `bend` = raio da curva em mm fora da placa.
func showcase(bend := 640.0, unit := 0.001) -> Line:
	var l := Line.new()
	var mid := N / 2
	for sd: float in [-1.0, 1.0]:
		var x := 0.0
		var z := 0.0
		var a := 0.0
		for j in mid + 1:
			var i := mid + int(sd) * j
			l.path[i] = Vector3(sd * x, 0.0, z) * unit
			l.front[i] = Vector3(sd * sin(a), 0.0, cos(a))
			l.up[i] = Vector3.UP
			if j == mid:
				break
			var ds := half / float(mid) / 8.0
			for k in 8:
				var s := half * (float(j) + (float(k) + 0.5) / 8.0) / float(mid)
				var r := lerpf(curve, bend, smoothstep(110.0, 210.0, s))
				a += ds / r
				x += cos(a) * ds
				z -= sin(a) * ds
	return l


## Fechado e em pé, como numa vitrine: a placa na frente e as pontas uma sobre a outra atrás. O giro em torno da origem
## é o giro do cinturão. `waist` aperta a volta para a medida de uma cintura, em mm.
func standing(unit := 0.001, waist := 0.0) -> Line:
	var l := Line.new()
	var mid := N / 2
	# Frente na curva da placa, lados apertados e costas abertas: os raios que fecham a volta.
	var edge := float(meta.campos.placa[0]) * .5 * .94
	var a0 := edge / curve
	const A1 := 2.2
	var gain := sin(a0) / sin(A1)
	var shut := half - 42.0 if waist <= 0.0 else waist * .5
	var side := (shut - edge - (PI - A1) * curve * gain) / ((A1 - a0) + (PI - A1) * (1.0 - gain))
	var back := curve * gain + side * (1.0 - gain)
	var deep := curve * (1.0 - cos(a0)) + side * (cos(a0) - cos(A1)) + back * (cos(A1) + 1.0)
	for sd: float in [-1.0, 1.0]:
		var x := 0.0
		var z := deep * .5
		var a := 0.0
		for j in mid + 1:
			var i := mid + int(sd) * j
			var out := Vector3(sd * sin(a), 0.0, cos(a))
			var over := (3.0 if sd > 0.0 else -3.0) * smoothstep(shut - 90.0, shut, half * float(j) / float(mid))
			l.path[i] = (Vector3(sd * x, 0.0, z) + out * over) * unit
			l.front[i] = out
			l.up[i] = Vector3.UP
			if j == mid:
				break
			var ds := half / float(mid) / 8.0
			for k in 8:
				a += ds / (curve if a < a0 else (side if a < A1 else back))
				x += cos(a) * ds
				z -= sin(a) * ds
	return l


## Em pé, caído por cima do ombro: uma metade dobra por cima e some atrás, a placa fica no peito e o resto pende.
## `right` é o ombro do lado direito da imagem (a letra lê de baixo para cima; no outro, de cima para baixo) e
## `fold` diz a quantos mm do meio da placa o couro dobra.
func hanging(right := false, fold := 196.0, unit := 0.001) -> Line:
	var l := Line.new()
	var turn := 1.0 if right else -1.0
	var mid := N / 2
	for over: bool in [true, false]:
		var sd := turn if over else -turn
		var y := 0.0
		var z := 0.0
		var a := 0.0
		for j in mid + 1:
			var i := mid + int(sd) * j
			l.path[i] = Vector3(0.0, y if over else -y, z) * unit
			l.front[i] = Vector3(0.0, (1.0 if over else -1.0) * sin(a), cos(a))
			l.up[i] = Vector3.RIGHT * -turn
			if j == mid:
				break
			var ds := half / float(mid) / 8.0
			for k in 8:
				var s := half * (float(j) + (float(k) + 0.5) / 8.0) / float(mid)
				var r := lerpf(curve, 2200.0, smoothstep(120.0, 200.0, s))
				if over:
					# Por cima do ombro: uma volta fechada para trás e o couro desce pelas costas.
					r = lerpf(curve, 50.0, smoothstep(fold - 52.0, fold, s)) if a < 2.5 else 4000.0
				a += ds / r
				y += cos(a) * ds
				z -= sin(a) * ds
	return l
