class_name HumanBuilder
extends RefCounted
## Gera o corpo de uma pessoa: malha lisa com esqueleto de 60 ossos, a partir da aparência
## (altura, idade, sexo, corpo e rosto da `Anatomy`, pele, cabelo, barba e roupa).
## O corpo (tronco, pescoço, braços e pernas) é uma superfície só, subdividida de uma gaiola
## anatômica (`body/body_cage.gd`); cabeça, mãos, pés, cabelo e roupa se encaixam nela.
## Roupas são regiões do próprio corpo com outro material e folga (a camiseta cai reta do
## peito, a calça desce reta do joelho), com bainhas, golas e saias de verdade.
## Convenção: pés em y = 0, de frente para +Z, esquerda da pessoa = +X.

const Bn = preload("res://scripts/actors/body/bones.gd")
const Rig = preload("res://scripts/actors/body/rig.gd")
const Cage = preload("res://scripts/actors/body/body_cage.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")
const Head = preload("res://scripts/actors/body/head_mesh.gd")
const Hair = preload("res://scripts/actors/body/hair_mesh.gd")
const Wear = preload("res://scripts/actors/body/wear.gd")
const Hand = preload("res://scripts/actors/body/hand_mesh.gd")
const Foot = preload("res://scripts/actors/body/foot_mesh.gd")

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
const M_BADGE := 17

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


const TEXTURES := ["pele", "malha", "jeans", "tecido", "moletom", "couro", "cabelo", "cachos"]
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
			if Mats.pronta(t):
				_tex_cache[n] = t
				continue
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
	m.set_shader_parameter("use_tex", true)
	var sd := MhBody.skin_detail()
	if sd != null:
		m.set_shader_parameter("skin_detail", sd)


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
	MhBody.available()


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


static func make_skeleton(j: Dictionary) -> Skeleton3D:
	return make_skeleton_from(all_joints(j))


## Esqueleto de 60 ossos com as posições de descanso dadas (no corpo), base sem giro.
static func make_skeleton_from(gp: Array) -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "esqueleto"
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


static func finish(r: Dictionary, card_provider := Callable()) -> Dictionary:
	var mesh := ArrayMesh.new()
	var k := 0
	for sf: Dictionary in r["surfaces"]:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sf["arrays"], [], sf["lods"], int(sf.get("fmt", MO.FORMAT)))
		if str(sf.get("card", "")).begins_with("fitas") or str(sf.get("card", "")).begins_with("pano:") or str(sf.get("card", "")) == "tenis" or str(sf.get("card", "")) == "pelos":
			mesh.surface_set_name(k, str(sf["card"]))       # o material é do reality (avatar_skin.gd)
		elif sf.has("card"):
			mesh.surface_set_material(k, card_provider.call(str(sf["card"])) if card_provider.is_valid() else MhBody.card_material(str(sf["card"])))
		else:
			mesh.surface_set_material(k, material_wear() if sf["wear"] else material())
		k += 1
	var sk := make_skeleton_from(r["bones"]) if r.has("bones") else make_skeleton(r["j"])
	for e: Dictionary in r.get("extra_bones", []):      # ossos soltos do cabelo (reality)
		var b := sk.get_bone_count()
		sk.add_bone(e["nome"])
		sk.set_bone_parent(b, e["pai"])
		var rest := Transform3D(Basis.IDENTITY, (e["pos"] as Vector3) - (r["bones"][e["pai"]] as Vector3))
		sk.set_bone_rest(b, rest)
		sk.set_bone_pose(b, rest)
	return {"mesh": mesh, "skeleton": sk, "j": r["j"], "face": r.get("face", {})}


