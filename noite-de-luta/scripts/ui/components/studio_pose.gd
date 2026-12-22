extends Control
## Retratos estáticos. Uma única textura RGBA de Portraits para as três
## distâncias da câmera. Só o corpo e a iluminação mudam entre as poses.
## Nenhuma escrita no lutador, nos títulos ou na sequência aleatória do mundo.

enum { FACE, HALF, BELT }
const Studio := preload("res://scripts/generation/studio_portrait.gd")
const ShaderPose := preload("res://assets/portrait/poses/studio_pose.gdshader")
const ATLAS := [
	"res://assets/portrait/poses/lean.png",
	"res://assets/portrait/poses/athletic.png",
	"res://assets/portrait/poses/power.png",
	"res://assets/portrait/poses/compact.png",
]
# Mesmas quatro posturas e máscaras, com uma segunda base corporal.
const ALTERNATES := [
	"res://assets/portrait/poses/lean_alt.png",
	"res://assets/portrait/poses/athletic_alt.png",
	"res://assets/portrait/poses/power_alt.png",
	"res://assets/portrait/poses/compact_alt.png",
]
# Cada par indica o eixo cervical e a meia largura do pescoço no primeiro
# trecho de 627 px. Ordem por prancha: homem, homem com cinto, mulher, mulher com cinto.
const NECK := [
	[Vector2(314, 57), Vector2(315, 57), Vector2(316, 50), Vector2(309, 49)],
	[Vector2(317, 55), Vector2(311, 55), Vector2(316, 49), Vector2(307, 48)],
	[Vector2(316, 61), Vector2(307, 61), Vector2(317, 55), Vector2(311, 55)],
	[Vector2(312, 58), Vector2(311, 58), Vector2(314, 50), Vector2(314, 50)],
	[Vector2(314, 62), Vector2(317, 62), Vector2(317, 51), Vector2(313, 52)],
	[Vector2(311, 54), Vector2(311, 54), Vector2(315, 45), Vector2(315, 45)],
	[Vector2(311, 92), Vector2(310, 88), Vector2(311, 70), Vector2(310, 70)],
	[Vector2(307, 59), Vector2(309, 58), Vector2(313, 49), Vector2(313, 49)],
]
const BASE := [
	["c28e6b", "c7926b"], ["c08a67", "c48b62"], ["cb906d", "d5956a"], ["be8660", "cf9060"],
	["c89272", "ca916c"], ["986246", "935e40"], ["865342", "8d5941"], ["bd815d", "c4855d"],
]

const DIVIDER_SHIFT := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -12.0, 0.0]
const PROFILE_COUNT := 6 * 6 * 6 * 6


var pose := FACE
var key := 0
var texture: Texture2D
var _spec: Dictionary
var _values: Dictionary
var _waiting := false
var _shader: ShaderMaterial
var _markings := {}
## Cabeça desenhada (2D, ou visual personalizado no Realista) vai sobre o
## corpo desenhado do jogo, nunca sobre o corpo fotográfico das pranchas.
var _body: BodyView
var _world: GameWorld
var _fighter: Fighter
## Até onde o quadro mostra o corpo desenhado, em fração da altura da
## figura: rosto e peito, até o calção, e até a coxa com o cinturão.
const DRAWN_CROP := [0.29, 0.53, 0.6]


## Seis gradações por medida. Não depende da paleta, do peso, da guarda
## nem do RNG da carreira. A mesma estrutura acompanha o atleta ao subir de peso.
@warning_ignore("integer_division")
static func proportions(index: int) -> Vector4:
	return (Vector4(index % 6, index / 6 % 6, index / 36 % 6, index / 216 % 6) - Vector4.ONE * 2.5) / 2.5


## Ajustes relativos à anatomia que já leva em conta altura, gordura,
## idade e força. Sem escala global do rosto, das luvas ou do cinturão.
static func physique(index: int, build: Vector4, shape: Vector4, trunk: Vector4) -> Dictionary:
	var p := proportions(index)
	build.x *= 1.0 + 0.051 * p.x
	build.y *= 1.0 + 0.078 * p.y
	build.z *= 1.0 + 0.052 * p.z
	shape.x += 0.019 * p.x
	shape.y += 0.105 * p.w
	shape.z += 0.071 * p.w
	shape.w += 5.0 * p.z
	trunk.x *= 1.0 + 0.037 * p.y
	trunk.y -= 2.3 * p.x
	return {"build":build, "shape":shape, "trunk":trunk}


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## A foto pessoal permanece intocada na ficha. O ensaio seleciona
## o avatar do jogo e respeita a silhueta de atletas reais sem foto.
static func generated_spec(w: GameWorld, f: Fighter) -> Dictionary:
	return Portraits.spec_of(w, f, AppSettings.portrait_style)


