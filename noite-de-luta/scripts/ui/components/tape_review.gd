extends VBoxContainer
## Leitura posterior. Um passo do seletor corresponde a uma ação, inclusive
## quando uma sequência inteira compartilha a mesma marca de relógio.
const Recording := preload("res://scripts/systems/bout_recording.gd")
const Patterns := preload("res://scripts/systems/tape_patterns.gd")
const Defense := preload("res://scripts/systems/defense_read.gd")
const RESULTS := {"back":"Recuo", "lean":"Recuo de tronco", "roll":"Pêndulo", "slip":"Esquiva", "block":"Bloqueio", "cover":"Guarda fechada",
	"parry":"Desvio", "legback":"Recuo", "check":"Defesa de canela", "range":"Fora de alcance",
	"head":"Cabeça", "body":"Tronco", "legs":"Pernas", "solto":"Em pé", "chao":"Chão"}
var _beats: Array
var _names: Array
var _ids := []
var _seek: Callable
var _slider: HSlider
var _summary: Label
var _text: Label
var _timing: Label
var _status: Label
var _chart: TargetChart
var _pattern: Label
var _tip: Label
var _risk: Label
var _origin: Button
var _next: Button
var _patterns: Patterns
var _details: Button
var _train: Button


## Comprimento preenchido = acertos / tentativas. As barras de cada lado
## têm a própria escala. Os dois numeradores continuam legíveis no celular.
class TargetChart:
	extends Control
	var totals := []
	var names := []
	const LABELS := ["Cabeça", "Corpo", "Pernas", "Quedas"]

	func _init() -> void:
		custom_minimum_size.y = 172.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if totals.is_empty():
			return
		var font := get_theme_default_font()
		var number := DataTable.tabular_font()
		var half := size.x * 0.5
		var span := maxf(0.0, half - 140.0)
		for i in 2:
			var color := FightHud.corner_ink(i)
			var x := 0.0 if i == 0 else half
			draw_string(font, Vector2(x, 23), names[i], HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, half, UITokens.F_BODY_SMALL, color)
			for k in LABELS.size():
				var y := 53.0 + 35.0 * k
				var tally: Vector2i = totals[i][k]
				var label := "%d/%d" % [tally.x, tally.y] if tally.y > 0 else "–"
				draw_string(number, Vector2(0.0 if i == 0 else size.x - 80.0, y), label,
					HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, 80.0, UITokens.F_META, UIColors.TEXT if tally.y else UIColors.DIM)
				var edge := half + (-62.0 if i == 0 else 62.0)
				draw_rect(Rect2(edge - span if i == 0 else edge, y - 12, span, 9), UIColors.SURFACE_3)
				if tally.x > 0:
					var extent := span * tally.x / tally.y
					draw_rect(Rect2(edge - extent if i == 0 else edge, y - 12, extent, 9), FightHud.corner_color(i))
				if i == 0:
					draw_string(font, Vector2(half - 60.0, y), I18n.t(LABELS[k]), HORIZONTAL_ALIGNMENT_CENTER, 120.0, UITokens.F_META, UIColors.MUTED)


static func action(beat: Dictionary) -> String:
	var technique := String(beat.get("tecnica", ""))
	if FightEngine.Pilot.Striking.SPECIAL.has(technique):
		return FightEngine.Pilot.Striking.SPECIAL[technique].label
	var key := String(beat.get("k", beat.get("gk", beat.get("td", beat.get("sub", beat.type)))))
	return String(FightEngine.STRIKE_NAMES.get(key, key)).trim_prefix("um ").trim_prefix("uma ").replace("_", " ").capitalize()


static func clock(beat: Dictionary) -> String:
	return "R%d  ·  %s" % [beat.r, Fmt.clock(FightEngine.ROUND_S - float(beat.t))]