## Só os vetores (pode rodar fora da thread principal). O corpo sai nu numa superfície; roupa,
## calçado, cabelo e chapéu saem em outra (dupla face), cada peça com a sua casca.
static func build_arrays(p: Dictionary) -> Dictionary:
	# corpo base MakeHuman quando os dados existem (data/makehuman.json "ativo"); o feito por código
	# fica para quem pede (p["corpo_procedural"]) e de reserva
	if not bool(p.get("corpo_procedural", false)) and MhBody.available():
		return MhBody.build_arrays(p)
	var j := proportions(p)
	var g := Rig.joint_positions(j)
	var look := _look(p, j)
	var fit_d := _outfit(p, j, look)
	var T := Cage.topo()
	var nv2: int = T["nv2"]
	var H: float = j["H"]
	var ob := MO.new()
	var ow := MO.new()
	# --- corpo nu
	var nude := Cage.surface(j, g, {"sutia": fit_d["bra"]})
	var Vn: PackedVector3Array = nude["pos"]
	ob.add_bulk(Vn, nude["nrm"], T["bones"], T["weights"], look["skin"], M_SKIN)
	var uvk: PackedFloat32Array = T["uvk"]
	for i in nv2:
		ob.uv2s[i] = Vector2(uvk[i] * H, -Vn[i].y)
	_skin_paint(ob, j, look, Vn)
	_tight_layers(ob, j, look, fit_d, Vn)
	# --- roupa: cascas na superfície vestida
	var hidden := PackedByteArray()
	hidden.resize(nv2)
	var V_out: PackedVector3Array = Vn   # superfície de fora (roupa, se tiver), para acessórios
	var top: Dictionary = fit_d["top"]
	var bottom: Dictionary = fit_d["bottom"]
	if not top.is_empty() or not bottom.is_empty():
		var worn := Cage.surface(j, g, Wear.fit_of(top, bottom, fit_d["bra"]))
		var Vc: PackedVector3Array = worn["pos"]
		var Nc: PackedVector3Array = worn["nrm"]
		if not top.is_empty():
			V_out = Vc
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
			Wear.skirt(ow, j, g, Vc, float(bottom.get("cos", 2.35)), float(skirt_b.get("ate", 3.6)), float(skirt_b.get("roda", 0.1)), look["bottom_style"])
		var skirt_t: Dictionary = top.get("saia", {})
		if not skirt_t.is_empty():
			Wear.skirt(ow, j, g, Vc, float(top.get("barra", 1.0)) + 0.75, float(skirt_t.get("ate", 3.6)), float(skirt_t.get("roda", 0.2)), look["top_style"])
		if look["cinto"] and not bottom.is_empty():
			Wear.belt(ow, j, Vc, Nc, float(bottom.get("cos", 1.85)), Color(0.07, 0.06, 0.055), look["coldre"])
	ob.add_tris(Cage.tris(0, hidden, 1), Cage.tris(1, hidden, 1), Cage.tris(2, hidden, 1))
	# --- cabeça, mãos e pés no corpo; cabelo, chapéu e calçado por cima
	var head := Head.build(ob, j, look, Cage.row(Cage.FAM_T, 0, 12.0), Vn)
	Hair.build(ow, head, j, look, Vn)
	_hat(ow, j, look)
	_glasses(ow, j, look)
	_accessories(ow, j, look, V_out, T)
	look["shoe"] = fit_d["shoe"]
	for s: int in [1, -1]:
		Hand.build(ob, j, look, g, s, Cage.row(Cage.FAM_A, s, 8.0))
		Foot.build(ob, ow, j, look, g, s, Cage.row(Cage.FAM_L, s, 8.0))
	ob.normals_from_tris()
	Head.weld_seam(ob, head)
	ow.normals_from_tris()
	var surfaces: Array = [{"arrays": ob.to_arrays(), "lods": {0.012 * H: ob.lod1, 0.03 * H: ob.lod2}, "wear": false}]
	if ow.verts.size() > 0:
		surfaces.append({"arrays": ow.to_arrays(), "lods": {0.012 * H: ow.lod1, 0.03 * H: ow.lod2}, "wear": true})
	return {"surfaces": surfaces, "j": j, "face": head.get("face", {})}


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
	mi.set_instance_shader_parameter("body_height", float(r["j"]["H"]))
	var face: Dictionary = r.get("face", {})
	for k: String in face:
		mi.set_instance_shader_parameter(k, face[k])
	root.set_meta("j", r["j"])
	return root


# ------------------------------------------------------------------ roupa e cores

static func _look(p: Dictionary, j: Dictionary) -> Dictionary:
	var skin := natural_skin(_c(p.get("pele", "#d9a582")))
	var hair := _c(p.get("cabelo_cor", "#2b1d15"))
	var lk := {
		"beard_col": _c(p.barba_cor) if p.get("barba_cor", "") != "" else hair,
		"streaks": _c(p.mechas_cor) if p.get("mechas_cor", "") != "" else hair,
		"shirt_col": _c(p.get("cor_camisa", "#ecf0f1")),
		"skin": skin, "hair": hair, "hair_style": p.get("cabelo", "curto"), "beard": p.get("barba", "nenhuma"),
		"shoe_col": _c(p.get("cor_calcado", "#1c1c1c")), "hat": p.get("chapeu", ""), "glasses": _glasses_of(p), "cinto": p.get("cinto", false),
		"coldre": p.get("coldre", p.get("blusa", "") == "farda"), "chinelo": p.get("chinelo", false), "fem": j["fem"] > 0.5,
		"lips": skin.darkened(0.14).lerp(Color(0.56, 0.26, 0.25), 0.21 + 0.18 * j["fem"]),
		"eye_col": _c((j["f"] as Dictionary).get("olhos_cor", "#5a3a22")), "textura": j["textura"],
		"acc": p.get("acessorios", []), "tie_col": _c(p.get("cor_gravata", "#7b241c")),
		"metal_col": Color(0.83, 0.66, 0.3) if str(p.get("metal", "prata")) == "ouro" else Color(0.78, 0.79, 0.8),
		"badge_col": _c(p.get("cor_cracha", "#1f4e8c")),
		"badge_code": absi(str(p.get("nome", "")).hash()) % 2048,
	}
	if "batom" in (lk["acc"] as Array):
		lk["lips"] = _c(p.get("cor_batom", "#a93226")).lerp(skin, 0.15)
		lk["makeup"] = 0.6
	# compatibilidade com as peças antigas
	var H: float = j["H"]
	lk["pants_top"] = float(j["hip"]) + 0.018 * H
	return lk


