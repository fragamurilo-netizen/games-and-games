extends SceneTree
## As criações da Oficina num atleta: vestir, gravar no save, ler de volta, passar para outro e devolver o que
## ele tinha. Vale para os tipos que moram no atleta (Workshop.WORN); o rosto ganha provas a mais, porque é lido
## pelo retrato, pelo desenho e pela cabeça da luta 3D, e o corpo também, porque leva as proporções de quem o emprestou.
## godot --headless --path . --script res://tools/oficina_atleta_test.gd

const Studio := preload("res://scripts/generation/studio_portrait.gd")
const Casting := preload("res://scripts/generation/portrait_cast.gd")
const Sample := preload("res://tools/career_editor_probe.gd")
const Preset := preload("res://scripts/systems/athlete_preset.gd")

const BONES := ["face_shape", "chin_type", "eye_shape", "eye_i", "nose_type", "mouth_type", "ear_type"]

var _done := 0
var _bad := 0
var _w: GameWorld


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, words: String) -> void:
	_done += 1
	if not ok:
		_bad += 1
		print("  FALHOU: ", words)


func _run() -> void:
	AppSettings.sound = false
	_w = Sample.scene_world()
	for kind: String in Workshop.WORN:
		_kind(kind)
	_bodies()
	_faces()
	_looks_elsewhere()
	_models()
	_traits()
	print("oficina no atleta: %d conferências, falhas: %d" % [_done, _bad])
	quit(1 if _bad > 0 else 0)


## O atleta depois de gravado e aberto de novo.
static func saved(f: Fighter) -> Fighter:
	return Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))


static func _print(f: Fighter) -> String:
	return JSON.stringify(saved(f).to_dict(), "", true)


func _kind(kind: String) -> void:
	var rows := Workshop.presets(kind).map(func(r: Dictionary) -> Dictionary: return r.dados)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8128
	for n in 12:
		var d := DesignSpec.full(Workshop.fields(kind), rows[rng.randi() % rows.size()] if not rows.is_empty() else {})
		if kind == "rosto":
			d["sexo"] = "f" if n % 2 == 1 else "m"
			d["tipo"] = ["foto", "montagem", "desenho"][n % 3]
			FaceDesign.settle(d, "sexo")
			FaceDesign.settle(d, "tipo")
		for g: String in DesignSpec.groups(Workshop.fields(kind)):
			d = Workshop.shuffle(kind, g, rng, d)
		rows.append(Workshop.clean(kind, d))
	for i in rows.size():
		var d: Dictionary = Workshop.clean(kind, rows[i])
		var name_ := "%s %d" % [kind, i]
		check(d == Workshop.clean(kind, d), name_ + ": limpar duas vezes dá o mesmo")
		check(JSON.stringify(Workshop.clean(kind, JSON.parse_string(JSON.stringify(d))), "", true) == JSON.stringify(d, "", true), name_ + ": o arquivo devolve a mesma criação")
		var f := Workshop.sample(d.get("sexo", "m"))
		f.look["sh_c"] = 2
		var before := _print(f)
		check(not Workshop.has_own(kind, f), name_ + ": o atleta começa sem nada")
		Workshop.put_on(kind, f, d)
		if d.is_empty():
			continue
		check(Workshop.has_own(kind, f), name_ + ": a criação fica no atleta")
		f = saved(f)
		var got := Workshop.taken_from(kind, f, _w)
		_same(kind, name_, d, got)
		Workshop.put_on(kind, f, {})
		check(_print(f) == before, name_ + ": tirar devolve o atleta de antes")
	print(kind, ": ", rows.size(), " criações")


