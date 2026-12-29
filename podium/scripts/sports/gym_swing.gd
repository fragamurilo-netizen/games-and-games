class_name GymSwing
extends GymPerf
## Aparelhos de embalo e força: argolas e paralelas masculinas.
##
## O corpo é um pêndulo de verdade (th = ângulo do corpo, 0 pendurado, 180 graus parada de mãos; w = velocidade). A energia só
## cresce quando se encolhe o corpo ({a}) passando embaixo; abrir embaixo devolve parte. {b} trava a posição, larga ou pega.
## Posição estática: um relógio de juiz conta o tempo parado dentro da tolerância. {up}{down} fazem a força contra o peso, que
## cresce com o tempo e o cansaço; {left}{right} dividem a força entre os braços, e força torta balança os cabos.

const GR := 57.29578

var th := 0.0
var w := 0.0
var W2 := 6.4                      # g sobre o comprimento do pêndulo
var ap := "susp"                   # apoio do embalo: susp (pendurado), apoio (nos braços), braq (nas axilas)
var onde := "susp"                 # onde o corpo está entre os elementos
var tipo := ""                     # posição que se segura: parada, cruz, cruzinv, planche, maltesa, esquadro
var tm := 0.0                      # relógio dos juízes
var tq := 0.0                      # tempo desde que travou
var soma := 0.0                    # desvio acumulado enquanto o relógio anda
var fh := 0.0                      # altura da posição de força, em graus (negativo = afundou)
var fv := 0.0
var trem := 0.0                    # tremor (0 a 1)
var cab := 0.0                     # balanço dos cabos (m)
var cabv := 0.0
var cabm := 0.0
var volta_n := 0                   # passagens por cima
var nb := 0                        # idas e vindas
var sw := 0.0
var pirg := 0.0                    # pirueta na parada (graus)
var giro_t := 0.0                  # rotação total já feita no eixo do corpo


func _comeca() -> void:
	th = 0.0
	w = 0.0


## Energia do pêndulo: 1 chega à parada de mãos sem sobra.
func en() -> float:
	return (w * w * 0.5 + W2 * (1.0 - cos(th))) / (2.0 * W2)


func graus() -> float:
	return absf(rad_to_deg(th))


func w2_de(a: String) -> float:
	return {"susp": 6.4, "apoio": 8.6, "braq": 8.2}[a]


func _pendulo(dt: float) -> void:
	var c0 := cp
	var quer := 1.0 if in_a or in_dir.y < -0.45 else 0.0
	cp = move_toward(cp, quer, dt * (6.5 if quer > cp else 4.5))
	var dc := cp - c0
	var r := w * w / (4.0 * W2)
	w *= 1.0 + (0.78 if dc > 0.0 else 0.4) * dc * minf(r, 1.0) * (0.9 + 0.2 * hab("forca"))
	if dc > 0.0:
		pump_q = maxf(pump_q, minf(r, 1.0))
		if c0 < 0.5 and cp >= 0.5:
			_ev("chicote", minf(r, 1.0))
	elif cp <= 0.0:
		pump_q = -1.0
	w -= W2 * sin(th) * dt
	w *= 1.0 - 0.05 * dt
	if en() > 1.3:
		w *= 1.0 - 2.0 * dt
	var t0 := th
	th += w * dt
	if t0 * th < 0.0:
		_ev("baixo", clampf(en(), 0.0, 1.0))
	var g := graus()
	if g > 180.0:
		# passou por cima: continua do outro lado
		th -= signf(th) * TAU
		volta_n += 1
	if signf(w) != sw and absf(w) > 0.02:
		if sw != 0.0:
			nb += 1
			if nb > 4:
				_ded("Embalo a mais", 0.1)
		sw = signf(w)


