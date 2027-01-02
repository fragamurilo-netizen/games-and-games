extends SceneTree
## godot --headless --script res://tools/ufc_fightwear_probe.gd
## Verificação de dados, sem renderizar nem animar os atletas reais.
const Wear := preload("res://scripts/generation/ufc_fightwear.gd")
const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")
var errors := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		if errors <= 15:
			printerr("Uniformes · ",label)


func _audit(w: GameWorld, label: String, public: Dictionary) -> void:
	var active := 0
	var women := 0
	var old := 0
	var titles := 0
	var other := 0
	var rng := w.rng.state
	var chosen: Fighter
	var seen := {}
	for value: Fighter in w.fighters.values():
		if not value.vida.has("real"):
			continue
		var key := RealPhotos.slug(value.first, value.last)
		var info := Wear.profile(w,value)
		if not public.has(key):
			_check(info.is_empty(),"Outra organização " + key)
			continue
		_check(not seen.has(key),"Identidade duplicada " + key)
		seen[key] = true
		if public[key].status == "ativo":
			active += 1
			if value.division.begins_with("F"):
				women += 1
			_check(Promotions.on_roster(w,value),"Contrato " + key)
			chosen = value
		elif Leagues.signed(value):
			other += 1
			_check(info.is_empty(),"Já transferido " + key)
			continue
		else:
			old += 1
		_check(not info.is_empty(), "Perfil %s %s %s" % [key,value.promo,value.league])
		if info.is_empty():
			continue
		var visual := value.look.duplicate(true)
		var kit := Wardrobe.fight_kit(w,value)
		var plain := Wardrobe.fight_kit(w,value,true)
		_check(plain.cut == int(info.corte) and plain.pattern == int(info.estampa),"Detalhes " + key)
		_check(plain.color == Color(String(info.cor)) and plain.trim == Color(String(info.detalhe)),"Cores " + key)
		# Peça comum é tom sobre tom. A tinta da tabela só vale nas peças de coleção com o nome.
		_check(plain.thread == (Color(String(info.tinta)) if info.has("colecao") else Wardrobe.tonal(plain.color)),"Tinta " + key)
		_check(plain.label == KitLabel.text_of(value) and not plain.label.is_empty() and not KitLabel.strokes(plain.label).is_empty(),"Nome no calção " + key)
		_check(visual==value.look,"Visual alterado " + key)
		if key == "alex-pereira":
			# Desde a 4.18 o calção dele segue as fotos de luta enviadas pelo dono, não o retrato oficial.
			_check(plain.color == Color("1b1d24") and plain.cut == 6,"Grafite, vale-tudo")
			value.look.sh_c = 4
			_check(Wardrobe.fight_kit(w,value,true).color == Wardrobe.SHORTS_COLORS[4],"Edição de visual legado")
			value.look = visual
		if w.champions.get(value.division,-1)==value.id:
			titles += 1
			_check(kit.title and kit.trim == Color("e2b558"),"Cinturão " + key)
			_check(kit.color == Color(String(info.get("titulo","151620"))),"Cor de campeão " + key)
		else:
			_check(plain==kit and not kit.title,"Kit pessoal " + key)
	_check(active==685 and women==106 and titles==11 and old+other==21 and seen.size()==706, "Cobertura")
	_check(w.rng.state==rng,"Semente")
	print("%s · %d ativos · %d femininos · %d títulos · %d antigos · %d transferidos" % [label,active,women,titles,old,other])
	if chosen == null:
		return
	var f := chosen
	var before := f.look.duplicate(true)
	var holder: int = w.champions[f.division]
	w.champions[f.division] = f.id
	f.look.merge({"sh_c":4,"sh_t":5,"kit_cut":7,"sh_d":1,"sh_print":9,"sh_ink":6,"sh_fabric":4,"sh_thread":2,"sh_title":2},true)
	var edit := Wardrobe.fight_kit(w,f)
	_check(edit.color==Wardrobe.SHORTS_COLORS[4] and edit.trim==Wardrobe.SHORTS_COLORS[5] and edit.thread==Wardrobe.SHORTS_COLORS[6],"Editor de cores")
	_check(edit.cut==7 and edit.fabric==4 and edit.pattern==9 and edit.stripe and not edit.band and edit.width>1.8,"Corte manual")
	f.look.sh_title = 1
	_check(Wardrobe.fight_kit(w,f).color==Color("f3efe4"),"Branco e ouro")
	f.look = before
	w.champions[f.division] = holder
	# Desde a 4.63 o personagem do mundo fictício veste as cores do atleta que o inspirou (pedido do dono, 02/01/2027).
	var worn := Wear.profile(w,f)
	w.event_counters["_mirror"] = 1
	_check(not worn.is_empty() and Wear.profile(w,f)==worn,"Cores no mundo fictício")
	w.event_counters.erase("_mirror")
	f.promo["org"] = "pfl"
	_check(Wear.profile(w,f).is_empty(),"Mudança de organização")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AppSettings.real_ufc = true
	AppSettings.world_real = true
	var profiles: Dictionary = DataDB._load(RealWorld.UFC_PROFILES).atletas
	var catalog: Dictionary = DataDB._load(Wear.SOURCE).atletas
	# Quem já saiu da lista oficial (Jon Jones) pode continuar com a roupa cadastrada.
	_check(profiles.keys().all(func(k: String) -> bool: return catalog.has(k)),"Cadastro")
	for key: String in profiles:
		_check(catalog.has(key),"Slug " + key)
		if not catalog.has(key):
			continue
		var row: Dictionary = catalog[key]
		_check(Color.html_is_valid(row.cor) and Color.html_is_valid(row.detalhe) and Color.html_is_valid(row.tinta),"RGB " + key)
		_check(row.corte>=0 and row.corte<Wardrobe.CUTS.size() and row.estampa>=0 and row.estampa<Wardrobe.PRINTS.size(),"Índices " + key)
	_check(catalog["sean-omalley"].cor=="ed468a" and catalog["weili-zhang"].cor=="ce1329","Grafias especiais")
	_audit(WorldEditorBase.build_now(),"Editor",profiles)
	WorldEditorBase.release()
	RealWorld.pending = true
	var w := Career.new_career("Equipe", "TST", "BRA", "Recife", Color.RED, Color.BLUE, 250000, 2027)
	_audit(w,"Carreira",profiles)
	w = null
	AppSettings.world_real = false
	var mirrored := WorldEditorBase.build_now()
	var covered := 0
	var dressed := 0
	for value: Fighter in mirrored.fighters.values():
		if not value.vida.has("espelho"):
			continue
		covered += 1
		# As cores vêm do atleta que inspirou. O nome no pano é o do personagem, e nenhuma marca real entra.
		var info := Wear.profile(mirrored,value)
		_check(Wear.profile(null,value)==info,"Espelho com e sem mundo " + value.display_name())
		_check(not catalog.has(RealPhotos.slug(value.first,value.last)),"Nome real no espelho " + value.display_name())
		if info.is_empty():
			continue
		dressed += 1
		var model := OwnStyle.key(value)
		_check(info==catalog.get(model,{}),"Cores do espelho " + model)
		var visual := value.look.duplicate(true)
		var kit := Wardrobe.fight_kit(mirrored,value,true)
		_check(kit.label==KitLabel.text_of(value),"Nome no calção do espelho " + model)
		_check(String(kit.label).is_empty() or not String(kit.label).to_lower() in model.split("-"),"Sobrenome real no calção " + model)
		_check(KitBrands.of(mirrored,value).is_empty(),"Marca no calção do espelho " + model)
		_check(visual==value.look,"Visual alterado no espelho " + model)
	_check(covered >= 706 and dressed >= 685 and MirrorWorld.is_mirror(mirrored),"Modo espelho")
	print("Espelho · %d atletas conferidos · %d com as cores de quem inspirou" % [covered,dressed])
	WorldEditorBase.release()
	print("Uniformes · falhas ",errors)
	quit(int(errors>0))
