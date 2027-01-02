extends RefCounted
## Os modelos de transmissão que não são o do jogo: placares, placas de nome, números do intervalo e vinhetas. Cada
## função recebe a cara resolvida (TvSkin) e só desenha. `ci` é a tela ou uma SvgPen, que faz a miniatura das listas com
## este mesmo código.

const H := TvSkin.HEAVY
const M := TvSkin.MID
const N := TvSkin.NUM
const SAFE := 0.045
const EDGE := 0.05
const GREY := Color(0.72, 0.75, 0.8)
## Quanto cada placar ocupa de alto, em unidades, para quem reserva o lugar dele.
const TALL := {"barra": 38.0, "andares": 64.0, "pontas": 42.0, "fio": 34.0, "blocos": 38.0, "medalha": 70.0, "retratos": 62.0, "relogio": 46.0}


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


# --- Lugar ---------------------------------------------------------------------------------------

static func spot(w: float, h: float, box: Vector2, top: bool, inset: Vector2, s: TvSkin) -> Vector2:
	var up := top or s.high_up
	var x := (w - box.x) * 0.5
	if not top and s.side == "esquerda":
		x = w * EDGE + inset.x
	elif not top and s.side == "direita":
		x = w * (1.0 - EDGE) - box.x
	return Vector2(x, h * SAFE * (0.6 if top else 1.0) + inset.y if up else h - h * SAFE - inset.y - box.y)


## O degrau de quando o placar entra.
static func _step(at: Vector2, k: float, u: float, up: bool) -> Vector2:
	return at + Vector2(0, (1.0 - k) * 14.0 * u * (-1.0 if up else 1.0))


# --- Quem é quem ---------------------------------------------------------------------------------

## Posição no ranking, bandeira e nome, medidos: {name, rank, nat, chip, flag, w}.
static func _tag(d: Dictionary, i: int, s: TvSkin, px: int, u: float) -> Dictionary:
	var t := {"name": name_of(d, i, s), "rank": "", "nat": "", "chip": 0.0, "flag": 0.0}
	if bool(s.pick("posicao", false)):
		var tag := String(d.get("ranks", ["", ""])[i])
		if tag != "":
			t.rank = tag if tag in ["C", "IC"] else "#" + tag.trim_prefix("#")
			t.chip = s.wide(H, t.rank, roundi(px * 0.74)) + 8.0 * u
	if bool(s.pick("bandeira", false)):
		t.nat = String(d.get("nats", ["", ""])[i])
		if t.nat != "":
			t.flag = px * 0.62 * 1.5 + 8.0 * u
	t["w"] = t.chip + t.flag + s.wide(H, t.name, px)
	return t


## Desenha a etiqueta dentro de `box`. `align`: -1 encosta à esquerda, 0 no meio, 1 à direita (e inverte a ordem).
static func _put(ci: Object, box: Rect2, t: Dictionary, d: Dictionary, s: TvSkin, px: int, u: float, align: int, tone: Color, mirrored := false) -> void:
	var extra: float = t.chip + t.flag
	var size := s.fit(H, t.name, px, maxf(8.0, box.size.x - extra))
	var name_w := s.wide(H, t.name, size)
	var all := extra + name_w
	var x := box.position.x
	if align == 0:
		x = box.get_center().x - all * 0.5
	elif align > 0:
		x = box.end.x - all
	var mid := box.get_center().y
	var order: Array = ["name", "flag", "rank"] if mirrored else ["rank", "flag", "name"]
	for part: String in order:
		match part:
			"rank":
				if t.rank != "":
					var small := roundi(px * 0.74)
					var gold: bool = t.rank in ["C", "IC"]
					s.write(ci, H, Vector2(x + (8.0 * u if mirrored else 0.0), mid + small * 0.35), t.rank, small, Color(s.gold if gold and s.board != "blocos" else Color(tone, 0.72), tone.a * (1.0 if gold else 0.72)))
					x += t.chip
			"flag":
				if t.nat != "":
					var tall := px * 0.62
					_flag(ci, Rect2(x + (8.0 * u if mirrored else 0.0), mid - tall * 0.5, tall * 1.5, tall), t.nat, d.get("painter"), tone.a)
					x += t.flag
			"name":
				s.write(ci, H, Vector2(x, mid + size * 0.35), t.name, size, tone)
				x += name_w


static func _flag(ci: Object, r: Rect2, nat: String, painter: Variant, a: float) -> void:
	if painter is FlagView and is_instance_valid(painter) and ci is CanvasItem:
		if a > 0.5:
			(painter as FlagView).paint_on(ci, nat, r)
		return
	ci.draw_rect(r, Color(0.86, 0.87, 0.9, a))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * 0.38, r.size.y)), Color(0.18, 0.42, 0.30, a))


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
		ci.draw_rect(Rect2(x + i * 7.0 * u, y - px * 0.36, 4.0 * u, px * 0.72), Color(tone, tone.a * (1.0 if i < int(d.get("r", 1)) else 0.28)))


static func _clock_w(d: Dictionary, s: TvSkin, px: int) -> float:
	return s.wide(N, "0:00" if clock_of(d, s).length() <= 4 else "00:00", px)