## O que o atleta devolve é o que foi posto. O rosto é lido de volta da cara dele: as réguas admitem um fio.
func _same(kind: String, name_: String, d: Dictionary, got: Dictionary) -> void:
	if kind == "noite":
		# O que a criação não diz continua sendo o do atleta (a música do estilo, a encarada).
		for k: String in d:
			check(JSON.stringify(got.get(k)) == JSON.stringify(d[k]), "%s: %s volta igual (%s, %s)" % [name_, k, d[k], got.get(k)])
		return
	if kind == "corpo":
		# As proporções de nascença vêm junto na cópia, e o que é padrão na ficha vem escrito como o atleta tem.
		check(not (got.get(BodyDesign.BASE, {}) as Dictionary).is_empty(), name_ + ": a cópia leva as proporções dele")
		var a := BodyDesign.full(d)
		var b := BodyDesign.full(got)
		for f: Dictionary in BodyDesign.fields():
			if f.k != BodyDesign.BASE and DesignSpec.visible(f, a):
				check(FaceDesign._alike(a[f.k], b[f.k]), "%s: %s volta igual (%s, %s)" % [name_, f.k, a[f.k], b[f.k]])
		return
	if kind == "tinta":
		# As escolhas sobre as tatuagens antigas são do atleta que veste, não da criação.
		check(FaceDesign._alike(InkDesign.full(d).pecas, InkDesign.full(got).pecas), "%s: volta igual\n      %s\n      %s" % [name_, d, got])
		return
	if kind != "rosto":
		check(JSON.stringify(got, "", true) == JSON.stringify(d, "", true), "%s: volta igual\n      %s\n      %s" % [name_, d, got])
		return
	var a := FaceDesign.full(d)
	var b := FaceDesign.full(got)
	for f: Dictionary in FaceDesign.fields():
		if f.k in ["bt"] or not DesignSpec.visible(f, a):
			continue
		var close: bool = absf(float(a[f.k]) - float(b[f.k])) < 0.011 * maxf(1.0, float(f.max) - float(f.min)) if f.tipo == "num" else DesignSpec.same(a[f.k], b[f.k]) or a[f.k] == b[f.k]
		check(close, "%s: %s volta igual (%s, %s)" % [name_, f.k, a[f.k], b[f.k]])


# --- Corpo -------------------------------------------------------------------------------------

func _frame(f: Fighter) -> Dictionary:
	return Rig2D.from_fighter(_w, f, 1.0).face.get("anatomy", {})


static func _gap(a: Dictionary, b: Dictionary) -> float:
	var worst := 0.0
	for k: String in a:
		if k == "form":
			continue
		if a[k] is Array:
			for i in (a[k] as Array).size():
				worst = maxf(worst, absf(float(a[k][i]) - float((b.get(k, a[k]) as Array)[i])) * 0.001)
		else:
			worst = maxf(worst, absf(float(a[k]) - float(b.get(k, 99.0))))
	return worst


