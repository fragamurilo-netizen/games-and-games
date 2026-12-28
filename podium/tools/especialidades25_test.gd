extends Node
## Especialidades, leitura do histórico e lente a 30 e 60 Hz.
const Atlas := preload("res://scripts/core/athlete_atlas.gd")
const Collection := preload("res://scripts/core/collection.gd")
const Specialty := preload("res://scripts/core/specialty.gd")
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if failures < 12:
			print("Falha em ",label)
		failures += 1


func _ready() -> void:
	Save.dry = true
	var mods: Dictionary = Atributos.dados().modalidades
	var seen := {}
	var cards := 0
	for mod: String in mods:
		var w := Atributos.pesos(mod)
		var list := Specialty.cards(mod)
		check(list.size() >= 2,mod)
		for action: Array in list:
			cards += 1
			var label: String = action[0]
			var primary: String = action[1]
			var secondary: String = action[2]
			check(w.has(primary) and w.has(secondary) and primary != secondary and label != "",mod+" / "+label)
			var values := {}
			for k: String in w:
				values[k] = 0.0
			values[primary] = 0.82
			values[secondary] = 0.76
			check(Specialty.describe({"atr":values,"mod":mod}) == label,mod+" / "+label+" após editar")
			Specialty.train({},mod,values,w)
			check(values[primary] > 0.82 and values[secondary] > 0.76,mod+" / "+label+" treinamento")
	var count := 0
	var panels := {}
	for n in DB.sports.size():
		var ev: Dictionary = DB.sports[n]
		var team := Atlas.roster(ev,DB.ordem[n%DB.ordem.size()].cod)
		for player: Dictionary in team:
			var pair := Specialty.select_pair(player,player.get("mod",""),player.atr)
			check(not pair.is_empty() and player.atr.has(pair[1]) and player.atr.has(pair[2]),str(ev.id)+" / "+str(player.get("funcao","")))
			var tag := Specialty.describe(player)
			seen[tag] = true
			count += 1
		for index in 3:
			var cfg := Collection.recipe("BRA",ev.esporte,index)
			check(int(cfg.get("painel",0)) in [1,2,3,4],ev.id+" / recorte")
			panels[cfg.painel] = true
		var shot := {"h":3.0,"track":0.8,"w":0.6,"vs":0.25,"v":0.72}
		Diretor._direct(shot,ev.script,n%2)
		check(shot.h > 1.9 and shot.vs > 0.0 and shot.vs < shot.v and shot.track <= 1.0 and shot.angle != "",ev.id+" / direção")
	check(panels.size()==4,"quatro desenhos")
	var sample := {"jogos":[{"pos":3,"ano":2024}],"mundiais":[{"pos":2,"ano":2027}],"continentais":[{"pos":2,"ano":2026}]}
	check(Specialty.best_result(sample).contains("Prata") and Specialty.best_result(sample).contains("2027"),"melhor resultado sem inventar título")
	check(Specialty.best_result({}).is_empty(),"estreante")
	check(Specialty.best_result({"marca":"11,04","marca_ano":2025}).contains("11,04"),"melhor marca")
	_interpolation()
	print("Especialidades · %d modalidades técnicas, %d combinações, %d atletas, %d perfis observados, %d verificações, %d falhas" % [mods.size(),cards,count,seen.size(),checks,failures])
	get_tree().quit(int(failures>0))


func _interpolation() -> void:
	for hz in [30.0,60.0]:
		var a := {"at":Vector3.ZERO,"eye":Vector3.UP,"z":21.0,"cut":1,"ball":Vector3.ZERO,"t":0.0}
		var b := {"at":Vector3.RIGHT,"eye":Vector3.ONE,"z":25.0,"cut":1,"ball":Vector3.RIGHT,"t":1.0/float(hz)}
		var clip := {"f":[a,b]}
		for step in [0.0,0.2,0.5,0.8,1.0,0.5,0.0]:
			var t := float(step)/float(hz)
			var x := Replay.look_at(clip,t)
			check((x[0] as Vector3).is_equal_approx(Vector3.RIGHT*float(step)),"câmera subquadro")
			check(Replay.ball_at(clip,x[3],t).is_equal_approx(x[0]),"bola subquadro")
		b.cut = 2
		b.ball = Vector3(80,0,0)
		check(Replay.look_at(clip,0.6/float(hz))[0] == Vector3.ZERO,"corte de câmera")
		check(Replay.ball_at(clip,0,0.6/float(hz)) == Vector3.ZERO,"bola reposta")