static func _round_tone(d: Dictionary, s: TvSkin, back: Color) -> Color:
	return s.gold if bool(d.get("title", false)) and absf(TvSkin._light(s.gold) - TvSkin._light(back)) > 0.24 else s.faint(back, Color(0.7, 0.73, 0.78))


static func _clock_tone(d: Dictionary, s: TvSkin, back: Color) -> Color:
	return s.late if late(d) and absf(TvSkin._light(s.late) - TvSkin._light(back)) > 0.16 else s.ink(back)


## Round e relógio lado a lado no meio de `box`.
static func _hub(ci: Object, box: Rect2, d: Dictionary, s: TvSkin, u: float, k: float, back: Color) -> void:
	var small := roundi(17.0 * u)
	var big := roundi(25.0 * u)
	var gap := 9.0 * u
	var tag := _round_w(d, s, small, u)
	var x := box.get_center().x - (tag + gap + _clock_w(d, s, big)) * 0.5
	var y := box.get_center().y + u
	_round(ci, x, y, d, s, small, u, Color(_round_tone(d, s, back), k))
	s.write(ci, N, Vector2(x + tag + gap, y + big * 0.35), clock_of(d, s), big, Color(_clock_tone(d, s, back), k))


static func _hub_w(d: Dictionary, s: TvSkin, u: float) -> float:
	return _round_w(d, s, roundi(17.0 * u), u) + _clock_w(d, s, roundi(25.0 * u)) + 33.0 * u


## O round em cima e o relógio embaixo.
static func _stack(ci: Object, box: Rect2, d: Dictionary, s: TvSkin, u: float, k: float, back: Color, small_n: float, big_n: float) -> void:
	var small := roundi(small_n * u)
	var big := roundi(big_n * u)
	var c := box.get_center()
	var all := small * 0.72 + 7.0 * u + big * 0.72
	_round(ci, c.x - _round_w(d, s, small, u) * 0.5, c.y - all * 0.5 + small * 0.36, d, s, small, u, Color(_round_tone(d, s, back), k))
	s.write(ci, N, Vector2(c.x - _clock_w(d, s, big) * 0.5, c.y + all * 0.5), clock_of(d, s), big, Color(_clock_tone(d, s, back), k))


# --- Fôlego --------------------------------------------------------------------------------------

## A linha que esvazia: o trecho claro é o que dá para gastar agora.
static func _gas(ci: Object, whole: Rect2, track: Rect2, i: int, d: Dictionary, s: TvSkin, u: float, k: float, from_right: bool, ends: int = 3) -> void:
	var gas: Array = d.get("gas", [])
	if gas.size() != 2:
		return
	var burst: Array = d.get("burst", [])
	var left := clampf(float(gas[i]), 0.0, 1.0)
	var tint := s.late if left < 0.2 else (s.gold if left < 0.36 else s.corner(i))
	if s.board == "blocos":
		tint = s.late if left < 0.2 else s.snow
	s.slice(ci, whole, track, u, Color(0, 0, 0, 0.5 * k), ends)
	var now := left * (clampf(float(burst[i]), 0.0, 1.0) if burst.size() == 2 else 1.0)
	for it: Array in [[left, tint.darkened(0.3)], [now, tint.lightened(0.2)]]:
		var r := track
		r.size.x *= float(it[0])
		if from_right:
			r.position.x = track.end.x - r.size.x
		s.slice(ci, whole, r, u, Color(it[1], k), ends)


# --- Placares ------------------------------------------------------------------------------------

## Um dos modelos de placar. Devolve a caixa que ele ocupa; com `k` zero só mede.
static func score(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2) -> Rect2:
	var board := s.board
	# Com os dedos na tela os cantos do alto são dos botões: o placar de ponta a ponta fecha no meio.
	if top and board == "pontas":
		board = "barra"
	# O que não cabe na largura encolhe inteiro.
	for _n in 2:
		var wide := _width(board, d, s, u, w)
		if wide <= w * 0.96:
			break
		u *= w * 0.955 / wide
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


