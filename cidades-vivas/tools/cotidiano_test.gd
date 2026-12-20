extends Node
## Testa os três aplicativos na partida com ruas, lojas, bolsa, moradores e GPS.
## godot --headless --path . -- --tool=cotidiano_test

var g: Node
var d: Node
var p: Player
var failed := 0
var checked := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		push_error("FALHA · " + what)


func _advance(minutes: float) -> void:
	Clock.advance(minutes)
	d._process(0.1)


func _save_load() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(g)))
	SaveGame.apply(g, saved)


func _health() -> void:
	var health := p.health
	var start := Game.money
	var before := float(d.metabolism.body.saciedade)
	p.global_position += Vector3.RIGHT
	_advance(1.0)
	_check(float(d.metabolism.body.metros) >= 1.0, "passos a pé")
	_check(float(d.metabolism.body.saciedade) < before, "saciedade cai aos poucos")
	p._buy({"tags": ["balcao_padaria"]})
	_check(Game.money == start - int(DB.items.pao_frances.preco) and p.bag.has("pao_frances"), "pão do balcão na bolsa")
	g.phone._open("saude")
	_check(g.phone._action.visible and g.phone._action.text.contains("Consumir"), "botão de alimentação")
	g.phone._perform_action()
	_check(float(d.metabolism.body.saciedade) > before and p.bag.is_empty(), "comer consome o pão")
	p.bag.append("compras_rapidas")
	d.metabolism.body.hidratacao = 0.03
	_check(d.run_factor() < 1.0, "sede limita corrida")
	d.perform("saude")
	_check(d.run_factor() == 1.0 and int(d.metabolism.portions.compras_rapidas) == 1, "uma porção e recuperação")
	_save_load()
	_check(p.bag.has("compras_rapidas") and int(d.metabolism.portions.compras_rapidas) == 1, "bolsa e porções persistem")
	d.perform("saude")
	_check(p.bag.is_empty() and d.metabolism.portions.is_empty(), "a última porção esvazia a bolsa")
	d.metabolism.body.energia = 0.2
	p.mode = Player.SLEEP
	_advance(60.0)
	p.mode = Player.FOOT
	_check(float(d.metabolism.body.energia) > 0.3 and float(d.metabolism.body.sono) == 60.0 and p.health == health, "sono recupera energia sem dano")
	print("Saúde · ", g.phone.text_for("saude"))
	var body: Dictionary = d.metabolism.body
	var kg := float(body.peso)
	p.mode = Player.SLEEP
	_advance(1440.0 - Clock.minute_of_day() + 30.0)
	p.mode = Player.FOOT
	_check(float(body.peso) < kg and kg - float(body.peso) <= 1.0 / 7.0 + 0.001, "peso gradual ao virar o dia")
	_check(is_equal_approx(float(body.sono), 30.0) and int(body.kcal) == 0, "sono repartido entre os dias")
	_save_load()
	_check(is_equal_approx(float(body.peso), float(d.metabolism.body.peso)), "peso salvo")


func _job() -> void:
	var start := Game.money
	var spawn := p.global_position
	var old := spawn + Vector3.LEFT * 80.0
	g.hud.set_waypoint(old)
	var listing: String = g.phone.text_for("bico")
	_check(not d._offer.is_empty() and listing.contains("Gorjeta"), "oferta disponível pelo celular")
	if d._offer.is_empty():
		return
	print("Bico · ", listing)
	_check(Game.money == start and d.job.is_empty() and g.hud.waypoint == old, "consulta sem efeitos")
	g.phone._open("bico")
	_check(g.phone._action.visible and g.phone._action.text.contains("Aceitar"), "botão do bico")
	g.phone._perform_action()
	_check(d._tracked() and not d.job.coletado, "GPS para a loja")
	var route_m := roundi(d.desk.route_length(d.marker(), DB.v3(d.job.entrega)))
	_check(int(d.job.metros) == route_m, "valor e prazo usam o caminho pela calçada")
	p.global_position = d.marker() + Vector3.UP * 5.0
	_check(d.interact() == "", "andar errado bloqueia retirada")
	p.global_position = d.marker()
	var action: Array = p._find_interaction()
	_check(String(action[0]).contains("Retirar"), "prompt da loja")
	action[1].call()
	_check(d.job.coletado and d._tracked() and Game.money == start, "retirada muda rota sem pagar")
	_check(d.interact() == "", "entrega à distância bloqueada")
	var target: Vector3 = d.marker()
	_save_load()
	_check(d.marker().is_equal_approx(target) and d.job.coletado and d._tracked(), "rota depois de carregar")
	p.global_position = d.marker()
	var pay := int(d.job.pagamento) + int(d.cfg.bico.gorjeta)
	d.interact()
	d.interact()
	_check(Game.money == start + pay and int(d.income) == pay, "paga gorjeta uma vez")
	_check(g.hud.waypoint.is_equal_approx(old) and d.job.is_empty(), "recupera destino anterior")
	p.global_position = spawn
	d.text_for("bico")
	_check(d.action_for("bico").is_empty(), "intervalo entre bicos")
	_advance(float(d.cfg.bico.intervalo) + 1.0)
	d.text_for("bico")
	d.perform("bico")
	d.perform("bico")
	_check(not d.job.is_empty() and d.action_for("bico").contains("Confirmar"), "cancelamento pede confirmação")
	d.perform("bico")
	_check(d.job.is_empty() and Game.money == start + pay, "desistência sem pagamento")
	_advance(float(d.cfg.bico.intervalo) + 1.0)
	d.text_for("bico")
	d.perform("bico")
	if not d.job.is_empty():
		g.hud.set_waypoint(old)
		_advance(float(d.job.vence) - Clock.minutes + 1.0)
		_check(d.job.is_empty() and Game.money == start + pay and g.hud.waypoint.is_equal_approx(old), "prazo expirado preserva marcação manual")