static func parameters(f: Fighter, spec: Dictionary, relaxed := false) -> Dictionary:
	var fem := f.is_female()
	var who := int(spec.look.get("semente", spec.seed))
	var dna := VisualIdentity.resolve(who, spec.look)
	var kg := clampf(f.natural_kg, 39.0, 165.0)
	var mass := clampf(inverse_lerp(50, 74, kg) if fem else inverse_lerp(58, 118, kg), 0.0, 1.0)
	# O porte é do atleta. A escolha de ilustração muda o rosto, a pele
	# e a junção cervical, mantendo torso, postura e equipamento.
	var locks := false
	var face := FaceGen.features(who, int(spec.eth), int(spec.age), spec.look)
	var recipe := Studio.recipe(spec, face)
	var build: Vector4 = recipe.build
	var pigment: Vector3 = recipe.pigment
	var chin: float = recipe.landmarks.w
	var neck: float = recipe.neck_profile.y
	var muscle: float = recipe.physique.y
	var fat: float = recipe.physique.w
	if spec.look.has("body_kg") or spec.look.has("wt"):
		mass = lerpf(mass, recipe.physique.x, 0.49)
	if not spec.get("procedural", false):
		var style: Dictionary = PortraitView.STYLE_P[face.style]
		locks = style.get("bk", "") in ["long", "long_short", "dreads", "curly_long", "braids", "mullet"]
		chin = 0.751
		neck = (0.138 if fem else 0.158) + build.x * 0.012
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([who, "estúdio", "porte"])
	# Faixas parcialmente sobrepostas. Não transformar todo pesado em
	# fisiculturista nem todo peso-palha no mesmo manequim.
	var frame := mass + rng.randf_range(-0.152, 0.152) + (muscle - 0.53) * 0.108 + (fat - 0.19) * 0.39
	var cm := clampf(float(f.height_cm), 145.0, 220.0)
	var bmi := kg * 10000.0 / (cm * cm)
	# Os mesmos quilos numa estrutura mais alta não formam um perfil
	# pesado. Usar o porte relativo também na seleção de postura.
	frame -= smoothstep(0.56, 0.86, mass) * (1.0 - smoothstep(22.4 if fem else 24.8, 26.0 if fem else 29.5, bmi)) * 0.214
	var guard := float(hash([who, "guarda"]) % 1000) * 0.001
	var plate := 1 if (hash([who, "luvas"]) & 1) == 1 else 3
	# Há atletas de guarda alta em mais de uma categoria. Abrir a
	# distribuição dos braços evita uma única pose em cada extremo.
	var preference := float(hash([who, "postura"]) & 0xffff) / 65535.0
	var crossed := smoothstep(0.68 if fem else 0.58, 1.04, frame)
	if relaxed:
		# Na faixa estreita dos rankings os braços ficam junto ao corpo.
		plate = 1
	elif frame > 0.992 or preference < crossed * 0.77:
		plate = 2
	elif guard < (0.442 - 0.383 * smoothstep(0.065, 0.74, frame)):
		plate = 0
	# Relação entre peso habitual e estrutura, comparada à média de porte.
	# O limite da categoria não é o peso fora da balança. Alcance utiliza
	# a diferença para a estatura, sem contar a largura dos ombros duas vezes.
	var skeleton := AthleteAnatomy.measure(face, cm, f.reach_cm)
	var volumes: Dictionary = skeleton.volumes
	var expected := lerpf(21.7, 24.6, mass) if fem else lerpf(22.3, 32.1, mass)
	var stock := clampf((bmi - expected) / 5.6, -1.0, 1.0)
	var reach := clampf((float(f.reach_cm) - cm - (1.0 if fem else 3.0)) / 15.0, -1.0, 1.0)
	var strength := clampf((float(f.attrs.get("forca", 61.0)) - 61.0) * 0.026, -1.0, 1.0)
	var power := clampf((float(f.attrs.get("potencia", 59.0)) - 59.0) * 0.025, -1.0, 1.0)
	var mature := smoothstep(32.0, 57.0, float(spec.age))
	var growth := smoothstep(18.0, 26.0, float(spec.age))
	var trap: float = recipe.neck_profile.w
	var curves: Vector4 = recipe.frame
	var bulk := muscle - 0.55 + 0.13 * strength + 0.06 * power - 0.12 * mature
	var soft := clampf((fat - 0.14) / 0.39 + 0.12 * mature, -0.23, 1.0)
	var tone := clampf(0.52 + 0.48 * bulk + 0.27 * dna.cuts - 0.53 * soft + 0.051 * growth, 0.0, 1.0)
	var stature := clampf((cm - (165.0 if fem else 177.0)) / 22.0, -1, 1)
	var scale_head := (272.0 if fem else 263.0) - 8.5 * stature + rng.randf_range(-4.5, 4.5)
	scale_head *= AthleteAnatomy.cranial_scale(face) / 1.044
	var shoulder := 0.977 + 0.077 * mass - 0.028 * stature + 0.063 * build.y + 0.078 * bulk
	shoulder += clampf((skeleton.shoulder_span - (1.88 if fem else 2.15)) * 0.14, -0.035, 0.035)
	shoulder += 0.042 * stock + 0.014 * reach - 0.017 * (1.0 - growth)
	shoulder = clampf(shoulder + 0.018 * dna.upper + 0.022 * dna.delts, 0.868, 1.091)
	if fem and plate == 2:
		shoulder *= 0.955
	elif plate != 0:
		shoulder *= lerpf(0.943, 1.0, smoothstep(0.0, 0.43, mass))
	var waist := 0.954 + 0.084 * mass + rng.randf_range(-0.028, 0.028) - 0.03 * stature
	waist += 0.084 * dna.waist + 0.062 * dna.abdomen + 0.108 * soft + 0.051 * stock
	waist += clampf((volumes.waist - 0.61) * 0.21, -0.039, 0.047)
	waist = clampf(waist + 0.099 * (curves.x - 0.5) + 0.021 * mature, 0.815, 1.166)
	if not fem and plate == 2:
		# Transição gradual entre o meio-pesado e o pesado. A mesma
		# medida vale para os braços cruzados e a pose com o cinturão.
		waist *= lerpf(0.879, 1.0, smoothstep(0.655, 0.982, mass))
	var height := 1.0 + 0.037 * stature + 0.061 * float(dna.torso) + rng.randf_range(-0.012, 0.012)
	var hip := clampf(1.0 + 0.042 * stock + 0.065 * dna.hips + 0.085 * (curves.y - 0.5) + 0.055 * soft, 0.88, 1.16)
	# Envergadura, divisão entre braço e antebraço, ponto de maior
	# circunferência do bíceps e abertura relativa dos cotovelos.
	var arms := Vector4(clampf(0.77 * reach + 0.16 * stature - 0.23 * build.y, -1.0, 1.0),
		dna.arms, dna.bicep_peak, clampf(0.58 * dna.delts + 0.36 * bulk + 0.18 * power, -0.9, 0.9))
	var trunk := Vector4(hip, 8.2 * dna.neck - 6.4 * (trap - 0.37) + 2.5 * mature,
		0.6 * dna.pecs + 0.5 * (curves.z - 0.5), 0.67 * dna.lats + 0.23 * dna.ribs + 0.28 * bulk)
	var skin := Vector4(tone, soft, mature, recipe.complexion.x)
	var surface := Vector4(dna.veins, curves.w if not fem else 0.0, recipe.complexion.y, clampf(0.48 * dna.asym + 0.34 * dna.slope, -0.84, 0.84))
	var contrast := 0.362 * (tone - 0.44) + rng.randf_range(-0.038, 0.043) - 0.11 * soft
	# Controles regionais de caixa torácica, braços, antebraço e altura
	# da cintura. Cada uma dessas medidas se dissolve antes do pescoço.
	var shape := Vector4(0.026 * dna.pecs + 0.028 * dna.lats + 0.014 * dna.ribs,
		0.104 * dna.biceps + 0.068 * dna.triceps + 0.123 * bulk + 0.054 * stock,
		0.124 * dna.forearms + 0.059 * dna.wrists + 0.104 * bulk, 17.0 * dna.waist_height)
	# Escala do bíceps idêntica à leitura de volume no esqueleto.
	var arm_adjust := clampf((skeleton.arm_radius - (0.218 if fem else 0.236)) * 1.12, -0.089, 0.084)
	shape.y += arm_adjust
	shape.z += 0.78 * arm_adjust
	# As placas femininas já trazem deltoides largos e antebraços em
	# contração. Calibrar pela massa magra por altura e pela ossatura,
	# mantendo a variação de tecidos, quadril e cintura independente.
	var contour := Vector4.ZERO
	if fem:
		var lean := clampf((bmi * (1.0 - fat) - 17.65) / 4.2, -1.0, 1.0)
		var upper := clampf(0.45 * lean + 0.65 * bulk + 0.29 * dna.upper + 0.14 * strength, -1.0, 1.0)
		var bone := clampf((skeleton.shoulder_span - 1.88) * 3.7, -1.0, 1.0)
		var pelvis := clampf((volumes.hips - 0.745) * 4.6, -1.0, 1.0)
		var crossed_arms := float(plate == 2)
		scale_head *= 0.929
		shoulder *= 0.907 + 0.024 * lean + 0.014 * bone - 0.018 * crossed_arms
		shoulder = clampf(shoulder, 0.798, 0.991)
		waist = clampf(waist * (0.929 - 0.046 * crossed_arms) + 0.025 * soft, 0.786, 1.074)
		hip = clampf(hip * 0.959 + 0.032 * pelvis - 0.034 * crossed_arms, 0.844, 1.084)
		# Combinar encaixe torácico e inserção dos membros. A espessura
		# da parede abdominal não aumenta automaticamente o braço.
		shape.x = clampf(shape.x + 0.029 * (curves.z - 0.5), -0.067, 0.063)
		shape.y = clampf(shape.y + 0.075 * upper - 0.153, -0.358, 0.095)
		shape.z = clampf(shape.z + 0.051 * upper - 0.109, -0.298, 0.098)
		arms.w = clampf(arms.w + 0.22 * upper - 0.31, -0.88, 0.58)
		trunk.x = hip
		trunk.y += 2.2 * (bone - upper) + 1.9 * stature
		trunk.w = clampf(trunk.w + 0.26 * upper - 0.09, -1.0, 0.93)
		skin.x = clampf(tone - 0.101 + 0.072 * lean, 0.045, 0.93)
		contrast -= 0.059 - 0.026 * upper
		contour = Vector4(upper, clampf(soft, 0.0, 1.0), bone, pelvis)
	# A altura das costelas, a distribuição de tecido abdominal e a
	# inclinação do quadril variam separadas da largura dos ombros.
	var anatomy := Vector4(
		clampf(0.72 * dna.ribs - 0.27 * dna.torso + 0.23 * bulk, -1.0, 1.0),
		clampf(0.67 * dna.abdomen + 0.31 * stock + 0.55 * soft, -1.0, 1.0),
		clampf(0.5 * dna.asym + rng.randf_range(-0.58, 0.58), -1.0, 1.0),
		clampf(0.61 * dna.upper - 0.27 * dna.lower + 0.34 * power, -1.0, 1.0))
	var guard_pose := Vector4(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0),
		rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
	var profile := posmod(hash([who, "estrutura corporal"]), PROFILE_COUNT)
	var measurements := physique(profile, Vector4(shoulder, waist, height, contrast), shape, trunk)
	# A versão de ombros largos favorece os pesos maiores, a mais esguia
	# favorece os leves. Cada atleta carrega somente a prancha usada.
	var chance := [0.24 + 0.56 * mass, 0.74 - 0.53 * mass, 0.26 + 0.34 * mass, 0.30]
	var alternate := not relaxed and (hash([who, "ensaio corporal"]) & 65535) < 65536.0 * float(chance[plate])
	return {"profile":profile, "alternate":alternate, "who": who, "fem": int(fem), "locks": locks, "drawn": not spec.get("procedural", false), "pigment": pigment, "chin": chin, "neck": neck, "head": scale_head,
		"sheet": plate, "build": measurements.build, "slope": build.z, "southpaw": f.southpaw,
		"arms": arms, "trunk": measurements.trunk, "skin": skin, "surface": surface,
		"anatomy": anatomy, "guard_pose": guard_pose, "contour": contour, "top_style": recipe.surface.w,
		"braids": recipe.braids if spec.get("procedural", false) or Studio._plaits(face) > 0 else Vector4.ZERO,
		"plait_root": recipe.plait_root, "plait_trim": recipe.plait_trim, "hair": recipe.hair,
		"shape": measurements.shape, "paint": rng.randf_range(0.34, 0.72), "gear": _rgb(spec.gear), "trim": _rgb(spec.trim)}


