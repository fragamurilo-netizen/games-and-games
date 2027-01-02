extends RefCounted
## O desenho de um pacote de transmissão da Oficina: placares, placas de nome, números do intervalo, papeleta, reprise,
## título da luta e vinhetas. EssentialTV continua desenhando a transmissão do jogo e passa a vez para cá quando há um
## pacote no ar. Cada função recebe a cara resolvida (TvSkin) e só desenha: nada aqui guarda estado de luta nem gasta
## sorteio. `ci` é a tela ou uma SvgPen, que faz a miniatura das listas com este mesmo código.
## `k` como Vector2 é (abertura, saída), do jeito que `Ink.span` devolve.

const Ink := preload("res://scripts/ui/fight2d/tv_ink.gd")
const H := TvSkin.HEAVY
const M := TvSkin.MID
const N := TvSkin.NUM
const B := TvSkin.BIG
const SAFE := 0.045
const EDGE := 0.05
const GREY := Color(0.74, 0.77, 0.82)
const SOFT := Color(0.86, 0.88, 0.92)
## Por quantos segundos as bandeiras e a aba do round ficam, na volta de cada round.
const FLAGS_S := 5.2
const ROUND_S := 4.2
## Quanto cada placar ocupa de alto, em unidades, para quem reserva o lugar dele.
const TALL := {"barra": 38.0, "andares": 64.0, "pontas": 42.0, "fio": 34.0, "blocos": 38.0, "medalha": 70.0, "retratos": 62.0, "relogio": 46.0}

## Do último placar medido: de onde sai a aba do round e em que pontas ficam as bandeiras [x, lado, y, altura].
static var _mid := Rect2()
static var _wings: Array = []


# --- O que se escreve ----------------------------------------------------------------------------

static func name_of(d: Dictionary, i: int, s: TvSkin) -> String:
	var short := String(d.get("a" if i == 0 else "b", ""))
	match String(s.pick("nomes", "sobrenome")):
		"inteiro":
			var all: Array = d.get("full", [])
			if all.size() == 2 and String(all[i]) != "":
				short = all[i]
		"sigla":
			var tight := ""
			for c in short:
				if c.to_upper() != c.to_lower():
					tight += c
			return tight.left(3).to_upper()
	return s.say(short)


static func clock_of(d: Dictionary, s: TvSkin) -> String:
	var time := String(d.get("clock", ""))
	if s.pick("relogio", "desce") != "sobe":
		return time
	var left := UfcTv._secs(time)
	var whole := int(d.get("dur", 0))
	if left < 0 or whole <= 0:
		return time
	var gone := clampi(whole - left, 0, whole)
	return "%d:%02d" % [gone / 60, gone % 60]


static func round_of(d: Dictionary, s: TvSkin) -> String:
	var n := maxi(1, int(d.get("r", 1)))
	match String(s.pick("round", "curto")):
		"inteiro":
			return s.say(I18n.t("Round %d") % n)
		"conta":
			if int(d.get("rounds", 0)) >= n:
				return "%d/%d" % [n, int(d.rounds)]
	return "R%d" % n


## A cor que assina o placar: dourada na luta de cinturão, a do corner de quem joga, a da casa no resto.
static func accent_of(d: Dictionary, s: TvSkin) -> Color:
	if bool(d.get("title", false)):
		return s.gold
	if int(d.get("mine", -1)) < 0 and s.has_house:
		return s.house
	return d.get("accent", s.snow)


static func late(d: Dictionary) -> bool:
	var left := UfcTv._secs(String(d.get("clock", "")))
	return left > 0 and left <= 10


static func _nation(d: Dictionary, i: int) -> String:
	return String(d.get("na" if i == 0 else "nb", ""))


# --- Lugar ---------------------------------------------------------------------------------------

static func spot(w: float, h: float, box: Vector2, top: bool, inset: Vector2, s: TvSkin) -> Vector2:
	var up := top or s.high_up
	var x := (w - box.x) * 0.5
	if not top and s.side == "esquerda":
		x = w * EDGE + inset.x
	elif not top and s.side == "direita":
		x = w * (1.0 - EDGE) - box.x
	return Vector2(x, h * SAFE * (0.6 if top else 1.0) + inset.y if up else h - h * SAFE - inset.y - box.y)


# --- Quem é quem ---------------------------------------------------------------------------------

## Bandeira do lado do nome o tempo todo: só nos placares em que ela não sai pelas pontas.
static func _flag_in(s: TvSkin) -> bool:
	return s.pick("bandeira", "volta") == "sempre" and s.board in ["andares", "fio", "retratos"]


## Posição no ranking, bandeira e nome, medidos: {name, rank, nat, chip, flag, w}.
static func _tag(d: Dictionary, i: int, s: TvSkin, px: int, u: float) -> Dictionary:
	var t := {"name": name_of(d, i, s), "rank": "", "nat": "", "chip": 0.0, "flag": 0.0}
	if bool(s.pick("posicao", false)):
		var tag := String(d.get("ranks", ["", ""])[i])
		if tag != "":
			t.rank = tag if tag in ["C", "IC"] else "#" + tag.trim_prefix("#")
			t.chip = s.wide(H, t.rank, roundi(px * 0.74)) + 8.0 * u
	if _flag_in(s) and Ink.has_flag(_nation(d, i)):
		t.nat = _nation(d, i)
		t.flag = px * 0.62 * 1.5 + 9.0 * u
	t["w"] = t.chip + t.flag + s.wide(H, t.name, px)
	return t


## Desenha a etiqueta dentro de `box`. `align`: -1 encosta à esquerda, 0 no meio, 1 à direita (e inverte a ordem).
static func _put(ci: Object, box: Rect2, t: Dictionary, s: TvSkin, px: int, u: float, align: int, tone: Color, mirrored := false) -> void:
	var extra: float = t.chip + t.flag
	var size := s.fit(H, t.name, px, maxf(8.0, box.size.x - extra))
	var name_w := s.wide(H, t.name, size)
	var all := extra + name_w
	var x := box.position.x
	if align == 0:
		x = box.get_center().x - all * 0.5
	elif align > 0:
		x = box.end.x - all
	x += s.lean(box.size.y, u)
	var mid := box.get_center().y
	var order: Array = ["name", "flag", "rank"] if mirrored else ["rank", "flag", "name"]
	for part: String in order:
		match part:
			"rank":
				if t.rank != "":
					var small := roundi(px * 0.74)
					var gold: bool = t.rank in ["C", "IC"] and s.board != "blocos"
					s.write(ci, H, Vector2(x + (8.0 * u if mirrored else 0.0), mid + small * 0.35), t.rank, small, Color(s.gold if gold else tone, tone.a * (1.0 if gold else 0.66)))
					x += t.chip
			"flag":
				if t.nat != "":
					var tall := px * 0.62
					s.flag(ci, t.nat, Rect2(x + (9.0 * u if mirrored else 0.0), mid - tall * 0.5, tall * 1.5, tall), u, tone.a, 3, true)
					x += t.flag
			"name":
				s.write(ci, H, Vector2(x, mid + size * 0.35), t.name, size, tone, 1.0, 0.0, align > 0 or align == 0 and not mirrored)
				x += name_w


# --- Round e relógio -----------------------------------------------------------------------------

static func _dashes(d: Dictionary, s: TvSkin) -> int:
	return int(d.get("rounds", 0)) if s.pick("round", "curto") == "tracos" and int(d.get("rounds", 0)) > 1 else 0


static func _round_w(d: Dictionary, s: TvSkin, px: int, u: float) -> float:
	var n := _dashes(d, s)
	return n * 7.0 * u - 3.0 * u if n > 0 else s.wide(H, round_of(d, s), px)


## O round a partir de `x`, com o meio em `y`.
static func _round(ci: Object, x: float, y: float, d: Dictionary, s: TvSkin, px: int, u: float, tone: Color) -> void:
	var n := _dashes(d, s)
	if n == 0:
		s.write(ci, H, Vector2(x, y + px * 0.35), round_of(d, s), px, tone)
		return
	for i in n:
		ci.draw_rect(Rect2(x + i * 7.0 * u, y - px * 0.36, 4.0 * u, px * 0.72), Color(tone, tone.a * s.lit * (1.0 if i < int(d.get("r", 1)) else 0.28)))


static func _clock_w(d: Dictionary, s: TvSkin, px: int) -> float:
	return s.wide(N, "0:00" if clock_of(d, s).length() <= 4 else "00:00", px)


static func _round_tone(d: Dictionary, s: TvSkin, back: Color) -> Color:
	return s.gold if bool(d.get("title", false)) and s.clear(s.gold, back) else s.faint(back, Color(0.7, 0.73, 0.78))


## O chão do relógio: nos dez segundos finais ele esquenta inteiro, como na mesa do cronometrista.
static func _ground(d: Dictionary, s: TvSkin, back: Color) -> Color:
	return s.hot() if late(d) else back


## Um traço por round no pé da caixa do relógio: aceso o que já foi, cheio o de agora.
static func _pips(ci: Object, box: Rect2, d: Dictionary, s: TvSkin, u: float, k: float, back: Color) -> bool:
	var total := int(d.get("rounds", 0))
	if s.pick("round", "curto") in ["tracos", "conta"] or total < 2 or total > 12:
		return false
	var now := maxi(1, int(d.get("r", 1)))
	var dash := minf(11.0 * u, (box.size.x - 24.0 * u) / total - 2.5 * u)
	var step := dash + 2.5 * u
	var x := box.get_center().x - (step * total - 2.5 * u) * 0.5
	var ink := s.ink(back)
	for n in total:
		var tone := Color(ink, 0.20) if n + 1 > now else (Color(s.gold if bool(d.get("title", false)) else ink, 1.0) if n + 1 == now else Color(ink, 0.55))
		ci.draw_rect(Rect2(x + step * n, box.end.y - 5.0 * u, dash, 2.4 * u), Color(tone, tone.a * k * s.lit))
	return true


## Round e relógio lado a lado no meio de `box`, com a placa e o fio da casa em cima.
static func _hub(ci: Object, whole: Rect2, box: Rect2, d: Dictionary, s: TvSkin, u: float, k: float, ground: Color, power := 0.97, ends := 3) -> void:
	var back := _ground(d, s, ground)
	if power > 0.0:
		s.slice(ci, whole, box, u, Color(back, (0.97 if late(d) else power) * k), ends)
	s.slice(ci, whole, Rect2(box.position, Vector2(box.size.x, 2.0 * u)), u, Color(s.late if late(d) else accent_of(d, s), k), ends)
	var small := roundi(17.0 * u)
	var big := roundi(25.0 * u)
	var gap := 9.0 * u
	var tag := _round_w(d, s, small, u)
	var x := box.get_center().x - (tag + gap + _clock_w(d, s, big)) * 0.5 + s.lean(box.size.y, u)
	var y := box.get_center().y + (-1.0 if _pips(ci, box, d, s, u, k, back) else 1.0) * u
	_round(ci, x, y, d, s, small, u, Color(_round_tone(d, s, back), k))
	s.write(ci, N, Vector2(x + tag + gap, y + big * 0.35), clock_of(d, s), big, Color(s.ink(back), k))


static func _hub_w(d: Dictionary, s: TvSkin, u: float) -> float:
	return _round_w(d, s, roundi(17.0 * u), u) + _clock_w(d, s, roundi(25.0 * u)) + 33.0 * u


## O round em cima e o relógio embaixo.
static func _stack(ci: Object, box: Rect2, d: Dictionary, s: TvSkin, u: float, k: float, back: Color, small_n: float, big_n: float) -> void:
	var small := roundi(small_n * u)
	var big := roundi(big_n * u)
	var c := box.get_center() + Vector2(s.lean(box.size.y, u), 0.0)
	var all := small * 0.72 + 7.0 * u + big * 0.72
	_round(ci, c.x - _round_w(d, s, small, u) * 0.5, c.y - all * 0.5 + small * 0.36, d, s, small, u, Color(_round_tone(d, s, back), k))
	s.write(ci, N, Vector2(c.x - _clock_w(d, s, big) * 0.5, c.y + all * 0.5), clock_of(d, s), big, Color(s.ink(back), k))