## Leva qualquer cor de pele escolhida (paleta, elenco escrito à mão, editor, save antigo) para a
## faixa de tons de pele de verdade: matiz entre 14° e 32° e saturação limitada pelo brilho. Tons
## médios e escuros muito saturados viravam laranja depois da luz quente e do tonemap. O dado salvo
## não muda; só a cor que vai para a malha.
static func natural_skin(c: Color) -> Color:
	var h := clampf(c.h if c.s > 0.01 else 0.07, 14.0 / 360.0, 32.0 / 360.0)
	var v := c.v
	# tons médios puxam um pouco para o marrom (26°) em vez do laranja (18-22°)
	var mid := smoothstep(0.25, 0.5, v) * (1.0 - smoothstep(0.8, 0.95, v))
	h = lerpf(h, 26.0 / 360.0, 0.4 * mid)
	var cap := lerpf(0.36, 0.44, smoothstep(0.2, 0.45, v)) - 0.06 * mid - 0.1 * smoothstep(0.8, 0.97, v)
	return Color.from_hsv(h, minf(c.s, cap), v, c.a)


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
	lk["long_sleeves"] = float(top.get("manga", 0.0)) > 5.0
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
static func _skin_paint(o: MO, j: Dictionary, lk: Dictionary, V: PackedVector3Array) -> void:
	var T := Cage.topo()
	var fam: PackedFloat32Array = T["fam"]
	var skin: Color = lk["skin"]
	var navel := skin.darkened(0.3)
	var adult: bool = float(j["age"]) >= 18.0
	var areola := skin.darkened(0.22).lerp(Color(0.5, 0.25, 0.22), 0.35)
	var joint := skin.darkened(0.1).lerp(Color(0.6, 0.35, 0.3), 0.06)
	for i: int in (T["v_torso"] as PackedInt32Array):
		var m := fam[i * 9]
		if m < 0.5:
			continue
		var s := fam[i * 9 + 1]
		var a := absf(fam[i * 9 + 2])
		var nv := exp(-pow((s - 2.96) / 0.09, 2.0) - pow(a / 0.07, 2.0))
		if nv > 0.01:
			o.cols[i] = skin.lerp(navel, nv * m)
		elif adult and s > 5.3 and s < 6.7 and a < 0.8:
			var ar := exp(-pow((s - 5.95) / 0.13, 2.0) - pow((a - 0.44) / 0.085, 2.0))
			if ar > 0.01:
				o.cols[i] = skin.lerp(areola, minf(ar * 1.3, 1.0))
	for i: int in (T["v_arm"] as PackedInt32Array):
		if fam[i * 9 + 3] < 0.5:
			continue
		var s := fam[i * 9 + 4]
		var w := exp(-pow((s - 5.0) / 0.5, 2.0)) * maxf(-cos(fam[i * 9 + 5]), 0.0)
		if w > 0.02:
			o.cols[i] = skin.lerp(joint, w)
	for i: int in (T["v_leg"] as PackedInt32Array):
		if fam[i * 9 + 6] < 0.5:
			continue
		var s := fam[i * 9 + 7]
		var w := exp(-pow((s - 4.0) / 0.45, 2.0)) * maxf(cos(fam[i * 9 + 8]), 0.0)
		if w > 0.02:
			o.cols[i] = skin.lerp(joint, w)


## Peças justas pintadas na pele (roupa de baixo, banho): cor e distância até a borda em CUSTOM0
## (parte de cima) e CUSTOM1 (parte de baixo); o shader corta a borda por pixel.
static func _tight_layers(o: MO, j: Dictionary, lk: Dictionary, od: Dictionary, V: PackedVector3Array) -> void:
	var T := Cage.topo()
	var nv2: int = T["nv2"]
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
	var uv := Vector2(MO.M_LAYERED, code)
	for i in nv2:
		o.uvs[i] = uv
	if not d_up.is_empty():
		for i: int in (T["v_top"] as PackedInt32Array):
			var k := i * 4
			o.lay_top[k] = col.r
			o.lay_top[k + 1] = col.g
			o.lay_top[k + 2] = col.b
			o.lay_top[k + 3] = d_up[i]
	if not d_lo.is_empty():
		for i: int in (T["v_bot"] as PackedInt32Array):
			var k := i * 4
			o.lay_bot[k] = col.r
			o.lay_bot[k + 1] = col.g
			o.lay_bot[k + 2] = col.b
			o.lay_bot[k + 3] = d_lo[i]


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
	var asked := str(p.get("oculos", ""))
	if asked != "":
		return asked
	if not p.has("id"):
		return ""
	var age := int(p.get("idade", 30))
	var n := int(p.get("id", 0))
	if age >= 48 and n % 5 == 0:
		return "grau"
	if age >= 8 and age < 18 and n % 17 == 0:
		return "grau"
	if age >= 16 and n % 9 == 1:
		return "sol"
	return ""