func setup(w: GameWorld, f: Fighter, mode: int = FACE, preview := false, relaxed := false) -> Control:
	_release()
	_markings.clear()
	_spec = generated_spec(w, f)
	if _spec.get("photo_only", false):
		if _body != null:
			_body.queue_free()
			_body = null
		_values = {}
		_shader = null
		material = null
		texture = Portraits.SILHOUETTE
		queue_redraw()
		return self
	if preview:
		_spec.temp = true
	_values = parameters(f, _spec, relaxed)
	_world = w
	_fighter = f
	if _values.drawn:
		_setup_drawn(w, f)
		set_pose(mode)
		return self
	if _body != null:
		_body.queue_free()
		_body = null
	_shader = ShaderMaterial.new()
	_shader.shader = ShaderPose
	_shader.set_shader_parameter(&"bodies", load((ALTERNATES if _values.alternate else ATLAS)[_values.sheet]))
	if _values.braids.w > 0.0:
		var page := mini(int(_values.plait_root.w), Studio.PAGES[1].size() - 1)
		if page > 1 and not ResourceLoader.exists(Studio.PAGES[1][page]):
			page = 1
		_shader.set_shader_parameter(&"plait_map", load(Studio.PAGES[1][page]))
	var kit := Wardrobe.fight_kit(w,f)
	var print_map := preload("res://scripts/ui/fight2d/kit_print.gd").get_pattern(kit.pattern,kit.width)
	_shader.set_shader_parameter(&"print_map",print_map)
	_shader.set_shader_parameter(&"thread",_rgb(kit.thread))
	var length := float(Rig2D.DrapeMotion.PANEL_LENGTH[Wardrobe.CUT_IDS[kit.cut]])
	_shader.set_shader_parameter(&"shorts_cut",Vector4(length,float(kit.band),float(kit.stripe),float(print_map != null)))
	material = _shader
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	set_pose(mode)
	if is_inside_tree():
		_retry()
	return self


