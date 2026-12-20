class_name Ocean
extends Node3D
## Mar com física (cap. 12.5 e 22.4). Uma só função de onda, igual na CPU e no shader
## (`assets/shaders/water.gdshader`), para que o que se vê seja o que empurra, levanta e afoga.
##
## · Swell: três componentes de períodos próximos (formam as "séries" de ondas maiores). A fase vem
##   do tempo de viagem até a praia (T), calculado na montagem pela celeridade real da onda em cada
##   profundidade: a onda desacelera, encurta e se curva (refração) sozinha conforme o fundo.
## · Empinamento (shoaling) pela velocidade de grupo, quebra quando a altura passa de 0,78 × a
##   profundidade, crista que tomba para a frente, espuma da arrebentação e da espuma que sobra.
## · Espraiamento: a água sobe e desce a areia no ritmo das ondas.
## · Ondulação de vento (Gerstner) que some na água rasa; maré pelo relógio do jogo; correntes de
##   retorno (faixa mais escura, sem espuma) que puxam para o fundo, alimentadas pela corrente
##   ao longo da praia.
## · Empuxo (`Floater`) para objetos, lancha que acompanha as ondas, nado do jogador
##   (`Swimmer`), carro que afoga o motor, respingos e rastro de espuma.
##
## Uso: `Ocean.current.height_at(x, z)`, `water_depth_at`, `current_at`, `velocity_at`, `normal_at`.

const G := 9.81
const RHO := 1025.0
const MAX_WAKES := 32
const MAX_RIPS := 4
const CHOP_L := [11.0, 7.3, 5.1, 3.4, 2.3, 1.6]
const CHOP_DIR := [0.0, 0.5, -0.45, 0.9, -0.8, 0.25]
const SWELL_T := [1.0, 0.89, 1.13]
const SWELL_A := [0.62, 0.25, 0.18]
const SWELL_PH := [0.0, 2.1, 4.4]

static var current: Ocean

var terrain: Terrain
var cfg: Dictionary = {}
var sea_level := -0.6
var area := Rect2(-800, -4, 1600, 700)
var cell := 4.0
var nx := 0
var nz := 0
var depth_f := PackedFloat32Array()     # profundidade com a maré média (m); < 0 é terra
var time_f := PackedFloat32Array()      # tempo de viagem da onda até a praia (s)
var dir_f := PackedVector2Array()       # direção de propagação (para a praia)
var bake_tex: ImageTexture

var t := 0.0                            # relógio das ondas (s)
var tide := 0.0
var condition := "normal"
var swell_h := 1.1
var swell_period := 9.5
var wind := 6.5
var wind_dir := Vector2(0, 1)
var swell_w: Array = [0.0, 0.0, 0.0]
var swell_a: Array = [0.0, 0.0, 0.0]
var swell_off: Array = [0.0, 0.0, 0.0]  # fase somada (transição de clima sem salto)
var _blend: Dictionary = {}
var chop_k := PackedFloat32Array()
var chop_w := PackedFloat32Array()
var chop_a := PackedFloat32Array()
var chop_d := PackedVector2Array()
var _chop_fade := PackedFloat32Array()
var rips: Array = []                    # [{o: Vector2, s: Vector2, w, len, v}]
var peaks: Array = []                   # picos de surf [Vector4(x, z, raio, ganho)] (water.json "picos")
var _peel_speed := PackedFloat32Array() # avanço da quebra ao longo da praia, +leste / -oeste (m/s)
var wakes: Array = []                   # [Vector4(x, z, idade, força)]
var _wake_axis := PackedVector2Array()
var _wake_count := 0
var _world_sea: ShaderMaterial
var _window_center := Vector3.INF
var _squall := 0.0

var mat_near: ShaderMaterial
var near: MeshInstance3D
var near_size := 192.0
var near_step := 1.0
var focus := Vector3.ZERO
var _terrain_mat: ShaderMaterial
var _splashes: Array = []               # [{node, t}]
var _floaters := {}


func _exit_tree() -> void:
	if current == self:
		current = null


static func build(tr: Terrain, parent: Node3D, def: Dictionary = {}) -> Ocean:
	var o := Ocean.new()
	o.name = "Oceano"
	parent.add_child(o)
	o.setup(tr, def)
	return o


func setup(tr: Terrain, def: Dictionary = {}) -> void:
	current = self
	terrain = tr
	sea_level = tr.sea_level
	cfg = _load_cfg()
	var ar: Array = def.get("relevo", {}).get("mar_area", [])
	if ar.size() == 4:
		area = Rect2(ar[0], ar[1], ar[2] - ar[0], ar[3] - ar[1])
	else:
		area = Rect2(-800, tr.water_z - 100.0, 1600, 700)
	cell = float(cfg.get("grade_m", 4.0))
	near_size = float(cfg.get("malha_perto_m", 192))
	near_step = float(cfg.get("malha_perto_passo", 1.0))
	var wd := deg_to_rad(float(cfg.get("vento_direcao_graus", 200)))
	wind_dir = Vector2(sin(wd), cos(wd))
	set_condition(str(cfg.get("condicao_inicial", "normal")))
	var t0 := Time.get_ticks_msec()
	_bake()
	_place_rips()
	_build_meshes()
	_build_body()
	for i in MAX_WAKES:
		wakes.append(Vector4(0, 0, 99.0, 0.0))
		_wake_axis.append(Vector2.ZERO)
	# material do terreno: a faixa de areia molhada acompanha a maré
	for c in get_parent().get_children():
		if c is MeshInstance3D and c.name == "relevo":
			var m := (c as MeshInstance3D).mesh
			if m and m.get_surface_count() > 0 and m.surface_get_material(0) is ShaderMaterial:
				_terrain_mat = m.surface_get_material(0)
	_push_uniforms()
	print("oceano: grade %dx%d em %d ms" % [nx, nz, Time.get_ticks_msec() - t0])


func _load_cfg() -> Dictionary:
	var f := FileAccess.open("res://data/water.json", FileAccess.READ)
	if f == null:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	return v if v is Dictionary else {}


func set_condition(id: String) -> void:
	## calmo, normal, agitado, ressaca (data/water.json). Troca na hora; para o clima use `blend_to`.
	var c: Dictionary = cfg.get("condicoes", {}).get(id, {})
	condition = id
	_blend = {}
	swell_off = [0.0, 0.0, 0.0]
	_apply(float(c.get("swell_altura", 1.1)), float(c.get("swell_periodo", 9.5)), float(c.get("vento", 6.5)), false)


