extends SceneTree
## godot --headless --script res://tools/photo_calibration_probe.gd
## Somente adultos fictícios, guias e proporções sintéticas. Sem tráfego de rede.
const Study := preload("res://scripts/generation/photo_reference.gd")
const Source := preload("res://scripts/generation/photo_source.gd")
var errors := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		push_error(what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 452
	var img := Image.create(500, 500, false, Image.FORMAT_RGBA8)
	img.fill(FaceGen.SKIN_COLORS[3])
	for x in [200, 300]:
		img.fill_rect(Rect2i(x - 4, 196, 9, 9), Color.BLACK)
	var front := Study.new(img, false)
	_check(PhotoModel.ready(), "Calibração disponível")
	var ratios := {}
	var cal := PhotoModel._cal
	for i in cal.ratios.size():
		ratios[cal.ratios[i]] = float(cal.real.mean[i]) + float(cal.real.std[i]) * (1.15 if i % 2 else -0.81)
	front.auto = {"quality":0.88, "ratios":ratios}
	front.confirmed[4] = true
	front.excluded[9] = true
	var other: Image = img.duplicate()
	other.fill_rect(Rect2i(1, 2, 8, 4), Color.WHITE)
	var profile := Study.new(other, false, true)
	profile.points[5].x += 13.0
	profile.points[7].x += 18.0
	profile.confirmed = {2:true, 3:true}
	var mask := Image.create(320, 500, false, Image.FORMAT_RGBA8)
	mask.fill(Color.TRANSPARENT)
	for rect: Rect2i in [Rect2i(139,10,42,480), Rect2i(88,104,144,42), Rect2i(117,146,86,84), Rect2i(111,230,98,55)]:
		mask.fill_rect(rect, Color.WHITE)
	var body := Study.new(mask, true)
	body.confirmed = {5:true, 7:true, 8:true}
	for division: String in ["M77", "F57"]:
		for boxing: bool in [false, true]:
			var f := FighterGenerator.make(w, division, 73.0, 28, false, "BRA")
			w.fighters[f.id] = f
			if boxing:
				f.look.bx_div = 2
			var original := f.look.duplicate(true)
			var rng := w.rng.state
			var face := Study.combine([front, profile, front], f, 0.85, w, {}, true)
			var alone := Study.combine([front], f, 0.85, w, {}, true)
			var phys := Study.combine([body], f, 1.0, w, {}, true)
			_check(face.count == 2 and face.changes.an_chin == alone.changes.an_chin, "Separar altura e perfil")
			var report: Dictionary = face.calibration
			_check(report.profile == 2 and report.front > 0 and report.after < report.before, "Melhoria prevista nas proporções frontais")
			var fx: Dictionary = face.changes.fxf
			_check(fx.chin_pad > 1.0 and fx.nose_tip_projection > 1.0, "Profundidade lateral")
			_check(not fx.has("nose_w") and not fx.has("eye_h"), "Guia manual e medida retirada prevalecem")
			_check(phys.calibration.body == 7 and phys.calibration.after < phys.calibration.before, "Sete larguras calibradas")
			_check(f.look == original and w.rng.state == rng, "Comparar não grava nem altera a carreira")
			f.look.merge(face.changes, true)
			f.look.merge(phys.changes, true)
			var saved := Fighter.from_dict(f.to_dict().duplicate(true))
			var rig := Rig2D.from_fighter(w, saved, 1.0)
			_check(rig.boxing == boxing, "Modalidade mantida")
			var holder := Node3D.new()
			var mesh := Human3D.make(rig, holder)
			_check(mesh.shape_pos.size() > 500 and HumanFit.face_goal(rig.face).size() == 22, "Mesma ficha no desenho e na malha")
			holder.free()
			var row := {}
			RosterLook.write(row, saved)
			_check(row.visual.fxf == fx and row.visual.has("an_lower"), "Exportação do físico e do rosto")
			var clean := RosterLook._controls({"fxf":{"jaw":42, "eye_h":NAN, "fw":"2", "nose_len":[], "muscle":0.88}})
			_check(clean == {"fxf":{"jaw":1.25}}, "Lista branca e limites do elenco")
			print("[foto] ", division, " ", "BOXE" if boxing else "MMA", " • erro frontal %.3f → %.3f • larguras %.1f%% → %.1f%%" % [report.before, report.after, phys.calibration.before*100, phys.calibration.after*100])
			if not boxing:
				_local(w, f, img, front)
	print("[foto] Falhas ", errors)
	quit(int(errors != 0))


func _local(w: GameWorld, f: Fighter, img: Image, ref: Study) -> void:
	_check(RealPhotos.save_portrait(w, f, img, Rect2i(0, 0, 500, 500)) == "", "Retrato fictício salvo")
	var local := Source.saved(w, f)
	_check(not local.is_empty() and not local.static_only and local.credit == "Galeria pessoal", "Referência particular")
	var portraits := root.get_node("Portraits")
	var style := AppSettings.portrait_style
	AppSettings.portrait_style = "realista"
	_check(portraits.call("spec_of", w, f).has("photo_path"), "Retrato particular visível por padrão")
	f.look.drawn_portrait = 1
	_check(not portraits.call("spec_of", w, f).has("photo_path") and RealPhotos.has_photo(f, w), "Desenho aceito não apaga a referência")
	f.look.erase("drawn_portrait")
	AppSettings.portrait_style = style
	var draft := Fighter.from_dict(f.to_dict().duplicate(true))
	_check(Source.saved(w, draft).is_empty() and Source.saved(w, draft, true) == local, "Só aceitar rascunho explícito")
	var outside := GameWorld.new()
	var other := Fighter.from_dict(f.to_dict().duplicate(true))
	other.vida.erase("portrait_key")
	outside.fighters[f.id] = other
	_check(Source.saved(outside, draft, true).is_empty(), "ID repetido não basta")
	f.vida.real = true
	_check(Source.saved(w, f).static_only and Study.combine([ref], f, 1.0, w, {}, true).changes.is_empty(), "Ficha pública aceita apenas retrato estático")
	f.vida.erase("real")
	RealPhotos.remove(f)
	# Simula um arquivo já existente com crédito, sem usar nomes ou imagens reais.
	var sample := Fighter.from_dict(f.to_dict().duplicate(true))
	sample.first = "Amostra"
	sample.last = Crypto.new().generate_random_bytes(12).hex_encode()
	sample.vida.erase("portrait_key")
	sample.vida.real = true
	sample.look.drawn_portrait = 1
	outside.fighters[sample.id] = sample
	var meta := {"credit":"Imagem sintética", "source":"teste", "page":""}
	_check(RealPhotos.save_for(sample.first, sample.last, img, Rect2i(0, 0, 500, 500), meta).is_empty(), "Guardar arquivo sintético com crédito")
	var record := Source.saved(outside, sample)
	_check(record.get("static_only", false) and record.get("credit") == meta.credit and RealPhotos.show_photo(sample, outside), "Crédito preservado na revisão estática")
	_check(Source.saved(w, sample).is_empty(), "O mesmo ID da carreira não associa a foto")
	RealPhotos.remove(sample)
