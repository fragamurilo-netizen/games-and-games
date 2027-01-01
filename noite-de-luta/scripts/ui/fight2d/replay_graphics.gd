class_name ReplayGraphics
## O letreiro da reprise, como na transmissão: a etiqueta no alto diz o que está no ar e a placa de baixo traz o
## canto, o nome, o golpe e o momento da luta. A imagem ocupa o quadro inteiro, sem tarja de cinema.

const PANEL := Color(0.035, 0.04, 0.052, 0.90)


static func draw(stage: FightStage2D, ci: CanvasItem, w: float, h: float, inset := Vector2.ZERO) -> void:
	var k := clampf(minf(w * 1.05, h) / 600.0, 0.5, 1.7)
	var accent := UIColors.L_RED if stage._ufc() else stage._broadcast.stripe
	var shown := 1.0 if AppSettings.reduce_motion else smoothstep(0.10, 0.42, float(stage.replay.get("shown", 1.0)))
	_tag(stage, ci, inset + Vector2(16.0, 14.0) * k, w - inset.x - 24.0 * k, k, accent)
	var info := stage.replay_info()
	var beat: Dictionary = info.get("beat", {})
	if not beat.is_empty():
		_plate(stage, ci, beat, Rect2(inset.x + 16.0 * k, h - 100.0 * k, w - inset.x - 32.0 * k, 84.0 * k), k, accent, shown)


static func _tag(stage: FightStage2D, ci: CanvasItem, at: Vector2, room: float, k: float, accent: Color) -> void:
	var font := UfcTv.heavy()
	var fs := maxi(11, roundi(25.0 * k))
	var high := fs * 1.42
	var word := I18n.t("MELHORES MOMENTOS") if bool(stage.replay.get("reel", false)) and stage.is_recap() else I18n.t("REPLAY")
	var wide := UfcTv.tw(font, word, fs) + fs * 0.9
	ci.draw_rect(Rect2(at, Vector2(wide, high)), accent)
	UfcTv.mid_text(ci, font, at.x + fs * 0.45, at.y, high, word, fs, OrgLook.ink_on(accent))
	var note := caption(stage)
	if note.is_empty():
		return
	var left := room - wide - fs * 0.9
	var size := UfcTv.fit(UfcTv.mid(), note, roundi(fs * 0.86), left)
	if left < fs * 3.0:
		return
	var len_n := UfcTv.tw(UfcTv.mid(), note, size) + fs * 0.9
	ci.draw_rect(Rect2(at + Vector2(wide, 0), Vector2(len_n, high)), PANEL)
	UfcTv.mid_text(ci, UfcTv.mid(), at.x + wide + fs * 0.45, at.y, high, note, size, Color.WHITE)


## O ângulo que está no ar, em uma ou duas palavras.
static func caption(stage: FightStage2D) -> String:
	var info := stage.replay_info()
	match stage.replay_shot():
		"giro":
			return I18n.t("VISÃO 360°")
		"topo":
			return I18n.t("VISTA DE CIMA")
		"rasteira":
			return I18n.t("CÂMERA DA LONA")
		"oposta":
			return I18n.t("OUTRO LADO")
	if float(info.get("floor", 1.0)) < 0.24 and stage.replay_shot() != "aberta":
		return I18n.t("CÂMERA LENTA")
	return ""


