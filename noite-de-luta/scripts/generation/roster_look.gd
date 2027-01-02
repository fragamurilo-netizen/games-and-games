class_name RosterLook
extends RefCounted
## O campo opcional "visual" do elenco só admite controles do editor. A semente do desenho
## fica em look porque face_seed também determina eventos, reputação e passado da carreira.

const FRACTIONS := ["bt", "ms", "tr", "wt", "bu", "hp", "ws", "cauliflower", "chest_hair", "gris"]
const SIGNED := ["fm", "deviation", "sc", "sl", "portrait_turn", "portrait_roll", "portrait_pitch"]
## Ordem persistida no visual. O zero preserva o gesto da personalidade.
const VICTORIES := ["Automática", "Subir na grade", "Ajoelhar", "Ao céu", "Salto", "Rugido", "No peito", "Ouvir a torcida", "Mortal para trás", "Chamar a torcida", "Agradecer ao córner"]
const OPTIONS := {
	"victory": VICTORIES,
	"physique": AthleteAnatomy.PHYSIQUES,
	"sh_panel":Wardrobe.PANELLING, "sh_edge":Wardrobe.PIPING, "sh_patch":Wardrobe.PATCH,
	"sh_boot":Wardrobe.SHORTS_COLORS, "sh_glove":Wardrobe.SHORTS_COLORS,
	"hair_taper": FaceGen.HAIR_TAPER, "hair_tint": FaceGen.HAIR_TINT,
	"beard_edge": FaceGen.BEARD_EDGE, "beard_silver": FaceGen.BEARD_SILVER,
	"hs": FaceGen.HAIR_STYLES, "hc": FaceGen.HAIR_COLORS, "bd": FaceGen.BEARDS,
	"stubble_tone": FaceGen.HAIR_COLORS, "fs": FaceGen.FACE_SHAPES, "es": FaceGen.EYE_SHAPES,
	"ey": FaceGen.EYE_COLORS, "ns": FaceGen.NOSE_TYPES, "mt": FaceGen.MOUTH_TYPES,
	"cn": FaceGen.CHIN_TYPES, "ex": FaceGen.EXPRESSIONS, "bw": FaceGen.BROW_TYPES,
	"er": FaceGen.EAR_TYPES, "lp": FaceGen.LIP_COLORS, "sd": FaceGen.SHADOW_COLORS,
	"mk": FaceGen.MAKEUP_NAMES, "outfit": Wardrobe.NAMES, "kit_color": Wardrobe.COLORS,
	"sh_d": Wardrobe.DESIGNS, "kit_cut": Wardrobe.CUTS, "sh_c": Wardrobe.SHORTS_COLORS,
	"sh_t": Wardrobe.SHORTS_COLORS, "sh_ink": Wardrobe.SHORTS_COLORS, "sh_thread":Wardrobe.WEIGHTS, "sh_print": Wardrobe.PRINTS,
	"sh_walk": Wardrobe.WALK, "sh_fabric": Wardrobe.FABRICS, "sh_title": Wardrobe.TITLE_KITS,
}
const MAXIMUM := {"tt": 3, "marks": 3, "freckle": 1, "het": 2, "semente": 4294967295, "base_visual": FaceGen.ETH_COUNT - 1, "fab": 4294967295,
	"rosto": 3, "rosto_semente": 4294967295, "rosto_regiao": 2, "tinge": 1, "pele_propria": 1, "drawn_portrait": 1,
	"rosto_corte": 511, "rosto_pelos": 511, "rosto_forte": 1, "placa": 5}
## Quem empresta a foto do rosto. O número é conferido contra o banco na hora de desenhar.
const CAST := {"gente": 1 << 28, "studio_cast": 1 << 41}