# --- Fôlego --------------------------------------------------------------------------------------

static func _lined(d: Dictionary) -> bool:
	return (d.get("gas", []) as Array).size() == 2


## Quem eu controlo fica em letra cheia; o outro, um tom abaixo.
static func _say_tone(d: Dictionary, i: int, tone: Color, k: float) -> Color:
	var mine := int(d.get("mine", -1))
	return Color(tone, k * (1.0 if mine < 0 or mine == i else 0.74))


## A linha que esvazia: o trecho claro é o que dá para gastar agora.
static func _gas(ci: Object, whole: Rect2, track: Rect2, i: int, d: Dictionary, s: TvSkin, u: float, k: float, from_right: bool, ends: int = 3) -> void:
	if not _lined(d):
		return
	var burst: Array = d.get("burst", [])
	var left := clampf(float(d.gas[i]), 0.0, 1.0)
	var tone := s.late if left < 0.2 else (s.gold if left < 0.36 else s.corner(i))
	if s.board == "blocos":
		tone = s.late if left < 0.2 else s.ink(s.corner(i))
	s.slice(ci, whole, track, u, Color(0, 0, 0, 0.5 * k), ends)
	var now := left * (clampf(float(burst[i]), 0.0, 1.0) if burst.size() == 2 else 1.0)
	for it: Array in [[left, tone.darkened(0.3)], [now, tone.lightened(0.2)]]:
		var r := track
		r.size.x *= float(it[0])
		if from_right:
			r.position.x = track.end.x - r.size.x
		s.slice(ci, whole, r, u, Color(it[1], k), ends)


# --- Placares ------------------------------------------------------------------------------------

## Um dos modelos de placar. Devolve a caixa que ele ocupa; com `k` zero só mede. `d` é o quadro de EssentialTV.frame:
## com `age` (segundos desde a volta do round) ele entra no ar, mostra as bandeiras e a aba do round, e fica só o que a luta
## precisa.
static func score(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2) -> Rect2:
	var board := s.board
	# Com os dedos na tela os cantos do alto são dos botões: o placar de ponta a ponta fecha no meio.
	if top and board == "pontas":
		board = "barra"
	# O que não cabe na largura encolhe inteiro. Encostado num lado, a margem desse lado também conta.
	var room := w * (0.96 if top or s.side == "meio" or board == "pontas" else 1.0 - EDGE * 2.0)
	for _n in 2:
		var wide := _width(board, d, s, u, w)
		if wide <= room:
			break
		u *= room * 0.995 / wide
	var box := _model(board, ci, w, h, d, s, u, 0.0, top, inset)
	if k <= 0.0:
		return box
	var age := float(d.get("age", 99.0))
	var still := AppSettings.reduce_motion
	var open := 1.0 if still else Ink.part(age / 0.62, 0.0, 1.0)
	var up := top or s.high_up
	if open < 1.0:
		match String(s.pick("entra", "abre")):
			"abre":
				var from := box.get_center().x if top or s.side == "meio" or board == "pontas" else (box.position.x if s.side == "esquerda" else box.end.x)
				var x0 := lerpf(from, box.position.x - 14.0 * u, open)
				s.window(Rect2(x0, box.position.y - 6.0 * u, lerpf(from, box.end.x + 14.0 * u, open) - x0, box.size.y + 12.0 * u))
				s.lit = clampf((age - 0.20) / 0.56, 0.0, 1.0)
			"desliza":
				inset.y -= (1.0 - open) * (box.size.y + h * SAFE + inset.y + 12.0 * u)
			"acende":
				k *= smoothstep(0.0, 1.0, age / 0.5)
	var out := 0.0
	match String(s.pick("bandeira", "volta")):
		"volta":
			out = 0.0 if age >= FLAGS_S else (1.0 if still else Ink.part((age - 0.66) / 0.5, 0.0, 1.0) * (1.0 - Ink.part((age - FLAGS_S + 0.45) / 0.45, 0.0, 1.0)))
		"sempre":
			out = 1.0 if still else Ink.part((age - 0.50) / 0.5, 0.0, 1.0)
	_model(board, ci, w, h, d, s, u, 0.0, top, inset)
	if out > 0.0:
		_flags(ci, w, d, s, u, k, out)
	if age < ROUND_S and bool(s.pick("aba", true)):
		_tab(ci, board, d, s, u, k, 1.0 if still else Ink.part((age - 0.50) / 0.42, 0.0, 1.0) * (1.0 - Ink.part((age - ROUND_S + 0.38) / 0.38, 0.0, 1.0)), up)
	_model(board, ci, w, h, d, s, u, k, top, inset)
	s.gate = Rect2()
	s.lit = 1.0
	return box


static func _model(board: String, ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2) -> Rect2:
	match board:
		"andares":
			return _rows(ci, w, h, d, s, u, k, top, inset)
		"pontas":
			return _ends(ci, w, h, d, s, u, k, top, inset)
		"fio":
			return _thread(ci, w, h, d, s, u, k, top, inset)
		"medalha":
			return _medal(ci, w, h, d, s, u, k, top, inset)
		"relogio":
			return _clock(ci, w, h, d, s, u, k, top, inset)
	return _bar(ci, w, h, d, s, u, k, top, inset, board)


## As bandeiras saem de trás das pontas do placar.
static func _flags(ci: Object, w: float, d: Dictionary, s: TvSkin, u: float, k: float, out: float) -> void:
	for i in _wings.size():
		var it: Array = _wings[i]
		var nation := _nation(d, i)
		if not Ink.has_flag(nation):
			continue
		var high := float(it[3])
		var gap := 0.0 if s.cut == "reto" else 4.0 * u
		var full := high * 1.5
		var wide := (full + gap) * out
		var r := Rect2(float(it[0]) if it[1] > 0 else float(it[0]) - wide, float(it[2]), wide, high)
		if r.position.x < w * 0.012 or r.end.x > w * 0.988 or wide < gap + 2.0:
			continue
		s.flag(ci, nation, Rect2(r.position.x + (gap if it[1] > 0 else 0.0), r.position.y, wide - gap, high), u, k, 1 if it[1] < 0 else 2)


## A aba do round: sai de trás do relógio na volta do round e se recolhe.
static func _tab(ci: Object, board: String, d: Dictionary, s: TvSkin, u: float, k: float, open: float, up: bool) -> void:
	if open <= 0.0:
		return
	var words := String(d.get("label", ""))
	if words.is_empty():
		words = I18n.t("ROUND %d") % maxi(1, int(d.get("r", 1)))
	words = s.say(words)
	var high := 23.0 * u
	var px := roundi(15.0 * u)
	var gap := 0.9 * u
	var hub := _mid
	var wide := maxf(hub.size.x, s.wide(B, words, px, gap) + 26.0 * u)
	var box := Rect2(hub.get_center().x - wide * 0.5, hub.end.y - high * (1.0 - open) if up else hub.position.y - high * open, wide, high)
	var back := accent_of(d, s)
	if board == "fio":
		var at := Vector2(box.get_center().x - s.wide(B, words, px, 0.0) * 0.5, box.get_center().y + px * 0.35)
		s.outline(ci, B, at, words, px, maxi(3, roundi(4.0 * u)), Color(0, 0, 0, 0.5 * k * open))
		s.write(ci, B, at, words, px, Color(back, k * open))
		return
	# Só o pedaço que já passou da borda do relógio aparece.
	var keep := s.gate
	var lit := s.lit
	s.window(Rect2(box.position.x - 20.0 * u, hub.end.y if up else box.position.y, box.size.x + 40.0 * u, high * open))
	s.lit = 1.0
	s.pane(ci, box, u, Color(back, 0.98 * k))
	s.gate = keep
	if open > 0.72:
		s.centre(ci, B, Rect2(box.position + Vector2(s.lean(high, u), 0), box.size), words, px, Color(s.ink(back), k * smoothstep(0.72, 1.0, open)), 1.0, gap)
	s.lit = lit


static func _cell(d: Dictionary, s: TvSkin, u: float, px: float, pad: float, low: float, high: float) -> float:
	var out := low * u
	for i in 2:
		out = maxf(out, float(_tag(d, i, s, roundi(px * u), u).w) + pad * u)
	return minf(out, (high + (34.0 if _flag_in(s) else 0.0) + (26.0 if bool(s.pick("posicao", false)) else 0.0)) * u)


static func _width(board: String, d: Dictionary, s: TvSkin, u: float, w: float) -> float:
	match board:
		"andares":
			return _cell(d, s, u, 21.0, 30.0, 128.0, 236.0) + 5.0 * u + _stack_w(d, s, u, 14.0, 24.0)
		"pontas":
			return w * 0.9
		"fio":
			return (_cell(d, s, u, 23.0, 4.0, 60.0, 190.0) + 18.0 * u) * 2.0 + _hub_w(d, s, u) - 24.0 * u
		"medalha":
			return (_cell(d, s, u, 22.0, 34.0, 96.0, 190.0) + 22.0 * u) * 2.0 + 24.0 * u
		"relogio":
			return _hub_w(d, s, u) + 22.0 * u
	return _bar_w(d, s, u, board)


static func _bar_w(d: Dictionary, s: TvSkin, u: float, board: String) -> float:
	var hub := maxf(114.0 * u, _hub_w(d, s, u))
	return (_cell(d, s, u, 23.0, 30.0, 86.0, 184.0) + (0.0 if board == "blocos" else 5.0 * u) + (62.0 * u if board == "retratos" else 0.0)) * 2.0 + hub


static func _stack_w(d: Dictionary, s: TvSkin, u: float, small: float, big: float) -> float:
	return maxf(_clock_w(d, s, roundi(big * u)), _round_w(d, s, roundi(small * u), u)) + 24.0 * u


## A barra: nomes dos lados e o relógio no meio. "blocos" pinta cada nome com a cor do corner; "retratos" põe o rosto de
## cada um na ponta.
static func _bar(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2, board: String) -> Rect2:
	var solid := board == "blocos"
	var faces := board == "retratos"
	var high := 38.0 * u
	var tick := 0.0 if solid else 5.0 * u
	var face := 62.0 * u if faces else 0.0
	var cell := _cell(d, s, u, 23.0, 30.0, 86.0, 184.0)
	var hub := maxf(114.0 * u, _hub_w(d, s, u))
	var wide := (cell + tick + face) * 2.0 + hub
	var tall := face if faces else high
	var at := spot(w, h, Vector2(wide, tall), top, inset, s)
	var box := Rect2(at, Vector2(wide, tall))
	var whole := Rect2(at + Vector2(face, 0.0 if top or s.high_up else tall - high), Vector2(wide - face * 2.0, high))
	var mid := Rect2(whole.position.x + tick + cell, whole.position.y, hub, high)
	_mid = mid
	_wings = [] if faces else [[whole.position.x, -1, whole.position.y, high], [whole.end.x, 1, whole.position.y, high]]
	if k <= 0.0:
		return box
	var outer := 0 if faces else 3
	s.drop(ci, whole, u, k)
	for i in 2:
		var x := whole.position.x if i == 0 else whole.end.x - tick - cell
		var pane := Rect2(x + (tick if i == 0 else 0.0), whole.position.y, cell, high)
		var back := s.corner(i) if solid else s.plate
		s.slice(ci, whole, pane, u, Color(back, (maxf(0.9, s.glass) if solid else s.glass) * k), outer)
		if tick > 0.0:
			s.tint(ci, whole, Rect2(pane.position.x if i == 0 else pane.end.x - cell * 0.62, pane.position.y, cell * 0.62, high), u, Color(s.corner(i), 0.40 * k), i == 1, outer)
			s.slice(ci, whole, Rect2(x if i == 0 else x + cell, whole.position.y, tick, high), u, Color(s.corner(i), k), outer)
		var body := Rect2(pane.position + Vector2(9.0 * u, 0), Vector2(cell - 18.0 * u, high - (5.0 * u if _lined(d) else 0.0)))
		_put(ci, body, _tag(d, i, s, roundi(23.0 * u), u), s, roundi(23.0 * u), u, 0, _say_tone(d, i, s.ink(back), k), i == 1)
		_gas(ci, whole, Rect2(pane.position.x, whole.end.y - 4.5 * u, cell, 4.5 * u), i, d, s, u, k, i == 0, outer)
		if faces:
			_face(ci, Rect2(at.x if i == 0 else at.x + wide - face, at.y, face, face), i, d, s, u, k)
	_hub(ci, whole, mid, d, s, u, k, s.snow if solid else s.night, 0.97, outer)
	s.gleam(ci, whole, u, (float(d.get("age", 99.0)) - 0.55) / 0.75, 0.16 * k, outer)
	return box