static func _cell(d: Dictionary, s: TvSkin, u: float, px: float, pad: float, low: float, high: float) -> float:
	var out := low * u
	for i in 2:
		out = maxf(out, float(_tag(d, i, s, roundi(px * u), u).w) + pad * u)
	return minf(out, (high + (34.0 if bool(s.pick("bandeira", false)) else 0.0) + (26.0 if bool(s.pick("posicao", false)) else 0.0)) * u)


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
	if k <= 0.0:
		return box
	var up := top or s.high_up
	at = _step(at, k, u, up)
	var whole := Rect2(at + Vector2(face, 0.0 if up else tall - high), Vector2(wide - face * 2.0, high))
	var mine := int(d.get("mine", -1))
	var lined := (d.get("gas", []) as Array).size() == 2
	for i in 2:
		var x := whole.position.x if i == 0 else whole.end.x - tick - cell
		var pane := Rect2(x + (tick if i == 0 else 0.0), whole.position.y, cell, high)
		var back := s.corner(i) if solid else s.plate
		s.slice(ci, whole, pane, u, Color(back, (maxf(0.9, s.glass) if solid else s.glass) * k))
		if tick > 0.0:
			s.slice(ci, whole, Rect2(x if i == 0 else x + cell, whole.position.y, tick, high), u, Color(s.corner(i), k))
		var tone := Color(s.ink(back), k * (1.0 if mine < 0 or mine == i else 0.74))
		var body := Rect2(pane.position + Vector2(9.0 * u, 0), Vector2(cell - 18.0 * u, high - (5.0 * u if lined else 0.0)))
		_put(ci, body, _tag(d, i, s, roundi(23.0 * u), u), d, s, roundi(23.0 * u), u, 0, tone, i == 1)
		_gas(ci, whole, Rect2(pane.position.x, whole.end.y - 4.5 * u, cell, 4.5 * u), i, d, s, u, k, i == 0)
		if faces:
			var card := Rect2(at.x if i == 0 else at.x + wide - face, at.y, face, face)
			_face(ci, card, i, d, s, u, k)
	var mid := Rect2(whole.position.x + tick + cell, whole.position.y, hub, high)
	var ground := s.snow if solid else s.night
	s.slice(ci, whole, mid, u, Color(ground, 0.96 * k))
	s.slice(ci, whole, Rect2(mid.position, Vector2(hub, 2.0 * u)), u, Color(accent_of(d, s), k))
	_hub(ci, mid, d, s, u, k, ground)
	return box


static func _face(ci: Object, card: Rect2, i: int, d: Dictionary, s: TvSkin, u: float, k: float) -> void:
	s.pane(ci, card, u, Color(s.corner(i).darkened(0.45), k), 1 if i == 0 else 2)
	var tex: Variant = d.get("faces", [null, null])[i]
	if tex is Texture2D:
		ci.draw_texture_rect(tex, card.grow(-2.0 * u), false, Color(1, 1, 1, k))
	elif not ci is CanvasItem:
		ci.draw_circle(card.get_center() - Vector2(0, card.size.y * 0.10), card.size.x * 0.20, Color(0.86, 0.72, 0.60, k))
		ci.draw_rect(Rect2(card.position + card.size * Vector2(0.2, 0.68), card.size * Vector2(0.6, 0.32)), Color(0.86, 0.72, 0.60, k))
	s.slice(ci, card, Rect2(card.position + Vector2(0, card.size.y - 4.0 * u), Vector2(card.size.x, 4.0 * u)), u, Color(s.corner(i), k), 1 if i == 0 else 2)


## Um nome em cima do outro e o relógio ao lado, para um canto da tela.
static func _rows(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2) -> Rect2:
	var px := roundi(21.0 * u)
	var row := 32.0 * u
	var tick := 5.0 * u
	var cell := _cell(d, s, u, 21.0, 30.0, 128.0, 236.0)
	var hub := _stack_w(d, s, u, 14.0, 24.0)
	var size := Vector2(tick + cell + hub, row * 2.0)
	var at := spot(w, h, size, top, inset, s)
	var box := Rect2(at, size)
	if k <= 0.0:
		return box
	var whole := Rect2(_step(at, k, u, top or s.high_up), size)
	var mine := int(d.get("mine", -1))
	var lined := (d.get("gas", []) as Array).size() == 2
	for i in 2:
		var y := whole.position.y + row * i
		var pane := Rect2(whole.position.x + tick, y, cell, row - (1.0 if i == 0 else 0.0))
		s.slice(ci, whole, pane, u, Color(s.plate, s.glass * k))
		s.slice(ci, whole, Rect2(whole.position.x, y, tick, row), u, Color(s.corner(i), k))
		var tone := Color(s.ink(s.plate), k * (1.0 if mine < 0 or mine == i else 0.74))
		# Com as pontas cortadas a letra afasta um pouco mais da borda.
		var pad := (11.0 if s.cut == "reto" else 15.0) * u
		_put(ci, Rect2(pane.position + Vector2(pad, 0), Vector2(cell - pad - 8.0 * u, row - (4.0 * u if lined else 0.0))), _tag(d, i, s, px, u), d, s, px, u, -1, tone)
		_gas(ci, whole, Rect2(pane.position.x, y + row - 4.0 * u, cell, 3.6 * u), i, d, s, u, k, false)
	var mid := Rect2(whole.end.x - hub, whole.position.y, hub, size.y)
	s.slice(ci, whole, mid, u, Color(s.night, 0.96 * k))
	s.slice(ci, whole, Rect2(mid.position, Vector2(hub, 2.5 * u)), u, Color(accent_of(d, s), k))
	_stack(ci, mid, d, s, u, k, s.night, 14.0, 24.0)
	return box