func blend_to(id: String, seconds := 90.0) -> void:
	## Muda o mar aos poucos (o clima piorou). A fase das ondas é mantida, então nada salta.
	if seconds <= 0.0 or swell_w[0] == 0.0:
		set_condition(id)
		return
	var c: Dictionary = cfg.get("condicoes", {}).get(id, {})
	condition = id
	_blend = {"a": Vector3(swell_h, swell_period, wind),
		"b": Vector3(float(c.get("swell_altura", 1.1)), float(c.get("swell_periodo", 9.5)), float(c.get("vento", 6.5))),
		"t": 0.0, "dur": seconds}


func flag() -> String:
	## Bandeira do salva-vidas para o mar de agora: verde, amarela ou vermelha (data/water.json).
	return str(cfg.get("bandeiras", {}).get(condition, "amarela"))


func _apply(h: float, period: float, w: float, keep_phase: bool) -> void:
	swell_h = h
	swell_period = period
	wind = w
	for i in 3:
		var nw := TAU / (swell_period * float(SWELL_T[i]))
		if keep_phase:
			# fase = w·t + off: ao mudar w, o off compensa para a onda continuar de onde estava
			swell_off[i] = float(swell_off[i]) + (float(swell_w[i]) - nw) * t
		swell_w[i] = nw
		swell_a[i] = swell_h * 0.5 * float(SWELL_A[i]) / 0.62   # a onda dominante tem metade da altura; as outras fazem as séries
	# A direção e a frequência não dependem da condição. O vento só
	# muda as amplitudes. Conservamos os vetores durante toda a transição.
	if chop_k.is_empty():
		var base := atan2(wind_dir.x, wind_dir.y)
		for i in CHOP_L.size():
			var k := TAU / float(CHOP_L[i])
			chop_k.append(k)
			# O material converte em normais as ondulações com menos de
			# quatro passos. Filtrar também o empuxo antes de rodar a física.
			_chop_fade.append(smoothstep(2.0 * near_step, 4.0 * near_step, float(CHOP_L[i])))
			chop_w.append(sqrt(G * k))
			chop_a.append(0.0)
			var a := base + float(CHOP_DIR[i])
			chop_d.append(Vector2(sin(a), cos(a)))
	var steep := clampf(0.035 + wind * 0.007, 0.03, 0.16)
	var energy := steep * 1.6 * clampf(wind / 6.0, 0.25, 2.0) / float(CHOP_L.size())
	for i in chop_k.size():
		chop_a[i] = energy / chop_k[i] * (1.0 if float(CHOP_L[i]) > 2.0 else 0.6)
	if mat_near:
		_push_waves()


# ------------------------------------------------------------------ montagem: profundidade e tempo de viagem

func _raw_depth(x: float, z: float) -> float:
	var lim := terrain.limits
	var cz := minf(z, lim.end.y - 0.5)
	var d := sea_level - terrain.height(clampf(x, lim.position.x + 0.5, lim.end.x - 0.5), cz)
	if z > lim.end.y and d > 0.0:
		d += (z - lim.end.y) * 0.06       # depois do mapa o fundo continua descendo
	return d


static func wave_k(w: float, d: float) -> float:
	## número de onda pela dispersão linear (aproximação de Eckart, erro < 5%).
	var k0 := w * w / G
	return k0 / sqrt(tanh(k0 * maxf(d, 0.05)))


static func group_speed(w: float, d: float) -> float:
	var k := wave_k(w, d)
	var kd := minf(k * maxf(d, 0.05), 10.0)
	var n := 0.5 * (1.0 + 2.0 * kd / sinh(2.0 * kd))
	return n * w / k


func _bake() -> void:
	nx = int(ceil(area.size.x / cell)) + 1
	nz = int(ceil(area.size.y / cell)) + 1
	var n := nx * nz
	depth_f.resize(n)
	time_f.resize(n)
	dir_f.resize(n)
	for iz in nz:
		for ix in nx:
			depth_f[iz * nx + ix] = _raw_depth(area.position.x + ix * cell, area.position.y + iz * cell)
	# Dijkstra a partir da linha da praia, custo = distância / celeridade da onda dominante
	var w := TAU / swell_period
	var speed := PackedFloat32Array()
	speed.resize(n)
	for i in n:
		var d := depth_f[i]
		speed[i] = w / wave_k(w, maxf(d, 0.15))
	var INF := 1e9
	time_f.fill(INF)
	var heap_k := PackedFloat32Array()
	var heap_v := PackedInt32Array()
	for iz in nz:
		for ix in nx:
			var i := iz * nx + ix
			if depth_f[i] <= 0.05:
				time_f[i] = 0.0
				var border := false
				for o in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					var jx: int = ix + o[0]
					var jz: int = iz + o[1]
					if jx >= 0 and jx < nx and jz >= 0 and jz < nz and depth_f[jz * nx + jx] > 0.05:
						border = true
				if border:
					_hpush(heap_k, heap_v, 0.0, i)
	var offs := [[1, 0, 1.0], [-1, 0, 1.0], [0, 1, 1.0], [0, -1, 1.0], [1, 1, 1.4142], [-1, 1, 1.4142], [1, -1, 1.4142], [-1, -1, 1.4142]]
	var any_shore := not heap_v.is_empty()
	while not heap_v.is_empty():
		var tk := heap_k[0]
		var i := heap_v[0]
		_hpop(heap_k, heap_v)
		if tk > time_f[i] + 1e-4:
			continue
		var ix := i % nx
		var iz := i / nx
		for o in offs:
			var jx: int = ix + o[0]
			var jz: int = iz + o[1]
			if jx < 0 or jx >= nx or jz < 0 or jz >= nz:
				continue
			var j := jz * nx + jx
			if depth_f[j] <= 0.05:
				continue
			var nt := tk + cell * float(o[2]) * 2.0 / (speed[i] + speed[j])
			if nt < time_f[j]:
				time_f[j] = nt
				_hpush(heap_k, heap_v, nt, j)
	if not any_shore:
		# sem praia na área: ondas vêm de longe, no sentido do vento
		for iz in nz:
			for ix in nx:
				var p := Vector2(area.position.x + ix * cell, area.position.y + iz * cell)
				time_f[iz * nx + ix] = p.dot(wind_dir) / (w / wave_k(w, 50.0)) * -1.0 + 1000.0
	# A ponta da bancada freia a onda. O desnível no tempo de chegada
	# inclina a frente e faz a seção que quebra correr ao longo da praia.
	# Alterar T antes da derivada refrata a direção na física e na textura.
	_place_peaks()
	_refract_peaks()
	# direção de propagação = -grad(T)
	for iz in nz:
		for ix in nx:
			var i := iz * nx + ix
			var tl := time_f[iz * nx + maxi(ix - 1, 0)]
			var tr_ := time_f[iz * nx + mini(ix + 1, nx - 1)]
			var td := time_f[maxi(iz - 1, 0) * nx + ix]
			var tu := time_f[mini(iz + 1, nz - 1) * nx + ix]
			var g := Vector2(tr_ - tl, tu - td)
			if time_f[i] <= 0.0 or g.length() < 1e-5:
				dir_f[i] = Vector2(0, -1)
			else:
				dir_f[i] = -g.normalized()
	# terra: tempo 0 e direção do vizinho de água (para o espraiamento)
	for i in n:
		if time_f[i] >= INF:
			time_f[i] = 0.0
	var img := Image.create(nx, nz, false, Image.FORMAT_RGBAF)
	for iz in nz:
		for ix in nx:
			var i := iz * nx + ix
			var dv := dir_f[i]
			img.set_pixel(ix, iz, Color(depth_f[i], time_f[i], dv.x, dv.y))
	bake_tex = ImageTexture.create_from_image(img)


