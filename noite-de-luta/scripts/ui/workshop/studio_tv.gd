class_name StudioTv
extends StudioStage
## A luta no ar com o pacote de transmissão da vez. Ela anda atrás e, por cima, o gráfico do grupo que o editor abriu entra,
## fica e sai de novo, com os nomes e as medidas dos dois que estão lutando. Num palco quase quadrado a imagem ganha as
## barras pretas de um televisor: o pacote é visto no formato em que vai ao ar.

const TV := preload("res://scripts/ui/fight2d/essential_tv.gd")
const Ink := preload("res://scripts/ui/fight2d/tv_ink.gd")
const MARK := preload("res://assets/brand/icone_mono_432.png")
static var _mark: Texture2D
const ALL := [["tudo", "Tudo"], ["abre", "Placar"], ["nome", "Nome"], ["numeros", "Números"]]
const SHOWS := {
	"Placar": [["abre", "Abertura"], ["placar", "Na luta"], ["joga", "Jogando"], ["titulo", "Cinturão"]],
	"Canal": [["placar", "Na luta"], ["reprise", "Replay"], ["numeros", "Intervalo"]],
	"Cores": [["placar", "Placar"], ["nome", "Nome"], ["numeros", "Números"], ["fim", "Fim"]],
	"Letra": [["placar", "Placar"], ["nome", "Nome"], ["numeros", "Números"], ["luta", "Anúncio"]],
	"Nomes": [["nome", "Atleta"], ["vencedor", "Vencedor"], ["equipe", "Locutor"]],
	"Cortes": [["vinheta", "Vinheta"], ["reprise", "Replay"]],
	"Intervalo": [["numeros", "Números"], ["cartoes", "Notas"], ["fala", "Legenda"]],
	"Confronto": [["ficha", "Ficha"], ["luta", "Anúncio"]],
}
## O ajuste tocado leva à cena em que ele aparece.
const TO := {"entra": "abre", "aba": "abre", "bandeira": "abre", "alerta": "titulo", "destaque": "titulo", "oferece": "numeros", "fundo": "numeros", "vinheta": "vinheta", "vinheta_cor": "vinheta",
	"vinheta_marca": "vinheta", "vinheta_tempo": "vinheta", "replay": "reprise", "replay_estilo": "reprise", "locutor": "equipe", "arbitro": "equipe", "numeros": "numeros", "numeros_estilo": "numeros",
	"numeros_tempo": "numeros", "papeleta": "cartoes", "legenda_tam": "fala", "legenda_caixa": "fala", "ficha": "ficha", "ficha_fundo": "ficha", "ficha_luz": "ficha", "nome_tempo": "nome", "nome_mostra": "nome",
	"nome_rank": "nome"}
## Segundos até a cena recomeçar.
const LASTS := {"tudo": 17.0, "abre": 7.4, "placar": 20.0, "joga": 20.0, "titulo": 14.0, "fim": 5.4, "reprise": 4.0, "vinheta": 2.6, "fala": 6.0, "cartoes": 5.5, "luta": 4.6, "ficha": 600.0}
const STAT := [{"g": 23, "a": 41, "h": 15, "c": 5, "p": 3, "kd": 1, "q": 1, "sub": 0}, {"g": 14, "a": 39, "h": 9, "c": 2, "p": 3, "kd": 0, "q": 0, "sub": 1}]
const HELD := [{"ctrl": 72.0}, {"ctrl": 20.0}]


class Air extends Control:
	var paint := Callable()

	func _draw() -> void:
		paint.call(self)


var _bench := FightBench.new()
var _screen := Control.new()
var _air := Air.new()
var _group := ""
var _t := 0.0
var _mounted := false
var _card: VersusCard
## O que mexe na luz dos dois bustos da ficha: trocando, eles são fotografados de novo.
var _lit := ""
var _wait := 0.0


func _init() -> void:
	super()
	scene = "tudo"


func _ready() -> void:
	var bars := ColorRect.new()
	bars.color = Color("#060709")
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bars)
	bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.clip_contents = true
	add_child(_screen)
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(_bench)
	_bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_air.paint = _paint
	_screen.add_child(_air)
	_air.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame_it()
	resized.connect(_fit)
	_fit()


## Largo ou em pé, a tela inteira. No meio do caminho, a faixa de um televisor. O rasgo do papel fica fora da imagem.
func _fit() -> void:
	var box := Rect2(torn.x * 0.6, torn.y * 0.6, size.x - (torn.x + torn.z) * 0.6, size.y - (torn.y + torn.w) * 0.6)
	var shape := box.size.x / maxf(1.0, box.size.y)
	if shape > 0.72 and shape < 1.3:
		var high := roundf(box.size.x * 9.0 / 16.0)
		box.position.y += roundf((box.size.y - high) * 0.44)
		box.size.y = high
	_screen.position = box.position
	_screen.size = box.size


func _tear() -> void:
	super()
	if _screen.is_inside_tree():
		_fit()


func scenes() -> Array:
	return SHOWS.get(_group, ALL)