func _delivery() -> void:
	var start := Game.money
	var location := p.global_position
	var listing: String = g.phone.text_for("rango")
	_check(not d._shop.is_empty() and listing.contains("Entrega"), "cardápio com entrega")
	if d._shop.is_empty():
		return
	print("Rango · ", listing)
	var price := int(d._shop.preco)
	Game.money = price - 1
	d.perform("rango")
	_check(d.order.is_empty() and Game.money == price - 1, "pedido sem saldo não parte")
	Game.money = start
	g.phone._open("rango")
	_check(g.phone._action.visible and g.phone._action.text.contains("Pedir"), "botão do Rango")
	g.phone._perform_action()
	print(g.phone._feedback.text)
	var courier: Person = d._courier()
	_check(courier and courier.is_adult() and courier.state == Person.WALK and Game.money == start - price, "adulto caminha e cobra uma vez")
	if not courier:
		return
	_check(courier.path.has(DB.v3(d.order.retirada)) and courier.path.has(location), "trajeto passa na loja e no destino")
	_check(d.interact().is_empty(), "sem retirada antecipada")
	_save_load()
	_advance(0.2)
	courier = d._courier()
	_check(courier and courier.state == Person.WALK and Game.money == start - price, "retoma espera sem cobrar outra vez")
	if not courier:
		return
	courier.on_screen = false
	g.region._tick(courier, 2.0, 200.0, Clock.minutes, 1.0, Engine.get_process_frames())
	_advance(0.2)
	_check(d.order.pronto and courier.pos.distance_to(location) <= 3.0, "entregador no destino")
	p.global_position += Vector3.RIGHT * 20.0
	_check(d.interact().is_empty(), "cliente distante não retira")
	p.global_position = location
	var pay := int(d.order.frete)
	var courier_money := courier.money
	var energy := int(d.metabolism.body.kcal)
	d.interact()
	_check(int(d.metabolism.body.kcal) > energy and courier.money == courier_money + pay, "come e remunera o entregador")
	_check(courier.state == Person.IDLE and d.order.is_empty(), "libera o morador")
	d.text_for("rango")
	d.perform("rango")
	if d.order.is_empty():
		_check(false, "segundo pedido")
		return
	courier = d._courier()
	courier.on_screen = false
	g.region._tick(courier, 2.0, 200.0, Clock.minutes, 1.0, Engine.get_process_frames())
	_advance(0.2)
	_save_load()
	_check(d.order.pronto and d.prompt().contains("Receber"), "pedido aguardando na porta persiste")
	_advance(float(d.order.vence) - Clock.minutes + 1.0)
	_advance(0.2)
	_check(d.order.is_empty() and Game.money == start - price, "estorno único após expirar")


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	if not g.get("daily"):
		get_tree().quit(1)
		return
	d = g.daily
	p = g.player
	g.region.prime(p.global_position, 210.0)
	var base := SaveGame.capture(g)
	print("Agora ", Clock.hhmm(), " em ", p.global_position, " · ", g.region.people.size(), " moradores")
	_health()
	SaveGame.apply(g, base)
	_job()
	SaveGame.apply(g, base)
	_delivery()
	base.erase("cotidiano")
	base.jogador.erase("bolsa")
	SaveGame.apply(g, base)
	_check(p.bag.is_empty() and d.job.is_empty() and d.order.is_empty() and int(d.metabolism.body.kcal) == 0, "partida antiga sem dados de cotidiano")
	print("COTIDIANO · ", checked, " verificações · ", failed, " falhas")
	get_tree().quit(1 if failed > 0 else 0)