## Copiar o corpo de um atleta dá as mesmas proporções em outro, do outro tamanho; e editar o dele não o muda.
func _bodies() -> void:
	var folk := _people(24)
	for i in folk.size():
		var f := folk[i]
		f.look["ms"] = 0.3 + 0.03 * (i % 20)
		f.look["bf"] = 0.06 + 0.012 * (i % 17)
		var name_ := "corpo de %d" % i
		var was := _print(f)
		var mine := BodyDesign.own(f, _w)
		check(_print(f) == was, name_ + ": ler não muda o atleta")
		var same := Workshop.double_of(f)
		BodyDesign.put_on(same, mine)
		check([same.height_cm, same.reach_cm] == [f.height_cm, f.reach_cm] and absf(same.natural_kg - f.natural_kg) <= 0.26, name_ + ": gravar sem mexer mantém o tamanho")
		check(_gap(_frame(f), _frame(same)) < 0.002, "%s: gravar sem mexer mantém o corpo (%.4f)" % [name_, _gap(_frame(f), _frame(same))])
		# Com réguas em cima, copiado para quem é de outro tamanho e mesmo sexo.
		var drawn := mine.duplicate(true)
		drawn["c_ombros"] = 0.6
		drawn["c_cintura"] = -0.5
		drawn["c_coxa"] = 0.4
		BodyDesign.put_on(same, drawn)
		var taken := BodyDesign.taken_from(same, _w)
		check(not ["altura", "envergadura", "peso", "dono"].any(func(k: String) -> bool: return taken.has(k)), name_ + ": a cópia não leva altura nem peso")
		var other: Fighter = folk[(i + 3) % folk.size()]
		if other.sex != f.sex:
			other = folk[(i + 9) % folk.size()]
		var into := Workshop.double_of(other)
		BodyDesign.put_on(into, taken)
		check(into.height_cm == other.height_cm and is_equal_approx(into.natural_kg, other.natural_kg), name_ + ": quem recebe mantém o tamanho")
		into = saved(into)
		check(into.look.get(Sculpt.BODY) == same.look.get(Sculpt.BODY), name_ + ": as réguas vão junto")
		var a := _frame(same)
		var b := _frame(into)
		check(_gap(a, b) < 0.003, "%s: copiado dá as mesmas proporções (%.4f)" % [name_, _gap(a, b)])
		BodyDesign.put_on(same, {})
		check(_print(same) == was, name_ + ": voltar ao de nascença")
	var limits := BodyDesign.limits(Workshop.sample("m"))
	check(limits.peso.x < limits.peso.y and limits.envergadura.x < limits.envergadura.y, "corpo: pontas de peso e envergadura")
	for p: Array in BodyDesign.presets():
		for k: String in p[2]:
			check(not DesignSpec.field(BodyDesign.fields(), k).is_empty(), "corpo pronto %s: a régua %s existe" % [p[0], k])
	print("corpo: ", folk.size(), " atletas copiados, ", BodyDesign.presets().size(), " prontos")


# --- Rosto -------------------------------------------------------------------------------------

## Gente gerada do jeito do jogo, de origens, idades e sexos diferentes, com a pessoa fotografada de cada um.
func _people(n: int) -> Array[Fighter]:
	var out: Array[Fighter] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for i in n:
		var f := Workshop.sample("f" if i % 3 == 2 else "m")
		f.id = 90000 + i
		f.face_seed = rng.randi()
		f.eth = i % FaceGen.ETH_COUNT
		f.birth_year = 2026 - rng.randi_range(20, 40)
		if f.sex == "f":
			f.look["fem"] = 1
		f.look["wt"] = 0.5
		if i % 5 == 3:
			f.look["cu"] = ["dag", "jp"][i % 2]
		VisualIdentity.assign(_w, f)
		if i % 4 != 1:
			Casting.assign(_w, f)
		out.append(f)
	return out


static func _spec(f: Fighter, w: GameWorld) -> Dictionary:
	var look := RealPhotos.portrait_look(f, w).duplicate()
	look["fem"] = int(f.is_female())
	return {"seed": f.face_seed, "eth": f.eth, "age": w.age_of(f), "look": look}


