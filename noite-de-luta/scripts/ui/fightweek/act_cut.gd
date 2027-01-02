extends "res://scripts/ui/fightweek/week_act.gd"
## Corte de peso: a noite no banheiro do hotel. Segurar é ficar na água quente, soltar é sair. Quanto mais perto do limite, mais
## desce na balança e mais o corpo cobra; passar dele é apagar. Entre uma descida e outra, a escolha: voltar, respirar ou parar e
## subir na balança do jeito que está. O peso e o preço vão para a pesagem de verdade.
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const CLOCK := ["21:10", "21:50", "22:30", "23:10", "23:50", "00:30", "01:10"]
## Descidas que cabem na noite.
const TURNS := 6
const CALM := ["Entra devagar. Eu marco o tempo.", "Respira pelo nariz. Está rendendo.", "Isso. Ombro dentro da água.", "Pensa na caminhada até o octógono.", "Mais um pouco e a gente conversa."]
const WARN := ["Fala comigo. Que dia é hoje?", "Olha para mim. Quantos dedos?", "Está ficando quente. Decide você.", "Se formigar a mão, sai."]
const OUT := ["Sai! Agora!", "Chega! Sai da água!", "Levanta! Levanta!"]
const GOOD := ["No ponto. Foi no limite e saiu andando.", "Essa foi perfeita.", "É assim que se faz. Toalha."]
const EARLY := ["Saiu cedo. Dava mais.", "Já? O corpo nem abriu ainda.", "Foi pouco. Tem noite pela frente."]
const FAINT := ["Ei! Ei! Fica comigo! Chega de água por enquanto.", "Apagou. Deita no chão frio e respira."]

var _kg := 0.0
var _top := 0.0
var _need := 1.0
var _heat := 0.0
var _edge := 1.0
var _tired := 0.0
var _turn := 0
var _phase := "chega"
var _cost := 0.0
var _faints := 0
var _points := 0
var _chain := 0
var _quality := 0.0
var _dips := 0
var _signal := 0
var _over_t := 0.0
var _lost := 0.0 ## quanto esta descida já tirou
var _sweat := 0.0 ## o que ainda sai na toalha
var _beat := 0.0
var _beat_n := 0
var _word_t := 9.0
var _word := ""
var _word_ok := true
var _glow := GradientTexture2D.new()
var _shown := 0.0


func _enter() -> void:
	meter = false
	var rt: Dictionary = Promo.Rt.state(w, f)
	_kg = snappedf(float(rt.kg), 0.1)
	_shown = _kg
	_top = WeightPlan.scale_limit(b, Promotions.rules_for_bout(w, b))
	_need = maxf(0.2, _kg - _top)
	_glow.width = 256
	_glow.height = 256
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.06, 0.5)
	_glow.gradient = Gradient.new()
	_glow.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.05), Color(1, 1, 1, 1)])
	_glow.gradient.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var me: RefCounted = cast.me
	var coach: RefCounted = cast.coach
	stand(coach, stage.spots.tecnico, 0.55)
	coach.perform("anota", {})
	stand(me, stage.spots.balanca, PI * 0.5 + 0.12)
	me.perform("cintura", {})
	me.gaze = stage.screen.global_position + Vector3(0, 0.4, 2.2) * M
	if stage.screen != null:
		stage.screen.text = Fmt.dec(_kg, 1)
	_steam(0.25)
	frame(Vector3(0.95, 0.98, -0.6), Vector2(1.75, 1.95), Vector3(-0.20, 0.16, 1.0), 34.0, _room_for(), true, 0.08, 4.0)
	after(0.5, func() -> void:
		say(coach, coach.label, I18n.t("%s. O limite é %s. Falta %s e a noite é curta.") % [Fmt.kg(_kg), Fmt.kg(_top), Fmt.kg(_kg - _top)], 2, 60.0))
	after(3.6, _sink)