static func _glasses(o: MO, j: Dictionary, lk: Dictionary) -> void:
	## Armação na frente dos olhos: grau (aro fino, lente clara) ou sol (lente escura).
	var kind: String = lk.get("glasses", "")
	if kind == "":
		return
	var q := Head.params(j)
	var sun := kind == "sol"
	var frame := Color(0.1, 0.1, 0.11) if sun else Color(0.22, 0.18, 0.14)
	var lens := Color(0.04, 0.045, 0.05) if sun else Color(0.72, 0.8, 0.86)
	var hb := [[CABECA, 1.0]]
	var hh: float = q["hh"]
	var centers: Array[Vector3] = []
	for s: int in [1, -1]:
		var e := Head.eye_center(q, s)
		e.z += 0.055
		var p := Head.to_body(q, e)
		centers.append(p)
		var rw := 0.016 * hh * (1.15 if sun else 1.0)
		var rh := 0.011 * hh
		_blob(o, p, Vector3(rw, rh, 0.0035 * hh), lens, M_METAL, hb, 3, 10)
		_blob(o, p, Vector3(rw * 1.18, rh * 1.22, 0.0022 * hh), frame, M_METAL, hb, 3, 12)
	if centers.size() == 2:
		var mid := ((centers[0] + centers[1]) * 0.5) + Vector3(0, 0.002 * hh, 0.004 * hh)
		_blob(o, mid, Vector3(0.012 * hh, 0.003 * hh, 0.003 * hh), frame, M_METAL, hb, 2, 6)
		for s: int in [0, 1]:
			var side := 1.0 if s == 0 else -1.0
			var hinge := centers[s] + Vector3(side * 0.014 * hh, 0.002 * hh, -0.004 * hh)
			var ear := hinge + Vector3(side * 0.01 * hh, -0.004 * hh, -0.045 * hh)
			_blob(o, hinge.lerp(ear, 0.5), Vector3(0.0022 * hh, 0.0022 * hh, 0.024 * hh), frame, M_METAL, hb, 2, 6)


# ------------------------------------------------------------------ acessórios

static func _front_at(V: PackedVector3Array, ids: PackedInt32Array, y: float, x: float, H: float) -> Vector3:
	## Ponto mais à frente (+z) da superfície numa altura e posição lateral. INF se não achar.
	var best := Vector3.INF
	var tol_y := 0.012 * H
	var tol_x := 0.018 * H
	for i: int in ids:
		var v := V[i]
		if absf(v.y - y) < tol_y and absf(v.x - x) < tol_x and (best == Vector3.INF or v.z > best.z):
			best = v
	# O vértice vizinho informa a profundidade. Preservar o eixo pedido evita
	# que a gravata e as alças ziguezagueiem conforme a triangulação do peito.
	return Vector3(x, y, best.z) if best.is_finite() else Vector3.INF


static func _side_at(V: PackedVector3Array, ids: PackedInt32Array, y: float, s: float, H: float) -> float:
	## Meia largura da superfície numa altura (lado s), perto do meio em z.
	var best := 0.0
	for i: int in ids:
		var v := V[i]
		if absf(v.y - y) < 0.01 * H and v.x * s > best:
			best = v.x * s
	return best


static func _chain(o: MO, pts: Array, r: float, col: Color, mat: int, bw: Array, flat := 1.0) -> void:
	## Fileira de contas ligando os pontos (corrente, cordão, haste).
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := b - a
		var n := maxi(1, int(ceil(d.length() / (r * 1.6))))
		for k in n:
			var p := a + d * (float(k) + 0.5) / n
			var up := d.normalized()
			var basis := Basis.IDENTITY
			if absf(up.dot(Vector3.UP)) < 0.999:
				var x := up.cross(Vector3.BACK).normalized() if absf(up.dot(Vector3.BACK)) < 0.99 else Vector3.RIGHT
				basis = Basis(x, up, x.cross(up).normalized())
			_blob(o, p, Vector3(r, d.length() / n * 0.62, r * flat), col, mat, bw, 2, 6, basis)


