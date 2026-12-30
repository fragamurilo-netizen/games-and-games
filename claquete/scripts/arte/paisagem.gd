class_name Paisagem
extends RefCounted
## Paisagens de cinema pintadas ponto a ponto: céu com nuvens em perspectiva, serra com neve e neblina, mar com o rastro do sol,
## dunas, mata fechada, cidade acesa, rua molhada, nebulosa, fogo e fumaça. Tudo nasce da paleta da capa e de uma semente.
## Trabalha em pontos flutuantes (o claro pode passar de 1) numa folha pequena; o desenho amplia e o fundo fica com cara de lente aberta.

const NOMES := {"filme_ceu": "Céu de cinema", "filme_tempestade": "Tempestade", "filme_mar": "Mar ao entardecer", "filme_montanhas": "Serra na neblina", "filme_neve": "Picos nevados", "filme_deserto": "Dunas", "filme_floresta": "Mata na bruma", "filme_campo": "Campo dourado",
	"filme_cidade": "Metrópole acesa", "filme_rua": "Rua molhada", "filme_espaco": "Nebulosa e planeta", "filme_fogo": "Parede de fogo", "filme_fumaca": "Estúdio com fumaça", "filme_persiana": "Sombra da persiana", "filme_palco": "Holofotes", "filme_castelo": "Castelo ao luar",
	"filme_trincheira": "Campo de batalha", "filme_sertao": "Sertão em brasa", "filme_lago": "Lago parado", "filme_ruinas": "Cidade em ruínas"}

## Paisagem equivalente a cada cenário desenhado, para o gerador trocar um pelo outro.
const DE := {"cidade": ["filme_cidade", "filme_rua"], "rua": ["filme_rua", "filme_persiana"], "morro": ["filme_ceu", "filme_cidade"], "chuva": ["filme_rua", "filme_tempestade"], "janela": ["filme_persiana"], "palco": ["filme_palco"], "arena": ["filme_palco"], "grade": ["filme_cidade", "filme_rua"], "nave": ["filme_espaco"],
	"montanhas": ["filme_montanhas", "filme_neve"], "mar": ["filme_mar", "filme_tempestade"], "praia": ["filme_mar"], "floresta": ["filme_floresta", "filme_lago"], "deserto": ["filme_deserto"], "sertao": ["filme_sertao", "filme_deserto"], "neve": ["filme_neve"], "campo": ["filme_campo", "filme_ceu"], "estrada": ["filme_ceu", "filme_deserto", "filme_campo"],
	"castelo": ["filme_castelo", "filme_montanhas"], "templo": ["filme_montanhas", "filme_lago"], "casa": ["filme_floresta", "filme_castelo", "filme_tempestade"], "espaco": ["filme_espaco"], "fogo": ["filme_fogo"], "trincheira": ["filme_trincheira", "filme_ruinas"]}
const DE_GENERO := {"acao": ["filme_fogo", "filme_cidade", "filme_rua", "filme_tempestade"], "aventura": ["filme_ceu", "filme_montanhas", "filme_deserto", "filme_mar"], "comedia": ["filme_ceu", "filme_campo", "filme_fumaca"], "drama": ["filme_mar", "filme_fumaca", "filme_campo", "filme_lago", "filme_ceu"],
	"romance": ["filme_mar", "filme_campo", "filme_ceu", "filme_lago"], "suspense": ["filme_rua", "filme_persiana", "filme_floresta", "filme_fumaca", "filme_tempestade"], "terror": ["filme_floresta", "filme_castelo", "filme_fumaca", "filme_tempestade", "filme_lago"], "ficcao": ["filme_espaco", "filme_cidade", "filme_deserto", "filme_ruinas"],
	"fantasia": ["filme_castelo", "filme_montanhas", "filme_neve", "filme_lago"], "musical": ["filme_palco", "filme_cidade"], "policial": ["filme_rua", "filme_persiana", "filme_cidade"], "historico": ["filme_montanhas", "filme_trincheira", "filme_campo", "filme_castelo"]}

static var _r := {}
static var _trava := Mutex.new()

var w := 0
var h := 0
var hor := 0                     ## linha do horizonte, em pontos
var b := PackedFloat32Array()    ## vermelho, verde e azul de cada ponto
var rng := RandomNumberGenerator.new()
var n0: PackedByteArray
var n1: PackedByteArray
var alto: Color                  ## topo do céu
var meio: Color
var baixo: Color                 ## céu junto ao horizonte
var luz: Color                   ## cor do sol ou da lua
var breu: Color
var sol := Vector2(0.5, 0.5)     ## na folha, de 0 a 1
var lado := 1.0


## Azulejos de ruído de 256 por 256, sem emenda. tipo 0: nuvem; 1: crista de serra.
static func ruido(tipo: int, k: int) -> PackedByteArray:
	var ch := tipo * 10 + k
	_trava.lock()
	if not _r.has(ch):
		var f := FastNoiseLite.new()
		f.seed = 71 + ch * 13
		f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH if tipo == 0 else FastNoiseLite.TYPE_PERLIN
		f.frequency = 0.016 if tipo == 0 else 0.014
		f.fractal_type = FastNoiseLite.FRACTAL_FBM if tipo == 0 else FastNoiseLite.FRACTAL_RIDGED
		f.fractal_octaves = 5
		if tipo == 0:
			f.domain_warp_enabled = true
			f.domain_warp_amplitude = 18.0
			f.domain_warp_frequency = 0.02
		var im := f.get_seamless_image(256, 256)
		im.convert(Image.FORMAT_L8)
		_r[ch] = im.get_data()
	var d: PackedByteArray = _r[ch]
	_trava.unlock()
	return d


static func _b(n: PackedByteArray, u: float, v: float) -> float:
	var x := floori(u)
	var y := floori(v)
	u -= x
	v -= y
	var a := (y & 255) << 8
	var c := ((y + 1) & 255) << 8
	x &= 255
	var x2 := (x + 1) & 255
	return ((n[a | x] * (1.0 - u) + n[a | x2] * u) * (1.0 - v) + (n[c | x] * (1.0 - u) + n[c | x2] * u) * v) / 255.0


static func tem(nome: String) -> bool:
	return NOMES.has(nome)


## Desenha a paisagem na folha de 2 por 3. hz: horizonte na folha. px: largura da pintura.
static func desenha(s: Svg, nome: String, c: Array, semente: int, hz := 1.9, px := 300) -> void:
	var p := Paisagem.new()
	var im := p.pinta(nome, c, semente, hz, px)
	s.pintura(im, Rect2(0, 0, 2, 3))
	p._silhuetas(s, nome, c, hz)


