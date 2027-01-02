extends "res://scripts/ui/gym3d/drill.gd"
## Vídeo do adversário: a fita passa o que ele fez de verdade na carreira e depois o técnico pergunta. Quem prestou
## atenção chega na luta sabendo o que esperar.
const M := ArenaBowl.METER
const SHOW := 2.5
const ASK := 7.5

var opp: Fighter
var me: Fighter
var facts: Array = []
var asks: Array = []
var n := -1
var t := 0.0
var showing := true
var right := 0
var fast := 0.0
var learned: Array = []
var _answer := -1
var _hold := 0.0
var _signs: Array = []


func _setup() -> void:
	me = ctx.f
	opp = ctx.opp
	title = I18n.t("Vídeo")
	length = 60.0
	left = length
	ready_t = 0.9
	var tv: Dictionary = view.place.props.get("tv", {})
	if not tv.is_empty():
		var at: Vector3 = tv.at
		var turn: float = tv.turn
		var out := Vector3(sin(turn), 0, cos(turn))
		var tall := size.y > size.x
		var face := Vector2(-out.x, -out.z)
		hero.place(Vector2(at.x + out.x * 2.1, at.z + out.z * 2.1) * M, face.angle())
		hero.perform("cruza")
		hero.gaze = at * M
		var side := Vector3(-out.z, 0, out.x)
		hero.place(Vector2(at.x + out.x * 2.0 + side.x * 0.42, at.z + out.z * 2.0 + side.z * 0.42) * M, face.angle())
		view.frame_shot((at + out * (4.5 if tall else 3.5) - side * 0.35 + Vector3(0, -0.25, 0)) * M, (at + Vector3(0, -0.10, 0)) * M, 60.0 if tall else 42.0, [])
		_card(at, turn)
	_study()


## O nome e o cartel do adversário na própria TV da academia.
func _card(at: Vector3, turn: float) -> void:
	var out := Vector3(sin(turn), 0, cos(turn))
	var span: Vector2 = view.place.props.tv.span
	var name: String = opp.short_name().to_upper()
	var tall := minf(span.y * 0.24, span.x * 1.5 / maxf(5.0, name.length()))
	_signs = [view.place.words(at + out * 0.012 + Vector3(0, -span.y * 0.16, 0), name, tall, Color.WHITE, turn, true),
		view.place.words(at + out * 0.012 + Vector3(0, -span.y * 0.36, 0), opp.record_text(), span.y * 0.12, Color(1, 1, 1, 0.85), turn, true)]


func _exit_tree() -> void:
	for n: Node in _signs:
		if is_instance_valid(n):
			n.queue_free()


