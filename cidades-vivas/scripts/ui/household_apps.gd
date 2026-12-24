extends RefCounted
## Navegação dos serviços do celular. Consultas não compram, transferem,
## cobram ou alteram o destino. Cada pagamento tem uma confirmação separada.

const APPS := ["banco", "classificados", "achar", "noticias", "ingressos", "placar"]
const UI := preload("res://scripts/ui/aurora.gd")
var game: Node
var h: Node
var page := 0
var confirm := ""
var _app := ""
var _items: Array
var _at := 0


func supports(app: String) -> bool:
	return game and game.get("household") and app in APPS


func begin(app: String) -> void:
	_app = app
	h = game.household
	page = 0
	confirm = ""
	_at = 0
	_items = _list(app)


func _list(app: String) -> Array:
	match app:
		"classificados":
			return game.household.market.listings()
		"achar":
			var rows: Array = game.household.market.portfolio()
			var home: Building = game.household.home
			if home:
				rows.push_front({"casa": true, "nome": game.household.address(), "pos": home.entrance_world})
			return rows
		"ingressos":
			return game.household.calendar.agenda()
	return []


func _bank(account: Node) -> String:
	var state: Dictionary = account.finance
	var cfg: Dictionary = account.cfg.banco
	var text := "Saldo disponível   ·   R$ %s\n\n" % UI.amount(Game.money)
	if page == 1:
		text += "Movimentações recentes\n"
		if account.ledger.is_empty():
			text += "\nNenhuma movimentação."
		for row: Dictionary in account.ledger:
			text += "\n%s  ·  %s\n%s  ·  %sR$ %s\n" % [row.dia, row.hora, row.descricao,
				"+" if int(row.valor) > 0 else "−", UI.amount(absi(int(row.valor)))]
	elif page == 2:
		var due := int(state.vence) - Clock.day()
		if state.contas > 0:
			var label := "Em atraso" if due < 0 else ("Vence hoje" if due == 0 else "Vence em %d dias" % due)
			text += "%s  ·  R$ %s\n\n%s\n\n" % [label, UI.amount(state.contas), state.resumo]
		else:
			text += "Faturas em dia\n\n"
		text += "A fatura fecha no início do mês. Atrasos têm multa de %s%% e juros de %s%% ao mês." % [_rate(account.cfg.casa.multa), _rate(account.cfg.casa.juros_mora_mes)]
	else:
		var savings := float(state.reserva) / 100
		var wealth := 0
		for row: Dictionary in account.market.portfolio():
			wealth += int(row.preco)
		text += "Reserva   R$ %s\nBens adquiridos   R$ %s\nAluguel recebido   R$ %s\nFatura   R$ %s" % [
			("%.2f" % savings).replace(".", ","), UI.amount(wealth), UI.amount(state.renda), UI.amount(state.contas)]
		var amount: int = account.instalment()
		if state.parcelas > 0:
			text += "\nCrédito a vencer   %d × R$ %d" % [state.parcelas, amount]
		if account.market.orders.monthly() > 0:
			text += "\nFinanciamento de veículos   R$ %s por mês" % UI.amount(account.market.orders.monthly())
		if page == 3:
			text += "\n\nA reserva rende %s%% ao mês. Resgate em reais inteiros." % _rate(cfg.reserva_mes)
			if state.parcelas == 0 and state.contas == 0:
				text += "\n\nCrédito pessoal   R$ %d\n%d × R$ %d a %s%% ao mês\nTotal   R$ %s" % [
					cfg.credito, cfg.parcelas, amount, _rate(cfg.juros_emprestimo_mes), UI.amount(int(cfg.parcelas) * amount)]
		else:
			text += "\n\nAcompanhe seus bens no app Achar."
	return text


func _rate(value: float) -> String:
	return ("%.1f" % (value * 100.0)).replace(".", ",")


func text_for(app: String, active: bool) -> String:
	var account: Node = game.household
	match app:
		"banco":
			return _bank(account)
		"placar":
			return account.calendar.season.summary(account.calendar.now())
		"noticias":
			return account.calendar.news()
	var selected := active and _app == app
	var items := _items if selected else _list(app)
	if items.is_empty():
		return "Nenhuma oferta disponível hoje."
	var index := _at if selected else 0
	var entry: Dictionary = items[index]
	var header := "%02d / %02d    ·    %s\n\n" % [index + 1, items.size(), entry.nome]
	if app == "ingressos":
		var rules: Dictionary = account.calendar.cfg
		var text := header + "%s  ·  %02dh às %02dh\n%s\nPraça  ·  %s" % [
			entry.data, rules.inicio, rules.fim, entry.local.nome, entry.local.bairro]
		text += "\n\nÁrea pública gratuita. O setor gastronômico inclui um lanche e uma bebida."
		if account.calendar.tickets.has(entry.id):
			var status := "Utilizado" if account.calendar.tickets[entry.id] == "usado" else "Valide na praça pelo celular"
			text += "\n\nIngresso pessoal  ·  " + status
		return text
	var pos: Vector3 = entry.pos
	var way := "%s  ·  %.0f m" % [game.place_name(pos), game.player.global_position.distance_to(pos)]
	if entry.has("casa"):
		var k: Dictionary = account.kitchen
		return header + way + "\n\nMinha casa\nGeladeira  ·  %d porções\nLouça para lavar  ·  %d\n\nUse E na geladeira, no fogão e na pia." % [k.porcoes, k.pratos]
	var text := header + way + "\n\n"
	if app == "classificados":
		var seller: Person = game.sim.people[int(entry.titular)]
		text += "Vendedor   ·   %s\nValor   ·   R$ %s\n" % [seller.full_name(), UI.amount(entry.preco)]
		if entry.tipo == "veiculo":
			text += "Estado   ·   %d%%\nRetire o veículo na vaga indicada." % roundi(entry.carro.health)
		if entry.tipo == "leve":
			text += "Retire na calçada do vendedor."
	else:
		text += "Valor estimado  ·  R$ %s\n" % UI.amount(entry.preco)
		if entry.has("carro"):
			text += "Estado  ·  %d%%" % roundi(entry.carro.health)
	if entry.has("familia"):
		text += "\n%d m²  ·  Imóvel ocupado\nFamília %s\nAluguel mensal   ·   R$ %s" % [entry.area, entry.inquilino, UI.amount(entry.aluguel)]
		text += "\nRecebido   ·   R$ %s" % UI.amount(entry.recebido) if entry.has("recebido") else "\nO contrato continua. O pagamento depende da renda dos inquilinos."
	return text