static func _hpush(hk: PackedFloat32Array, hv: PackedInt32Array, k: float, v: int) -> void:
	hk.append(k)
	hv.append(v)
	var c := hk.size() - 1
	while c > 0:
		var p := (c - 1) >> 1
		if hk[p] <= hk[c]:
			break
		var tk := hk[p]; hk[p] = hk[c]; hk[c] = tk
		var tv := hv[p]; hv[p] = hv[c]; hv[c] = tv
		c = p


static func _hpop(hk: PackedFloat32Array, hv: PackedInt32Array) -> void:
	var last := hk.size() - 1
	hk[0] = hk[last]
	hv[0] = hv[last]
	hk.resize(last)
	hv.resize(last)
	var c := 0
	while true:
		var l := c * 2 + 1
		var r := l + 1
		var m := c
		if l < last and hk[l] < hk[m]:
			m = l
		if r < last and hk[r] < hk[m]:
			m = r
		if m == c:
			break
		var tk := hk[m]; hk[m] = hk[c]; hk[c] = tk
		var tv := hv[m]; hv[m] = hv[c]; hv[c] = tv
		c = m


func _sample(x: float, z: float) -> Vector4:
	## (profundidade, T, dir.x, dir.z) bilinear, igual ao filtro do shader.
	var fx := (x - area.position.x) / cell
	var fz := (z - area.position.y) / cell
	var ix := clampi(int(floor(fx)), 0, nx - 2)
	var iz := clampi(int(floor(fz)), 0, nz - 2)
	var tx := clampf(fx - ix, 0.0, 1.0)
	var tz := clampf(fz - iz, 0.0, 1.0)
	var a := iz * nx + ix
	var b := a + 1
	var c := a + nx
	var d := c + 1
	var dep := lerpf(lerpf(depth_f[a], depth_f[b], tx), lerpf(depth_f[c], depth_f[d], tx), tz)
	var tt := lerpf(lerpf(time_f[a], time_f[b], tx), lerpf(time_f[c], time_f[d], tx), tz)
	var dv := dir_f[a].lerp(dir_f[b], tx).lerp(dir_f[c].lerp(dir_f[d], tx), tz)
	dv = dv.normalized() if dv.length() > 1e-4 else Vector2(0.0, -1.0)
	return Vector4(dep, tt, dv.x, dv.y)


func _place_rips() -> void:
	rips.clear()
	for rd: Dictionary in cfg.get("retornos", []):
		if rips.size() >= MAX_RIPS:
			break
		var x := float(rd.get("x", 0.0))
		# primeiro ponto molhado descendo a praia
		var z := area.position.y
		var found := false
		while z < area.end.y:
			if _sample(x, z).x > 0.15:
				found = true
				break
			z += 1.0
		if not found:
			continue
		var s := _sample(x, z + 8.0)
		var sea := -Vector2(s.z, s.w)
		rips.append({"o": Vector2(x, z), "s": sea, "w": float(rd.get("largura", 10)), "len": float(rd.get("comprimento", 80)), "v": float(rd.get("velocidade", 0.9))})


# ------------------------------------------------------------------ a função de onda (igual ao shader)

func rip_mask(p: Vector2) -> float:
	var m := 0.0
	for r: Dictionary in rips:
		var rel: Vector2 = p - (r["o"] as Vector2)
		var s: Vector2 = r["s"]
		var along := rel.dot(s)
		var across := rel.dot(Vector2(-s.y, s.x))
		var w: float = r["w"]
		var ln: float = r["len"]
		var fan := w * (1.0 + maxf(along, 0.0) / ln * 1.5)
		m = maxf(m, exp(-(across * across) / (fan * fan)) * smoothstep(-6.0, 4.0, along) * (1.0 - smoothstep(ln * 0.65, ln, along)))
	return m


func _set_mod(p: Vector2) -> float:
	## Variação ao longo da crista (ondas não são réguas) e os picos de surf.
	var m := 0.82 + 0.18 * sin(0.031 * p.x + 0.6 * sin(0.013 * p.y) + 0.07 * t) + 0.1 * sin(0.057 * p.x - 0.023 * p.y - 0.11 * t)
	for pk: Vector4 in peaks:
		var d := p - Vector2(pk.x, pk.y)
		m *= 1.0 + pk.w * exp(-d.dot(d) / (pk.z * pk.z))
	return m


## Picos de surf (cap. 15): bancada de areia ou laje na frente da praia que concentra a onda.
## water.json "picos": [{x, ganho, raio, profundidade}] — o pico fica onde o fundo chega na
## profundidade pedida descendo a praia em x. Até 4 picos.
func _place_peaks() -> void:
	peaks.clear()
	_peel_speed.clear()
	for pd: Dictionary in cfg.get("picos", []):
		if peaks.size() >= 4:
			break
		var x := float(pd.get("x", 0.0))
		var want := float(pd.get("profundidade", 2.4))
		var z := area.position.y
		while z < area.end.y:
			if _sample(x, z).x >= want:
				peaks.append(Vector4(x, z, maxf(float(pd.get("raio", 26.0)), cell), float(pd.get("ganho", 0.35))))
				_peel_speed.append(float(pd.get("abertura_ms", 0.0)))
				break
			z += 1.0


