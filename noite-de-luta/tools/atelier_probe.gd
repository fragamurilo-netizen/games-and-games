extends SceneTree
## godot --headless --path . --script res://tools/atelier_probe.gd
## Exercita os dois desenhos, o arquivo de elenco e o save da carreira.

var failures := 0
var segments := 0
var drawings := 0
var slots := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		if failures < 9:
			push_error(why)
		failures += 1


func _initialize() -> void:
	call_deferred("_run")


func _panels(card: BodyView) -> void:
	_check(Wardrobe.PANELS.size() == Wardrobe.PRINTS.size(), "Estampa sem painel")
	_check(Wardrobe.SHORTS_COLOR_NAMES.size() == Wardrobe.SHORTS_COLORS.size(), "Nome de cor ausente")
	_check(Wardrobe.CUTS.size() == Wardrobe.CUT_IDS.size() and Wardrobe.CUTS.size() == Wardrobe.BLOCKS.size(), "Molde sem nome")
	for id: int in Wardrobe.INLAYS:
		_check(id < Wardrobe.PANELS.size(), "Recorte sem estampa")
		for patch: Array in Wardrobe.INLAYS[id]:
			_check(patch.size() >= 3 and patch[0] > 0 and patch[0] <= 1, "Faixa sem área")
			for pair: Vector4 in patch.slice(1):
				_check(pair.is_finite() and pair == pair.clampf(0.0,0.999), "Recorte fora do molde")
	var seen := {}
	# A ficha interpola quatro vizinhos. A arte precisa caber dentro
	# dos dois lados, com a mesma orientação em relação à costura.
	var grid := []
	for j in 4:
		var row := []
		for i in 5:
			row.append([Vector2(i * 0.25, j / 3.0), Color.WHITE])
		grid.append(row)
	for index in Wardrobe.PRINTS.size():
		var panel: Array = Wardrobe.PANELS[index]
		var label: String = Wardrobe.PRINTS[index]
		# Camuflado, tigrado e respingo são só mancha: a arte está nos recortes, sem costura desenhada.
		var art := [panel, Wardrobe.INLAYS.get(index, [])]
		_check((panel.is_empty() and art[1].is_empty()) == (index == 0), label + " sem desenho")
		_check(not seen.has(hash(art)), label + " duplicada")
		seen[hash(art)] = true
		for line: Vector4 in panel:
			_check(Vector2(line.x, line.y).distance_to(Vector2(line.z, line.w)) > 0.001, label + " com segmento vazio")
			for uv: Vector2 in [Vector2(line.x, line.y), Vector2(line.z, line.w)]:
				var inside := uv.is_finite() and uv.x > 0 and uv.x < 1 and uv.y >= 0 and uv.y < 1
				_check(inside, label + " fora do tecido")
				if inside:
					_check(card._textile(grid, 1, uv.x, uv.y).is_equal_approx(uv), label + " deslocada na ficha")
					_check(card._textile(grid, -1, uv.x, uv.y).is_equal_approx(Vector2(1.0 - uv.x, uv.y)), label + " deslocada no espelho")
			segments += 1


func _saved(w: GameWorld, f: Fighter) -> void:
	var original := f.look.duplicate(true)
	for key: String in Wardrobe.STORED:
		f.look.erase(key)
	var bank := {}
	var regular := []
	for i in 3:
		if i == 1:
			f.look.kit_color = 3 # elenco anterior à escolha de cor do calção
		elif i == 2:
			f.look.merge(Wardrobe.collection_kit("Costa"), true)
			f.look.merge({"outfit":4, "sh_ink":18, "sh_thread":2, "kit_color":6}, true)
		var kit := Wardrobe.fight_kit(w, f, true)
		var snap := Wardrobe.snapshot(f.look, kit)
		_check(snap.size() == Wardrobe.STORED.size() and snap.has_all(Wardrobe.STORED), "O conjunto incluiu dados alheios à roupa")
		regular.append(kit)
		bank[str(i + 1)] = snap
		f.look.sh_saved = bank
	_check(bank["1"].kit_color == -1 and bank["1"].sh_c == -1, "Escolha automática virou uma cor fixa")
	_check(bank["2"].sh_c == -2 and bank["2"].kit_color == 3, "Perdeu a cor antiga do calção")
	_check(bank["3"].sh_walk == f.look.sh_walk and bank["3"].outfit == 4 and bank["3"].kit_color == 6, "Perdeu a roupa de apresentação")
	var row := {}
	RosterLook.write(row, f)
	var saved := Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
	var imported := Fighter.from_dict(f.to_dict())
	imported.look.clear()
	RosterLook.apply(JSON.parse_string(JSON.stringify(row)), imported)
	for copy: Fighter in [saved, imported]:
		var restored: Dictionary = copy.look.get("sh_saved", {})
		_check(restored.size() == 3, "O elenco ou a carreira perdeu conjuntos")
		for i in 3:
			var slot := str(i + 1)
			var snap: Dictionary = restored.get(slot, {})
			for key: String in Wardrobe.STORED:
				_check(int(snap.get(key, -100)) == int(bank[slot][key]), "Conjunto %s perdeu %s" % [slot, key])
			copy.look.merge(snap, true)
			_check(Wardrobe.fight_kit(w, copy, true) == regular[i], "A roupa %s mudou na restauração" % slot)
			slots += 1
	# Um metadado desconhecido não invalida a roupa. Um campo ausente,
	# não numérico ou infinito não deve resultar em roupa parcial.
	var bad := bank.duplicate(true)
	bad["1"].erase("sh_walk")
	bad["2"].sh_thread = INF
	bad["3"].merge({"sh_print":999, "sh_ink":-70, "sh_thread":-9, "hs":4}, true)
	bad["4"] = bank["2"]
	var clean := RosterLook._controls({"sh_saved":bad})
	var accepted: Dictionary = clean.get("sh_saved", {})
	_check(accepted.keys() == ["3"], "Conjunto incompleto ou espaço inexistente aceito")
	if accepted.has("3"):
		var third: Dictionary = accepted["3"]
		_check(third.sh_print == Wardrobe.PRINTS.size() - 1 and third.sh_ink == -1 and third.sh_thread == 0 and not third.has("hs"), "Filtro do elenco não respeitou os limites")
	f.look = original