func _faces() -> void:
	var worst := 0.0
	var all := 0.0
	var counted := 0
	for f: Fighter in _people(44):
		var d := FaceDesign.taken_from(f, _w)
		var words := "%d (%s, %s, origem %d)" % [f.id, d.tipo, d.sexo, f.eth]
		check(d.sexo == f.sex, words + ": sexo")
		var twin := saved(f)
		FaceDesign.put_on(twin, d)
		var a := Studio.recipe(_spec(f, _w))
		var b := Studio.recipe(_spec(twin, _w))
		check(a.has("pessoa") == b.has("pessoa"), words + ": foto continua foto")
		if a.has("pessoa"):
			check(a.pessoa.id == b.pessoa.id and a.pessoa.flip == b.pessoa.flip and a.pessoa.other == b.pessoa.other, words + ": a mesma pessoa")
		else:
			check(a.parts == b.parts, words + ": as mesmas cabeças")
			check(a.cap == b.cap and a.whiskers == b.whiskers and (f.is_female() or _close(a.beard, b.beard)), "%s: o mesmo corte e a mesma barba (%s %s, %s %s)" % [words, a.cap, b.cap, a.beard, b.beard])
		for k: String in a.values:
			var gap := absf(float(a.values[k]) - float(b.values.get(k, 0.0)))
			worst = maxf(worst, gap)
			all += gap
			counted += 1
			if gap > 0.15:
				print("    longe: ", words, " ", k, " ", a.values[k], " ", b.values.get(k))
		var x := FaceGen.features(f.face_seed, f.eth, _w.age_of(f), f.look)
		var y := FaceGen.features(twin.face_seed, twin.eth, _w.age_of(twin), twin.look)
		for k: String in ["style", "beard", "hair_i", "tattoo", "brow_type"]:
			check(x[k] == y[k], "%s: %s no desenho (%s, %s)" % [words, k, x[k], y[k]])
		# Os ossos do retrato de estúdio são os dos 28 anos (FaceDesign.taken_from).
		if d.tipo != "desenho":
			x = FaceGen.features(f.face_seed, f.eth, 28, f.look)
			y = FaceGen.features(twin.face_seed, twin.eth, 28, twin.look)
		for k: String in BONES:
			check(x[k] == y[k], "%s: %s no desenho (%s, %s)" % [words, k, x[k], y[k]])
		for k: String in x.anatomy:
			check(DesignSpec.same(x.anatomy[k], y.anatomy[k]), "%s: o corpo não muda (%s: %s, %s)" % [words, k, x.anatomy[k], y.anatomy[k]])
		check(_near(x.skin, y.skin), "%s: a pele não muda (%s, %s)" % [words, x.skin, y.skin])
	print("medida do rosto copiado: maior diferença %.3f, média %.4f (régua de -1,7 a 1,7)" % [worst, all / maxf(1.0, counted)])


## "Meus modelos" leva o rosto que se vê na tela, e quem recebe o modelo aparece com ele.
func _models() -> void:
	var people := _people(24)
	for i in 12:
		var from := people[i]
		var to := Workshop.sample(from.sex)
		to.id = 91000 + i
		to.birth_year = from.birth_year
		VisualIdentity.assign(_w, to)
		var p := Preset.decode(JSON.stringify(Preset.capture(_w, from)))
		check(not p.is_empty(), "modelo de %d: abre de novo" % from.id)
		if p.is_empty():
			continue
		RosterLook.apply({"visual": p.visual}, to)
		VisualIdentity.sync(to)
		var a := Studio.recipe(_spec(from, _w))
		var b := Studio.recipe(_spec(saved(to), _w))
		check(a.has("pessoa") == b.has("pessoa"), "modelo de %d: foto continua foto" % from.id)
		if a.has("pessoa") and b.has("pessoa"):
			check(a.pessoa.id == b.pessoa.id and a.pessoa.flip == b.pessoa.flip and a.pessoa.other == b.pessoa.other, "modelo de %d: a mesma pessoa" % from.id)
		else:
			check(a.parts == b.parts and a.cap == b.cap and a.whiskers == b.whiskers, "modelo de %d: as mesmas cabeças" % from.id)