static func _tube(o: MO, pts: Array, r: float, col: Color, mat: int, bw: Array, flat := 1.0, segs := 8) -> void:
	## Tubo liso pelos pontos (arco do headset, haste do microfone), com as pontas fechadas.
	var rings: Array = []
	for i in pts.size():
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		var t := (b - a).normalized()
		var x := t.cross(Vector3.BACK)
		if x.length() < 0.2:
			x = t.cross(Vector3.UP)
		x = x.normalized()
		var y := t.cross(x).normalized()
		var ring := PackedInt32Array()
		for k in segs:
			var ang := TAU * float(k) / segs
			var dir := x * cos(ang) * flat + y * sin(ang)
			ring.append(o.add(pts[i] + dir * r, dir.normalized(), col, mat, Vector2(float(k) / segs, float(i) * 0.01), bw))
		rings.append(ring)
	for i in rings.size() - 1:
		var ra: PackedInt32Array = rings[i]
		var rb: PackedInt32Array = rings[i + 1]
		for k in segs:
			var k2 := (k + 1) % segs
			var tt := PackedInt32Array([ra[k], rb[k], ra[k2], ra[k2], rb[k], rb[k2]])
			o.add_tris(tt, tt, tt)
	for e in [0, rings.size() - 1]:
		var ring: PackedInt32Array = rings[e]
		var c := o.add(pts[e], Vector3.UP, col, mat, Vector2.ZERO, bw)
		for k in segs:
			var tt := PackedInt32Array([c, ring[(k + 1) % segs], ring[k]] if e == 0 else [c, ring[k], ring[(k + 1) % segs]])
			o.add_tris(tt, tt, tt)


static func _ribbon(o: MO, pts: Array, widths: Array, thick: float, col: Color, mat: int, bws: Array) -> void:
	## Fita chata virada para a frente (+z): gravata, cordão de crachá.
	var rows: Array = []
	for i in pts.size():
		var p: Vector3 = pts[i]
		var nxt: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		var prv: Vector3 = pts[maxi(i - 1, 0)]
		var down := (nxt - prv).normalized()
		var side := down.cross(Vector3.BACK).normalized()
		if side.length() < 0.5:
			side = Vector3.RIGHT
		var front := side.cross(down).normalized() * -1.0
		if front.z < 0.0:
			front = -front
		var w: float = widths[i] * 0.5
		var bw: Array = bws[i]
		var r := PackedInt32Array()
		r.append(o.add(p - side * w + front * thick, front, col, mat, Vector2(0, i * 0.02), bw))
		r.append(o.add(p + side * w + front * thick, front, col, mat, Vector2(0.02, i * 0.02), bw))
		r.append(o.add(p + side * w - front * thick, -front, col, mat, Vector2(0.02, i * 0.02), bw))
		r.append(o.add(p - side * w - front * thick, -front, col, mat, Vector2(0, i * 0.02), bw))
		rows.append(r)
	for i in rows.size() - 1:
		var a: PackedInt32Array = rows[i]
		var b: PackedInt32Array = rows[i + 1]
		for k in 4:
			var k2 := (k + 1) % 4
			o.tri(a[k], b[k], a[k2])
			o.tri(a[k2], b[k], b[k2])
	for r: PackedInt32Array in [rows[0], rows[-1]]:
		o.tri(r[0], r[1], r[2])
		o.tri(r[0], r[2], r[3])


static func _box(o: MO, c: Vector3, h: Vector3, col: Color, mat: int, bw: Array, basis := Basis.IDENTITY) -> void:
	## Caixinha de faces chapadas (cartão do crachá, fivela, tela do relógio).
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f: Array in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var ctr := c + basis * (n * h)
		var du := basis * (u * h)
		var dv := basis * (v * h)
		var nn := basis * n
		var a := o.add(ctr - du - dv, nn, col, mat, Vector2(0, 0), bw)
		var b := o.add(ctr + du - dv, nn, col, mat, Vector2(0.02, 0), bw)
		var cc := o.add(ctr + du + dv, nn, col, mat, Vector2(0.02, 0.02), bw)
		var d := o.add(ctr - du + dv, nn, col, mat, Vector2(0, 0.02), bw)
		o.tri_n(a, b, cc, nn)
		o.tri_n(a, cc, d, nn)


static func _accessories(o: MO, j: Dictionary, lk: Dictionary, V: PackedVector3Array, T: Dictionary) -> void:
	var acc: Array = lk.get("acc", [])
	if acc.is_empty():
		return
	var H: float = j["H"]
	var q := Head.params(j)
	var y_e := (float(q["y_br"]) + float(q["y_sn"])) * 0.5 - 0.015
	var hp := {"lobe": {}, "ear": {}, "arc": []}
	for s: int in [1, -1]:
		hp["lobe"][s] = Head.to_body(q, Vector3(0.345 * s, y_e - float(q["ear_h"]) * 0.42, -0.02))
		hp["ear"][s] = Head.to_body(q, Vector3(0.375 * s, y_e, -0.035))
	for k in 11:
		var t := PI * float(k) / 10.0
		(hp["arc"] as Array).append(Head.to_body(q, Vector3(0.38 * cos(t), y_e + (1.04 - y_e) * sin(t), -0.04)))
	hp["cup"] = Head.to_body(q, Vector3(0.39, y_e - 0.03, 0.0))
	hp["mouth"] = Head.to_body(q, Vector3(float(q["mw"]) * 1.6, float(q["y_st"]), 0.33))
	accessories_on(o, j, lk, all_joints(j), V, T["v_torso"], hp)


