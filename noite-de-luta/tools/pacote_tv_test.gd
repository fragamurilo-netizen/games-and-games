extends SceneTree
## Os pacotes de transmissão da Oficina: a ficha entra e sai igual, cada opção de cada campo desenha os gráficos todos
## até o fim, e o placar de qualquer modelo fica dentro da tela e longe dos botões de quem joga no toque.
## godot --headless --path . --script res://tools/pacote_tv_test.gd

const TV := preload("res://scripts/ui/fight2d/essential_tv.gd")
const Sheet := preload("res://tools/pacote_tv_sheet.gd")
const FRAMES := {"pc": Vector2(1600, 900), "deitado": Vector2(1000, 450), "em_pe": Vector2(600, 1298), "celular pequeno": Vector2(600, 1067), "tablet": Vector2(1100, 1400), "ultralargo": Vector2(1900, 800)}
## Comprimentos que já apertaram o placar: nome curto, composto e de seis partes.
const NAMES := [["Su", "Ye"], ["Topuria", "Holloway"], ["Nurmagomedov", "Van Steenis Junior"], ["De Sá e Albuquerque", "Sánchez de los Santos"]]

var _done := 0
var _bad := 0


## Chama o desenho de verdade e anota se ele chegou ao fim.
class Easel extends Sheet.Board:
	var through := 0
	var job := Callable()

	func _draw() -> void:
		if job.is_valid():
			job.call(self)
		else:
			super()
		through += 1


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, words: String) -> void:
	_done += 1
	if not ok:
		_bad += 1
		if _bad <= 30:
			print("  FALHOU: ", words)


func _run() -> void:
	AppSettings.sound = false
	_sheets()
	_scores()
	await _options()
	print("pacotes de TV: %d conferências, falhas: %d" % [_done, _bad])
	TvSkin.on_air = null
	quit(1 if _bad > 0 else 0)


## A ficha: limpa, completa, encolhida e de volta dá a mesma coisa; lixo não entra.
func _sheets() -> void:
	var fields := TvPackage.fields()
	for p: Array in TvPackage.presets():
		var d := TvPackage.clean(p[2])
		check(DesignSpec.clean(fields, p[2]) == p[2], "pacote pronto com chave ou valor que a ficha não conhece: " + str(p[0]))
		check(DesignSpec.full(fields, DesignSpec.trim(fields, d)) == DesignSpec.full(fields, d), "pacote muda ao encolher: " + str(p[0]))
		check(TvPackage.clean(JSON.parse_string(JSON.stringify(d))) == d, "pacote muda ao gravar: " + str(p[0]))
	for bad: Variant in [null, 3, "x", [], {"placar": "nave", "tamanho": "muito", "fundo": "azul", "numeros": 7, "nada": 1}, {"tamanho": 900.0, "vidro": -4}]:
		var d := TvPackage.clean(bad if bad is Dictionary else {})
		for k: String in d:
			check(not DesignSpec.field(fields, k).is_empty(), "sobrou chave estranha: " + k)
		check(str(d.get("placar", "barra")) != "nave" and float(d.get("tamanho", 1.0)) < 3.0, "valor fora do limite passou")
	check(TvSkin.of({}) == TvSkin.base() and not TvSkin.base().own, "sem pacote vale a transmissão do jogo")
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for n in 60:
		var d := DesignSpec.random(fields, rng, {})
		check(DesignSpec.clean(fields, d) == d, "sorteio fora da ficha: " + str(d))


## Todos os placares, em todos os cantos, tamanhos, telas e nomes: dentro da tela, e a folga pedida ao resto cobre ele.
func _scores() -> void:
	var ops := func(k: String) -> Array: return (DesignSpec.field(TvPackage.fields(), k).ops as Array).map(func(o: Array) -> Variant: return o[0])
	var big := DesignSpec.field(TvPackage.fields(), "tamanho")
	var probe := Control.new()
	for board: String in ops.call("placar"):
		for up: String in ops.call("altura"):
			for side: String in ops.call("lado"):
				for size: float in [float(big.min), 1.0, float(big.max)]:
					var skin := TvSkin.of({"placar": board, "altura": up, "lado": side, "tamanho": size, "fundo": "#101014"})
					TvSkin.on_air = skin
					for frame: String in FRAMES:
						var v: Vector2 = FRAMES[frame]
						for who: Array in NAMES:
							for more: bool in [false, true]:
								var d := {"a": skin.say(who[0]), "b": skin.say(who[1]), "r": 5, "rounds": 5, "clock": "0:08", "accent": UfcTv.RED, "na": "RUS", "nb": "RSA", "dur": 300,
									"full": [skin.say("Nome " + who[0]), skin.say("Nome " + who[1])], "ranks": ["C", "15"], "faces": [null, null], "title": more, "label": "ÚLTIMO ROUND"}
								if more:
									d.merge({"gas": [0.4, 0.2], "burst": [0.5, 0.5], "mine": 0})
								var box := TV.score(probe, v.x, v.y, d, 0.0, false)
								var where := "%s %s %s ×%.2f em %s, %s" % [board, up, side, size, frame, who[1]]
								check(box.has_area() and Rect2(Vector2.ZERO, v).encloses(box), "placar fora da tela: %s %s" % [where, box])
								if skin.high_up:
									# A folga do alto é a de quem joga no toque: lá o placar sobe mais e fica no meio.
									box = TV.score(probe, v.x, v.y, d, 0.0, true)
									check(Rect2(Vector2.ZERO, v).encloses(box), "placar de quem joga fora da tela: %s %s" % [where, box])
									check(box.end.y <= TV.head(v.x, v.y) + 1.0, "a folga do alto não cobre o placar: %s %s > %s" % [where, box.end.y, TV.head(v.x, v.y)])
								else:
									check(v.y - box.position.y <= TV.foot(v.x, v.y) + 1.0, "a folga do pé não cobre o placar: %s %s > %s" % [where, v.y - box.position.y, TV.foot(v.x, v.y)])
	probe.free()


## Uma opção por vez, e depois sorteios inteiros: cada gráfico desenha até o fim nas três telas.
func _options() -> void:
	var looks := []
	for f: Dictionary in TvPackage.fields():
		var base := {"fundo": "#121216"}
		for o: Array in f.get("ops", []):
			looks.append(["%s=%s" % [f.k, o[0]], base.merged({f.k: [o[0]] if f.ini is Array else o[0]}, true)])
		if f.has("min"):
			looks.append([f.k + " no mínimo", base.merged({f.k: f.min}, true)])
			looks.append([f.k + " no máximo", base.merged({f.k: f.max}, true)])
	for p: Array in TvPackage.presets():
		looks.append([p[0], TvPackage.clean(p[2])])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for n in 40:
		looks.append(["sorteio %d" % n, DesignSpec.random(TvPackage.fields(), rng, {})])
	var easels: Array[Easel] = []
	for frame: String in ["pc", "deitado", "em_pe"]:
		for what: String in Sheet.SCENES:
			var e := Easel.new()
			e.what = what
			e.size = FRAMES[frame]
			e.set_meta(&"frame", frame)
			root.add_child(e)
			easels.append(e)
	var at := [0.18, 9.0]
	for look: Array in looks:
		var skin := TvSkin.of(look[1])
		for e in easels:
			e.skin = skin
			e.t = at[hash(look[0]) % 2] if look[0] is String else 9.0
			e.through = 0
			e.queue_redraw()
		await process_frame
		for e in easels:
			check(e.through > 0, "%s não desenhou %s (%s)" % [look[0], e.what, e.get_meta(&"frame")])
	for e in easels:
		e.queue_free()
	await process_frame
