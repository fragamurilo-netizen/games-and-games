class_name Swimmer
extends RefCounted
## Água para quem anda a pé (jogador; NPCs usam `float_y`). Três estados pela coluna de água:
## seco, andando na água (fica mais lento e a onda empurra) e nadando (o corpo boia na superfície,
## acompanha a onda, a corrente e o retorno levam, a espuma da arrebentação empurra para a praia).
## Fôlego: nadar rápido ou contra a corrente cansa; sem fôlego a pessoa afunda e começa a se
## afogar (dano até ser resgatada ou sair). Respingo ao cair na água.
## Molhado: a roupa escurece até onde a água chegou e seca aos poucos (mais rápido no sol, nunca
## na chuva); a pistola molhada falha; o celular no bolso estraga se a pessoa nadar com ele.
## Resgate: o salva-vidas (`BeachSafety`) chama `tow_to` e o nado passa a ser o reboque dele.
## Qualquer água: mar, rio, lago ou piscina (`Water.at`); no rio a correnteza leva como a do mar.
## Mergulho (segurando "agachar" no fundo, ou `dive_wish`): desce até ~2,6 m ou até perto do
## fundo, a onda empurra menos, gasta o ar (`breath`, apneia de ~40 s) e solta bolhas; sem ar
## volta à tona afogando.

enum { DRY, WADE, SWIM, DIVE }

var state := DRY
var stamina := 1.0                 # 0..1
var drowning := 0.0                # s afundado
var _toast_t := 0.0
var _wake_t := 0.0
var _rip_warned := false
var wet := 0.0                     # 0..1 quanto a roupa está encharcada
var wet_h := 0.0                   # até que altura do corpo (m dos pés) a água chegou
var gun_wet := 0.0                 # 0..1 pólvora/mecanismo molhado
var tow_to := Vector3.INF          # reboque do salva-vidas até este ponto da areia
var tow_speed := 1.4
var _shown_wet := -1.0
var breath := 1.0                  # 0..1 ar no mergulho
var dive_wish := false             # mergulhar (além da tecla "agachar"; usado no teste)
var _bubble_t := 0.0


static func float_y(p: Vector3) -> float:
	## Altura dos pés de quem nada no ponto (o corpo deitado fica logo abaixo da superfície).
	var w := Water.at(p.x, p.z)
	if w == null:
		return p.y
	return float(w.call("height_at", p.x, p.z)) - 0.16


func _cfg(k: String, d: float) -> float:
	return float(Water.cfg().get("nado", {}).get(k, d))