## Cada nome na sua ponta da tela e o relógio no meio.
static func _ends(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, _top: bool, inset: Vector2) -> Rect2:
	var high := 42.0 * u
	var px := roundi(24.0 * u)
	var tick := 6.0 * u
	var hub := maxf(108.0 * u, _hub_w(d, s, u))
	var box := Rect2(Vector2(w * EDGE, h * SAFE + inset.y if s.high_up else h - h * SAFE - inset.y - high), Vector2(w * (1.0 - EDGE * 2.0), high))
	if k <= 0.0:
		return box
	var at := _step(box.position, k, u, s.high_up)
	var cell := minf(_cell(d, s, u, 24.0, 34.0, 120.0, 250.0), (box.size.x - hub) * 0.5 - 10.0 * u)
	var mine := int(d.get("mine", -1))
	var lined := (d.get("gas", []) as Array).size() == 2
	for i in 2:
		var whole := Rect2(Vector2(at.x if i == 0 else at.x + box.size.x - cell, at.y), Vector2(cell, high))
		var bar := Rect2(whole.position.x if i == 0 else whole.end.x - tick, whole.position.y, tick, high)
		var pane := Rect2(whole.position.x + (tick if i == 0 else 0.0), whole.position.y, cell - tick, high)
		s.slice(ci, whole, pane, u, Color(s.plate, s.glass * k))
		s.slice(ci, whole, bar, u, Color(s.corner(i), k))
		var tone := Color(s.ink(s.plate), k * (1.0 if mine < 0 or mine == i else 0.74))
		_put(ci, Rect2(pane.position + Vector2(12.0 * u, 0), Vector2(pane.size.x - 24.0 * u, high - (5.0 * u if lined else 0.0))), _tag(d, i, s, px, u), d, s, px, u, -1 if i == 0 else 1, tone, i == 1)
		_gas(ci, whole, Rect2(pane.position.x, whole.end.y - 5.0 * u, pane.size.x, 5.0 * u), i, d, s, u, k, i == 1)
	var mid := Rect2(at.x + (box.size.x - hub) * 0.5, at.y, hub, high)
	s.pane(ci, mid, u, Color(s.night, 0.96 * k))
	s.slice(ci, mid, Rect2(mid.position, Vector2(hub, 2.5 * u)), u, Color(accent_of(d, s), k))
	_hub(ci, mid, d, s, u, k, s.night)
	return box


## Sem placa: só a letra, com a cor do corner embaixo de cada nome.
static func _thread(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2) -> Rect2:
	var px := roundi(23.0 * u)
	var cell := _cell(d, s, u, 23.0, 4.0, 60.0, 190.0)
	var gap := 18.0 * u
	var hub := _hub_w(d, s, u) - 24.0 * u
	var size := Vector2((cell + gap) * 2.0 + hub, 34.0 * u)
	var at := spot(w, h, size, top, inset, s)
	var box := Rect2(at, size)
	if k <= 0.0:
		return box
	at = _step(at, k, u, top or s.high_up)
	var mine := int(d.get("mine", -1))
	var thick := maxi(3, roundi(5.0 * u))
	var veil := Color(0, 0, 0, 0.5 * k)
	for i in 2:
		var room := Rect2(at.x if i == 0 else at.x + cell + gap * 2.0 + hub, at.y, cell, size.y - 7.0 * u)
		var t := _tag(d, i, s, px, u)
		var fits := s.fit(H, t.name, px, maxf(8.0, cell - t.chip - t.flag))
		var name_w := s.wide(H, t.name, fits)
		# A sombra da letra: o nome se lê em cima da lona clara.
		var nx := room.end.x - name_w if i == 0 else room.position.x
		s.outline(ci, H, Vector2(nx, room.get_center().y + fits * 0.35), t.name, fits, thick, veil)
		_put(ci, room, t, d, s, px, u, 1 if i == 0 else -1, Color(s.snow, k * (1.0 if mine < 0 or mine == i else 0.78)), i == 1)
		var line := Rect2(room.position.x, at.y + size.y - 5.0 * u, cell, 4.0 * u)
		if (d.get("gas", []) as Array).size() == 2:
			_gas(ci, line, line, i, d, s, u, k, i == 0)
		else:
			ci.draw_rect(line, Color(s.corner(i), k))
	var small := roundi(17.0 * u)
	var big := roundi(25.0 * u)
	var x := at.x + cell + gap
	var y := at.y + (size.y - 7.0 * u) * 0.5
	var tag := _round_w(d, s, small, u)
	if _dashes(d, s) == 0:
		s.outline(ci, H, Vector2(x, y + small * 0.35), round_of(d, s), small, thick, veil)
	s.outline(ci, N, Vector2(x + tag + 9.0 * u, y + big * 0.35), clock_of(d, s), big, thick, veil)
	_round(ci, x, y, d, s, small, u, Color(s.gold if bool(d.get("title", false)) else s.snow.lerp(Color(0.5, 0.5, 0.5), 0.2), k))
	s.write(ci, N, Vector2(x + tag + 9.0 * u, y + big * 0.35), clock_of(d, s), big, Color(s.late if late(d) else s.snow, k))
	ci.draw_rect(Rect2(x, at.y + size.y - 5.0 * u, hub, 4.0 * u), Color(accent_of(d, s), 0.9 * k))
	return box