func _refract_peaks() -> void:
	for i in peaks.size():
		var speed := _peel_speed[i]
		if absf(speed) < 1.0:
			continue
		var pk: Vector4 = peaks[i]
		var center := Vector2(pk.x, pk.y) - area.position
		var radius := pk.z * 2.5
		var lo := (center - Vector2.ONE * radius) / cell
		var hi := (center + Vector2.ONE * radius) / cell
		for iz in range(maxi(ceili(lo.y), 0), mini(floori(hi.y) + 1, nz)):
			for ix in range(maxi(ceili(lo.x), 0), mini(floori(hi.x) + 1, nx)):
				var j := iz * nx + ix
				if depth_f[j] <= 0.05:
					continue
				var d := Vector2(ix, iz) * cell - center
				var fade := 1.0 - smoothstep(0.0, radius, d.length())
				# A fase é ω(t+T). Diminuir T atrasa a chegada. Suaviza
				# tanto na linha d'água quanto na borda externa da bancada.
				time_f[j] -= d.x / speed * fade * smoothstep(0.0, 5.0, time_f[j])


func _shoal(w: float, d: float) -> float:
	var cg0 := 0.5 * G / w
	return clampf(sqrt(cg0 / group_speed(w, d)), 0.9, 2.2)


func eval_wave(x: float, z: float) -> Dictionary:
	## Deslocamento do ponto (x, z) da superfície em repouso, mais quebra, espuma e fase.
	var p := Vector2(x, z)
	var s := _sample(x, z)
	var d := s.x + tide
	var tt := s.y
	var dir := Vector2(s.z, s.w)
	var cx := 0.0
	var sy := 0.0
	for i in 3:
		var th: float = float(swell_w[i]) * (t + tt) + float(SWELL_PH[i]) + float(swell_off[i])
		cx += float(swell_a[i]) * cos(th)
		sy += float(swell_a[i]) * sin(th)
	var env0 := sqrt(cx * cx + sy * sy) * (1.0 + 0.18 * _squall)
	var env := env0 * _set_mod(p)
	var psi := atan2(sy, cx)
	var de := maxf(d, 0.02)
	var es := env * _shoal(float(swell_w[0]), de)
	var rm := rip_mask(p)
	var r := es / (0.39 * de) * (1.0 - 0.35 * rm)
	var u := clampf(r, 0.0, 1.0)
	var e_eff := es * pow(1.0 + pow(r / 1.05, 6.0), -1.0 / 6.0)
	var sk := 0.55 * u
	var pw := psi - sk * (1.0 - cos(psi))
	var c := 0.5 + 0.5 * cos(pw)
	var f := 2.0 * pow(c, 1.0 + 2.0 * u) - 1.0 + 0.28 * (1.0 - exp(-3.0 * u))
	var land := 1.0 - smoothstep(0.0, 0.6, d)
	# Parede côncava e lábio concentrado na crista. "zone" descreve
	# a arrebentação como um todo, "break" só a parte que está tombando.
	var wall := smoothstep(0.30, 0.93, r) * smoothstep(0.12, 0.68, e_eff)
	var br := smoothstep(0.82, 1.12, r) * smoothstep(0.34, 0.91, cos(pw + 0.18))
	var curl := pow(maxf(cos(pw), 0.0), 12.0)
	var hollow := pow(maxf(cos(pw + 0.66), 0.0), 9.0)
	f += wall * (0.38 * curl - 0.16 * hollow)
	var eta := e_eff * f * (1.0 - land)
	var kl := float(swell_w[0]) / sqrt(G * de) if de < 20.0 else wave_k(float(swell_w[0]), de)
	# sem dobrar a malha: a soma das inclinações horizontais fica abaixo de 1
	var q := minf(0.35 + 0.45 * u, 0.6 / maxf(e_eff * kl * (1.0 + sk), 0.01))
	var lip := (0.23 * wall + 0.77 * br) * minf(0.95 * e_eff, 0.135 / maxf(kl, 0.01))
	var hx := q * e_eff * sin(pw) + lip * pow(maxf(cos(pw), 0.0), 8.0)
	hx *= (1.0 - land)
	# espraiamento: a água sobe a areia e volta
	var run := clampf(env0 * 0.32, 0.03, 0.45 + 0.13 * _squall)
	var ps := psi - 0.6 * (1.0 - cos(psi))
	var swash := run * pow(0.5 + 0.5 * cos(ps), 1.6)
	eta += swash * land
	# ondulação do vento
	var off := Vector2.ZERO
	var zone := smoothstep(0.9, 1.4, r)
	var chop_gain := (1.0 - 0.6 * zone) * (1.0 + 0.25 * _squall)
	for i in chop_k.size():
		var k: float = chop_k[i]
		var dv: Vector2 = chop_d[i]
		var att := clampf(de * 2.0 * k / TAU, 0.0, 1.0) * chop_gain
		var a: float = float(chop_a[i]) * att * _chop_fade[i]
		if a < 0.00001:
			continue
		var th2 := k * p.dot(dv) - float(chop_w[i]) * t + float(i) * 1.7
		eta += a * cos(th2)
		off += dv * (0.5 * a * sin(th2))
	return {"eta": eta, "off": dir * hx + off, "break": br, "wall": wall, "pw": pw, "zone": zone, "psi": psi, "e": e_eff, "dir": dir, "depth": d, "rip": rm, "land": land}


## No mapa regional o oceano só cobre biomas litorâneos. Uma rua
## rebaixada a quilômetros da orla não é uma coluna de água.
func covers(x: float, z: float) -> bool:
	if area.has_point(Vector2(x, z)):
		return true
	if not terrain or not is_instance_valid(terrain.region):
		return false
	return terrain.region.data.biome_at(x, z) in [WorldData.OCEANO, WorldData.AREIA, WorldData.RESTINGA, WorldData.MANGUE]


func _sea_margin(p: Vector2) -> float:
	# A janela de Porto Aurora se estende 40 m além da grade de profundidade.
	return maxf(maxf(area.position.x - p.x, p.x - area.end.x), maxf(area.position.y - p.y, p.y - area.end.y))


func _regional_dir() -> Vector2:
	return Weather.current.wind_dir if Weather.current else Vector2(-0.342, -0.94)


## Mesmas fases de water_world.gdshader no entorno do jogador. A segunda
## harmônica afia a crista da ondulação dominante (aproximação de Stokes).
func _regional_wave(p: Vector2, orbital := false) -> float:
	var dir := _regional_dir()
	var side := Vector2(-dir.y, dir.x)
	var a := p.dot(dir) * 0.224 - t * sqrt(G * 0.224)
	var b := p.dot(dir * 0.8 + side * 0.6) * 0.359 - t * sqrt(G * 0.359) + 2.76
	var c := p.dot(dir * 0.6 - side * 0.8) * 0.55 - t * sqrt(G * 0.55) + 5.21
	var gain := 0.135 + 0.87 * (Weather.current.agitation if Weather.current else 0.0)
	var blend := smoothstep(51.0, 84.0, _sea_margin(p))
	var main := 0.54 * sin(a) - 0.065 * gain * cos(2.0 * a)
	if orbital:
		return (sqrt(G * 0.224) * main + 0.28 * sqrt(G * 0.359) * sin(b) + 0.18 * sqrt(G * 0.55) * sin(c)) * gain * blend
	return (tide + (main + 0.28 * sin(b) + 0.18 * sin(c)) * gain) * blend


