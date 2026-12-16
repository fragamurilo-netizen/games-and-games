class_name Fishing
extends Node3D
## Pesca de linha (cap. 12.3 e 15): o jogador para na beira da água, no píer ou no barranco do
## rio, escolhe a isca (1-4), segura o botão para medir a força do arremesso e solta. A boia cai
## na água e fica balançando; o peixe belisca, e quando a boia afunda de vez há menos de um
## segundo para fisgar (clique). Na briga, segurar o botão recolhe a linha e sobe a tensão; soltar
## deixa o peixe correr; A/D puxa a vara para o lado contrário da corrida e cansa o peixe mais
## depressa. Tensão no máximo arrebenta a linha; linha toda para fora também. Peixe na mão vai
## para a caixa de isopor e é vendido em quiosque, bar ou mercado. Qual peixe vem depende da água
## (FishWater), da hora, da isca, da chuva e da sorte (data/fishing.json).

signal caught(fish: Dictionary)

enum { OFF, READY, CHARGE, FLY, WAIT, BITE, FIGHT, REEL_IN }

const ROD_LEN := 2.5
const HB = preload("res://scripts/actors/human_builder.gd")

var player: Node3D           # Player
var state := OFF
var bait_i := 0
var cooler: Array = []        # peixes guardados: {id, nome, kg, valor}
var power := 0.0
var water: Dictionary = {}
var fish: Dictionary = {}
var fish_kg := 0.0
var fish_dist := 0.0
var fish_side := 0.0
var fish_stam := 1.0
var tension := 0.0
var steer := 0.0
var _charge_t := 0.0
var _t := 0.0
var _wait := 0.0
var _nibble_t := 0.0
var _bite_t := 0.0
var _burst := 0.0
var _burst_t := 0.0
var _side_t := 0.0
var _fly_t := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _bob := Vector3.ZERO
var _tip := Vector3.ZERO
var _reeling := false
var _rng := RandomNumberGenerator.new()
var _over_t := 0.0
var rod: MeshInstance3D
var line: MeshInstance3D
var _imesh: ImmediateMesh
var bobber: Node3D
var ui: CanvasLayer
var _ui_label: Label
var _ui_tension: ProgressBar
var _ui_line: ProgressBar
var _ui_power: ProgressBar


func _ready() -> void:
	name = "Pesca"
	_rng.randomize()
	_build_gear()
	_build_ui()
	_show(false)


# ------------------------------------------------------------------ começar e parar

static func find_spot(p: Node3D) -> Dictionary:
	## Água de pesca na frente de quem está em terra (2 a 14 m), ou {}.
	var pos := p.global_position
	var here := FishWater.sample(pos.x, pos.z)
	if not here.is_empty() and float(here["nivel"]) > pos.y - 0.2:
		return {}      # está dentro da água
	var fwd := p.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	for d in [2.0, 3.5, 5.0, 7.0, 9.5, 12.0, 14.0]:
		var q: Vector3 = pos + fwd * float(d)
		var w := FishWater.sample(q.x, q.z)
		if not w.is_empty() and float(w["fundo"]) > 0.5 and float(w["nivel"]) < pos.y + 0.5:
			return w
	return {}


func begin(p: Node3D) -> void:
	player = p
	state = READY
	tension = 0.0
	_show(true)
	_say_bait()


func end() -> void:
	state = OFF
	_show(false)


func busy() -> bool:
	return state == FIGHT or state == BITE


func bait() -> Dictionary:
	var bs: Array = DB.fishing.get("iscas", [])
	return bs[bait_i % bs.size()] if not bs.is_empty() else {"id": "camarao", "nome": "Camarão"}


func cooler_value() -> int:
	var v := 0
	for f: Dictionary in cooler:
		v += int(f["valor"])
	return v


func cooler_kg() -> float:
	var k := 0.0
	for f: Dictionary in cooler:
		k += float(f["kg"])
	return k


func sell_all() -> int:
	var v := cooler_value()
	cooler.clear()
	return v


# ------------------------------------------------------------------ entrada (chamada pelo Player)

