class_name Grama
extends Node3D
## Grama em lâminas em volta da câmera. Três camadas de ladrilhos (perto, meio, longe) andam com quem olha;
## a posição, a altura e o vento de cada lâmina saem do sombreador (assets/shaders/grama.gdshader).

# lado do ladrilho (m), ladrilhos por lado, alcance (m), moitas por m², raio da moita, lâminas, gomos, largura
const CAMADAS := [
	[8.0, 5, 17.0, 26.0, 0.13, 9, 3, 1.0],
	[16.0, 6, 46.0, 5.0, 0.26, 10, 2, 1.7],
	[32.0, 7, 108.0, 0.62, 0.70, 16, 1, 3.4],
]

class Camada extends RefCounted:
	var lado := 8.0
	var n := 5
	var nos: Array[MultiMeshInstance3D] = []
	var onde: Array[Vector2i] = []
	var mat: ShaderMaterial

static var fartura := [0.35, 0.65, 1.0, 1.3]      # por qualidade, do leve ao máximo
var rel: Relevo
var camadas: Array[Camada] = []
var _pisado := PackedVector4Array()


## Liga a grama e pinta o chão embaixo dela. Precisa do mapa pronto (Relevo.plantar).
func montar(m: Mundo) -> void:
	rel = m.relevo
	var p := m.pico
	if rel.verde_tex == null or m.mar.aberto:
		return
	var t: Dictionary = p.get("terra", {})
	var farto := float((p.get("flora", {"capim": 0.8}) as Dictionary).get("capim", 0.8))
	var mapa := {"verde_t": rel.verde_tex, "verde_a": rel.area, "estrada_r": rel.estrada_r, "costa_tex": m.mar.mat.get_shader_parameter("costa_tex"), "x0": m.mar.x0, "dx": m.mar.dx,
		"capim": Mar._v3(t.get("capim", [0.16, 0.17, 0.06])), "capim_farto": farto}
	for c: ShaderMaterial in [rel.mat, m.fundo_mat, m.areia.mat]:
		if c != null:
			for k: String in mapa:
				c.set_shader_parameter(k, mapa[k])
	if farto <= 0.0:
		return
	var q := float(fartura[clampi(int(Perfil.d.get("qualidade", 2)), 0, 3)])
	var ve := float(p.get("vento", 3.0))
	for i in CAMADAS.size():
		var d: Array = CAMADAS[i]
		var c := Camada.new()
		c.lado = d[0]; c.n = d[1]
		c.mat = ShaderMaterial.new()
		c.mat.shader = load("res://assets/shaders/grama.gdshader")
		for k: String in mapa:
			c.mat.set_shader_parameter(k, mapa[k])
		c.mat.set_shader_parameter("ruido", Texturas.mar("ruido"))
		c.mat.set_shader_parameter("linha_alta", m.mar.linha_alta)
		c.mat.set_shader_parameter("areia_num", m.fundo_mat.get_shader_parameter("areia_num"))
		c.mat.set_shader_parameter("alt_t", rel.alt_tex)
		c.mat.set_shader_parameter("alt_a", rel.grade())
		c.mat.set_shader_parameter("alcance", d[2]); c.mat.set_shader_parameter("largo", float(d[7]) / sqrt(minf(q, 1.0)))
		c.mat.set_shader_parameter("vento", clampf(0.22 + absf(ve) * 0.055, 0.2, 0.9))
		c.mat.set_shader_parameter("vento_d", Vector2(1.4, -signf(ve) * maxf(absf(ve), 1.0)).normalized())
		c.mat.set_shader_parameter("altura_max", 0.52)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _moita(int(d[5]), int(d[6]), float(d[4]), 40 + i)
		var total := int(c.lado * c.lado * float(d[3]) * q)
		mm.instance_count = total
		var r := RandomNumberGenerator.new(); r.seed = 77 + i
		var w := ceili(sqrt(float(total)))
		for k in total:
			# grade sacudida: cobre por igual sem fazer fileira
			var x := ((k % w) + r.randf()) / w - 0.5; var z := ((k / w) + r.randf()) / ceilf(float(total) / w) - 0.5
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, r.randf() * TAU), Vector3(x * c.lado, 0, z * c.lado)))
		for k in c.n * c.n:
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = c.mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			add_child(mi)
			c.nos.append(mi)
			c.onde.append(Vector2i(1 << 20, 0))
		camadas.append(c)


## Moita: cada lâmina guarda onde nasce (UV2), o rumo e a curva (COLOR). O sombreador dá a forma.
static func _moita(laminas: int, gomos: int, raio: float, sem: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = sem
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var u2 := PackedVector2Array(); var co := PackedColorArray(); var idx := PackedInt32Array()
	for i in laminas:
		var a := r.randf() * TAU; var d := sqrt(r.randf()) * raio
		var pe := Vector2(cos(a), sin(a)) * d
		var cor := Color(r.randf(), r.randf(), r.randf(), 1.0)
		var b := v.size()
		for g in gomos + 1:
			var t := float(g) / gomos
			for s: float in ([-1.0, 1.0] if g < gomos else [0.0]):
				v.append(Vector3(pe.x, t, pe.y)); uv.append(Vector2(s, t)); u2.append(pe); co.append(cor)
		for g in gomos:
			var k := b + g * 2
			idx.append_array([k, k + 1, k + 2] if g == gomos - 1 else [k, k + 1, k + 2, k + 1, k + 3, k + 2])
	var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_TEX_UV] = uv; ar[Mesh.ARRAY_TEX_UV2] = u2; ar[Mesh.ARRAY_COLOR] = co; ar[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return m


## Leva os ladrilhos para perto de quem olha. Só mexe nos que trocaram de lugar.
func seguir(p: Vector3) -> void:
	for c in camadas:
		var ci := Vector2i(floori(p.x / c.lado), floori(p.z / c.lado))
		var meio := c.n / 2
		for k in c.nos.size():
			# cada nó cuida sempre das mesmas casas (módulo n): andar troca só uma fileira
			var ix := ci.x - meio + posmod((k % c.n) - (ci.x - meio), c.n)
			var iz := ci.y - meio + posmod((k / c.n) - (ci.y - meio), c.n)
			var o := Vector2i(ix, iz)
			if c.onde[k] != o:
				c.onde[k] = o
				_assenta(c.nos[k], o, c.lado)


func _assenta(mi: MultiMeshInstance3D, o: Vector2i, lado: float) -> void:
	var x := (o.x + 0.5) * lado; var z := (o.y + 0.5) * lado
	var lo := 1e9; var hi := -1e9
	for i in 5:
		for j in 5:
			var y := maxf(rel.pisa(x + (i - 2) * lado * 0.25, z + (j - 2) * lado * 0.25), 0.0)
			lo = minf(lo, y); hi = maxf(hi, y)
	mi.visible = rel.verde_perto(x, z, lado * 0.5)
	mi.position = Vector3(x, lo, z)
	mi.custom_aabb = AABB(Vector3(-lado * 0.5 - 0.6, -1.0, -lado * 0.5 - 0.6), Vector3(lado + 1.2, hi - lo + 3.4, lado + 1.2))


## Quem amassa a grama neste quadro: Vector4(x, z, raio, força). No máximo seis.
func pisar(quem: PackedVector4Array) -> void:
	quem.resize(6)
	if quem == _pisado:
		return
	_pisado = quem
	for c in camadas:
		c.mat.set_shader_parameter("pisado", quem)


func molhar(q: float) -> void:
	for c in camadas:
		c.mat.set_shader_parameter("chuva", q)