static func _controls(source: Dictionary) -> Dictionary:
	var out := {}
	for k: String in source:
		var v: Variant = source[k]
		if k == "sh_saved":
			if v is Dictionary:
				var bank := {}
				for slot: String in ["1","2","3"]:
					var item: Variant = v.get(slot)
					if not item is Dictionary:
						continue
					var kit := {}
					for name: String in Wardrobe.STORED:
						var field: Variant = item.get(name,Wardrobe.DETAILS.get(name))
						if typeof(field) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(field)):
							if name in Wardrobe.SIZE_LIMITS:
								var bounds: Vector2 = Wardrobe.SIZE_LIMITS[name]
								kit[name] = clampf(float(field), bounds.x, bounds.y)
								continue
							kit[name] = clampi(int(field), -2 if name == "sh_c" else (-1 if name in ["sh_t", "sh_ink", "kit_color","sh_glove","sh_boot"] else 0), OPTIONS[name].size() - 1)
					if kit.size() == Wardrobe.STORED.size():
						bank[slot] = kit
				if not bank.is_empty():
					out[k] = bank
			continue
		if k == "calcao":
			# O calção desenhado na Oficina.
			var drawn := ShortsDesign.clean(v)
			if not drawn.is_empty():
				out[k] = drawn
			continue
		if k in [Sculpt.BODY, Sculpt.FACE]:
			# As réguas do criador.
			var rule := Sculpt.clean(v, k)
			if not rule.is_empty():
				out[k] = rule
			continue
		if k == AthleteAnatomy.LENT:
			var frame := AthleteAnatomy.frame_ok(v)
			if not frame.is_empty():
				out[k] = frame
			continue
		if k == "ink":
			var ink := InkStudio.clean(v)
			if not ink.is_empty():
				out[k] = ink
			continue
		if k == "tinta":
			var flash := InkCatalog.clean(v)
			if not flash.is_empty():
				out[k] = flash
			continue
		if k == "fxf":
			# Só multiplicadores faciais previstos pelo ajuste de foto.
			if v is Dictionary and PhotoModel.ready():
				var clean := {}
				var allowed := Array(PhotoModel._fx_keys) + ["nose_tip_projection", "chin_pad"]
				for key: String in allowed:
					var factor: Variant = v.get(key)
					if typeof(factor) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(factor)):
						clean[key] = clampf(float(factor), 0.8, 1.25)
				if not clean.is_empty():
					out[k] = clean
			continue
		if k == "mc":
			# Medidas do corpo na foto (AthleteAnatomy.MEASURED), em milésimos.
			if v is Array and (v as Array).size() == AthleteAnatomy.MEASURED.size() and (v as Array).all(func(n: Variant) -> bool: return typeof(n) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(n))):
				out[k] = (v as Array).map(func(n: Variant) -> int: return clampi(int(n), -300, 300))
			continue
		if k == "tm":
			# Tons do rosto na foto: sobrancelha (%), claridade e vermelho do lábio (décimos de Lab).
			if v is Array and (v as Array).size() == 3 and (v as Array).all(func(n: Variant) -> bool: return typeof(n) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(n))):
				out[k] = [clampi(int(v[0]), 15, 220), clampi(int(v[1]), -150, 150), clampi(int(v[2]), -80, 80)]
			continue
		if k == "ps":
			if v is Array and (v as Array).size() == 3 and (v as Array).all(func(n: Variant) -> bool: return typeof(n) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(n))):
				out[k] = (v as Array).map(func(n: Variant) -> int: return clampi(int(n), -15, 15))
			continue
		if k == "pm":
			# Cor do cabelo e da barba na foto: [cor da paleta, L a b do cabelo, L a b da barba].
			if v is Array and (v as Array).size() == 7 and (v as Array).all(func(n: Variant) -> bool: return typeof(n) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(n))):
				out[k] = (v as Array).map(func(n: Variant) -> int: return clampi(int(n), -60, 60))
			continue
		if k == "cu" and v is String and v.length() <= 80:
			out[k] = v
			continue
		if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(v)):
			continue
		if k in Wardrobe.SIZE_LIMITS:
			var limits: Vector2 = Wardrobe.SIZE_LIMITS[k]
			out[k] = clampf(float(v), limits.x, limits.y)
		elif k in OPTIONS:
			out[k] = clampi(int(v), -1 if k in ["sh_c", "sh_t", "sh_ink","sh_glove","sh_boot"] else 0, OPTIONS[k].size() - 1)
		elif k in MAXIMUM:
			out[k] = clampi(int(v), 0, MAXIMUM[k])
		elif k in CAST:
			if int(v) >= -1 and int(v) < int(CAST[k]):
				out[k] = int(v)
		elif k in FRACTIONS:
			out[k] = clampf(float(v), 0.0, 1.0)
		elif k == "sk":
			out[k] = clampf(float(v), FaceGen.SKIN_MIN, FaceGen.SKIN_MAX)
		elif k == "bf":
			out[k] = clampf(float(v), 0.04, 0.7)
		elif k in SIGNED or (k.begins_with("an_") and (k.substr(3) in VisualIdentity.AXES or k.substr(3) in VisualIdentity.DETAILS)):
			out[k] = clampf(float(v), -1.0, 1.0)
	return out