func handle_input(ev: InputEvent) -> bool:
	if state == OFF:
		return false
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k: int = (ev as InputEventKey).physical_keycode
		if k >= KEY_1 and k <= KEY_4 and (state == READY or state == WAIT):
			bait_i = k - KEY_1
			if state == WAIT:
				_reel_in()
			_say_bait()
			return true
	# controle: direcional ← → troca a isca
	if ev is InputEventJoypadButton and ev.pressed and (state == READY or state == WAIT):
		var jb := (ev as InputEventJoypadButton).button_index
		if jb in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			bait_i = posmod(bait_i + (1 if jb == JOY_BUTTON_DPAD_RIGHT else -1), 4)
			if state == WAIT:
				_reel_in()
			_say_bait()
			return true
	if ev.is_action_pressed("atacar"):
		match state:
			READY:
				state = CHARGE
				_charge_t = 0.0
			WAIT:
				if _nibble_t > 0.0:
					_toast("Puxou cedo demais: o peixe só estava beliscando.", "info")
				_reel_in()
			BITE:
				_hook()
			FIGHT:
				_reeling = true
		return true
	if ev.is_action_released("atacar"):
		if state == CHARGE:
			_cast()
		_reeling = false
		return true
	return false


# ------------------------------------------------------------------ quadro a quadro

func tick(delta: float) -> void:
	if state == OFF or player == null:
		return
	_t += delta
	steer = Input.get_action_strength("mover_esq") - Input.get_action_strength("mover_dir")
	_reeling = _reeling and Input.is_action_pressed("atacar")
	match state:
		CHARGE:
			_charge_t += delta
			power = 1.0 - absf(fposmod(_charge_t / 1.1, 2.0) - 1.0)
		FLY:
			_fly_t += delta / 0.9
			var u := minf(_fly_t, 1.0)
			_bob = _from.lerp(_to, u) + Vector3(0, sin(u * PI) * (2.0 + power * 5.0), 0)
			if u >= 1.0:
				_land()
		WAIT:
			_wait -= delta
			_nibble_t -= delta
			if _nibble_t < -1.5 and _rng.randf() < delta * 0.35:
				_nibble_t = 0.35
			if _wait <= 0.0:
				_bite()
		BITE:
			_bite_t -= delta
			if _bite_t <= 0.0:
				_toast("O peixe soltou a isca.", "info")
				_reel_in()
		FIGHT:
			_fight(delta)
		REEL_IN:
			_bob = _bob.move_toward(_tip, delta * 14.0)
			if _bob.distance_to(_tip) < 0.5:
				state = READY
	_update_gear()
	_update_ui()


func _say_bait() -> void:
	_toast("Isca: %s  (1-4 troca)" % bait().get("nome", "?"), "info")


func _cast() -> void:
	var r := FishWater.rules()
	var fwd := player.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var dist := lerpf(float(r.get("arremesso_min", 6.0)), float(r.get("arremesso_max", 30.0)), power)
	_from = _tip
	_to = player.global_position + fwd * dist
	var w := FishWater.sample(_to.x, _to.z)
	_to.y = float(w["nivel"]) if not w.is_empty() else player.global_position.y - 1.0
	water = w
	_fly_t = 0.0
	state = FLY
	if player.get("anim"):
		(player.anim as HumanAnimator).play_action("lancar")


func _land() -> void:
	if water.is_empty() or float(water.get("fundo", 0.0)) < 0.4:
		_toast("A linha caiu fora d'água.", "info")
		_reel_in()
		return
	_splash(_to, 0.4)
	state = WAIT
	_nibble_t = -2.0
	_wait = _roll_wait()
	fish = {}


func _roll_wait() -> float:
	var r := FishWater.rules()
	var pool := _pool()
	var tot := 0.0
	for e: Array in pool:
		tot += float(e[1])
	# quanto mais peixe com vontade de comer, menos espera
	var k := clampf(tot / 12.0, 0.25, 3.0)
	if Weather.current and Weather.current.rain > 0.2:
		k *= float(r.get("bonus_chuva", 1.3))
	var mean := float(r.get("espera_media", 16.0)) / k
	return clampf(-log(maxf(_rng.randf(), 0.02)) * mean, 3.0, mean * 4.0)


func _hour_ok(h: String) -> bool:
	var now := Clock.hour_f()
	match h:
		"dia":
			return now >= 6.0 and now < 18.0
		"noite":
			return now >= 18.0 or now < 4.0
		"madrugada":
			return now >= 3.0 and now < 7.5 or now >= 17.0 and now < 19.5
	return true