func _pick(rows: Array) -> String:
	return I18n.t(String(rows[rng.randi() % rows.size()]))


func _steam(v: float) -> void:
	for q: MeshInstance3D in stage.steam:
		q.set_meta(&"k", v)


## O número mora no alto: o corpo cabe abaixo dele e acima do botão.
func _room_for(choosing := false) -> Rect2:
	if tall():
		return Rect2(0.03, 0.19, 0.94, 0.36) if choosing else Rect2(0.02, 0.20, 0.96, 0.52)
	return Rect2(0.50, 0.27, 0.47, 0.66) if choosing else Rect2(0.12, 0.25, 0.76, 0.56)


func _sink() -> void:
	_phase = "fora"
	options = []
	hush()
	_heat = 0.0
	_lost = 0.0
	_signal = 0
	_over_t = 0.0
	_edge = clampf(rng.randf_range(0.86, 1.04) - _tired * 0.09, 0.55, 1.06)
	var me: RefCounted = cast.me
	stand(me, stage.spots.banho, 0.0)
	me.perform("banho", {"floor": 0.55, "rim": 2.38, "dip": 0.0})
	me.gaze = Vector3.INF
	var coach: RefCounted = cast.coach
	stand(coach, stage.spots.banco, (stage.spots.banho - stage.spots.banco).angle())
	coach.perform("senta", {"seat": 1.86, "lean": 0.40})
	coach.gaze = Vector3(stage.spots.banho.x - 0.25, 0.85, stage.spots.banho.y) * M
	_tub()
	if _dips == 0:
		say(cast.coach, cast.coach.label, _pick(CALM), 2, 60.0)


func _tub(cut := true) -> void:
	var at: Vector2 = stage.spots.banho
	if tall():
		frame(Vector3(at.x + 0.05, 0.70, at.y), Vector2(1.02, 1.05), Vector3(0.62, 0.50, 1.0), 32.0, _room_for(), cut, 0.16, 11.0)
	else:
		frame(Vector3(at.x + 0.62, 0.66, at.y + 0.1), Vector2(2.05, 1.02), Vector3(-0.02, 0.42, 1.0), 32.0, _room_for(), cut, 0.14, 11.0)


func _tick(delta: float) -> void:
	_word_t += delta
	_shown = move_toward(_shown, _kg, delta * maxf(0.4, absf(_kg - _shown) * 4.0))
	match _phase:
		"fora":
			if held:
				_phase = "agua"
				AudioManager.vibrate(15)
		"agua":
			_soak(delta)
		"toalha":
			var drop := minf(_sweat, delta * _sweat * 1.4)
			_sweat -= drop
			_kg -= drop
	_pulse(delta)


func _soak(delta: float) -> void:
	var me: RefCounted = cast.me
	if not held:
		_leave()
		return
	_heat += delta * (0.098 + 0.012 * _heat)
	# No começo pinga; perto do limite sai quase tudo.
	var h := _heat / _edge
	var run := _need * 0.082 * (0.10 + 0.90 * h * h) * (1.0 + 0.10 * _chain)
	_kg -= run * delta
	_lost += run * delta
	_cost += delta * _heat * _heat * 0.054
	me.act_data["dip"] = smoothstep(0.05, 0.85, _heat / _edge)
	me.tired = clampf(_heat * 1.1, 0.0, 1.0)
	_steam(0.5 + 1.1 * _heat)
	var near := _edge - _heat
	if _signal == 0 and near < 0.30:
		_signal = 1
		say(cast.coach, cast.coach.label, _pick(CALM), 2, 62.0)
	elif _signal == 1 and near < 0.15:
		_signal = 2
		say(cast.coach, cast.coach.label, _pick(WARN), 2, 66.0)
		AudioManager.vibrate(25)
	elif _signal == 2 and near < 0.03:
		_signal = 3
		say(cast.coach, cast.coach.label, _pick(OUT), 2, 90.0)
		AudioManager.vibrate(60)
	if _heat > _edge + 0.055:
		_over_t += delta
		me.act_data["limp"] = smoothstep(0.0, 0.5, _over_t)
		if _over_t > 0.28:
			_black_out()
	if _kg <= _top and _heat > 0.25 and _sweat <= 0.0 and _kg < _top - 0.25:
		# Não precisa de mais nada: o técnico tira da água.
		_leave()