static func _plate(stage: FightStage2D, ci: CanvasItem, beat: Dictionary, room: Rect2, k: float, accent: Color, shown: float) -> void:
	var side := star(beat)
	if side not in [0, 1] or shown <= 0.0:
		return
	var font := UfcTv.heavy()
	var row := 42.0 * k
	var fs := maxi(12, roundi(34.0 * k))
	var small := maxi(11, roundi(25.0 * k))
	var who := stage.replay_name(side)
	var what := I18n.t(label_for(beat)).to_upper()
	if String(beat.get("type", "")) == "fin" and beat.has("sub"):
		what += "  ·  " + I18n.t(String(Styles.sub(String(beat.sub)).get("name", ""))).to_upper()
	var clock := ""
	if beat.has("t") and beat.has("r"):
		clock = "R%d  %s" % [int(beat.r), Fmt.clock(FightEngine.ROUND_S - float(beat.t))]
	var bar := 7.0 * k
	var pad := 12.0 * k
	var clock_w := UfcTv.tw(font, clock, small) + pad * 2.0 if not clock.is_empty() else 0.0
	var limit := room.size.x - bar - pad * 2.0
	fs = UfcTv.fit(font, who, fs, limit - clock_w)
	small = UfcTv.fit(UfcTv.mid(), what, small, limit)
	var wide := maxf(UfcTv.tw(font, who, fs) + clock_w, UfcTv.tw(UfcTv.mid(), what, small)) + bar + pad * 2.0
	wide = minf(room.size.x, maxf(wide, 260.0 * k))
	# A placa abre da esquerda para a direita, e o texto entra junto com ela.
	var open := wide * shown
	var at := room.position
	ci.draw_rect(Rect2(at, Vector2(open, row)), PANEL)
	ci.draw_rect(Rect2(at + Vector2(0, row), Vector2(open, row * 0.86)), Color(0.93, 0.94, 0.95, 0.96))
	ci.draw_rect(Rect2(at, Vector2(bar, row * 1.86)), UIColors.CORNER_RED if side == 0 else UIColors.CORNER_BLUE)
	var ink := smoothstep(0.55, 1.0, shown)
	if ink <= 0.0:
		return
	UfcTv.mid_text(ci, font, at.x + bar + pad, at.y, row, who, fs, Color(1, 1, 1, ink))
	UfcTv.mid_text(ci, UfcTv.mid(), at.x + bar + pad, at.y + row, row * 0.86, what, small, Color(0.05, 0.055, 0.07, ink))
	if not clock.is_empty():
		var box := Rect2(at.x + wide - clock_w, at.y, clock_w, row)
		ci.draw_rect(box, Color(accent, ink))
		UfcTv.mid_text(ci, font, box.position.x + pad, at.y, row, clock, maxi(11, roundi(25.0 * k)), Color(OrgLook.ink_on(accent), ink))


## O que aconteceu, do jeito que o narrador diria.
static func label_for(b: Dictionary) -> String:
	match String(b.get("type", "")):
		"golpe":
			if float(b.get("chk", 0.0)) > 0.0 and not bool(b.get("hit", false)):
				return "Chute travado na canela"
			var words := String(FightEngine.STRIKE_NAMES.get(b.get("k", ""), "um golpe")).trim_prefix("uma ").trim_prefix("um ")
			return words.left(1).to_upper() + words.substr(1)
		"gnp": return "Golpe no chão"
		"queda":
			if bool(b.get("ok", true)):
				return "Queda"
			return String({"sprawl": "Queda defendida no sprawl", "whizzer": "Queda defendida com o gancho no braço", "grade": "Queda defendida na grade",
				"esgrima": "Queda defendida na esgrima", "quadril": "Queda defendida no quadril"}.get(String(b.get("how", "")), "Queda defendida"))
		"escapa": return "Defesa de finalização"
		"fin": return "Finalização encaixada" if b.get("lock", false) else "Tentativa de finalização"
		"raspa": return "Raspagem"
		"passa": return "Passagem de guarda"
		"segura_chute": return "Chute agarrado"
		"mat_return": return "Volta ao chão"
		"kd": return "Knockdown"
	return "Golpe contundente"


## De quem é a jogada: numa defesa, de quem defendeu.
static func star(b: Dictionary) -> int:
	var side := int(b.get("side", -1))
	var type := String(b.get("type", ""))
	var held := type == "golpe" and float(b.get("chk", 0.0)) > 0.0 and not bool(b.get("hit", false)) or type == "queda" and not bool(b.get("ok", true))
	return 1 - side if held and side in [0, 1] else side