## A marca do jogo sem a margem do arquivo: o selo e a vinheta medem a marca, não o papel em volta.
static func mark() -> Texture2D:
	if _mark == null:
		var img := MARK.get_image()
		if img == null:
			return MARK
		if img.is_compressed():
			img.decompress()
		var cut := AtlasTexture.new()
		cut.atlas = MARK
		cut.region = Rect2(img.get_used_rect())
		_mark = cut
	return _mark


func show_scene(key: String) -> void:
	super(key)
	_t = 0.0


func turn_to(group: String) -> void:
	_group = group
	if not scenes().any(func(s: Array) -> bool: return s[0] == scene):
		show_scene(scenes()[0][0])
	_t = 0.0


func point(k: String, _item: int) -> void:
	var to := String(TO.get(k, scene))
	if k == "oferece" and scene in ["numeros", "reprise"]:
		to = scene
	if to != scene and scenes().any(func(s: Array) -> bool: return s[0] == to):
		show_scene(to)
	elif k in ["entra", "aba", "nome_tempo", "vinheta", "vinheta_tempo", "numeros_tempo", "numeros_estilo", "placa_nome", "replay_estilo", "papeleta"]:
		_t = 0.0


func wear(kind: String, data: Dictionary) -> void:
	Workshop.try_on(kind, data)
	var lit := "%s|%s|%s" % [data.get("vermelho"), data.get("azul"), data.get("ficha_luz")]
	if lit != _lit:
		_lit = lit
		_wait = 0.4


func _mount() -> void:
	_mounted = true
	_bench.mount("trocacao")
	_bench.view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bench.view._quality.adaptive = true
	_bench.view._hud.visible = false
	var st := _bench.stage
	st._brand_tv = mark()
	st.logo = "CAGEPULSE"
	st.wipe_text = "MELHORES MOMENTOS"
	st.bout_info = {"event": "CagePulse 12", "slot": "Luta principal", "div": Matchmaker.division_name(_bench.fighters[0].division), "rounds": 5, "title": false}


func _process(delta: float) -> void:
	if size.x < 8.0 or not is_visible_in_tree():
		return
	if not _mounted:
		hush(_mount)
	var dt := minf(delta, 0.05)
	hush(_bench.advance.bind(dt))
	_t += dt
	if _t >= float(LASTS.get(scene, 6.0)):
		_t = 0.0
	_tick_card(dt)
	_air.queue_redraw()


## A tela de confronto é a mesma da luta, com os dois modelos de verdade.
func _tick_card(dt: float) -> void:
	if scene != "ficha":
		if _card != null:
			_card.queue_free()
			_card = null
		return
	_wait -= dt
	if _card != null and _wait <= 0.0 and String(_card.get_meta(&"lit", "")) != _lit:
		_card.queue_free()
		_card = null
	if _card == null:
		if _wait > 0.0:
			return
		TV.tune(_bench.stage)
		_card = VersusCard.new(_bench.stage)
		_card.set_meta(&"lit", _lit)
		_screen.add_child(_card)
		_card._make(0)
		_card._make(1)
	_card.tick(dt, 1.0)


# --- O que vai ao ar -------------------------------------------------------------------------------

func _name(i: int) -> String:
	var f: Fighter = _bench.stage._fgt[i]
	return TvSkin.now().say(f.short_name())


func _bug(clock: String, more := {}) -> Dictionary:
	var st := _bench.stage
	var d := {"clock": clock, "r": 2, "kits": TV.kit_pair(st), "mark": mark(), "line": TV.bout_line(st)}
	d.merge(TV.card(st))
	d.merge({"a": _name(0), "b": _name(1), "rounds": 5, "dur": 300}, true)
	d["tags"] = ["C", "3"]
	d.merge(more, true)
	return d


func _seal(ci: Control, w: float, h: float, board: Rect2, k := 1.0) -> void:
	var s := TvSkin.now()
	if s.own:
		var channel := String(s.pick("canal", ""))
		TV.Boards.seal(ci, w, h, k, mark(), channel if channel != "" else "CagePulse TV", false, Vector2.ZERO, board, s, TV.unit(w, h))


func _lower(ci: Control, w: float, h: float, i: int, t: float, from: float) -> void:
	var st := _bench.stage
	var s := TvSkin.now()
	var rank := ""
	if bool(s.pick("nome_rank", true)):
		rank = I18n.t("CAMPEÃ" if (st._fgt[0] as Fighter).is_female() else "CAMPEÃO") if i == 0 else "#3"
	TV.lower(ci, w, h, Ink.span(t, from, from + float(s.pick("nome_tempo", TV.NAME_S))), TV.corner(i), TV.named(st, i), TV.person(st, i), i == 1, 0.0, rank, st._nat(i))


func _numbers(ci: Control, w: float, h: float, t: float, from: float) -> void:
	var st := _bench.stage
	var s := TvSkin.now()
	var rows := TV.figures(STAT, HELD, false, s.pick("numeros", ["golpes", "quedas", "controle"]))
	if s.own:
		TV.pack_stats(ci, w, h, [_name(0), _name(1)], rows, 1, t - from + 0.25, 0.0, [st._nat(0), st._nat(1)])
	else:
		TV.round_stats(ci, w, h, [_name(0), _name(1)], rows, 1, Ink.span(t, from, from + TV.STATS_S, 0.7), 0.0, TV.kit_pair(st), t - from)