func _collection(w: GameWorld, f: Fighter) -> void:
	var original := f.look.duplicate(true)
	for label: String in Wardrobe.COLLECTION:
		var item := Wardrobe.collection_kit(label)
		var choice: Array = Wardrobe.COLLECTION[label]
		_check(choice.size() == Wardrobe.KIT_KEYS.size(), label + " incompleto")
		_check(item == RosterLook._controls(item), label + " usa um valor fora do catálogo")
		for i in Wardrobe.KIT_KEYS.size():
			_check(item.get(Wardrobe.KIT_KEYS[i]) == choice[i], label + " trocou campos do conjunto")
		f.look.merge(item, true)
		var kit := Wardrobe.fight_kit(w, f)
		_check(kit.color == Wardrobe.SHORTS_COLORS[choice[0]] and kit.trim == Wardrobe.SHORTS_COLORS[choice[1]], label + " mudou de cor")
		_check(kit.cut == choice[2] and Wardrobe.design_of(w, f) == choice[3] and kit.pattern == choice[4] and kit.fabric == choice[5], label + " mudou de desenho")
		_check(kit.stripe == (choice[3] in [1, 3]) and kit.band == (choice[3] in [2, 3]), label + " alterou a faixa ou o cós")
		_check(kit.thread == kit.trim and kit.width == 1.0, label + " perdeu a linha padrão")
		_check(kit.title and int(item.sh_title) == 2, label + " não vestiu o campeão")
	f.look.sh_title = 0
	f.look.sh_ink = 18
	var gold := Wardrobe.fight_kit(w, f)
	_check(gold.title and gold.thread == gold.trim and gold.trim != Wardrobe.SHORTS_COLORS[18], "Cor pessoal por cima da linha de campeão")
	_check(Wardrobe.fight_kit(w, f, true).thread == Wardrobe.SHORTS_COLORS[18], "A roupa de campeão apagou a tinta pessoal")
	f.look.sh_title = 1
	var white := Wardrobe.fight_kit(w, f)
	_check(white.thread == white.trim and white.color != gold.color, "Segundo uniforme de campeão ignorado")
	f.look.merge({"sh_title":2, "sh_d":4, "sh_ink":-1, "kit_color":6}, true)
	var flag := Wardrobe.flag_colors(f.nation)
	var walk := Rig2D.from_fighter(w, f, 1.0)
	_check(walk.shorts == flag[0] and walk.trim == flag[1] and walk.kit_thread == flag[1], "Cores da bandeira divergentes")
	_check(Wardrobe.walk_colors(w, f, walk)[0] == Wardrobe.COLORS[6], "A cor de entrada pessoal não chegou ao campeão")
	f.look = original


