extends Node
var checks := 0
var failed := 0
func ck(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failed += 1; printerr("CHAT_LANG_FAIL ", label)
func _ready() -> void:
	var cases := {
		"Pode ir ao RH?": "rh", "Vá ao RH agora.": "rh", "Procure o RH por favor": "rh",
		"Pode ir no RH?": "rh", "pode ir para o RH?": "rh", "Encaminhar ao RH": "rh",
		"Procure recursos humanos": "rh", "Pode ir para recursos humanos?": "rh",
		"Não vá ao RH": "negado", "Pode ir ao RH amanhã?": "rh_confirmar", "Se puder, vá ao RH": "rh_confirmar",
		"Ele disse para ir ao RH": "rh_confirmar", "Vá ao RH depois": "rh_confirmar",
		"Pode ir ao RH e buscar café?": "ambiguo", "Me lembre às 14:30 e vá ao RH": "ambiguo",
		"Como está o RH?": "situacao_rh", "Você já foi ao RH?": "situacao_rh", "O que é recursos humanos?": "situacao_rh",
		"A rhododendron floresceu": "nao_entendi", "O bairro é bonito": "nao_entendi"}
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		for phrase: String in cases:
			var sim := OfficeSim.new()
			sim.setup(cid, "m", 240, false)
			var e := sim.staff[0]
			e.status = "presente"; e.pos = sim.layout.room_center("O"); e.ocupado_chefe = false
			sim.boss.pos = e.pos + Vector3(0.3, 0, 0)
			sim.hour = 10.0
			var desk := DeskInteractions.new()
			desk.setup(sim, [], false)
			var chat := OfficeGameChat.new()
			chat.setup(desk.pc, e.id)
			var response := chat.respond(phrase)
			ck(response.intent == cases[phrase], cid + " intent " + phrase)
			ck((not sim.boss.task.is_empty()) == (cases[phrase] == "rh"), cid + " action " + phrase)
			if cases[phrase] == "rh": ck(response.reply.contains("comunicado") and sim.boss.task.get("acao") == "mandar_rh", "ação específica")
		# Separate fixture: chat range permits request before spoken action range.
		var sim := OfficeSim.new()
		sim.setup(cid, "m", 240, false)
		var e := sim.staff[0]
		e.status = "presente"; e.pos = sim.layout.room_center("O"); e.ocupado_chefe = false
		sim.boss.pos = e.pos + Vector3(2.0, 0, 0); sim.hour = 10.0
		var desk := DeskInteractions.new(); desk.setup(sim, [], false)
		var chat := OfficeGameChat.new(); chat.setup(desk.pc, e.id)
		var response := chat.respond("Pode ir ao RH?")
		ck(response.reply.contains("ainda não comunicado") and not sim.boss.task.has("ate"), "distância sem falso comunicado")
		ck(chat.respond("Como está o RH?").reply.contains("ainda vai comunicar"), "status pendente real")
		sim.boss_go_desk()
		ck(chat._rh_status().contains("não foi comunicado"), "cancelamento com motivo")
		sim.log.push_front({"quem":e.id,"dia":sim.day-1,"texto":"Pessoa concluiu o atendimento no RH."})
		ck(not chat._rh_status().contains("concluiu"), "conclusão antiga não é atual")
	print("CHAT_LANGUAGE_RESULT ", JSON.stringify({"checks": checks, "failed": failed}))
	get_tree().quit(1 if failed else 0)
