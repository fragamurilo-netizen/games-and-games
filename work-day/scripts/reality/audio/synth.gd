extends RefCounted
## Oficina de som: osciladores por tabela, tambores, cordas, sopros, ruídos e a mesa de mixagem.
## Um objeto por tarefa (tem cache próprio), então pode rodar em várias threads ao mesmo tempo.
## Pista "circular" (loop): o que passa do fim volta para o começo, por isso o laço não estala.

const TN := 1024

var sr := 32000
var n := 0
var loop := false
var L := PackedFloat32Array()
var R := PackedFloat32Array()
var rng := RandomNumberGenerator.new()
var stop := {"v": false}      # compartilhado com quem abriu a tarefa: cancela no meio
var _tab := {}
var _cache := {}


func open(rate: int, secs: float, is_loop := false, semente := 1) -> void:
	sr = rate
	n = int(secs * rate)
	loop = is_loop
	rng.seed = semente
	L.resize(n)
	R.resize(n)
	L.fill(0.0)
	R.fill(0.0)


## Soma um som na pista. pan de -1 a 1.
func add(b: PackedFloat32Array, at: float, g := 1.0, pan := 0.0) -> void:
	if stop.v or n == 0:
		return
	var gl := g * minf(1.0, 1.0 - pan)
	var gr := g * minf(1.0, 1.0 + pan)
	var i := int(at * sr)
	var m := b.size()
	if loop:
		i = posmod(i, n)
	elif i < 0 or i >= n:
		return
	else:
		m = mini(m, n - i)
	var k := 0
	while k < m:
		var run := mini(m - k, n - i)
		for q in run:
			var s := b[k + q]
			L[i + q] += s * gl
			R[i + q] += s * gr
		k += run
		i = 0


func cached(key: String, make: Callable) -> PackedFloat32Array:
	if stop.v:
		return PackedFloat32Array()
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]


static func hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


# --- osciladores -----------------------------------------------------------

## Tabela de um ciclo com só os harmônicos que cabem abaixo da metade da taxa (sem chiado de aliasing).
func table(kind: String, f: float) -> PackedFloat32Array:
	var h := clampi(int(sr * 0.45 / maxf(f, 20.0)), 1, 64)
	h = 1 << int(floor(log(h) / log(2.0)))
	var key := kind + str(h)
	if _tab.has(key):
		return _tab[key]
	var t := PackedFloat32Array()
	t.resize(TN)
	var peak := 0.0001
	var amp := PackedFloat32Array()
	for k in range(1, h + 1):
		var a := 0.0
		match kind:
			"saw": a = 1.0 / k
			"sqr": a = 1.0 / k if k % 2 == 1 else 0.0
			"pulse": a = sin(PI * k * 0.22) / k
			"tri": a = (1.0 if (k / 2) % 2 == 0 else -1.0) / (k * k) if k % 2 == 1 else 0.0
			"reed": a = [1.0, 0.72, 0.85, 0.55, 0.5, 0.34, 0.3, 0.2][k - 1] if k <= 8 else 0.9 / k
			"org": a = {1: 1.0, 2: 0.7, 3: 0.35, 4: 0.4, 6: 0.18, 8: 0.2}.get(k, 0.0)
			"flute": a = {1: 1.0, 2: 0.28, 3: 0.1, 4: 0.04}.get(k, 0.0)
			"brass": a = (1.0 if k < 5 else 5.0 / k) * exp(-k * 0.13)
			"str": a = (1.0 / k) * (1.0 + 0.5 * sin(k * 1.9))
			"sin": a = 1.0 if k == 1 else 0.0
		amp.append(a)
	for i in TN:
		var s := 0.0
		for k in h:
			if amp[k] != 0.0:
				s += amp[k] * sin(TAU * i * (k + 1) / TN)
		t[i] = s
		peak = maxf(peak, absf(s))
	for i in TN:
		t[i] /= peak
	_tab[key] = t
	return t


## Nota sustentada. o: {kind, a, d, s, r, det (centésimos), voices, vib, cut0, cut1, ctau, bend}
func note(m: float, dur: float, o := {}) -> PackedFloat32Array:
	return cached("n%s|%.3f|%s" % [m, dur, o], func() -> PackedFloat32Array: return _note(m, dur, o))