func options() -> Array:
	if not confirm.is_empty():
		return [["cancelar", "Cancelar"], ["confirmar", "Confirmar  ·  " + _name(confirm)]]
	var buttons := []
	if _app == "banco":
		if page == 0:
			return [["contas", "Ver fatura"], ["conta", "Reserva e crédito"], ["extrato", "Abrir extrato"]]
		if page == 2 and h.finance.contas > 0:
			buttons.append(["pagar", _name("pagar")])
		if page == 3:
			buttons.append(["aplicar", _name("aplicar")])
			if int(h.finance.reserva) >= 100:
				buttons.append(["resgatar", _name("resgatar")])
			if h.finance.parcelas == 0 and h.finance.contas == 0:
				buttons.append(["credito", _name("credito")])
		buttons.append(["inicio", "Resumo da conta"])
	elif _app == "noticias":
		buttons.append(["programa", "Abrir Ingressos"])
	elif not _items.is_empty():
		var item: Dictionary = _items[_at]
		buttons.append(["gps", "Marcar no GPS"])
		if _app == "classificados":
			buttons.append(["comprar", _name("comprar")])
		elif _app == "achar" and not item.has("casa"):
			buttons.append(["vender", _name("vender")])
		elif _app == "ingressos":
			var status: String = h.calendar.tickets.get(item.id, "")
			if status == "":
				buttons.append(["ingresso", _name("ingresso")])
			elif status == "pago":
				buttons.append(["validar", "Validar na praça"])
		if _items.size() > 1:
			buttons.append(["proximo", "Próximo"])
			buttons.append(["anterior", "Anterior"])
	if _app == "achar" and game.get("rides") and game.get("player"):
		var board: Vehicle = game.rides.nearest_board_rental(game.player.global_position)
		if board:
			buttons.append(["surfe", "GPS · Aluguel de prancha · R$ %d" % int(board.get_meta("aluguel"))])
	return buttons


func _name(op: String) -> String:
	match op:
		"pagar": return "Pagar R$ %s" % UI.amount(h.finance.contas)
		"aplicar": return "Aplicar R$ %s" % UI.amount(h.cfg.banco.aplicacao)
		"resgatar": return "Resgatar R$ %s" % UI.amount(floori(float(h.finance.reserva) / 100.0))
		"credito": return "Tomar R$ %s de crédito" % UI.amount(h.cfg.banco.credito)
		"comprar": return "Comprar por R$ %s" % UI.amount(_items[_at].preco)
		"vender": return "Vender por R$ %s" % UI.amount(h.market.resale(_items[_at]))
		"ingresso": return "Ingresso  ·  R$ %s" % UI.amount(_items[_at].preco)
	return ""


func choose(op: String) -> String:
	match op:
		"cancelar":
			confirm = ""
		"confirmar":
			var transaction := confirm
			confirm = ""
			var result := _pay(transaction)
			_items = _list(_app)
			_at = clampi(_at, 0, maxi(0, _items.size() - 1))
			return result
		"pagar", "aplicar", "resgatar", "credito", "comprar", "vender", "ingresso":
			confirm = op
		"inicio", "extrato", "contas", "conta":
			page = ["inicio", "extrato", "contas", "conta"].find(op)
		"anterior", "proximo":
			_at = posmod(_at + (-1 if op == "anterior" else 1), _items.size())
		"surfe":
			var board: Vehicle = game.rides.nearest_board_rental(game.player.global_position)
			if not board:
				return "Todas as pranchas estão em uso."
			game.hud.set_waypoint(board.global_position)
			return "Aluguel marcado na praia. Pague com F ao pegar a prancha."
		"gps":
			var entry: Dictionary = _items[_at]
			game.hud.set_waypoint(entry.local.pos if _app == "ingressos" else entry.pos)
			return "Destino marcado no GPS."
		"validar":
			return h.calendar.enter(_items[_at])
	return ""


func _pay(op: String) -> String:
	match op:
		"ingresso":
			var evt: Dictionary = _items[_at]
			if h.calendar.tickets.has(evt.id):
				return "Ingresso já registrado."
			if not h.move(-int(evt.preco), evt.nome):
				return "Saldo insuficiente."
			h.calendar.tickets[evt.id] = "pago"
			game.hud.set_waypoint(evt.local.pos)
			return "Ingresso comprado. Local marcado no GPS."
		"comprar":
			return h.market.buy(_items[_at])
		"vender":
			return h.market.sell(_items[_at])
	return h.transaction(op)