func setup(beats: Array, pair: Array[Fighter], seek: Callable) -> bool:
	_beats = beats
	_names = [pair[0].short_name(), pair[1].short_name()]
	_seek = seek
	for j in beats.size():
		if beats[j].has("read") and int(beats[j].side) in [0, 1]:
			_ids.append(j)
	if _ids.is_empty():
		return false
	_slider = HSlider.new()
	_chart = TargetChart.new()
	add_theme_constant_override(&"separation", UITokens.S2)
	_patterns = Patterns.new(_beats)
	var title := UIKit.hbox(UITokens.S2)
	var header := UIKit.label(I18n.t("Leitura da luta"), "Section")
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_child(header)
	_timing = UIKit.label("", "Caps")
	_timing.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_child(_timing)
	var close := UIKit.icon_button("close", UIManager.close_modal, I18n.t("Fechar"))
	# No limite do recorte da folha, o contorno externo perderia dois lados.
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = UIColors.MUTED
	close.add_theme_stylebox_override(&"focus", focus)
	title.add_child(close)
	add_child(title)
	var bar := UIKit.hbox(UITokens.S1)
	bar.add_child(UIKit.icon_button("back", _step.bind(-1), I18n.t("Lance anterior")))
	_slider.max_value = _ids.size() - 1
	_slider.step = 1
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.custom_minimum_size.y = 44
	_slider.value_changed.connect(_show_read)
	bar.add_child(_slider)
	bar.add_child(UIKit.icon_button("forward", _step.bind(1), I18n.t("Próximo lance")))
	add_child(bar)
	_summary = UIKit.label("", "Section", true)
	add_child(_summary)
	_status = UIKit.label("", "Small", true)
	add_child(_status)
	var panel := UIKit.card("CardHighlight", UITokens.S1)
	_pattern = UIKit.label("", "Caps", true)
	panel.add_child(_pattern)
	_tip = UIKit.label("", "H3", true)
	panel.add_child(_tip)
	_risk = UIKit.label("", "Small", true)
	panel.add_child(_risk)
	var row := UIKit.hbox(UITokens.S1)
	_origin = UIKit.button("", "GhostButton", _watch_origin, "play")
	_next = UIKit.button(I18n.t("Outro padrão"), "GhostButton", _next_pattern, "forward")
	for button in [_origin, _next]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = UITokens.H_BUTTON_SM
		row.add_child(button)
	_next.visible = not _patterns.moments.is_empty()
	panel.add_child(row)
	add_child(UIKit.card_panel(panel))
	add_child(UIKit.section(I18n.t("Acertos / tentativas até aqui no round")))
	_chart.names = _names
	add_child(_chart)
	var controls := UIKit.hbox(UITokens.S2)
	var play := UIKit.button(I18n.t("Rever lance"), "InkButton", _watch)
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(play)
	_details = UIKit.button(I18n.t("Detalhes"), "GhostButton", _toggle_details, "tactics")
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(_details)
	add_child(controls)
	_train = UIKit.button("Treinar resposta ao golpe","GhostButton",_practice.bind(pair),"tactics")
	_train.name = "TreinarResposta"
	add_child(_train)
	_text = UIKit.label("", "Small", true)
	_text.visible = false
	add_child(_text)
	var first := 0
	if not _patterns.decisions.is_empty():
		first = _ids.find(_patterns.decisions.front())
	elif not _patterns.moments.is_empty():
		first = _ids.find(_patterns.moments.front())
	_slider.set_value_no_signal(first)
	_show_read(first)
	return true


## Ensaio alternativo. Nenhuma ordem ou resultado volta à gravação.
func _practice(pair: Array[Fighter]) -> void:
	var b: Dictionary = _beats[_ids[int(_slider.value)]]
	if not _train.visible:
		return
	UIManager.push("tecnicas",{"practice":pair,"strike":b.k,"attacker":int(b.side)})


func _toggle_details() -> void:
	_text.visible = not _text.visible
	_details.text = I18n.t("Ocultar" if _text.visible else "Detalhes")