func _note(m: float, dur: float, o: Dictionary) -> PackedFloat32Array:
	var f := hz(m)
	var a: float = o.get("a", 0.005)
	var d: float = o.get("d", 0.1)
	var su: float = o.get("s", 0.7)
	var r: float = o.get("r", 0.08)
	var tb := table(o.get("kind", "saw"), f)
	var len := int((dur + r) * sr)
	var out := PackedFloat32Array()
	out.resize(len)
	var nv: int = o.get("voices", 1)
	var det: float = o.get("det", 8.0)
	var vib: float = o.get("vib", 0.0)
	var bend: float = o.get("bend", 0.0)
	for v in nv:
		var c := 0.0 if nv == 1 else lerpf(-det, det, float(v) / (nv - 1))
		var base := f * pow(2.0, c / 1200.0) * TN / sr
		var ph := rng.randf() * TN if nv > 1 else 0.0
		var i := 0
		while i < len:
			var t := float(i) / sr
			var inc := base
			if vib > 0.0:
				inc *= 1.0 + vib * 0.006 * sin(TAU * 5.4 * t) * minf(1.0, t * 4.0)
			if bend != 0.0:
				inc *= pow(2.0, bend * exp(-t * 18.0) / 12.0)
			var e := mini(i + 64, len)
			while i < e:
				var q := int(ph)
				var x := tb[q]
				out[i] += x + (tb[(q + 1) & 1023] - x) * (ph - q)
				ph += inc
				if ph >= TN:
					ph -= TN
				i += 1
	var g := 1.0 / sqrt(nv)
	var c0: float = o.get("cut0", 0.0)
	var c1: float = o.get("cut1", c0)
	var ct: float = o.get("ctau", 0.15)
	var z1 := 0.0
	var z2 := 0.0
	var k := 1.0
	var hold := int(dur * sr)
	var lvl := 0.0
	for i in len:
		var t := float(i) / sr
		if t < a:
			lvl = t / a
		elif i < hold:
			lvl = su + (1.0 - su) * exp(-(t - a) / d)
		var en := lvl
		if i >= hold:
			en = lvl * (1.0 - float(i - hold) / (len - hold))
		if c0 > 0.0:
			if i & 31 == 0:
				k = 1.0 - exp(-TAU * (c1 + (c0 - c1) * exp(-t / ct)) / sr)
			z1 += (out[i] - z1) * k
			z2 += (z1 - z2) * k
			out[i] = z2 * en * g
		else:
			out[i] *= en * g
	return out


## Corda dedilhada (Karplus-Strong). bright 0..1; dur em segundos.
func pluck(m: float, dur: float, bright := 0.6, damp := 0.996) -> PackedFloat32Array:
	return cached("p%s|%.2f|%.2f|%.4f" % [m, dur, bright, damp], func() -> PackedFloat32Array:
		var per := sr / hz(m)
		var p := int(per - 0.5)
		var fr := per - 0.5 - p
		var buf := PackedFloat32Array()
		buf.resize(p + 1)
		var z := 0.0
		var z2 := 0.0
		var mean := 0.0
		for i in p + 1:       # palhetada: ruído amaciado duas vezes, sem aspereza no ataque
			z += (rng.randf_range(-1, 1) - z) * (0.15 + 0.75 * bright)
			z2 += (z - z2) * (0.2 + 0.7 * bright)
			buf[i] = z2
			mean += z2
		mean /= p + 1
		for i in p + 1:
			buf[i] -= mean
		var len := int(dur * sr)
		var out := PackedFloat32Array()
		out.resize(len)
		var w := 0
		var prev := 0.0
		var ap := 0.0
		var apx := 0.0
		var c := (1.0 - fr) / (1.0 + fr)
		var fade := int(0.03 * sr)
		for i in len:
			var x := buf[w]
			out[i] = x * (1.0 if i < len - fade else float(len - i) / fade)
			var y := (x + prev) * 0.5 * damp
			prev = x
			# passa-tudo afina a fração do período
			var q := c * (y - ap) + apx
			apx = y
			ap = q
			buf[w] = q
			w += 1
			if w >= p:
				w = 0
		return out)


## Sino, piano elétrico e marimba por modulação de frequência.
func fm(m: float, dur: float, ratio := 2.0, idx := 2.0, dec := 0.5, idec := 0.2, a := 0.002) -> PackedFloat32Array:
	return cached("f%s|%.2f|%s|%s|%s|%s" % [m, dur, ratio, idx, dec, idec], func() -> PackedFloat32Array:
		var w := TAU * hz(m) / sr
		var len := int(dur * sr)
		var out := PackedFloat32Array()
		out.resize(len)
		var e := 1.0
		var ie := idx
		var ke := exp(-1.0 / (dec * sr))
		var ki := exp(-1.0 / (idec * sr))
		var ai := maxi(1, int(a * sr))
		var fade := int(minf(0.03, dur * 0.3) * sr)
		for i in len:
			var g := e
			if i < ai: g *= float(i) / ai
			if i > len - fade: g *= float(len - i) / fade
			out[i] = sin(w * i + ie * sin(w * ratio * i)) * g
			e *= ke
			ie *= ki
		return out)


