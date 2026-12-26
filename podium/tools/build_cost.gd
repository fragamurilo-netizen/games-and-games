extends Node
## Tempo de montar um atleta (forma, malha e materiais), por penteado, e tamanho da malha. bash tools/run.sh build_cost
func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	AthleteBody.warm_up()
	print("preparo %d ms" % (Time.get_ticks_msec() - t0))
	for h: String in ["careca", "curto1", "cacheado", "rabo_alto", "afro", "nago", "careca+barba"]:
		var p: Dictionary = Roster.make(Roster.event("100m"), "BRA", 3)[0]
		var sp: Dictionary = (p["spec"] as Dictionary).duplicate()
		sp["cabelo"] = h.get_slice("+", 0)
		sp["barba"] = 0.9 if "+" in h else 0.0
		sp["barba_comp"] = 0.012 if "+" in h else 0.0
		sp["barba_tipo"] = "cheia" if "+" in h else ""
		AthleteBody.build(sp)                  # a primeira vez lê o penteado e faz as reduções de longe
		var t := Time.get_ticks_usec()
		var r := {}
		for i in 3:
			r = AthleteBody.build(sp)
		var tb := (Time.get_ticks_usec() - t) / 3000.0
		t = Time.get_ticks_usec()
		var b := AthleteBody.assemble(r, sp)
		var nv := 0
		var parts := ""
		for sf: Dictionary in r["surfaces"]:
			var q: int = (sf["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			nv += q
			parts += " %s=%d" % [sf["mat"], q]
		print("%s: build %.0f ms, assemble %.0f ms, %d vértices:%s" % [h, tb, (Time.get_ticks_usec() - t) / 1000.0, nv, parts])
		(b["skeleton"] as Node).free()
	get_tree().quit()