## O relógio num medalhão: o aro é o tempo que falta.
static func _medal(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2) -> Rect2:
	var r := 34.0 * u
	var high := 36.0 * u
	var px := roundi(22.0 * u)
	var cell := _cell(d, s, u, 22.0, 34.0, 96.0, 190.0)
	var size := Vector2((cell + 22.0 * u) * 2.0 + 24.0 * u, r * 2.0 + 2.0 * u)
	var at := spot(w, h, size, top, inset, s)
	var box := Rect2(at, size)
	if k <= 0.0:
		return box
	at = _step(at, k, u, top or s.high_up)
	var c := at + size * 0.5
	var mine := int(d.get("mine", -1))
	var lined := (d.get("gas", []) as Array).size() == 2
	for i in 2:
		var whole := Rect2(at.x if i == 0 else c.x, c.y - high * 0.5, size.x * 0.5, high)
		var ends := 1 if i == 0 else 2
		s.slice(ci, whole, whole, u, Color(s.plate, s.glass * k), ends)
		var tick := Rect2(whole.position.x if i == 0 else whole.end.x - 6.0 * u, whole.position.y, 6.0 * u, high)
		s.slice(ci, whole, tick, u, Color(s.corner(i), k), ends)
		var room := Rect2((tick.end.x if i == 0 else c.x + r + 4.0 * u) + 6.0 * u, whole.position.y, whole.size.x - r - 22.0 * u, high - (5.0 * u if lined else 0.0))
		_put(ci, room, _tag(d, i, s, px, u), d, s, px, u, 0, Color(s.ink(s.plate), k * (1.0 if mine < 0 or mine == i else 0.74)), i == 1)
		_gas(ci, whole, Rect2(room.position.x - 6.0 * u, whole.end.y - 4.5 * u, room.size.x + 12.0 * u, 4.5 * u), i, d, s, u, k, i == 0, ends)
	ci.draw_circle(c, r, Color(s.night, k), true, -1.0, true)
	ci.draw_arc(c, r - 2.0 * u, 0.0, TAU, 48, Color(s.ink(s.night), 0.16 * k), 4.0 * u, true)
	var left := UfcTv._secs(String(d.get("clock", "")))
	var whole_s := maxi(1, int(d.get("dur", 300)))
	if left > 0:
		ci.draw_arc(c, r - 2.0 * u, -PI * 0.5, -PI * 0.5 + TAU * clampf(float(left) / whole_s, 0.0, 1.0), 48, Color(accent_of(d, s), k), 4.0 * u, true)
	_stack(ci, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), d, s, u, k, s.night, 13.0, 21.0)
	return box


## Só o round e o tempo, com uma marca de cada corner.
static func _clock(ci: Object, w: float, h: float, d: Dictionary, s: TvSkin, u: float, k: float, top: bool, inset: Vector2) -> Rect2:
	var size := Vector2(_hub_w(d, s, u) + 22.0 * u, 46.0 * u)
	var at := spot(w, h, size, top, inset, s)
	var box := Rect2(at, size)
	if k <= 0.0:
		return box
	var whole := Rect2(_step(at, k, u, top or s.high_up), size)
	s.pane(ci, whole, u, Color(s.night, maxf(0.35, s.glass) * k))
	var gas: Array = d.get("gas", [])
	for i in 2:
		var bar := Rect2(whole.position.x if i == 0 else whole.end.x - 6.0 * u, whole.position.y, 6.0 * u, size.y)
		s.slice(ci, whole, bar, u, Color(s.corner(i).darkened(0.55) if gas.size() == 2 else s.corner(i), k))
		if gas.size() == 2:
			var full := clampf(float(gas[i]), 0.0, 1.0)
			s.slice(ci, whole, Rect2(bar.position.x, bar.end.y - bar.size.y * full, bar.size.x, bar.size.y * full), u, Color(s.corner(i), k))
	s.slice(ci, whole, Rect2(whole.position + Vector2(6.0 * u, 0), Vector2(size.x - 12.0 * u, 2.0 * u)), u, Color(accent_of(d, s), k))
	_hub(ci, whole, d, s, u, k, s.night)
	return box


# --- Fim da luta ---------------------------------------------------------------------------------

static func finish(ci: Object, w: float, h: float, side: int, name: String, how: String, k: float, lift: float, s: TvSkin, u: float) -> void:
	var high := 40.0 * u
	var px := roundi(23.0 * u)
	var a := s.say(name)
	var b := s.say(how)
	var left := minf(s.wide(H, a, px) + 36.0 * u, 250.0 * u)
	var right := s.wide(H, b, px) + 36.0 * u
	if left + right > w * 0.95:
		u *= w * 0.95 / (left + right)
		finish(ci, w, h, side, name, how, k, lift, s, u)
		return
	var at := spot(w, h, Vector2(left + right, high), false, Vector2(0.0, 0.0 if s.high_up else lift), s)
	var whole := Rect2(_step(at, k, u, s.high_up), Vector2(left + right, high))
	s.slice(ci, whole, Rect2(whole.position, Vector2(left, high)), u, Color(s.corner(side), k))
	s.slice(ci, whole, Rect2(whole.position + Vector2(left, 0), Vector2(right, high)), u, Color(s.night, 0.95 * k))
	s.centre(ci, H, Rect2(whole.position, Vector2(left, high)), a, s.fit(H, a, px, left - 22.0 * u), Color(s.ink(s.corner(side)), k))
	s.centre(ci, H, Rect2(whole.position + Vector2(left, 0), Vector2(right, high)), b, px, Color(s.ink(s.night), k))


# --- Placa de nome -------------------------------------------------------------------------------

