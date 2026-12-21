extends VBoxContainer
## O minuto do córner na tela (3.63): cinco cuidados, tempo para dois. Cada linha mostra o estado
## do atleta e quem da comissão faz o serviço. As escolhas entram em `FightCorner.apply` quando o
## round começa.

const Corner := preload("res://scripts/systems/fight_corner.gd")
const ICON := {"folego": "heart", "rosto": "cross", "perna": "shield", "tatica": "tactics", "cobrar": "bolt"}
const WORKER := {"folego": ["fisico"], "rosto": ["fisio"], "perna": ["fisio"], "tatica": ["striking", "wrestling", "jiujitsu"], "cobrar": ["psicologo", "striking", "wrestling", "jiujitsu"]}

signal changed

var picks: Array = []
var _e: FightEngine
var _side := 0
var _team: Team
var _advice: Dictionary
var _rows: Dictionary = {}


func setup(e: FightEngine, side: int, team: Team, advice: Dictionary, kept: Array = []) -> void:
	_e = e
	_side = side
	_team = team
	_advice = advice
	add_theme_constant_override(&"separation", UITokens.S1)
	picks = kept.duplicate() if not kept.is_empty() else Corner.suggest(e, side)
	# O que mais falta vem em cima, já marcado.
	for key: String in Corner.ranked(e, side):
		add_child(_row(key))
	_mark()


## Duas escolhas: a terceira toma o lugar da mais antiga.
func toggle(key: String) -> void:
	if key in picks:
		picks.erase(key)
	else:
		picks.append(key)
		while picks.size() > Corner.PICKS:
			picks.pop_front()
	_mark()
	changed.emit()


func _row(key: String) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	h.add_child(UIKit.icon_rect(String(ICON[key]), 30, UIColors.MUTED))
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.label(String(Corner.CARE[key][0]), "H3"))
	var who := UIKit.label(_worker(key), "Meta")
	who.clip_text = true
	v.add_child(who)
	h.add_child(v)
	var now := state(key)
	var l := UIKit.colored(String(now[0]), now[1], "Small", key == "tatica")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if key == "tatica":
		l.custom_minimum_size.x = 200
		l.max_lines_visible = 2
	h.add_child(l)
	var tick := UIKit.icon_rect("check", 26, UIColors.ACCENT)
	h.add_child(tick)
	var row := UIKit.tap_row(h, func(): toggle(key), "RowPanel", true)
	row.set_meta(&"care", key)
	_rows[key] = [row, tick]
	return row


func _mark() -> void:
	for key: String in _rows:
		var on := key in picks
		UIKit.set_row_selected(_rows[key][0], on)
		(_rows[key][1] as Control).modulate.a = 1.0 if on else 0.0


## O nome de quem cuida, ou a falta que ele faz.
func _worker(key: String) -> String:
	if _team == null or not _team.is_user:
		return I18n.t("Córner da equipe")
	var best := {}
	for role: String in WORKER[key]:
		var s := _team.staff_of(role)
		if not s.is_empty() and (best.is_empty() or float(s.quality) > float(best.quality)):
			best = s
			if key == "cobrar":
				break
	if best.is_empty():
		return I18n.t({"folego": "Sem preparador físico", "rosto": "Sem fisioterapeuta", "perna": "Sem fisioterapeuta"}.get(key, "Sem treinador"))
	return String(best.get("name", ""))


## O que o córner vê no atleta agora: [texto, cor].
func state(key: String) -> Array:
	var st: Dictionary = _e.s[_side]
	match key:
		"folego":
			var g := float(st.st)
			return ["%d%%" % roundi(g * 100.0), UIColors.GREEN if g > 0.6 else (UIColors.ORANGE if g > 0.35 else UIColors.RED)]
		"rosto":
			if float(st.swell) > 1.0:
				return [I18n.t("Olho fechando"), UIColors.RED]
			if float(st.cut) > 0.7:
				return [I18n.t("Corte fundo"), UIColors.RED]
			return [I18n.t("Corte aberto" if float(st.cut) > 0.15 else "Rosto inchado"), UIColors.ORANGE]
		"perna":
			return [I18n.t("Mancando"), UIColors.RED] if float(st.legs) > 0.6 else [I18n.t("Perna marcada"), UIColors.ORANGE]
		"tatica":
			var plan: Dictionary = _e.plans[_side]
			var said := []
			for field: Array in FightPlan.FIELDS:
				var k := String(field[0])
				if int(plan[k]) != int(_advice.plan[k]):
					said.append(I18n.t(FightPlan.label_of(k, _advice.plan[k])))
			return [" · ".join(said.slice(0, 2)) if not said.is_empty() else I18n.t("Manter o plano"), UIColors.TEXT]
		"cobrar":
			var bal := int(_e.corner_balance[_side])
			if _e.whole_fight():
				return ["", UIColors.MUTED]
			return [I18n.t("Atrás no placar" if bal > 0 else ("Na frente" if bal < 0 else "Luta empatada")), UIColors.ORANGE if bal > 0 else UIColors.MUTED]
	return ["", UIColors.MUTED]


## Faltas cometidas e lesões da luta, em etiquetas curtas. Nulo quando não há nenhuma.
static func marks(e: FightEngine, i: int) -> Control:
	var bits: Array = []
	for h: Dictionary in e.incidents.hurts[i]:
		bits.append([I18n.t({"mao": "Mão machucada", "tornozelo": "Pé machucado", "joelho": "Joelho machucado", "costela": "Costela machucada",
			"nariz": "Nariz quebrado", "ombro": "Ombro machucado"}[String(h.key)]), UIColors.RED])
	for h: Dictionary in e.incidents.hurts[1 - i]:
		# A lesão do outro só aparece quando a equipe já percebeu.
		if bool(h.seen):
			bits.append([I18n.t({"mao": "Rival: mão machucada", "tornozelo": "Rival: pé machucado", "joelho": "Rival: joelho machucado", "costela": "Rival: costela machucada",
				"nariz": "Rival: nariz quebrado", "ombro": "Rival: ombro machucado"}[String(h.key)]), UIColors.GREEN])
	for side: int in [i, 1 - i]:
		var gone := int(e.incidents.lost[side])
		if gone > 0:
			bits.append(["%s −%d" % [e.f[side].short_name(), gone], UIColors.RED if side == i else UIColors.GREEN])
	if bits.is_empty():
		return null
	var row := UIKit.flow(UITokens.S1)
	for b: Array in bits:
		row.add_child(UIKit.state_pill(String(b[0]), b[1]))
	return row
