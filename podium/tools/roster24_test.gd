extends Node
## Edição de fichas, separação da sessão online e receitas de uniforme.
const Atlas := preload("res://scripts/core/athlete_atlas.gd")
const Sheet := preload("res://scripts/ui/roster_sheet.gd")
const Collection := preload("res://scripts/core/collection.gd")
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		if failures < 15:
			print("Falha em ",label)
		failures += 1


func _ready() -> void:
	Save.dry = true
	Save.d.elencos = {}
	Save.d.colecoes = {}
	var disciplines := {}
	for ev: Dictionary in DB.sports:
		disciplines[ev.esporte] = true
		if ev.id == "fut_m":
			_edit(ev)
		var player := Roster.person(ev,"BRA",Escalacao.MUNDO)
		for variant in Collection.LABELS.size():
			player.prova_uniforme = variant
			var result := Kits.make(str(ev.get("kit","atletismo")),player)
			check(result.size() == 2 and result[1].has("top_col"),str(ev.id))
	check(DB.countries.size() == 206 and disciplines.size() == 54, "catálogo")
	for team: Dictionary in DB.countries:
		for sport: String in disciplines:
			check(Collection.CUTS.has(Collection.style(team.cod,sport)),team.cod + " " + sport + " sem corte")
			var variants := {}
			for index in Collection.LABELS.size():
				var cfg := Collection.recipe(team.cod,sport,index)
				if not cfg.is_empty():
					variants[hash(cfg)] = true
			check(variants.size() == Collection.LABELS.size(),team.cod + " " + sport)
	check(Locutor.interval("gol","de_BRA",1.0)<Locutor.interval("de_BRA","",1.0),"torcida depois do gol")
	check(Locutor.interval("lance_press","",1.0)<Locutor.interval("lance_press","",0.0),"ritmo da cabine")
	print("Elencos e uniformes · %d verificações, %d falhas" % [checks,failures])
	get_tree().quit(1 if failures else 0)


func _edit(ev: Dictionary) -> void:
	var team := Atlas.roster(ev,"BRA")
	check(Escalacao.valid_order([1.0,0.0,2.0],3) == [1,0,2],"ordem em JSON")
	for invalid: Variant in [[1,1,0],[0,2,-1],[0,2,3],[0,0.25,2],null]:
		check(Escalacao.valid_order(invalid,3) == [0,1,2],"ordem inválida")
	for idx: int in [0,5,12,int(Escalacao.medidas(ev)[1])]:
		var orig: Dictionary = team[idx]
		var sheet := Sheet.new()
		sheet.begin(orig)
		var key: String = sheet.attrs[0][0]
		sheet.draft.nome = team[1].nome
		sheet.draft.sobrenome = team[1].sobrenome
		check(not sheet.store(team,idx),"homônimo")
		sheet.draft.nome = "Ítalo"
		sheet.draft.sobrenome = "Do Vale"
		sheet.draft.atr[key] = 0.73
		sheet.draft.pe = "D" if orig.pe == "E" else "E"
		sheet.outfit = 2
		for field in 8:
			sheet.change_look(field,1)
			check(sheet._summary(field) != "","resumo da aparência")
		check(sheet.store(team,idx),"salvar")
		var again: Dictionary = Atlas.roster(ev,"BRA")[idx]
		check(again.nome == "Ítalo" and again.sobrenome == "Do Vale" and again.pe != orig.pe,"ficha")
		check(is_equal_approx(float(again.atr[key]),0.73),"nota")
		check(Collection.choice(again) == 2,"coleção")
		check(again.spec.cabelo == sheet.draft.spec.cabelo and again.spec.barba_tipo == sheet.draft.spec.barba_tipo,"cabelo e barba")
		check(is_equal_approx(again.spec.altura,sheet.draft.spec.altura),"estatura")
		if idx == int(Escalacao.medidas(ev)[1]):
			var saved: Dictionary = Save.d.atletas
			Save.d.atletas = {"m1":{"nome":"Outro","mao":"E"},"m":"m1"}
			PlayerLooks.apply_to(again)
			check(again.nome == "Ítalo" and again.mao == "E","edição explícita sobre o titular")
			Save.d.atletas = saved
		Save.session_rules["teste"] = true
		var isolated: Dictionary = Atlas.roster(ev,"BRA")[idx]
		check(isolated.nome == orig.nome and Collection.choice(isolated) == 0,"sessão")
		Save.session_rules.clear()
		Roster.Changes.erase(again)
		Collection.select(again,0)
		check(Atlas.roster(ev,"BRA")[idx].sobrenome == orig.sobrenome,"restaurar")
	var fighter := Roster.person(Roster.event("boxe_m"),"BRA",Escalacao.MUNDO)
	var editor := Sheet.new()
	editor.begin(fighter)
	editor.change_look(6,1)
	editor.change_look(7,1)
	check(editor.draft.spec == fighter.spec,"preservar pesagem")
	check(Save.d.elencos.is_empty() and Save.d.colecoes.is_empty(),"fichas padrão")
