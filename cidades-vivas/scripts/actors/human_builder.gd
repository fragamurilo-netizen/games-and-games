class_name HumanBuilder
extends RefCounted
## Gera o corpo de uma pessoa: malha lisa com esqueleto de 60 ossos, a partir da aparência
## (altura, idade, sexo, corpo e rosto da `Anatomy`, pele, cabelo, barba e roupa).
## A pele do corpo inteiro vem da malha MakeHuman HM08. Um molde subdividido orienta
## as medidas da pessoa e o caimento das roupas. Olhos, cabelo e acessórios são do jogo.
## Convenção: pés em y = 0, de frente para +Z, esquerda da pessoa = +X.

const Bn = preload("res://scripts/actors/body/bones.gd")
const Rig = preload("res://scripts/actors/body/rig.gd")
const Cage = preload("res://scripts/actors/body/body_cage.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")
const HM08 = preload("res://scripts/actors/body/hm08_skin.gd")
const Head = preload("res://scripts/actors/body/head_mesh.gd")
const Hair = preload("res://scripts/actors/body/hair_mesh.gd")
const Wear = preload("res://scripts/actors/body/wear.gd")
const Hand = preload("res://scripts/actors/body/hand_mesh.gd")
const Foot = preload("res://scripts/actors/body/foot_mesh.gd")
const Parts = preload("res://scripts/actors/body/hm08_parts.gd")

const RAIZ := Bn.RAIZ
const COLUNA := Bn.COLUNA
const PEITO := Bn.PEITO
const PESCOCO := Bn.PESCOCO
const CABECA := Bn.CABECA
const OMBRO_E := Bn.OMBRO_E
const BRACO_E := Bn.BRACO_E
const ANTEBRACO_E := Bn.ANTEBRACO_E
const MAO_E := Bn.MAO_E
const OMBRO_D := Bn.OMBRO_D
const BRACO_D := Bn.BRACO_D
const ANTEBRACO_D := Bn.ANTEBRACO_D
const MAO_D := Bn.MAO_D
const COXA_E := Bn.COXA_E
const CANELA_E := Bn.CANELA_E
const PE_E := Bn.PE_E
const COXA_D := Bn.COXA_D
const CANELA_D := Bn.CANELA_D
const PE_D := Bn.PE_D
const BONE_NAMES := Bn.NAMES
const BONE_PARENT := Bn.PARENTS

# materiais (UV.x no shader de personagem)
const M_SKIN := 0
const M_KNIT := 1
const M_DENIM := 2
const M_LEATHER := 3
const M_HAIR := 4
const M_EYE := 5
const M_METAL := 6
const M_CLOTH := 7

const RING := 16
## Camada de desenho dos corpos (11): o sangue do chão não pinta quem está em pé, e o ferimento
## (decalque preso ao osso) só pinta o corpo.
const BODY_LAYER := 1 << 10

static var _mat: ShaderMaterial
static var _mat_wear: ShaderMaterial
static var _warm := false


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/shaders/character.gdshader")
		_textures(_mat)
	return _mat


const TEXTURES := ["pele", "malha", "jeans", "tecido", "moletom", "couro", "cabelo", "cachos", "olho", "pelos"]
## Pele do MakeHuman preparada por tools/content/makehuman_pele.py: corpo inteiro e recorte da cabeça.
const SKIN_SETS := ["corpo", "rosto"]
const SKIN_LAYERS := 8
static var _tex_cache: Dictionary = {}


## Texturas de detalhe da gente (assets/textures/gente, geradas por tools/content/texturas_gente.py),
## com mipmaps montados aqui: o PNG importado vem sem eles e de longe o relevo fino viraria chiado.
static func _textures(m: ShaderMaterial) -> void:
	if _tex_cache.is_empty():
		for n: String in TEXTURES:
			var path := "res://assets/textures/gente/%s.png" % n
			if not ResourceLoader.exists(path):
				continue
			var t: Texture2D = load(path)
			var img: Image = t.get_image() if t != null else null
			if img == null or img.is_empty():
				continue
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			img.generate_mipmaps()
			_tex_cache[n] = ImageTexture.create_from_image(img)
	if _tex_cache.size() < TEXTURES.size():
		return
	for n: String in TEXTURES:
		m.set_shader_parameter("tex_" + n, _tex_cache[n])
	for n: String in SKIN_SETS:
		if not _tex_cache.has(n):
			var set := _texture_array("res://assets/textures/gente/pele/%s_%%d.jpg" % n, SKIN_LAYERS)
			if set == null:
				return
			_tex_cache[n] = set
		m.set_shader_parameter("tex_pele_" + n, _tex_cache[n])
	if not _tex_cache.has("fios"):
		var strands := _texture_array("res://assets/textures/gente/fios/fios_%d.png", int(Parts.PARTS.get_meta("layers")), Image.FORMAT_LA8)
		if strands == null:
			return
		_tex_cache["fios"] = strands
	m.set_shader_parameter("tex_fios", _tex_cache["fios"])
	m.set_shader_parameter("brow_layer", float(Parts.PARTS.get_meta("brow_layer")))
	m.set_shader_parameter("lash_layer", float(Parts.PARTS.get_meta("lash_layer")))
	m.set_shader_parameter("use_tex", true)


## Junta os arquivos numerados de `pattern` num vetor de texturas com mipmaps.
static func _texture_array(pattern: String, count: int, format := Image.FORMAT_RGBA8) -> Texture2DArray:
	var images: Array[Image] = []
	for k in count:
		var path := pattern % k
		if not ResourceLoader.exists(path):
			return null
		var img: Image = (load(path) as Texture2D).get_image()
		if img == null or img.is_empty():
			return null
		if img.is_compressed():
			img.decompress()
		img.convert(format)
		img.generate_mipmaps()
		images.append(img)
	var out := Texture2DArray.new()
	if out.create_from_images(images) != OK:
		return null
	return out