func _leave() -> void:
	_phase = "toalha"
	_dips += 1
	_turn += 1
	var q := clampf((_heat - (_edge - 0.34)) / 0.34, 0.0, 1.0)
	_quality += q
	_sweat = _lost * (0.22 + 0.22 * q)
	var got := roundi(100.0 * q * (1.0 + 0.5 * _chain))
	_points += got
	if q > 0.78:
		_chain += 1
		_stamp(I18n.t("No limite") + "  +%d" % got, true)
		AudioManager.play("notify_good", -12.0)
		say(cast.coach, cast.coach.label, _pick(GOOD), 2, 62.0)
	elif q < 0.30:
		_chain = 0
		_stamp(I18n.t("Cedo demais"), false)
		say(cast.coach, cast.coach.label, _pick(EARLY), 2, 62.0)
	else:
		_stamp(I18n.t("Boa") + "  +%d" % got, true)
	_tired += 0.55 + 0.6 * q
	_sit()
	after(2.2, _ask)


func _black_out() -> void:
	_phase = "apagou"
	_dips += 1
	_turn += 2
	_faints += 1
	_chain = 0
	_tired += 1.6
	_cost += 0.35
	_sweat = 0.0
	held = false
	(cast.me as RefCounted).act_data["limp"] = 1.0
	AudioManager.play("impacto_grave", -8.0)
	AudioManager.vibrate(140)
	_stamp(I18n.t("Apagou"), false)
	say(cast.coach, cast.coach.label, _pick(FAINT), 2, 70.0)
	after(2.4, func() -> void:
		_heat = 0.0
		_sit())
	after(4.2, _ask)


func _sit() -> void:
	_heat = 0.0
	var me: RefCounted = cast.me
	me.tired = 0.7
	stand(me, stage.spots.cadeira, PI)
	me.perform("toalha", {"seat": 1.86})
	me.gaze = Vector3.INF
	(cast.coach as RefCounted).gaze = Vector3(stage.spots.cadeira.x, 1.1, stage.spots.cadeira.y) * M
	_steam(0.35)
	var at: Vector2 = stage.spots.cadeira
	frame(Vector3(at.x - 0.18, 0.84, at.y), Vector2(1.20, 1.15), Vector3(-1.0, 0.14, -0.28), 32.0, _room_for(true), true, 0.08, 6.0)


func _ask() -> void:
	_kg = snappedf(_kg, 0.01)
	if _kg <= _top + 0.001:
		_weigh()
		return
	if _turn >= TURNS:
		_weigh()
		return
	_phase = "escolha"
	offer([{"k": "volta", "t": I18n.t("Mais uma descida")}, {"k": "pausa", "t": I18n.t("Deitar no chão frio e respirar")}, {"k": "para", "t": I18n.t("Parar por aqui. Falta %s") % Fmt.kg(maxf(0.1, _kg - _top))}])


func _chosen(key: String, _i: int) -> void:
	match key:
		"volta":
			after(0.25, _sink)
		"pausa":
			_turn += 1
			_tired = maxf(0.0, _tired - 1.15)
			_cost = maxf(0.0, _cost - 0.10)
			_phase = "toalha"
			after(0.2, func() -> void:
				options = []
				(cast.me as RefCounted).tired = 0.2
				say(cast.coach, cast.coach.label, I18n.t("Dez minutos. Molha a boca e cospe."), 2, 62.0))
			after(2.0, _ask)
		"para":
			after(0.25, _weigh)