## Só entra o que está na ficha e no cartel. Nada inventado.
func _study() -> void:
	var w: GameWorld = ctx.w
	var tape := FightStudy.tape(w, opp, me.id)
	var counter := Camp.counter_attr(opp)
	var weapon := {"def_queda": 1, "def_finalizacao": 2}.get(counter, 0) as int
	var arms := [I18n.t("Golpes em pé"), I18n.t("Quedas"), I18n.t("Finalizações")]
	facts.append([opp.record_text(), I18n.t("Canhoto") if opp.southpaw else I18n.t("Destro")])
	asks.append([I18n.t("Qual é a base dele?"), [I18n.t("Destro"), I18n.t("Canhoto")], 1 if opp.southpaw else 0, I18n.t("Ele é canhoto") if opp.southpaw else I18n.t("Ele é destro")])
	if tape.n > 0:
		facts.append([I18n.t("%d golpes acertados") % tape.landed, I18n.t("%d quedas · %d tentativas de finalização") % [tape.td, tape.sub]])
	else:
		facts.append([arms[weapon], I18n.t("É o que mais aparece nas lutas dele")])
	asks.append([I18n.t("O que ele faz de melhor?"), arms, weapon, I18n.t("Arma principal: %s") % String(arms[weapon]).to_lower()])
	var loss := {}
	for i in range(opp.history.size() - 1, -1, -1):
		if String((opp.history[i] as Dictionary).get("res", "")) == "D":
			loss = opp.history[i]
			break
	var ways := [I18n.t("Nocaute"), I18n.t("Finalização"), I18n.t("Decisão"), I18n.t("Nunca perdeu")]
	if not loss.is_empty():
		var how: int = {"KO": 0, "TKO": 0, "FIN": 1}.get(String(loss.get("method", "")), 2)
		facts.append([I18n.t("Última derrota: %s") % String(ways[how]).to_lower(), String(loss.get("opp_name", ""))])
		asks.append([I18n.t("Como ele perdeu a última?"), ways, how, String(ways[how])])
	elif int(opp.record.l) == 0:
		facts.append([I18n.t("Nunca perdeu"), opp.record_text()])
		asks.append([I18n.t("Como ele perdeu a última?"), ways, 3, String(ways[3])])
	else:
		# O cartel tem derrota, mas a luta não está no acervo: fica só o total por método.
		var tally := [int(opp.record.get("ko_l", 0)), int(opp.record.get("sub_l", 0)), int(opp.record.get("dec_l", 0))]
		var most := tally.find(tally.max())
		facts.append([Fmt.plural(int(opp.record.l), I18n.t("derrota na carreira"), I18n.t("derrotas na carreira")), I18n.t("A maioria por %s") % String(ways[most]).to_lower()])
		asks.append([I18n.t("Como ele mais perdeu?"), ways.slice(0, 3), most, String(ways[most])])
	var gap := int(opp.reach_cm) - int(me.reach_cm)
	facts.append([I18n.t("Envergadura %d cm") % int(opp.reach_cm), I18n.t("A sua: %d cm") % int(me.reach_cm)])
	var who := 2 if absi(gap) <= 1 else (1 if gap > 0 else 0)
	asks.append([I18n.t("De quem é a distância longa?"), [I18n.t("Minha"), I18n.t("Dele"), I18n.t("De ninguém")], who, I18n.t("Ele alcança primeiro") if who == 1 else (I18n.t("Você alcança primeiro") if who == 0 else I18n.t("Alcance igual"))])
	var gas := opp.a("cardio")
	var tired := 0 if gas >= 72.0 else (1 if gas >= 56.0 else 2)
	facts.append([[I18n.t("Mantém o ritmo até o fim"), I18n.t("Cai um pouco no último round"), I18n.t("Abre a boca no segundo round")][tired], I18n.t("Fôlego")])
	asks.append([I18n.t("Onde a luta vira a seu favor?"), [I18n.t("Em nenhum round, ele não cansa"), I18n.t("No último round"), I18n.t("Do segundo em diante")], tired, [I18n.t("Ele não cansa"), I18n.t("Ele cai no último round"), I18n.t("Ele cansa cedo")][tired]])
	n = 0
	t = SHOW


func _run(delta: float) -> void:
	hero.tired = 0.0
	if showing:
		t -= delta
		if t <= 0.0:
			n += 1
			t = SHOW
			AudioManager.play("click", -16.0)
			if n >= facts.size():
				showing = false
				n = -1
				_ask()
		return
	if _hold > 0.0:
		_hold -= delta
		if _hold <= 0.0:
			_ask()
		return
	t -= delta
	if t <= 0.0:
		_judge(-1)


func _ask() -> void:
	n += 1
	_answer = -1
	if n >= asks.size():
		stop()
		return
	t = ASK
	buttons = []
	for i in (asks[n][1] as Array).size():
		buttons.append([str(i), String(asks[n][1][i])])


func _pressed(id: String) -> void:
	if not showing and _hold <= 0.0 and n < asks.size():
		_judge(int(id))


func _judge(pick: int) -> void:
	_answer = pick
	var ok := pick == int(asks[n][2])
	if ok:
		right += 1
		fast += clampf(t / ASK * 1.5, 0.0, 1.0)
		learned.append(String(asks[n][3]))
		flash(I18n.t("Isso"), true)
		AudioManager.play("notify_good", -12.0)
	else:
		flash(I18n.t("Tempo") if pick < 0 else I18n.t("Não"), false)
		AudioManager.play("notify_bad", -14.0)
	_hold = 1.15


