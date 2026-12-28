extends VBoxContainer
## Leitura posterior. Um passo do seletor corresponde a uma ação, inclusive
## quando uma sequência inteira compartilha a mesma marca de relógio.
const Recording := preload("res://scripts/systems/bout_recording.gd")
const RESULTS := {"slip":"Esquiva", "block":"Bloqueio", "cover":"Guarda fechada",
	"parry":"Desvio", "legback":"Recuo", "check":"Defesa de canela", "range":"Fora de alcance",
	"head":"Cabeça", "body":"Tronco", "legs":"Pernas", "solto":"Em pé", "chao":"Chão"}
var _beats: Array
var _names: Array
var _ids := []
var _seek: Callable
var _slider := HSlider.new()
var _summary: Label
var _text: Label


static func action(beat: Dictionary) -> String:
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
	add_theme_constant_override(&"separation", UITokens.S2)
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
	_summary = UIKit.label("", "H3", true)
	add_child(_summary)
	_text = UIKit.label("", "Small", true)
	add_child(_text)
	add_child(UIKit.button(I18n.t("Rever lance"), "InkButton", _watch, "play"))
	_show_read(0)
	return true


func _step(amount: int) -> void:
	_slider.value += amount


func _watch() -> void:
	var index: int = _ids[int(_slider.value)]
	var selection := Recording.clip(_beats, index)
	UIManager.close_modal()
	_seek.call(int(_beats[index].r), selection)


func _show_read(value: float) -> void:
	var index: int = _ids[int(value)]
	var beat: Dictionary = _beats[index]
	var info: Dictionary = beat.read
	var side := int(beat.side)
	var target := String(beat.get("z", ""))
	var result := String(info.outcome)
	if beat.has("hit"):
		if beat.hit:
			result = "Acerto" if float(beat.get("quality", 1.0)) >= 0.5 else "De raspão"
		elif result == "":
			result = "Erro"
	_summary.text = "%s   ·   #%d\n%s   /   %s" % [clock(beat), beat.id, _names[side], action(beat)]
	var where := String(FightEngine.GPOS_NAME.get(beat.g, "Chão")) if beat.pos == "chao" else ("Clinch" if beat.pos == "clinch" else "Em pé")
	var line := [where + ("  ·  Grade" if beat.cage else ""), RESULTS.get(target, target), RESULTS.get(result, result.capitalize())]
	var lines := PackedStringArray(["  /  ".join(line.filter(func(s): return s != "")), ""])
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
