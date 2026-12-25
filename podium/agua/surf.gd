class_name AguaSurf
extends Node3D
## O mar do surfe pronto para usar: ondas, respingo e fundo de um pico, com a luz de quem recebe.
##
##   var s := AguaSurf.novo(self, "teahupoo", {"sol": sol, "altura": 2.4})
##   s.seguir(surfista.global_position)       # todo quadro: a malha fina e o respingo ficam em volta dele
##   var o := s.proxima()                      # próxima onda de série que ainda vai quebrar
##   var p := s.lugar(o, x, 140.0)             # ponto, chão da prancha e velocidade da água na parede
##
## Eixos: X ao longo da praia, +Z para a areia, Y para cima. s.mar.lado = +1 a onda corre para +X.

var pico := {}
var mar: AguaMar
var spray: AguaSpray
var fundo: MeshInstance3D
var fundo_mat: ShaderMaterial
var sol: DirectionalLight3D = null
var ceu := Color(0.42, 0.55, 0.72)
var forca_sol := 0.385
var sozinho := true                 ## false: quem usa chama avancar(dt)


static func ler_pico(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://agua/picos/%s.json" % id))


## `o`: sol, ceu, altura (m), periodo (s), vento (m/s, positivo = terral), mare (m), semente, respingo (0..1).
static func novo(pai: Node3D, id: String, o := {}) -> AguaSurf:
	var a := AguaSurf.new()
	a.sol = o.get("sol")
	a.ceu = o.get("ceu", a.ceu)
	pai.add_child(a)
	a._monta(ler_pico(id), o)
	return a


func _monta(p: Dictionary, o: Dictionary) -> void:
	pico = p
	mar = AguaMar.new()
	add_child(mar)
	mar.montar(p, o)
	spray = AguaSpray.new()
	mar.add_child(spray)
	spray.montar(mar, float(o.get("respingo", 1.0)))
	_fundo()
	luz()


func _process(dt: float) -> void:
	if sozinho:
		avancar(dt)


func avancar(dt: float) -> void:
	mar.avancar(dt)
	fundo_mat.set_shader_parameter("t_mar", mar.t)


func seguir(p: Vector3) -> void:
	mar.foco = p


## Copia direção e cor da luz. Chamar de novo se a luz mudar.
func luz() -> void:
	var dir := Vector3(0.3, 0.6, -0.5).normalized()
	var cor := Color(1, 1, 1)
	if sol != null:
		dir = Mount.world(sol).basis.z
		cor = sol.light_color.srgb_to_linear() * sol.light_energy * forca_sol
	mar.mat.set_shader_parameter("sol_dir", dir)
	mar.mat.set_shader_parameter("sol_cor", Vector3(cor.r, cor.g, cor.b))
	mar.mat.set_shader_parameter("ceu_cor", Vector3(ceu.r, ceu.g, ceu.b))
	fundo_mat.set_shader_parameter("sol_dir", dir)


# ------------------------------------------------------------------ onda e prancha

## Próxima onda que ainda não quebrou no pico. `serie` = só as grandes.
func proxima(serie := true) -> AguaMar.Onda:
	for o in mar.ondas:
		if (o.serie or not serie) and mar.t < o.chegada - 1.0:
			return o
	return null


## Onde a onda `o` está quebrando agora: x em que o lábio toca a água (o surfista anda à frente dele).
func x_da_quebra(o: AguaMar.Onda) -> float:
	var x := 0.0
	while absf(x) < 220.0:
		if mar.estado(o, x).p < 1.0:
			return x
		x += mar.lado
	return x


## Lugar na parede da onda. `coluna`: 88 = crista, ~140 = meio da parede, 200 = cavado.
## Devolve {pos, normal, agua (velocidade), fase, altura}. fase < 0 armando, 0..1 lábio caindo, 1..2 tubo, > 2 espuma.
func lugar(o: AguaMar.Onda, x: float, coluna: float) -> Dictionary:
	var e := mar.estado(o, x)
	var p := mar.ponto(o, x, coluna, e)
	var tc := mar.ponto(o, x, minf(coluna + 1.5, 223.0), e) - mar.ponto(o, x, maxf(coluna - 1.5, 0.0), e)
	var tx := mar.ponto(o, x + 0.3, coluna) - p
	var n := tc.cross(tx).normalized()
	return {"pos": p, "normal": n, "agua": mar.vel_agua(o, x, coluna, e), "fase": e.p, "altura": e.H * e.A}


# ------------------------------------------------------------------ fundo

func _fundo() -> void:
	fundo_mat = ShaderMaterial.new()
	fundo_mat.shader = load("res://agua/shaders/fundo.gdshader")
	var tx := {"areia_cor": "sand_03_diff_2k", "areia_nor": "sand_03_nor_gl_2k", "areia_arm": "sand_03_arm_2k", "molhada_cor": "damp_beach_sand_02_diff_2k", "molhada_nor": "damp_beach_sand_02_nor_gl_2k"}
	for k: String in tx:
		fundo_mat.set_shader_parameter(k, AguaTexturas.de("res://agua/dados/%s.jpg.bin" % tx[k]))
	fundo_mat.set_shader_parameter("pisada", AguaTexturas.de("res://agua/dados/pisada.png.bin"))
	fundo_mat.set_shader_parameter("ruido", AguaTexturas.mar("ruido"))
	fundo_mat.set_shader_parameter("espuma", AguaTexturas.mar("espuma"))
	fundo_mat.set_shader_parameter("costa_tex", mar.mat.get_shader_parameter("costa_tex"))
	fundo_mat.set_shader_parameter("x0", mar.x0)
	fundo_mat.set_shader_parameter("dx", mar.dx)
	fundo_mat.set_shader_parameter("coral", float(pico.get("coral", 0.0)))
	fundo_mat.set_shader_parameter("tinta", AguaMar._v3(pico.get("areia_tinta", [1, 1, 1])))
	var seca := (4.5 + mar.altura * 0.5) / 16.0       # até onde a areia fica úmida, em metros / 16
	fundo_mat.set_shader_parameter("molha_tex", ImageTexture.create_from_image(Image.create_from_data(1, 1, false, Image.FORMAT_RGF, PackedFloat32Array([seca, 0.06]).to_byte_array())))
	var xs := PackedFloat32Array([-1400.0, -700.0, -400.0])
	var x := -float(AguaMar.N) * mar.dx * 0.5
	while x <= AguaMar.N * mar.dx * 0.5:
		if x > -400.0 or mar.dx > 1.0:
			xs.append(x)
		x += 4.0
	xs.append(xs[xs.size() - 1] + 200.0); xs.append(xs[xs.size() - 1] + 700.0)
	var rs := PackedFloat32Array()          # distância à linha d'água
	var r := -420.0
	while r < (420.0 if mar.aberto else 70.0):
		rs.append(r)
		r += (12.0 if r > 70.0 else 3.0) if mar.aberto or r < -14.0 or r > 26.0 else 1.0
	var nx := xs.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zr in rs:
		for xx in xs:
			var z := mar.praia_z(xx) + zr
			st.add_vertex(Vector3(xx, mar.chao(xx, z), z))
	for j in rs.size() - 1:
		for i in nx - 1:
			var q := j * nx + i
			for k: int in [q, q + 1, q + nx, q + 1, q + nx + 1, q + nx]:
				st.add_index(k)
	st.generate_normals()
	fundo = MeshInstance3D.new()
	fundo.mesh = st.commit()
	fundo.material_override = fundo_mat
	add_child(fundo)