func _run(dt: float) -> void:
	cabv += (-3.3 * cab + lean * (1.1 if st == "segura" else 0.0)) * dt
	cabv *= 1.0 - 0.35 * dt
	cab += cabv * dt
	match st:
		"ini":
			if tt >= 2.2:
				_next()
				_entra()
		"desce":
			if tt >= float(e["td"]):
				ap = str(e.get("ap", "susp"))
				onde = ap
				W2 = w2_de(ap)
				var sg := float(e.get("sg", 1.0))
				var a0 := 84.0 if float(e["td"]) > 0.5 else 164.0
				if ap == "braq":
					a0 = 88.0
				th = deg_to_rad(-a0 * sg)
				w = 0.0
				sw = 0.0
				nb = 0
				volta_n = 0
				_go("balanco")
		"balanco":
			_pendulo(dt)
			_no_embalo()
		"pir":
			tq += dt
			_balance(dt, 1.25)
			if in_a:
				pirg += 430.0 * dt
			if absf(lean) >= 1.0:
				_perde()
			elif tt > 0.25 and not in_a and pirg > 40.0 or pirg > float(e["tw"]) + 70.0 or tt > 4.0:
				var d := absf(pirg - float(e["tw"]))
				if d > 90.0:
					e["v"] = maxf(0.1, float(e["v"]) - 0.1)
				if d > 15.0:
					_ded("Pirueta fora da vertical", 0.1 if d <= 30.0 else (0.3 if d <= 60.0 else 0.5))
				giro_t += float(e["tw"])
				_go("segura")
		"entra":
			if tt >= 1.25:
				fh = rng.randf_range(-4.0, 6.0)
				fv = -8.0
				_trava_em(str(e["p"]))
		"segura":
			_segura(dt)
		"perde":
			if tt >= 1.0:
				_next()
				_entra()
		"voo":
			_voo_pega(dt)
		"saida":
			if voo.step(dt, in_a, _girando()):
				_conta_tw()
				_toca(voo.ang - voo.need)
				_go("pousa")
		"pousa":
			var fimp := _pousa(dt)
			if bool(po["fim"]) and not e.has("conta"):
				e["conta"] = 1
				e["ok"] = grade < 4
				forma(vq)
			if fimp:
				_crava_saida()
				_next()
		"queda":
			if tt >= 3.6:
				_go("sobe")
		"sobe":
			if tt >= 1.6:
				onde = "susp"
				ap = "susp"
				th = 0.0
				_next()
				_entra()
		"fim":
			if tt >= 1.0:
				done = true


## Leva o corpo de onde está para o começo do elemento.
func _entra() -> void:
	if i >= E.size():
		return
	cp = 0.0
	fl_ok = 0
	pirg = 0.0
	e["de"] = onde
	if str(e["t"]) == "forca":
		_go("entra")
		return
	var q := str(e.get("ap", "susp"))
	# da parada, o corpo cai direto no embalo; de outra posição, primeiro troca de apoio
	e["td"] = 0.12 if onde == "parada" and (q != "braq") else 0.85
	_go("desce")


func _no_embalo() -> void:
	var a := graus()
	var ty := str(e["t"])
	if tt > 16.0:
		_ded("Embalo sem saída", 0.5)
		_next()
		_entra()
		return
	match ty:
		"emb":
			var falta := int(e.get("voltas", 1)) - 1 - volta_n
			if volta_n > int(e.get("voltas", 1)) - 1 and not e.has("passou"):
				e["passou"] = 1
				_ded("Passou da parada", 0.3)
			if hit_b:
				if falta > 0:
					_ev("cedo")
				else:
					_trava(a - 180.0 if th * w >= 0.0 else 180.0 - a, 50.0)
		"embf":
			if hit_b:
				_trava(a - float(e["la"]), 34.0)
		_:
			if hit_b:
				_solta(a)


## {b} no alto do embalo: fixa a parada de mãos ou a posição de força.
func _trava(er: float, lim: float) -> void:
	var sp := absf(w)
	if absf(er) > lim:
		_ded("Travou fora do ponto", 0.1)
		w *= 0.8
		_ev("cedo")
		return
	trig_q = clampf(1.0 - absf(er) / lim * 0.7 - sp / 5.0, 0.0, 1.0)
	if absf(er) > 15.0:
		_ded("Ângulo da posição", 0.1 if absf(er) <= 30.0 else 0.3)
	if str(e["t"]) == "embf":
		fh = clampf(er * 0.5, -24.0, 24.0)
		fv = sp * 11.0 * signf(th * w)
		_trava_em(str(e["p"]))
	else:
		# a velocidade que sobra leva o corpo para além da vertical
		var sg := signf(th * w) if absf(w) > 0.05 else 1.0
		lean = clampf(er / 85.0 + sg * sp * 0.13, -0.72, 0.72)
		leanv = sg * sp * 0.32
		_trava_em("parada")
		if float(e.get("tw", 0.0)) > 0.0:
			_go("pir")