## Mede o primeiro vértice pintado na malha efetiva da luta. Se a cor
## for ignorada ele não aparece. Ao engrossar a linha ele se afasta do eixo.
func _print_vertex(r: Rig2D) -> Vector2:
	r._prep()
	r._ink_ready()
	r.pose = {"nl_h":64.0, "nl_k":31.0, "fold_nl":0.04, "vent_nl":0.025}
	var j := r.joints(126.0, 523.0, 88.0)
	r._ol = 0.86
	r._leg(j, "nl", Vector2.ZERO, r.skin, 1.0, j.U)
	r._shorts_leg(j, "nl", Vector2.ZERO, 1.0, j.U)
	r._ol = 0.0
	r._mp.clear()
	r._mu.clear()
	r._mc.clear()
	r._shorts_leg(j, "nl", Vector2.ZERO, 1.0, j.U)
	var point := Vector2.INF
	var count := 0
	var ok := r._mp.size() == r._mc.size() and r._mp.size() == r._mu.size()
	for i in r._mc.size():
		var pigment := r._mc[i]
		ok = ok and r._mp[i].is_finite()
		if pigment.a > 0.1 and Color(pigment, 1.0).is_equal_approx(r.kit_thread):
			if count == 0:
				point = r._mp[i]
			count += 1
	_check(ok, "Malha inválida no calção")
	# Camuflado e tigrado não têm linha, só mancha.
	_check(count >= Wardrobe.PANELS[r.kit_pattern].size() and (count == 0) == Wardrobe.PANELS[r.kit_pattern].is_empty(), "Estampa ausente ou aplicada sobre peça lisa")
	drawings += 1
	return point


func _render(w: GameWorld, f: Fighter, card: BodyView) -> void:
	f.look.merge({"sh_c":0, "sh_t":1, "sh_ink":18, "sh_title":2, "sh_d":3}, true)
	for pattern in Wardrobe.PRINTS.size():
		var vertices := PackedVector2Array()
		for stroke in Wardrobe.WEIGHTS.size():
			f.look.merge({"sh_print":pattern, "sh_thread":stroke, "kit_cut":pattern % Wardrobe.CUTS.size(), "sh_fabric":pattern % Wardrobe.FABRICS.size()}, true)
			var kit := Wardrobe.fight_kit(w, f)
			var width := float(kit.width)
			_check((stroke == 0 and width > 0.0 and width < 1.0) or (stroke == 1 and is_equal_approx(width, 1.0))
				or (stroke == 2 and width > 1.0), "A linha não respeita a ordem fino, regular e largo")
			var r := Rig2D.from_fighter(w, f, -1.0 if f.is_female() else 1.0)
			card.set_fighter(w, f)
			_check(kit.thread == Wardrobe.SHORTS_COLORS[18] and kit.thread != kit.trim, "A linha ignorou a cor independente")
			_check(r.kit_thread == kit.thread and card.kit_thread == kit.thread and r.kit_pattern == pattern and card.kit_pattern == pattern, "Ficha e luta com estampas diferentes")
			_check(r.kit_width == kit.width and card.kit_width == kit.width, "Espessura não chegou aos desenhos")
			_check(r.kit_cut == Wardrobe.CUT_IDS[card.kit_cut] and r.kit_fabric == card.kit_fabric, "Corte ou tecido diferente na ficha")
			vertices.append(_print_vertex(r))
		if not Wardrobe.PANELS[pattern].is_empty():
			var first := vertices[1] - vertices[0]
			var second := vertices[2] - vertices[1]
			_check(first.length() > 0.01 and first.dot(second) > 0.0, "Espessura da linha sem progressão em " + Wardrobe.PRINTS[pattern])


func _auto_gear(w: GameWorld, athlete: Fighter) -> void:
	var r := Fighter.from_dict(athlete.to_dict())
	var chosen := {}
	var state := w.rng.state
	for style: String in ["boxe","muay_thai","kickboxing","wrestling","bjj","sambo"]:
		r.base = style
		r.look = {}
		for i in 72:
			r.id = 8000+i
			var model := Wardrobe.fight_kit(w,r,true)
			_check(Wardrobe.fight_kit(w,r,true) == model, "Uniforme instável em " + style)
			chosen[model.cut] = true
		r.look = {"kit_cut":1,"sh_print":3,"sh_fabric":2,"sh_c":4,"sh_t":5}
		var legacy := Wardrobe.fight_kit(w,r,true)
		_check(legacy.cut == 1 and legacy.pattern == 3 and legacy.fabric == 2, "O corte automático sobrescreveu um conjunto legado")
	_check(chosen.size() == Wardrobe.CUTS.size(), "Há moldes fora da seleção automática")
	_check(state == w.rng.state, "A escolha por estilo deslocou o sorteio da carreira")


func _run() -> void:
	var card := BodyView.new()
	_panels(card)
	var w := GameWorld.new()
	w.rng.seed = 240
	for division: String in ["M77", "F57"]:
		var f := FighterGenerator.make(w, division, 75.0, 28, false, "BRA")
		var state := w.rng.state
		w.champions[division] = f.id
		_auto_gear(w,f)
		_saved(w, f)
		_collection(w, f)
		w.champions.erase(division)
		_render(w, f, card)
		_check(state == w.rng.state, "A roupa consumiu o sorteio da carreira")
	card.free()
	print("Ateliê • %d conjuntos • %d segmentos • %d restaurações • %d desenhos • %d falhas" % [Wardrobe.COLLECTION.size(), segments, slots, drawings, failures])
	quit(int(failures > 0))