func _wipe(ci: Control, w: float, h: float, t: float, from: float) -> void:
	var st := _bench.stage
	var k := (t - from) / st.wipe_s()
	if k > 0.0 and k < 1.0 and TvSkin.now().pick("vinheta", "") != "seco":
		TV.wipe(st, ci, w, h, k)


func _paint(ci: Control) -> void:
	var st := _bench.stage
	if st == null or scene == "ficha":
		return
	var w := ci.size.x
	var h := ci.size.y
	var s := TV.tune(st)
	var gold := s.gold
	match scene:
		"tudo":
			if _t < 5.4:
				_seal(ci, w, h, TV.score(ci, w, h, _bug("4:%02d" % (59 - int(_t)), {"age": _t})), smoothstep(0.5, 1.0, _t))
			_lower(ci, w, h, 1, _t, 5.7)
			_wipe(ci, w, h, _t, 5.9 + float(s.pick("nome_tempo", TV.NAME_S)))
			_numbers(ci, w, h, _t, 7.2 + float(s.pick("nome_tempo", TV.NAME_S)))
		"abre":
			_seal(ci, w, h, TV.score(ci, w, h, _bug("4:%02d" % (59 - int(_t)), {"age": _t})), smoothstep(0.5, 1.0, _t))
		"placar":
			_seal(ci, w, h, TV.score(ci, w, h, _bug(Fmt.clock(maxf(0.0, 187.0 - _t)))), 1.0 if s.pick("quando", "volta") == "sempre" or _group == "Canal" else 0.0)
		"joga":
			var left := 0.82 - 0.03 * _t
			TV.score(ci, w, h, _bug(Fmt.clock(187.0 - _t), {"gas": [left, 0.5 - 0.02 * _t], "burst": [0.55 + 0.4 * absf(sin(_t * 0.6)), 0.8], "mine": 0}), 1.0, DisplayServer.is_touchscreen_available() or s.high_up)
		"titulo":
			# Passa pelos dez segundos finais, que têm cor própria.
			TV.score(ci, w, h, _bug(Fmt.clock(maxf(0.0, 14.0 - _t)), {"title": true, "r": 5, "age": _t + 1.4, "label": I18n.t("ÚLTIMO ROUND")}))
		"fim":
			TV.finish(ci, w, h, 0, _name(0), I18n.t("NOCAUTE TÉCNICO"), Ink.span(_t, 0.2, 4.9, 0.85), 0.0, "R2  3:07")
		"reprise":
			TV.tag(ci, w, h, Vector2.ZERO, TV._accent(st), clampf(_t / 0.4, 0.0, 1.0))
			TV.lower(ci, w, h, Ink.span(_t, 0.12, 3.5, 0.5), TV.corner(0), TV.named(st, 0), I18n.t("Direto") + "   ·   R2  3:07")
		"vinheta":
			_wipe(ci, w, h, _t, 0.5)
		"nome":
			var stay := float(s.pick("nome_tempo", TV.NAME_S)) + 0.5
			_lower(ci, w, h, int(_t / stay) % 2, fmod(_t, stay), 0.1)
		"vencedor":
			TV.lower(ci, w, h, Ink.span(_t, 0.2, 5.4), gold, TV.named(st, 0), I18n.t("Nocaute técnico") + "   ·   R2  3:07", false, 0.0, I18n.t("E O NOVO CAMPEÃO"), "", gold)
		"equipe":
			var ref := _t > 2.9
			TV.lower(ci, w, h, Ink.span(fmod(_t, 2.9), 0.1, 2.8), s.snow if ref else gold, TV._staff("arbitro" if ref else "locutor", st.program.referee if ref else st.program.host),
				I18n.t("Árbitro" if ref else "Locutor oficial"))
		"numeros":
			_numbers(ci, w, h, fmod(_t, float(s.pick("numeros_tempo", TV.STATS_S)) + 0.6), 0.1)
		"cartoes":
			TV.cards(ci, w, h, [["Sal Prado", 48, 47], ["Derek Couto", 47, 48], ["Ivo Reis", 49, 46]], [_t - 0.1, _t - 0.7, _t - 1.3], smoothstep(4.9, 5.2, _t), 0.0, true)
		"fala":
			TV.subtitle(ci, w, h, I18n.t("Mão alta e anda para o lado dele. Você está ganhando este round."), I18n.t("CÓRNER"), gold, minf(1.0, _t * 6.0))
		"luta":
			var words := TV.headline(st)
			TV.bout(ci, w, h, Ink.span(_t, 0.1, 4.4, 0.9, 0.3), TV._accent(st), String(st.bout_info.event).to_upper(), words[0], words[1])


func _exit_tree() -> void:
	_bench.clear()
	_mounted = false
	_card = null