func _trava_em(t: String) -> void:
	tipo = t
	tm = 0.0
	tq = 0.0
	soma = 0.0
	cabm = 0.0
	trem = 0.0
	if t != "parada":
		lean = rng.randf_range(-0.12, 0.12)
		leanv = rng.randf_range(-0.2, 0.2)
	e["bateu"] = 0
	_ev("trava", trig_q)
	_go("segura")


## Tempo que a posição pede: 2 segundos nas argolas; nas paralelas a parada só precisa ficar firme.
func seg() -> float:
	return float(e.get("seg", 2.0))


func _segura(dt: float) -> void:
	tq += dt
	var fora := 0.0
	if tipo == "parada":
		_balance(dt, 1.35 if kind == "argolas" else 1.0)
		fora = absf(lean) * 40.0
		trem = move_toward(trem, clampf(0.15 + cansa * 0.5 + tq * 0.05, 0.0, 1.0), dt)
		if absf(lean) >= 1.0:
			_perde()
			return
		if absf(lean) < 0.55 and absf(leanv) < 1.4:
			tm += dt
			soma += fora * dt
	else:
		var pes := float(e.get("peso", 1.0))
		trem = clampf(0.12 + 0.55 * cansa + 0.17 * tq * pes - 0.25 * (hab("forca") - 0.6), 0.05, 1.0)
		var tr := (sin(T * 31.0) * 0.5 + sin(T * 43.0 + 1.3) * 0.3 + sin(T * 5.1) * 0.6) * 70.0 * trem
		var puxa := 88.0 * (0.8 + 0.4 * hab("forca")) * in_dir.y
		fv += (puxa - (34.0 + 22.0 * cansa + 9.0 * tq) * pes + tr) * dt
		fv *= 1.0 - 2.6 * dt
		fh = minf(fh + fv * dt, 34.0)
		_balance(dt, 1.0 + trem)
		if absf(lean) >= 1.0:
			lean = signf(lean) * 0.86
			leanv = -leanv * 0.4
			_ded("Braços desiguais", 0.3)
		fora = absf(fh)
		if fh <= -45.0:
			_perde()
			return
		if fora < 45.0 and absf(fv) < 34.0:
			tm += dt
			soma += fora * dt
	cabm = maxf(cabm, absf(cab))
	if int(e["bateu"]) == 0 and tm >= seg():
		e["bateu"] = 1
		_ev("tempo")
	if (hit_b and tq > 0.25) or tm >= seg() + 1.1 or tq > seg() + 4.0:
		_larga_pos()


## Saiu da posição: o relógio, o ângulo e os cabos viram desconto.
func _larga_pos() -> void:
	var s1 := seg()
	e["ok"] = true
	if tm < s1 * 0.5:
		e["ok"] = false
		_ded("Posição sem parada", 0.5)
	elif tm < s1:
		_ded("Menos de 2 segundos" if s1 >= 1.9 else "Parada não firmou", 0.3)
	var m := soma / maxf(tm, 0.05)
	if tipo == "parada":
		_ded("Parada fora da vertical", 0.0 if m < 12.0 else (0.1 if m < 20.0 else 0.3))
	else:
		_ded("Ângulo da posição", 0.0 if m <= 5.0 else (0.1 if m <= 15.0 else (0.3 if m <= 30.0 else 0.5)))
		cansa = minf(1.0, cansa + 0.075 * tq * float(e.get("peso", 1.0)) * (1.3 - 0.5 * hab("forca")))
	if kind == "argolas":
		_ded("Cabos balançando", 0.0 if cabm < 0.12 else (0.1 if cabm < 0.24 else 0.3))
	forma(1.0 - trem)
	_ev("fecha", clampf(1.0 - m / 30.0, 0.0, 1.0))
	onde = "parada" if tipo == "parada" else "forca"
	_next()
	_entra()


## A posição desmanchou: perde o elemento e volta pendurado.
func _perde() -> void:
	e["ok"] = false
	_ded("Perdeu a posição", 0.5)
	cansa = minf(1.0, cansa + 0.12)
	onde = "susp" if kind == "argolas" else "apoio"
	_ev("parou")
	_go("perde")


