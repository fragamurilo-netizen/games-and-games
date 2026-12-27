extends "res://tools/menus_navegacao_runner.gd"
## Diretório de dados vazio, pois o treino grava a decisão no espaço do atleta.
const Corner := preload("res://scripts/systems/athlete_corner.gd")
const Sample := preload("res://tools/career_editor_probe.gd")


func _run() -> void:
	for i in range(1,GameManager.SLOTS+1):
		if GameManager.slot_used(i):
			push_error("Use um perfil sem carreiras.")
			get_tree().quit(1)
			return
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	var w := Sample.scene_world()
	var b: Bout = w.bouts.values()[0]
	var f := w.fighter(b.a)
	var opp := w.fighter(b.b)
	w.role = "atleta"
	w.athlete = {"id":f.id,"activity":"livre","diary":[],"attrs":f.attrs.duplicate(),"start":w.week}
	GameManager.world = w
	Tutorial.skip(w)
	Camp.ensure(w,f)
	var initial := w.rng.state
	var debt := w.user_team().balance
	var hours := f.training.duplicate()
	f.history.append({"res":"D","method":"FIN","opp":opp.id,"opp_name":opp.display_name(),"week":w.week-12})
	var bare := Corner.report(w,f,opp)
	_check(bare.n == 0 and bare.focus == "jiujitsu" and not bare.loss.is_empty(), "Revanche sem vídeo")
	opp.history.append({"res":"V","method":"FIN","opp":f.id,"opp_name":f.display_name(),"week":w.week-12,
		"round":2,"time":120,"st":[14,25,3,6,1,0,182,5]})
	var read := Corner.report(w,f,opp)
	_check(read.n == 1 and read.focus == "wrestling" and read.td == 3 and read.landed == 14, "Súmula do rival")
	_check(w.rng.state == initial and hours == f.training and Corner.selected(f,b) == "", "Consulta sem efeitos")
	_check(not Corner.rehearse(w,b,opp,"nao_existe") and not Corner.rehearse(w,b,f,"em_pe"), "Rejeita resposta ou adversário inválido")
	UIManager.goto("athlete_train")
	await _frames(5)
	if not await _tap("Estudar a abertura"):
		get_tree().quit(1)
		return
	await _shot("estudo")
	await _tap("Negar a queda   ·   Sugestão")
	_check(f.training.focus == "wrestling" and Corner.selected(f,b) == "wrestling", "Foco e resposta registrados")
	_check(not Corner.rehearse(w,b,opp,"wrestling") and w.athlete.log.size() == 1, "Diário sem lançamento repetido")
	_check(w.user_team().balance == debt and f.training.intensity == hours.intensity, "Sem cobrar nem trocar a carga")
	var saved := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var booked := saved.bout(b.id)
	var copy := saved.fighter(f.id)
	_check(copy.training.focus == "wrestling" and Corner.selected(copy,booked) == "wrestling", "Plano persistente")
	booked.b = -2
	_check(Corner.selected(copy,booked) == "", "Substituição invalida a resposta")
	_check(Corner.rehearse(w,b,opp,"em_pe"), "Troca de resposta")
	w.week = b.week
	_check(not Corner.rehearse(w,b,opp,"jiujitsu"), "Semana de luta fechada")
	UIManager.push("fight_plan",{"bout":b.id})
	await _frames(6)
	var plan: Dictionary = UIManager.current().get("_plan")
	_check(plan.contra == 1 and plan.distancia == 0 and plan.postura == 0, "Abertura ensaiada chega ao primeiro round")
	await _shot("abertura")
	GameManager.flush()
	print("Abertura de camp · %d falhas" % fails)
	get_tree().quit(int(fails > 0))