func pinta(nome: String, c: Array, semente: int, hz: float, px: int) -> Image:
	w = clampi(px, 80, 760)
	h = int(w * 1.5)
	hor = clampi(int(hz / 3.0 * h), int(h * 0.2), int(h * 0.85))
	rng.seed = semente
	n0 = ruido(0, rng.randi() % 3)
	n1 = ruido(1, rng.randi() % 3)
	b.resize(w * h * 3)
	lado = 1.0 if rng.randf() < 0.5 else -1.0
	_cores(c)
	sol = Vector2(0.5 + 0.2 * lado * rng.randf(), hz / 3.0 - rng.randf_range(0.02, 0.1))
	match nome.trim_prefix("filme_"):
		"ceu":
			_ceu(0.42, 0.95)
			_relva(0.5)
		"tempestade":
			luz = luz.lerp(Color("cfe0ff"), 0.5)
			alto = alto.darkened(0.3)
			sol.y -= 0.14
			_ceu(0.24, 1.3, 0.65)
			_raio()
			_mar(1.6)
		"mar":
			_ceu(0.5, 0.7)
			_mar(1.0)
		"lago":
			_ceu(0.55, 0.6)
			_serra(hor + 2, 0.12, 0.55, false)
			_serra(hor + 2, 0.05, 0.25, false)
			_mar(0.22)
		"montanhas", "neve", "castelo":
			var nv := nome == "filme_neve"
			if nome == "filme_castelo":
				sol = Vector2(0.5 - 0.17 * lado, hz / 3.0 - 0.3)
				luz = luz.lerp(Color("e8eeff"), 0.4)
				alto = alto.darkened(0.25)
				_ceu(0.46, 1.0)
				_astro(0.1)
			else:
				_ceu(0.44, 0.9)
			_serra(hor, 0.3 if nv else 0.2, 0.62, nv or rng.randf() < 0.4)
			_serra(hor + int(h * 0.05), 0.2 if nv else 0.15, 0.4, nv)
			_serra(hor + int(h * 0.13), 0.12, 0.2, false)
			_bruma(hor + int(h * 0.02), 0.09, 0.55)
			_pinhal(hor + int(h * 0.15), 0.07, 0.12, 46)
			_pinhal(hor + int(h * 0.27), 0.12, 0.0, 26)
		"deserto", "sertao":
			_ceu(0.62 if nome == "filme_deserto" else 0.5, 0.6)
			_astro(0.05)
			if rng.randf() < 0.5 or nome == "filme_sertao": _serra(hor + 1, 0.05, 0.6, false)
			_dunas(4 if nome == "filme_deserto" else 2)
		"floresta": _mata()
		"campo":
			_ceu(0.5, 0.75)
			_astro(0.045)
			_serra(hor + 1, 0.05, 0.6, false)
			_relva(1.0)
		"cidade":
			sol.y = hz / 3.0 - 0.02
			_ceu(0.5, 0.8)
			_predios(hor, 0.2, 0.62, 0.11)
			_predios(hor + int(h * 0.02), 0.3, 0.36, 0.085)
			_predios(hor + int(h * 0.05), 0.36, 0.12, 0.13)
			_espelho(hor + int(h * 0.05), 0.5)
		"ruinas":
			sol.y = hz / 3.0 - 0.06
			_ceu(0.3, 1.1)
			_predios(hor, 0.2, 0.6, 0.12, true)
			_predios(hor + int(h * 0.03), 0.3, 0.35, 0.1, true)
			_predios(hor + int(h * 0.08), 0.36, 0.1, 0.16, true)
			_bruma(hor + int(h * 0.02), 0.14, 0.6)
			_entulho(hor + int(h * 0.05))
		"rua": _rua()
		"espaco": _espaco()
		"fogo": _fogo()
		"fumaca": _fumaca()
		"persiana": _persiana()
		"palco": _palco()
		"trincheira":
			sol.y = hz / 3.0 - 0.03
			_ceu(0.22, 1.2, 0.8)
			_fumo()
			_serra(hor + 2, 0.03, 0.5, false)
			_entulho(hor)
	var im := Image.create_from_data(w, h, false, Image.FORMAT_RGBF, b.to_byte_array())
	if nome == "filme_rua":   # a rua fica fora de foco, como atrás de quem posa
		im.shrink_x2()
		im.resize(w, h, Image.INTERPOLATE_CUBIC)
	im.convert(Image.FORMAT_RGBA8)
	return im


## Do cartaz para o mundo: tons da paleta com menos tinta e na ordem de claridade que o ar pede.
func _cores(c: Array) -> void:
	var q := c.duplicate()
	q.sort_custom(func(x, y): return x.get_luminance() < y.get_luminance())
	breu = q[0]
	breu = breu.lerp(Color(breu.v, breu.v, breu.v), 0.25)
	if breu.get_luminance() > 0.12: breu = breu.darkened(0.65)
	var m: Color = c[1]
	alto = breu.lerp(m, 0.42)
	meio = m.lerp(Color(m.v, m.v, m.v) * 0.8, 0.3)
	baixo = (c[2] as Color).lerp(c[3], 0.42)
	luz = (c[2] as Color).lerp(c[3], 0.16).lerp(Color.WHITE, 0.25)
	if baixo.get_luminance() < meio.get_luminance() + 0.12: baixo = baixo.lerp(Color(1, 0.96, 0.9), 0.4)


func _poe(i: int, q: Color) -> void:
	b[i] = q.r
	b[i + 1] = q.g
	b[i + 2] = q.b


## Nuvens num teto visto de baixo: quanto mais perto do horizonte, mais longe e mais achatadas. cobre: menor é mais nublado.
func _ceu(cobre: float, drama: float, escura := 0.35) -> void:
	var fim := mini(hor + 2, h)
	var su := rng.randf() * 256.0
	var sv := rng.randf() * 256.0
	var asp := float(h) / w
	var cesc := breu.lerp(meio, 0.5 * (1.0 - escura))
	var ccla := luz.lerp(baixo, 0.35)
	for y in fim:
		var t := float(y) / hor
		var d := 1.0 / (1.12 - minf(t, 1.0))
		var v := d * 34.0 + sv
		var base := alto.lerp(meio, smoothstep(0.0, 0.62, t)).lerp(baixo, smoothstep(0.45, 1.03, t))
		var longe := smoothstep(0.86, 1.0, t)
		for x in w:
			var fx := (x + 0.5) / w
			var u := (fx - 0.5) * d * 62.0 + su
			var dn := _b(n0, u, v) * 0.62 + _b(n0, u * 2.7 + 40.0, v * 2.7) * 0.26 + _b(n0, u * 7.3, v * 7.3 + 90.0) * 0.12
			var ds := Vector2(fx - sol.x, (float(y) / h - sol.y) * asp)
			var dist := ds.length()
			var g := exp(-dist * 5.2) * 0.75 + exp(-dist * 1.9) * 0.24
			var q := base + luz * g * 0.7
			var cl := smoothstep(cobre, cobre + 0.24, dn) * (1.0 - longe * 0.75)
			if cl > 0.004:
				var o := ds / maxf(dist, 0.001) * 3.2
				var dn2 := _b(n0, u - o.x, v - o.y) * 0.62 + _b(n0, (u - o.x) * 2.7 + 40.0, (v - o.y) * 2.7) * 0.26 + 0.06
				var lit := clampf(0.42 + (dn - dn2) * 3.4 * drama + g * 0.5 - (dn - cobre) * 0.55, 0.0, 1.0)
				var nuv := cesc.lerp(ccla, lit) + luz * g * lit * 0.55
				q = q.lerp(nuv, cl * 0.92)
			_poe((y * w + x) * 3, q)