## Tambor: seno que cai de f0 para f1. click = ruído no ataque.
func drum(f0: float, f1: float, tau: float, dec: float, dur: float, drive := 1.0, click := 0.0) -> PackedFloat32Array:
	return cached("d%s|%s|%s|%s|%s|%s" % [f0, f1, tau, dec, drive, click], func() -> PackedFloat32Array:
		var len := int(dur * sr)
		var out := PackedFloat32Array()
		out.resize(len)
		var ph := 0.0
		var df := f0 - f1
		var kf := exp(-1.0 / (tau * sr))
		var e := 1.0
		var ke := exp(-1.0 / (dec * sr))
		var ck := click
		var kc := exp(-1.0 / (0.004 * sr))
		var fade := int(0.02 * sr)
		var at := int(0.0015 * sr)
		for i in len:
			ph += TAU * (f1 + df) / sr
			df *= kf
			var x := sin(ph) * e
			if drive > 1.0: x = tanh(x * drive) / tanh(drive)
			if ck > 0.0005:
				x += rng.randf_range(-ck, ck)
				ck *= kc
			if i < at: x *= float(i) / at
			if i > len - fade: x *= float(len - i) / fade
			out[i] = x
			e *= ke
		return out)


## Batida de ruído filtrado entre lo e hi (Hz): caixa, chimbal, palma, ganzá.
func hit(lo: float, hi: float, dec: float, dur: float, a := 0.0005, key := "") -> PackedFloat32Array:
	return cached("h%s|%s|%s|%s|%s" % [lo, hi, dec, dur, key], func() -> PackedFloat32Array:
		var len := int(dur * sr)
		var out := PackedFloat32Array()
		out.resize(len)
		var kh := 1.0 - exp(-TAU * minf(hi, sr * 0.45) / sr)
		var kl := 1.0 - exp(-TAU * lo / sr)
		var z := 0.0
		var y := 0.0
		var z2 := 0.0
		var e := 1.0
		var ke := exp(-1.0 / (dec * sr))
		var ai := maxi(1, int(a * sr))
		var fade := int(minf(0.01, dur * 0.3) * sr)
		var g := 1.5 / sqrt(maxf(0.05, kh))
		for i in len:
			z += (rng.randf_range(-1, 1) - z) * kh
			y += (z - y) * kl
			z2 += (z - y - z2) * kl
			var x := (z - y - z2 * 0.5) * e * g
			if i < ai: x *= float(i) / ai
			if i > len - fade: x *= float(len - i) / fade
			out[i] = x
			e *= ke
		return out)


## Tapete de ruído do tamanho da pista, contínuo no laço. mod: ondulação lenta (0..1), ciclos inteiros.
func bed(lo: float, hi: float, g: float, mod := 0.0, cycles := 3, wide := true) -> void:
	var w := PackedFloat32Array()
	w.resize(n)
	for i in n:
		w[i] = rng.randf_range(-1, 1)
	var kh := 1.0 - exp(-TAU * minf(hi, sr * 0.45) / sr)
	var kl := 1.0 - exp(-TAU * lo / sr)
	var z := 0.0
	var z2 := 0.0
	var y := 0.0
	var out := PackedFloat32Array()
	out.resize(n)
	var pre := mini(n, sr)
	for i in range(n - pre, n):      # aquece os filtros com o fim da pista: a emenda fica contínua
		z += (w[i] - z) * kh
		z2 += (z - z2) * kh
		y += (z2 - y) * kl
	var p2 := rng.randf() * TAU
	for i in n:
		z += (w[i] - z) * kh
		z2 += (z - z2) * kh
		y += (z2 - y) * kl
		var a := g
		if mod > 0.0:
			var q := TAU * i / n
			a *= 1.0 - mod * (0.5 + 0.3 * sin(q * cycles) + 0.2 * sin(q * (cycles * 2 + 1) + p2))
		out[i] = (z2 - y) * a
	if stop.v:
		return
	add(out, 0.0, 1.0, -0.75 if wide else 0.0)
	if wide:      # a mesma textura deslocada no tempo abre o estéreo
		add(out, 0.37 * n / sr if loop else 0.02, 1.0, 0.75)


# --- acabamento -------------------------------------------------------------

## Eco simples; circular quando é laço. t em segundos.
func echo(t: float, fb: float, g: float, cross := true) -> void:
	if stop.v:
		return
	var k := int(t * sr)
	var gg := g
	var sl := L.duplicate()
	var sr_ := R.duplicate()
	for rep in 3:
		var off := k * (rep + 1)
		var a := sr_ if cross and rep % 2 == 0 else sl
		var b := sl if cross and rep % 2 == 0 else sr_
		var i0 := 0 if loop else off
		for i in range(i0, n):
			var j := i - off
			if j < 0:
				j += n
			L[i] += a[j] * gg
			R[i] += b[j] * gg
		gg *= fb


