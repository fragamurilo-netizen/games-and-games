extends RefCounted
## Usos curtos sem mudar a posição do jogador. Revalida o acesso no instante
## da ação para não gastar tempo ou dinheiro depois de sair do cômodo.

const SOURCE := "res://data/life/uso_mobilia.json"
const Fitness := preload("res://scripts/play/conditioning.gd")
static var cfg: Dictionary = {}


static func prompt(player: Node3D, b: Building, obj: Dictionary) -> Array:
	if cfg.is_empty():
		cfg = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	if player.game.get("grooming") and player.game.grooming.cfg.locais.has(obj.def) and _near(player, b, obj):
		var title := "E  Cabelo e barba" if player.game.grooming.cfg.locais[obj.def] == "salao" else "E  Cuidados pessoais"
		return [title, func() -> void:
			if _near(player, b, obj):
				player.game.phone.show_phone()
				player.game.phone._open("cuidados")
		]
	var id: String = cfg.objetos.get(obj.def, "")
	if id.is_empty() or not player.game.get("daily") or not _near(player, b, obj):
		return []
	var action: Dictionary = cfg.acoes[id]
	var reason := _blocked(player, b, obj, action)
	if not reason.is_empty():
		return [reason, Callable()]
	var title := _label(player, action)
	if action.min > 0:
		title += String(cfg.tempo) % int(action.min)
	if action.has("gasto"):
		title += String(cfg.valor) % int(action.gasto)
	var fee := _fee(player.game.daily.metabolism, b, action)
	if fee > 0:
		title += "  ·  Passe R$ %d" % fee
	return [title, func() -> void: _use(player, b, obj, action)]


static func _label(player: Node3D, action: Dictionary) -> String:
	var title := "E  " + String(action.nome)
	if action.has("carga"):
		var force := float(player.game.daily.metabolism.body.get("forca", 0.35))
		title += "  ·  3 × 10  ·  %d kg" % roundi(lerpf(action.carga[0], action.carga[1], force))
	if action.get("luta") and player.get("fighter"):
		title += "  ·  " + player.fighter.style_name()
	return title


static func _fee(metabolism: RefCounted, b: Building, action: Dictionary) -> int:
	if action.has("kcal_kg") and "academia" in b.tags and int(metabolism.body.get("passe", -1)) != Clock.day():
		return int(metabolism.cfg.academia.diaria)
	return 0


static func _training_blocked(metabolism: RefCounted, action: Dictionary) -> String:
	if metabolism.needs_factor() < 1.0:
		return cfg.cansado
	var left := float(metabolism.body.get("pausas", {}).get(action.id, 0.0)) - Clock.minutes
	if left > 0:
		return "Descanso  ·  Repita em %d min" % ceili(left)
	return ""


static func _workout(player: Node3D, action: Dictionary, spent: float) -> void:
	var metabolism = player.game.daily.metabolism
	metabolism.exert(spent, float(action.get("cardio", 0.0)))
	if metabolism.body.has("grupos"):
		Fitness.record(metabolism.body, metabolism.cfg.academia, action)
	if action.get("luta") and player.get("fighter"):
		player.fighter.train(float(action.min))


static func outdoor(player: Player, obj: Dictionary, perform: bool) -> String:
	if cfg.is_empty():
		cfg = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	var id: String = cfg.objetos.get(obj.def, "")
	if id.is_empty():
		return ""
	var action: Dictionary = cfg.acoes[id]
	var metabolism = player.game.daily.metabolism
	var reason := _training_blocked(metabolism, action)
	if reason != "":
		return reason
	if not perform:
		return _label(player, action) + String(cfg.tempo) % int(action.min) + "  ·  Livre"
	var spent := float(action.kcal_kg) * float(metabolism.body.peso)
	_workout(player, action, spent)
	Clock.advance(float(action.min))
	return String(cfg.treino) % [action.nome, roundi(spent)]


static func _near(player: Node3D, b: Building, obj: Dictionary) -> bool:
	if not is_instance_valid(b):
		return false
	var delta: Vector3 = player.global_position - obj.pos
	if absf(delta.y) > 1.2 or Vector2(delta.x, delta.z).length_squared() > 2.56:
		return false
	var at := b.locate(player.global_position)
	return at.inside and at.unit == obj.unit and at.floor == obj.floor and at.room == obj.room


static func _blocked(player: Node3D, b: Building, obj: Dictionary, action: Dictionary) -> String:
	if not obj.slots.is_empty() and not obj.slots.any(func(s: Dictionary) -> bool: return s.user == -1):
		return cfg.ocupado
	if action.has("horas") and not Clock.in_window(Clock.hour_f(), action.horas[0], action.horas[1]):
		return action.fora
	if not b.is_open_at(Clock.hour_f(), Clock.weekday()):
		return cfg.fechado
	if action.has("kcal_kg"):
		if not b.is_open_at(fposmod(Clock.hour_f() + float(action.min) / 60.0, 24.0), Clock.weekday()):
			return "O treino ultrapassa o horário de fechamento."
		return _training_blocked(player.game.daily.metabolism, action)
	return ""


static func _use(player: Node3D, b: Building, obj: Dictionary, action: Dictionary) -> void:
	if not _near(player, b, obj):
		return
	var game = player.game
	var reason := _blocked(player, b, obj, action)
	if not reason.is_empty():
		game.hud.toast(reason, "info")
		return
	if action.has("gasto") and not game.household.move(-int(action.gasto), action.nome):
		game.hud.toast(cfg.sem_saldo, "info")
		return
	var metabolism = game.daily.metabolism
	var body: Dictionary = metabolism.body
	var fee := _fee(metabolism, b, action)
	if fee > 0:
		if not game.household.move(-fee, metabolism.cfg.academia.pagamento):
			game.hud.toast(cfg.sem_saldo, "info")
			return
		body.passe = Clock.day()
	if action.has("agua"):
		body.hidratacao = minf(1.0, float(body.hidratacao) + float(action.agua))
	for key in ["item", "bebida"]:
		if action.has(key):
			metabolism.eat(action[key])
	if action.get("pausa", false):
		var recover := float(metabolism.cfg.corpo.pausa_hora) + float(DB.need("energia").decai)
		body.energia = minf(1.0, float(body.energia) + float(action.min) * recover / 60.0)
	var spent := float(action.get("kcal_kg", 0.0)) * float(body.peso)
	if spent > 0.0:
		_workout(player, action, spent)
		if action.get("luta") and player.get("anim"):
			var dir: Vector3 = obj.pos - player.global_position
			player.rotation.y = atan2(dir.x, dir.z)
			player.anim.play_action("soco")
	if action.min > 0:
		Clock.advance(float(action.min))
	var text := String(cfg.estado) % [roundi(body.energia * 100), roundi(body.hidratacao * 100), roundi(body.saciedade * 100)]
	if spent > 0.0:
		text = String(cfg.treino) % [action.nome, roundi(spent)]
	if action.get("espelho") and body.has("forca"):
		text = "%.1f kg  ·  Força %d  ·  Fôlego %d  ·  Histórico no app Academia" % [body.peso, roundi(body.forca * 100), roundi(body.folego * 100)]
	game.hud.toast(text, "info")