func _pool() -> Array:
	var r := FishWater.rules()
	var out: Array = []
	var t := String(water.get("tipo", ""))
	var b := String(bait().get("id", ""))
	for f: Dictionary in DB.fishing.get("peixes", []):
		if not (f["aguas"] as Array).has(t):
			continue
		var wgt := float(f.get("raridade", 1.0))
		wgt *= float(r.get("bonus_hora", 2.2)) if _hour_ok(String(f.get("horas", "qualquer"))) else 0.6
		wgt *= float(r.get("bonus_isca", 2.5)) if (f.get("iscas", []) as Array).has(b) else 0.12
		out.append([f, wgt])
	return out


func _bite() -> void:
	var pool := _pool()
	var tot := 0.0
	for e: Array in pool:
		tot += float(e[1])
	if tot <= 0.0:
		_wait = 20.0
		return
	var x := _rng.randf() * tot
	for e: Array in pool:
		x -= float(e[1])
		if x <= 0.0:
			fish = e[0]
			break
	if fish.is_empty():
		fish = pool[0][0]
	var pw: Array = fish.get("peso", [0.5, 2.0])
	# peso: a maioria é pequena, os grandes são raros
	fish_kg = lerpf(float(pw[0]), float(pw[1]), pow(_rng.randf(), 2.2))
	state = BITE
	_bite_t = float(FishWater.rules().get("janela_fisgar", 0.95))
	_splash(_bob, 0.25)


func _hook() -> void:
	state = FIGHT
	fish_dist = _bob.distance_to(player.global_position)
	fish_stam = 1.0
	tension = 0.25
	_burst = 1.0
	_burst_t = 1.2
	_side_t = 0.0
	_over_t = 0.0
	fish_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_toast("Fisgou! Segure o botão para recolher; solte quando a linha esticar.", "info")


func _fight(delta: float) -> void:
	var r := FishWater.rules()
	var force := float(fish.get("forca", 1.0)) * (0.55 + 0.45 * sqrt(clampf(fish_kg / maxf(float(fish["peso"][1]), 0.1), 0.0, 1.0)) * 1.6)
	_burst_t -= delta
	if _burst_t <= 0.0:
		_burst = 1.0 if _rng.randf() < 0.35 * fish_stam + 0.1 else 0.0
		_burst_t = _rng.randf_range(0.8, 2.4)
	_side_t -= delta
	if _side_t <= 0.0:
		fish_side = -fish_side if _rng.randf() < 0.6 else fish_side
		_side_t = _rng.randf_range(1.2, 3.5)
	var pull := force * (0.35 + 0.65 * _burst) * (0.35 + 0.65 * fish_stam)
	var against := steer * fish_side < -0.3      # vara para o lado contrário da corrida
	if _reeling:
		tension += (0.22 + pull * 0.42 - (0.12 if against else 0.0)) * delta
		fish_dist -= float(r.get("recolher", 2.4)) * (1.0 - clampf(pull * 0.35, 0.0, 0.8)) * delta
	else:
		tension -= 0.55 * delta
		fish_dist += pull * 1.4 * delta
	tension = clampf(tension, 0.0, 1.2)
	fish_stam = maxf(fish_stam - delta * (0.035 + (0.05 if _reeling else 0.012) + (0.06 if against else 0.0)) / maxf(force, 0.3), 0.0)
	if tension >= 1.0:
		_over_t += delta
		if _over_t > 0.35:
			_toast("A linha arrebentou. Foi-se o %s." % String(fish.get("nome", "peixe")).to_lower(), "info")
			_reel_in()
			return
	else:
		_over_t = 0.0
	if fish_dist > float(r.get("linha_max", 48.0)):
		_toast("A linha acabou no molinete e arrebentou.", "info")
		_reel_in()
		return
	# boia/peixe acompanha: aproxima do jogador e corre para o lado
	var pp := player.global_position
	var dir := _bob - pp
	dir.y = 0
	if dir.length() < 0.1:
		dir = player.global_transform.basis.z
	dir = dir.normalized()
	var side := dir.cross(Vector3.UP)
	var target := pp + dir * fish_dist + side * fish_side * pull * 0.8 * delta * 10.0
	var w := FishWater.sample(target.x, target.z)
	target.y = float(w["nivel"]) - 0.05 if not w.is_empty() else _bob.y
	_bob = _bob.lerp(target, clampf(delta * 3.0, 0.0, 1.0))
	if _rng.randf() < delta * (2.0 + 4.0 * _burst):
		_splash(_bob, 0.2 + 0.2 * _burst)
	if fish_dist <= 1.6:
		_land_fish()


