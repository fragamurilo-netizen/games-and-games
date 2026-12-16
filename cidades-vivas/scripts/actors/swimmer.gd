class_name Swimmer
extends RefCounted
## Água para quem anda a pé (jogador; NPCs usam `float_y`). Três estados pela coluna de água:
## seco, andando na água (fica mais lento e a onda empurra) e nadando (o corpo boia na superfície,
## acompanha a onda, a corrente e o retorno levam, a espuma da arrebentação empurra para a praia).
## Fôlego: nadar rápido ou contra a corrente cansa; sem fôlego a pessoa afunda e começa a se
## afogar (dano até ser resgatada ou sair). Respingo ao cair na água.

enum { DRY, WADE, SWIM }

var state := DRY
var stamina := 1.0                 # 0..1
var drowning := 0.0                # s afundado
var _toast_t := 0.0
var _wake_t := 0.0
var _rip_warned := false


static func float_y(p: Vector3) -> float:
	## Altura dos pés de quem nada no ponto (o corpo deitado fica logo abaixo da superfície).
	if Ocean.current == null:
		return p.y
	return Ocean.current.height_at(p.x, p.z) - 0.16


func _cfg(k: String, d: float) -> float:
	if Ocean.current == null:
		return d
	return float(Ocean.current.cfg.get("nado", {}).get(k, d))


func update(pl: CharacterBody3D, wish: Vector3, run: bool, delta: float) -> Dictionary:
	## Chamado a cada quadro a pé. Devolve {"swim": bool, "slow": fator de velocidade ao andar,
	## "push": Vector3 de empurrão da água}. Quando "swim" é true o nado já moveu o corpo.
	var oc := Ocean.current
	if oc == null:
		return {"swim": false, "slow": 1.0, "push": Vector3.ZERO}
	var p := pl.global_position
	var surf := oc.height_at(p.x, p.z)
	var bed := oc.terrain.height(p.x, p.z)
	var col := surf - bed
	var feet_depth := surf - p.y
	var swim_d := _cfg("profundidade_nado", 1.2)
	var stand_d := _cfg("profundidade_pe", 0.95)
	_toast_t = maxf(_toast_t - delta, 0.0)
	var prev := state
	if state == SWIM:
		if col < stand_d:
			state = WADE
	elif col > swim_d and feet_depth > swim_d * 0.6:
		state = SWIM
	elif feet_depth > 0.12:
		state = WADE
	else:
		state = DRY
	if prev == DRY and state != DRY and absf(pl.velocity.y) > 3.0:
		oc.splash(p, clampf(absf(pl.velocity.y) / 6.0, 0.5, 2.0))
	if state == DRY:
		stamina = minf(stamina + delta * 0.08, 1.0)
		drowning = 0.0
		return {"swim": false, "slow": 1.0, "push": Vector3.ZERO}
	var flow := oc.velocity_at(p.x, p.z)
	if state == WADE:
		stamina = minf(stamina + delta * 0.04, 1.0)
		drowning = 0.0
		var dd := clampf(feet_depth, 0.0, 1.3)
		var slow := clampf(1.0 - dd * 0.5, 0.35, 1.0)
		var push := flow * clampf(dd * 0.9, 0.0, 0.9)
		push.y = 0.0
		return {"swim": false, "slow": slow, "push": push}
	# ---- nadando
	var spd := _cfg("velocidade_rapida", 1.85) if run and stamina > 0.05 else _cfg("velocidade", 1.05)
	var stroke := wish * spd
	var cur := oc.current_at(p.x, p.z)
	var against := maxf(-stroke.normalized().dot(cur), 0.0) * cur.length() if stroke.length() > 0.1 else 0.0
	var drain := (0.0 if stroke.length() < 0.1 else (1.0 / _cfg("folego_s", 150.0))) * (2.2 if run else 1.0) + against * 0.012
	stamina = clampf(stamina - drain * delta + (0.012 * delta if stroke.length() < 0.1 else 0.0), 0.0, 1.0)
	if stamina <= 0.0:
		stroke *= 0.25
	var v := stroke + Vector3(flow.x, 0, flow.z)
	pl.velocity.x = move_toward(pl.velocity.x, v.x, delta * 3.5)
	pl.velocity.z = move_toward(pl.velocity.z, v.z, delta * 3.5)
	var target := surf - 0.16 - (0.0 if stamina > 0.0 else minf(drowning * 0.35, 1.6))
	pl.velocity.y = clampf((target - p.y) * 6.0, -3.0, 4.0)
	pl.move_and_slide()
	_wake_t -= delta
	if _wake_t <= 0.0 and Vector2(pl.velocity.x, pl.velocity.z).length() > 0.5:
		oc.add_wake(pl.global_position, 0.25)
		_wake_t = 0.6
	if stamina <= 0.0:
		drowning += delta
	else:
		drowning = maxf(drowning - delta * 2.0, 0.0)
	if oc.rip_mask(Vector2(p.x, p.z)) > 0.4 and not _rip_warned:
		_rip_warned = true
		_say(pl, "Corrente de retorno puxando para o fundo. Nade de lado, paralelo à praia.")
	elif oc.rip_mask(Vector2(p.x, p.z)) < 0.1:
		_rip_warned = false
	if stamina < 0.2 and stamina > 0.0:
		_say(pl, "Cansado de nadar. Volte para a areia.")
	elif stamina <= 0.0:
		_say(pl, "Afogando! Sem fôlego.")
	return {"swim": true, "slow": 1.0, "push": Vector3.ZERO, "drown": drowning > 1.0}


func _say(pl: Node, msg: String) -> void:
	if _toast_t > 0.0:
		return
	_toast_t = 6.0
	var g: Variant = pl.get("game")
	if g and g.get("hud"):
		g.hud.toast(msg, "arma")
