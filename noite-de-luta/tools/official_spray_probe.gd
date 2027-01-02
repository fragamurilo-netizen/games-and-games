extends SceneTree
## godot --headless -s res://tools/official_spray_probe.gd
const Effects := preload("res://scripts/ui/fight2d/arena_effects_3d.gd")
const Trim := preload("res://scripts/ui/fight2d/cage_trim_3d.gd")
var checks := 0
var errors := 0


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(title)


func spray() -> void:
	var sample := {"kind":"sweat","seed":18,"x":1.,"y":6.,"v":1.,"water":.98,"pw":1.,"t":.083,"depth":.1}
	var original := sample.duplicate()
	var full := FightStage2D._spray_count(sample,3)
	var blocked := FightStage2D._spray_count(sample.merged({"block":true}),3)
	check(full>blocked and blocked>0,"Menos água desviada na guarda")
	check(FightStage2D._spray_count(sample,0)==0,"Sem custo extra no desempenho")
	for remove: Dictionary in [{"t":0.},{"t":.35},{"mat":true},{"water":.04},{"pw":.1}]:
		check(FightStage2D._spray_count(sample.merged(remove,true),3)==0,"Sem névoa em "+str(remove))
	for i in full:
		var p := FightStage2D._spray_sample(sample,i)
		var mirror := FightStage2D._spray_sample(sample.merged({"v":-1.},true),i)
		check(p.w>0. and p.x>0. and p.w<=1.,"Gotícula na direção da entrada")
		check(mirror.is_equal_approx(Vector4(-p.x,p.y,p.z,p.w)),"Contracampo de cada gotícula")
		check(FightStage2D._spray_sample(sample,i)==p,"Tempo absoluto da reprise")
	var parent := Node3D.new()
	var arena := Effects.new()
	var reduced := AppSettings.reduce_motion
	var quality := AppSettings.fight_quality
	AppSettings.fight_quality = 2
	AppSettings.reduce_motion = false
	arena.setup(parent)
	# A névoa é calculada na placa: cada pancada ocupa uma vaga, e a conta de vagas é o teto.
	var lit := func() -> int: return arena._air._slots.filter(func(slot: MeshInstance3D) -> bool: return slot.visible).size()
	arena.frame([sample,sample,sample],[])
	check(lit.call()==3,"Uma vaga por pancada")
	var many: Array = []
	for i in 12:
		many.append(sample)
	arena.frame(many,[])
	check(lit.call()==arena._air.SLOTS,"Teto do lote")
	arena.frame([],[])
	check(lit.call()==0,"Não persiste ao rebobinar")
	AppSettings.reduce_motion = true
	arena.frame([sample],[])
	check(lit.call()==0,"Movimento reduzido")
	check(original==sample,"Evento inalterado")
	AppSettings.fight_quality = quality
	AppSettings.reduce_motion = reduced
	parent.free()


func official() -> void:
	var w := GameWorld.new()
	w.rng.seed = 63
	var stage := FightStage2D.new()
	stage.setup(w,FighterGenerator.make(w,"M77",76.,28,false,"BRA"),FighterGenerator.make(w,"M77",79.,30,false,"USA"))
	stage.intro = false
	stage.spatial_view = true
	var state := w.rng.state
	for i in 40:
		stage._process(1./60.)
	var center := float(stage.rigs[0].px + stage.rigs[1].px)*.5
	stage._act = {"type":"golpe","side":0,"hit":false,"b":{"hit":true,"z":"head","dmg":.92}}
	stage._read_official(.1,center,"solto")
	check(stage._ref_alert.x==0.,"Sem antecipação de golpe")
	stage._act.hit = true
	stage._act.b.hit = false
	stage._read_official(.1,center,"solto")
	check(stage._ref_alert.x==0.,"Sem alerta por golpe no vazio")
	stage._act.b.hit = true
	stage._read_official(.12,center,"solto")
	var peak := stage._ref_alert
	check(peak.x>.51 and peak.y>center,"Árbitro observa o receptor")
	stage._act.clear()
	var shot := stage._frame(1./60.)
	stage._read_official(.15,center,"solto")
	check(stage._ref_alert.x>0. and stage._ref_alert.x<peak.x,"Volta sem corte")
	stage._apply_frame(shot,{},0.,true,2.)
	check(stage._ref_alert.is_equal_approx(Vector2(peak.x,4.-peak.y)),"Reprise espelhada")
	stage._apply_frame(shot)
	check(stage._ref_alert==peak,"Foco original")
	stage._act = {"type":"aperta","side":1}
	stage.st.top = 1
	stage._read_official(.45,center,"chao")
	check(stage._ref_alert.x>.90 and stage._ref_alert.y<center,"Observa o atleta por baixo")
	stage.boxing = true
	stage._read_official(.1,center,"solto")
	check(stage._ref_alert.x==0.,"Preserva contagem do boxe")
	check(w.rng.state==state,"Sorteios da luta preservados")
	stage.free()


func _initialize() -> void:
	var trim := Trim.new()
	var plain := trim.mesh_for(11.,8.,false,Color.RED)
	var gate := trim.mesh_for(11.,8.,true,Color.RED)
	check(plain == trim.mesh_for(11.,8.,false,Color.RED),"Reuso de painéis no mesmo octógono")
	check(gate != plain and gate.get_faces().size()>plain.get_faces().size(),"Portão com acabamento próprio")
	spray()
	official()
	print("Árbitro, grade e suor · %d verificações · %d falhas" % [checks,errors])
	quit(int(errors>0))