func _surface(p: Vector2, edge: float) -> Dictionary:
	# A prancha está em p, a malha veio de q. Resolver q + off(q) = p
	# também para a fase e a espuma. Uma secante acelera nas faces íngremes.
	var q := p
	var prev := Vector2.ZERO
	var w: Dictionary
	for i in 5:
		w = eval_wave(q.x, q.y)
		var delta := p - q - (w["off"] as Vector2) * edge
		if delta.length_squared() < 0.000016 or i == 4:
			break
		var step := delta
		if i == 1:
			var ratio := clampf(delta.dot(prev) / prev.length_squared(), -0.5, 0.53)
			step /= 1.0 - ratio
		prev = step
		q += step
	w["source"] = q
	w["height"] = sea_level + (tide + float(w["eta"])) * edge
	return w


func height_at(x: float, z: float) -> float:
	## Altura absoluta em coordenadas do mundo, com a mesma transição dos dois materiais.
	var p := Vector2(x, z)
	if area.has_point(p):
		return _surface(p, 1.0)["height"]
	if not terrain or not is_instance_valid(terrain.region):
		return sea_level + tide
	var margin := _sea_margin(p)
	if margin >= 40.0:
		return sea_level + _regional_wave(p)
	return _surface(p, smoothstep(8.0, 38.0, 40.0 - margin))["height"]


func surf_sample(x: float, z: float) -> Dictionary:
	## Estado de uma mesma partícula da superfície, já deslocada até (x, z).
	var p := Vector2(x, z)
	var margin := _sea_margin(p)
	if margin >= 40.0 or (margin > 0.0 and not is_instance_valid(terrain.region)):
		# Em mar aberto não há bancada: a prancha segue a ondulação do
		# material regional, sem herdar quebra ou retorno da última célula.
		var dir := _regional_dir()
		var y := height_at(x, z)
		var d := sea_level + tide - bed_at(x, z)
		var psi := wrapf(t * sqrt(G * 0.224) - p.dot(dir) * 0.224 + PI * 0.5, -PI, PI)
		var amp := 0.54 * (0.135 + 0.87 * (Weather.current.agitation if Weather.current else 0.0))
		amp *= smoothstep(51.0, 84.0, margin) if is_instance_valid(terrain.region) else 0.0
		return {"height": y, "dir": dir, "depth": d, "psi": psi, "e": amp,
			"break": 0.0, "zone": 0.0, "face": maxf(-sin(psi), 0.0) * amp,
			"peel": Vector2.ZERO, "speed": sqrt(G / 0.224), "velocity": velocity_at(x, z)}
	var edge := smoothstep(8.0, 38.0, 40.0 - margin)
	var w := _surface(p, edge)
	var q: Vector2 = w["source"]
	var dir: Vector2 = w["dir"]
	var pw: float = w["pw"]
	w["face"] = float(w["wall"]) * smoothstep(-1.55, -0.68, pw) * (1.0 - smoothstep(-0.19, 0.0, pw)) * edge
	w["break"] = float(w["break"]) * edge
	w["peel"] = Vector2.ZERO
	for i in peaks.size():
		var pk: Vector4 = peaks[i]
		if q.distance_squared_to(Vector2(pk.x, pk.y)) < pk.z * pk.z * 2.25:
			w["peel"] = Vector2(-dir.y, dir.x) * signf(_peel_speed[i])
			break
	# Levar em conta a frente oblíqua. A distância de duas amostras
	# dividida por ΔT dá a velocidade da fase na direção da onda.
	var dt := _sample(q.x - dir.x, q.y - dir.y).y - _sample(q.x + dir.x, q.y + dir.y).y
	w["speed"] = clampf(2.0 / maxf(dt, 0.1), 1.7, 12.0)
	w["velocity"] = _wave_velocity(x, z, w, edge)
	return w


func normal_at(x: float, z: float) -> Vector3:
	var e := 0.6
	var h0 := height_at(x, z)
	var hx := height_at(x + e, z)
	var hz := height_at(x, z + e)
	return Vector3(-(hx - h0) / e, 1.0, -(hz - h0) / e).normalized()


func bed_at(x: float, z: float) -> float:
	## Altura do fundo (a mesma interface do `WaterBody`, ver `Water`).
	if not area.has_point(Vector2(x, z)) and is_instance_valid(terrain.region):
		return terrain.region.bed_height(x, z)
	return terrain.height(x, z)


func water_depth_at(x: float, z: float) -> float:
	## Coluna de água no ponto (superfície menos fundo); <= 0 é seco.
	return height_at(x, z) - bed_at(x, z)


func is_wet(p: Vector3, margin := 0.0) -> bool:
	return p.y < height_at(p.x, p.z) + margin


func current_at(x: float, z: float) -> Vector3:
	## Corrente média (m/s): retornos puxam para o fundo; na zona de arrebentação a água corre
	## ao longo da praia até o retorno mais perto; fora dela, deriva leve do vento.
	var p := Vector2(x, z)
	if not area.has_point(p) and is_instance_valid(terrain.region):
		var force := Weather.current.gust_wind if Weather.current else wind
		var dir := Weather.current.wind_dir if Weather.current else wind_dir
		return Vector3(dir.x, 0.0, dir.y) * force * 0.012
	var s := _sample(x, z)
	var d := s.x + tide
	if d <= 0.0:
		return Vector3.ZERO
	var v := Vector2.ZERO
	var surf := 1.0 - smoothstep(1.2, 3.5, d)
	for r: Dictionary in rips:
		var rel: Vector2 = p - (r["o"] as Vector2)
		var sv: Vector2 = r["s"]
		var along := rel.dot(sv)
		var perp := Vector2(-sv.y, sv.x)
		var across := rel.dot(perp)
		var w: float = r["w"]
		var ln: float = r["len"]
		var fan := w * (1.0 + maxf(along, 0.0) / ln * 1.5)
		var m := exp(-(across * across) / (fan * fan)) * smoothstep(-6.0, 4.0, along) * (1.0 - smoothstep(ln * 0.65, ln, along))
		v += sv * float(r["v"]) * m * (w / fan) * (1.0 + _squall * 0.28)
		# corrente de alimentação ao longo da praia, até ~60 m do retorno
		var feed := surf * (1.0 - smoothstep(w, 60.0, absf(across))) * (1.0 - m)
		v += -perp * signf(across) * 0.35 * feed * float(r["v"])
	v += wind_dir * wind * 0.012 * (1.0 - surf)
	return Vector3(v.x, 0.0, v.y)