func _land_fish() -> void:
	var r := FishWater.rules()
	# lixo de vez em quando
	for j: Dictionary in DB.fishing.get("lixo", []):
		if _rng.randf() < float(j.get("chance", 0.0)) * 0.5:
			_toast("Veio só um(a) %s." % String(j["nome"]).to_lower(), "info")
			state = READY
			return
	var kg := snappedf(fish_kg, 0.01)
	var value := int(round(kg * float(fish.get("preco_kg", 10))))
	var nome := String(fish.get("nome", "Peixe"))
	if fish.has("descarte"):
		_toast("%s de %.2f kg. %s" % [nome, kg, fish["descarte"]], "info")
	elif cooler_kg() + kg > float(r.get("caixa_kg", 40.0)):
		_toast("%s de %.2f kg, mas a caixa de isopor está cheia: soltou." % [nome, kg], "info")
	else:
		var f := {"id": fish.get("id", ""), "nome": nome, "kg": kg, "valor": value}
		cooler.append(f)
		caught.emit(f)
		_toast("Pegou: %s, %s kg (vale uns R$ %d). Na caixa: %d peixe(s)." % [nome, String.num(kg, 2).replace(".", ","), value, cooler.size()], "dinheiro")
	fish = {}
	tension = 0.0
	state = READY


func _reel_in() -> void:
	state = REEL_IN
	fish = {}
	tension = 0.0
	_reeling = false


# ------------------------------------------------------------------ vara, linha e boia

func _build_gear() -> void:
	rod = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.004
	cm.bottom_radius = 0.013
	cm.height = ROD_LEN
	cm.radial_segments = 8
	rod.mesh = cm
	rod.material_override = Mats.painted(Color(0.08, 0.08, 0.09), 0.35)
	add_child(rod)
	var reel := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.035
	rm.bottom_radius = 0.035
	rm.height = 0.04
	reel.mesh = rm
	reel.material_override = Mats.painted(Color(0.55, 0.56, 0.58), 0.3, 0.8)
	reel.position = Vector3(0, -ROD_LEN * 0.5 + 0.35, 0.04)
	reel.rotation.z = PI * 0.5
	rod.add_child(reel)
	_imesh = ImmediateMesh.new()
	line = MeshInstance3D.new()
	line.mesh = _imesh
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.92, 0.92, 0.88, 0.8)
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.material_override = lm
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	bobber = Node3D.new()
	var top := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	top.mesh = sm
	top.material_override = Mats.painted(Color(0.85, 0.12, 0.08), 0.4)
	top.position.y = 0.02
	bobber.add_child(top)
	var bot := MeshInstance3D.new()
	var sm2 := SphereMesh.new()
	sm2.radius = 0.03
	sm2.height = 0.06
	bot.mesh = sm2
	bot.material_override = Mats.painted(Color(0.95, 0.95, 0.92), 0.4)
	bot.position.y = -0.015
	bobber.add_child(bot)
	var stick := MeshInstance3D.new()
	var cm2 := CylinderMesh.new()
	cm2.top_radius = 0.004
	cm2.bottom_radius = 0.004
	cm2.height = 0.08
	stick.mesh = cm2
	stick.material_override = top.material_override
	stick.position.y = 0.08
	bobber.add_child(stick)
	add_child(bobber)


func _show(on: bool) -> void:
	visible = on
	if ui:
		ui.visible = on


func _hand() -> Vector3:
	var body: Node3D = player.get("body")
	if body == null:
		return player.global_position + Vector3(0, 1.1, 0)
	var sk: Skeleton3D = body.get_node_or_null("esqueleto")
	if sk == null:
		return player.global_position + Vector3(0, 1.1, 0)
	return sk.global_transform * sk.get_bone_global_pose(HB.MAO_D).origin