static func _face(ci: Object, card: Rect2, i: int, d: Dictionary, s: TvSkin, u: float, k: float) -> void:
	var ends := 1 if i == 0 else 2
	s.drop(ci, card, u, k)
	s.pane(ci, card, u, Color(s.corner(i).darkened(0.35), k), ends)
	var tex: Variant = d.get("faces", [null, null])[i]
	var show := k * smoothstep(0.1, 0.8, s.lit)
	if tex is Texture2D:
		ci.draw_texture_rect(tex, card.grow(-2.0 * u), false, Color(1, 1, 1, show))
	elif not ci is CanvasItem:
		ci.draw_circle(card.get_center() - Vector2(0, card.size.y * 0.10), card.size.x * 0.20, Color(0.86, 0.72, 0.60, k))
		ci.draw_rect(Rect2(card.position + card.size * Vector2(0.2, 0.68), card.size * Vector2(0.6, 0.32)), Color(0.86, 0.72, 0.60, k))
	s.slice(ci, card, Rect2(card.position + Vector2(0, card.size.y - 4.0 * u), Vector2(card.size.x, 4.0 * u)), u, Color(s.corner(i), k), ends)


## Um nome em cima do outro e o relógio ao lado, para um canto da tela.
static func _rows(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2) -> Rect2:
	var px := roundi(21.0 * u)
	var row := 32.0 * u
	var tick := 5.0 * u
	var cell := _cell(d, s, u, 21.0, 30.0, 128.0, 236.0)
	var hub := _stack_w(d, s, u, 14.0, 24.0)
	var size := Vector2(tick + cell + hub, row * 2.0)
	var whole := Rect2(spot(w, h, size, top, inset, s), size)
	_mid = whole
	var right := s.side == "direita" and not top
	_wings = [] if _flag_in(s) else [[whole.position.x, -1, whole.position.y, row], [whole.position.x, -1, whole.position.y + row, row]]
	# Encostado na borda esquerda a bandeira sai para dentro da tela.
	if not right and not _wings.is_empty() and whole.position.x - row * 1.6 < w * 0.02:
		_wings = [[whole.end.x, 1, whole.position.y, row], [whole.end.x, 1, whole.position.y + row, row]]
	if k <= 0.0:
		return whole
	s.drop(ci, whole, u, k)
	for i in 2:
		var y := whole.position.y + row * i
		var pane := Rect2(whole.position.x + tick, y, cell, row - (1.0 if i == 0 else 0.0))
		s.slice(ci, whole, pane, u, Color(s.plate, s.glass * k))
		s.tint(ci, whole, Rect2(pane.position, Vector2(cell * 0.5, pane.size.y)), u, Color(s.corner(i), 0.36 * k), false)
		s.slice(ci, whole, Rect2(whole.position.x, y, tick, row), u, Color(s.corner(i), k))
		# Com as pontas cortadas a letra afasta um pouco mais da borda.
		var pad := (11.0 if s.cut == "reto" else 15.0) * u
		_put(ci, Rect2(pane.position + Vector2(pad, 0), Vector2(cell - pad - 8.0 * u, row - (4.0 * u if _lined(d) else 0.0))), _tag(d, i, s, px, u), s, px, u, -1, _say_tone(d, i, s.ink(s.plate), k))
		_gas(ci, whole, Rect2(pane.position.x, y + row - 4.0 * u, cell, 3.6 * u), i, d, s, u, k, false)
	var mid := Rect2(whole.end.x - hub, whole.position.y, hub, size.y)
	var back := _ground(d, s, s.night)
	s.slice(ci, whole, mid, u, Color(back, 0.97 * k))
	s.slice(ci, whole, Rect2(mid.position, Vector2(hub, 2.5 * u)), u, Color(s.late if late(d) else accent_of(d, s), k))
	_stack(ci, mid, d, s, u, k, back, 14.0, 24.0)
	s.gleam(ci, whole, u, (float(d.get("age", 99.0)) - 0.55) / 0.75, 0.16 * k)
	return whole


## Cada nome na sua ponta da tela e o relógio no meio.
static func _ends(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, _top: bool, inset: Vector2) -> Rect2:
	var high := 42.0 * u
	var px := roundi(24.0 * u)
	var tick := 6.0 * u
	var hub := maxf(108.0 * u, _hub_w(d, s, u))
	var box := Rect2(Vector2(w * EDGE, h * SAFE + inset.y if s.high_up else h - h * SAFE - inset.y - high), Vector2(w * (1.0 - EDGE * 2.0), high))
	var room := (box.size.x - hub) * 0.5 - 10.0 * u
	var cell := minf(_cell(d, s, u, 24.0, 34.0, 120.0, 250.0), room)
	var mid := Rect2(box.position.x + (box.size.x - hub) * 0.5, box.position.y, hub, high)
	_mid = mid
	_wings = [[box.position.x + cell, 1, box.position.y, high], [box.end.x - cell, -1, box.position.y, high]] if cell + high * 1.6 < room else []
	if k <= 0.0:
		return box
	for i in 2:
		var whole := Rect2(Vector2(box.position.x if i == 0 else box.end.x - cell, box.position.y), Vector2(cell, high))
		var pane := Rect2(whole.position.x + (tick if i == 0 else 0.0), whole.position.y, cell - tick, high)
		s.drop(ci, whole, u, k)
		s.slice(ci, whole, pane, u, Color(s.plate, s.glass * k))
		s.tint(ci, whole, Rect2(pane.position.x if i == 0 else pane.end.x - pane.size.x * 0.62, pane.position.y, pane.size.x * 0.62, high), u, Color(s.corner(i), 0.40 * k), i == 1)
		s.slice(ci, whole, Rect2(whole.position.x if i == 0 else whole.end.x - tick, whole.position.y, tick, high), u, Color(s.corner(i), k))
		_put(ci, Rect2(pane.position + Vector2(12.0 * u, 0), Vector2(pane.size.x - 24.0 * u, high - (5.0 * u if _lined(d) else 0.0))), _tag(d, i, s, px, u), s, px, u, -1 if i == 0 else 1, _say_tone(d, i, s.ink(s.plate), k), i == 1)
		_gas(ci, whole, Rect2(pane.position.x, whole.end.y - 5.0 * u, pane.size.x, 5.0 * u), i, d, s, u, k, i == 1)
		s.gleam(ci, whole, u, (float(d.get("age", 99.0)) - 0.55) / 0.75, 0.16 * k)
	s.drop(ci, mid, u, k)
	_hub(ci, mid, mid, d, s, u, k, s.night)
	return box


## Sem placa: só a letra, com a cor do corner embaixo de cada nome.
static func _thread(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2) -> Rect2:
	var px := roundi(23.0 * u)
	var cell := _cell(d, s, u, 23.0, 4.0, 60.0, 190.0)
	var gap := 18.0 * u
	var hub := _hub_w(d, s, u) - 24.0 * u
	var size := Vector2((cell + gap) * 2.0 + hub, 34.0 * u)
	var box := Rect2(spot(w, h, size, top, inset, s), size)
	_mid = Rect2(box.position.x + cell + gap, box.position.y, hub, size.y)
	_wings = []
	if k <= 0.0:
		return box
	var at := box.position
	var thick := maxi(3, roundi(5.0 * u))
	var veil := Color(0, 0, 0, 0.5 * k)
	for i in 2:
		var room := Rect2(at.x if i == 0 else at.x + cell + gap * 2.0 + hub, at.y, cell, size.y - 7.0 * u)
		var t := _tag(d, i, s, px, u)
		var fits := s.fit(H, t.name, px, maxf(8.0, cell - t.chip - t.flag))
		# A sombra da letra: o nome se lê em cima da lona clara.
		s.outline(ci, H, Vector2(room.end.x - s.wide(H, t.name, fits) if i == 0 else room.position.x, room.get_center().y + fits * 0.35), t.name, fits, thick, veil)
		_put(ci, room, t, s, px, u, 1 if i == 0 else -1, _say_tone(d, i, s.snow, k), i == 1)
		var line := Rect2(room.position.x, at.y + size.y - 5.0 * u, cell, 4.0 * u)
		if _lined(d):
			_gas(ci, line, line, i, d, s, u, k, i == 0)
		else:
			s.slice(ci, line, line, u, Color(s.corner(i), k), 0)
	var small := roundi(17.0 * u)
	var big := roundi(25.0 * u)
	var x := _mid.position.x
	var y := at.y + (size.y - 7.0 * u) * 0.5
	var tag := _round_w(d, s, small, u)
	if _dashes(d, s) == 0:
		s.outline(ci, H, Vector2(x, y + small * 0.35), round_of(d, s), small, thick, veil)
	s.outline(ci, N, Vector2(x + tag + 9.0 * u, y + big * 0.35), clock_of(d, s), big, thick, veil)
	_round(ci, x, y, d, s, small, u, Color(s.gold if bool(d.get("title", false)) else s.snow.lerp(Color(0.5, 0.5, 0.5), 0.2), k))
	s.write(ci, N, Vector2(x + tag + 9.0 * u, y + big * 0.35), clock_of(d, s), big, Color(s.late if late(d) else s.snow, k))
	var foot := Rect2(x, at.y + size.y - 5.0 * u, hub, 4.0 * u)
	s.slice(ci, foot, foot, u, Color(accent_of(d, s), 0.9 * k), 0)
	return box