## Disco do sol ou da lua, com halo.
func _astro(raio: float) -> void:
	var o := Vector2(sol.x * w, sol.y * h)
	var r := raio * w
	for y in range(maxi(0, int(o.y - r * 5)), mini(hor, int(o.y + r * 5))):
		for x in range(maxi(0, int(o.x - r * 5)), mini(w, int(o.x + r * 5))):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(o) / r
			var a := (1.0 - smoothstep(0.93, 1.05, d)) * 0.95
			var i := (y * w + x) * 3
			var mancha := 1.0 - 0.16 * _b(n0, x * 60.0 / r * 0.1, y * 60.0 / r * 0.1) if raio > 0.08 else 1.0
			var q := luz * (1.12 * mancha)
			var hl := exp(-d * 0.9) * 0.35
			b[i] = lerpf(b[i] + luz.r * hl, q.r, a)
			b[i + 1] = lerpf(b[i + 1] + luz.g * hl, q.g, a)
			b[i + 2] = lerpf(b[i + 2] + luz.b * hl, q.b, a)


func _raio() -> void:
	var p := Vector2(w * (0.5 - 0.28 * lado), h * 0.04)
	var gal := []
	var pts := PackedVector2Array([p])
	while p.y < hor:
		p += Vector2(rng.randfn(0.0, w * 0.022), h * rng.randf_range(0.008, 0.024))
		pts.append(p)
		if rng.randf() < 0.13: gal.append([p, signf(rng.randf() - 0.5)])
	_risca(pts, 1.0)
	for g in gal:
		var q: Vector2 = g[0]
		var v := PackedVector2Array([q])
		for k in rng.randi_range(4, 11):
			q += Vector2(g[1] * w * rng.randf_range(0.004, 0.03), h * rng.randf_range(0.004, 0.018))
			v.append(q)
		_risca(v, 0.45)


func _risca(pts: PackedVector2Array, f: float) -> void:
	var brilho := Color(0.86, 0.92, 1.0)
	var al := int(w * 0.05)
	for k in pts.size() - 1:
		var a := pts[k]
		var c := pts[k + 1]
		for y in range(maxi(int(a.y), 0), mini(int(c.y) + 1, h)):
			var x0 := lerpf(a.x, c.x, clampf((y - a.y) / maxf(c.y - a.y, 0.01), 0, 1))
			for x in range(maxi(int(x0) - al, 0), mini(int(x0) + al, w)):
				var d := absf(x + 0.5 - x0) / w * 300.0
				var q := (1.1 * exp(-d * d * 0.8) + 0.2 * exp(-d * 0.22)) * f
				var i := (y * w + x) * 3
				b[i] += brilho.r * q
				b[i + 1] += brilho.g * q
				b[i + 2] += brilho.b * q


## Camada de serra: crista de ruído, encostas acesas pelo sol e pé perdido na neblina. ar: quanto o ar cobre a rocha.
func _serra(pe: int, alt: float, ar: float, neve: bool) -> void:
	var o := rng.randf() * 200.0
	var topo := PackedFloat32Array()
	var esc := 86.0 / w * lerpf(1.35, 0.8, ar)
	for x in w:
		var u := x * esc + o
		var q := _b(n1, u * 0.5, o) * 0.6 + _b(n1, u * 1.4, o + 60.0) * 0.27 + _b(n1, u * 4.0, o + 20.0) * 0.13
		topo.append(pe - alt * h * clampf(q * 1.5 - 0.12, 0.06, 1.25))
	var dl := signf(sol.x - 0.5) if absf(sol.x - 0.5) > 0.04 else lado
	var rocha := breu.lerp(meio, 0.18)
	var acesa := meio.lerp(luz, 0.4)
	var ceu := baixo.lerp(meio, 0.35)
	var branco := luz.lerp(Color(0.95, 0.97, 1.0), 0.5)
	var bsom := meio.lerp(Color(0.5, 0.6, 0.8), 0.35).lerp(breu, 0.15)
	for x in w:
		var y0 := maxi(int(topo[x]), 0)
		for y in range(y0, mini(pe, h)):
			var k := (y - topo[x]) / (alt * h)
			var u := x * esc * 1.7 + o + (y - topo[x]) * esc * 0.75 * dl
			var v := y * esc * 1.25
			var e := _b(n1, u, v) * 0.6 + _b(n1, u * 2.6, v * 2.6) * 0.4
			var e2 := _b(n1, u + 1.7 * dl, v - 1.0) * 0.6 + _b(n1, (u + 1.7 * dl) * 2.6, (v - 1.0) * 2.6) * 0.4
			var l := clampf(0.4 + (e - e2) * 4.5, 0.0, 1.0)
			var q := rocha.lerp(acesa, l * 0.75)
			if neve:
				var s := smoothstep(0.62, 0.4, k + (0.5 - e) * 0.9)
				q = q.lerp(bsom.lerp(branco, smoothstep(0.25, 0.7, l)), s)
			q = q.lerp(ceu, clampf(ar + smoothstep(0.35, 1.05, k) * (0.85 - ar * 0.5), 0.0, 0.96))
			var i := (y * w + x) * 3
			if y == y0:
				var a := 1.0 - (topo[x] - y0)
				q = Color(b[i], b[i + 1], b[i + 2]).lerp(q, a)
			_poe(i, q)
	# do pé para baixo o ar segue até a próxima camada
	for y in range(mini(pe, h), h):
		var q := ceu.lerp(breu, smoothstep(float(pe), h * 1.0, y) * 0.8)
		for x in w: _poe((y * w + x) * 3, q)


func _bruma(y0: int, alt: float, forca: float) -> void:
	var o := rng.randf() * 256.0
	var cor := baixo.lerp(luz, 0.25)
	for y in range(maxi(0, int(y0 - alt * h)), mini(h, int(y0 + alt * h * 1.6))):
		var k := 1.0 - absf(y - y0) / (alt * h * (1.0 if y < y0 else 1.6))
		for x in w:
			var a := clampf(k * 1.5 * _b(n0, x * 90.0 / w + o, y * 300.0 / w), 0.0, 1.0) * forca
			var i := (y * w + x) * 3
			b[i] = lerpf(b[i], cor.r, a)
			b[i + 1] = lerpf(b[i + 1], cor.g, a)
			b[i + 2] = lerpf(b[i + 2], cor.b, a)


## Pinheiros em fila, cada um com os andares de galho. ar: neblina na frente deles.
func _pinhal(pe: int, alt: float, ar: float, n: int) -> void:
	var cor := breu.darkened(0.35).lerp(baixo, ar)
	for y in range(mini(pe, h), h):
		var q := cor.lerp(breu.darkened(0.6), smoothstep(pe, h, y))
		for x in w: _poe((y * w + x) * 3, q)
	for k in n + 6:
		_pinheiro((k - 2 + rng.randf_range(-0.6, 0.6)) / n * w, pe + rng.randf_range(0.0, 0.03) * h, alt * h * rng.randf_range(0.5, 1.15), cor)