## O corpo continua perdendo água dormindo; de manhã a balança do quarto diz o que a do palco vai dizer.
func _weigh() -> void:
	_phase = "fim"
	options = []
	hush()
	var me: RefCounted = cast.me
	stand(me, stage.spots.balanca, PI * 0.5 + 0.12)
	me.perform("cintura", {})
	me.tired = 0.2
	me.gaze = stage.screen.global_position + Vector3(0, 0.0, 0.6) * M
	stand(cast.coach, stage.spots.tecnico, 0.55)
	cast.coach.perform("anota", {})
	cast.coach.gaze = Vector3.INF
	var was := _kg
	_kg = snappedf(maxf(_kg - _need * 0.10, _top - 0.4), 0.1)
	var made := _kg <= _top + 0.001
	_steam(0.15)
	frame(Vector3(1.05, 0.98, -0.60), Vector2(1.55, 1.95), Vector3(0.12, 0.22, 1.0), 34.0, _room_for(), true, 0.10, 3.0)
	_shown = was
	after(1.5, func() -> void:
		_stamp(Fmt.kg(_kg), made)
		AudioManager.play("notify_good" if made else "notify_bad", -8.0)
		AudioManager.vibrate(40)
		me.gaze = Vector3.INF
		if made:
			me.perform("muque", {"kind": 1}))
	after(3.1, _finish.bind(made))


func _finish(made: bool) -> void:
	var fair := Promo.fair_strain(w, f, b)
	var clean := _quality / maxf(1.0, _dips)
	var k_ := clampf(_cost / 1.15, 0.55, 1.7)
	var strain := fair * k_ + 0.014 * _faints + 0.005 * maxf(0.0, _dips - 4)
	Promo.set_cut(w, f, b, _kg, strain)
	var price := [I18n.t("leve"), I18n.t("normal"), I18n.t("pesado")][0 if strain < 0.008 else (1 if strain < 0.024 else 2)] as String
	var rows: Array = [[I18n.t("Na balança do quarto"), Fmt.kg(_kg), made], [I18n.t("Limite"), Fmt.kg(_top), true], [I18n.t("Preço no corpo"), price, strain < 0.024]]
	var head := I18n.t("No peso") if made else I18n.t("Faltou %s") % Fmt.kg(_kg - _top)
	var news := ""
	if _faints > 0:
		news = I18n.t("Apagou na banheira. O técnico quer o médico por perto até a hora da luta.")
	elif made and clean > 0.7:
		news = I18n.t("Corte limpo. Dá para dormir antes da pesagem.")
	elif made:
		news = I18n.t("O peso veio. Agora é dormir e não pensar em água.")
	else:
		news = I18n.t("A conta não fechou. Amanhã a balança decide na frente de todo mundo.")
	close({"k": "", "s": clampf(clean - 0.25 * _faints, 0.0, 1.0), "mark": float(_points), "unit": " " + I18n.t("pts"), "head": head, "news": news, "rows": rows})


func _stamp(text: String, good: bool) -> void:
	_word = text
	_word_ok = good
	_word_t = 0.0


## O coração: dois toques graves que apertam o passo com o calor.
func _pulse(delta: float) -> void:
	if _phase not in ["agua", "apagou"]:
		return
	_beat -= delta
	if _beat <= 0.0:
		_beat_n += 1
		var h := clampf(_heat / maxf(0.1, _edge), 0.0, 1.1)
		_beat = (0.16 if _beat_n % 2 == 1 else lerpf(0.86, 0.30, h)) * (1.0 if h < 0.95 else rng.randf_range(0.7, 1.5))
		AudioManager.play("impacto_grave", lerpf(-31.0, -16.0, h), 0.04)


func bot(_t: float, bad := false) -> void:
	match _phase:
		"fora":
			held = true
		"agua":
			held = _heat < (_edge + (0.3 if bad else -0.05))
		"escolha":
			if options_t > 0.5 and chosen < 0:
				_take(0)


# --- Desenho ----------------------------------------------------------------------------------