func _solta(a: float) -> void:
	var sg := float(e.get("sg", -1.0))
	var da := (a if signf(th) == sg else -a) - float(e["ac"])
	if signf(w) != sg or absf(da) > 55.0:
		_ded("Largou fora do ponto", 0.1)
		_ev("cedo")
		return
	trig_q = 1.0 - absf(da) / 55.0
	var deficit := maxf(0.0, float(e["req"]) - en())
	if trig_q < 0.5:
		_ded("Largou fora do ponto", 0.1 if trig_q > 0.25 else 0.3)
	if deficit > 0.03:
		_ded("Pouco embalo", 0.1 if deficit < 0.15 else 0.3)
	if cp > 0.55:
		_ded("Largou com o corpo dobrado", 0.1)
	var falta := minf(deficit / 0.4, 1.0)
	var alt := (0.94 + 0.06 * trig_q) * (1.0 - 0.14 * falta) * (0.96 if cp > 0.55 else 1.0)
	e["a0"] = rad_to_deg(th)
	vq = trig_q * (1.0 - 0.6 * falta)
	_ev("solta", str(e["t"]))
	_voa_ja(alt, 1.0 - 0.12 * falta)
	if str(e["t"]) == "said":
		_go("saida")
	else:
		fl_t = 0.0
		fl_ok = 0
		_go("voo")


## Largada com retomada: gira no ar e {b} pega de novo.
func _voo_pega(dt: float) -> void:
	var chegou := voo.step(dt, in_a, _girando())
	fl_t = voo.t
	var Tf := voo.T
	var u := absf(voo.proj()) / (62.0 * wk * float(e["wf"]))
	cw = 0.17 * margin(3) * (0.55 + 0.45 * float(e["wf"])) * (0.7 + 0.3 * trig_q) * clampf(1.25 - 0.7 * u, 0.0, 1.0)
	if hit_b and fl_ok == 0 and fl_t > Tf * 0.45:
		var er := absf(fl_t - Tf)
		fl_ok = 1 if er <= cw else -1
		e["er"] = er
		e["u"] = u
	if not chegou:
		return
	if fl_ok == 1:
		var er := float(e["er"])
		e["ok"] = true
		_conta_tw()
		_ded("Retomada com os braços dobrados", 0.0 if er <= 0.075 * wk and float(e["u"]) < 0.55 else (0.1 if er <= 0.12 * wk and float(e["u"]) < 0.9 else 0.3))
		_form(er, 1.0)
		onde = str(e.get("fim", "braq"))
		giro_t += float(e.get("tw", 0.0))
		_ev("pega", 0)
		if onde == "parada":
			lean = clampf(float(e["u"]) * 0.4, 0.0, 0.5) * (1.0 if rng.randf() < 0.5 else -1.0)
			leanv = lean
			_trava_em("parada")
			return
		_next()
		_entra()
	elif fl_t >= Tf + 0.12:
		falls += 1
		_ded("Queda", 1.0)
		_ev("queda", 0)
		_go("queda")


# ------------------------------------------------------------------ robô e rivais