func _pinheiro(x0: float, pe: float, al: float, cor: Color) -> void:
	var tp := pe - al
	var fase := rng.randf() * 9.0
	var andar := maxf(al / 13.0, 2.0)
	for y in range(maxi(int(tp), 0), mini(int(pe) + 1, h)):
		var t := (y - tp) / al
		var g := fposmod((y - tp) / andar, 1.0)
		var lg := al * (0.02 + 0.2 * t) * (0.45 + 0.65 * g)
		var e := lg * (0.75 + 0.5 * _b(n0, y * 9.1 + fase * 30.0, fase * 50.0))
		var d := lg * (0.75 + 0.5 * _b(n0, y * 9.1 + fase * 30.0, fase * 50.0 + 99.0))
		var a := x0 - e
		var c := x0 + d
		for x in range(maxi(int(a), 0), mini(int(c) + 1, w)):
			var al2 := clampf(minf(x + 1.0 - a, c - x), 0.0, 1.0)
			var i := (y * w + x) * 3
			b[i] = lerpf(b[i], cor.r, al2)
			b[i + 1] = lerpf(b[i + 1], cor.g, al2)
			b[i + 2] = lerpf(b[i + 2], cor.b, al2)


## Água do horizonte para baixo: reflexo do que já está pintado, ondas em perspectiva e o rastro da luz. bravo: tamanho da onda.
func _mar(bravo: float) -> void:
	var fundo := breu.lerp(meio, 0.28)
	var ou := rng.randf() * 256.0
	for y in range(hor, h):
		var p := float(y - hor + 1) / (h - hor)
		var d := 1.0 / (p + 0.018)
		var v := d * 24.0 * (1.0 if bravo > 0.5 else 0.6)
		var abre_ := 0.03 + 0.3 * p
		var esp := maxi(hor - 1 - int((y - hor) * (0.72 if bravo > 0.5 else 1.0)), 0)
		for x in w:
			var fx := (x + 0.5) / w
			var u := (fx - 0.5) * d * 26.0 + ou
			var o := _b(n0, u, v * 2.0) * 0.6 + _b(n0, u * 2.3, v * 5.0) * 0.4
			var o2 := _b(n0, u, v * 2.0 + 1.6) * 0.6 + _b(n0, u * 2.3, v * 5.0 + 1.6) * 0.4
			var inc := (o - o2) * 3.2
			var xr := clampi(x + int(inc * bravo * w * 0.05), 0, w - 1)
			var yr := clampi(esp + int(inc * bravo * h * 0.05), 0, hor - 1)
			var j := (yr * w + xr) * 3
			var fres := clampf(0.86 - p * 0.55 + inc * 0.5 * minf(bravo, 1.0), 0.05, 0.95)
			var q := fundo.lerp(Color(b[j], b[j + 1], b[j + 2]), fres)
			var ra := (fx - sol.x) / abre_
			var bri := exp(-ra * ra) * smoothstep(0.02, 0.5, inc + 0.2 - p * 0.12) * (1.0 - p * 0.55)
			q += luz * bri * (0.95 if bravo > 0.5 else 0.35)
			if bravo > 1.2: q = q.lerp(luz * 0.85, smoothstep(0.62, 0.8, o) * 0.5 * p)
			_poe((y * w + x) * 3, q)


func _dunas(n: int) -> void:
	var dl := signf(sol.x - 0.5) if absf(sol.x - 0.5) > 0.04 else lado
	var claro := baixo.lerp(luz, 0.4)
	var esc := breu.lerp(meio, 0.35)
	for y in range(hor, h):
		for x in w: _poe((y * w + x) * 3, baixo.lerp(meio, 0.35))
	for k in n:
		var z := float(k) / maxf(n - 1, 1)
		var y0 := hor + (h - hor) * z * 0.5
		var am := h * lerpf(0.022, 0.09, z)
		var o := rng.randf() * 200.0
		var f := lerpf(3.2, 1.1, z)
		var ar := lerpf(0.6, 0.0, z)
		var topo := PackedFloat32Array()
		for x in w + 2:
			var q := fposmod(float(x) / w * f + o, 1.0)
			# subida longa e queda curta: o perfil da duna empurrada pelo vento
			var s := q / 0.68 if q < 0.68 else (1.0 - q) / 0.32
			topo.append(y0 - am * (s * s * (3.0 - 2.0 * s)) - am * 0.7 * sin(float(x) / w * f * 1.7 + o))
		for x in w:
			var q := fposmod(float(x) / w * f + o, 1.0)
			var inc := topo[x] - topo[x + 1]    # maior que zero: sobe para a direita
			for y in range(maxi(int(topo[x]), 0), h):
				var t := (y - topo[x]) / (h * lerpf(0.07, 0.34, z))
				# a crista desce serpenteando e separa o lado aceso do lado na sombra
				var cr := 0.68 + 0.1 * sin(t * 4.0 + o) * minf(t, 1.0) + t * 0.1
				var face := smoothstep(cr - 0.012 - t * 0.05, cr + 0.012 + t * 0.05, q)
				var l := lerpf(0.86, 0.12, face) if dl < 0 else lerpf(0.24, 0.95, face)
				l = lerpf(l, 0.42, clampf(t * 0.6, 0.0, 0.75)) + clampf(inc * 0.02, -0.1, 0.1)
				var on := sin((y + 4.0 * _b(n0, x * 70.0 / w + o, y * 70.0 / w)) * lerpf(2.6, 0.9, z) * 300.0 / w)
				l += on * 0.045 * z + (_b(n0, x * 3.1, y * 3.1) - 0.5) * 0.09
				var c := esc.lerp(claro, clampf(l, 0.0, 1.0)).lerp(baixo, ar)
				var i := (y * w + x) * 3
				if y == int(topo[x]): c = Color(b[i], b[i + 1], b[i + 2]).lerp(c, 1.0 - (topo[x] - y))
				_poe(i, c)


func _relva(claro: float) -> void:
	var a := breu.lerp(meio, 0.3)
	var c := baixo.lerp(meio, 0.3)
	for y in range(hor, h):
		var p := float(y - hor) / (h - hor)
		var d := 1.0 / (p + 0.05)
		for x in w:
			var fx := (x + 0.5) / w
			var u := (fx - 0.5) * d * 60.0
			var o := _b(n0, u, d * 30.0) * 0.55 + _b(n0, u * 6.0, d * 40.0) * 0.45
			var q := a.lerp(c, clampf((o - 0.25) * 1.3 * claro * (1.0 - p * 0.75), 0.0, 1.0))
			var g := exp(-absf(fx - sol.x) * 3.0) * (1.0 - p)
			q = (q + luz * g * 0.35 * claro).lerp(baixo, exp(-p * 22.0) * 0.7)
			_poe((y * w + x) * 3, q)