func velocity_at(x: float, z: float) -> Vector3:
	## Corrente + movimento da água da onda (vai e vem; empurra para a praia na espuma).
	var p := Vector2(x, z)
	if not area.has_point(p):
		if not is_instance_valid(terrain.region):
			return Vector3.ZERO
		var margin := _sea_margin(p)
		if margin >= 40.0:
			var drift := _regional_dir()
			return current_at(x, z) + Vector3(drift.x, 0.0, drift.y) * _regional_wave(p, true)
		var edge := smoothstep(8.0, 38.0, 40.0 - margin)
		return _wave_velocity(x, z, _surface(p, edge), edge)
	return _wave_velocity(x, z, _surface(p, 1.0))


func _wave_velocity(x: float, z: float, w: Dictionary, edge := 1.0) -> Vector3:
	var dir: Vector2 = w["dir"]
	var de := maxf(float(w["depth"]), 0.05)
	var e: float = w["e"]
	var orb := e * sqrt(G / de) * cos(float(w["psi"])) * 0.5
	var bore := float(w["zone"]) * sqrt(G * de) * 0.35 * maxf(cos(float(w["psi"])), 0.0)
	var c := current_at(x, z)
	var land: float = w["land"]
	var back := -(dir * 0.8 * land * maxf(-sin(float(w["psi"])), 0.0))
	var wave := dir * (orb * (1.0 - land) + bore) + back
	return c + Vector3(wave.x, 0.0, wave.y) * edge


# ------------------------------------------------------------------ malhas e material

func _build_meshes() -> void:
	## Redistribui os vértices da faixa costeira para enxergar a frente
	## da onda de meio em meio metro perto da prancha, sem somar anéis.
	## Ela anda em saltos de 8 m, múltiplo do passo fino, então o miolo não "nada" ao mover.
	var sh: Shader = load("res://assets/shaders/water.gdshader")
	mat_near = ShaderMaterial.new()
	mat_near.shader = sh
	near = MeshInstance3D.new()
	near.name = "mar"
	near.mesh = _lod_mesh(near_size * 0.5, near_step, COARSE, FAR_R, true)
	near.material_override = mat_near
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	near.custom_aabb = AABB(Vector3(-FAR_R, -10, -FAR_R), Vector3(FAR_R * 2, 20, FAR_R * 2))
	add_child(near)
	# fundo do mar além do relevo (sem ele, fora do mapa a água fica "sem chão" e escurece de golpe)
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "fundo_mar"
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000, 4000)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.45, 0.38)
	fm.roughness = 1.0
	floor_mi.material_override = fm
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_mi.position = Vector3(area.get_center().x, minf(terrain.sea_floor, sea_level - 6.0) - 2.0, area.get_center().y)
	add_child(floor_mi)


const COARSE := 8.0
const FAR_R := 760.0


static func _axis(inner: float, fine: float, coarse: float, outer: float, surf := false) -> Array:
	## No surf, o passo da primeira sexta parte cai à metade, o da
	## última terça parte dobra. Os anéis ainda encaixam em múltiplos de 8.
	var pos: Array = [0.0]
	var x := 0.0
	var st := fine
	while x < outer:
		if x >= inner:
			st = minf(st * 1.18, coarse)
		elif surf:
			st = fine * (0.5 if x < inner / 6.0 else (2.0 if x >= inner * 2.0 / 3.0 else 1.0))
		x += st
		pos.append(x)
	var out: Array = []
	for i in range(pos.size() - 1, 0, -1):
		out.append(-float(pos[i]))
	out.append_array(pos)
	return out


static func _lod_mesh(inner: float, fine: float, coarse: float, outer: float, surf := false) -> ArrayMesh:
	var ax := _axis(inner, fine, coarse, outer, surf)
	var n := ax.size()
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(n * n)
	uvs.resize(n * n)
	var stp := PackedFloat32Array()
	stp.resize(n)
	for i in n:
		var a := float(ax[maxi(i - 1, 0)])
		var b := float(ax[mini(i + 1, n - 1)])
		# O anel mais fino resolve o lábio, sem ativar novas componentes
		# do vento ao se aproximar. O corte físico continua em `fine`.
		stp[i] = maxf(fine, (b - a) * 0.5)
	for iz in n:
		for ix in n:
			verts[iz * n + ix] = Vector3(ax[ix], 0, ax[iz])
			uvs[iz * n + ix] = Vector2(0.0, maxf(stp[ix], stp[iz]))
	var idx := PackedInt32Array()
	idx.resize((n - 1) * (n - 1) * 6)
	var k := 0
	for iz in n - 1:
		for ix in n - 1:
			var a := iz * n + ix
			var b := a + 1
			var c := a + n
			var d := c + 1
			idx[k] = a; idx[k + 1] = b; idx[k + 2] = c
			idx[k + 3] = b; idx[k + 4] = d; idx[k + 5] = c
			k += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _build_body() -> void:
	## Área da água (camada 16) para achar o que cai no mar e dar empuxo.
	var body := Area3D.new()
	body.name = "agua"
	body.collision_layer = 16
	body.collision_mask = 1 | 4 | 8 | 32 | 64 | 128
	body.monitorable = true
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(area.size.x, 40.0, area.size.y)
	cs.shape = bs
	cs.position = Vector3(area.get_center().x, sea_level - 19.0, area.get_center().y)
	body.add_child(cs)
	add_child(body)
	body.body_entered.connect(_on_body_entered)


func _on_body_entered(b: Node3D) -> void:
	if b is RigidBody3D and not _floaters.has(b.get_instance_id()):
		var f := Floater.new()
		f.name = "empuxo"
		b.add_child(f)
		_floaters[b.get_instance_id()] = true
		b.tree_exiting.connect(func() -> void: _floaters.erase(b.get_instance_id()))


