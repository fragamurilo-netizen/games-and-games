extends Node
## --tool=home_routine_test · privacidade, uso alternado, rotina e persistência.
var checks := 0
var failed := 0


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(note)


func _home(sex: String, start := 18.6, day := 1) -> HomeSim:
	var home := HomeSim.new()
	home.setup(sex, 485)
	home.arrive_home(start, day)
	return home


func _privacy(sex: String, start: float) -> void:
	var h := _home(sex, start)
	var spouse := h.member("conjuge")
	var name_ := str(spouse.nome)
	_check(spouse.idade >= 22 and spouse.sala != "fora" and h.shower_occupant().is_empty(), "Chegada")
	_check(not h.wait_for_bathroom() and h.bathroom_message().is_empty(), "Livre sem custo")
	h.advance(11)
	_check(not h.bathroom_locked(), "Ainda livre")
	h.advance(1)
	_check(h.bathroom_locked() and h.shower_occupant() == "conjuge" and spouse.sala == "B", "Início do banho")
	_check(h._people_in("B") == ["conjuge"], "Banheiro para uma pessoa")
	_check(name_ in h.bathroom_message() and "13 min" in h.bathroom_message(), "Nome e tempo")
	var before := h.hour
	for obj: Dictionary in h.objects.in_room("B"):
		for v: Dictionary in h.objects.verbs(obj.id):
			_check(h.unavailable(v) == h.bathroom_message() and not h.use(obj.id, v.id).ok, "Privacidade em " + v.id)
	_check(not h.talk("conjuge","beijo").ok and not h.use(h.objects.find_kind("cama_casal").id,"a_dois").ok, "Não interrompe o banho")
	_check(not h.use(h.objects.find_kind("mesa_jantar").id,"jantar").ok and h.hour == before, "Tentativas não consomem tempo")
	_check(h.use(h.objects.find_kind("sofa").id,"sentar").ok and "8 min" in h.bathroom_message(), "Pode aguardar no sofá")
	var save: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	var fresh := HomeSim.new()
	fresh.setup(sex, 888)
	fresh.from_save(save)
	_check(fresh.shower_occupant() == "conjuge" and fresh.bathroom_message() == h.bathroom_message(), "Continuação no meio do banho")
	_check(fresh.wait_for_bathroom() and is_equal_approx(fresh.hour, start + 25.0 / 60.0), "Espera só o necessário")
	_check(not fresh.wait_for_bathroom() and fresh._people_in("B").is_empty(), "Libera exatamente uma vez")
	_check(fresh.use(fresh.objects.find_kind("chuveiro").id,"banho").ok and fresh.player_room == "B", "Vez do jogador")
	fresh.advance(1)
	_check(not fresh.bathroom_locked(), "Sem repetição após espera")
	save.erase("banho")
	fresh.from_save(save)
	_check(not fresh.bathroom_locked(), "Save anterior abre com o banheiro livre")


func _choices(sex: String) -> void:
	var h := _home(sex)
	var go := h.talk("conjuge","banho_agora")
	_check(go.ok and not go.fala.is_empty() and h.bathroom_locked(), "Oferecer a vez ao chegar")
	_check(h.player_room != "B" and h.last_member == "", "Conversa não leva ao banheiro")
	h.sleep_until_morning()
	_check(h.morning and h.member("conjuge").sala == "Z" and not h.bathroom_locked(), "Acorda sem bloqueio")
	h.advance(18)
	_check(h.shower_occupant() == "conjuge" and "9 min" in h.bathroom_message(), "Rotina da manhã")
	_check(h.use(h.objects.find_kind("carro").id,"trabalho").ok, "Pode sair sem esperar")
	h = _home(sex, 20.6)
	_check(h.talk("conjuge","banho_depois").ok, "Pedir prioridade")
	h.advance(13)
	_check(not h.bathroom_locked(), "Horário deslocado")
	_check(h.use(h.objects.find_kind("chuveiro").id, "banho").ok and not h.bathroom_locked(), "Jogador termina primeiro")
	h.advance(6)
	_check(not h.bathroom_locked(), "Não entra com jogador no cômodo")
	h.player_room = "E"
	h.advance(3)
	_check(h.bathroom_locked(), "Retoma ao desocupar")
	h = _home(sex, 19.0, 2)
	_check(h.talk("conjuge","banho_agora").ok, "Chegada em outro dia")
	_check(not h.decide("plantao",0) and not h.stories[0].has("reply"), "Preserva decisão pendente")
	_check(h.wait_for_bathroom() and h.decide("plantao",0), "Conversa quando voltar")
	_check(h.talk("filho","estagio").ok and h.member("filho").escola > 50, "Entrevista do Theo")
	h = _home(sex)
	_check(h.use(h.objects.find_kind("mesa_jantar").id, "jantar").ok and not h.bathroom_locked(), "Refeição compartilhada tem prioridade")
	h.advance(3)
	_check(h.bathroom_locked(), "Depois da refeição")
	h = _home(sex)
	h.member("conjuge").idade = 19
	h.advance(12)
	_check(not h.bathroom_locked(), "Somente o elenco adulto do jogo")
	h = _home(sex, 23.9)
	_check(not h.bathroom_locked() and h.member("conjuge").sala == "Q", "Não acorda quem já se deitou")


func _ready() -> void:
	Campanha.reset()
	for sex: String in ["m","f"]:
		for start: float in [18.6,20.6]:
			_privacy(sex,start)
		_choices(sex)
	print("Rotina de casa · verificações ", checks, " · falhas ", failed)
	get_tree().quit(1 if failed else 0)