## Reverberação curta de Schroeder (aplicada fora de laço ou com volta aquecida).
func room(size := 0.8, g := 0.25) -> void:
	if stop.v:
		return
	var combs := [0.0297, 0.0371, 0.0411, 0.0437]
	for ch in 2:
		var src := L if ch == 0 else R
		var wet := PackedFloat32Array()
		wet.resize(n)
		for c: float in combs:
			var dl := int((c * size + 0.0007 * ch) * sr)
			var buf := PackedFloat32Array()
			buf.resize(dl)
			var w := 0
			var lp := 0.0
			var fb := 0.80
			if loop:
				for i in range(maxi(0, n - sr), n):
					lp += (buf[w] - lp) * 0.6
					buf[w] = src[i] + lp * fb
					w += 1
					if w == dl: w = 0
			for i in n:
				var y := buf[w]
				lp += (y - lp) * 0.6
				buf[w] = src[i] + lp * fb
				wet[i] += y
				w += 1
				if w == dl: w = 0
		for i in n:
			src[i] += wet[i] * g * 0.25
		if ch == 0:
			L = src
		else:
			R = src


## Equilíbrio de graves e agudos da mixagem: lo e hi multiplicam abaixo de 170 Hz e acima de 1,8 kHz.
func tone(lo: float, hi: float) -> void:
	if stop.v:
		return
	var k1 := 1.0 - exp(-TAU * 170.0 / sr)
	var k2 := 1.0 - exp(-TAU * 1800.0 / sr)
	for ch in 2:
		var x := L if ch == 0 else R
		var a := 0.0
		var b := 0.0
		if loop:
			for i in range(maxi(0, n - sr / 4), n):
				a += (x[i] - a) * k1
				b += (x[i] - b) * k2
		for i in n:
			var v := x[i]
			a += (v - a) * k1
			b += (v - b) * k2
			x[i] = v + a * (lo - 1.0) + (v - b) * (hi - 1.0)
		if ch == 0:
			L = x
		else:
			R = x


func fade(a: float, r: float) -> void:
	var ai := int(a * sr)
	var ri := int(r * sr)
	for i in mini(ai, n):
		var g := float(i) / ai
		L[i] *= g
		R[i] *= g
	for i in mini(ri, n):
		var g := float(i) / ri
		L[n - 1 - i] *= g
		R[n - 1 - i] *= g


## Fecha a pista: tira a componente contínua, normaliza com limite macio e devolve o áudio pronto.
func bake(peak := 0.85, stereo := true) -> AudioStreamWAV:
	return to_wav(finish(peak, stereo), sr, stereo, loop)


func finish(peak := 0.85, stereo := true) -> PackedByteArray:
	var out := PackedByteArray()
	if stop.v or n == 0:
		return out
	var ml := 0.0
	var mr := 0.0
	for i in n:
		ml += L[i]
		mr += R[i]
	ml /= n
	mr /= n
	# volume pela energia, com teto: evita que um pico isolado deixe a música baixa
	var pk := 0.0001
	var en := 0.0
	for i in n:
		var a := maxf(absf(L[i] - ml), absf(R[i] - mr))
		en += a * a
		if a > pk: pk = a
	var rms := sqrt(en / n) + 0.00001
	var g := peak / pk
	if loop:
		g = minf(maxf(g, 0.24 / rms * peak), g * 2.2)
	out.resize(n * (4 if stereo else 2))
	var fd := 0 if loop else mini(n / 4, int(0.004 * sr))
	for i in n:
		var a := (L[i] - ml) * g
		var b := (R[i] - mr) * g
		if fd > 0 and i >= n - fd:
			var q := float(n - 1 - i) / fd
			a *= q
			b *= q
		elif fd > 0 and i < 32:
			a *= i / 32.0
			b *= i / 32.0
		if stereo:
			out.encode_s16(i * 4, int(_soft(a, peak) * 32767.0))
			out.encode_s16(i * 4 + 2, int(_soft(b, peak) * 32767.0))
		else:
			out.encode_s16(i * 2, int(_soft((a + b) * 0.5, peak) * 32767.0))
	return out


static func _soft(x: float, lim: float) -> float:
	var a := absf(x)
	var knee := lim * 0.7
	if a <= knee:
		return x
	return signf(x) * (knee + (lim - knee) * tanh((a - knee) / (lim - knee)))


static func to_wav(data: PackedByteArray, rate: int, stereo: bool, is_loop: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = stereo
	w.data = data
	if is_loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = data.size() / (4 if stereo else 2)
	return w