## O relógio num medalhão: o aro é o tempo que falta.
static func _medal(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2) -> Rect2:
	var r := 34.0 * u
	var high := 36.0 * u
	var px := roundi(22.0 * u)
	var cell := _cell(d, s, u, 22.0, 34.0, 96.0, 190.0)
	var size := Vector2((cell + 22.0 * u) * 2.0 + 24.0 * u, r * 2.0 + 2.0 * u)
	var box := Rect2(spot(w, h, size, top, inset, s), size)
	var c := box.get_center()
	_mid = Rect2(c.x - 46.0 * u, c.y - r + 1.0 * u, 92.0 * u, r * 2.0 - 2.0 * u)
	_wings = [[box.position.x, -1, c.y - high * 0.5, high], [box.end.x, 1, c.y - high * 0.5, high]]
	if k <= 0.0:
		return box
	s.drop(ci, Rect2(box.position.x, c.y - high * 0.5, size.x, high), u, k)
	for i in 2:
		var whole := Rect2(box.position.x if i == 0 else c.x, c.y - high * 0.5, size.x * 0.5, high)
		var ends := 1 if i == 0 else 2
		s.slice(ci, whole, whole, u, Color(s.plate, s.glass * k), ends)
		s.tint(ci, whole, Rect2(whole.position.x if i == 0 else whole.end.x - whole.size.x * 0.6, whole.position.y, whole.size.x * 0.6, high), u, Color(s.corner(i), 0.40 * k), i == 1, ends)
		var tick := Rect2(whole.position.x if i == 0 else whole.end.x - 6.0 * u, whole.position.y, 6.0 * u, high)
		s.slice(ci, whole, tick, u, Color(s.corner(i), k), ends)
		var room := Rect2((tick.end.x if i == 0 else c.x + r + 4.0 * u) + 6.0 * u, whole.position.y, whole.size.x - r - 22.0 * u, high - (5.0 * u if _lined(d) else 0.0))
		_put(ci, room, _tag(d, i, s, px, u), s, px, u, 0, _say_tone(d, i, s.ink(s.plate), k), i == 1)
		_gas(ci, whole, Rect2(room.position.x - 6.0 * u, whole.end.y - 4.5 * u, room.size.x + 12.0 * u, 4.5 * u), i, d, s, u, k, i == 0, ends)
	var back := _ground(d, s, s.night)
	# O medalhão sobe do nada: cresce enquanto as placas abrem.
	r *= 1.0 if s.lit >= 1.0 else 0.35 + 0.65 * smoothstep(0.0, 0.5, s.lit)
	ci.draw_circle(c, r, Color(back, k), true, -1.0, true)
	ci.draw_arc(c, r - 2.0 * u, 0.0, TAU, 48, Color(s.ink(back), 0.16 * k), 4.0 * u, true)
	var left := UfcTv._secs(String(d.get("clock", "")))
	var whole_s := maxi(1, int(d.get("dur", 300)))
	if left > 0:
		ci.draw_arc(c, r - 2.0 * u, -PI * 0.5, -PI * 0.5 + TAU * clampf(float(left) / whole_s, 0.0, 1.0), 48, Color(accent_of(d, s), k), 4.0 * u, true)
	_stack(ci, Rect2(c - Vector2(r, r) - Vector2(s.lean(r * 2.0, u), 0), Vector2(r, r) * 2.0), d, s, u, k, back, 13.0, 21.0)
	return box


## Só o round e o tempo, com uma marca de cada corner.
static func _clock(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2) -> Rect2:
	var size := Vector2(_hub_w(d, s, u) + 22.0 * u, 46.0 * u)
	var whole := Rect2(spot(w, h, size, top, inset, s), size)
	_mid = whole
	_wings = []
	if k <= 0.0:
		return whole
	s.drop(ci, whole, u, k)
	_hub(ci, whole, whole, d, s, u, k, s.night, maxf(0.35, s.glass))
	for i in 2:
		var bar := Rect2(whole.position.x if i == 0 else whole.end.x - 6.0 * u, whole.position.y, 6.0 * u, size.y)
		s.slice(ci, whole, bar, u, Color(s.corner(i).darkened(0.55) if _lined(d) else s.corner(i), k))
		if _lined(d):
			var full := clampf(float(d.gas[i]), 0.0, 1.0)
			s.slice(ci, whole, Rect2(bar.position.x, bar.end.y - bar.size.y * full, bar.size.x, bar.size.y * full), u, Color(s.corner(i), k))
	return whole


# --- Fim da luta ---------------------------------------------------------------------------------

## O placar vira o aviso: a cor de quem venceu varre a placa e o golpe acende ao lado.
static func finish(ci: Object, w: float, h: float, side: int, name: String, how: String, k: Vector2, lift: float, when: String, s: TvSkin, u: float) -> void:
	var high := 44.0 * u
	var px := roundi(27.0 * u)
	var small := roundi(19.0 * u)
	var a := s.say(name)
	var b := s.say(how)
	var left := minf(s.wide(B, a, px) + 40.0 * u, 268.0 * u)
	var tail := s.wide(N, when, small) + 20.0 * u if when != "" else 0.0
	var right := s.wide(B, b, px) + 36.0 * u + tail
	if left + right > w * 0.95:
		finish(ci, w, h, side, name, how, k, lift, when, s, u * w * 0.945 / (left + right))
		return
	var fade := 1.0 - k.y
	var whole := Rect2(spot(w, h, Vector2(left + right, high), false, Vector2(0.0, 0.0 if s.high_up else lift), s), Vector2(left + right, high))
	var one := Rect2(whole.position, Vector2(left, high))
	var two := Rect2(whole.position + Vector2(left, 0), Vector2(right, high))
	var first := Ink.part(k.x, 0.0, 0.45)
	s.window(Rect2(whole.position - Vector2(14.0 * u, 4.0 * u), Vector2(14.0 * u + left * first + right * Ink.part(k.x, 0.28, 0.85) + (14.0 * u if k.x >= 1.0 else 0.0), high + 8.0 * u)))
	s.drop(ci, whole, u, fade)
	s.slice(ci, whole, one, u, Color(s.corner(side), fade))
	s.slice(ci, whole, two, u, Color(s.night, 0.96 * fade))
	s.gleam(ci, whole, u, (k.x - 0.5) / 0.5, 0.20 * fade)
	s.gate = Rect2()
	var push := Vector2(s.lean(high, u), 0)
	s.centre(ci, B, Rect2(one.position + push, one.size), a, s.fit(B, a, px, left - 22.0 * u), Color(s.ink(s.corner(side)), fade), clampf((k.x - 0.16) / 0.5, 0.0, 1.0))
	s.centre(ci, B, Rect2(two.position + push, Vector2(right - tail, high)), b, px, Color(s.ink(s.night), fade), clampf((k.x - 0.42) / 0.5, 0.0, 1.0))
	if when != "":
		s.write(ci, N, Vector2(two.end.x - tail + push.x - 2.0 * u, whole.get_center().y + small * 0.35), when, small, Color(s.faint(s.night, GREY), fade), clampf((k.x - 0.6) / 0.4, 0.0, 1.0))


# --- Placa de nome -------------------------------------------------------------------------------

## `right`: o lado que a transmissão pede; o pacote pode mandar sempre para um lugar. `badge` é a cor da etiqueta de cima.
static func lower(ci: Object, w: float, h: float, k: Vector2, tint: Color, name: String, line: String, right: bool, lift: float, kicker: String, nation: String, badge: Color, s: TvSkin, u: float) -> void:
	var kind := String(s.pick("placa_nome", "limpo"))
	var align := 1 if right else -1
	match String(s.pick("nome_lado", "canto")):
		"esquerda":
			align = -1
		"meio":
			align = 0
		"direita":
			align = 1
	u *= float(s.pick("nome_tam", 1.0))
	name = s.say(name)
	kicker = s.say(kicker)
	var room := w * (0.52 if w > h else 0.84)
	var big := 54.0
	match kind:
		"caixa", "papel":
			big = 40.0
		"fita":
			big = 42.0
		"cartaz":
			big = 104.0
			room = w * 0.9
	var px := s.fit(B, name, roundi(big * u), room)
	var small := roundi(22.0 * u)
	var flag := small * 1.62 if nation != "" and Ink.has_flag(nation) else 0.0
	line = _cut(s, M, line, small, room - flag)
	var fade := 1.0 - k.y
	var slide := 0.0 if AppSettings.reduce_motion or align == 0 else k.y * k.y * 26.0 * u * align
	var base := h - h * SAFE - lift - 6.0 * u
	if kicker != "" and badge.a <= 0.0:
		badge = s.snow if kicker[0] == "#" else s.gold
	if kind in ["caixa", "papel", "fita"]:
		_plate(ci, w, base, k, tint, name, line, kicker, badge, nation if flag > 0.0 else "", s, u, kind, align, slide, px, small)
		return
	# Sem caixa: letra sobre a imagem.
	var chip := roundi(17.0 * u)
	var chip_h := chip * 1.34
	var tall := px * 0.80 + (small * 1.50 if line != "" else 0.0) + (chip_h + 9.0 * u if kicker != "" else 0.0)
	if kind != "contorno":
		_veil(ci, w, h, tall + 130.0 * u + lift + h * SAFE, align if kind != "cartaz" else 0, 0.84 * minf(1.0, k.x * 2.2) * fade)
	var bar := kind == "limpo" and align != 0
	var pad := 17.0 * u if bar else 0.0
	var x := (w * (1.0 - EDGE) if align > 0 else (w * EDGE if align < 0 else w * 0.5)) + slide
	if bar:
		var grow := Ink.part(k.x, 0.0, 0.42)
		var post := Rect2(x - (5.0 * u if align > 0 else 0.0), base - tall * grow, 5.0 * u, (tall + 3.0 * u) * grow)
		s.slice(ci, post, post, u, Color(tint, fade), 0)
	var y := base - tall
	var ax := x - pad if align > 0 else x + pad
	if kicker != "":
		_chip(ci, s, Vector2(ax, y), kicker, chip, Color(badge, fade), clampf((k.x - 0.16) / 0.5, 0.0, 1.0), align, u)
		y += chip_h + 9.0 * u
	y += px * 0.74
	var strong := kind == "contorno"
	var name_w := s.wide(B, name, px)
	var nx := _at(ax, name_w, align)
	var lit := clampf((k.x - 0.20) / 0.62, 0.0, 1.0)
	if strong:
		s.outline(ci, B, Vector2(nx, y), name, px, maxi(4, roundi(7.0 * u)), Color(s.night, 0.82 * fade * lit))
	else:
		s.write(ci, B, Vector2(nx, y + 2.0 * u), name, px, Color(0, 0, 0, 0.34 * fade), lit, 0.0, align > 0)
	s.write(ci, B, Vector2(nx, y), name, px, Color(s.ink(Color.BLACK) if not strong else s.snow, fade), lit, 0.0, align > 0)
	var line_w := s.wide(M, line, small) + flag
	if strong:
		var run := maxf(name_w, line_w) * Ink.part(k.x, 0.18, 0.8)
		var rule := Rect2(_at(ax, run, align), base + 5.0 * u, run, 4.0 * u)
		s.slice(ci, rule, rule, u, Color(tint, fade), 0)
	if line == "":
		return
	y += px * 0.06 + small * 1.38
	_line(ci, s, Vector2(_at(ax, line_w, align), y), line, small, Color(SOFT if kind != "cartaz" else tint.lightened(0.5), fade), nation if flag > 0.0 else "", clampf((k.x - 0.42) / 0.55, 0.0, 1.0), u, align > 0, maxi(4, roundi(5.0 * u)) if strong else 0)


static func _at(x: float, wide: float, align: int) -> float:
	return x - wide if align > 0 else (x if align < 0 else x - wide * 0.5)


## A linha de apoio, com a bandeira na frente.
static func _line(ci: Object, s: TvSkin, at: Vector2, words: String, px: int, tone: Color, nation: String, k: float, u: float, from_right := false, outline := 0) -> void:
	if nation != "":
		s.flag(ci, nation, Rect2(at + Vector2(0, -px * 0.80), Vector2(px * 1.30, px * 0.87)), u, tone.a * smoothstep(0.1, 0.6, k), 3, true)
		at.x += px * 1.62
	if outline > 0:
		s.outline(ci, M, at, words, px, outline, Color(s.night, 0.8 * tone.a * k))
	s.write(ci, M, at, words, px, tone, k, 0.0, from_right)


## Etiqueta cheia: posição no ranking, campeão, a notícia da decisão.
static func _chip(ci: Object, s: TvSkin, at: Vector2, words: String, px: int, back: Color, k: float, align: int, u: float) -> void:
	var gap := px * 0.045
	var all := s.wide(B, words, px, gap) + px * (0.8 if s.cut in ["reto", "inclinado"] else 1.3)
	var box := Rect2(Vector2(_at(at.x, all, align), at.y), Vector2(all, px * 1.34))
	var open := Ink.part(k, 0.0, 0.8)
	var keep := s.gate
	if open < 1.0:
		s.window(Rect2(_at(at.x, all * open, align) - 1.0, box.position.y, all * open + 2.0, box.size.y))
	s.pane(ci, box, u, back)
	s.gate = keep
	s.centre(ci, B, Rect2(box.position + Vector2(s.lean(box.size.y, u), 0), box.size), words, px, Color(s.ink(Color(back, 1.0)), back.a), clampf((k - 0.25) / 0.75, 0.0, 1.0), gap)


