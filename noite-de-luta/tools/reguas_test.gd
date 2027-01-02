extends SceneTree
## As réguas do criador de personagem (`Sculpt`): cada nome da tabela existe no corpo, na cabeça ou no retrato; cada régua
## mexe na malha nas duas pontas sem virar triângulo nem sair número quebrado; e quem não foi editado continua idêntico.
## godot --headless --path . --script res://tools/reguas_test.gd [-- --so=corpo|rosto|tabela]

const Studio := preload("res://scripts/generation/studio_portrait.gd")
const People := preload("res://scripts/generation/person_bank.gd")
const Bank := preload("res://scripts/generation/face_bank.gd")
const Choice := preload("res://scripts/generation/portrait_cast.gd")
const BONES := ["cabeca", "pescoco", "tronco", "braco", "perna", "mao", "palma", "dedo", "pe", "planta"]

var _bad := 0
var _done := 0


func _check(ok: bool, label: String) -> void:
	_done += 1
	if not ok:
		_bad += 1
		printerr("FALHOU ", label)


func _initialize() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = a.substr(5)
	var w := GameWorld.new()
	w.rng.seed = 11
	var him := FighterGenerator.make(w, "M77", 76.0, 0, false, "BRA")
	var her := FighterGenerator.make(w, "F57", 76.0, 0, false, "BRA")
	if only in ["", "tabela"]:
		_table(w, [him, her])
		_rules()
	if only in ["", "corpo"]:
		_bodies(w, him)
		_bodies(w, her)
	if only in ["", "rosto"]:
		_faces(w, him)
		_faces(w, her)
	print("Réguas do criador · %d conferências · %d falhas" % [_done, _bad])
	quit(int(_bad > 0))


# --- Tabela --------------------------------------------------------------------------------------

func _table(w: GameWorld, pair: Array) -> void:
	var goal := {}
	var axes := {}
	var traits := {}
	for f: Fighter in pair:
		var r := Rig2D.from_fighter(w, f, 1.0)
		goal.merge(HumanFrame.goal(r))
		axes.merge(r.face.anatomy)
		traits.merge(FaceGen.features(f.face_seed, f.eth, 28, f.look))
	# Há traço que só alguns rostos têm (calombo do nariz, orelha de couve-flor): vale o que aparece em muita gente.
	for n in 60:
		traits.merge(FaceGen.features(n * 7919 + 1, n % 6, 28, {"fem": 1} if n % 2 else {}))
	goal["hips_depth"] = 1.0
	Bank.ready()
	var d := HumanData.get_one()
	HumanShape._ready_fields(d)
	for part: String in [Sculpt.BODY, Sculpt.FACE]:
		var seen := {}
		for row: Array in Sculpt.rows(part):
			_check(not seen.has(row[0]), "régua repetida: " + row[0])
			seen[row[0]] = true
			for it: String in String(row[3]).split(", "):
				var bit := it.split(" ")
				_check(bit.size() == 4, "efeito mal escrito em %s: %s" % [row[0], it])
				var known := false
				match bit[0]:
					"alvo": known = goal.has(bit[1])
					"osso": known = bit[1] in BONES
					"eixo": known = axes.has(bit[1]) or bit[1] in ["veins"]
					"campo": known = HumanShape._fields.has(bit[1])
					"medida": known = Bank.measures.has(bit[1])
					"traco": known = Sculpt.BLANK.has(bit[1]) or traits.get(bit[1]) is float or traits.get(bit[1]) is int
					"marca": known = bit[1] in ["olheira", "furo"]
					"forma", "perfil":
						known = (float(bit[2]) == 0.0 or d.has("-" + bit[1])) and d.has("+" + bit[1])
				_check(known, "%s: %s %s não existe" % [row[0], bit[0], bit[1]])


func _rules() -> void:
	var raw := {"ombros": 4.0, "cintura": -0.5, "barriga": 0.0, "nada": 1.0, "braco": "x", 7: 1.0}
	_check(Sculpt.clean(raw, Sculpt.BODY) == {"ombros": 1.0, "cintura": -0.5}, "limpeza das réguas")
	_check(Sculpt.clean(null, Sculpt.BODY).is_empty() and Sculpt.clean([], Sculpt.FACE).is_empty(), "limpeza do que não é ficha")
	_check(Sculpt.pull({}, Sculpt.BODY).is_empty(), "sem régua não há efeito")
	var k: float = Sculpt.pull({"ombros": 1.0}, Sculpt.BODY).alvo.shoulder
	_check(k > 1.1, "ombro na ponta")
	var half: float = Sculpt.pull({"ombros": 0.5}, Sculpt.BODY).alvo.shoulder
	_check(absf(half - lerpf(1.0, k, 0.5)) < 0.001, "ombro no meio do caminho")
	var saved: Variant = JSON.parse_string(JSON.stringify({"ombros": 0.37, "braco": -1}))
	_check(Sculpt.clean(saved, Sculpt.BODY) == {"ombros": 0.37, "braco": -1.0}, "ida e volta pelo arquivo")