func ai() -> Array:
	if st == "pousa":
		return [false, false, Vector2(_ai_pouso(), 0)]
	if st in ["voo", "saida"] and voo != null:
		var r := _ai_voo()
		var bb := false
		if st == "voo":
			if int(aip.get("fi", -1)) != i:
				aip["fi"] = i
				aip["fe"] = _err()
			bb = fl_t >= voo.T + float(aip["fe"]) and fl_ok == 0 and not in_b
		return [r[0], bb, Vector2(r[1], 0)]
	var a := false
	var b := false
	var d := Vector2.ZERO
	if int(aip.get("si", -9)) != i:
		var h := clampf(hab("rotacao"), 0.0, 1.0)
		aip["si"] = i
		aip["pe"] = rng.randfn(0.0, lerpf(0.13, 0.03, h))
		aip["pl"] = rng.randfn(0.0, lerpf(13.0, 3.0, h)) * _aperto() * (2.0 if _falha("rotacao") else 1.0)
		aip["pp"] = rng.randfn(0.0, lerpf(24.0, 6.0, h)) * _aperto()
		aip["pt"] = rng.randfn(0.0, lerpf(26.0, 7.0, h)) * _aperto()
		aip["ps"] = 0.05 + rng.randf() * lerpf(0.4, 0.12, h) - (0.25 if _falha("frieza") else 0.0)
	match st:
		"balanco":
			var ty := str(e["t"])
			var gr := graus()
			var fora := th * w > 0.0
			# cada balanço que não chega corrige a mão: ninguém repete o mesmo erro cinco vezes
			if nb > int(aip.get("nb", 1)):
				aip["pe"] = maxf(float(aip["pe"]) * 0.5, 0.0) + 0.05
				aip["pp"] = float(aip["pp"]) * 0.45
				aip["pl"] = float(aip["pl"]) * 0.6
			aip["nb"] = maxi(1, nb)
			var alvo := float(e.get("req", 1.0)) + 0.05
			if ty == "emb":
				alvo = 1.03
			elif ty == "embf":
				alvo = (1.0 - cos(deg_to_rad(float(e["la"])))) * 0.5 * 1.02
			alvo += float(aip["pe"]) * (0.5 if ty == "emb" else 0.35)
			var perto := gr < 22.0 + float(aip["pp"]) or (fora and gr < 72.0 and cp > 0.02)
			a = perto and en() < alvo and (fora or gr < 22.0 + float(aip["pp"]))
			match ty:
				"emb":
					b = volta_n >= int(e.get("voltas", 1)) - 1 and (gr >= 171.0 + float(aip["pl"]) * 0.8 or (gr > 142.0 and absf(w) < 0.4))
				"embf":
					var la := float(e["la"])
					b = fora and (gr >= la - 5.0 + float(aip["pl"]) or (gr > la - 24.0 and absf(w) < 0.3)) and nb > 0
				_:
					var sg := float(e.get("sg", -1.0))
					b = signf(w) == sg and signf(th) == sg and gr >= float(e["ac"]) + float(aip["pl"]) and (en() >= float(e["req"]) - 0.05 or nb >= 3)
			b = b and not in_b
		"pir":
			a = pirg < float(e["tw"]) - 6.0 + float(aip["pt"])
			d.x = _ai_eq()
		"segura":
			d.x = _ai_eq(0.7)
			if tipo != "parada":
				if int(aip.get("ft", -1)) != int(T / 0.1):
					aip["ft"] = int(T / 0.1)
					aip["fn"] = rng.randfn(0.0, (1.0 - clampf(hab("forca"), 0.0, 1.0)) * 0.9 * _aperto())
				var base := (34.0 + 22.0 * cansa + 9.0 * tq) * float(e.get("peso", 1.0)) / (88.0 * (0.8 + 0.4 * hab("forca")))
				d.y = clampf(base - fh * 0.09 - fv * 0.035 + float(aip["fn"]), -1.0, 1.0)
			b = tm >= seg() + float(aip["ps"]) and not in_b
	return [a, b, d]


# ------------------------------------------------------------------ painel