## Mata: troncos em camadas, cada uma mais perdida na bruma, com a luz vindo do fundo.
func _mata() -> void:
	var foco := Vector2(0.5 + 0.1 * lado, hor / float(h) - 0.12)
	var claro := baixo.lerp(luz, 0.35)
	for y in h:
		for x in w:
			var ds := Vector2((x + 0.5) / w - foco.x, (float(y) / h - foco.y) * 1.25)
			var g := exp(-ds.length() * 2.7)
			_poe((y * w + x) * 3, breu.lerp(meio, 0.45).lerp(claro, g * (0.75 + 0.4 * _b(n0, x * 80.0 / w, y * 80.0 / w))))
	for k in 5:
		var z := k / 4.0
		var pe := hor + (h - hor) * (0.02 + 0.5 * z * z)
		var cor := breu.darkened(0.4).lerp(meio.lerp(claro, 0.35), lerpf(0.66, 0.0, z))
		var n := int(lerpf(30, 5, z))
		if k < 3: _pinhal_solto(pe, lerpf(0.34, 0.62, z), cor, n)
		else:
			for j in n + 1: _tronco((j + rng.randf_range(0.1, 0.9)) / n * w, pe + rng.randf_range(0, 0.06) * h, w * lerpf(0.012, 0.045, z) * rng.randf_range(0.6, 1.3), cor)
		# chão da camada
		for y in range(int(pe), h):
			var a := smoothstep(pe - 1.0, pe + h * 0.05, y + 6.0 * _b(n0, y * 3.0, k * 40.0))
			for x in w:
				var i := (y * w + x) * 3
				var a2 := a * (0.8 + 0.2 * _b(n0, x * 200.0 / w, y * 200.0 / w))
				b[i] = lerpf(b[i], cor.r, a2)
				b[i + 1] = lerpf(b[i + 1], cor.g, a2)
				b[i + 2] = lerpf(b[i + 2], cor.b, a2)
		if k < 4: _bruma(int(pe), 0.1, 0.5 - 0.09 * k)
	# réstias que descem entre as copas
	for y in h:
		for x in w:
			var ds := Vector2((x + 0.5) / w - foco.x, float(y) / h - foco.y + 0.42)
			var an := ds.angle()
			var f := smoothstep(0.55, 0.85, _b(n0, an * 60.0 + 256.0, 10.0)) * exp(-ds.length() * 1.6) * smoothstep(0.05, 0.3, ds.length())
			var i := (y * w + x) * 3
			b[i] += claro.r * f * 0.3
			b[i + 1] += claro.g * f * 0.3
			b[i + 2] += claro.b * f * 0.3


func _pinhal_solto(pe: float, alt: float, cor: Color, n: int) -> void:
	for k in n + 4: _pinheiro((k - 1.5 + rng.randf_range(-0.5, 0.5)) / n * w, pe + rng.randf_range(0.0, 0.03) * h, alt * h * rng.randf_range(0.55, 1.1), cor)


func _tronco(x0: float, pe: float, lg: float, cor: Color) -> void:
	var o := rng.randf() * 200.0
	var inc := rng.randfn(0.0, 0.03)
	for y in range(0, mini(int(pe), h)):
		var t := 1.0 - y / pe
		var m := x0 + inc * (pe - y) + (_b(n0, y * 0.12, o) - 0.5) * lg * 1.6
		var l := lg * (0.62 + 0.38 * (1.0 - t)) * (1.0 + 0.9 * exp(-(pe - y) / (lg * 1.6))) * 0.5
		for x in range(maxi(int(m - l), 0), mini(int(m + l) + 1, w)):
			var a := clampf(minf(x + 1.0 - (m - l), m + l - x), 0.0, 1.0)
			var i := (y * w + x) * 3
			var bri := 0.85 + 0.4 * _b(n1, x * 200.0 / w, y * 20.0 / w + o) + 0.5 * smoothstep(0.55, 1.0, (x - m) / l * lado)
			b[i] = lerpf(b[i], cor.r * bri, a)
			b[i + 1] = lerpf(b[i + 1], cor.g * bri, a)
			b[i + 2] = lerpf(b[i + 2], cor.b * bri, a)
	for k in 9:
		var y0 := rng.randf_range(0.02, 0.62) * pe
		var s := signf(rng.randf() - 0.5)
		var p := Vector2(x0 + inc * (pe - y0), y0)
		var v := Vector2(s, -rng.randf_range(0.1, 0.9)).normalized()
		var esp := lg * rng.randf_range(0.1, 0.28)
		for q in int(w * rng.randf_range(0.06, 0.24)):
			p += v
			v = v.rotated(rng.randfn(0.0, 0.09))
			esp *= 0.985
			for j in range(int(-esp * 0.5), int(esp * 0.5) + 1):
				var yy := int(p.y) + j
				var xx := int(p.x)
				if xx < 0 or yy < 0 or xx >= w or yy >= h: continue
				_poe((yy * w + xx) * 3, cor)


## Fileira de prédios com janelas acesas. ruina: quebrados, sem luz.
func _predios(pe: int, alt: float, ar: float, lg: float, ruina := false) -> void:
	var x := -rng.randf() * lg * w
	var fachada := breu.lerp(meio, 0.12)
	var nevoa := baixo.lerp(meio, 0.45)
	while x < w:
		var l := maxf(lg * w * rng.randf_range(0.45, 1.35), 4.0)
		var centro := 1.0 - absf((x + l * 0.5) / w - 0.5) * 0.8
		var al := alt * h * rng.randf_range(0.35, 1.0) * centro
		var topo := pe - al
		var cel := maxf(w * lerpf(0.017, 0.009, ar), 2.4)
		var sem := rng.randi() & 0xffff
		var antena := rng.randf() < 0.35 and not ruina
		var recuo := rng.randf_range(0.0, 0.3) if rng.randf() < 0.5 else 0.0
		for i in range(maxi(int(x), 0), mini(int(x + l) + 1, w)):
			var fx := (i - x) / l
			var tp := topo
			if recuo > 0.0 and (fx < recuo or fx > 1.0 - recuo): tp += al * 0.16
			if ruina: tp += al * 0.75 * maxf(0.0, _b(n1, i * 130.0 / w + sem, sem) - 0.32)
			if antena and absf(fx - 0.5) * l < 0.6: tp -= al * 0.14
			for y in range(maxi(int(tp), 0), mini(pe, h)):
				var k := (y - topo) / al
				var q := fachada.lerp(meio, 0.22 * smoothstep(0.75, 1.0, fx) if lado > 0 else 0.22 * smoothstep(0.25, 0.0, fx))
				var cx := int((i - x) / cel)
				var cy := int((y - topo) / (cel * 1.25))
				var acesa := 0.0
				var hs := hash(Vector3i(cx, cy, sem))
				if fposmod((i - x) / cel, 1.0) > 0.34 and fposmod((y - topo) / (cel * 1.25), 1.0) > 0.42 and fx > 0.06 and fx < 0.94 and y > topo + cel:
					if ruina: q = q.darkened(0.45)
					elif hs % 100 < 34 + (22 if hash(Vector2i(cy, sem)) % 5 == 0 else 0): acesa = 0.5 + 0.5 * ((hs >> 8) % 100) / 100.0
				q = q.lerp(nevoa, clampf(ar + 0.34 * smoothstep(0.3, 1.1, k), 0.0, 0.95))
				if acesa > 0.0: q = q.lerp(luz.lerp(baixo, ((hs >> 4) % 10) / 14.0) * 1.12, acesa * (1.0 - ar * 0.75))
				_poe((y * w + i) * 3, q)
		x += l + (rng.randf_range(0.0, 0.03) * w if rng.randf() < 0.4 else 0.0)