func _paint(s: float) -> void:
	var h := clampf(_heat / maxf(0.1, _edge), 0.0, 1.15)
	if _phase in ["agua", "apagou"] and h > 0.25:
		# A vista fecha pelas bordas: vermelha de calor, depois escura.
		var throb := 1.0 if AppSettings.reduce_motion else 1.0 + 0.10 * maxf(0.0, 1.0 - _beat * 5.0)
		var deep := smoothstep(0.35, 1.05, h)
		var tint := Color("#6E1408").lerp(Color("#050203"), smoothstep(0.75, 1.02, h))
		tint.a = deep * (0.92 if _phase == "agua" else 1.0)
		var grow := lerpf(1.45, 0.82, deep) / throb
		var box := Vector2(size.x, size.y) * grow
		draw_texture_rect(_glow, Rect2((size - box) * 0.5, box), false, tint)
		var top := maxf(0.0, (size.y - box.y) * 0.5)
		var flank := (size.x - box.x) * 0.5
		for r: Rect2 in [Rect2(0, 0, size.x, top), Rect2(0, size.y - top, size.x, top), Rect2(0, top, flank, size.y - top * 2.0), Rect2(size.x - flank, top, flank, size.y - top * 2.0)]:
			if r.size.x > 0.0 and r.size.y > 0.0:
				draw_rect(r, tint)
		if _phase == "apagou":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	# O número: é dele que todo mundo fala nesta noite.
	var under := _shown <= _top + 0.001
	var wide := 250.0 * s
	var x := (size.x - wide) * 0.5
	var y := (54.0 if tall() else 18.0) * s
	draw_rect(Rect2(x, y, wide, 84.0 * s), PLATE)
	draw_string(_bold, Vector2(x, y + 56.0 * s), Fmt.dec(_shown, 2 if _phase == "agua" else 1), HORIZONTAL_ALIGNMENT_CENTER, wide, roundi(58.0 * s), GREEN if under else Color("#FF5A4A"))
	draw_string(_mid, Vector2(x, y + 76.0 * s), I18n.t("limite %s") % Fmt.kg(_top), HORIZONTAL_ALIGNMENT_CENTER, wide, roundi(16.0 * s), Color(1, 1, 1, 0.75))
	# A noite passa em descidas.
	var cell := 34.0 * s
	var x0 := (size.x - cell * TURNS) * 0.5
	for i in TURNS:
		draw_rect(Rect2(x0 + i * cell + 2.0 * s, y + 92.0 * s, cell - 4.0 * s, 5.0 * s), Color(1, 1, 1, 0.9 if i >= _turn else 0.22))
	draw_string(_mid, Vector2(0, y + 120.0 * s), CLOCK[clampi(_turn, 0, CLOCK.size() - 1)], HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(18.0 * s), Color(1, 1, 1, 0.8))
	if _phase in ["fora", "agua"]:
		var w_ := minf(size.x - 48.0 * s, 380.0 * s)
		var r := Rect2((size.x - w_) * 0.5, size.y - (118.0 if tall() else 84.0) * s, w_, (72.0 if tall() else 58.0) * s)
		if said != "":
			r.position.y = size.y - (r.size.y + 22.0 * s)
		TapeBox.paint(get_canvas_item(), r, RED if held else PAPER, 7.0 * s)
		var text := I18n.t("Solte para sair") if held else I18n.t("Segure para entrar")
		PosterLabel.print_line(self, r.grow(-10.0 * s), text.to_upper(), roundi(30.0 * s), Color.WHITE if held else INK, 100.0, HORIZONTAL_ALIGNMENT_CENTER)
	shout(s, _word, _word_t, Color.WHITE if _word_ok else Color("#FF8A7A"), 0.64, 52.0)


## A legenda do técnico sobe para não cobrir o botão.
func _caption(s: float, foot: float) -> void:
	super._caption(s, foot - (92.0 * s if _phase in ["fora", "agua"] else 0.0))