## `right`: o lado que a transmissão pede; o pacote pode mandar sempre para um lugar.
static func lower(ci: Object, w: float, h: float, k: float, tint: Color, name: String, line: String, right: bool, lift: float, kicker: String, s: TvSkin, u: float) -> void:
	var kind := String(s.pick("placa_nome", "limpo"))
	var place := String(s.pick("nome_lado", "canto"))
	var align := 1 if right else -1
	match place:
		"esquerda":
			align = -1
		"meio":
			align = 0
		"direita":
			align = 1
	u *= float(s.pick("nome_tam", 1.0))
	name = s.say(name)
	kicker = s.say(kicker)
	var wide_screen := w > h
	var room := w * (0.52 if wide_screen else 0.84)
	var big := 50.0
	match kind:
		"caixa", "papel":
			big = 40.0
		"fita":
			big = 42.0
		"contorno":
			big = 54.0
		"cartaz":
			big = 104.0
			room = w * 0.9
	var px := s.fit(H, name, roundi(big * u), room)
	var small := roundi(22.0 * u)
	line = _cut(s, M, line, small, room)
	var name_w := s.wide(H, name, px)
	var line_w := s.wide(M, line, small)
	var slide := 0.0 if AppSettings.reduce_motion or align == 0 else (1.0 - k) * 22.0 * u * align
	var edge := w * EDGE
	var base := h - h * SAFE - lift - 6.0 * u
	if kind in ["caixa", "papel", "fita"]:
		_plate(ci, w, base, k, tint, name, line, kicker, s, u, kind, align, slide, px, small, name_w, line_w)
		return
	# Sem caixa: letra sobre a imagem.
	var tall := px * 0.86 + (small * 1.42 if line != "" else 0.0) + (small * 1.3 if kicker != "" else 0.0)
	if kind != "contorno":
		_veil(ci, w, h, base - tall - 54.0 * u, align if kind != "cartaz" else 0, 0.74 * k)
	var bar := kind == "limpo" and align != 0
	var pad := 15.0 * u if bar else 0.0
	var x := (w - edge if align > 0 else (edge if align < 0 else w * 0.5)) + slide
	if bar:
		ci.draw_rect(Rect2(x - (5.0 * u if align > 0 else 0.0), base - tall, 5.0 * u, tall + 3.0 * u), Color(tint, k))
	var y := base - tall
	var strong := kind == "contorno"
	for row: Array in [[kicker, M, roundi(small * 0.92), 1.3 * small, tint.lightened(0.42)], [name, H, px, px * 0.86, s.snow], [line, M, small, small * 1.42, Color(0.84, 0.86, 0.9) if kind != "cartaz" else tint.lightened(0.5)]]:
		if String(row[0]).is_empty():
			continue
		y += float(row[3])
		var wide := s.wide(row[1], row[0], row[2])
		var tx := x - pad - wide if align > 0 else (x + pad if align < 0 else x - wide * 0.5)
		if strong:
			s.outline(ci, row[1], Vector2(tx, y), row[0], row[2], maxi(4, roundi(7.0 * u)), Color(s.night, 0.82 * k))
		s.write(ci, row[1], Vector2(tx, y), row[0], row[2], Color(row[4], k))
	if strong:
		var mark := maxf(name_w, line_w)
		ci.draw_rect(Rect2(x - mark if align > 0 else (x if align < 0 else x - mark * 0.5), base + 5.0 * u, mark, 4.0 * u), Color(tint, k))


## As placas com fundo: caixa escura, papel claro e fita na cor do corner.
static func _plate(ci: Object, w: float, base: float, k: float, tint: Color, name: String, line: String, kicker: String, s: TvSkin, u: float, kind: String, align: int, slide: float, px: int, small: int, name_w: float, line_w: float) -> void:
	var pad := 20.0 * u
	var high := px * 1.18
	var low := small * 1.62 if line != "" else 0.0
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
		var tag := roundi(small * 0.84)
		var tw := s.wide(M, kicker, tag) + 22.0 * u
		var tab := Rect2(top.position.x if align <= 0 else top.end.x - tw, top.position.y - small * 1.34, tw, small * 1.34)
		if align == 0:
			tab.position.x = (w - tw) * 0.5
		var ground := tint if kind != "fita" else s.night
		s.pane(ci, tab, u, Color(ground, k), 3)
		s.centre(ci, M, tab, kicker, tag, Color(s.ink(ground) if kind != "fita" else s.gold, k))
	s.pane(ci, top, u, Color(back, (maxf(0.55, s.glass) if kind == "caixa" else 0.97) * k), 3 if kind == "fita" else ends)
	if kind != "fita":
		var tick := Rect2(top.position.x if align <= 0 else top.end.x - 7.0 * u, top.position.y, 7.0 * u, high)
		s.slice(ci, top, tick, u, Color(tint, k), ends)
	var ink := s.ink(back) if kind != "papel" else TvSkin.DARK
	var nx := top.position.x + pad + (4.0 * u if align < 0 else 0.0) if align < 0 else (top.end.x - pad - 4.0 * u - name_w if align > 0 else (w - name_w) * 0.5)
	s.write(ci, H, Vector2(nx, top.get_center().y + px * 0.35), name, px, Color(ink, k))
	if line == "":
		return
	var foot := Rect2(x if align < 0 else (top.end.x - under if align > 0 else (w - under) * 0.5), base - low, under, low)
	if kind == "fita" and align != 0:
		foot.position.x += 18.0 * u * -align
	var floor_ := s.night if kind != "papel" else tint
	s.pane(ci, foot, u, Color(floor_, 0.94 * k), 3 if kind == "fita" else ends)
	var lx := foot.position.x + pad if align < 0 else (foot.end.x - pad - line_w if align > 0 else (w - line_w) * 0.5)
	s.write(ci, M, Vector2(lx, foot.get_center().y + small * 0.35), line, small, Color(s.faint(floor_, Color(0.84, 0.86, 0.9)) if kind != "papel" else s.ink(tint), k))