func update(pl: CharacterBody3D, wish: Vector3, run: bool, delta: float) -> Dictionary:
	## Chamado a cada quadro a pé. Devolve {"swim": bool, "slow": fator de velocidade ao andar,
	## "push": Vector3 de empurrão da água}. Quando "swim" é true o nado já moveu o corpo.
	var p := pl.global_position
	var oc: Object = Water.at(p.x, p.z)
	if oc == null:
		state = DRY
		drowning = 0.0
		breath = minf(breath + delta * 0.25, 1.0)
		stamina = minf(stamina + delta * 0.08, 1.0)
		return {"swim": false, "slow": 1.0, "push": Vector3.ZERO}
	var surf: float = oc.height_at(p.x, p.z)
	var bed: float = oc.bed_at(p.x, p.z)
	var col := surf - bed
	var feet_depth := surf - p.y
	var swim_d := _cfg("profundidade_nado", 1.2)
	var stand_d := _cfg("profundidade_pe", 0.95)
	_toast_t = maxf(_toast_t - delta, 0.0)
	var prev := state
	var want_dive := dive_wish or (InputMap.has_action("agachar") and Input.is_action_pressed("agachar"))
	if state == SWIM or state == DIVE:
		if col < stand_d:
			state = WADE
		elif want_dive and col > 1.6 and breath > (0.05 if state == DIVE else 0.3) and tow_to == Vector3.INF:
			state = DIVE
		else:
			state = SWIM
	elif col > swim_d and feet_depth > swim_d * 0.6:
		state = SWIM
	elif feet_depth > 0.12:
		state = WADE
	else:
		state = DRY
	if prev == DRY and state != DRY and absf(pl.velocity.y) > 3.0:
		oc.splash(p, clampf(absf(pl.velocity.y) / 6.0, 0.5, 2.0))
	if state != DIVE:
		breath = minf(breath + delta * 0.25, 1.0)
	if state == DRY:
		stamina = minf(stamina + delta * 0.08, 1.0)
		drowning = 0.0
		tow_to = Vector3.INF
		return {"swim": false, "slow": 1.0, "push": Vector3.ZERO}
	_soak(pl, feet_depth if state == WADE else 2.2)
	var flow: Vector3 = oc.velocity_at(p.x, p.z)
	if tow_to != Vector3.INF:
		return _towed(pl, delta)
	if state == WADE:
		stamina = minf(stamina + delta * 0.04, 1.0)
		drowning = 0.0
		var dd := clampf(feet_depth, 0.0, 1.3)
		var slow := clampf(1.0 - dd * 0.5, 0.35, 1.0)
		var push := flow * clampf(dd * 0.9, 0.0, 0.9)
		push.y = 0.0
		return {"swim": false, "slow": slow, "push": push}
	# ---- nadando ou mergulhando
	var diving := state == DIVE
	var spd := _cfg("velocidade_mergulho", 1.2) if diving else (_cfg("velocidade_rapida", 1.85) if run and stamina > 0.05 else _cfg("velocidade", 1.05))
	var stroke := wish * spd
	var cur: Vector3 = oc.current_at(p.x, p.z)
	var against := maxf(-stroke.normalized().dot(cur), 0.0) * cur.length() if stroke.length() > 0.1 else 0.0
	var drain := (0.0 if stroke.length() < 0.1 else (1.0 / _cfg("folego_s", 150.0))) * (2.2 if run else 1.0) + against * 0.012
	stamina = clampf(stamina - drain * delta + (0.012 * delta if stroke.length() < 0.1 else 0.0), 0.0, 1.0)
	if diving:
		breath = maxf(breath - delta / _cfg("apneia_s", 40.0), 0.0)
	if stamina <= 0.0:
		stroke *= 0.25
	# embaixo d'água a onda empurra menos (o vai e vem da onda cai com a profundidade)
	var v := stroke + Vector3(flow.x, 0, flow.z) * (0.5 if diving else 1.0)
	pl.velocity.x = move_toward(pl.velocity.x, v.x, delta * 3.5)
	pl.velocity.z = move_toward(pl.velocity.z, v.z, delta * 3.5)
	var no_air := stamina <= 0.0 or (diving and breath <= 0.0)
	var target := surf - 0.16 - (0.0 if not no_air else minf(drowning * 0.35, 1.6))
	if diving and not no_air:
		target = maxf(surf - _cfg("profundidade_mergulho", 2.6), bed + 0.3)
	pl.velocity.y = clampf((target - p.y) * (2.5 if diving else 6.0), -2.0 if diving else -3.0, 4.0)
	pl.move_and_slide()
	_wake_t -= delta
	if not diving and _wake_t <= 0.0 and Vector2(pl.velocity.x, pl.velocity.z).length() > 0.5:
		oc.add_wake(pl.global_position, 0.25)
		_wake_t = 0.6
	_bubble_t -= delta
	if diving and _bubble_t <= 0.0:
		oc.add_wake(pl.global_position, 0.08)        # bolhas chegando na superfície
		_bubble_t = 1.2
	if no_air:
		drowning += delta
	else:
		drowning = maxf(drowning - delta * 2.0, 0.0)
	if oc.rip_mask(Vector2(p.x, p.z)) > 0.4 and not _rip_warned:
		_rip_warned = true
		_say(pl, "Corrente de retorno puxando para o fundo. Nade de lado, paralelo à praia.")
	elif oc.rip_mask(Vector2(p.x, p.z)) < 0.1:
		_rip_warned = false
	if diving and breath < 0.25 and breath > 0.0:
		_say(pl, "Ficando sem ar. Solte para subir.")
	elif stamina < 0.2 and stamina > 0.0:
		_say(pl, "Cansado de nadar. Volte para a areia.")
	elif no_air:
		_say(pl, "Afogando! Sem fôlego.")
	return {"swim": true, "slow": 1.0, "push": Vector3.ZERO, "drown": drowning > 1.0, "dive": diving}