static func write(row: Dictionary, f: Fighter) -> void:
	var look := _controls(f.look)
	# Foto salva ou retrato desenhado é escolha deste aparelho: não viaja com o elenco.
	look.erase("drawn_portrait")
	look["semente"] = int(look.get("semente", f.face_seed))
	look["base_visual"] = int(look.get("base_visual", f.eth))
	# O corpo viaja como nasceu (genoma e formação), e não com cada medida travada: medida travada é escolha do jogador,
	# e o atleta importado perdia o tipo físico que o atleta salvo tem.
	look["dna"] = (f.look.get("dna", {}) as Dictionary).duplicate()
	if look.dna.is_empty():
		look.dna = VisualIdentity.genome(look.semente)
	if f.look.has("treino"):
		look["treino"] = (f.look.treino as Array).duplicate()
	# Conserva os nomes por extenso da ficha (cabelo, pele, olhos, grisalho...)
	# e substitui só os controles da edição anterior, inclusive os que foram desfeitos.
	var visual: Dictionary = row.get("visual", {}).duplicate(true)
	for key: String in _controls(visual):
		visual.erase(key)
	for key: String in ["fxf", "dna", "treino"]:
		visual.erase(key)
	visual.merge(look, true)
	row["visual"] = visual
	# Só transporte medidas físicas que o jogador mudou.
	var original: Array = f.look0.get("measurements", [])
	if original.size() == 3:
		if f.height_cm != int(original[0]):
			row["altura"] = f.height_cm
		if f.reach_cm != int(original[1]):
			row["envergadura"] = f.reach_cm
		if not is_equal_approx(f.natural_kg, float(original[2])):
			row["peso_habitual"] = f.natural_kg


## O genoma e a formação que vieram no arquivo, só com números que o corpo aceita.
static func _born(visual: Dictionary, look: Dictionary) -> void:
	var dna: Variant = visual.get("dna")
	if dna is Dictionary:
		for axis: String in VisualIdentity.AXES:
			var n: Variant = dna.get(axis)
			if typeof(n) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(n)):
				look.dna[axis] = clampf(float(n), -1.0, 1.0)
	var form: Variant = visual.get("treino")
	if form is Array and form.size() >= 4 and form.size() <= 10 and form.all(func(n: Variant) -> bool: return typeof(n) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(n))):
		look["treino"] = form.map(func(n: Variant) -> int: return clampi(int(n), -100, 100))


static func apply(row: Dictionary, f: Fighter) -> void:
	var kg: Variant = row.get("peso_habitual")
	if typeof(kg) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(kg)):
		var limit := float(DataDB.division(f.division).get("limit_kg", 77.0))
		f.natural_kg = clampf(float(kg), limit * (0.78 if f.division == "M120" else 0.87), limit * 1.2)
	var edits := _controls(row.get("visual", {}))
	if not edits.is_empty():
		# Um visual completo substitui até as escolhas automáticas (p. ex. barba de outro sorteio).
		# Um arquivo com só alguns controles preserva os outros traços gerados.
		if edits.has("semente"):
			var fem := f.is_female()
			var profile := f.look
			f.look = {"dna": VisualIdentity.genome(edits.semente)}
			_born(row.visual, f.look)
			# A ficha continua responsável pelos ajustes finos e pelo grisalho.
			for key: String in ["fx", "gr", "gris"]:
				if profile.has(key):
					f.look[key] = profile[key]
			if fem:
				f.look["fem"] = 1
		f.look.merge(edits, true)
		f.look["ed"] = 1
	VisualIdentity.sync(f)