func _push_uniforms() -> void:
	var m := mat_near
	m.set_shader_parameter("bake", bake_tex)
	m.set_shader_parameter("chop_k", chop_k)
	m.set_shader_parameter("chop_w", chop_w)
	m.set_shader_parameter("chop_d", chop_d)
	m.set_shader_parameter("wake_count", 0)
	m.set_shader_parameter("bake_origin", area.position)
	m.set_shader_parameter("bake_n", Vector2(nx, nz))
	m.set_shader_parameter("bake_cell", cell)
	m.set_shader_parameter("sea_level", sea_level)
	var rv := PackedVector4Array()
	var rp := PackedVector4Array()
	for i in MAX_RIPS:
		if i < rips.size():
			var r: Dictionary = rips[i]
			rv.append(Vector4((r["o"] as Vector2).x, (r["o"] as Vector2).y, (r["s"] as Vector2).x, (r["s"] as Vector2).y))
			rp.append(Vector4(r["w"], r["len"], r["v"], 0))
		else:
			rv.append(Vector4(0, 0, 0, 0))
			rp.append(Vector4(1, 0, 0, 0))
	m.set_shader_parameter("rips", rv)
	m.set_shader_parameter("rip_p", rp)
	m.set_shader_parameter("rip_count", rips.size())
	var pk := PackedVector4Array()
	for i in 4:
		pk.append(peaks[i] if i < peaks.size() else Vector4(0, 0, 1, 0))
	m.set_shader_parameter("peaks", pk)
	m.set_shader_parameter("peak_count", peaks.size())
	_push_waves()


func _push_waves() -> void:
	## O que muda com o clima: swell, fase somada, ondulação do vento.
	var m := mat_near
	m.set_shader_parameter("swell_w", Vector3(swell_w[0], swell_w[1], swell_w[2]))
	m.set_shader_parameter("swell_a", Vector3(swell_a[0], swell_a[1], swell_a[2]))
	m.set_shader_parameter("swell_off", Vector3(swell_off[0], swell_off[1], swell_off[2]))
	m.set_shader_parameter("chop_a", chop_a)
	m.set_shader_parameter("wind", wind)


# ------------------------------------------------------------------ quadro a quadro

func _process(delta: float) -> void:
	step(delta)


func connect_world_sea(material: ShaderMaterial) -> void:
	_world_sea = material
	_sync_window()


func _sync_window() -> void:
	# Uma janela compartilhada por ambos os materiais. Mantém folga para
	# deslocamento horizontal e para o último anel da grade adaptativa.
	var center := near.global_position
	if not _world_sea or center == _window_center:
		return
	_window_center = center
	var half := Vector2.ONE * (FAR_R - COARSE * 2.0)
	# Os 38 metros finais da malha suavizam a altura até o plano estadual.
	# A costura fica do lado de fora da área de nado e de empuxo.
	var clipped := area.grow(40.0).intersection(Rect2(Vector2(center.x, center.z) - half, half * 2.0))
	near.visible = clipped.size.x > 8.0 and clipped.size.y > 8.0
	var rect := Vector4(clipped.position.x, clipped.position.y, clipped.end.x, clipped.end.y) if near.visible else Vector4.ZERO
	_world_sea.set_shader_parameter("hole", rect)
	mat_near.set_shader_parameter("window", rect)


func _step_wakes(delta: float) -> void:
	if _wake_count <= 0:
		return
	var alive := 0
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for i in _wake_count:
		var wv: Vector4 = wakes[i]
		wv.z += delta
		if wv.z < 9.0:
			wakes[alive] = wv
			_wake_axis[alive] = _wake_axis[i]
			alive += 1
			# Mesmo raio de descarte rápido de water_surface.gdshaderinc.
			var radius := Vector2.ONE * (4.0 + 4.0 * wv.z)
			var p := Vector2(wv.x, wv.y)
			lo = lo.min(p - radius)
			hi = hi.max(p + radius)
	_wake_count = alive
	var bounds := Vector4(lo.x, lo.y, hi.x, hi.y) if alive else Vector4.ZERO
	var points := PackedVector4Array(wakes) if alive else PackedVector4Array()
	_sync_wakes(mat_near, bounds, points)
	if _world_sea:
		_sync_wakes(_world_sea, bounds, points)


func _sync_wakes(material: ShaderMaterial, bounds: Vector4, points: PackedVector4Array) -> void:
	material.set_shader_parameter("wake_count", _wake_count)
	if _wake_count > 0:
		material.set_shader_parameter("wake_bounds", bounds)
		material.set_shader_parameter("wakes", points)
		material.set_shader_parameter("wake_axis", _wake_axis)


func step(delta: float) -> void:
	t += delta
	if not _blend.is_empty():
		_blend["t"] = float(_blend["t"]) + delta
		var k := smoothstep(0.0, 1.0, clampf(float(_blend["t"]) / float(_blend["dur"]), 0.0, 1.0))
		var v: Vector3 = (_blend["a"] as Vector3).lerp(_blend["b"], k)
		_apply(v.x, v.y, v.z, true)
		if k >= 1.0:
			_blend = {}
	var mare: Dictionary = cfg.get("mare", {})
	var hours := Clock.minutes / 60.0 + float(mare.get("fase_horas", 0.0))
	tide = float(mare.get("amplitude", 0.45)) * sin(TAU * hours / float(mare.get("periodo_horas", 12.42)))
	_step_wakes(delta)
	# A ondulação pequena responde mais rápido que o swell de fundo. O
	# mesmo ganho entra em eval_wave e no shader, inclusive no espraiamento.
	var target := Weather.current.agitation if Weather.current else 0.0
	if target != _squall:
		_squall = move_toward(_squall, target, delta * 0.25)
		mat_near.set_shader_parameter("squall", _squall)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		var rig := cam.get_parent() as CameraRig
		if rig:
			focus = rig.focus
		else:
			focus = cam.global_position
			var fw := -cam.global_transform.basis.z
			if fw.y < -0.05:
				focus += fw * ((sea_level - focus.y) / fw.y)
	var center := Vector3(snappedf(focus.x, COARSE), 0, snappedf(focus.z, COARSE))
	if center != near.global_position:
		near.global_position = center
		_sync_window()
	if near.visible:
		mat_near.set_shader_parameter("ocean_time", t)
		mat_near.set_shader_parameter("tide", tide)
	if _world_sea:
		_world_sea.set_shader_parameter("ocean_time", t)
		_world_sea.set_shader_parameter("tide", tide)
	if _terrain_mat:
		_terrain_mat.set_shader_parameter("sea_level", sea_level + tide + 0.12)
	for i in range(_splashes.size() - 1, -1, -1):
		var s: Dictionary = _splashes[i]
		s["t"] = float(s["t"]) + delta
		if float(s["t"]) > 2.5:
			(s["node"] as Node).queue_free()
			_splashes.remove_at(i)


# ------------------------------------------------------------------ espuma, respingo e barcos

