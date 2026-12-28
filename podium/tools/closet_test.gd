extends Node
## Godot sem tela. Verifica ficha, geometrias e a assinatura da corrida.
## godot --headless --path . -- --tool=closet_test

var failures := 0
var checks := 0


func verify(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		push_error(reason)
		failures += 1


func _ready() -> void:
	Save.dry = true
	Save.d["atletas"] = {}
	Save.d["uniformes"] = {}
	AthleteBody.warm_up()
	Clips.load_all()
	var ed := AthleteEditor.new()
	ed.open("BRA")
	for i in 2:
		ed.choose(i)
		_card(ed)
		_bodies(ed.draft)
		_clothes(ed.draft)
	_movements(ed.draft)
	_beards()
	print("Criador · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _card(ed: AthleteEditor) -> void:
	var legacy := ed.draft.duplicate(true)
	legacy.erase("pe")
	legacy.mao = "E"
	legacy.spec.erase("movimento")
	legacy.spec.porte.erase("contornos")
	PlayerLooks.store(ed.slot(), legacy)
	ed.choose(ed.index)
	verify(ed.draft.pe == "E" and ed.draft.spec.movimento.estilo == "", "ficha antiga")
	ed.step_tab(AthleteEditor.MOVEMENT)
	ed.adjust(1)
	ed.row = 1
	ed.adjust(-1)
	ed.undo(true)
	verify(is_zero_approx(ed.draft.spec.movimento.cadencia), "desfazer cadência")
	ed.undo(false)
	ed.step_tab(AthleteEditor.CONTOURS)
	ed.adjust(1)
	ed.draft.pe = "D"
	ed.kind = "futebol"
	ed.uniforme()["modelo"] = "polo_retro"
	ed.kind = "basquete"
	ed.uniforme()["modelo"] = "universitario"
	ed._guarda_uniformes()
	PlayerLooks.store(ed.slot(), ed.draft)
	Save.d["atletas"] = JSON.parse_string(JSON.stringify(Save.d["atletas"]))
	ed.choose(ed.index)
	var card := ed.draft
	verify(card.pe == "D" and card.mao == "E", "pé independente da mão")
	verify(card.spec.movimento.estilo == "curto" and is_equal_approx(card.spec.movimento.cadencia, -0.1), "guardar estilo")
	verify(is_equal_approx(card.spec.porte.contornos.deltoide, 0.005), "guardar contorno")
	for kit: String in ["futebol", "basquete"]:
		var model := "polo_retro" if kit == "futebol" else "universitario"
		verify(Molde.regra(card, kit).get("modelo") == model, "uniforme próprio de " + kit)
	var starter := {"sexo":card.sexo, "forca":0.85, "semente":7}
	PlayerLooks.apply_to(starter)
	verify(starter.spec.movimento == card.spec.movimento and starter.pe == card.pe and starter.semente == 7, "escalar titular")


func _bodies(card: Dictionary) -> void:
	var forms := {}
	for id: String in Person.Physique.CORPOS:
		var spec: Dictionary = card.spec.duplicate(true)
		Person.Physique.corpo_modelo(spec, id)
		var points: PackedVector3Array = AthleteBody._shape(spec)[0]
		var key := hash(points)
		verify(not forms.has(key), "corpo distinto " + id)
		forms[key] = true
		verify(spec.retrato == card.spec.retrato and spec.movimento == card.spec.movimento, "preservar identidade " + id)


func _clothes(card: Dictionary) -> void:
	var designs := {}
	for id: String in Molde.COLLECTION:
		var personal := card.duplicate(true)
		personal.spec.uni.futebol = {"modelo":id}
		var k: Dictionary = Kits.make("futebol", personal)[1]
		var key := hash([k.top_neck, k.top_sleeve, k.top_hem, k.bot_leg, k.top_pattern])
		verify(not designs.has(key), "conjunto distinto " + id)
		designs[key] = true
		personal.spec.uni.futebol.merge({"estampa":5, "manga":"longa"}, true)
		var adjusted: Dictionary = Kits.make("futebol", personal)[1]
		verify(adjusted.top_pattern == 5 and adjusted.top_sleeve > 0.90, "detalhes sobre conjunto " + id)


func _movements(card: Dictionary) -> void:
	var samples := {}
	for style: String in Manner.STYLES:
		var spec: Dictionary = card.spec.duplicate(true)
		spec.movimento = {"estilo":style}
		var m := Manner.new()
		m.read(card, spec)
		var sample := [m.cadence, m.lean, m.knee, m.heel, m.swing, m.arc]
		verify(not samples.has(hash(sample)), "assinatura distinta " + style)
		samples[hash(sample)] = true
		var twin := Manner.new()
		twin.read(card, JSON.parse_string(JSON.stringify(spec)))
		verify(is_equal_approx(twin.lean, m.lean) and is_equal_approx(twin.cadence, m.cadence), "assinatura persistente " + style)


func _beards() -> void:
	var masks := {}
	for style: String in Person.BEARD_LENGTHS:
		var coverage := PackedByteArray()
		for x in 32:
			for y in range(-30, 31):
				coverage.append(roundi(255.0 * AthleteBody._beard_mask(style, x * 0.002, y * 0.002, x * 0.054, 0.0, 0.0)))
		verify(not masks.has(hash(coverage)), "máscara diferente " + style)
		masks[hash(coverage)] = true