func _setup_drawn(w: GameWorld, f: Fighter) -> void:
	material = null
	_shader = null
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	if _body == null:
		_body = BodyView.new()
		_body.name = "DrawnBody"
		_body.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_body)
	_body.live = false
	if w != null:
		_body.set_fighter(w, f)
	else:
		# Prévias sem carreira (testes e folhas): o mesmo visual do atleta.
		_body.face_seed = int(f.look.get("semente", f.face_seed))
		_body.eth = int(f.look.get("base_visual", f.eth))
		_body.age = int(_spec.get("age", 28))
		_body.look = f.look
		_body.height_cm = f.height_cm
		_body.reach_cm = f.reach_cm
	_body.ref_cm = f.height_cm
	_layout_drawn()


## O corpo desenhado inteiro fica atrás do quadro, com o topo do cabelo
## logo abaixo da borda; o quadro recorta no peito, no calção ou na coxa.
func _layout_drawn() -> void:
	if _body == null or size.x < 4.0 or size.y < 4.0:
		return
	var margin := size.y * (0.085 if pose == FACE else 0.04)
	var frac: float = DRAWN_CROP[pose]
	var tall := (size.y - margin) / (frac * 0.97)
	_body.size = Vector2(size.x, tall)
	_body.position = Vector2(0.0, margin - tall * 0.015)
	_body.queue_redraw()