## Corta a linha no fim de uma parte, para o texto não passar da placa.
static func _cut(s: TvSkin, role: int, words: String, px: int, room: float) -> String:
	while words.contains("   ·   ") and s.wide(role, words, px) > room:
		words = words.left(words.rfind("   ·   "))
	return words


## Escurecido do pé da tela. `align` diz de que lado ele é mais fundo (0 = a largura toda).
static func _veil(ci: Object, w: float, h: float, top: float, align: int, a: float) -> void:
	if align == 0:
		var none := Color(0, 0, 0, 0)
		var deep := Color(0, 0, 0, a)
		ci.draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(w, top), Vector2(w, h), Vector2(0, h)]), PackedColorArray([none, none, deep, deep]))
		return
	var far := w * (0.62 if w > h else 1.0)
	var x0 := w if align > 0 else 0.0
	var x1 := w - far if align > 0 else far
	var mid := lerpf(top, h, 0.42)
	var no := Color(0, 0, 0, 0)
	ci.draw_polygon(PackedVector2Array([Vector2(x0, top), Vector2(x1, top), Vector2(x1, mid), Vector2(x0, mid)]), PackedColorArray([no, no, no, Color(0, 0, 0, a * 0.62)]))
	ci.draw_polygon(PackedVector2Array([Vector2(x0, mid), Vector2(x1, mid), Vector2(x1, h), Vector2(x0, h)]), PackedColorArray([Color(0, 0, 0, a * 0.62), no, no, Color(0, 0, 0, a)]))


# --- Números do intervalo --------------------------------------------------------------------------

## Uma coluna ao lado da imagem: o córner continua aparecendo no resto do quadro.
static func column(ci: Object, w: float, h: float, names: Array, rows: Array, head: String, k: float, lift: float, s: TvSkin, u: float) -> void:
	var line := 42.0 * u
	var high := 36.0 * u
	var wide := minf(330.0 * u, w * 0.9)
	var tall := high * 2.0 + line * rows.size() + 8.0 * u
	var right := s.side == "direita"
	var at := Vector2(w * (1.0 - EDGE) - wide if right else w * EDGE, (h - lift - tall) * 0.5)
	at.x += (1.0 - k) * 18.0 * u * (1.0 if right else -1.0) * (0.0 if AppSettings.reduce_motion else 1.0)
	var whole := Rect2(at, Vector2(wide, tall))
	s.slice(ci, whole, Rect2(at, Vector2(wide, high)), u, Color(s.night, 0.95 * k))
	s.slice(ci, whole, Rect2(at + Vector2(0, high), Vector2(wide, tall - high)), u, Color(s.plate, maxf(0.6, s.glass) * k))
	s.centre(ci, H, Rect2(at, Vector2(wide, high)), head, roundi(19.0 * u), Color(s.faint(s.night, GREY), k))
	var px := roundi(21.0 * u)
	for i in 2:
		var name := s.say(String(names[i]))
		var cell := Rect2(at + Vector2(wide * 0.5 * i, high), Vector2(wide * 0.5, high))
		s.slice(ci, whole, cell, u, Color(s.corner(i), k))
		s.centre(ci, H, cell, name, s.fit(H, name, px, cell.size.x - 18.0 * u), Color(s.ink(s.corner(i)), k))
	for n in rows.size():
		bars(ci, Rect2(at + Vector2(0, high * 2.0 + 4.0 * u + line * n), Vector2(wide, line)), rows[n], s, u, k, s.plate)