## Material das peças por cima do corpo (roupa, cabelo, calçado): o mesmo shader, dupla face.
static func material_wear() -> ShaderMaterial:
	if _mat_wear == null:
		_mat_wear = ShaderMaterial.new()
		_mat_wear.shader = load("res://assets/shaders/character_wear.gdshader")
		_textures(_mat_wear)
	return _mat_wear


## Prepara o que é igual para todo mundo (topologia do corpo, material). Chame na thread principal
## antes de montar corpos em outras threads.
static func warm_up() -> void:
	if _warm:
		return
	_warm = true
	material()
	material_wear()
	Cage.topo()


# ------------------------------------------------------------------ montagem em segundo plano

## Um corpo sendo montado fora da thread principal. `done()` diz se já acabou; `take()` devolve
## {mesh, skeleton, j} pronto para `assemble` (a malha e o esqueleto nascem na thread principal).
class BuildJob extends RefCounted:
	var looks: Dictionary
	var tag: Variant = null
	var _arrays: Dictionary = {}
	var _task := -1

	func _run() -> void:
		_arrays = HumanBuilder.build_arrays(looks)

	func done() -> bool:
		return _task < 0 or WorkerThreadPool.is_task_completed(_task)

	func take() -> Dictionary:
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
		return HumanBuilder.finish(_arrays)

	## Espera a tarefa e joga o resultado fora (a pessoa saiu de perto antes de ficar pronto).
	func drop() -> void:
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
		_arrays = {}


## Começa a montar o corpo de `p` em outra thread (a aparência é copiada). `tag` volta no job.
static func start(p: Dictionary, tag: Variant = null) -> BuildJob:
	warm_up()
	var job := BuildJob.new()
	job.looks = p.duplicate(true)
	job.tag = tag
	job._task = WorkerThreadPool.add_task(job._run, false, "corpo de morador")
	return job


# ------------------------------------------------------------------ proporções e esqueleto

static func proportions(p: Dictionary) -> Dictionary:
	return Rig.proportions(p)


static func joint_positions(j: Dictionary) -> Array:
	return Rig.joint_positions(j)


## Posição de descanso (no corpo) de todos os 60 ossos.
static func all_joints(j: Dictionary) -> Array:
	var g := Rig.joint_positions(j)
	g.resize(Bn.TOTAL)
	var H: float = j["H"]
	for i in range(Bn.MAIN, Bn.TOTAL):
		var par: int = Bn.PARENTS[i]
		g[i] = g[par] if g[par] != null else Vector3.ZERO
	var lm := Head.landmarks(j)
	g[Bn.MANDIBULA] = lm["mandibula"]
	for s: int in [1, -1]:
		var e: Vector3 = lm["olho_%d" % s]
		g[Bn.OLHO_E if s == 1 else Bn.OLHO_D] = e
		g[Bn.PALPEBRA_E if s == 1 else Bn.PALPEBRA_D] = e
		g[Bn.SOBRANCELHA_E if s == 1 else Bn.SOBRANCELHA_D] = lm["sobrancelha_%d" % s]
		g[Bn.BOCA_E if s == 1 else Bn.BOCA_D] = lm["boca_%d" % s]
		var pe: Vector3 = g[Bn.PE_E if s == 1 else Bn.PE_D]
		g[Bn.DEDOS_PE_E if s == 1 else Bn.DEDOS_PE_D] = Foot.toe_joint(j, g, s)
		var fj: Array = Hand.joints(j, g, s)["f"]
		for f in 5:
			var fp: Array = (fj[f] as Dictionary)["p"]
			for sg in 3:
				g[Bn.finger(s, f, sg)] = fp[sg]
	return g


static func make_skeleton(j: Dictionary, joints: Array = []) -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "esqueleto"
	var gp := all_joints(j) if joints.is_empty() else joints
	for i in Bn.TOTAL:
		sk.add_bone(Bn.NAMES[i])
		var par: int = Bn.PARENTS[i]
		if par >= 0:
			sk.set_bone_parent(i, par)
		var base: Vector3 = gp[par] if par >= 0 else Vector3.ZERO
		var rest := Transform3D(Basis.IDENTITY, gp[i] - base)
		sk.set_bone_rest(i, rest)
		sk.set_bone_pose(i, rest)
	return sk


# ------------------------------------------------------------------ montagem

static func build(p: Dictionary) -> Dictionary:
	## {mesh: ArrayMesh, skeleton: Skeleton3D, j: proporções}
	return finish(build_arrays(p))


## Malha e esqueleto a partir dos vetores (thread principal).
static func finish(r: Dictionary) -> Dictionary:
	var mesh := ArrayMesh.new()
	var k := 0
	for sf: Dictionary in r["surfaces"]:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sf["arrays"], [], sf["lods"], MO.FORMAT)
		mesh.surface_set_material(k, material_wear() if sf["wear"] else material())
		k += 1
	return {"mesh": mesh, "skeleton": make_skeleton(r["j"], r.get("joints", [])), "j": r["j"], "face": r.get("face", {})}