func set_pose(value: int) -> void:
	pose = clampi(value, FACE, BELT)
	if _values.is_empty():
		return
	if _body != null:
		_body.belt = pose == BELT
		_layout_drawn()
		queue_redraw()
		return
	var m := _values
	var plate := int(m.sheet)
	var fem := int(m.fem)
	var prize := int(pose == BELT)
	var source := plate + (4 if m.alternate else 0)
	var neck: Vector2 = NECK[source][fem * 2 + prize]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([m.who, "fotografia", pose])
	# A posição no estúdio pode variar. A mão que segura o cinturão
	# e a lateralidade do atleta permanecem as mesmas no ensaio.
	var side := -1.0 if m.southpaw else 1.0
	if hash([m.who, "lado do estúdio"]) % 5 < 2:
		side *= -1.0
	var angle := rng.randf_range(-0.021, 0.021)
	var roll := rng.randf_range(-0.027, 0.027) + (0.018 * side if prize else 0.0)
	var slope: float = rng.randf_range(-0.043, 0.043) + m.slope * 0.015 + m.surface.w * 0.011
	var stance := Vector4(side, roll, slope, rng.randf_range(-11.0, 11.0) + angle * 189.0)
	var light := Vector4(rng.randf_range(-0.115, 0.10), rng.randf_range(0.974, 1.027), rng.randf_range(0.04, 0.16), m.paint)
	# A placa, as luvas e o braço escondem partes diferentes a cada pose.
	if not _markings.has(prize):
		_markings[prize] = preload("res://scripts/ui/components/studio_ink.gd").make(_spec, plate, prize == 1, side)
	var ink: Texture2D = _markings.get(prize)
	var uniforms := {
		"divider_shift": DIVIDER_SHIFT[source],
		"markings": ink, "has_ink": ink != null, "rashguard": plate == 3 and m.alternate,
		"framing": Studio.FRAMING, "quadrant": Vector2(prize, fem), "plate": plate, "collar": Vector4(m.chin, m.neck, neck.x, neck.y),
		"pigment": m.pigment, "drawn": m.drawn, "locks": m.locks, "reference": _rgb(Color(BASE[source][fem])),
		"arms": m.arms, "trunk": m.trunk, "dermis": m.skin, "surface": m.surface,
		"anatomy": m.anatomy, "guard_pose": m.guard_pose, "contour": m.contour, "top_style": m.top_style,
		"braids": m.braids, "plait_root": m.plait_root, "plait_trim": m.plait_trim, "plait_color": m.hair,
		"piping": m.trim, "garment": m.gear, "studio": light, "stance": stance, "build": m.build, "shape": m.shape,
	}
	for k: String in uniforms:
		_shader.set_shader_parameter(k, uniforms[k])
	queue_redraw()


