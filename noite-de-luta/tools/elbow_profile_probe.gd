extends SceneTree
## godot --headless -s res://tools/elbow_profile_probe.gd
const Night := preload("res://scripts/systems/fight_night.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func _initialize() -> void:
	for city in [0,1]:
		var w := Night.create(city,3,75203)
		var b: Bout = w.bouts.values()[0]
		var event := w.event(b.event_id)
		var original := Promotions.rules(w,event)
		var before := event.to_dict()
		check(not before.has("elbow_profile"),"Campo adicionado ao save legado")
		var baseline := Night.engine(w,b).run_all()
		for key: String in ["pfl_regular_2024","pfl_2025","roadfc_071","roadfc_072"]:
			var allow := key in ["pfl_2025","roadfc_072"]
			event.elbow_profile = key
			var restored := FightEvent.from_dict(event.to_dict())
			check(restored.elbow_profile == key,"Perfil perdido")
			var rules := Promotions.rules(w,restored)
			check(rules.elbows == allow and rules.elbow_profile == key,"Regra da edição")
			rules.erase("elbow_profile")
			rules.elbows = original.elbows
			check(rules == original,"Vazamento para outras regras")
			var e := Night.engine(w,b)
			e.begin_round()
			e.set_control(0)
			e.pos = "chao"
			e.top = 0
			e.gpos = "meia"
			check(e.direct_actions(true).has("cotovelada") == allow,"Controle no solo")
			e._enter_clinch(0)
			check(e.direct_actions().has("cotovelada") == allow,"Controle no clinch")
			e.set_control(-1)
			e._strike(0,0,false,"cotovelada",2,"head")
			var seen := false
			for beat: Dictionary in e.beats:
				if beat.type == "golpe":
					seen = true
					check((beat.k in e.ELBOWS) == allow,"Ação imposta ignorou a regra")
			check(seen,"Sem ação para validar")
			if not allow:
				var sim := Night.engine(w,b)
				sim.run_all()
				for beat: Dictionary in sim.beats:
					check(beat.get("k",beat.get("gk","")) not in sim.ELBOWS,"Cotovelada irregular da IA")
		event.elbow_profile = "inexistente"
		check(Promotions.rules(w,event) == original,"Perfil desconhecido mudou a regra")
		event.elbow_profile = ""
		check(before == event.to_dict() and baseline == Night.engine(w,b).run_all(),"Cenário padrão alterado")
	print("4 edições × 2 arenas · controle, golpe imposto, IA, regra padrão e restauração · erros ", failures)
	quit(1 if failures else 0)