## Só os vetores (pode rodar fora da thread principal). A pele visível e os olhos ficam
## numa superfície. Roupa, calçado, cabelo e chapéu saem em outra, de dupla face.
static func build_arrays(p: Dictionary) -> Dictionary:
	var j := proportions(p)
	var g := Rig.joint_positions(j)
	var look := _look(p, j)
	var fit_d := _outfit(p, j, look)
	var T := Cage.topo()
	var nv2: int = T["nv2"]
	var H: float = j["H"]
	var ob := MO.new()
	var ow := MO.new()
	# --- molde de ajuste das peças e da pele
	var Vn := Cage.positions(j, g, {"sutia": fit_d["bra"]})
	# O molde não é desenhado. Seus pesos, ossos e normais seriam descartados
	# na troca pela HM08. Conserva só os canais de controle da pele e da roupa.
	ob.verts = Vn.duplicate()
	ob.cols.resize(nv2)
	ob.cols.fill(look.skin)
	ob.uvs.resize(nv2)
	ob.lay_top.resize(nv2 * 4)
	ob.lay_top.fill(-1.0)
	ob.lay_bot = ob.lay_top.duplicate()
	var uvk: PackedFloat32Array = T["uvk"]
	var coords := PackedVector2Array()
	coords.resize(nv2)
	for i in nv2:
		coords[i] = Vector2(uvk[i] * H, -Vn[i].y)
	ob.uv2s = coords
	_tight_layers(ob, j, look, fit_d, Vn)
	# --- roupa: cascas na superfície vestida
	var hidden := PackedByteArray()
	hidden.resize(nv2)
	var top: Dictionary = fit_d["top"]
	var bottom: Dictionary = fit_d["bottom"]
	if not top.is_empty() or not bottom.is_empty():
		var worn := Cage.surface(j, g, Wear.fit_of(top, bottom, fit_d["bra"]))
		var Vc: PackedVector3Array = worn["pos"]
		var Nc: PackedVector3Array = worn["nrm"]
		var d_top := PackedFloat32Array()
		var d_bot := PackedFloat32Array()
		var skirt_b: Dictionary = bottom.get("saia", {})
		if not top.is_empty():
			d_top = Wear.cover_top(top, j, Vc)
		if not bottom.is_empty() and skirt_b.is_empty():
			d_bot = Wear.cover_bottom(bottom, j)
		var tucked: bool = top.get("para_dentro", false) and not bottom.is_empty()
		var both := d_top.size() > 0 and d_bot.size() > 0
		var lift_top := PackedFloat32Array()
		var lift_bot := PackedFloat32Array()
		if both:
			# onde as duas se cruzam uma passa por cima; a de baixo acaba um pouco para dentro
			lift_top.resize(nv2)
			lift_bot.resize(nv2)
			var over := 0.0045 * H
			for i: int in (T["v_torso"] as PackedInt32Array):
				var a := d_top[i]
				var b := d_bot[i]
				if a > -Wear.MARGIN and b > -Wear.MARGIN:
					if tucked:
						lift_bot[i] = over * smoothstep(-Wear.MARGIN, 0.01, a)
						d_top[i] = minf(a, 0.035 - b)
					else:
						lift_top[i] = over * smoothstep(-Wear.MARGIN, 0.01, b)
						d_bot[i] = minf(b, 0.05 - a)
		if d_top.size() > 0:
			Wear.shell(ow, j, Vc, Nc, d_top, lift_top, look["top_style"], top)
			Wear.mark_hidden(hidden, d_top)
			if top.get("colarinho", false):
				Wear.collar(ow, j, Vc, Nc, (look["top_style"] as Dictionary)["col"], look["top_mat"], top.get("gola", "") == "polo")
			if int(top.get("botoes", 0)) > 0:
				Wear.buttons(ow, j, Vc, Nc, int(top["botoes"]), float(top.get("barra", 1.5)), (look["top_style"]["col"] as Color).lerp(Color(0.92, 0.92, 0.9), 0.75))
		if d_bot.size() > 0:
			Wear.shell(ow, j, Vc, Nc, d_bot, lift_bot, look["bottom_style"], bottom)
			Wear.mark_hidden(hidden, d_bot)
		if not skirt_b.is_empty():
			Wear.skirt(ow, j, g, Vc, float(bottom.get("cos", 2.35)), float(skirt_b.get("ate", 3.6)), float(skirt_b.get("roda", 0.1)), look["bottom_style"], hidden)
		var skirt_t: Dictionary = top.get("saia", {})
		if not skirt_t.is_empty():
			Wear.skirt(ow, j, g, Vc, float(top.get("barra", 1.0)) + 0.75, float(skirt_t.get("ate", 3.6)), float(skirt_t.get("roda", 0.2)), look["top_style"], hidden)
		if look["cinto"] and not bottom.is_empty():
			Wear.belt(ow, j, Vc, Nc, float(bottom.get("cos", 1.85)), Color(0.07, 0.06, 0.055), look["coldre"])
	# --- molde da cabeça e peças externas. Só a HM08 gera triângulos da pele.
	var head := Head.build(ob, j, look, Cage.row(Cage.FAM_T, 0, 12.0), Vn, true)
	# Cabelo: os cortes do acervo entram depois da pele, presos a ela. Os demais são do jogo.
	var hair_piece := Parts.hair_for(look["hair_style"], look["textura"], (look["details"] as Vector4).x)
	if hair_piece.is_empty():
		Hair.build(ow, head, j, look, Vn)
	_hat(ow, j, look)
	_glasses(ow, j, look)
	look["shoe"] = fit_d["shoe"]
	for s: int in [1, -1]:
		Foot.build(ob, ow, j, look, g, s, Cage.row(Cage.FAM_L, s, 8.0), true)
	var joints := all_joints(j)
	ob = HM08.build(ob, j, look, head, joints, hidden, ow)
	var hh: float = j["head_h"]
	var center := head_center(j)
	# Dentes e língua, para a boca que abre ao falar.
	Parts.add_solid(ob, "dentes", ob.verts, hh / 0.2244, Parts.M_TOOTH)
	Parts.add_solid(ob, "lingua", ob.verts, hh / 0.2244, Parts.M_TOOTH)
	if not hair_piece.is_empty():
		var press := INF if look["hat"] == "" else center.y + 0.1 * hh
		var grown := clampf(float(look["hair_growth_mm"]), 0.0, 85.0) * 0.001
		Parts.add(ow, hair_piece["name"], ob.verts, H / 1.7, hh / 0.2244, look["hair"], center, hair_piece["volume"], press,
				0.0, grown, hair_piece.get("hang", 0.0), hair_piece.get("fall", 0.0), look["gray"])
		if hair_piece.get("bun", false) and look["hat"] == "":
			Hair.bun(ow, head["q"], look["hair"], look["textura"], grown / hh)
	ow.normals_from_tris()
	var surfaces: Array = [{"arrays": ob.to_arrays(), "lods": _lods(ob, H), "wear": false}]
	if ow.verts.size() > 0:
		surfaces.append({"arrays": ow.to_arrays(), "lods": _lods(ow, H), "wear": true})
	return {"surfaces": surfaces, "j": j, "joints": joints, "face": head.get("face", {})}