## Chão molhado: devolve o que está acima, borrado para baixo e tremido.
func _espelho(y0: int, forca: float) -> void:
	for y in range(y0, h):
		var p := float(y - y0) / (h - y0)
		var am := (0.6 + p * 7.0) * w / 300.0
		for x in w:
			var o := (_b(n0, x * 26.0 / w, y * 420.0 / w) - 0.5)
			var som := Color(0, 0, 0)
			for k in 3:
				var yy := clampi(y0 - 1 - int((y - y0) * 0.95 + (k - 1) * am * 1.9 + o * am * 5.0), 0, y0 - 1)
				var i := (yy * w + clampi(x + int(o * am * 2.0), 0, w - 1)) * 3
				som += Color(b[i], b[i + 1], b[i + 2])
			som *= 0.34
			_poe((y * w + x) * 3, breu.darkened(0.4).lerp(som, forca * (1.0 - p * 0.6) * (0.75 + o)))


## Rua em fuga entre paredões, com letreiros, neblina no fundo e asfalto molhado.
func _rua() -> void:
	var fu := Vector2(0.5 + 0.06 * lado, hor / float(h) - 0.02)
	var nevoa := baixo.lerp(meio, 0.3)
	var sem := rng.randi() & 0xffff
	var y0 := int(fu.y * h)
	var letr := [luz, baixo, meio.lerp(luz, 0.35), baixo.lerp(Color(1, 0.3, 0.35), 0.45)]
	for y in h:
		for x in w:
			var dx := (x + 0.5) / w - fu.x
			var dy := (float(y) / h - fu.y) * 1.5
			var par := absf(dx) / 0.32
			var chao := dy / 0.16
			var q: Color
			if chao > par:
				continue
			var z := 1.0 / maxf(par, 0.012)
			var al := -dy * z
			var s := 1 if dx > 0 else 0
			var bl := int(z * 1.3 + s * 0.5)
			var teto := 0.75 + 1.5 * ((hash(Vector3i(bl, s, sem)) % 100) / 100.0)
			if al > teto:
				var ds := Vector2(dx, dy)
				q = alto.lerp(nevoa, exp(-ds.length() * 3.4)) * (0.75 + 0.5 * _b(n0, x * 60.0 / w, y * 60.0 / w))
			else:
				q = breu.lerp(meio, 0.1)
				var cu := z * 9.0
				var cv := al * 11.0
				var hs := hash(Vector4i(int(cu), int(cv), s, sem))
				if fposmod(cu, 1.0) > 0.35 and fposmod(cv, 1.0) > 0.4 and al > 0.16:
					q = q.lerp(luz.lerp(baixo, 0.5), (0.75 if hs % 100 < 24 else 0.05) * (0.6 + 0.4 * ((hs >> 9) % 10) / 10.0))
				var ln := int(z * 2.6)
				var h2 := hash(Vector3i(ln, s, sem + 7))
				var yb := 0.12 + 0.55 * ((h2 % 100) / 100.0)
				var ta := 0.07 + 0.16 * (((h2 >> 8) % 100) / 100.0)
				var fz := fposmod(z * 2.6, 1.0)
				if h2 % 3 != 0 and fz > 0.2 and fz < 0.75 and al > yb and al < yb + ta:
					var cor: Color = letr[(h2 >> 5) % 4]
					var bo := minf(minf(fz - 0.2, 0.75 - fz) * 6.0, minf(al - yb, yb + ta - al) * 22.0)
					q = q.lerp(cor * (1.25 if bo < 0.35 or hash(Vector3i(int(fz * 11), int((al - yb) * 40), h2)) % 3 else 0.35), 0.92)
				elif al < 0.1 and al > -0.1 and hash(Vector2i(int(z * 5.0), s + sem)) % 100 < 42:   # vitrines
					var bo := minf(fposmod(z * 5.0, 1.0), 1.0 - fposmod(z * 5.0, 1.0))
					q = q.lerp(baixo.lerp(luz, 0.3), 0.75 * smoothstep(0.08, 0.2, bo) * smoothstep(0.1, 0.07, absf(al)))
				q = q.lerp(nevoa, 1.0 - exp(-z * 0.085))
			_poe((y * w + x) * 3, q)
	# asfalto: a linha de encontro muda com a coluna, por isso espelha em torno dela
	for y in range(y0, h):
		var dy := (float(y) / h - fu.y) * 1.5
		var p := dy / 0.16
		for x in w:
			var dx := (x + 0.5) / w - fu.x
			if p <= absf(dx) / 0.32: continue
			var yl := (absf(dx) / 0.32 * 0.16 / 1.5 + fu.y) * h
			var o := _b(n0, x * 34.0 / w, y * 340.0 / w) - 0.5
			var som := Color(0, 0, 0)
			for k in 3:
				var yy := clampi(int(yl - (y - yl) * (0.8 + 0.3 * k) + o * 26.0 * w / 300.0), 0, maxi(int(yl) - 1, 0))
				var i := (yy * w + clampi(x + int(o * 7.0), 0, w - 1)) * 3
				som += Color(b[i], b[i + 1], b[i + 2])
			var poca := smoothstep(0.4, 0.62, _b(n0, dx * 60.0 / maxf(dy, 0.01) * 0.2, 14.0 / maxf(dy, 0.01)))
			var q := breu.darkened(0.3).lerp(som * 0.36, 0.38 + 0.5 * poca)
			_poe((y * w + x) * 3, q.lerp(nevoa, exp(-dy * 13.0) * 0.8))
	_bokeh(12, 0.05)


## Luzes fora de foco.
func _bokeh(n: int, tam: float) -> void:
	for k in n:
		var o := Vector2(rng.randf() * w, rng.randf_range(0.2, 0.75) * h)
		var r := tam * w * rng.randf_range(0.35, 1.0)
		var cor := luz.lerp(baixo, rng.randf()) * rng.randf_range(0.1, 0.3)
		for y in range(maxi(int(o.y - r), 0), mini(int(o.y + r) + 1, h)):
			for x in range(maxi(int(o.x - r), 0), mini(int(o.x + r) + 1, w)):
				var d := Vector2(x + 0.5, y + 0.5).distance_to(o) / r
				if d > 1.0: continue
				var a := (0.65 + 0.5 * smoothstep(0.7, 0.93, d)) * (1.0 - smoothstep(0.93, 1.0, d))
				var i := (y * w + x) * 3
				b[i] += cor.r * a
				b[i + 1] += cor.g * a
				b[i + 2] += cor.b * a