## Embalo, posição estática e pirueta: serve às argolas e às paralelas.
static func painel_embalo(s: Routine, h: Hud, p: GymSwing) -> void:
	var e := p.e
	var cx := h.W * 0.5
	match p.st:
		"balanco":
			var c := Vector2(cx, h.H - 210)
			var ty := str(e["t"])
			s._dial(h, c, 78.0, rad_to_deg(p.th), p.cp)
			var prec := 1.0
			var act := ""
			var alvo := 1.0
			if ty == "emb":
				s._arc(h, c, 78.0, 180.0 - 15.0, 180.0 + 15.0, Hud.GOLD, 12)
				h.in_circle(c + Vector2(0, -112), "b", 20, Hud.GOLD, 46)
				act = "trava a parada em cima"
				if p.volta_n < int(e.get("voltas", 1)) - 1:
					act = "só depois de passar por cima uma vez"
				alvo = 1.0
			elif ty == "embf":
				var la := float(e["la"])
				for k: float in [-1.0, 1.0]:
					s._arc(h, c, 78.0, k * la - 15.0, k * la + 15.0, Hud.GOLD, 12)
				act = "trava a força quando o corpo parar no dourado"
				alvo = (1.0 - cos(deg_to_rad(la))) * 0.5
			else:
				var sg := float(e["sg"])
				var ac := float(e["ac"]) * sg
				prec = 1.0 if p.en() >= float(e["req"]) - 0.03 else 0.3
				s._arc(h, c, 78.0, ac - 28.0, ac + 28.0, Color(Hud.GOLD, prec), 12)
				var ad := deg_to_rad(ac)
				h.in_circle(c + Vector2(sin(ad), cos(ad)) * 112.0, "b", 20, Color(Hud.GOLD, prec), 46)
				act = "larga no dourado" if prec > 0.5 else "larga (falta embalo)"
				alvo = float(e["req"])
			var lim := Vector2(alvo - 0.05, minf(1.25, alvo + 0.14)) / 1.25 if ty != "said" and ty != "larg" else Vector2(alvo / 1.25, 1.0)
			h.bar(Rect2(c.x + 150, c.y - 70, 22, 140), clampf(p.en() / 1.25, 0.0, 1.0), Hud.TEAL, lim, Vector2(-1, -1), "EMBALO")
			h.hint("{a} fecha o corpo embaixo e abre em cima  ·  {b} %s" % act, h.H - 50, 23)
		"pir":
			s._hud_eq(h, p)
			var f := 1.25
			var tw := float(e["tw"])
			h.bar(Rect2(cx - 260, h.H - 156, 520, 22), p.pirg / tw / f, Hud.TEAL, Vector2((tw - 30.0) / tw / f, (tw + 30.0) / tw / f), Vector2((tw - 15.0) / tw / f, (tw + 15.0) / tw / f), "PIRUETA NA PARADA")
			h.hint("Segure {a} para girar e solte no dourado  ·  {left}{right} equilibra", h.H - 50, 24)
		"entra":
			h.text(Vector2(cx, h.H - 150), str(e["n"]).to_upper(), 30, Hud.GOLD, "destaque", 0, 6)
			h.hint("Prepare a força: {up}{down} seguram a altura, {left}{right} a simetria", h.H - 50, 24)
		"segura":
			_painel_pos(s, h, p)
		"perde":
			h.text(Vector2(cx, h.H - 150), "PERDEU A POSIÇÃO", 30, Hud.CORAL, "destaque", 0, 6)
		"queda":
			h.text(Vector2(cx, h.H - 150), "QUEDA: 1 PONTO A MENOS", 30, Hud.CORAL, "destaque", 0, 6)


static func _painel_pos(s: Routine, h: Hud, p: GymSwing) -> void:
	var cx := h.W * 0.5
	s._hud_eq(h, p, "SIMETRIA DOS BRAÇOS" if p.tipo != "parada" else "EQUILÍBRIO", 150.0)
	# relógio dos juízes
	var c := Vector2(cx, h.H - 262)
	var u := clampf(p.tm / p.seg(), 0.0, 1.0)
	h.draw_circle(c, 44, Color(Hud.NAVY, 0.85), true, -1, true)
	h.draw_arc(c, 36, -PI * 0.5, -PI * 0.5 + TAU, 48, Color(1, 1, 1, 0.18), 8, true)
	h.draw_arc(c, 36, -PI * 0.5, -PI * 0.5 + TAU * maxf(u, 0.001), 48, Hud.GOLD if u >= 1.0 else Hud.TEAL, 8, true)
	h.text(c, Sport.num(p.tm, 1), 30, Hud.GOLD if u >= 1.0 else Hud.WHITE, "numero")
	if p.tipo != "parada":
		# altura: dourado até 5 graus, verde até 15, branco até 30, fora disso meio ponto
		var x := cx + 270.0
		var y0 := h.H - 210.0
		var k := 110.0 / 45.0
		h.rect(Rect2(x - 20, y0 - 116, 40, 232), Color(Hud.NAVY, 0.85), 10)
		h.rect(Rect2(x - 12, y0 - 30 * k, 24, 60 * k), Color(1, 1, 1, 0.16), 4)
		h.rect(Rect2(x - 12, y0 - 15 * k, 24, 30 * k), Color(Hud.TEAL, 0.6), 4)
		h.rect(Rect2(x - 12, y0 - 5 * k, 24, 10 * k), Hud.GOLD, 3)
		var tr := sin(p.T * 47.0) * 5.0 * p.trem
		h.draw_circle(Vector2(x + tr, y0 - clampf(p.fh, -45.0, 45.0) * k), 13, Color.WHITE if absf(p.fh) < 15.0 else Hud.CORAL, true, -1, true)
		h.text(Vector2(x, y0 - 134), "ALTURA", 18, Hud.WHITE, "destaque", 0, 4)
	if u >= 1.0:
		h.hint("{b} para sair da posição: ficar mais só cansa", h.H - 50, 24)
	else:
		h.hint("{up}{down} seguram a altura  ·  {left}{right} dividem a força" if p.tipo != "parada" else "{left}{right} seguram a parada", h.H - 50, 24)
