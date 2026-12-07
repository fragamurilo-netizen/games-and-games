extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var w := GameWorld.new()
	w.rng.seed=71236
	var profiles := {}
	for i in 150:
		var f := FighterGenerator.make(w,"M77",65,24)
		var state := w.rng.state
		var before := f.attrs.duplicate()
		var p := Persona.profile(f)
		profiles[hash(p)]=true
		var copy := Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
		check(Persona.profile(copy)==p,"personalidade não persiste")
		var caps := {}
		for key: String in Fighter.ATTRS:
			var ceiling := Development.skill_ceiling(f,key)
			check(ceiling>=25 and ceiling<=99,"teto fora de limites")
			check(is_equal_approx(ceiling,Development.skill_ceiling(copy,key)),"potencial mudou no save")
			caps[roundi(ceiling)]=true
		check(caps.size()>5,"todos atributos têm o mesmo teto")
		check(f.attrs==before,"atributos antigos rebaixados ao consultar potencial")
		check(w.rng.state==state,"personalidade consumiu RNG da carreira")
		f.traits=["disciplinado","frio"]
		var training := Persona.train_k(f)
		var weight := Persona.weight_k(f)
		var pressure := float(Persona.fight_mods(f,true).qi)
		f.traits=["preguicoso","nervoso"]
		check(Persona.train_k(f)<training,"disciplina sem efeito no treino")
		check(Persona.weight_k(f)>weight,"disciplina sem efeito na balança")
		check(float(Persona.fight_mods(f,true).qi)<pressure,"temperamento sem efeito na pressão")
		# Ganho acumulado não deve atravessar um teto nem diminuir um atributo legado acima dele.
		for key: String in Fighter.ATTRS:
			f.attrs[key]=minf(99,ceilf(Development.skill_ceiling(f,key))+1)
			f.progress[key]=4.0
		before=f.attrs.duplicate()
		Development._train(w,f,null,24)
		check(before==f.attrs,"treino atravessou teto ou alterou atributo legado")
	check(profiles.size()>140,"personalidades repetidas")
	print("PERSONALIDADE E ATRIBUTOS: perfis únicos=",profiles.size()," falhas=",failures)
	quit(1 if failures else 0)
