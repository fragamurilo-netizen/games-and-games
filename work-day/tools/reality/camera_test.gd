extends Node
## O diretor de câmera em números, sem tela: roda pedaços de vários dias em 1x e mede o que foi ao ar.
##   godot --headless --path . --fixed-fps 30 -- --tool=reality/camera_test --dias=3,6,9 --horas=9.5,13.5,18.5,22.5 --seg=70
## Vale para qualquer versão da câmera: só olha a lente (posição e abertura), os corpos e os sólidos da casa.
const Game = preload("res://scripts/reality/game.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
var FORTE := 0.34                      # conversa ou acontecimento que o programa não pode perder
const ASPECTO := 16.0 / 9.0
var g: Node
var n := {"quadros": 0, "alvo": 0, "alguem": 0, "cabeca": 0, "nuca": 0, "longe": 0, "solido": 0, "eixo": 0, "pares": 0, "privado": 0, "girando": 0}
var cuts := 0
var lens := PackedFloat32Array()       # duração de cada plano
var strong := {}                       # chave -> {txt, forca, visto: segundos, tempo: segundos no ar da casa}
var kinds := {}
var costas := {}
var fora := {}
var conf := {}                         # quem está no confessionário -> [visto, tempo]
var _ball := SphereShape3D.new()


func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func skip_to(t: float) -> void:
	g.skip_to = t
	while g.s.now < t - 1.0:
		if g.hud.cer.visible:
			g.hud.cer._end()
		if g.skip_to < 0.0:
			g.skip_to = t
		await get_tree().process_frame
	if g.hud.cer.visible:
		g.hud.cer._end()
	g.stop_skip()


## Onde a cabeça cai no quadro: x e y de -1 a 1 (y para cima), z = distância à frente. Fora se passar de 1.
func on_screen(h: Vector3) -> Vector3:
	var l: Vector3 = g.cam.cam.global_transform.affine_inverse() * h
	if l.z > -0.05:
		return Vector3(9, 9, -1)
	var t := tan(deg_to_rad(g.cam.cam.fov * 0.5))
	return Vector3(l.x / (-l.z * t * ASPECTO), l.y / (-l.z * t), -l.z)


func sees(i: int) -> bool:
	var a: Node3D = g.avatars[i]
	if not a.visible or not g.s.cast[i].in_house():
		return false
	var h: Vector3 = a.head_pos()
	var p := on_screen(h)
	return absf(p.x) < 0.98 and absf(p.y) < 0.98 and p.z > 0.2 and g.cam.sight.sees(g.cam.cam.global_position, h, [i])


func aim() -> int:
	## Quem o plano quer mostrar.
	var on: Array = g.cam._shot_on
	if g.s.convs.has(g.cam.conv_id):
		var c: Dictionary = g.s.convs[g.cam.conv_id]
		var sp: int = g.stage.speaker(c)
		if sp >= 0 and (sp in on or on.is_empty()):
			return sp
	return int(on[0]) if not on.is_empty() else g.cam.subject


func _ready() -> void:
	seed(int(arg("sorte", "11")))
	_ball.radius = 0.07
	FORTE = float(arg("forte", "0.34"))
	g = Game.new()
	add_child(g)
	g.skip_budget = 400000
	g.begin({"modo": "espectador", "seed": int(arg("seed", "7")), "regras": {"participantes": int(arg("part", "16")), "dias": 90}, "jogador": -1})
	while not g.avatars.values().all(func(a: Node3D) -> bool: return a.ready_body()):
		await get_tree().process_frame
	g.cam.sight.finish()
	g.s.happened.connect(func(e: Dictionary) -> void:
		if g.skip_to < 0.0 and not g.hud.cer.visible and g.s.audience.airtime(e) >= FORTE and not e["tipo"] in ["festa", "chegada", "voto", "paredao", "indicacao", "lider", "imune", "salvo", "eliminacao", "quarto_secreto"] and not e["d"].has("inter"):
			if e["tipo"] == "confessionario":          # o anúncio sai no fim: vale o que foi visto durante
				strong["e%d" % e["id"]] = {"txt": "confessionario %s" % [e["quem"]], "quem": [], "ate": -1.0, "forca": g.s.audience.airtime(e), "visto": conf.get(e["quem"][0], [0.0, 0.0])[0], "tempo": conf.get(e["quem"][0], [0.0, 0.0])[1]}
				conf.erase(e["quem"][0])
				return
			strong["e%d" % e["id"]] = {"txt": "%s %s" % [e["tipo"], e["quem"].slice(0, 2)], "quem": e["quem"].slice(0, 2), "ate": g.s.now + 5.0, "forca": g.s.audience.airtime(e), "visto": 0.0, "tempo": 0.0})
	for d: String in arg("dias", "3,6,9").split(","):
		for h: String in arg("horas", "9.5,13.5,18.5,22.5").split(","):
			await skip_to((float(d) - 1.0) * 1440.0 + float(h) * 60.0)
			g.speed = 1
			g.cam.set_mode(0)
			await run(float(arg("seg", "70")))
	report()
	preload("res://scripts/reality/leave.gd").close(get_tree())


func run(sec: float) -> void:
	for k in 45:                                  # o primeiro segundo e meio é do corpo voltando do pulo
		await get_tree().process_frame
	var t := 0.0
	var last: Transform3D = g.cam.cam.global_transform
	var held := 0.0
	var side := {}
	while t < sec:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		if g.hud.cer.visible:
			g.hud.cer._end()
			continue
		t += dt
		held += dt
		var c: Camera3D = g.cam.cam
		var now: Transform3D = c.global_transform
		var cut: bool = now.origin.distance_to(last.origin) > 0.45 or now.basis.z.dot(last.basis.z) < 0.93
		if not cut and now.basis.z.dot(last.basis.z) < cos(deg_to_rad(60.0) * dt):
			n["girando"] += 1
		last = now
		if cut:
			cuts += 1
			lens.append(held)
			held = 0.0
		var who := aim()
		n["quadros"] += 1
		kinds[g.cam._kind] = int(kinds.get(g.cam._kind, 0)) + 1
		var seen: Array = g.s.inside.filter(func(i: int) -> bool: return sees(i))
		if not seen.is_empty():
			n["alguem"] += 1
		if who >= 0:
			if who in seen:
				n["alvo"] += 1
			else:
				var hp := on_screen(g.avatars[who].head_pos())
				var fk := "%s %s %s" % [g.cam._kind, "quadro" if absf(hp.x) > 0.98 or absf(hp.y) > 0.98 else ("gente" if g.cam.sight.open_to(g.avatars[who].head_pos(), c.global_position) > 0.985 else "parede"), "anda" if g.avatars[who]._speed > 0.3 else ""]
				fora[fk] = int(fora.get(fk, 0)) + 1
			var hd: Vector3 = g.avatars[who].head_pos()
			var p := on_screen(hd)
			var top := on_screen(hd + Vector3(0, 0.17, 0))
			if who in seen and top.y > 1.0 and g.cam._kind != "extremo":
				n["cabeca"] += 1
			var to: Vector3 = c.global_position - hd
			to.y = 0.0
			var f: Vector3 = g.avatars[who].global_transform.basis.z
			f.y = 0.0
			if who in seen and to.length() > 0.1 and f.normalized().dot(to.normalized()) < -0.35:
				n["nuca"] += 1
				costas[g.cam._kind] = int(costas.get(g.cam._kind, 0)) + 1
			if who in seen and 0.24 / (2.0 * p.z * tan(deg_to_rad(c.fov * 0.5))) < 0.045:
				n["longe"] += 1
			if str(g.s.cast[who].act.get("id", "")) in ["banheiro", "passar_mal"]:
				n["privado"] += 1
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = _ball
		q.transform = Transform3D(Basis(), c.global_position)
		q.collision_mask = 1 << 20
		if not c.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			n["solido"] += 1
		# regra do eixo: num corte com as mesmas duas pessoas à vista, quem estava à esquerda continua à esquerda
		if cut:
			var pair := {}
			var cv: Dictionary = g.s.convs.get(g.cam.conv_id, {})
			if not cv.is_empty():
				var a := on_screen(g.avatars[cv["a"]].head_pos())
				var b := on_screen(g.avatars[cv["b"]].head_pos())
				# só conta quando a imagem deixa claro quem está de que lado
				if a.z > 0.0 and b.z > 0.0 and absf(b.x - a.x) > 0.15:
					pair = {"id": cv["id"], "s": signf(b.x - a.x)}
			if not pair.is_empty() and not side.is_empty() and pair["id"] == side["id"]:
				n["pares"] += 1
				if pair["s"] != side["s"]:
					n["eixo"] += 1
			side = pair
		for i: int in g.s.inside:
			var pc_: RefCounted = g.s.cast[i]
			if str(pc_.act.get("id", "")) == "confessionario" and g.s._trip_left(pc_) <= 0.0:
				if not conf.has(i):
					conf[i] = [0.0, 0.0]
				conf[i][1] += dt
				conf[i][0] += dt if i in seen else 0.0
		for k: int in g.s.convs:
			var v: Dictionary = g.s.convs[k]
			var d: Dictionary = Defs.db().inter_by[v["inter"]]
			var fo := float(d["forca"]) * (1.35 if not v["ok"] and d["cat"] in ["conflito", "romance"] else 1.0)
			if fo >= FORTE and not strong.has("c%d" % k) and g.s.now >= float(v["t0"]) and not g.stage.lights_out(v):
				strong["c%d" % k] = {"txt": "%s %s" % [v["inter"], [v["a"], v["b"]]], "quem": [v["a"], v["b"]], "ate": float(v["t1"]), "forca": fo, "visto": 0.0, "tempo": 0.0}
		for k: String in strong:
			var e: Dictionary = strong[k]
			if g.s.now <= float(e["ate"]):
				e["tempo"] += dt
				if e["quem"].any(func(i: int) -> bool: return i in seen and on_screen(g.avatars[i].head_pos()).z < 9.0):
					e["visto"] += dt
	lens.append(held)


func pc(k: String, of := "quadros") -> float:
	return 100.0 * float(n[k]) / maxf(1.0, float(n[of]))


func report() -> void:
	var sec := float(n["quadros"]) / 30.0
	lens.sort()
	var tot := 0.0
	for x: float in lens:
		tot += x
	var short := 0
	for x: float in lens:
		short += 1 if x < 1.2 else 0
	print("tempo medido: %.0f s, %d planos" % [sec, lens.size()])
	print("alvo no quadro e à vista: %.1f%%   alguém à vista: %.1f%%" % [pc("alvo"), pc("alguem")])
	print("plano: média %.1f s, meio %.1f s, menor que 1,2 s: %d   cortes por minuto: %.1f" % [tot / maxf(1.0, lens.size()), lens[lens.size() / 2], short, cuts / maxf(0.01, sec / 60.0)])
	print("lente em parede ou móvel: %.1f%%   cabeça cortada: %.1f%%   de nuca: %.1f%%   longe demais: %.1f%%   giro rápido: %.1f%%" % [pc("solido"), pc("cabeca"), pc("nuca"), pc("longe"), pc("girando")])
	print("pulos de eixo: %d em %d cortes com a mesma dupla" % [n["eixo"], n["pares"]])
	print("banheiro no ar: %.1f%%" % pc("privado"))
	var l: Array = strong.values().filter(func(e: Dictionary) -> bool: return e["tempo"] > 1.0)
	var ok: Array = l.filter(func(e: Dictionary) -> bool: return e["visto"] >= minf(2.0, e["tempo"] * 0.5))
	var w := 0.0
	var wt := 0.0
	for e: Dictionary in l:
		wt += e["forca"]
		if e in ok:
			w += e["forca"]
	print("acontecimentos fortes: %d, no ar %d (%.0f%%), pesados pela força %.0f%%" % [l.size(), ok.size(), 100.0 * ok.size() / maxf(1.0, l.size()), 100.0 * w / maxf(0.01, wt)])
	for e: Dictionary in l:
		if not e in ok:
			print("  perdido: %s (%.2f), visto %.1f de %.1f s" % [e["txt"], e["forca"], e["visto"], e["tempo"]])
	var ks := kinds.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return kinds[a] > kinds[b])
	print("tipos de plano: ", ", ".join(ks.map(func(k: String) -> String: return "%s %.0f%%" % [k if k != "" else "(nenhum)", 100.0 * kinds[k] / maxf(1.0, n["quadros"])])))
	if g.cam.get("tv") != null:
		print("motivos dos cortes: ", g.cam.tv.motivos)
	if arg("fora", "") != "":
		print("alvo fora, por tipo de plano: ", fora)
		print("de nuca, por tipo de plano: ", costas)
	var good: bool = pc("alvo") > 85.0 and pc("solido") < 1.0 and n["privado"] == 0
	print("OK" if good else "FALHA")