func add_wake(p: Vector3, strength := 1.0) -> void:
	## Ponto de espuma que se abre em anel (nadador, objeto caindo).
	_emit_wake(p, strength, Vector2.ZERO)


func board_wake(p: Vector3, velocity: Vector3, bank: float) -> void:
	## Rastro curto de água deslocada pela borda. A cava abre mais leque.
	var v := Vector2(velocity.x, velocity.z)
	if v.length() < 1.5:
		return
	_emit_wake(p, clampf(v.length() * 0.06 + absf(bank) * 0.35, 0.1, 0.78), v.normalized())


func _emit_wake(p: Vector3, strength: float, axis: Vector2) -> void:
	if _wake_count >= MAX_WAKES:
		wakes.pop_front()
		wakes.append(Vector4.ZERO)
		_wake_axis.remove_at(0)
		_wake_axis.append(Vector2.ZERO)
		_wake_count -= 1
	wakes[_wake_count] = Vector4(p.x, p.z, 0.0, strength)
	_wake_axis[_wake_count] = axis
	_wake_count += 1


func splash(p: Vector3, strength := 1.0) -> void:
	add_wake(p, clampf(strength, 0.3, 2.0))
	splash_fx(Vector3(p.x, height_at(p.x, p.z), p.z), strength)


func splash_fx(at: Vector3, strength := 1.0) -> void:
	## Só as gotas (o respingo de qualquer água: mar, rio, piscina).
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.explosiveness = 0.92
	ps.amount = int(clampf(24.0 * strength, 8, 80))
	ps.lifetime = 1.1
	ps.direction = Vector3(0, 1, 0)
	ps.spread = 38.0
	ps.initial_velocity_min = 1.6 * sqrt(strength)
	ps.initial_velocity_max = 4.2 * sqrt(strength)
	ps.gravity = Vector3(0, -G, 0)
	ps.scale_amount_min = 0.05
	ps.scale_amount_max = 0.16
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.93, 0.97, 1.0, 0.75)
	sm.vertex_color_use_as_albedo = true
	qm.material = sm
	ps.mesh = qm
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.9))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	ps.color_ramp = grad
	add_child(ps)
	ps.global_position = at
	ps.emitting = true
	_splashes.append({"node": ps, "t": 0.0})


func boat_step(v: Node3D, vel: Vector3, delta: float) -> Dictionary:
	## Lancha: quatro pontos do casco seguem a onda (arfagem e balanço com inércia), encalha no
	## raso, as ondas empurram e a proa deixa espuma. Devolve {"stop": bool}.
	var nxt := v.global_position + vel * delta
	var bow := v.global_transform.basis.z
	var probe := -bow if vel.dot(bow) < 0.0 else bow
	if water_depth_at(nxt.x + probe.x * 2.0, nxt.z + probe.z * 2.0) < 0.45:
		return {"stop": true}
	var drift := current_at(nxt.x, nxt.z) * delta
	nxt += drift
	var L := 2.4
	var W := 1.0
	var side := v.global_transform.basis.x
	var fz := v.global_transform.basis.z
	var hf := height_at(nxt.x + fz.x * L, nxt.z + fz.z * L)
	var hb := height_at(nxt.x - fz.x * L, nxt.z - fz.z * L)
	var hl := height_at(nxt.x + side.x * W, nxt.z + side.z * W)
	var hr := height_at(nxt.x - side.x * W, nxt.z - side.z * W)
	var mean := (hf + hb + hl + hr) * 0.25
	var st: Dictionary = v.get_meta("boat", {"y": mean, "vy": 0.0, "pitch": 0.0, "roll": 0.0})
	# mola + amortecimento (o casco tem massa)
	var target := mean - 0.35
	var acc := (target - float(st["y"])) * 14.0 - float(st["vy"]) * 4.0
	st["vy"] = float(st["vy"]) + acc * delta
	st["y"] = float(st["y"]) + float(st["vy"]) * delta
	var tp := atan2(hf - hb, L * 2.0)
	var trl := atan2(hl - hr, W * 2.0)
	st["pitch"] = lerpf(float(st["pitch"]), tp, clampf(delta * 3.0, 0.0, 1.0))
	st["roll"] = lerpf(float(st["roll"]), trl, clampf(delta * 3.0, 0.0, 1.0))
	v.global_position = Vector3(nxt.x, float(st["y"]), nxt.z)
	_boat_trail(st, nxt, Vector2(vel.x, vel.z), L)
	v.set_meta("boat", st)
	return {"stop": false, "pitch": float(st["pitch"]), "roll": float(st["roll"])}


func _boat_trail(st: Dictionary, pos: Vector3, travel: Vector2, half_length: float) -> void:
	# Amostra por distância para manter a esteira contínua em alta velocidade.
	var spd := travel.length()
	if spd <= 2.0:
		st.erase("wake_pos")
		return
	var axis := travel / spd
	var tail := Vector2(pos.x, pos.z) - axis * half_length
	var last: Vector2 = st.get("wake_pos", tail)
	var prev: Vector2 = st.get("wake_axis", axis)
	var dist := last.distance_to(tail)
	var strength := clampf(spd / 10.0, 0.3, 1.4)
	if not st.has("wake_pos") or dist > 9.0 or axis.dot(prev) < 0.0:
		# Um salto ou inversão não deve riscar uma linha através do casco.
		_emit_wake(Vector3(tail.x, 0, tail.y), strength, axis)
		st["wake_pos"] = tail
		st["wake_axis"] = axis
	elif dist >= 2.0:
		var stride := last.direction_to(tail) * 2.0
		for i in floori(dist * 0.5):
			last += stride
			_emit_wake(Vector3(last.x, 0, last.y), strength, axis)
		st["wake_pos"] = last
		st["wake_axis"] = axis


func car_step(v: Node3D, delta: float) -> float:
	## Carro na água: freia pela profundidade e afoga o motor acima de ~0,9 m.
	## Devolve o fator de velocidade (1 = seco, 0 = motor afogado).
	var p := v.global_position
	if not covers(p.x, p.z):
		return 1.0
	var dep := height_at(p.x, p.z) - p.y
	if dep <= 0.15:
		return 1.0
	if not v.has_meta("molhou"):
		v.set_meta("molhou", true)
		splash(p, 1.6)
	if dep > 0.9:
		v.set_meta("motor_afogado", true)
	if v.has_meta("motor_afogado"):
		return 0.0
	# Arrasto por segundo. Aplicar a fração da profundidade a cada quadro
	# fazia 16 cm de água travarem o carro quase instantaneamente.
	return exp(-delta * (0.55 + dep * dep * 7.5))