func _next_pattern() -> void:
	var here: int = _ids[int(_slider.value)]
	var current: Dictionary = _patterns.insights.get(here, {})
	var offset := _patterns.moments.bsearch(here, false)
	var first := -1
	for k in _patterns.moments.size():
		var index: int = _patterns.moments[(offset + k) % _patterns.moments.size()]
		if first < 0:
			first = index
		var other: Dictionary = _patterns.insights[index]
		if current.get("key", "") != other.key or current.get("origin", -1) != other.origin:
			_slider.value = _ids.find(index)
			return
	if first >= 0:
		_slider.value = _ids.find(first)


func _watch_origin() -> void:
	var insight: Dictionary = _patterns.insights.get(_ids[int(_slider.value)], {})
	if not insight.is_empty():
		_play_clip(insight.get("reply", insight.origin))


func _guidance(beat: Dictionary, index: int) -> void:
	var side := int(beat.side)
	_chart.totals = _patterns.totals[index]
	_chart.queue_redraw()
	var data: Dictionary = _patterns.insights.get(index, {})
	_origin.visible = not data.is_empty()
	_next.disabled = _patterns.moments.size() == 1 and index == _patterns.moments[0]
	_pattern.add_theme_color_override(&"font_color", FightHud.corner_ink(side))
	_risk.add_theme_color_override(&"font_color", UIColors.MUTED)
	if data.is_empty():
		_pattern.text = I18n.t("Decisão de %s") % _names[side]
		_tip.text = I18n.t(beat.read.reason.replace("_", " "))
		_risk.text = "  ·  ".join(beat.read.limits)
		if beat.read.has("reach_m") and _risk.text.is_empty():
			_risk.text = I18n.t("Alcance %.2f m   ·   Alvo %.2f m   ·   %.0f ms") % [beat.read.reach_m, beat.read.target_m, beat.read.arrival_s * 1000.0]
		return
	# A série inteira pode caber no mesmo segundo. O identificador
	# distingue o bloqueio da resposta mesmo nesse caso.
	_origin.text = I18n.t("Defesa #%d") % _beats[data.origin].id
	_pattern.add_theme_color_override(&"font_color", FightHud.corner_ink(1-side))
	if data.key == "stuffed":
		_pattern.text = I18n.t("Duas quedas defendidas por %s") % _names[1-side]
		_tip.text = I18n.t("Esconda a entrada com o jab ou encurte no clinch.")
		_risk.text = I18n.t("Repetir a entrada sem preparo expõe o pescoço.")
		return
	var key: String = data.key
	var line: String = RESULTS[Defense.LINE[key]]
	_pattern.text = I18n.t("%s  ·  %s  ·  %d/%d recentes (%s)") % [_names[1-side], I18n.t(Defense.LABEL[key]), data.count, data.n, I18n.t(line)]
	_tip.text = I18n.t(Defense.TIP[key])
	if data.has("reply"):
		var counter: Dictionary = _beats[data.reply]
		_origin.text = I18n.t("Resposta #%d") % counter.id
		_risk.text = I18n.t("%s já respondeu a essa defesa com %s.") % [_names[1-side], action(counter).to_lower()]
	elif beat.read.stamina < 0.30:
		_risk.text = I18n.t("Pouco fôlego para repetir uma série longa.")
	elif "Apoio comprometido" in beat.read.limits:
		_risk.text = I18n.t("Apoio instável. Evite girar sobre a perna atingida.")
	else:
		_risk.text = I18n.t(Defense.RISK[key])


func _step(amount: int) -> void:
	_slider.value += amount


func _watch() -> void:
	_play_clip(_ids[int(_slider.value)])


func _play_clip(index: int) -> void:
	var selection := Recording.clip(_beats, index)
	UIManager.close_modal()
	_seek.call(int(_beats[index].r), selection)