func _parts() -> Array:
	return [[I18n.t("Leitura"), float(right) / maxf(1.0, asks.size()), 0.8], [I18n.t("Atenção"), fast / maxf(1.0, asks.size()), 0.2]]


func _draw() -> void:
	var s := k()
	var tall := size.y > size.x
	var wide := minf(size.x - 40 * s, 560 * s)
	var x := (size.x - wide) * 0.5
	if showing and on and n >= 0 and n < facts.size():
		# A fita: uma frase por vez, embaixo da TV.
		var y := size.y * (0.56 if tall else 0.66)
		var a := minf(1.0, minf((SHOW - t) * 5.0, t * 5.0))
		draw_rect(Rect2(x, y, wide, 96 * s), Color(INK, INK.a * a))
		draw_rect(Rect2(x, y, 5 * s, 96 * s), Color(RED, a))
		var big := String(facts[n][0]).to_upper()
		var px := UfcTv.fit(_bold, big, roundi(36 * s), wide - 44 * s)
		draw_string(_bold, Vector2(x + 24 * s, y + 46 * s), big, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, a))
		draw_string(_text, Vector2(x + 24 * s, y + 77 * s), String(facts[n][1]), HORIZONTAL_ALIGNMENT_LEFT, wide - 44 * s, roundi(20 * s), Color(1, 1, 1, 0.8 * a))
		draw_string(_mid, Vector2(x, y - 12 * s), opp.display_name(), HORIZONTAL_ALIGNMENT_LEFT, wide, roundi(21 * s), Color.WHITE)
		for i in facts.size():
			draw_rect(Rect2(x + wide - (facts.size() - i) * 22 * s, y - 22 * s, 16 * s, 5 * s), Color(1, 1, 1, 0.95 if i <= n else 0.3))
	_cells.clear()
	if not showing and not over and n >= 0 and n < asks.size():
		var rows := buttons.size()
		var h := (58.0 if touch else 48.0) * s
		var block := 84 * s + rows * (h + 7 * s)
		var y := size.y - block - (54.0 if tall else 18.0) * s
		draw_rect(Rect2(x - 14 * s, y - 14 * s, wide + 28 * s, block + 14 * s), INK)
		var px := UfcTv.fit(_bold, String(asks[n][0]).to_upper(), roundi(29 * s), wide)
		draw_string(_bold, Vector2(x, y + 30 * s), String(asks[n][0]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
		draw_rect(Rect2(x, y + 46 * s, wide, 4 * s), Color(1, 1, 1, 0.2))
		draw_rect(Rect2(x, y + 46 * s, wide * clampf(t / ASK, 0.0, 1.0), 4 * s), RED)
		for i in rows:
			var r := Rect2(x, y + 64 * s + i * (h + 7 * s), wide, h)
			_cells[String(buttons[i][0])] = r
			var fill := Color(1, 1, 1, 0.12)
			if _hold > 0.0 and i == int(asks[n][2]):
				fill = Color("#157A47")
			elif _hold > 0.0 and i == _answer:
				fill = RED
			elif held == String(buttons[i][0]):
				fill = Color(1, 1, 1, 0.3)
			draw_rect(r, fill)
			var tx := 18 * s
			if not touch:
				_key(r.position + Vector2(24 * s, (h - 24 * s) * 0.5), JOY_NAMES[i] if pad else str(i + 1), s)
				tx = 54 * s
			draw_string(_mid, Vector2(x + tx, r.get_center().y + 8 * s), String(buttons[i][1]), HORIZONTAL_ALIGNMENT_LEFT, wide - tx - 10 * s, roundi(22 * s), Color.WHITE)
	if _flash_t > 0.0:
		var a := minf(1.0, _flash_t * 4.0)
		draw_string(_bold, Vector2(0, size.y * 0.30), _flash.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(38 * s), Color(1, 1, 1, a) if _flash_ok else Color(1.0, 0.42, 0.38, a))


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and is_visible_in_tree():
		var slot: int = e.keycode - KEY_1
		if slot >= 0 and slot < buttons.size():
			touch = false
			_down(String(buttons[slot][0]))
			get_viewport().set_input_as_handled()
			return
	super._input(e)