## As placas com fundo: caixa escura, papel claro e fita na cor do corner.
static func _plate(ci: Object, w: float, base: float, k: Vector2, tint: Color, name: String, line: String, kicker: String, badge: Color, nation: String, s: TvSkin, u: float, kind: String, align: int, slide: float, px: int, small: int) -> void:
	var fade := 1.0 - k.y
	var pad := 20.0 * u
	var high := px * 1.22
	var low := small * 1.62 if line != "" else 0.0
	var line_w := s.wide(M, line, small) + (small * 1.62 if nation != "" else 0.0)
	var name_w := s.wide(B, name, px)
	var wide := maxf(name_w + pad * 2.0 + 8.0 * u, 190.0 * u)
	var under := line_w + pad * 2.0
	if kind != "fita":
		wide = maxf(wide, under)
		under = wide
	wide = minf(wide, w * 0.94)
	under = minf(under, w * 0.94)
	var x := w * EDGE + slide
	if align > 0:
		x = w * (1.0 - EDGE) - wide + slide
	elif align == 0:
		x = (w - wide) * 0.5
	var top := Rect2(x, base - low - high, wide, high)
	var back: Color = {"caixa": s.plate, "papel": TvSkin.SNOW if TvSkin._light(s.snow) < 0.6 else s.snow, "fita": tint}[kind]
	var ends := 1 if align < 0 else (2 if align > 0 else 3)
	if kicker != "":
		_chip(ci, s, Vector2(x if align < 0 else (top.end.x if align > 0 else w * 0.5), top.position.y - small * 1.20), kicker, roundi(small * 0.80), Color(badge, fade), clampf((k.x - 0.45) / 0.5, 0.0, 1.0), align, u)
	# A placa corre a partir da borda dela; a linha de baixo vem um tempo depois.
	var first := Ink.part(k.x, 0.0, 0.5)
	s.window(Rect2(_at(x if align < 0 else (top.end.x if align > 0 else w * 0.5), (wide + 14.0 * u) * first, align) - (14.0 * u if align < 0 else 0.0), top.position.y - 2.0, (wide + 14.0 * u) * first + 14.0 * u, high + 4.0))
	if k.x >= 1.0:
		s.gate = Rect2()
	s.drop(ci, top, u, fade)
	s.pane(ci, top, u, Color(back, (maxf(0.55, s.glass) if kind == "caixa" else 0.98) * fade), 3 if kind == "fita" else ends)
	if kind != "fita":
		s.tint(ci, top, Rect2(top.position.x if align <= 0 else top.end.x - wide * 0.5, top.position.y, wide * 0.5, high), u, Color(tint, (0.34 if kind == "caixa" else 0.12) * fade), align > 0, ends)
		s.slice(ci, top, Rect2(top.position.x if align <= 0 else top.end.x - 7.0 * u, top.position.y, 7.0 * u, high), u, Color(tint, fade), ends)
	s.gleam(ci, top, u, (k.x - 0.45) / 0.55, 0.16 * fade, 3 if kind == "fita" else ends)
	s.gate = Rect2()
	var nx := top.position.x + pad + 4.0 * u if align < 0 else (top.end.x - pad - 4.0 * u - name_w if align > 0 else (w - name_w) * 0.5)
	s.write(ci, B, Vector2(nx + s.lean(high, u), top.get_center().y + px * 0.35), name, px, Color(s.ink(back) if kind != "papel" else TvSkin.DARK, fade), clampf((k.x - (0.18 if align != 0 else 0.30)) / 0.55, 0.0, 1.0), 0.0, align > 0)
	if line == "":
		return
	var foot := Rect2(x if align < 0 else (top.end.x - under if align > 0 else (w - under) * 0.5), base - low, under, low)
	if kind == "fita" and align != 0:
		foot.position.x += 18.0 * u * -align
	var ground := s.night if kind != "papel" else tint
	var second := Ink.part(k.x, 0.28, 0.8)
	s.window(Rect2(_at(foot.position.x if align < 0 else (foot.end.x if align > 0 else w * 0.5), (under + 14.0 * u) * second, align) - (14.0 * u if align < 0 else 0.0), foot.position.y, (under + 14.0 * u) * second + 14.0 * u, low + 1.0))
	s.pane(ci, foot, u, Color(ground, 0.95 * fade), 3 if kind == "fita" else ends)
	s.gate = Rect2()
	var lx := foot.position.x + pad if align < 0 else (foot.end.x - pad - line_w if align > 0 else (w - line_w) * 0.5)
	_line(ci, s, Vector2(lx + s.lean(low, u), foot.get_center().y + small * 0.35), line, small, Color(s.faint(ground, SOFT) if kind != "papel" else s.ink(tint), fade), nation, clampf((k.x - 0.48) / 0.5, 0.0, 1.0), u, align > 0)


## Corta a linha no fim de uma parte, para o texto não passar da placa.
static func _cut(s: TvSkin, role: int, words: String, px: int, room: float) -> String:
	while words.contains("   ·   ") and s.wide(role, words, px) > room:
		words = words.left(words.rfind("   ·   "))
	return words


## Escurecido do pé da tela, com `high` de alto. `align` diz de que lado ele é mais fundo (0 = a largura toda).
static func _veil(ci: Object, w: float, h: float, high: float, align: int, a: float) -> void:
	if a <= 0.01:
		return
	if align == 0 or not ci is CanvasItem:
		var none := Color(0, 0, 0, 0)
		var deep := Color(0, 0, 0, a * 0.86)
		ci.draw_polygon(PackedVector2Array([Vector2(0, h - high), Vector2(w, h - high), Vector2(w, h), Vector2(0, h)]), PackedColorArray([none, none, deep, deep]))
		return
	var far := w * (0.66 if w > h else 1.12)
	Ink.veil(ci, Rect2(w - far if align > 0 else 0.0, h - high, far, high), align > 0, a)


# --- Legenda -------------------------------------------------------------------------------------

static func subtitle(ci: Object, w: float, h: float, lines: PackedStringArray, font: Font, px: int, who: String, tint: Color, k: float, lift: float, s: TvSkin, u: float) -> void:
	var gap := px * 1.24
	var y := h - h * SAFE - lift - (lines.size() - 1) * gap - px * 0.3
	var boxed := bool(s.pick("legenda_caixa", false))
	if boxed:
		var wide := 0.0
		for line in lines:
			wide = maxf(wide, UfcTv.tw(font, line, px))
		var top := y - px * (1.95 if who != "" else 1.02)
		s.pane(ci, Rect2((w - wide) * 0.5 - px * 0.7, top, wide + px * 1.4, y + (lines.size() - 1) * gap + px * 0.42 - top), u, Color(s.night, 0.86 * k))
	var tone := s.ink(s.night) if boxed else Color.WHITE
	if who != "":
		var tag := roundi(px * 0.72)
		var at := Vector2((w - s.wide(M, who, tag)) * 0.5, y - px * 1.16)
		if not boxed:
			s.outline(ci, M, at, who, tag, maxi(3, roundi(4.0 * u)), Color(0, 0, 0, 0.72 * k))
		s.write(ci, M, at, who, tag, Color(tint if boxed and s.clear(tint, s.night) else (tone if boxed else tint.lightened(0.5)), k))
	for line in lines:
		var at := Vector2((w - UfcTv.tw(font, line, px)) * 0.5, y).round()
		if not boxed:
			ci.draw_string_outline(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(4, roundi(6.0 * u)), Color(0, 0, 0, 0.66 * k))
		ci.draw_string(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(tone, k))
		y += gap


# --- Números do intervalo --------------------------------------------------------------------------

## Os números do round, no modelo do pacote: faixa no pé, coluna ao lado, tabela no meio ou só a letra.
static func stats(ci: Object, w: float, h: float, names: Array, rows: Array, head: String, k: Vector2, lift: float, nations: Array, s: TvSkin, u: float) -> void:
	var kind := String(s.pick("numeros_estilo", "faixa"))
	var tall := w < h
	if kind == "coluna" and not tall:
		_column(ci, w, h, names, rows, head, k, lift, s, u)
		return
	if kind == "tabela":
		_table(ci, w, h, names, rows, head, k, lift, nations, s, u)
		return
	var bare := kind == "limpo"
	# Em pé, ou com mais números do que a faixa aguenta, eles ficam um embaixo do outro.
	var stacked := tall or rows.size() > 5
	var line := 46.0 * u
	var high := 36.0 * u
	var wide := minf(w * 0.92, (424.0 if stacked else 726.0 * (1.0 if rows.size() < 4 else 1.0 + 0.17 * (rows.size() - 3))) * u)
	var body := 56.0 * u if not stacked else line * rows.size() + 8.0 * u
	var fade := 1.0 - k.y
	var at := Vector2((w - wide) * 0.5, h - h * SAFE - lift - high - body)
	var whole := Rect2(at, Vector2(wide, high + body))
	var open := Ink.part(k.x, 0.0, 0.42)
	var fall := Ink.part(k.x, 0.22, 0.62)
	if bare:
		_veil(ci, w, h, whole.size.y + 120.0 * u + lift + h * SAFE, 0, 0.86 * minf(1.0, k.x * 2.0) * fade)
	else:
		s.window(Rect2(at.x - 14.0 * u + (wide * 0.5 + 14.0 * u) * (1.0 - open), at.y - 6.0 * u, (wide + 28.0 * u) * open, high + 6.0 * u + body * fall + (6.0 * u if fall >= 1.0 else 0.0)))
		s.drop(ci, whole, u, fade)
		s.slice(ci, whole, Rect2(at + Vector2(0, high), Vector2(wide, body)), u, Color(s.plate, maxf(0.6, s.glass) * fade))
		s.slice(ci, whole, Rect2(at, Vector2(wide, high)), u, Color(s.night, 0.97 * fade))
	var ground := s.night if not bare else Color.BLACK
	var px := roundi(23.0 * u)
	var lit := clampf((k.x - 0.24) / 0.5, 0.0, 1.0)
	for i in 2:
		if not bare:
			s.tint(ci, whole, Rect2(at.x if i == 0 else at.x + wide * 0.74, at.y, wide * 0.26, high), u, Color(s.corner(i), 0.44 * fade), i == 1)
			s.slice(ci, whole, Rect2(at.x if i == 0 else at.x + wide - 5.0 * u, at.y, 5.0 * u, high + body), u, Color(s.corner(i), fade))
		var nation := String(nations[i]) if nations.size() == 2 and not tall and Ink.has_flag(String(nations[i])) else ""
		var flag := Vector2(high * 0.75, high * 0.5) if nation != "" else Vector2.ZERO
		var gap := 9.0 * u if flag.x > 0.0 else 0.0
		var name := s.say(String(names[i]))
		var size := s.fit(H, name, px, wide * (0.32 if head.length() < 12 else 0.25) - flag.x)
		var x := at.x + 17.0 * u if i == 0 else at.x + wide - 17.0 * u - flag.x
		if flag.x > 0.0:
			s.flag(ci, nation, Rect2(Vector2(x, at.y + (high - flag.y) * 0.5), flag), u, fade * smoothstep(0.35, 0.7, k.x), 3, true)
		s.write(ci, H, Vector2(x + flag.x + gap if i == 0 else x - gap - s.wide(H, name, size), at.y + high * 0.5 + size * 0.35), name, size,
			Color(s.ink(ground) if not bare else s.corner(i).lightened(0.45), fade), lit, 0.0, i == 1)
	s.centre(ci, H, Rect2(at, Vector2(wide, high)), head, s.fit(H, head, roundi(18.0 * u), wide * (0.30 if head.length() < 12 else 0.44), 0.9 * u), Color(s.faint(ground, GREY), fade), lit, 0.9 * u)
	s.gleam(ci, Rect2(at, Vector2(wide, high)), u, (k.x - 0.45) / 0.55, 0.15 * fade)
	s.gate = Rect2()
	if fall < 0.5:
		return
	for n in rows.size():
		var cell := Rect2(at + Vector2(wide * n / rows.size(), high), Vector2(wide / rows.size(), body)) if not stacked \
			else Rect2(at + Vector2(0, high + 4.0 * u + line * n), Vector2(wide, line))
		_stat(ci, cell, rows[n], s, u, clampf((k.x - 0.46 - _after(n, rows.size(), 0.14)) / 0.40, 0.0, 1.0), fade, s.plate if not bare else Color.BLACK)
		if n > 0 and not stacked:
			ci.draw_rect(Rect2(cell.position.x, cell.position.y + 10.0 * u, maxf(1.0, u), body - 20.0 * u), Color(s.ink(s.plate if not bare else Color.BLACK), 0.10 * fade))