## Acessórios em cima de qualquer corpo: g são as posições dos ossos, V e torso os pontos da frente do
## tronco (para a gravata e o cordão do crachá encostarem na roupa) e hp os pontos da cabeça
## (lóbulos, orelhas, arco do headset, concha e boca).
static func accessories_on(o: MO, j: Dictionary, lk: Dictionary, g: Array, V: PackedVector3Array, torso: PackedInt32Array, hp: Dictionary) -> void:
	var acc: Array = lk.get("acc", [])
	if acc.is_empty():
		return
	var H: float = j["H"]
	var metal: Color = lk["metal_col"]
	var hb := [[CABECA, 1.0]]
	var neck: Vector3 = g[PESCOCO]
	var chest: Vector3 = g[PEITO]
	var spine: Vector3 = g[COLUNA]
	# relógio no pulso esquerdo, pulseira no direito
	for s: int in [1, -1]:
		var want := "relogio" if s == 1 else "pulseira"
		if not want in acc:
			continue
		var fa: Vector3 = g[ANTEBRACO_E if s == 1 else ANTEBRACO_D]
		var hand: Vector3 = g[MAO_E if s == 1 else MAO_D]
		var axis := (hand - fa).normalized()
		var wrist := fa.lerp(hand, 0.90)
		var x := axis.cross(Vector3.BACK).normalized()
		if x.length() < 0.5:
			x = Vector3.RIGHT
		var basis := Basis(x, axis, x.cross(axis).normalized())
		var bw := [[ANTEBRACO_E if s == 1 else ANTEBRACO_D, 1.0]]
		var r := 0.0183 * H * (1.0 + 0.25 * float(j.get("fat", 0.0)))
		if lk.get("long_sleeves", false):
			r += 0.0034 * H
		if want == "relogio":
			_blob(o, wrist, Vector3(r * 1.06, 0.0075 * H, r * 0.86), Color(0.12, 0.1, 0.09), M_LEATHER, bw, 3, 12, basis)
			var face := wrist - basis.x * r * 0.95 * s
			_blob(o, face, Vector3(0.0036, 0.012, 0.011) * H, metal, M_METAL, bw, 4, 16, basis)
			var dial := face - basis.x * 0.0026 * H * s
			_blob(o, dial, Vector3(0.0013, 0.0096, 0.0089) * H, Color("163648"), Wear.M_RUBBER, bw, 4, 16, basis)
			for index in 4:
				var marker := basis * Basis(Vector3.RIGHT, index * PI * 0.5)
				var at := dial - basis.x * 0.0012 * H * s + marker.y * 0.0076 * H
				_box(o, at, Vector3(0.0004, 0.0009, 0.00045) * H, metal, M_METAL, bw, marker)
			for angle: float in [-0.9, 0.76]:
				var hand_basis := basis * Basis(Vector3.RIGHT, angle)
				var len := (0.0036 if angle < 0 else 0.0027) * H
				var center := dial - basis.x * 0.0014 * H * s + hand_basis.y * len
				_box(o, center, Vector3(0.00025 * H, len, 0.00048 * H), metal, M_METAL, bw, hand_basis)
		else:
			_blob(o, wrist + axis * 0.004 * H, Vector3(r * 1.12, 0.0035 * H, r * 0.92), metal, M_METAL, bw, 2, 12, basis)
	# aliança no anelar esquerdo
	if "anel" in acc:
		var a0: Vector3 = g[Bn.finger(1, 3, 0)]
		var a1: Vector3 = g[Bn.finger(1, 3, 1)]
		var ax := (a1 - a0).normalized()
		var x2 := ax.cross(Vector3.BACK).normalized()
		if x2.length() < 0.5:
			x2 = Vector3.RIGHT
		_blob(o, a0.lerp(a1, 0.45), Vector3(0.0058 * H, 0.0022 * H, 0.0052 * H), Color(0.85, 0.68, 0.28), M_METAL, [[Bn.finger(1, 3, 0), 1.0]], 2, 10, Basis(x2, ax, x2.cross(ax).normalized()))
	# brincos no lóbulo
	if "brincos" in acc:
		for s: int in [1, -1]:
			var lobe: Vector3 = hp["lobe"][s]
			_blob(o, lobe, Vector3(0.0032, 0.0032, 0.0032) * H, metal, M_METAL, hb, 3, 8)
			_blob(o, lobe - Vector3(0, 0.0075 * H, 0), Vector3(0.0028, 0.0045, 0.0028) * H, metal.lightened(0.1), M_METAL, hb, 3, 8)
	# colar: corrente em volta da base do pescoço, caída na frente
	var y_neck := neck.y - 0.012 * H
	var front_neck := _front_at(V, torso, y_neck, 0.0, H)
	var half := _side_at(V, torso, y_neck, 1.0, H)
	if front_neck == Vector3.INF:
		front_neck = neck + Vector3(0, -0.012 * H, 0.045 * H)
	if half < 0.02 * H:
		half = 0.05 * H
	if "colar" in acc:
		var pts: Array = []
		var zc := neck.z - 0.005 * H
		var rz := front_neck.z - zc + 0.004 * H
		var rx := clampf(minf(half * 0.78, rz * 0.97), 0.034 * H, 0.052 * H)
		for k in 25:
			var t := lerpf(-PI * 0.75, PI * 0.75, float(k) / 24.0)
			var drop := 0.03 * H * pow(cos(t * 0.5), 6.0)
			var pt := Vector3(sin(t) * rx, y_neck + 0.013 * H - drop, zc + cos(t) * rz)
			if absf(t) < 1.36:
				var surface := _front_at(V, torso, pt.y, pt.x, H)
				if surface.is_finite():
					pt.z = lerpf(surface.z + 0.0015 * H, pt.z, smoothstep(0.54, 1.36, absf(t)))
			pts.append(pt)
		_chain(o, pts, 0.0016 * H, metal, M_METAL, [[PEITO, 0.6], [PESCOCO, 0.4]])
		var tip: Vector3 = pts[12]
		_blob(o, tip - Vector3(0, 0.006 * H, -0.002 * H), Vector3(0.0045, 0.006, 0.0022) * H, metal.lightened(0.15), M_METAL, [[PEITO, 1.0]], 3, 8)
	# gravata: nó na gola e a lâmina descendo colada no peito
	if "gravata_borboleta" in acc:
		var at := _front_at(V, torso, neck.y - 0.025 * H, 0.0, H)
		if not at.is_finite():
			at = front_neck - Vector3.UP * 0.015 * H
		_bow_tie(o, at + Vector3.BACK * H * (0.013 if lk.get("blazer", false) else 0.009), H, lk.tie_col)
	elif "gravata" in acc and not lk.get("blazer", false):
		var tcol: Color = lk["tie_col"]
		var tb := [[PEITO, 0.8], [PESCOCO, 0.2]]
		var knot_y := neck.y - 0.022 * H
		var kp := _front_at(V, torso, knot_y, 0.0, H)
		if kp == Vector3.INF:
			kp = front_neck - Vector3(0, 0.01 * H, 0)
		_blob(o, kp + Vector3(0, 0, 0.006 * H), Vector3(0.0085, 0.011, 0.0065) * H, tcol.darkened(0.08), M_CLOTH, tb, 4, 10)
		var y_end := spine.y + (chest.y - spine.y) * 0.05
		var pts: Array = [kp + Vector3(0, -0.006 * H, 0.004 * H)]
		var ws: Array = [0.011 * H]
		var bws: Array = [tb]
		var n := 10
		for k in n:
			var t := float(k + 1) / n
			var y := lerpf(knot_y - 0.012 * H, y_end, t)
			var fp := _front_at(V, torso, y, 0.0, H)
			if fp == Vector3.INF:
				fp = Vector3(0, y, (pts[-1] as Vector3).z)
			fp.z = maxf(fp.z + 0.0035 * H, (pts[-1] as Vector3).z - 0.012 * H)
			pts.append(fp)
			ws.append(lerpf(0.012, 0.03, t) * H)
			bws.append([[PEITO, 1.0 - t * 0.5], [COLUNA, t * 0.5]])
		# ponta em V
		var last: Vector3 = pts[-1]
		pts.append(last + Vector3(0, -0.014 * H, 0.0005 * H))
		ws.append(0.002 * H)
		bws.append([[COLUNA, 1.0]])
		_ribbon(o, pts, ws, 0.0016 * H, tcol, M_CLOTH, bws)
	# crachá: cordão do pescoço até o cartão no peito
	if "cracha" in acc:
		var by := lerpf(chest.y, spine.y, 0.35)
		var bp := _front_at(V, torso, by, 0.0, H)
		if bp == Vector3.INF:
			bp = Vector3(0, by, chest.z + 0.1 * H)
		bp.z += 0.008 * H
		var cord: Color = lk["badge_col"]
		var card := bp + Vector3(0, 0.004 * H, 0.002 * H)
		for sd: float in [1.0, -1.0]:
			var side_top := Vector3(sd * minf(half * 0.58, 0.051 * H), y_neck + 0.006 * H, neck.z - 0.012 * H)
			var clip := card + Vector3(sd * 0.004 * H, 0.03 * H, 0)
			var back := neck + Vector3(sd * 0.018, -0.008, -0.022) * H
			var lp: Array = [back]
			var lw: Array = [0.006 * H]
			var lb: Array = [[[PESCOCO, 0.5], [PEITO, 0.5]]]
			for k in 7:
				var t := float(k) / 6.0
				var pt := side_top.lerp(clip, t)
				var fp := _front_at(V, torso, pt.y, pt.x, H)
				if fp != Vector3.INF:
					pt.z = lerpf(pt.z, maxf(pt.z, fp.z + 0.003 * H), smoothstep(0.0, 0.16, t))
				lp.append(pt)
				lw.append(0.006 * H)
				lb.append([[PESCOCO, 0.5 * (1.0 - t)], [PEITO, 0.5 + 0.5 * t]])
			_ribbon(o, lp, lw, 0.0008 * H, cord, M_CLOTH, lb)
		var cb := [[PEITO, 1.0]]
		# Estojo com borda, lâmina impressa e presilha metálica.
		_box(o, card, Vector3(0.019, 0.027, 0.0011) * H, Color("445362"), Wear.M_RUBBER, cb)
		var face := PackedInt32Array()
		var skin: Color = lk.skin
		var hair: Color = lk.hair
		for uv: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var point := card + Vector3((uv.x - 0.5) * 0.036, (0.5 - uv.y) * 0.052, 0.0013) * H
			var vi := o.add(point, Vector3.BACK, cord, M_BADGE, uv, cb)
			o.set_custom(vi, Color(skin.r, skin.g, skin.b, float(lk.badge_code)), hair)
			face.append(vi)
		o.tri(face[0], face[1], face[2])
		o.tri(face[0], face[2], face[3])
		_box(o, card + Vector3(0, 0.028, 0.0005) * H, Vector3(0.004, 0.004, 0.0012) * H, metal, M_METAL, cb)
		_box(o, card + Vector3(0, 0.029, 0.0018) * H, Vector3(0.0028, 0.001, 0.0003) * H, cord, M_CLOTH, cb)
	# headset: arco por cima da cabeça, conchas nas orelhas e o microfone até a boca
	if "headset" in acc:
		var black := Color(0.08, 0.08, 0.09)
		var arc: Array = hp["arc"]
		_tube(o, arc, 0.0042 * H, black, M_LEATHER, hb, 0.55)
		for s: int in [1, -1]:
			var ear: Vector3 = hp["ear"][s]
			_blob(o, ear, Vector3(0.012, 0.024, 0.022) * H, black, M_LEATHER, hb, 4, 10)
			var pad := ear + Vector3(0.011 * s * H, 0, 0)
			_blob(o, pad, Vector3(0.005, 0.020, 0.018) * H, Color("475263"), M_METAL, hb, 3, 10)
			_blob(o, pad + Vector3(0.003 * s * H, 0, 0), Vector3(0.003, 0.015, 0.014) * H, Color("263044"), Wear.M_RUBBER, hb, 3, 10)
			var yoke := pad + Vector3(0.004 * s, 0.014, 0) * H
			_box(o, yoke, Vector3(0.0018, 0.010, 0.004) * H, metal, M_METAL, hb)
			_box(o, pad + Vector3(0.006 * s, -0.004, 0) * H, Vector3(0.00085, 0.0012, 0.005) * H, lk.badge_col, M_CLOTH, hb)
		var cup: Vector3 = hp["cup"]
		var mouth: Vector3 = hp["mouth"]
		var mid2 := cup.lerp(mouth, 0.5) + Vector3(0.012 * H, -0.004 * H, 0)
		_tube(o, [cup, cup.lerp(mid2, 0.5), mid2, mid2.lerp(mouth, 0.5), mouth], 0.0018 * H, black, M_METAL, hb, 1.0, 6)
		_blob(o, mouth, Vector3(0.004, 0.004, 0.005) * H, Color(0.15, 0.15, 0.16), M_CLOTH, hb, 3, 8)


