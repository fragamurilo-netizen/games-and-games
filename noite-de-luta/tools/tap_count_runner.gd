extends Node
## Contagem de toques: percorre na interface de verdade os caminhos mais comuns do empresário e
## conta os toques e as telas de cada um (a régua do "menos toques"). Cada toque procura o botão
## pelo texto, como o jogador veria; botão que sumiu faz o caminho falhar.
## Caminhos: fechar a semana, aceitar uma proposta no Início, escolher um caminho de luta,
## simular a luta da semana, plano de luta e simular, e abrir o treino de um lutador.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=tap_count_runner
## (também roda com xvfb-run, sem --headless). No fim: "[toques] total N em K caminhos, falhas F".

var out_dir := "user://shots"
var prefix := ""
var _w: GameWorld
var _taps := 0
var _screens: Array = []
var _fails := 0
var _total := 0
var _paths := 0
var _main: Node
## Teto de toques de cada caminho: passar dele conta como falha.
const LIMITS := {"Fechar a semana": 1, "Aceitar uma proposta no Início": 1, "Escolher um caminho de luta": 2,
	"Simular a luta da semana": 2, "Plano de luta e simular": 3, "Abrir o treino de um lutador": 3}


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Botões visíveis com esse texto, o de cima (último na árvore) primeiro.
func _find(text: String) -> Button:
	var found: Button = null
	for n: Node in get_tree().root.find_children("*", "Button", true, false):
		var b := n as Button
		# O botão principal escreve o texto em maiúsculas (UIKit.button).
		if b.text.to_lower() == text.to_lower() and b.is_visible_in_tree() and not b.disabled:
			found = b
	return found


func _tap(text: String) -> bool:
	var b := _find(text)
	if b == null:
		print("[toques]   sem o botão \"%s\" na tela %s" % [text, _screen()])
		return false
	_taps += 1
	b.pressed.emit()
	await _frames(14)
	var s := _screen()
	if _screens.is_empty() or _screens.back() != s:
		_screens.append(s)
	return true


## Toque numa linha (retrato e nome): o botão transparente por cima do cartão que tem o texto.
func _tap_row(label_text: String) -> bool:
	for n: Node in get_tree().root.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.text.to_lower().contains(label_text.to_lower()) or not l.is_visible_in_tree():
			continue
		# UIKit.tap_row: o cartão guarda o botão numa camada por cima (cartão → camada → botão).
		var p: Node = l
		while p != null:
			for ch in p.get_children():
				for bt in ch.get_children():
					if bt is Button and (bt as Button).has_meta("row_overlay") and (bt as Button).is_visible_in_tree():
						_taps += 1
						(bt as Button).pressed.emit()
						await _frames(14)
						_screens.append(_screen())
						return true
			p = p.get_parent()
	print("[toques]   sem a linha \"%s\" na tela %s" % [label_text, _screen()])
	return false


func _screen() -> String:
	var s := UIManager.current()
	return s.screen_name if s != null else "?"


func _begin() -> void:
	_taps = 0
	_screens = [_screen()]


func _end(name: String, ok: bool) -> void:
	var lim := int(LIMITS.get(name, 99))
	var good := ok and _taps <= lim
	if not good:
		_fails += 1
	_total += _taps
	_paths += 1
	print("[toques] %s: %s · telas %s%s" % [name, Fmt.plural(_taps, "toque", "toques"), " → ".join(_screens),
		"" if good else ("  FALHOU" if not ok else "  PASSOU DO TETO (%d)" % lim)])


func _home() -> void:
	UIManager.goto("hub")
	await _frames(10)


func _week() -> void:
	for o: Dictionary in _w.offers.duplicate():
		if _w.offers.has(o):
			Matchmaker.accept_offer(_w, o)
	Career.advance_week(_w, true)
	Inbox.scan(_w)