func _update_gear() -> void:
	var hand := _hand()
	var fwd := player.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP)
	var lift := 0.55
	match state:
		CHARGE:
			lift = lerpf(0.9, 1.9, power)
		FIGHT:
			lift = 1.1 + tension * 0.3
		BITE, WAIT:
			lift = 0.5
	var dir := (fwd * cos(lift) + Vector3.UP * sin(lift) + side * steer * 0.35).normalized()
	if state == FIGHT:
		# a vara enverga para o lado do peixe
		var to_fish := (_bob - hand).normalized()
		dir = dir.lerp(to_fish, tension * 0.25).normalized()
	var base := hand - dir * 0.35
	var b := Basis()
	b.y = dir
	b.x = dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	b.z = b.x.cross(dir).normalized()
	rod.global_transform = Transform3D(b, base + dir * ROD_LEN * 0.5)
	_tip = base + dir * ROD_LEN
	if state == READY or state == CHARGE:
		_bob = _tip + Vector3(0, -0.6, 0)
	# boia: balança na água; no beliscão treme; na fisgada afunda
	var shown := _bob
	if state == WAIT:
		shown.y += sin(_t * 2.1) * 0.02
		if _nibble_t > 0.0:
			shown.y -= 0.05 * absf(sin(_t * 30.0))
	elif state == BITE:
		shown.y -= 0.14
	bobber.global_position = shown
	bobber.visible = state != FIGHT or fish_dist > 3.0
	# linha com barriga (menos quando está esticada)
	_imesh.clear_surfaces()
	_imesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var sag := 0.0 if state == READY or state == CHARGE else clampf(_tip.distance_to(shown) * 0.06, 0.0, 1.5) * (1.0 - clampf(tension, 0.0, 1.0))
	for i in 17:
		var u := float(i) / 16.0
		var p := _tip.lerp(shown, u)
		p.y -= sag * 4.0 * u * (1.0 - u)
		_imesh.surface_add_vertex(p)
	_imesh.surface_end()


func _splash(p: Vector3, strength: float) -> void:
	var w := Water.at_p(p)
	if w and w.has_method("splash"):
		w.call("splash", p, strength)


# ------------------------------------------------------------------ painel

func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	var box := PanelContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -190
	box.offset_right = 190
	box.offset_top = -168
	box.offset_bottom = -92
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.08, 0.72)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", sb)
	ui.add_child(box)
	var vb := VBoxContainer.new()
	box.add_child(vb)
	_ui_label = Label.new()
	_ui_label.add_theme_font_size_override("font_size", 14)
	vb.add_child(_ui_label)
	_ui_power = _bar(vb, Color(0.95, 0.75, 0.25))
	_ui_tension = _bar(vb, Color(0.9, 0.3, 0.2))
	_ui_line = _bar(vb, Color(0.35, 0.7, 0.95))


func _bar(parent: Control, col: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(340, 10)
	pb.show_percentage = false
	pb.max_value = 1.0
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	bg.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("fill", fg)
	pb.add_theme_stylebox_override("background", bg)
	parent.add_child(pb)
	return pb


func _update_ui() -> void:
	if ui == null:
		return
	var w := FishWater.label(String(water.get("tipo", ""))) if not water.is_empty() else ""
	var txt := ""
	_ui_power.visible = state == CHARGE
	_ui_tension.visible = state == FIGHT
	_ui_line.visible = state == FIGHT
	match state:
		READY:
			txt = "Isca: %s · segure o clique para arremessar · E sai" % bait().get("nome", "?")
		CHARGE:
			txt = "Força do arremesso"
			_ui_power.value = power
		FLY:
			txt = "..."
		WAIT:
			txt = "Esperando no %s · clique recolhe · 1-4 troca a isca" % w
		BITE:
			txt = "A boia afundou! Clique para fisgar"
		FIGHT:
			txt = "Tensão da linha · A/D contra o peixe · segure para recolher"
			_ui_tension.value = clampf(tension, 0.0, 1.0)
			_ui_line.value = clampf(fish_dist / float(FishWater.rules().get("linha_max", 48.0)), 0.0, 1.0)
		REEL_IN:
			txt = "Recolhendo a linha"
	if not cooler.is_empty():
		txt += "\nCaixa de isopor: %d peixe(s), %s kg" % [cooler.size(), String.num(cooler_kg(), 1).replace(".", ",")]
	_ui_label.text = txt


func _toast(t: String, kind: String) -> void:
	var g: Node = player.get("game") if player else null
	if g and g.get("hud"):
		g.hud.toast(t, kind)
	else:
		print("[pesca] ", t)
