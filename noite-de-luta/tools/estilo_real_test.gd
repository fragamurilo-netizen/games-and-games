extends SceneTree
## Confere o catálogo de estilos reais (`RealStyle`), a perna oficial no corpo 3D e o chapéu da entrada.
## godot --headless --path . --script res://tools/estilo_real_test.gd
const Book := preload("res://scripts/systems/athlete_book.gd")
var fails := 0


func check(ok: bool, what: String) -> void:
	fails += int(not ok)
	if not ok:
		print("FALHA ", what)


func _initialize() -> void:
	for key: String in RealStyle.OWN:
		var row: Dictionary = RealStyle.OWN[key]
		for field: String in row:
			match field:
				"entrada": check(Signature.ENTRANCES.has(row[field]), key + " entrada")
				"ritual": check(Signature.RITUALS.has(row[field]), key + " ritual")
				"voz": check(Signature.VOICES.has(row[field]), key + " voz")
				"jeito": check(int(row[field]) in range(Signature.HABITS.size()), key + " jeito")
				"festa": check(int(row[field]) in range(Signature.CELEBRATIONS.size()), key + " festa")
				"vitoria": check(int(row[field]) in range(1, RosterLook.VICTORIES.size()), key + " vitoria")
				"chapeu": check(row[field] in ["papakha", "tymaq"], key + " chapeu")
				_: check(false, key + " campo " + field)
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var host := Node3D.new()
	root.add_child(host)
	var seen := 0
	var long_leg := 0.0
	var short_leg := 0.0
	for f: Fighter in w.fighters.values():
		if not RealWorld.is_real_fighter(f):
			check(RealStyle.of(f).is_empty(), "atleta gerado com estilo de real")
			continue
		var key := RealPhotos.slug(f.first, f.last)
		var own := RealStyle.of(f)
		if own.is_empty():
			continue
		seen += 1
		var night := Signature.night(f)
		check(night.entrance == own.get("entrada", night.entrance) and night.ritual == own.get("ritual", night.ritual) and night.voice == own.get("voz", night.voice), key + " noite")
		check(night.phrase in Signature.PHRASES[night.voice], key + " frase")
		var r := Rig2D.from_fighter(w, f, 1.0)
		var tall := r.thigh_length + r.shin_length
		if key == "rose-namajunas": long_leg = tall / (tall + r.torso_length)
		if key == "kevin-holland": short_leg = tall / (tall + r.torso_length)
		if own.has("chapeu"):
			r.headwear = own.chapeu
			var plain := Human3D.make(r, host)
			check(WalkHat3D.make(r, plain, host) == null, key + " chapéu na luta")
			r.outfit = "walk"
			var hat := WalkHat3D.make(r, Human3D.make(r, host), host)
			check(hat != null and hat.mesh.get_aabb().size.y > 0.3, key + " sem chapéu na entrada")
	check(seen >= 25, "só %d atletas do catálogo no mundo" % seen)
	check(absf(Book.leg_ratio("rose-namajunas") - 100.0 / 165.0) < 0.001, "perna oficial da Rose")
	check(long_leg > short_leg + 0.02, "perna oficial fora do corpo: %.3f e %.3f" % [long_leg, short_leg])
	print("ESTILO REAL %d atletas, %d falhas" % [seen, fails])
	quit(mini(fails, 1))