func _run() -> void:
	GameManager.delete_save()
	_main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(_main)
	await _frames(8)
	_w = Career.new_career("Equipe Toque", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	var y := _w.year()
	var m := _w.month()
	var pros: Array = _w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional" and not Leagues.signed(f) and f.bout_id < 0)
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in [pros[3], pros[7], pros[12]]:
		f.team_id = _w.user_team_id
		f.contract = {"cut": 0.2, "fights": 8}
	# O primeiro chega como quem acabou de assinar: a primeira luta vem numa proposta avulsa.
	var first: Fighter = pros[3]
	first.team_since = _w.week
	Matchmaker.first_offer(_w, first)
	Tutorial.skip(_w)
	GameManager.start_career(_w)
	await _frames(10)
	await _home()

	# 1. Fechar a semana: o botão do Início.
	_begin()
	var wk := _w.week
	var ok := await _tap("Avançar semana")
	for i in 240:
		if _w.week != wk:
			break
		await get_tree().process_frame
	UIManager.close_all_modals()
	_end("Fechar a semana", ok and _w.week == wk + 1)

	# 2 e 3. Propostas: a avulsa se aceita no cartão do Início; o lote abre a comparação.
	var single := false
	var lot := false
	for i in 20:
		if single and lot:
			break
		Inbox.scan(_w)
		var order: Array = _w.offers.duplicate()
		order.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return OfferRead.set_of(x) < OfferRead.set_of(y))
		for o: Dictionary in order:
			if OfferRead.siblings(_w, o).size() >= 2 and not lot:
				await _home()
				var keep := _only_first(o)
				await _home()
				_begin()
				var a := await _tap("Comparar")
				var b2 := a and await _tap("Aceitar")
				_end("Escolher um caminho de luta", b2 and _w.offers.filter(func(x: Dictionary) -> bool: return int(x["fighter"]) == int(keep["fighter"])).is_empty())
				lot = true
				break
			if OfferRead.set_of(o) < 0 and not bool(o.get("title", false)) and not single:
				var keep2 := _only_first(o)
				await _home()
				_begin()
				var a2 := await _tap("Aceitar")
				_end("Aceitar uma proposta no Início", a2 and not _w.offers.has(keep2))
				single = true
				break
		if not (single and lot):
			# Aceita o que não serve ao teste que falta (a avulsa espera se ainda não foi contada).
			for o: Dictionary in _w.offers.duplicate():
				if _w.offers.has(o) and (single or OfferRead.set_of(o) >= 0):
					Matchmaker.accept_offer(_w, o)
			Career.advance_week(_w, true)
	if not single:
		print("[toques] sem proposta avulsa em 20 semanas")
	if not lot:
		print("[toques] sem lote de propostas em 20 semanas")

	# 4 e 5. A luta da semana: simular no Início; e plano de luta, depois simular.
	for kind in ["Simular a luta da semana", "Plano de luta e simular"]:
		var found := false
		for i in 30:
			if not Career.pending_user_bouts(_w).is_empty():
				found = true
				break
			_week()
		if not found:
			print("[toques] sem luta da casa em 30 semanas")
			continue
		await _home()
		_begin()
		var r := false
		if kind == "Simular a luta da semana":
			r = await _tap("Simular")
		else:
			r = await _tap("Ir para a luta") and await _tap("Simular")
		# O resultado aparece com a revelação dos juízes; o botão vem no fim dela.
		for i in 400:
			if _find("Continuar") != null:
				break
			await get_tree().process_frame
		r = r and await _tap("Continuar")
		_end(kind, r and _screen() == "hub")
		_week()

	# 6. Abrir o treino de um lutador: Equipe, o lutador, a aba Treino.
	await _home()
	_begin()
	var f0: Fighter = _w.user_fighters()[0]
	var t1 := await _tap("Equipe")
	var t2 := t1 and await _tap_row(f0.short_name())
	var t3 := t2 and await _tap("Treino")
	_end("Abrir o treino de um lutador", t3 and _screen() == "fighter")

	print("[toques] total %d em %d caminhos, falhas %d" % [_total, _paths, _fails])
	# Sai limpo (a verificação automática reprova "ERROR:" na saída, inclusive o de recurso preso).
	UIManager.close_all_modals()
	_main.queue_free()
	await _frames(6)
	get_tree().quit(1 if _fails > 0 else 0)


## Deixa na mesa só a proposta (ou o lote) `o` e tira as outras pendências do caminho, para o
## cartão dela ser o primeiro do Início. Devolve a proposta.
func _only_first(o: Dictionary) -> Dictionary:
	var keep := OfferRead.siblings(_w, o)
	_w.offers = _w.offers.filter(func(x: Dictionary) -> bool: return keep.has(x))
	_w.decisions.clear()
	for mm: Dictionary in Inbox.pending(_w):
		if String(mm.get("act", "")) not in ["offer", "offer_set"]:
			Inbox.handle(mm)
	Inbox.scan(_w)
	return o