## A espera de cada linha para entrar em escadinha; a última acaba junto com a abertura.
static func _after(n: int, rows: int, most: float) -> float:
	return minf(0.07 * n, most * n / maxf(1.0, rows - 1.0))


## Um número de cada lado, o nome dele no meio e, embaixo, a barra que mostra para quem o round pendeu.
static func _stat(ci: Object, cell: Rect2, row: Array, s: TvSkin, u: float, k: float, fade: float, back: Color) -> void:
	if k <= 0.0:
		return
	var label := s.say(I18n.t(String(row[0])))
	var a := String(row[1])
	var b := String(row[2])
	var va := float(row[3])
	var vb := float(row[4])
	var inner := cell.grow_individual(-minf(20.0 * u, cell.size.x * 0.09), 0, -minf(20.0 * u, cell.size.x * 0.09), 0)
	var y := cell.get_center().y - 5.0 * u
	var big := roundi(28.0 * u)
	var small := roundi(16.0 * u)
	# Com mais colunas, ou outra letra, o trio encolhe junto em vez de invadir a coluna vizinha.
	var sides := maxf(s.wide(N, a, big), s.wide(N, b, big)) * 2.0 + 16.0 * u
	if sides > inner.size.x * 0.62:
		big = roundi(big * inner.size.x * 0.62 / sides)
		sides = maxf(s.wide(N, a, big), s.wide(N, b, big)) * 2.0 + 16.0 * u
	small = s.fit(M, label, small, inner.size.x - sides, 0.5 * u)
	var ink := s.ink(back)
	s.centre(ci, M, Rect2(inner.position.x, y - small * 0.5, inner.size.x, small), label, small, Color(s.faint(back, GREY), fade), k, 0.5 * u)
	s.write(ci, N, Vector2(inner.position.x, y + big * 0.35), a, big, Color(ink, fade * k * (1.0 if va >= vb else 0.55)))
	s.write(ci, N, Vector2(inner.end.x - s.wide(N, b, big), y + big * 0.35), b, big, Color(ink, fade * k * (1.0 if vb >= va else 0.55)))
	_share(ci, Rect2(inner.position.x, y + 19.0 * u, inner.size.x, 3.6 * u), va, vb, s, u, k, fade, ink)


## A barra: cada canto empurra a sua cor até onde o round foi dele.
static func _share(ci: Object, line: Rect2, va: float, vb: float, s: TvSkin, u: float, k: float, fade: float, ink: Color) -> void:
	ci.draw_rect(line, Color(ink, 0.12 * fade))
	if va + vb <= 0.0:
		return
	var run := Ink.part(k, 0.15, 1.0)
	var part := clampf(va / (va + vb), 0.0, 1.0)
	var gap := 1.5 * u if va > 0.0 and vb > 0.0 else 0.0
	var wa := maxf(0.0, line.size.x * part - gap) * run
	var wb := maxf(0.0, line.size.x * (1.0 - part) - gap) * run
	ci.draw_rect(Rect2(line.position, Vector2(wa, line.size.y)), Color(s.corner(0).lightened(0.10), fade))
	ci.draw_rect(Rect2(line.end.x - wb, line.position.y, wb, line.size.y), Color(s.corner(1).lightened(0.16), fade))


## Uma coluna ao lado da imagem: o córner continua aparecendo no resto do quadro.
static func _column(ci: Object, w: float, h: float, names: Array, rows: Array, head: String, k: Vector2, lift: float, s: TvSkin, u: float) -> void:
	var line := 46.0 * u
	var high := 36.0 * u
	var wide := minf(336.0 * u, w * 0.9)
	var tall := high * 2.0 + line * rows.size() + 10.0 * u
	# Mais números do que a altura aguenta: a coluna inteira encolhe.
	var most := h * (1.0 - SAFE * 2.0) - lift
	if tall > most:
		_column(ci, w, h, names, rows, head, k, lift, s, u * most * 0.99 / tall)
		return
	var fade := 1.0 - k.y
	var right := s.side == "direita"
	var open := Ink.part(k.x, 0.0, 0.5)
	var at := Vector2(w * (1.0 - EDGE) - wide if right else w * EDGE, (h - lift - tall) * 0.5)
	at.x += (1.0 if right else -1.0) * (k.y * k.y * 24.0 * u if not AppSettings.reduce_motion else 0.0)
	var whole := Rect2(at, Vector2(wide, tall))
	s.window(Rect2(whole.position - Vector2(14.0, 14.0) * u, Vector2(wide + 28.0 * u, (tall + 28.0 * u) * open)))
	s.drop(ci, whole, u, fade)
	s.slice(ci, whole, Rect2(at, Vector2(wide, high)), u, Color(s.night, 0.97 * fade))
	s.slice(ci, whole, Rect2(at + Vector2(0, high * 2.0), Vector2(wide, tall - high * 2.0)), u, Color(s.plate, maxf(0.6, s.glass) * fade))
	var lit := clampf((k.x - 0.20) / 0.5, 0.0, 1.0)
	for i in 2:
		s.slice(ci, whole, Rect2(at + Vector2(wide * 0.5 * i, high), Vector2(wide * 0.5, high)), u, Color(s.corner(i), fade))
	s.gate = Rect2()
	s.centre(ci, H, Rect2(at, Vector2(wide, high)), head, s.fit(H, head, roundi(19.0 * u), wide * 0.9, 0.9 * u), Color(s.faint(s.night, GREY), fade), lit, 0.9 * u)
	var px := roundi(21.0 * u)
	for i in 2:
		var name := s.say(String(names[i]))
		var cell := Rect2(at + Vector2(wide * 0.5 * i, high), Vector2(wide * 0.5, high))
		s.centre(ci, H, cell, name, s.fit(H, name, px, cell.size.x - 18.0 * u), Color(s.ink(s.corner(i)), fade), lit)
	for n in rows.size():
		_stat(ci, Rect2(at + Vector2(0, high * 2.0 + 5.0 * u + line * n), Vector2(wide, line)), rows[n], s, u, clampf((k.x - 0.40 - _after(n, rows.size(), 0.20)) / 0.40, 0.0, 1.0), fade, s.plate)


## A tabela no meio da tela: o número grande de cada um nas pontas, como no painel do ginásio.
static func _table(ci: Object, w: float, h: float, names: Array, rows: Array, head: String, k: Vector2, lift: float, nations: Array, s: TvSkin, u: float) -> void:
	var line := 54.0 * u
	var high := 58.0 * u
	var wide := minf(w * 0.92, 620.0 * u)
	var tall := high + line * rows.size() + 12.0 * u
	var most := h * (1.0 - SAFE * 2.0) - lift
	if tall > most:
		_table(ci, w, h, names, rows, head, k, lift, nations, s, u * most * 0.99 / tall)
		return
	var fade := 1.0 - k.y
	var open := Ink.part(k.x, 0.0, 0.5)
	var at := Vector2((w - wide) * 0.5, (h - lift - tall) * 0.5)
	var whole := Rect2(at, Vector2(wide, tall))
	s.window(Rect2(whole.position.x - 14.0 * u, whole.get_center().y - (tall * 0.5 + 14.0 * u) * open, wide + 28.0 * u, (tall + 28.0 * u) * open))
	s.drop(ci, whole, u, fade)
	s.slice(ci, whole, Rect2(at, Vector2(wide, high)), u, Color(s.night, 0.97 * fade))
	s.slice(ci, whole, Rect2(at + Vector2(0, high), Vector2(wide, tall - high)), u, Color(s.plate, maxf(0.6, s.glass) * fade))
	for i in 2:
		s.tint(ci, whole, Rect2(at.x if i == 0 else at.x + wide * 0.6, at.y, wide * 0.4, high), u, Color(s.corner(i), 0.62 * fade), i == 1)
		s.slice(ci, whole, Rect2(at.x if i == 0 else at.x + wide - 7.0 * u, at.y, 7.0 * u, tall), u, Color(s.corner(i), fade))
	s.gleam(ci, whole, u, (k.x - 0.4) / 0.6, 0.12 * fade)
	s.gate = Rect2()
	var lit := clampf((k.x - 0.24) / 0.5, 0.0, 1.0)
	var px := roundi(30.0 * u)
	for i in 2:
		var name := s.say(String(names[i]))
		var size := s.fit(B, name, px, wide * 0.32)
		s.write(ci, B, Vector2(at.x + 24.0 * u if i == 0 else at.x + wide - 24.0 * u - s.wide(B, name, size), at.y + high * 0.5 + size * 0.35), name, size, Color(s.ink(s.night), fade), lit, 0.0, i == 1)
	s.centre(ci, H, Rect2(at, Vector2(wide, high)), head, s.fit(H, head, roundi(19.0 * u), wide * 0.28, 0.9 * u), Color(s.faint(s.night, GREY), fade), lit, 0.9 * u)
	var big := roundi(34.0 * u)
	var small := roundi(19.0 * u)
	for n in rows.size():
		var row: Array = rows[n]
		var on := clampf((k.x - 0.38 - _after(n, rows.size(), 0.20)) / 0.40, 0.0, 1.0)
		if on <= 0.0:
			continue
		var cell := Rect2(at + Vector2(0, high + 6.0 * u + line * n), Vector2(wide, line))
		var va := float(row[3])
		var vb := float(row[4])
		var y := cell.get_center().y
		if n > 0:
			ci.draw_rect(Rect2(cell.position.x + 20.0 * u, cell.position.y, wide - 40.0 * u, maxf(1.0, u)), Color(s.ink(s.plate), 0.10 * fade))
		var label := s.say(I18n.t(String(row[0])))
		s.centre(ci, M, Rect2(cell.position - Vector2(0, 6.0 * u), cell.size), label, s.fit(M, label, small, wide * 0.44), Color(s.faint(s.plate, GREY), fade), on, 0.5 * u)
		s.write(ci, N, Vector2(at.x + 26.0 * u, y + big * 0.35), String(row[1]), big, Color(s.ink(s.plate), fade * on * (1.0 if va >= vb else 0.5)))
		s.write(ci, N, Vector2(at.x + wide - 26.0 * u - s.wide(N, String(row[2]), big), y + big * 0.35), String(row[2]), big, Color(s.ink(s.plate), fade * on * (1.0 if vb >= va else 0.5)))
		_share(ci, Rect2(at.x + wide * 0.27, y + 13.0 * u, wide * 0.46, 3.6 * u), va, vb, s, u, on, fade, s.ink(s.plate))


# --- Papeleta ------------------------------------------------------------------------------------