func _espaco() -> void:
	var o := Vector2(rng.randf(), rng.randf()) * 200.0
	var t1 := meio.lerp(baixo, 0.25)
	for y in h:
		for x in w:
			var u := x * 95.0 / w + o.x
			var v := y * 95.0 / w + o.y
			var dob := _b(n0, u * 0.6, v * 0.6)
			var a := _b(n0, u + dob * 40.0, v - dob * 30.0)
			var c := _b(n1, u * 0.8 + dob * 26.0, v * 0.8)
			var faixa := exp(-pow((float(y) / h - 0.4 + ((x + 0.5) / w - 0.5) * 0.7 * lado) * 2.7, 2.0))
			var q := breu.darkened(0.55) + t1 * smoothstep(0.4, 0.95, a) * (0.18 + 0.8 * faixa) * 0.75
			q += luz * smoothstep(0.55, 1.0, c) * smoothstep(0.45, 0.8, a) * faixa * 0.55
			_poe((y * w + x) * 3, q)
	for k in int(w * h * 0.004):
		var i := rng.randi() % (w * h) * 3
		var f := pow(rng.randf(), 5.0) * 1.2 + 0.16
		b[i] += f; b[i + 1] += f; b[i + 2] += f
	# planeta: esfera iluminada de lado, com atmosfera
	var r := w * rng.randf_range(0.42, 0.95)
	var ce := Vector2(w * (0.5 - 0.3 * lado), hor + r * 0.72)
	var dir := Vector3(0.75 * lado, -0.62, 0.22).normalized()
	for y in range(maxi(0, int(ce.y - r * 1.12)), h):
		for x in w:
			var d := (Vector2(x + 0.5, y + 0.5) - ce) / r
			var k := d.length()
			var i := (y * w + x) * 3
			if k < 1.0:
				var nz := sqrt(1.0 - k * k)
				var l := Vector3(d.x, d.y, nz).dot(dir)
				var tx := _b(n0, d.x / (nz + 0.55) * 70.0 + o.x, d.y / (nz + 0.55) * 70.0)
				var cor := meio.lerp(baixo, smoothstep(0.3, 0.7, tx)).lerp(luz, smoothstep(0.62, 0.85, _b(n0, d.x * 90.0 + tx * 30.0, d.y * 170.0)) * 0.6)
				var q := breu.darkened(0.7).lerp(cor, smoothstep(-0.12, 0.75, l)) + luz * pow(1.0 - nz, 3.0) * smoothstep(-0.1, 0.5, l) * 0.9
				var a := clampf((1.0 - k) * r, 0.0, 1.0)
				_poe(i, Color(b[i], b[i + 1], b[i + 2]).lerp(q, a))
			else:
				var hl := exp(-(k - 1.0) * 26.0) * smoothstep(-0.25, 0.7, Vector3(d.x, d.y, 0).normalized().dot(dir)) * 0.7
				b[i] += luz.r * hl
				b[i + 1] += luz.g * hl
				b[i + 2] += luz.b * hl


func _fogo() -> void:
	var o := rng.randf() * 200.0
	var quente := baixo.lerp(Color(1.0, 0.45, 0.08), 0.6)
	for y in h:
		var t := 1.0 - float(y) / h
		for x in w:
			var u := x * 70.0 / w + o
			var v := y * 34.0 / w
			var d := _b(n0, u * 0.7, v * 0.8 + 50.0)
			var a := _b(n0, u + d * 34.0, v + d * 30.0) * 0.6 + _b(n1, u * 1.7 + d * 40.0, v * 1.5) * 0.4
			var c := clampf(a * 1.75 - 0.25 - pow(t, 1.25) * 0.95 + 0.2 * exp(-pow(((x + 0.5) / w - 0.5) * 2.0, 2.0)), 0.0, 1.4)
			var fumo := breu.darkened(0.45).lerp(quente * 0.32, smoothstep(0.35, 0.75, _b(n0, u * 0.9 + 70.0, v * 1.6 + d * 20.0)) * (1.0 - t * 0.55))
			var q := fumo.lerp(quente * 0.55, smoothstep(0.05, 0.3, c)).lerp(quente, smoothstep(0.25, 0.6, c)).lerp(Color(1.15, 0.92, 0.55), smoothstep(0.6, 1.05, c))
			_poe((y * w + x) * 3, q)
	for k in 90:
		var x := rng.randi() % w
		var y := rng.randi() % h
		var i := (y * w + x) * 3
		b[i] += 0.9; b[i + 1] += 0.5; b[i + 2] += 0.15


func _fumo() -> void:
	for k in 3:
		var x0 := rng.randf_range(0.1, 0.9) * w
		var o := rng.randf() * 200.0
		var cor := breu.lerp(meio, 0.12)
		for y in range(0, hor):
			var t := 1.0 - float(y) / hor
			var m := x0 + lado * t * t * w * 0.35 + (_b(n0, y * 40.0 / w, o) - 0.5) * w * 0.12
			var l := w * (0.02 + 0.2 * t)
			for x in range(maxi(int(m - l), 0), mini(int(m + l), w)):
				var a := (1.0 - pow(absf(x - m) / l, 2.0)) * smoothstep(0.25, 0.65, _b(n0, x * 110.0 / w + o, y * 90.0 / w)) * (1.0 - t * 0.75) * 0.9
				var i := (y * w + x) * 3
				b[i] = lerpf(b[i], cor.r, a)
				b[i + 1] = lerpf(b[i + 1], cor.g, a)
				b[i + 2] = lerpf(b[i + 2], cor.b, a)


func _entulho(y0: int) -> void:
	for x in w:
		var tp := y0 + h * 0.05 * _b(n1, x * 60.0 / w, 33.0) - h * 0.02
		for y in range(maxi(int(tp), 0), h):
			var p := (y - tp) / (h - tp)
			var u := x * 100.0 / w
			var v := pow(p, 0.6) * 90.0
			var e := (_b(n1, u, v) - _b(n1, u + 1.5 * lado, v - 1.2)) * 3.0
			var q := breu.darkened(0.25).lerp(meio.lerp(baixo, 0.5), clampf(0.16 + e, 0.0, 0.8) * (1.0 - p * 0.65))
			_poe((y * w + x) * 3, q.lerp(baixo, exp(-p * 16.0) * 0.45))


## Fundo de estúdio: fumaça acesa por duas luzes de cor.
func _fumaca() -> void:
	var o := rng.randf() * 200.0
	var frio := meio.lerp(alto, 0.25)
	for y in h:
		for x in w:
			var fx := (x + 0.5) / w
			var fy := float(y) / h
			var u := x * 58.0 / w + o
			var v := y * 58.0 / w
			var d := _b(n0, u * 0.6, v * 0.6)
			var a := _b(n0, u + d * 46.0, v + d * 28.0) * 0.7 + _b(n0, u * 2.6 + d * 60.0, v * 2.6) * 0.3
			a = smoothstep(0.22, 0.85, a)
			var g1 := exp(-Vector2(fx - 0.5 - 0.42 * lado, (fy - 0.3) * 1.2).length() * 2.2)
			var g2 := exp(-Vector2(fx - 0.5 + 0.5 * lado, (fy - 0.6) * 1.2).length() * 2.4)
			_poe((y * w + x) * 3, breu.darkened(0.3) + baixo * g1 * (0.16 + 0.85 * a) + frio * g2 * (0.16 + 1.0 * a))