## Uma linha de número com a parte de cada um desenhada embaixo.
static func bars(ci: Object, cell: Rect2, row: Array, s: TvSkin, u: float, k: float, back: Color) -> void:
	var big := roundi(24.0 * u)
	var small := roundi(15.0 * u)
	var label := s.say(I18n.t(String(row[0])))
	var c := cell.get_center() - Vector2(0, 4.0 * u)
	s.write(ci, M, Vector2(c.x - s.wide(M, label, small) * 0.5, c.y + small * 0.36), label, small, Color(s.faint(back, GREY), k))
	var a := float(row[3])
	var b := float(row[4])
	var pad := 16.0 * u
	s.write(ci, N, Vector2(cell.position.x + pad, c.y + big * 0.35), String(row[1]), big, Color(s.ink(back), k * (1.0 if a >= b else 0.6)))
	s.write(ci, N, Vector2(cell.end.x - pad - s.wide(N, String(row[2]), big), c.y + big * 0.35), String(row[2]), big, Color(s.ink(back), k * (1.0 if b >= a else 0.6)))
	var track := Rect2(cell.position.x + pad, cell.end.y - 8.0 * u, cell.size.x - pad * 2.0, 3.5 * u)
	var part := 0.5 if a + b <= 0.0 else a / (a + b)
	var gap := 1.5 * u
	ci.draw_rect(Rect2(track.position, Vector2(maxf(0.0, track.size.x * part - gap), track.size.y)), Color(s.corner(0), k * (1.0 if a > 0.0 else 0.3)))
	ci.draw_rect(Rect2(track.position.x + track.size.x * part + gap, track.position.y, maxf(0.0, track.size.x * (1.0 - part) - gap), track.size.y), Color(s.corner(1), k * (1.0 if b > 0.0 else 0.3)))


# --- Vinhetas ------------------------------------------------------------------------------------

## Quanto da tela está coberto (0 a 1) no instante `k`, com folga no meio, que é quando a imagem troca.
static func _shut(k: float, late_by := 0.0) -> float:
	var span := 0.45 - late_by
	if k < 0.5:
		return smoothstep(0.0, 1.0, clampf((k - late_by) / span, 0.0, 1.0))
	return 1.0 - smoothstep(0.0, 1.0, clampf((k - 0.55) / span, 0.0, 1.0))


static func wipe(ci: Object, w: float, h: float, k: float, kind: String, ground: Color, tint: Color, s: TvSkin) -> void:
	var thick := maxf(5.0, w * 0.014)
	match kind:
		"cortina":
			var half := (w * 0.5 + 2.0) * _shut(k)
			for side: int in [0, 1]:
				ci.draw_rect(Rect2(0.0 if side == 0 else w - half, 0, half, h), ground)
				for n in 3:
					var x := half * (0.26 + 0.24 * n)
					ci.draw_rect(Rect2(x if side == 0 else w - x - half * 0.08, 0, half * 0.08, h), Color(s.ink(ground), 0.035))
				ci.draw_rect(Rect2(half - thick if side == 0 else w - half, 0, thick, h), tint)
		"iris":
			var far := Vector2(w, h).length() * 0.5 + 4.0
			var hole := far * (1.0 - _shut(k))
			if hole < far - 1.0:
				ci.draw_arc(Vector2(w, h) * 0.5, (hole + far) * 0.5, 0.0, TAU, 72, ground, far - hole)
				if hole > 2.0:
					ci.draw_arc(Vector2(w, h) * 0.5, hole, 0.0, TAU, 72, tint, thick, true)
		"blocos":
			var rows := 6 if w > h else 11
			var cell := h / rows
			var cols := ceili(w / cell)
			for y in rows:
				for x in cols:
					var order := (float(x) / cols + float(y) / rows) * 0.5
					# Entram em diagonal e saem na mesma direção.
					var on := k > order * 0.40 if k < 0.5 else k < 0.58 + order * 0.38
					if not on:
						continue
					var edge := absf(k - (order * 0.40 if k < 0.5 else 0.58 + order * 0.38)) < 0.07
					ci.draw_rect(Rect2(x * cell, y * cell, cell + 1.0, cell + 1.0), tint if edge else (ground if (x + y) % 2 == 0 else ground.lightened(0.05)))
		"persiana":
			var n := 9 if w > h else 15
			var slat := h / n
			for i in n:
				var on := _shut(k, 0.012 * i if w > h else 0.007 * i)
				var tall := (slat + 1.0) * on
				if tall <= 0.3:
					continue
				var y := slat * i if k < 0.5 else slat * (i + 1) - tall
				ci.draw_rect(Rect2(0, y, w, tall), ground if i % 2 == 0 else ground.lightened(0.045))
				if on < 0.98:
					ci.draw_rect(Rect2(0, y + tall - thick * 0.5 if k < 0.5 else y, w, thick * 0.5), tint)
		"riscos":
			var slant := h * 0.42
			var n := 7
			var span := (w + slant) / n
			for i in n:
				var on := _shut(k, 0.018 * ((i * 3) % n))
				if on <= 0.0:
					continue
				var x := span * i - slant
				var from := x + (span + 1.5) * (0.0 if k < 0.5 else 1.0 - on)
				var ink := ground if i % 2 == 0 else ground.lightened(0.045)
				_lean(ci, from, from + (span + 1.5) * on, slant, h, ink)
				if on < 0.97:
					var lip := from + (span + 1.5) * on if k < 0.5 else from
					_lean(ci, lip - thick * 0.5, lip + thick * 0.5, slant, h, [s.corner(0), tint, s.corner(1)][i % 3])


static func _lean(ci: Object, from: float, to: float, slant: float, h: float, ink: Color) -> void:
	if to - from > 0.3:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(from + slant, 0), Vector2(to + slant, 0), Vector2(to, h), Vector2(from, h)]), ink)


## Quanto a marca aparece em cima da vinheta.
static func mark_on(k: float) -> float:
	return smoothstep(0.30, 0.44, k) * (1.0 - smoothstep(0.56, 0.70, k))