# --- Corpo ---------------------------------------------------------------------------------------

## Malha em repouso do atleta, em dm do molde, pela mesma ordem de `Human3D._make`, sem nós de cena.
func _mesh(w: GameWorld, f: Fighter) -> PackedVector3Array:
	var r := Rig2D.from_fighter(w, f, 1.0)
	var d := HumanData.get_one()
	var p := d.pos.duplicate()
	var j := d.joints.duplicate()
	var body := Human3D.new()
	body.mould(r, d, p, j)
	return p


func _bodies(w: GameWorld, f: Fighter) -> void:
	var tag := "mulher" if f.is_female() else "homem"
	var base := _mesh(w, f)
	_check(_mesh(w, Workshop.double_of(f)) == base, tag + ": o mesmo atleta dá a mesma malha")
	for empty: Variant in [{}, {"ombros": 0.0}, {"nada": 1.0}]:
		var who := Workshop.double_of(f)
		who.look[Sculpt.BODY] = empty
		who.look[Sculpt.FACE] = empty
		_check(_mesh(w, who) == base, "%s: %s não muda o corpo" % [tag, empty])
	for row: Array in Sculpt.rows(Sculpt.BODY):
		if row[0] in ["definicao", "veias"]:
			continue
		for v: float in [-1.0, 1.0]:
			var who := Workshop.double_of(f)
			who.look[Sculpt.BODY] = {row[0]: v}
			var p := _mesh(w, who)
			var far := 0.0
			var sound := true
			for i in range(0, p.size(), 3):
				far = maxf(far, p[i].distance_squared_to(base[i]))
				sound = sound and p[i].is_finite() and absf(p[i].y) < 14.0
			far = sqrt(far) * 100.0
			_check(sound, "%s, %s %+.0f: ponto fora do corpo" % [tag, row[0], v])
			# Em mm de gente: menos de 3 mm não se vê; mais de 14 cm não é gente.
			_check(far > 3.0 and far < 200.0, "%s, %s %+.0f: %.1f mm" % [tag, row[0], v, far])


# --- Rosto ---------------------------------------------------------------------------------------

func _flips(mesh: PackedVector2Array) -> int:
	var n := 0
	if Bank._skin.is_empty():
		Bank._find_skin()
	for t in Bank._skin:
		var a := Bank.triangles[t]
		var b := Bank.triangles[t + 1]
		var c := Bank.triangles[t + 2]
		var was := (Bank.canon[b] - Bank.canon[a]).cross(Bank.canon[c] - Bank.canon[a])
		if (mesh[b] - mesh[a]).cross(mesh[c] - mesh[a]) * signf(was) < 0.0:
			n += 1
	return n


func _faces(w: GameWorld, f: Fighter) -> void:
	var tag := "mulher" if f.is_female() else "homem"
	var looks := {"montagem": f.look.duplicate(true)}
	looks.montagem.erase(Choice.FIELD)
	var shown := f.look.duplicate(true)
	if shown.has(Choice.FIELD):
		looks["foto"] = shown
	for kind: String in looks:
		var spec := {"seed": f.face_seed, "eth": f.eth, "age": 28, "look": looks[kind], "procedural": true}
		if f.is_female():
			spec.look["fem"] = 1
		var base: PackedVector2Array = Studio.mesh_of(Studio.recipe(spec))
		var plain := _flips(base)
		for row: Array in Sculpt.rows(Sculpt.FACE):
			if not String(row[3]).contains("medida "):
				continue
			for v: float in [-1.0, 1.0]:
				var mine := spec.duplicate(true)
				mine.look[Sculpt.FACE] = {row[0]: v}
				var mesh: PackedVector2Array = Studio.mesh_of(Studio.recipe(mine))
				var far := 0.0
				for i in mesh.size():
					far = maxf(far, mesh[i].distance_to(base[i]))
				_check(far > 2.0, "%s, %s, %s %+.0f: %.1f px no retrato" % [tag, kind, row[0], v, far])
				var n := _flips(mesh)
				_check(n <= plain, "%s, %s, %s %+.0f: %d triângulos virados (%d antes)" % [tag, kind, row[0], v, n, plain])
