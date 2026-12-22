extends SceneTree
## Teste do retrato medido dos lutadores reais (PortraitLikeness, 3.84): os
## números de scan_rostos.json fecham com o banco de rostos, só valem para
## quem é real, saem da frente quando o jogador mexe no rosto e nunca chegam
## ao save.
## godot --headless --path . --script res://tools/portrait_likeness_test.gd

const Bank := preload("res://scripts/generation/face_bank.gd")
const Studio := preload("res://scripts/generation/studio_portrait.gd")

var fails := 0
var checks := 0


func _ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALHA ", what)


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var portraits := root.get_node("Portraits")
	AppSettings.portrait_style = "realista"
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	Bank.ready()
	var keys := PortraitLikeness.keys()
	_ok(keys.size() > 1000, "elenco medido (%d)" % keys.size())
	for key: String in keys:
		var r := PortraitLikeness.recipe(key)
		_ok(not r.values.is_empty(), "%s tem medidas" % key)
		for m: String in r.values:
			if not Bank.measures.has(m) or not is_finite(r.values[m]) or absf(r.values[m]) > 2.7:
				_ok(false, "%s: medida %s" % [key, m])
		if r.cap >= 0:
			_ok(r.cap < Bank.people.size() and Bank.people[r.cap].has("cabelo"), "%s: cabelo do banco" % key)
		if r.beard >= 0:
			_ok(r.beard < Bank.people.size() and Bank.people[r.beard].has("barba"), "%s: barba do banco" % key)
	_ok(PortraitLikeness.recipe("ninguem-com-este-nome").is_empty(), "nome sem medida")

	var real := 0
	var shown := 0
	var fictional := 0
	var sample: Fighter
	for f: Fighter in w.fighters.values():
		var key := PortraitLikeness.key_for(f, w)
		if not RealWorld.is_real_fighter(f):
			fictional += 1
			_ok(key.is_empty(), "fictício com o rosto de um real: %s" % f.display_name())
			continue
		real += 1
		if key.is_empty():
			_ok(RealPhotos.has_photo(f, w) or RealPhotos.needs_silhouette(f, w), "%s sem medida fica em silhueta" % f.display_name())
			continue
		var r := PortraitLikeness.recipe(key)
		if r.parts.x >= 0:
			_ok(Bank.sexes_match(r.parts, f.is_female()), "%s: rosto do mesmo sexo" % key)
		if RealPhotos.has_photo(f, w):
			continue
		var spec: Dictionary = portraits.spec_of(w, f)
		_ok(String(spec.get("scan", "")) == key and not spec.has("photo_only"), "%s aparece medido" % key)
		_ok(not RealPhotos.needs_silhouette(f, w), "%s não pede silhueta" % key)
		_ok(bool(portraits.spec_of(w, f, "2d").get("photo_only", false)), "%s: o modo 2D não muda" % key)
		_ok(not JSON.stringify(f.look).contains("scan_rostos"), "%s: nada no save" % key)
		shown += 1
		if sample == null and not f.look.has("ed") and r.parts.x >= 0:
			sample = f
	print("reais %d, medidos %d, fictícios %d" % [real, shown, fictional])
	_ok(shown > 1000, "maioria do elenco real medida")

	# Mexer no rosto devolve o controle ao editor. Trocar o corte não.
	var key := PortraitLikeness.key_for(sample, w)
	var spec: Dictionary = portraits.spec_of(w, sample)
	var base: Dictionary = Studio.recipe(spec)
	_ok(base.parts == PortraitLikeness.recipe(key).parts, "a receita usa os doadores medidos")
	var before := sample.look.duplicate(true)
	sample.look0 = before.duplicate(true)
	sample.look["ed"] = 1
	_ok(PortraitLikeness.key_for(sample, w) == key, "edição sem tocar no rosto mantém a medida")
	sample.look["hs"] = (int(before.get("hs", 0)) + 1) % 8
	_ok(PortraitLikeness.key_for(sample, w) == key, "corte novo mantém o rosto")
	sample.look["an_jaw"] = 0.9
	_ok(PortraitLikeness.key_for(sample, w).is_empty(), "mandíbula do editor vale mais")
	sample.look = before
	print("%d conferências, %d falhas" % [checks, fails])
	quit(1 if fails > 0 else 0)
