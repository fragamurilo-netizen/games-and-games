extends SceneTree
## godot --headless --path . --script res://tools/athlete_preset_test.gd
const Preset := preload("res://scripts/systems/athlete_preset.gd")
const Edit := preload("res://scripts/systems/career_edit.gd")
const Sample := preload("res://tools/career_editor_probe.gd")
var failures := 0
var checks := 0


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FALHA ", title)


func _initialize() -> void:
	var completed := run()
	print("[modelos] %s verificações, %s falhas" % [checks, failures])
	quit(0 if completed and failures == 0 else 1)


func run() -> bool:
	var w := Sample.scene_world()
	var bout: Bout = w.bouts.values()[0]
	var a := w.fighter(bout.a)
	var b := w.fighter(bout.b)
	var old := w.rng.state
	var before := a.to_dict().duplicate(true)
	var edit := Edit.begin(w, "fighter", a.id)
	b.look["hs"] = 271
	b.look["an_waist_height"] = 0.62
	b.look["ink"] = {"delt_l": {"m":"fox", "size":2, "tone":0}}
	b.look["tmp_photo"] = "user://fotos"
	b.attrs["maos"] = 96
	var raw := Preset.capture(w, b)
	var encoded := JSON.stringify(raw)
	var p := Preset.decode(encoded)
	check(not p.is_empty(), "modelo gerado aceito")
	if p.is_empty():
		return false
	check(not encoded.contains("user://") and not p.ficha.has("cash") and not p.ficha.has("record"), "só as regulagens")
	var path := "user://probe-%d.json" % Time.get_ticks_usec()
	check(Preset.write(path, raw) and Preset.load_file(path) == p, "arquivo salvo e reaberto")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var trial := Preset.prepare(w, edit, a, p, ["visual"])
	check(trial.error == "" and trial.draft == edit.original, "aparência não muda medidas nem força")
	check(trial.visual.look.hs == 271 and trial.visual.look.ink.delt_l.m == "fox" and is_equal_approx(trial.visual.look.an_waist_height, 0.62), "corte, tatuagem e proporções")
	check(trial.visual.look0.measurements[0] == a.height_cm, "restauração do visual original")
	trial = Preset.prepare(w, edit, a, p, ["atributos", "estilo"])
	check(trial.draft.maos == 96 and not trial.has("visual") and trial.draft.first == a.first, "importação esportiva separada")
	check(edit.draft == edit.original and a.to_dict() == before and w.rng.state == old, "rascunho e carreira intactos")
	bout.weigh = {"done": true}
	check(Preset.prepare(w, edit, a, p, ["atributos", "visual"]).error != "", "evento em andamento protege a ficha")
	bout.weigh.clear()
	var altered := p.duplicate(true)
	altered.ficha.natural_kg = 135.0
	check(Preset.prepare(w, edit, a, altered, ["medidas"]).error != "", "limite da divisão")
	altered.sexo = "f"
	check(Preset.prepare(w, edit, a, altered, ["visual"]).error != "" and Preset.prepare(w, edit, a, altered, ["atributos"]).error == "", "tipo corporal")
	for invalid in ["{}", "x", "[]", " ".repeat(Preset.MAX_BYTES + 1)]:
		check(Preset.decode(invalid).is_empty(), "arquivo inválido")
	for key: String in p:
		altered = p.duplicate(true)
		altered[key] = []
		check(Preset.decode(JSON.stringify(altered)).is_empty(), "tipo incorreto em " + key)
	for entry: Array in [["ficha", "team_id", 5], ["ficha", "maos", 200], ["visual", "hs", 60000], ["visual", "an_jaw", []], ["visual", "ink", {"neck_l": {"m":"inexistente"}}]]:
		altered = p.duplicate(true)
		altered[entry[0]][entry[1]] = entry[2]
		check(Preset.decode(JSON.stringify(altered)).is_empty(), "recusar " + str(entry[1]))
	w.role = "atleta"
	var team_name := w.user_team().name
	Edit._apply_athlete(w, Fighter.from_dict(a.to_dict().duplicate(true)), {"first": "Rascunho"})
	check(w.user_team().name == team_name, "prévia não muda nome da equipe")
	Edit._apply_athlete(w, a, {"first": "Confirmado"})
	check(w.user_team().name == a.display_name(), "confirmação acompanha atleta")
	return true