## Parede com a luz da persiana, um pouco torta e fora de foco.
func _persiana() -> void:
	var o := rng.randf() * 200.0
	for y in h:
		for x in w:
			var fx := (x + 0.5) / w - 0.5
			var fy := float(y) / h - 0.42
			var yy := fy + fx * 0.22 * lado
			var jan := smoothstep(0.44, 0.4, absf(fx + 0.05 * lado)) * smoothstep(0.38, 0.33, absf(yy)) * smoothstep(0.0, 0.02, absf(fx + 0.05 * lado + yy * 0.1))
			var ta := absf(fposmod(yy * 19.0, 1.0) - 0.5)
			var f := smoothstep(0.1, 0.24, ta) * jan
			var tx := 0.86 + 0.28 * _b(n0, x * 200.0 / w + o, y * 200.0 / w)
			var q := breu.lerp(meio, 0.2 + 0.12 * exp(-Vector2(fx, fy).length() * 2.0))
			q = q.lerp(baixo.lerp(luz, 0.4), f * (0.85 - 0.5 * absf(fx) - 0.4 * absf(fy)))
			_poe((y * w + x) * 3, q * tx)


func _palco() -> void:
	var fx := []
	for k in 6: fx.append([0.08 + k * 0.17, rng.randf_range(-0.42, 0.42), rng.randf_range(0.03, 0.06), luz if k % 2 else baixo])
	for y in h:
		var fy := float(y) / h
		for x in w:
			var px := (x + 0.5) / w
			var ne := 0.55 + 0.8 * _b(n0, x * 60.0 / w, y * 60.0 / w)
			var q := breu.darkened(0.4) + meio * 0.32 * exp(-Vector2(px - 0.5, fy - hor / float(h)).length() * 2.6)
			for l in fx:
				var m: float = l[0] + l[1] * fy
				var lg: float = l[2] * (0.35 + fy * 2.6)
				var a := (px - m) / lg
				if absf(a) < 2.2: q += (l[3] as Color) * exp(-a * a) * (0.62 - 0.45 * fy) * ne * 0.7
			_poe((y * w + x) * 3, q)
	for l in fx:   # as lâmpadas
		var o := Vector2(l[0] * w, h * 0.012)
		for y in int(h * 0.09):
			for x in range(maxi(int(o.x - w * 0.09), 0), mini(int(o.x + w * 0.09), w)):
				var g := exp(-Vector2(x + 0.5, y + 0.5).distance_to(o) / w * 62.0) * 1.3
				var i := (y * w + x) * 3
				b[i] += g; b[i + 1] += g; b[i + 2] += g
	_bokeh(26, 0.045)


# ---------------------------------------------------------------- o que pede contorno nítido

func _silhuetas(s: Svg, nome: String, c: Array, hz: float) -> void:
	var cor := breu.darkened(0.45)
	match nome:
		"filme_castelo":
			var x := 1.0 + 0.36 * lado
			var y := hz + 0.02
			s.borrao(Vector2(x, y + 0.02), 0.8, 0.34, Color(cor, 0.9))
			s.pinta(Svg.curva(PackedVector2Array([Vector2(x - 0.95, y + 0.5), Vector2(x - 0.55, y + 0.12), Vector2(x - 0.33, y), Vector2(x + 0.3, y - 0.02), Vector2(x + 0.55, y + 0.14), Vector2(x + 0.9, y + 0.5)]), true), cor)
			for t in [[-0.28, 0.09, 0.3], [-0.16, 0.12, 0.46], [0.0, 0.14, 0.66], [0.15, 0.09, 0.42], [0.25, 0.07, 0.26], [-0.07, 0.05, 0.56]]:
				var tx: float = x + t[0]
				s.pinta(Svg.ret(tx - t[1] * 0.5, y - t[2], t[1], t[2] + 0.06), cor)
				s.pinta(Svg.reta(PackedVector2Array([Vector2(tx - t[1] * 0.66, y - t[2]), Vector2(tx, y - t[2] - t[1] * 1.9), Vector2(tx + t[1] * 0.66, y - t[2])])), cor)
				for k in 2: s.pinta(Svg.ret(tx - 0.009, y - t[2] * (0.8 - 0.3 * k), 0.018, 0.034, 0.008), Color(luz.lerp(baixo, 0.5), 0.9))
			s.pinta(Svg.ret(x - 0.33, y - 0.16, 0.62, 0.22), cor)
			for k in 12: s.pinta(Svg.ret(x - 0.33 + k * 0.053, y - 0.185, 0.03, 0.03), cor)
		"filme_sertao":
			for q in [[1.0 + 0.62 * lado, hz + 0.34, 0.72], [1.0 - 0.74 * lado, hz + 0.16, 0.36]]:
				var x: float = q[0]
				var y: float = q[1]
				var t: float = q[2]
				for l in [[0.0, 0.0, 1.0, 0.0], [-0.22, 0.32, 0.72, 1.0], [0.2, 0.42, 0.86, 1.0], [0.1, 0.62, 0.8, 1.0]]:
					var px: float = x + l[0] * t
					if l[3] > 0.0: s.traco(Svg.curva(PackedVector2Array([Vector2(x, y - l[1] * t + 0.06 * t), Vector2(lerpf(x, px, 0.7), y - l[1] * t), Vector2(px, y - l[1] * t - 0.1 * t), Vector2(px, y - l[2] * t)])), cor, 0.062 * t)
					else: s.traco(Svg.reta(PackedVector2Array([Vector2(x, y + 0.04), Vector2(x, y - t)]), false), cor, 0.085 * t)
		"filme_campo":
			var x := 1.0 - 0.6 * lado
			var y := hz + 0.05
			s.traco(Svg.curva(PackedVector2Array([Vector2(x, y + 0.03), Vector2(x + 0.01, y - 0.14), Vector2(x - 0.01, y - 0.26)])), cor, 0.03)
			for k in 60: s.borrao(Vector2(x + rng.randfn(0, 0.13), y - 0.34 + rng.randfn(0, 0.075)), rng.randf_range(0.03, 0.08), rng.randf_range(0.02, 0.05), Color(cor, 0.75))
			_capim(s, cor, 130)
		"filme_ceu", "filme_lago": _capim(s, cor, 70)
		"filme_trincheira":
			for k in 6:
				var x := 0.05 + k * 0.4
				var y := hz + 0.3 + 0.05 * (k % 2)
				s.traco(Svg.reta(PackedVector2Array([Vector2(x - 0.03, y), Vector2(x + rng.randfn(0, 0.03), y - 0.3)]), false), cor, 0.022)
			for l in 3:
				var v := PackedVector2Array()
				for k in 26: v.append(Vector2(-0.05 + k * 0.084, hz + 0.09 + l * 0.08 + 0.018 * sin(k * 1.9 + l) + 0.014 * (k % 2)))
				s.traco(Svg.curva(v), cor, 0.006)
				for k in 25: s.traco(Svg.reta(PackedVector2Array([v[k] + Vector2(-0.012, -0.012), v[k] + Vector2(0.012, 0.012)]), false), cor, 0.005)


## Capim alto e desfocado na beira de baixo da folha.
func _capim(s: Svg, cor: Color, n: int) -> void:
	for k in n:
		var x := rng.randf_range(-0.05, 2.05)
		var al := rng.randf_range(0.12, 0.42)
		var inc := rng.randfn(0.05 * lado, 0.07)
		s.pinta(Svg.fita(PackedVector2Array([Vector2(x, 3.03), Vector2(x + inc * 0.35, 3.0 - al * 0.55), Vector2(x + inc, 3.0 - al)]), PackedFloat32Array([0.016, 0.011, 0.002])), Color(cor, 0.9))