func _show_read(value: float) -> void:
	var index: int = _ids[int(value)]
	var beat: Dictionary = _beats[index]
	_train.visible = beat.type=="golpe" and beat.pos=="solto" and FightEngine.STRIKES.has(beat.get("k",""))
	var info: Dictionary = beat.read
	var side := int(beat.side)
	var target := String(beat.get("z", ""))
	var result := String(info.outcome)
	if beat.has("hit"):
		if beat.hit:
			result = "Acerto" if float(beat.get("quality", 1.0)) >= 0.5 else "De raspão"
		elif result == "":
			result = "Erro"
	_timing.text = "%s   ·   #%d" % [clock(beat), beat.id]
	_summary.text = "%s   /   %s" % [_names[side], action(beat)]
	_summary.add_theme_color_override(&"font_color", FightHud.corner_ink(side))
	_guidance(beat, index)
	var where := String(FightEngine.GPOS_NAME.get(beat.g, "Chão")) if beat.pos == "chao" else ("Clinch" if beat.pos == "clinch" else "Em pé")
	var line := [I18n.t(where) + ("  ·  " + I18n.t("Grade") if beat.cage else ""), I18n.t(RESULTS.get(target, target)), I18n.t(RESULTS.get(result, result.capitalize()))]
	_status.text = "  /  ".join(line.filter(func(s): return s != ""))
	if _patterns.insights.get(index, {}).get("applied", false):
		_status.text += "  ·  " + I18n.t("IA leu a defesa")
	var lines := PackedStringArray()
	var expected := String(beat.get("anticipate", ""))
	if RESULTS.has(expected) and beat.has("commitment"):
		var outcome := I18n.t("Leu o alvo") if expected == target else I18n.t("Surpreendido")
		lines.append("%s  ·  %s  ·  %s" % [_names[1-side], outcome, RESULTS[expected]])
		lines.append(I18n.t("Compromisso da defesa") + "  %d%%" % roundi(float(beat.commitment) * 100.))
		lines.append("")
	var other: Dictionary = info.opponent
	# O rival pode estar reagindo. Sua última decisão independente até aqui
	# é a única comparação legítima. Nunca pedir a próxima escolha ao motor.
	var previous: Dictionary = {}
	for j in range(index - 1, -1, -1):
		if _beats[j].r != beat.r:
			break
		if _beats[j].side == 1-side and _beats[j].has("read"):
			previous = _beats[j]
			break
	for row: Array in [[side, info, info], [1-side, other, previous.get("read", {})]]:
		var seen: Dictionary = row[1].observed
		var choice: Dictionary = row[2]
		var suffix := ""
		if row[0] != side and not previous.is_empty():
			suffix = "  ·  #%d" % previous.id
		lines.append("%s  ·  %s  ·  %d%%" % [_names[row[0]], row[1].profile, roundi(100.0*float(row[1].stamina))])
		if row[1].has("plan"):
			var plan: Array = row[1].plan
			lines.append("  ·  ".join([FightPlan.label_of("distancia", plan[0]), FightPlan.label_of("postura", plan[1]), FightPlan.label_of("jogo", plan[2])]))
		lines.append("Finta %.2f   ·   Saída %.2f   ·   Grade %.2f   ·   Levantada %.2f" % [seen.feint, seen.pivot, seen.fence, seen.failed_rise])
		if not row[1].limits.is_empty():
			lines.append("  /  ".join(row[1].limits))
		if not choice.is_empty():
			var options := PackedStringArray()
			for option: Dictionary in choice.options:
				options.append("%s %s%%" % [String(option.action).replace("_", " "), Fmt.dec(float(option.score)*100.0, 1)])
			if not options.is_empty():
				lines.append("  ·  ".join(options) + suffix)
			lines.append("%s  →  %s%s" % [choice.reason, String(choice.chosen).replace("_", " "), suffix])
		elif row[0] != side:
			lines.append("Ainda sem iniciativa neste round.")
		lines.append("")
	if info.has("reach_m"):
		lines.append("Alcance %.2f m   ·   Alvo %.2f m   ·   %.0f ms" % [info.reach_m, info.target_m, info.arrival_s * 1000.0])
	_text.text = "\n".join(lines)