## Níveis de detalhe de uma superfície. O motor só aceita nível menor que a malha cheia e com
## algum triângulo: pessoa sem roupa e sem cabelo fica só com os cílios, iguais em todos.
static func _lods(o: MO, H: float) -> Dictionary:
	var out := {}
	if o.lod1.size() > 0 and o.lod1.size() < o.idx.size():
		out[0.012 * H] = o.lod1
	if o.lod2.size() > 0 and o.lod2.size() < o.idx.size():
		out[0.03 * H] = o.lod2
	return out


static func instantiate(p: Dictionary) -> Node3D:
	## Nó pronto: Node3D > esqueleto > malha com pele (skin) ligada.
	return assemble(build(p))


static func assemble(r: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "corpo"
	var sk: Skeleton3D = r["skeleton"]
	root.add_child(sk)
	var mi := MeshInstance3D.new()
	mi.name = "malha"
	mi.mesh = r["mesh"]
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = sk.create_skin_from_rest_transforms()
	mi.layers = BODY_LAYER
	var face: Dictionary = r.get("face", {})
	for k: String in face:
		mi.set_instance_shader_parameter(k, face[k])
	root.set_meta("j", r["j"])
	return root


# ------------------------------------------------------------------ roupa e cores

## Pelos do corpo, de 0 (liso) a 7 (peludo): só adultos. Homem vai do pouco ao muito; a
## maioria das mulheres se depila e fica entre nada e uma penugem. `pelos` na ficha (0 a 1)
## manda no valor.
static func _fur_level(p: Dictionary, j: Dictionary, seed: int) -> int:
	if float(j["age"]) < 18.0:
		return 0
	if p.has("pelos"):
		return clampi(roundi(float(p["pelos"]) * 7.0), 0, 7)
	var pick := float(absi(hash([seed, 104729])) % 1000) / 999.0
	if j["fem"] > 0.5:
		return 0 if pick < 0.7 else 1
	return clampi(roundi(lerpf(1.0, 7.0, pick * pick * (3.0 - 2.0 * pick))), 1, 7)


## Parte dos fios que já embranqueceu (0 a 1). Cada pessoa começa numa idade própria, entre
## os 30 e os 55, e leva uns 28 anos até a cabeça quase toda branca, devagar no começo. Cabelo que já é cinza ou
## branco na cor não ganha fios por cima; `grisalho` na ficha manda no valor.
static func _gray_of(p: Dictionary, hair: Color, seed: int) -> float:
	if p.has("grisalho"):
		return clampf(float(p["grisalho"]), 0.0, 1.0)
	if hair.s < 0.14 and hair.get_luminance() > 0.5:
		return 0.0
	var onset := 30.0 + 25.0 * float(absi(hash([seed, 7919])) % 1000) / 999.0
	return minf(pow(clampf((float(p.get("idade", 30)) - onset) / 28.0, 0.0, 1.0), 1.5), 0.92)


static func _look(p: Dictionary, j: Dictionary) -> Dictionary:
	var skin := _c(p.get("pele", "#d9a582"))
	var hair := _c(p.get("cabelo_cor", "#2b1d15"))
	# A semente dos detalhes pertence ao rosto. O uniforme e a roupa de
	# passeio da mesma pessoa recebem a mesma distribuição de sinais.
	var mark := str(p.get("marca", ""))
	var features: Dictionary = j.f
	var seed := hash([features.testa, features.orelhas, features.queixo, features.nariz_ponte])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var freckles := 0.79 if mark == "sardas" else maxf(0.0, rng.randf() - 0.8) * 2.8
	var mark_id := 1 if rng.randf() < 0.19 else 0
	match mark:
		"nenhuma": mark_id = 0
		"pinta": mark_id = 1
		"cicatriz": mark_id = 2
		"covinhas": mark_id = 3
		"acne": mark_id = 4
		"falha": mark_id = 5
	var shadow := 0.88 if mark in ["cansado", "olheiras"] else rng.randf_range(0.05, 0.47)
	shadow = clampf(float(p.get("olheiras", shadow)), 0.0, 1.0)
	var lk := {
		"gray": _gray_of(p, hair, seed),
		"makeup": clampf(float(p.get("maquiagem", 0.0)), 0.0, 1.0),
		"hair_growth_mm": float(p.get("crescimento_mm", 0.0)), "beard_mm": float(p.get("barba_mm", -1.0)),
		"freckles": clampf(float(p.get("sardas", freckles)), 0.0, 1.0), "frame_color": p.get("cor_oculos", ""),
		"details": Vector4(rng.randf(), rng.randf(), float(mark_id), shadow),
		"skin": skin, "hair": hair, "hair_style": p.get("cabelo", "curto"), "beard": p.get("barba", "nenhuma"),
		"shoe_col": _c(p.get("cor_calcado", "#1c1c1c")), "hat": p.get("chapeu", ""), "glasses": _glasses_of(p), "cinto": p.get("cinto", false),
		"coldre": p.get("coldre", p.get("blusa", "") == "farda"), "chinelo": p.get("chinelo", false), "fem": j["fem"] > 0.5,
		"lips": skin.darkened(0.25).lerp(Color(0.55, 0.2, 0.2), 0.3 + 0.25 * j["fem"]),
		"eye_col": _c((j["f"] as Dictionary).get("olhos_cor", "#5a3a22")), "textura": j["textura"],
	}
	# Textura de pele: tom claro ou escuro, mulher ou homem (crianças usam a mais lisa),
	# mistura com a pele idosa pela idade. Menores de idade levam a marca que tira o
	# detalhe anatômico do tronco no shader.
	var age: float = j["age"]
	lk["brow"] = float(features.get("sobrancelha_grossa", 0.0)) + (0.3 if j["mdev"] > 0.5 else -0.15) - 0.5 * float(j["kid"])
	lk["skin_layer"] = (2.0 if skin.get_luminance() < 0.44 else 0.0) + (0.0 if j["fem"] > 0.5 or age < 13.0 else 1.0)
	lk["skin_mode"] = 1.0 + 0.99 * smoothstep(27.0, 74.0, age) + (2.0 if age < 18.0 else 0.0)
	lk["fur_level"] = _fur_level(p, j, seed)
	if p.has("desvio_nariz") or p.has("desvio_queixo") or p.has("desvio_boca"):
		lk["assimetria"] = Vector3(p.get("desvio_nariz", 0.0), p.get("desvio_queixo", 0.0), p.get("desvio_boca", 0.0)).clampf(-1.0, 1.0)
	if p.get("heterocromia", false):
		lk["olho_direito"] = _c(p.get("olho_direito", lk.eye_col))
	# compatibilidade com as peças antigas
	var H: float = j["H"]
	lk["pants_top"] = float(j["hip"]) + 0.018 * H
	return lk


static func _c(v: Variant) -> Color:
	if v is Color:
		return v
	return Color.html(str(v))


## Estampa de uma peça: "listras" ou {"tipo": "xadrez", "cor2": "#fff", "escala": 1.0}.
static func _style(col: Color, mat: int, pat: Variant) -> Dictionary:
	var st := {"col": col, "col2": col.lightened(0.5) if col.get_luminance() < 0.5 else col.darkened(0.45), "mat": mat, "pattern": 0, "scale": 1.0}
	if pat is String:
		st["pattern"] = int(Wear.PATTERN.get(pat, 0))
	elif pat is Dictionary:
		var d: Dictionary = pat
		st["pattern"] = int(Wear.PATTERN.get(str(d.get("tipo", "liso")), 0))
		if d.has("cor2"):
			st["col2"] = _c(d["cor2"])
		st["scale"] = float(d.get("escala", 1.0))
	return st


## O que a pessoa veste, já com as fichas do catálogo: peça de cima, de baixo, peças justas
## (roupa de baixo, banho) e calçado. Menor de 18 anos sempre tem a roupa de baixo de menor por
## baixo de tudo (e não tira); adulto pode não ter nenhuma.
static func _outfit(p: Dictionary, j: Dictionary, lk: Dictionary) -> Dictionary:
	var top_id: String = p.get("blusa", "camiseta")
	var bot_id: String = p.get("calca", "calca_jeans")
	var top: Dictionary = {} if top_id == "nenhuma" else Wear.piece(top_id)
	var bottom: Dictionary = {} if bot_id == "nenhuma" else Wear.piece(bot_id)
	if top.is_empty() and top_id != "nenhuma":
		top = Wear.piece("camiseta")
	if bottom.is_empty() and bot_id != "nenhuma":
		bottom = Wear.piece("calca_jeans")
	if not top.is_empty() and top.get("para_dentro", false) and not bottom.is_empty():
		top = top.duplicate()
		top["barra"] = minf(float(top.get("barra", 1.75)), float(bottom.get("cos", 1.85)) - 0.4)
	var minor: bool = float(j["age"]) < 18.0
	var sex := "f" if lk["fem"] else "m"
	var defaults: Dictionary = (DB.clothes.get("padrao", {}) as Dictionary).get("intima", {})
	var ids: Array = []
	if p.has("intima"):
		var v: Variant = p["intima"]
		ids = (v as Array).duplicate() if v is Array else ([] if str(v) in ["", "nenhuma"] else [str(v)])
	else:
		ids = (defaults.get(sex, []) as Array).duplicate()
	var tights: Array = []
	for id: String in ids:
		var t := Wear.tight(id)
		if not t.is_empty():
			tights.append(t)
	var forced: Array = []
	if minor:
		for id: String in defaults.get("menor_" + sex, ["short_menor"]):
			var t := Wear.tight(id)
			if not t.is_empty():
				forced.append(t)
	var bra := false
	for t: Dictionary in tights + forced:
		if t.get("parte", "") == "cima":
			bra = true
	lk["top_mat"] = Wear.fabric(top)
	lk["bottom_mat"] = Wear.fabric(bottom)
	lk["top_style"] = _style(_c(p.get("cor_blusa", "#2980b9")), lk["top_mat"], p.get("estampa_blusa", "liso"))
	lk["bottom_style"] = _style(_c(p.get("cor_calca", "#34495e")), lk["bottom_mat"], p.get("estampa_calca", "liso"))
	var shoe_id: String = p.get("calcado", "chinelo" if p.get("chinelo", false) else str((DB.clothes.get("padrao", {}) as Dictionary).get("calcado", "tenis")))
	var shoe := Wear.shoe(shoe_id)
	if shoe.is_empty():
		shoe = Wear.shoe("tenis")
	return {"top": top, "bottom": bottom, "tights": tights, "forced": forced, "bra": bra or (lk["fem"] and not top.is_empty() and float(j["fdev"]) > 0.3),
		"shoe": shoe, "under_col": _c(p.get("cor_intima", _under_color(p))), "minor": minor}


static func _under_color(p: Dictionary) -> String:
	var opts := ["#f4f1ea", "#1c1c1e", "#7d8794", "#2c3e50", "#e8dccf", "#5b2333"]
	return opts[absi(("%s|%s|%s" % [p.get("nome", ""), p.get("altura", 0), p.get("pele", "")]).hash()) % opts.size()]


## Tons da pele no corpo: umbigo, aréola (só adulto), joelho e cotovelo um pouco mais escuros.
## Peças justas pintadas na pele (roupa de baixo, banho): cor e distância até a borda em CUSTOM0
## (parte de cima) e CUSTOM1 (parte de baixo); o shader corta a borda por pixel.
static func _tight_layers(o: MO, j: Dictionary, lk: Dictionary, od: Dictionary, V: PackedVector3Array) -> void:
	var T := Cage.topo()
	var d_up := PackedFloat32Array()
	var d_lo := PackedFloat32Array()
	var m_up := M_KNIT
	var m_lo := M_KNIT
	for t: Dictionary in (od["tights"] as Array) + (od["forced"] as Array):
		var d: PackedFloat32Array
		if t.get("parte", "") == "cima":
			d = Wear.cover_top(t, j, V)
			m_up = Wear.fabric(t)
			d_up = d if d_up.is_empty() else _max_f(d_up, d)
		else:
			d = Wear.cover_bottom(t, j)
			m_lo = Wear.fabric(t)
			d_lo = d if d_lo.is_empty() else _max_f(d_lo, d)
	if d_up.is_empty() and d_lo.is_empty():
		return
	var col: Color = od["under_col"]
	var code := float(m_up + 16 * m_lo)
	o.uvs.fill(Vector2(MO.M_LAYERED, code))
	if not d_up.is_empty():
		var layer_top := o.lay_top
		# Sob uma gola fechada, termina a alça interna dentro da blusa.
		# A malha HM08 e a casca da roupa não têm os mesmos triângulos no ombro.
		var covered: bool = not bool(od.minor) and od.top.get("gola", "") in ["canoa", "redonda", "v"]
		var family: PackedFloat32Array = T.fam
		for i: int in (T["v_top"] as PackedInt32Array):
			var k := i * 4
			layer_top[k] = col.r
			layer_top[k + 1] = col.g
			layer_top[k + 2] = col.b
			layer_top[k + 3] = d_up[i]
			if covered and family[9 * i + 1] > 8.0:
				layer_top[k + 3] = minf(d_up[i], (8.1 - family[9 * i + 1]) * 0.05)
		o.lay_top = layer_top
	if not d_lo.is_empty():
		var layer_bot := o.lay_bot
		for i: int in (T["v_bot"] as PackedInt32Array):
			var k := i * 4
			layer_bot[k] = col.r
			layer_bot[k + 1] = col.g
			layer_bot[k + 2] = col.b
			layer_bot[k + 3] = d_lo[i]
		o.lay_bot = layer_bot


static func _max_f(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	for i in a.size():
		if b[i] > a[i]:
			a[i] = b[i]
	return a


# ------------------------------------------------------------------ peças antigas (cabeça, mãos, pés, cabelo)

static func _se(theta: float, w: float, d: float, n: float) -> Vector2:
	var c := cos(theta)
	var s := sin(theta)
	return Vector2(w * signf(c) * pow(absf(c), 2.0 / n), d * signf(s) * pow(absf(s), 2.0 / n))


static func _se_normal(v: Vector2, w: float, d: float, n: float) -> Vector2:
	var gx := signf(v.x) * pow(absf(v.x) / maxf(w, 0.0001), n - 1.0) / maxf(w, 0.0001)
	var gy := signf(v.y) * pow(absf(v.y) / maxf(d, 0.0001), n - 1.0) / maxf(d, 0.0001)
	var g := Vector2(gx, gy)
	return g.normalized() if g.length() > 0.0 else Vector2(1, 0)




static func _ring(o: MO, center: Vector3, ax: Vector3, az: Vector3, w: float, d: float, n: float, t: float,
		bw: Array, paint: Callable, extra: Callable = Callable()) -> PackedInt32Array:
	var ids := PackedInt32Array()
	var circ := PI * (w + d)
	for k in RING + 1:
		var th := TAU * float(k) / RING
		var v := _se(th, w, d, n)
		var nn := _se_normal(v, w, d, n)
		var pos := center + ax * v.x + az * v.y
		if extra.is_valid():
			pos += extra.call(v, center)
		var nrm := (ax * nn.x + az * nn.y).normalized()
		var pc: Array = paint.call(pos, v)
		ids.append(o.add(pos, nrm, pc[0], pc[1], Vector2(float(k) / RING * circ, t), bw))
	return ids


static func _stitch(o: MO, a: PackedInt32Array, b: PackedInt32Array) -> void:
	for k in RING:
		o.tri(a[k], b[k], a[k + 1])
		o.tri(a[k + 1], b[k], b[k + 1])


static func _cap(o: MO, ring: PackedInt32Array, tip: Vector3, nrm: Vector3, bw: Array, col: Color, mat: int) -> void:
	var c := o.add(tip, nrm, col, mat, Vector2.ZERO, bw)
	for k in RING:
		o.tri(ring[k], c, ring[k + 1])


static func _blend(a: int, b: int, t: float) -> Array:
	t = clampf(t, 0.0, 1.0)
	if t <= 0.001:
		return [[a, 1.0]]
	if t >= 0.999:
		return [[b, 1.0]]
	return [[a, 1.0 - t], [b, t]]


# ------------------------------------------------------------------ tronco

static func head_center(j: Dictionary) -> Vector3:
	return Head.landmarks(j)["centro"]


static func head_radii(j: Dictionary) -> Vector3:
	return Head.landmarks(j)["raios"]


static func _blob(o: MO, center: Vector3, radii: Vector3, col: Color, mat: int, bw: Array, rows := 5, segs := 10, basis := Basis.IDENTITY) -> void:
	## Elipsoide pequeno (olho, nariz, orelha, coque...).
	var grid: Array = []
	for i in rows + 1:
		var phi := lerpf(-PI * 0.5, PI * 0.5, float(i) / rows)
		var row := PackedInt32Array()
		for k in segs + 1:
			var th := TAU * float(k) / segs
			var n := Vector3(cos(phi) * cos(th), sin(phi), cos(phi) * sin(th))
			var p := center + basis * (n * radii)
			var nn := basis * Vector3(n.x / maxf(radii.x, 0.0001), n.y / maxf(radii.y, 0.0001), n.z / maxf(radii.z, 0.0001))
			row.append(o.add(p, nn, col, mat, Vector2(float(k) / segs * 0.1, float(i) / rows * 0.1), bw))
		grid.append(row)
	for i in rows:
		var a: PackedInt32Array = grid[i]
		var b: PackedInt32Array = grid[i + 1]
		for k in segs:
			o.tri(a[k], b[k], a[k + 1])
			o.tri(a[k + 1], b[k], b[k + 1])


static func _glasses_of(p: Dictionary) -> String:
	## Óculos explícito, ou um sorteio estável: grau em quem é mais velho, sol em adulto.
	## Criança pequena não usa sol. Sem id (o protagonista, por exemplo) não ganha óculos sozinho.
	# O figurino define também a ausência de óculos, inclusive à noite e na chuva.
	if p.has("oculos"):
		return str(p.oculos)
	if not p.has("id") and not p.has("ancestralidade"):
		return ""
	var age := int(p.get("idade", 30))
	var n := int(p.id) if p.has("id") else absi(hash(p.get("rosto", {})))
	if age >= 48 and n % 5 == 0:
		return "grau"
	if age >= 8 and age < 18 and n % 17 == 0:
		return "grau"
	if age >= 16 and n % 9 == 1:
		return "sol"
	return ""


static func _frame_bar(o: MO, a: Vector3, b: Vector3, r: float, color: Color) -> void:
	var d := b - a
	var axis := Basis(Quaternion(Vector3.BACK, d.normalized()))
	_blob(o, (a + b) * 0.5, Vector3(r, r, d.length() * 0.55 + r), color, M_METAL, [[CABECA, 1.0]], 3, 8, axis)


static func _glasses(o: MO, j: Dictionary, lk: Dictionary) -> void:
	var kind: String = lk.get("glasses", "")
	if kind == "":
		return
	var q := Head.params(j)
	var sun := kind == "sol"
	var frame := Color(0.115, 0.1, 0.115) if sun else Color(0.235, 0.18, 0.145)
	if lk.get("frame_color", "") != "":
		frame = _c(lk["frame_color"])
	# Toda a armação segue o centro das pupilas, inclusive a largura da ponte.
	# A lente escura preenche o aro. A de grau mantém o olhar livre.
	var hb := [[CABECA, 1.0]]
	var hh: float = q.hh
	var rw := float(q.ex) * (0.87 if sun else 0.79)
	var rh := 0.086 if sun else 0.071
	var rim := 0.016 if sun else 0.012
	var bridge := Head.to_body(q, Vector3(0, float(q.ey) + 0.026, 0.462))
	for side: int in [1, -1]:
		var e := Head.eye_center(q, side)
		e.z += float(q.rl) / float(q.sz) + 0.059
		var rows := []
		for ratio: float in [0.0, 0.52, 1.0]:
			var row := PackedInt32Array()
			for k in 24:
				var t := TAU * float(k) / 24.0
				var v := _se(t, rw + ratio * rim, rh + ratio * rim, 2.8 if sun else 2.3)
				var p := e + Vector3(v.x, v.y, -v.x * side * 0.17 + sin(PI * ratio) * 0.006)
				var n := Vector3(v.x / rw, v.y / rh, 0.0) * (ratio - 0.5) + Vector3.BACK
				row.append(o.add(Head.to_body(q, p), n, frame, M_METAL, Vector2.ZERO, hb))
			rows.append(row)
		o.grid(rows, true)
		if sun:
			var lens := Color(0.09, 0.135, 0.17)
			var center := o.add(Head.to_body(q, e), Vector3.BACK, lens, M_METAL, Vector2.ZERO, hb)
			var ring := PackedInt32Array()
			for v: int in rows[0]:
				var p := o.verts[v]
				var shade := clampf((p.y - o.verts[center].y) / (hh * rh), -1.0, 1.0)
				var tint := lens.lightened(maxf(-shade, 0.0) * 0.13).darkened(maxf(shade, 0.0) * 0.38)
				ring.append(o.add(p, Vector3.BACK, tint, M_METAL, Vector2.ZERO, hb))
			o.fan(ring, center)
		var nose := Head.to_body(q, e + Vector3(-rw * side, 0.012, rw * 0.17))
		var hinge := Head.to_body(q, e + Vector3((rw + rim) * side, 0.0, -rw * 0.17))
		var temple := Head.to_body(q, Vector3(0.347 * side, float(q.ey) + 0.01, 0.28))
		var ear := Head.to_body(q, Vector3(0.35 * side, float(q.ey) - 0.012, -0.057))
		_frame_bar(o, nose, bridge, hh * 0.007, frame)
		_frame_bar(o, hinge, temple, hh * 0.01, frame)
		_frame_bar(o, temple, ear, hh * 0.009, frame)


static func _hat(o: MO, j: Dictionary, lk: Dictionary) -> void:
	var hat: String = lk["hat"]
	if hat == "":
		return
	var c := head_center(j)
	var rr := head_radii(j)
	var hh: float = j["head_h"]
	var hb := [[CABECA, 1.0]]
	match hat:
		"bone":
			var col: Color = ((lk["top_style"] as Dictionary)["col"] as Color).darkened(0.1)
			_blob(o, c + Vector3(0, 0.16 * hh, -0.02 * hh), Vector3(rr.x * 1.1, rr.y * 0.75, rr.z * 1.1), col, M_CLOTH, hb, 5, 14)
			_blob(o, c + Vector3(0, 0.2 * hh, rr.z * 1.15), Vector3(rr.x * 0.85, 0.02 * hh, rr.z * 0.6), col.darkened(0.1), M_CLOTH, hb, 3, 12)
		"boina":
			_blob(o, c + Vector3(0, 0.3 * hh, 0), Vector3(rr.x * 1.15, rr.y * 0.4, rr.z * 1.12), Color(0.1, 0.12, 0.16), M_CLOTH, hb, 5, 14, Basis(Vector3.BACK, 0.15))
			_blob(o, c + Vector3(rr.x * 0.3, 0.32 * hh, rr.z * 0.85), Vector3(0.06, 0.07, 0.02) * hh, Color(0.85, 0.72, 0.3), M_METAL, hb, 3, 6)
		"touca_branca":
			_blob(o, c + Vector3(0, 0.18 * hh, -0.03 * hh), Vector3(rr.x * 1.12, rr.y * 0.78, rr.z * 1.12), Color(0.96, 0.96, 0.95), M_CLOTH, hb, 5, 14)


# ------------------------------------------------------------------ braços e mãos


static func _limb(o: MO, pts: Array, radii: Array, bones: Array, paint: Callable, front := Vector3.BACK, n := 2.0, flat := 1.0) -> Array:
	## Tubo por anéis ao longo de pontos; devolve [primeiro anel, último anel].
	var rings: Array = []
	var t_acc := 0.0
	for i in pts.size():
		var p: Vector3 = pts[i]
		var dir: Vector3
		if i == 0:
			dir = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			dir = (pts[i] - pts[i - 1]).normalized()
		else:
			dir = (pts[i + 1] - pts[i - 1]).normalized()
		if i > 0:
			t_acc += (pts[i] - pts[i - 1]).length()
		var az := (front - dir * front.dot(dir)).normalized()
		var ax := az.cross(dir).normalized()
		if ax.x < 0.0 and absf(ax.x) > 0.3:
			ax = -ax
		var r: float = radii[i]
		var ring := _ring(o, p, ax, az, r, r * flat, n, t_acc, bones[i], paint)
		if rings.size() > 0:
			_stitch(o, rings[rings.size() - 1], ring)
		rings.append(ring)
	return [rings[0], rings[rings.size() - 1]]



static func _hand(o: MO, j: Dictionary, lk: Dictionary, s: int) -> void:
	var H: float = j["H"]
	var g := joint_positions(j)
	var mb := MAO_E if s == 1 else MAO_D
	var wr: Vector3 = g[mb]
	var k: float = j["child_w"] * lerpf(1.0, 0.9, j["fem"]) * (1.0 + maxf(j["wt"] - 0.4, 0.0) * 0.4)
	var hb := [[mb, 1.0]]
	var down := Vector3(0.12 * s, -1, 0.05).normalized()
	var skin: Color = lk["skin"]
	# palma (achatada no eixo x: a mão pende de lado, palma para dentro)
	var pts := [wr + down * 0.004 * H, wr + down * 0.03 * H, wr + down * 0.058 * H]
	var rad := [0.016 * H * k, 0.024 * H * k, 0.022 * H * k]
	var bws := [hb, hb, hb]
	var paint := func(_p: Vector3, _v: Vector2) -> Array: return [skin, M_SKIN]
	var ends := _limb(o, pts, rad, bws, paint, Vector3.BACK, 2.6, 0.42)
	# dedos juntos (um bloco arredondado) e polegar
	_blob(o, wr + down * 0.085 * H, Vector3(0.008, 0.03, 0.02) * H * k * Vector3(1.0, 1.0, 1.0), skin, M_SKIN, hb, 4, 8, Basis(Vector3.BACK, -0.12 * s))
	_blob(o, wr + down * 0.035 * H + Vector3(-0.006 * H * s, 0, 0.018 * H * k), Vector3(0.008, 0.024, 0.008) * H * k, skin, M_SKIN, hb, 3, 6, Basis(Vector3.RIGHT, -0.4))
	_cap(o, ends[1], wr + down * 0.064 * H, down, hb, skin, M_SKIN)


# ------------------------------------------------------------------ pernas e pés


static func _foot(o: MO, j: Dictionary, lk: Dictionary, s: int) -> void:
	var H: float = j["H"]
	var g := joint_positions(j)
	var pb := PE_E if s == 1 else PE_D
	var an: Vector3 = g[pb]
	var k: float = j["child_w"] * lerpf(1.0, 0.9, j["fem"])
	var L := 0.15 * H * k
	var shoe: Color = lk["shoe_col"]
	var skin: Color = lk["skin"]
	var fb := [[pb, 1.0]]
	var chinelo: bool = lk["chinelo"]
	var col := skin if chinelo else shoe
	var mat := M_SKIN if chinelo else M_LEATHER
	var heel := Vector3(an.x, 0.035 * H * k, an.z - 0.03 * H * k)
	var pts := [heel + Vector3(0, 0, -0.005 * H), heel + Vector3(0, 0.006 * H, 0.03 * H * k), heel + Vector3(0, 0.0, L * 0.6), heel + Vector3(0, -0.008 * H, L * 0.92)]
	var rad := [0.022 * H * k, 0.026 * H * k, 0.024 * H * k, 0.016 * H * k]
	var paint := func(_p: Vector3, _v: Vector2) -> Array: return [col, mat]
	var ends := _limb(o, pts, rad, [fb, fb, fb, fb], paint, Vector3.UP, 2.4, 0.62)
	_cap(o, ends[0], heel + Vector3(0, 0, -0.022 * H), Vector3.BACK * -1.0, fb, col, mat)
	_cap(o, ends[1], heel + Vector3(0, -0.01 * H, L * 1.02), Vector3.BACK, fb, col, mat)
	# solado
	var sole_col := Color(0.92, 0.9, 0.86) if not chinelo else shoe
	_blob(o, Vector3(an.x, 0.008 * H, an.z - 0.03 * H * k + L * 0.45), Vector3(0.024 * H * k * 1.1, 0.008 * H, L * 0.58), sole_col, M_LEATHER, fb, 3, 12)
	if not chinelo:
		# cano do sapato/tênis
		var r0 := _ring(o, an + Vector3(0, 0.0, -0.002 * H), Vector3.RIGHT, Vector3.BACK, 0.025 * H * k, 0.028 * H * k, 2.2, 0.0, [[pb, 0.7], [pb - 1, 0.3]], func(_p: Vector3, _v: Vector2) -> Array: return [col, mat])
		var r1 := _ring(o, heel + Vector3(0, 0.0, 0.02 * H), Vector3.RIGHT, Vector3.BACK, 0.027 * H * k, 0.03 * H * k, 2.2, 0.03, fb, func(_p: Vector3, _v: Vector2) -> Array: return [col, mat])
		_stitch(o, r1, r0)