func is_towed() -> bool:
	return tow_to != Vector3.INF


func _towed(pl: CharacterBody3D, delta: float) -> Dictionary:
	## Rebocado pelo salva-vidas: sem controle, sem afogar, fôlego volta devagar.
	drowning = 0.0
	stamina = minf(stamina + delta * 0.05, 1.0)
	var to := tow_to - pl.global_position
	to.y = 0.0
	var v := to.normalized() * tow_speed if to.length() > 0.3 else Vector3.ZERO
	if state == WADE:
		return {"swim": false, "slow": 0.0, "push": v}
	pl.velocity.x = v.x
	pl.velocity.z = v.z
	var p := pl.global_position
	pl.velocity.y = clampf((float_y(p) - p.y) * 6.0, -3.0, 4.0)
	pl.move_and_slide()
	return {"swim": true, "slow": 1.0, "push": Vector3.ZERO, "drown": false}


func _soak(pl: Node, h: float) -> void:
	wet_h = maxf(wet_h if wet > 0.05 else 0.0, h)
	wet = 1.0
	if h > 1.0:
		gun_wet = 1.0
		var bag: Variant = pl.get("bag")
		if bag is Array and (bag as Array).has("celular"):
			var b := bag as Array
			b[b.find("celular")] = "celular_molhado"
			_toast_t = 0.0
			_say(pl, "O celular no bolso molhou e não liga mais.")


func dry(pl: Node, delta: float) -> void:
	## Todo quadro, em qualquer modo (a pé, dirigindo, sentado).
	var mc: Dictionary = Water.cfg().get("molhado", {})
	var rate := 1.0 / maxf(float(mc.get("secar_s", 300.0)), 1.0)
	var wx := Weather.current
	if wx:
		if wx.rain > 0.2:
			# na chuva ninguém seca; molha do alto para baixo
			wet = maxf(wet, wx.rain * 0.75)
			wet_h = maxf(wet_h, 2.2)
			rate = 0.0
		elif wx.state == "sol":
			rate *= float(mc.get("secar_sol_mult", 1.8))
	wet = maxf(wet - delta * rate, 0.0)
	gun_wet = maxf(gun_wet - delta / maxf(float(mc.get("pistola_secar_s", 240.0)), 1.0), 0.0)
	if absf(wet - _shown_wet) > 0.01 or wet == 0.0 and _shown_wet != 0.0:
		_shown_wet = wet
		apply_wet(pl.get("body"), wet, wet_h)


static func apply_wet(body: Variant, amount: float, height: float) -> void:
	## Escurece a roupa (e dá brilho à pele e ao cabelo) até `height` metros dos pés.
	if not body is Node:
		return
	for c in (body as Node).find_children("*", "GeometryInstance3D", true, false):
		var g := c as GeometryInstance3D
		g.set_instance_shader_parameter("soak", amount)
		g.set_instance_shader_parameter("soak_h", height)


func gun_misfires(rng: RandomNumberGenerator) -> bool:
	## Pistola que foi para a água falha (pólvora e mecanismo molhados) até secar.
	var mc: Dictionary = Water.cfg().get("molhado", {})
	return gun_wet > 0.05 and rng.randf() < gun_wet * float(mc.get("falha_pistola", 0.8))


func _say(pl: Node, msg: String) -> void:
	if _toast_t > 0.0:
		return
	_toast_t = 6.0
	var g: Variant = pl.get("game")
	if g and g.get("hud"):
		g.hud.toast(msg, "arma")