func _enter_tree() -> void:
	_retry()
	if _body != null:
		_layout_drawn.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _body != null:
		_layout_drawn()


func _exit_tree() -> void:
	_release()


func _release() -> void:
	if _waiting:
		Portraits.release(key, self)
	_waiting = false
	texture = null


func _retry() -> void:
	if _spec.is_empty() or not is_inside_tree() or _body != null:
		return
	key = Portraits.want(_spec, 220, self)
	texture = Portraits.texture(key)
	_waiting = texture == null
	queue_redraw()


func _on_texture(tex: Texture2D) -> void:
	texture = tex
	_waiting = false
	queue_redraw()


func _draw() -> void:
	if _body != null or texture == null or texture.has_meta(&"photograph") or size.x < 4.0 or size.y < 4.0:
		return
	if texture == Portraits.SILHOUETTE:
		var side := minf(size.x, size.y)
		var square := Vector2.ONE * side
		draw_texture_rect(texture, Rect2((size - square) * 0.5, square), false)
		return
	# Uma escala isotrópica. Cortes de foto verticais, quadrados e de
	# cartaz nunca alteram a proporção do rosto.
	# O desenho deixa mais respiro lateral ao redor da cabeça que a
	# fotografia. Compensar nos dois eixos, sem alargar a mandíbula.
	var head := float(_values.head) * (1.067 if _values.drawn else 1.0)
	var crown := head * (float(_values.chin) + 0.033)
	var fit := 0.306 if _values.sheet == 0 else 0.366
	var frame := Vector2(head * 1.14, crown + fit * head)
	if pose == FACE and not _values.drawn:
		# A mesma proporção de crânio e busto da foto quadrada da ficha.
		frame = Vector2.ONE * head / Studio.FRAMING.x
	if pose == FACE:
		# Em janelas largas o tronco deve alcançar as duas bordas.
		# A abertura lateral não muda a escala da cabeça.
		frame.x = maxf(frame.x, frame.y * size.aspect())
	if pose != FACE:
		var torso := float(_values.build.z) * (502.0 if pose == BELT else 609.0)
		frame = Vector2(700.0, crown + torso)
	var extent := frame * minf(size.x / frame.x, size.y / frame.y)
	var p := (size - extent) * 0.5
	_shader.set_shader_parameter(&"crop", Vector4(frame.x, frame.y, crown, head))
	draw_texture_rect(texture, Rect2(p, extent), false)