## Uma fita dobrada em cada lado do nó. A dobra recua na borda de
## fora e cada aba tem duas pregas onde o tecido é apertado pelo nó.
static func _bow_tie(o: MO, center: Vector3, h: float, color: Color) -> void:
	var bw := [[PEITO, 0.84], [PESCOCO, 0.16]]
	for s: int in [-1, 1]:
		var rows := []
		for step in 9:
			var row := PackedInt32Array()
			var angle := float(step) * PI * 0.25
			var width := 0.5 - 0.5 * cos(angle)
			for v in 7:
				var y := float(v - 3) / 3.0
				var lift := 0.0045 * sin(angle) + 0.0014 * cos(y * TAU) * (1.0 - width)
				var offset := Vector3(s * (0.003 + 0.031 * width), y * (0.006 + 0.009 * width), lift)
				var n := Vector3(-cos(angle) * s, 0, sin(angle)).normalized()
				row.append(o.add(center + h * offset, n, color.darkened(0.23 * (1.0 - width)), M_CLOTH, Vector2(width * 0.052, y * 0.022), bw, true))
			rows.append(row)
		o.grid(rows, false)
	_blob(o, center + Vector3.BACK * 0.002 * h, Vector3(0.007, 0.0095, 0.0065) * h, color.lightened(0.055), M_CLOTH, bw, 4, 10)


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
