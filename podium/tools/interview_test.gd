extends Node
## Entrevista sem cena. Verifica as três respostas, a saída e os sorteios.
## godot --headless --path . -- --tool=interview_test
const Interview = preload("res://scripts/ui/athlete_interview.gd")
var interview := Interview.new()
var sport: Sport
var ev: Dictionary
var results := []
var attempt := 1
var flash_rec := false
var _clicked := false
var _hover := ""
var _hover_new := false
var _wheel := 0
var failures := 0


func training() -> bool:
	return false


func check(ok: bool, detail: String) -> void:
	if not ok:
		print("FALHOU ", detail)
		failures += 1


func press(button := "", dy := 0.0) -> void:
	Ctl.bot_btn = {button: true} if button != "" else {}
	Ctl.bot_dir = Vector2(0, dy)
	Ctl.poll()
	interview.step(self, 0.033)
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	Ctl.poll()


func _ready() -> void:
	Cast.stub = true
	Save.dry = true
	Ctl.bot_on = true
	Ctl.clear()
	seed(294)
	var expected := randi()
	seed(294)
	var details := {}
	for event: Dictionary in DB.sports:
		ev = event
		var p := Roster.person(ev, "BRA", 5)
		p["eu"] = true
		results = [{"p": p, "valor": 1.0, "txt": "1º lugar"}]
		var before := results.duplicate(true)
		check(interview.open(self), "abrir " + str(ev["id"]))
		var options: Array = interview.script_data["options"]
		check(options.size() == 3, "três respostas")
		details[options[1]["lead"]] = true
		check(interview.script_data["podium"], "pódio")
		for i in 3:
			interview.open(self)
			check(not interview.answered and interview.selected == 0, "reabrir")
			for j in i:
				press("", -1.0)
			press("ok")
			press("", 1.0)
			check(interview.answered and interview.selected == i and interview.active, "resposta %d" % i)
			press("ok")
			check(not interview.active, "voltar ao placar")
		check(before == results, "placar e atleta inalterados")
	var match_data := Interview.Lines.build(ev, results, 1, false, false, {"foe":"JPN", "score":"3–1", "round":"Final"})
	check("Japão" in match_data["header"] and "3–1" in match_data["header"], "último adversário e placar")
	var practice := Interview.Lines.build(ev, results, 1, true, false)
	check(not practice["podium"] and "treino" in practice["header"], "treino sem medalhas")
	var record := Interview.Lines.build(ev, results, 1, false, true)
	check("Recorde" in record["header"], "melhor marca")
	interview.open(self)
	_clicked = true
	_hover = "proxima_resposta"
	press()
	_hover = "dizer"
	press()
	check(interview.selected == 1 and interview.answered, "atalhos de rodapé")
	_hover = "fim_entrevista"
	press()
	check(not interview.active, "saída pelo mouse")
	_clicked = false
	attempt = 2
	interview.open(self)
	check("Revanche" in interview.script_data["header"], "revanche")
	_hover = "resposta_2"
	_clicked = true
	press()
	check(interview.selected == 2 and interview.answered, "escolha pelo mouse")
	_clicked = false
	press("back")
	results[0]["txt"] = "DQ"
	interview.open(self)
	check(not interview.script_data["podium"], "desclassificação")
	press("back")
	check(not interview.active, "sair sem responder")
	results.clear()
	check(not interview.open(self) and not interview.active, "sem atleta")
	check(details.size() >= 80, "variedade por modalidade")
	check(randi() == expected, "sorteio global")
	print("%d provas, %d detalhes técnicos, %d falhas" % [DB.sports.size(), details.size(), failures])
	get_tree().quit(0 if failures == 0 else 1)