## Atalho na prévia do editor. O botão recebe callback para
## resolver o rascunho no instante do toque, inclusive durante a comparação.
static func mount(host: Control, cb: Callable, margin := 8) -> void:
	var b := UIKit.button(I18n.t("3 poses"), "GhostButton", cb, "swap")
	b.name = "StudioPoses"
	b.accessibility_name = I18n.t("Abrir os três retratos de estúdio")
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override(&"font_size", 18)
	b.add_theme_constant_override(&"icon_max_width", 19)
	b.expand_icon = true
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(130, 52)
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for state: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("111319cc") if state == "normal" else Color("9e1829")
		style.content_margin_left = 8.0
		style.content_margin_right = 8.0
		b.add_theme_stylebox_override(state, style)
		b.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Color.WHITE)
		b.add_theme_color_override("icon_normal_color" if state == "normal" else "icon_" + state + "_color", Color.WHITE)
	host.add_child(b)
	b.z_index = 1
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# O tema final só é herdado ao entrar na árvore. Usar margens explícitas
	# evita medir o ícone na escala de outro monitor e cortar o alvo de toque.
	b.offset_right = -margin
	b.offset_bottom = -margin
	b.offset_left = -margin - b.custom_minimum_size.x
	b.offset_top = -margin - b.custom_minimum_size.y


static func _background(host: Control) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.texture_filter = TEXTURE_FILTER_LINEAR
	image.mouse_filter = MOUSE_FILTER_IGNORE
	host.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return image


static func _light(bg: TextureRect, index: int) -> void:
	var kind := "dourado" if index == BELT else "vermelho"
	bg.texture = load("res://assets/ui/profile/ficha-%s.jpg" % kind)
	bg.modulate = Color("796f80") if index == FACE else Color("bdb9bd")


## O PNG é feito em um quadro fora da tela, com o mesmo material da foto
## selecionada. Não captura a interface, barras, notificações ou dados da carreira.
func capture() -> Image:
	if _body != null:
		return await _capture_drawn()
	if texture == null or texture == Portraits.SILHOUETTE or texture.has_meta(&"photograph") or not is_inside_tree():
		return null
	var vp := SubViewport.new()
	vp.size = Vector2i(1080, 1350)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	_light(_background(vp_as_stage(vp)), pose)
	var picture = new()
	picture.size = vp.size
	picture.texture_filter = TEXTURE_FILTER_LINEAR
	picture._values = _values
	picture._shader = _shader.duplicate()
	picture.material = picture._shader
	picture.pose = pose
	picture.texture = texture
	vp.add_child(picture)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return null
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


static func vp_as_stage(vp: SubViewport) -> Control:
	var canvas := Control.new()
	canvas.size = vp.size
	vp.add_child(canvas)
	return canvas


static func write_png(path: String, img: Image) -> bool:
	if img == null or img.is_empty() or path.is_empty():
		return false
	# O seletor nativo do Android pode devolver um URI sem extensão.
	if not path.begins_with("content://") and path.get_extension().to_lower() != "png":
		if not path.get_extension().is_empty() or FileAccess.file_exists(path + ".png"):
			return false
		path += ".png"
	var data := img.save_png_to_buffer()
	if data.is_empty():
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_buffer(data)
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	return ok