## Cada opção das grades da montagem mexe no retrato, e o rosto sorteado não dobra a malha sobre ela mesma.
func _traits() -> void:
	var Heads: Script = load("res://scripts/generation/face_bank.gd")
	var heads := {"m": 12, "f": 120}
	for k: String in ["fs", "cn", "es", "bw", "ns", "mt", "er", "ex"]:
		var plain := {}
		var n := 0
		for op: Array in DesignSpec.field(FaceDesign.fields(), k).ops:
			n += 1
			for sex: String in (["m", "f"] if n == 1 else [["m", "f"][n % 2]]):
				var d := {"tipo": "montagem", "sexo": sex, "forte": true, k: op[0]}
				for part: String in FaceDesign.DONORS:
					d[part] = heads[sex]
				var r := _recipe(d)
				var pts: PackedVector2Array = Heads.mesh_of(r)
				if n == 1:
					plain[sex] = [pts, r]
					continue
				var most := 0.0
				for i in pts.size():
					most = maxf(most, pts[i].distance_to(plain[sex][0][i]))
				var other: Dictionary = plain[sex][1]
				check(most > 2.0 or r.lids != other.lids or r.mentum != other.mentum, "%s %s não muda o rosto (%.1f px)" % [k, op[1], most])
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var folded := 0
	for n in 120:
		var d := DesignSpec.full(FaceDesign.fields(), {})
		d["tipo"] = "montagem"
		d["sexo"] = ["m", "f"][n % 2]
		FaceDesign.settle(d, "sexo")
		for g: String in DesignSpec.groups(FaceDesign.fields()):
			d = Workshop.shuffle("rosto", g, rng, d)
		d["tipo"] = "montagem"
		d["forte"] = true
		var pts: PackedVector2Array = Heads.mesh_of(_recipe(d))
		for t: int in Heads._skin:
			var at := [Heads.triangles[t], Heads.triangles[t + 1], Heads.triangles[t + 2]]
			var was: float = (Heads.canon[at[1]] - Heads.canon[at[0]]).cross(Heads.canon[at[2]] - Heads.canon[at[0]])
			if absf(was) > 200.0 and (pts[at[1]] - pts[at[0]]).cross(pts[at[2]] - pts[at[0]]) * signf(was) < 0.0:
				folded += 1
				break
	print("malha dobrada em %d de 120 rostos sorteados" % folded)
	check(folded <= 3, "rostos sorteados com a malha dobrada: %d" % folded)


func _recipe(d: Dictionary) -> Dictionary:
	return Studio.recipe(_spec(FaceDesign.model(d), _w))


static func _close(a: Vector4, b: Vector4) -> bool:
	return (a - b).length() < 0.03


static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.004


## O mesmo corpo. O arquivo do save guarda o decimal por extenso e pode mudar o último dígito de um número.
static func _same_body(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k: Variant in a:
		if not b.has(k):
			return false
		if a[k] is float and b[k] is float:
			if absf(a[k] - b[k]) > 1e-9:
				return false
		elif a[k] != b[k]:
			return false
	return true


## O rosto de um no corpo do outro.
func _looks_elsewhere() -> void:
	var people := _people(24)
	for i in 12:
		var from := people[i]
		var to: Fighter = null
		for f: Fighter in people.slice(12):
			if f.sex == from.sex and f.eth != from.eth:
				to = f
				break
		if to == null:
			continue
		# O mesmo ano de vida nos dois: com a idade o nariz quebra, o cabelo cai e a barba fecha.
		to.birth_year = from.birth_year
		var age := _w.age_of(from)
		var body: Dictionary = FaceGen.features(to.face_seed, to.eth, age, to.look).anatomy
		var w0 := [to.height_cm, to.reach_cm, to.natural_kg]
		to = saved(to)
		FaceDesign.put_on(to, FaceDesign.taken_from(from, _w))
		var a := FaceGen.features(from.face_seed, from.eth, age, from.look)
		var b := FaceGen.features(to.face_seed, to.eth, age, to.look)
		var words := "rosto de %d em %d" % [from.id, to.id]
		for k: String in ["style", "beard", "hair_i"]:
			check(a[k] == b[k], "%s: %s" % [words, k])
		var x := FaceGen.features(from.face_seed, from.eth, 28, from.look)
		var y := FaceGen.features(to.face_seed, to.eth, 28, to.look)
		for k: String in BONES:
			check(x[k] == y[k], "%s: %s (%s, %s)" % [words, k, x[k], y[k]])
		check(_same_body(b.anatomy, body) and w0 == [to.height_cm, to.reach_cm, to.natural_kg], words + ": o corpo é o de quem recebeu")
		check(_near(a.skin, b.skin), words + ": a pele veio junto")
