extends RefCounted
## CPS1 contém apenas proporções normalizadas de uma a quatro vistas frontais.
## Mede o resultado na mesma estrutura de AthleteAnatomy que alimenta a luta.
const Source := preload("res://scripts/generation/photo_source.gd")
const LIMITS := {
	"shoulder":[0.17,0.395], "chest":[0.128,0.309], "waist":[0.108,0.31], "hips":[0.14,0.322],
	"neck":[0.052,0.14], "arm":[0.035,0.108], "forearm":[0.028,0.092], "wrist":[0.018,0.059],
	"thigh":[0.052,0.157], "calf":[0.035,0.11], "ankle":[0.02,0.07],
	"hip_level":[0.393,0.565], "arm_split":[0.41,0.66], "leg_split":[0.392,0.64],
}
# Primeiro a posição da pelve e a divisão óssea. A massa do braço altera
# também o peito e a da coxa altera a panturrilha, por isso vêm antes.
const AXES := {
	"hip_level":"torso","arm_split":"arms","leg_split":"legs","arm":"upper","thigh":"lower",
	"shoulder":"shoulders","chest":"ribs","waist":"waist","hips":"hips","neck":"neck_width","calf":"calves"
}
const JOINTS := {"forearm":["forearms",0.052,0.016],"wrist":["wrists",0.033,0.011],"ankle":["ankles",0.038,0.012]}


static func _number(x: Variant) -> bool:
	return typeof(x) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(x))


static func valid(data: Variant) -> bool:
	if not data is Dictionary or data.size() != 3 or not data.get("format") is String or data.format != "CPS1":
		return false
	if not _number(data.get("photos")) or data.photos < 1 or data.photos > 4 or floorf(data.photos) != data.photos:
		return false
	if not data.get("measures") is Dictionary:
		return false
	var m: Dictionary = data.measures
	if m.size() < 6 or not m.has("shoulder") or not (m.has("hip_level") or m.has_all(["calf","ankle","waist"])):
		return false
	for k: Variant in m:
		if not k is String or not LIMITS.has(k) or not _number(m[k]) or m[k] < LIMITS[k][0] or m[k] > LIMITS[k][1]:
			return false
	return true


static func read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 4096:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not valid(json.data):
		return {}
	return json.data


static func eligible(w: GameWorld, f: Fighter) -> bool:
	return w != null and f != null and w.age_of(f) >= 18 and not (Source.static_only(w, f) or
			f.vida.has("chave_ligas") or f.vida.has("espelho") or MirrorWorld.is_mirror(w) or f.look.has("mc"))


static func _ratio(d: Dictionary, key: String) -> float:
	match key:
		"hip_level": return d.hip / d.heads
		"arm_split": return d.upper_arm / (d.upper_arm + d.forearm)
		"leg_split": return d.thigh / (d.thigh + d.shin)
		"shoulder": return d.shoulder_span / d.heads
	return 2.0 * float(d.volumes[key]) / float(d.heads)


static func lengths(d: Dictionary) -> PackedFloat32Array:
	var sizes := PackedFloat32Array()
	for k: String in ["upper_arm", "forearm", "thigh", "shin"]:
		sizes.append(d[k] * d.unit_cm)
	return sizes


## O corpo como ele entra na luta: com o tipo físico e as réguas do atleta. Sem isso o pescoço e as partes que a foto não
## mediu saíam de um jeito na prévia e de outro na luta, e a escala do corpo inteiro ia junto.
static func _built(seed_value: int, eth: int, age: int, look: Dictionary) -> Dictionary:
	var face := FaceGen.features(seed_value, eth, age, look)
	AthleteAnatomy.apply_physique(face, look)
	Sculpt.press(face, look)
	return face


static func fit(data: Dictionary, w: GameWorld, f: Fighter, strength: float) -> Dictionary:
	if not valid(data) or not eligible(w, f) or not is_finite(strength) or strength <= 0.0:
		return {}
	var blend := minf(1.0, strength)
	var look := RealPhotos.model_look(f, w)
	var seed_value := int(look.get("semente", f.face_seed))
	var eth := int(look.get("base_visual", f.eth))
	var age := w.age_of(f)
	var base := _built(seed_value, eth, age, look)
	if base.anatomy.has("medida"):
		return {}
	var dna := VisualIdentity.resolve(seed_value, look)
	var initial := AthleteAnatomy.measure(base, f.height_cm, f.reach_cm)
	var face := base.duplicate(true)
	var m: Dictionary = data.measures
	var changes := {}
	var limited := 0
	var sampled := 0
	var before := 0.0
	var after := 0.0
	var low := look.duplicate()
	var high := look.duplicate()
	for key: String in AXES:
		if m.has(key):
			low["an_" + AXES[key]] = -1.0
			high["an_" + AXES[key]] = 1.0
	var small: Dictionary = _built(seed_value, eth, age, low).anatomy
	var large: Dictionary = _built(seed_value, eth, age, high).anatomy
	for key: String in AXES:
		if not m.has(key):
			continue
		var axis: String = AXES[key]
		var channels := [axis]
		match axis:
			"arms": channels = ["arm_split"]
			"legs": channels = ["leg_split"]
			"upper": channels = ["upper", "chest"]
		var target := lerpf(_ratio(initial, key), m[key], blend)
		var lo := -1.0
		var hi := 1.0
		for step in 10:
			var mid := (hi + lo) * 0.5
			for channel: String in channels:
				face.anatomy[channel] = lerpf(small[channel], large[channel], 0.5 + 0.5 * mid)
			if _ratio(AthleteAnatomy.measure(face, f.height_cm, f.reach_cm), key) < target:
				lo = mid
			else:
				hi = mid
		var value := snappedf((lo + hi) * 0.5, 0.01)
		changes["an_" + axis] = value
		if absf(value) >= 0.99:
			limited += 1
	for k: String in JOINTS:
		if not m.has(k):
			continue
		var spec: Array = JOINTS[k]
		var norm := clampf((m[k] - spec[1]) / spec[2], -1.0, 1.0)
		changes["an_" + spec[0]] = snappedf(lerpf(dna[spec[0]], norm, blend), 0.01)
	var fitted := _built(seed_value, eth, age, look.merged(changes, true))
	var final := AthleteAnatomy.measure(fitted, f.height_cm, f.reach_cm)
	for key: String in AXES:
		if m.has(key):
			before += absf(_ratio(initial, key) - m[key]) / m[key]
			after += absf(_ratio(final, key) - m[key]) / m[key]
			sampled += 1
	return {"changes":changes, "limited":limited, "before":before / sampled, "after":after / sampled,
		"start":lengths(initial), "finish":lengths(final), "sampled":sampled}