func _capture_drawn() -> Image:
	if not is_inside_tree() or _fighter == null:
		return null
	var vp := SubViewport.new()
	vp.size = Vector2i(1080, 1350)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	_light(_background(vp_as_stage(vp)), pose)
	var picture = new()
	picture.size = vp.size
	vp.add_child(picture)
	picture.setup(_world, _fighter, pose)
	# Sem a thread: a cabeça sai pronta no primeiro desenho do quadro.
	picture._body.live = true
	picture._layout_drawn()
	for i in 3:
		await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return null
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


func _save(label: String, button: Button) -> void:
	if texture == null and _body == null:
		UIManager.toast(I18n.t("Aguarde o retrato ficar pronto."))
		return
	button.disabled = true
	var suffix: String = ["rosto", "meio-corpo", "cinturao"][pose]
	var image := await capture()
	if not is_instance_valid(button) or not is_inside_tree():
		return
	button.disabled = false
	if image == null:
		UIManager.toast(I18n.t("Não foi possível preparar o retrato."), UIColors.RED)
		return
	var picker := FileDialog.new()
	picker.title = I18n.t("Salvar retrato")
	picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.use_native_dialog = DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)
	picker.add_filter("*.png", "PNG")
	add_child(picker)
	var pictures := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if DirAccess.dir_exists_absolute(pictures):
		picker.current_dir = pictures
	picker.current_file = "CagePulse-%s-%s.png" % [label.validate_filename().replace(" ", "-").left(44), suffix]
	picker.file_selected.connect(func(path: String):
		var ok := write_png(path, image)
		UIManager.toast(I18n.t("Imagem salva.") if ok else I18n.t("Não foi possível salvar a imagem."), UIColors.GREEN if ok else UIColors.RED)
		picker.queue_free())
	picker.canceled.connect(picker.queue_free)
	picker.popup_centered_ratio(0.84)


static func open(w: GameWorld, f: Fighter, mode: int = HALF, preview := false) -> void:
	if f == null or UIManager.has_modal() or RealPhotos.needs_silhouette(f, w):
		return
	var viewport := UIManager.get_viewport().get_visible_rect().size
	var wide := viewport.x > viewport.y and viewport.x > 615.0
	var panel := BoxContainer.new()
	panel.vertical = not wide
	panel.name = "StudioSession"
	panel.set_meta(&"pc_wide", true)
	panel.add_theme_constant_override("separation", 14 if wide else 8)
	var box: BoxContainer = UIKit.vbox(8) if wide else panel
	var title := UIKit.label(f.display_name(), "H2", true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_child(title)
	var stage := Control.new()
	stage.clip_contents = true
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size.y = clampf(viewport.y - (192 if wide else 365), 175.0, 780.0)
	panel.add_child(stage)
	if wide:
		box.custom_minimum_size.x = 258 if UIManager.main.get("desktop") != null else 224
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_child(box)
	var bg := _background(stage)
	var pic = new()
	pic.name = "StudioPose"
	pic.setup(w, f, mode, preview)
	stage.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var choose := func(value: String):
		var index := int(value)
		pic.set_pose(index)
		_light(bg, index)
	_light(bg, mode)
	var choices := UIKit.segment([["1", "Meio corpo"], ["0", "Rosto"], ["2", "Cinturão"]], str(mode), choose)
	if wide:
		var row := choices.get_child(0)
		var vertical := UIKit.vbox(5)
		choices.add_child(vertical)
		for button: Button in row.get_children():
			button.reparent(vertical, false)
		row.free()
	choices.name = "StudioFrames"
	box.add_child(choices)
	var caption := UIKit.label(I18n.t("Ensaio de estúdio"), "Small")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(caption)
	var actions: BoxContainer = UIKit.vbox(8) if wide else UIKit.hbox(8)
	var save := UIKit.button(I18n.t("Salvar PNG"), "InkButton")
	save.name = "StudioSave"
	save.pressed.connect(pic._save.bind(f.display_name(), save))
	var close := UIKit.button(I18n.t("Fechar"), "GhostButton", UIManager.close_modal)
	close.name = "StudioClose"
	for action: Button in [save, close]:
		action.custom_minimum_size.y = 54
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.add_theme_font_size_override(&"font_size", 22)
		actions.add_child(action)
	box.add_child(actions)
	UIManager.show_modal(panel)
	for button: Button in choices.find_children("*", "Button", true, false):
		if button.button_pressed:
			button.grab_focus.call_deferred()