## As notas dos juízes: uma caixa para cada um, lado a lado, ou uma lista de alto a baixo.
static func cards(ci: Object, w: float, h: float, list: Array, ages: Array, out: float, lift: float, whose: bool, s: TvSkin, u: float) -> void:
	var fade := 1.0 - out
	var n := list.size()
	var column := String(s.pick("papeleta", "caixas")) == "lista"
	var gap := (7.0 if not column else 5.0) * u
	var wide := minf(152.0 * u, (w * 0.94 - gap * (n - 1)) / n) if not column else minf(430.0 * u, w * 0.9)
	var top := 25.0 * u
	var high := 86.0 * u if not column else 48.0 * u
	var x := (w - wide * n - gap * (n - 1)) * 0.5 if not column else (w - wide) * 0.5
	var y := h - h * SAFE - lift - (high if not column else high * n + gap * (n - 1))
	for i in mini(ages.size(), n):
		var age := float(ages[i])
		if age <= 0.0:
			continue
		var k := 1.0 if AppSettings.reduce_motion else clampf(age / 0.60, 0.0, 1.0)
		var open := Ink.part(k, 0.0, 0.7)
		var box := Rect2(x + (wide + gap) * i, y + (1.0 - open) * 20.0 * u, wide, high) if not column else Rect2(x, y + (high + gap) * i + (1.0 - open) * 12.0 * u, wide, high)
		var a := fade * clampf(k * 3.2, 0.0, 1.0)
		var hi := maxi(int(list[i][1]), int(list[i][2]))
		var lo := mini(int(list[i][1]), int(list[i][2]))
		var who := s.say(String(list[i][0]))
		var tone := s.corner(0 if int(list[i][1]) == hi else 1) if hi != lo else s.faint(s.night, GREY)
		var total := "%d–%d" % [hi, lo]
		s.drop(ci, box, u, a)
		if column:
			s.pane(ci, box, u, Color(s.night, 0.96 * a))
			if whose:
				# O canto já foi dito em voz alta: a cor lembra de quem é o cartão.
				s.tint(ci, box, Rect2(box.position, Vector2(wide * 0.5, high)), u, Color(tone, 0.5 * a), false)
				s.slice(ci, box, Rect2(box.position, Vector2(6.0 * u, high)), u, Color(tone, a))
			var px := s.fit(M, who, roundi(20.0 * u), wide * 0.6)
			s.write(ci, M, Vector2(box.position.x + 22.0 * u + s.lean(high, u), box.get_center().y + px * 0.35), who, px, Color(s.faint(s.night, SOFT), a), clampf((k - 0.1) / 0.6, 0.0, 1.0))
			var big := roundi(33.0 * u)
			s.write(ci, N, Vector2(box.end.x - 20.0 * u - s.wide(N, total, big) + s.lean(high, u), box.get_center().y + big * 0.35), total, big, Color(s.ink(s.night), a), clampf((k - 0.2) / 0.7, 0.0, 1.0))
		else:
			s.slice(ci, box, Rect2(box.position + Vector2(0, top), Vector2(wide, high - top)), u, Color(s.night, 0.96 * a))
			s.slice(ci, box, Rect2(box.position, Vector2(wide, top)), u, Color(s.plate, 0.97 * a))
			if whose:
				s.slice(ci, box, Rect2(box.position.x, box.end.y - 4.0 * u, wide, 4.0 * u), u, Color(tone, a))
				s.blend(ci, box, Rect2(box.position.x, box.end.y - 30.0 * u, wide, 26.0 * u), u, Color(tone, 0.0), Color(tone, 0.34 * a))
			var px := s.fit(M, who, roundi(15.5 * u), wide - (14.0 if s.cut == "reto" else 28.0) * u, 0.5 * u)
			s.centre(ci, M, Rect2(box.position, Vector2(wide, top)), who, px, Color(s.faint(s.plate, SOFT), a), 1.0, 0.5 * u)
			s.centre(ci, N, Rect2(box.position + Vector2(0, top), Vector2(wide, high - top - 2.0 * u)), total, s.fit(N, total, roundi(41.0 * u), wide - 14.0 * u), Color(s.ink(s.night), a), clampf((k - 0.2) / 0.7, 0.0, 1.0))
		s.gleam(ci, box, u, (age - 0.25) / 0.6, 0.15 * fade)


# --- Reprise -------------------------------------------------------------------------------------

## A palavra da reprise: etiqueta no canto, moldura em volta da imagem ou tarja no alto.
static func tag(ci: Object, w: float, h: float, inset: Vector2, accent: Color, k: float, s: TvSkin, u: float, busy := Rect2()) -> void:
	var word := I18n.t("REPLAY")
	if String(s.pick("replay", "")) != "":
		word = String(s.d.replay)
	word = s.say(word)
	var by := s.say(String(s.pick("oferece", "")))
	var at := inset + Vector2(w * EDGE * (1.0 if w > h else 0.8), h * SAFE * (1.0 if w > h else 0.6))
	var px := roundi(20.0 * u)
	match String(s.pick("replay_estilo", "etiqueta")):
		"moldura":
			var line := 6.0 * u * Ink.part(k, 0.0, 0.8)
			for r: Rect2 in [Rect2(0, 0, w, line), Rect2(0, h - line, w, line), Rect2(0, line, line, h - line * 2.0), Rect2(w - line, line, line, h - line * 2.0)]:
				ci.draw_rect(r, accent)
			at.y += line * 0.5
		"tarja":
			var bar := Rect2(0, maxf(inset.y, h * SAFE * 0.5), w, 36.0 * u)
			var open := Ink.part(k, 0.0, 0.8)
			var keep := s.cut
			s.cut = "reto"
			s.window(Rect2(0, bar.position.y, w * open, bar.size.y))
			s.pane(ci, bar, u, Color(accent, 0.96))
			s.gleam(ci, bar, u, (k - 0.4) / 0.6, 0.18)
			s.gate = Rect2()
			s.cut = keep
			s.centre(ci, B, bar, word + ("   ·   " + by if by != "" else ""), roundi(22.0 * u), s.ink(accent), clampf((k - 0.2) / 0.7, 0.0, 1.0), 0.8 * u)
			return
	var tall := px * 1.34
	var bar := 5.0 * u
	var wide := s.wide(B, word, px, px * 0.045) + px * (0.8 if s.cut in ["reto", "inclinado"] else 1.2)
	if busy.has_area() and Rect2(at, Vector2(bar + wide, tall)).grow(6.0 * u).intersects(busy):
		at.y = busy.end.y + 10.0 * u
	var whole := Rect2(at, Vector2(bar + wide, tall))
	s.window(Rect2(at - Vector2(10.0, 4.0) * u, Vector2((bar + wide) * Ink.part(k, 0.0, 0.8) + 20.0 * u, tall + 8.0 * u)))
	s.drop(ci, whole, u, 0.8)
	s.slice(ci, whole, Rect2(at + Vector2(bar, 0), Vector2(wide, tall)), u, Color(s.snow, 0.96))
	s.slice(ci, whole, Rect2(at, Vector2(bar, tall)), u, accent)
	s.gate = Rect2()
	s.centre(ci, B, Rect2(at + Vector2(bar + s.lean(tall, u), 0), Vector2(wide, tall)), word, px, s.ink(s.snow), clampf((k - 0.25) / 0.75, 0.0, 1.0), px * 0.045)
	if by != "":
		var spot_ := Vector2(whole.end.x + 12.0 * u, whole.get_center().y + px * 0.28)
		s.outline(ci, M, spot_, by, roundi(px * 0.82), maxi(3, roundi(4.0 * u)), Color(0, 0, 0, 0.55 * k))
		s.write(ci, M, spot_, by, roundi(px * 0.82), Color(1, 1, 1, 0.92), clampf((k - 0.5) / 0.5, 0.0, 1.0))


# --- A luta que vem --------------------------------------------------------------------------------

## O título da luta sobre a arena aberta, antes do primeiro atleta.
static func bout(ci: Object, w: float, h: float, k: Vector2, accent: Color, event: String, slot: String, line: String, mark: Texture2D, lift: float, s: TvSkin, u: float) -> void:
	var fade := 1.0 - k.y
	var wide := w > h
	slot = s.say(slot)
	line = s.say(line)
	event = s.say(event)
	var plate := String(s.pick("placa_nome", "limpo")) in ["caixa", "papel", "fita"]
	var px := s.fit(B, slot, roundi((74.0 if wide else 58.0) * u), w * (0.86 if not plate else 0.78))
	var small := s.fit(H, line, roundi(25.0 * u), w * 0.86, 1.6 * u)
	var mid := Vector2(w * 0.5, h * (0.82 if wide else 0.78) - lift)
	var all := s.wide(B, slot, px)
	_veil(ci, w, h, h - mid.y + px * 1.9, 0, 0.80 * minf(1.0, k.x * 2.0) * fade)
	if mark != null:
		var high := 30.0 * u
		OrgMarks.draw_centered(ci, mark, Vector2(mid.x, mid.y - px * (0.92 if not plate else 1.16) - high * 0.5), high, Color(1, 1, 1, fade * smoothstep(0.05, 0.5, k.x)))
	elif event != "":
		var tiny := s.fit(H, event, roundi(21.0 * u), w * 0.86, 2.4 * u)
		s.write(ci, H, Vector2(mid.x - s.wide(H, event, tiny, 2.4 * u) * 0.5, mid.y - px * (0.92 if not plate else 1.16)), event, tiny, Color(SOFT, fade), clampf(k.x / 0.5, 0.0, 1.0), 2.4 * u)
	var lit := clampf((k.x - 0.10) / 0.62, 0.0, 1.0)
	var run := Ink.part(k.x, 0.18, 0.80)
	if plate:
		# Com placa no nome, o título também ganha a dele, na cor que assina.
		var pad := 30.0 * u
		var box := Rect2(mid.x - all * 0.5 - pad, mid.y - px * 0.94, all + pad * 2.0, px * 1.22)
		s.window(Rect2(mid.x - (box.size.x * 0.5 + 14.0 * u) * run, box.position.y - 4.0, (box.size.x + 28.0 * u) * run, box.size.y + 8.0))
		s.drop(ci, box, u, fade)
		s.pane(ci, box, u, Color(accent, 0.97 * fade))
		s.gleam(ci, box, u, (k.x - 0.4) / 0.6, 0.18 * fade)
		s.gate = Rect2()
		s.centre(ci, B, Rect2(box.position + Vector2(s.lean(box.size.y, u), 0), box.size), slot, px, Color(s.ink(accent), fade), clampf((k.x - 0.40) / 0.5, 0.0, 1.0))
	else:
		var at := Vector2(mid.x - all * 0.5, mid.y)
		s.write(ci, B, at + Vector2(0, 3.0 * u), slot, px, Color(0, 0, 0, 0.4 * fade), lit)
		s.write(ci, B, at, slot, px, Color(s.ink(Color.BLACK), fade), lit)
		var rule := Rect2(mid.x - run * all * 0.5 * fade, mid.y + 15.0 * u, run * all * fade, 4.0 * u)
		s.slice(ci, rule, rule, u, Color(accent, fade), 0)
	s.write(ci, H, Vector2(mid.x - s.wide(H, line, small, 1.6 * u) * 0.5, mid.y + (19.0 if not plate else 20.0) * u + small * 1.28), line, small, Color(s.ink(Color.BLACK), 0.94 * fade), clampf((k.x - 0.38) / 0.6, 0.0, 1.0), 1.6 * u)


# --- Selo do canal -------------------------------------------------------------------------------

## A marca da casa, o nome do canal ou uma imagem, no canto escolhido. `busy`: com alguém no controle o lado direito é dos
## botões. `board`: onde está o placar, para o selo não cair em cima dele.
static func seal(ci: Object, w: float, h: float, k: float, house: Texture2D, channel: String, busy: bool, inset: Vector2, board: Rect2, s: TvSkin, u: float) -> Rect2:
	var kind := String(s.pick("selo", "marca"))
	if k <= 0.0 or kind == "nada":
		return Rect2()
	var a := k * float(s.pick("selo_forca", 0.62))
	var tex := TvPackage.seal(s) if kind == "imagem" else (house if kind == "marca" else null)
	if kind == "imagem" and tex == null:
		tex = house
	var grow := float(s.pick("selo_tam", 1.0))
	var high := 24.0 * u * grow
	var px := roundi(high * 0.86)
	var words := s.say(channel)
	if tex == null and (kind != "canal" or words == ""):
		return Rect2()
	var size := Vector2(s.wide(H, words, px), high)
	if tex != null:
		size.x = minf(high * OrgMarks.aspect(tex), 150.0 * u * grow)
		size.y = size.x / OrgMarks.aspect(tex)
	var live := bool(s.pick("ao_vivo", false))
	var word := s.say(I18n.t("AO VIVO"))
	var small := roundi(13.0 * u * minf(grow, 1.5))
	var live_size := Vector2(s.wide(H, word, small) + small * 2.0, small * 1.55) if live else Vector2.ZERO
	var all := Vector2(maxf(size.x, live_size.x), size.y + (live_size.y + 6.0 * u if live else 0.0))
	var where := String(s.pick("canto", "alto_d"))
	var right := where.ends_with("_d") and not busy
	var low := where.begins_with("baixo")
	var at := Vector2(w * (1.0 - EDGE) - all.x if right else w * EDGE + inset.x, h - h * SAFE - all.y if low else h * SAFE + inset.y)
	if board.has_area() and Rect2(at, all).grow(6.0 * u).intersects(board):
		at.y = board.position.y - all.y - 10.0 * u if low else board.end.y + 10.0 * u
	var x := at.x + all.x - size.x if right else at.x
	if tex != null:
		ci.draw_texture_rect(tex, Rect2(x, at.y, size.x, size.y), false, Color(1, 1, 1, a))
	else:
		s.outline(ci, H, Vector2(x, at.y + size.y * 0.5 + px * 0.35), words, px, maxi(3, roundi(4.0 * u)), Color(0, 0, 0, 0.4 * a))
		s.write(ci, H, Vector2(x, at.y + size.y * 0.5 + px * 0.35), words, px, Color(s.ink(Color.BLACK), a))
	if live:
		var box := Rect2(Vector2(at.x + all.x - live_size.x if right else at.x, at.y + size.y + 6.0 * u), live_size)
		s.pane(ci, box, u, Color(s.night, 0.84 * k))
		ci.draw_circle(box.position + Vector2(small * 0.85, box.size.y * 0.5), small * 0.27, Color("#FF4A40", k), true, -1.0, true)
		s.write(ci, H, box.position + Vector2(small * 1.45, box.size.y * 0.5 + small * 0.35), word, small, Color(s.ink(s.night), k))
	return Rect2(at, all)


# --- Vinhetas ------------------------------------------------------------------------------------

## A vinheta inteira: a chapa que cobre o corte e a marca no meio.
static func sweep(ci: Object, w: float, h: float, k: float, tint: Color, tex: Texture2D, house: String, words: String, s: TvSkin) -> void:
	var kind := String(s.pick("vinheta", "lamina"))
	if kind == "seco":
		return
	var ground: Color = {"casa": tint, "clara": TvSkin.SNOW}.get(s.pick("vinheta_cor", "escura"), s.night)
	if absf(TvSkin._light(tint) - TvSkin._light(ground)) < 0.12:
		tint = s.ink(ground)
	wipe(ci, w, h, k, kind, ground, tint, s)
	var show := mark_on(k)
	if show <= 0.0:
		return
	var high := minf(h * 0.19, w * 0.26)
	var wide := high * (OrgMarks.aspect(tex) if tex != null else 3.0)
	if wide > w * 0.62:
		high *= w * 0.62 / wide
		wide = w * 0.62
	var size := lerpf(1.10, 1.0, smoothstep(0.30, 0.62, k))
	var box := Rect2(Vector2(w, h) * 0.5 - Vector2(wide, high) * 0.5 * size, Vector2(wide, high) * size)
	if bool(s.pick("vinheta_marca", true)):
		# A marca branca da casa some num fundo claro: ali vale o nome escrito.
		if tex != null and (TvSkin._light(ground) < 0.6 or TvPackage.seal(s) != null):
			ci.draw_texture_rect(tex, box, false, Color(1, 1, 1, show))
		else:
			var title := s.say(house)
			s.centre(ci, B, box, title, s.fit(B, title, roundi(high * 0.62), w * 0.62), Color(s.ink(ground), show))
	if words != "":
		var u := minf(clampf(minf(h / 720.0, w / 640.0), 0.74, 3.2), w / 430.0)
		var px := roundi(21.0 * u)
		s.centre(ci, B, Rect2(0, box.end.y + 8.0 * u, w, px * 1.4), s.say(I18n.t(words)), px, Color(tint.lightened(0.35) if TvSkin._light(ground) < 0.5 else s.ink(ground), show), 1.0, 1.8 * u)


## Quanto da tela está coberto (0 a 1) no instante `k`. Fecha depressa e fica fechada do 0,37 ao 0,63: a imagem troca no
## meio, e é nesse intervalo que dá tempo de ler a marca.
static func _shut(k: float, late_by := 0.0) -> float:
	var span := 0.37 - late_by
	if k < 0.5:
		return smoothstep(0.0, 1.0, clampf((k - late_by) / span, 0.0, 1.0))
	return 1.0 - smoothstep(0.0, 1.0, clampf((k - 0.63) / span, 0.0, 1.0))


static func wipe(ci: Object, w: float, h: float, k: float, kind: String, ground: Color, tint: Color, s: TvSkin) -> void:
	var thick := maxf(5.0, w * 0.014)
	var deep := ground.darkened(0.22 if TvSkin._light(ground) < 0.6 else 0.06)
	match kind:
		"lamina":
			_blade(ci, w, h, k, ground, tint, s, thick)
		"cortina":
			var half := (w * 0.5 + 2.0) * _shut(k)
			for side: int in [0, 1]:
				var x0 := 0.0 if side == 0 else w - half
				_wash(ci, Rect2(x0, 0, half, h), ground, deep)
				# As dobras do pano: cada uma mais clara de um lado.
				for n in 5:
					var x := half * (0.08 + 0.18 * n)
					var fold := half * 0.11
					_ramp(ci, Rect2(x if side == 0 else w - x - fold, 0, fold, h), Color(s.ink(ground), 0.0), Color(s.ink(ground), 0.055))
				_shade(ci, Rect2(half if side == 0 else w - half - w * 0.05, 0, w * 0.05, h), side == 0, 0.5 * (1.0 - smoothstep(0.9, 1.0, _shut(k))))
				# Fechada, a cortina é uma só: a barra some para a marca ficar limpa.
				ci.draw_rect(Rect2(half - thick if side == 0 else w - half, 0, thick, h), Color(tint, 1.0 - smoothstep(0.94, 1.0, _shut(k))))
		"iris":
			var far := Vector2(w, h).length() * 0.5 + 4.0
			var hole := far * (1.0 - _shut(k))
			if hole < far - 1.0:
				ci.draw_arc(Vector2(w, h) * 0.5, (hole + far) * 0.5, 0.0, TAU, 72, ground, far - hole)
				for n in 3:
					var r := lerpf(hole, far, 0.22 + 0.26 * n)
					ci.draw_arc(Vector2(w, h) * 0.5, r, 0.0, TAU, 72, Color(s.ink(ground), 0.035), (far - hole) * 0.10)
				if hole > 2.0:
					ci.draw_arc(Vector2(w, h) * 0.5, hole, 0.0, TAU, 72, tint, thick, true)
					ci.draw_arc(Vector2(w, h) * 0.5, hole + thick * 1.1, 0.0, TAU, 72, Color(s.ink(ground), 0.8), thick * 0.24, true)
		"blocos":
			var rows := 6 if w > h else 11
			var cell := h / rows
			var cols := ceili(w / cell)
			for y in rows:
				for x in cols:
					var order := (float(x) / cols + float(y) / rows) * 0.5
					# Entram em diagonal e saem na mesma direção.
					var turn := order * 0.35 if k < 0.5 else 0.63 + order * 0.35
					if (k < turn) == (k < 0.5):
						continue
					var edge := absf(k - turn) < 0.06
					ci.draw_rect(Rect2(x * cell, y * cell, cell + 1.0, cell + 1.0), tint if edge else (ground if (x + y) % 2 == 0 else ground.lightened(0.05)))
		"persiana":
			var n := 9 if w > h else 15
			var slat := h / n
			for i in n:
				var on := _shut(k, 0.11 * i / n)
				var tall := (slat + 1.0) * on
				if tall <= 0.3:
					continue
				var y := slat * i if k < 0.5 else slat * (i + 1) - tall
				_wash(ci, Rect2(0, y, w, tall), ground.lightened(0.05), deep)
				if on < 0.98:
					ci.draw_rect(Rect2(0, y + tall - thick * 0.5 if k < 0.5 else y, w, thick * 0.5), tint)
		"riscos":
			var slant := h * 0.42
			var n := 7
			var span := (w + slant) / n
			for i in n:
				var on := _shut(k, 0.016 * ((i * 3) % n))
				if on <= 0.0:
					continue
				var x := span * i - slant
				var from := x + (span + 1.5) * (0.0 if k < 0.5 else 1.0 - on)
				_lean(ci, from, from + (span + 1.5) * on, slant, h, ground if i % 2 == 0 else ground.lightened(0.045))
				if on < 0.97:
					var lip := from + (span + 1.5) * on if k < 0.5 else from
					_lean(ci, lip - thick * 0.5, lip + thick * 0.5, slant, h, [s.corner(0), tint, s.corner(1)][i % 3])


## A lâmina inclinada: entra pela esquerda, fecha a tela e sai pela direita.
static func _blade(ci: Object, w: float, h: float, k: float, ground: Color, tint: Color, s: TvSkin, thick: float) -> void:
	var slant := h * 0.20
	var far := w + slant
	var lead := lerpf(-slant - w * 0.08, far, smoothstep(0.0, 1.0, clampf(k / 0.47, 0.0, 1.0)))
	var tail := lerpf(-slant - w * 0.08, far, smoothstep(0.0, 1.0, clampf((k - 0.53) / 0.47, 0.0, 1.0)))
	if lead <= tail:
		return
	_lean(ci, tail, lead, slant, h, ground)
	# Chapas mais claras correm por dentro, cada uma no seu passo: dá metal à lâmina.
	for i in 4:
		var at := lerpf(tail, lead, fposmod(0.10 + 0.24 * i + k * (0.18 + 0.06 * i), 1.0))
		_lean(ci, maxf(tail, at - w * (0.09 + 0.045 * i)), minf(lead, at), slant, h, Color(s.ink(ground), 0.030 + 0.010 * i))
	for edge: Array in [[lead, -1.0], [tail, 1.0]]:
		var x: float = edge[0]
		var inward: float = edge[1]
		_lean(ci, minf(x, x + inward * thick), maxf(x, x + inward * thick), slant, h, tint)
		var fine := x + inward * thick * 1.9
		_lean(ci, minf(fine, fine + inward * thick * 0.28), maxf(fine, fine + inward * thick * 0.28), slant, h, Color(s.ink(ground), 0.85))


static func _lean(ci: Object, from: float, to: float, slant: float, h: float, ink: Color) -> void:
	if to - from > 0.3:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(from + slant, 0), Vector2(to + slant, 0), Vector2(to, h), Vector2(from, h)]), ink)


static func _wash(ci: Object, r: Rect2, top: Color, low: Color) -> void:
	if r.size.x > 0.3 and r.size.y > 0.3:
		ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([top, top, low, low]))


static func _ramp(ci: Object, r: Rect2, left: Color, right: Color) -> void:
	if r.size.x > 0.3 and r.size.y > 0.3:
		ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([left, right, right, left]))


## A sombra da chapa sobre a imagem, mais funda do lado dela.
static func _shade(ci: Object, r: Rect2, from_left: bool, a: float) -> void:
	if a > 0.01:
		_ramp(ci, r, Color(0, 0, 0, a if from_left else 0.0), Color(0, 0, 0, 0.0 if from_left else a))


## Quanto a marca aparece em cima da vinheta.
static func mark_on(k: float) -> float:
	return smoothstep(0.31, 0.39, k) * (1.0 - smoothstep(0.61, 0.69, k))
