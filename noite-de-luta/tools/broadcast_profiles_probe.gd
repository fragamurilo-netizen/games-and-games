extends SceneTree
const Score := preload("res://scripts/ui/fight2d/broadcast_score.gd")
var checks := 0
var fails := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		push_error(label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	check(Score.profile({},false)=="neutral","unknown keeps neutral identity")
	check(Score.profile({"ident":{"key":"org","name":"UFC"}},false)=="neutral","user company name is not a brand override")
	check(Score.profile({},true)=="ufc","official UFC")
	check(Score.profile({"real":{"id":"ufc"}},false)=="neutral","UFC identity remains gated by official logo selection")
	for org in Score.PROFILES:
		if org != "ufc":
			check(Score.profile({"real":{"id":org}},false)==org,"real id "+org)
		for dims in [Vector2(320,236),Vector2(390,280),Vector2(844,390),Vector2(1280,720)]:
			var g := Score.layout(dims.x,dims.y,org)
			var bounds := Rect2(Vector2.ZERO,dims)
			var keys := ["left","right","logo","clock","round","track","strap"]
			for key in keys:
				check(bounds.encloses(g[key]),org+" inside "+key+str(dims))
				for other in keys:
					if key!=other:
						check(not (g[key] as Rect2).grow(-0.01).intersects(g[other]),org+" overlap "+key+other)
	for candidate in ["SÁNCHEZ DE LOS SANTOS","DE SÁ E ALBUQUERQUE","ÁLVAREZ","N'GANOU","VAN"]:
		for width in [39.0,55.0,80.0,110.0]:
			var fitted := Score.fit_text(Score.TITLE,candidate,18,width)
			check(Score.TITLE.get_string_size(fitted.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fitted.size).x <= width,"fitted name has no overflow: "+candidate)
	for phase in ["live","presentation","interval","replay","result"]:
		var source := {"a":"SÁNCHEZ DE LOS SANTOS","b":"DE SÁ E ALBUQUERQUE","ta":"IC","tb":"15","r":3,"rounds":5,"clock":"10:00"}
		var stats := [{"g":9,"a":19},{"g":12,"a":27}]
		var f := Score.snapshot(source,{"event":"RIZIN 99","title":false},stats,["BRA","JPN"],phase)
		check(f.clock=="10:00" and f.rounds==5 and f.r==3 and f.phase==phase,"real clock/round/phase preserved")
		f.stats[0].g = 999
		f.a="mutated"
		check(stats[0].g==9 and source.a=="SÁNCHEZ DE LOS SANTOS","detached snapshot")
	var stage := FightStage2D.new()
	stage.bug={"clock":"0:08","r":2,"rounds":3}
	check(stage.broadcast_frame().phase=="live","live phase")
	stage.replay={"hl":true}
	check(stage.broadcast_frame().phase=="replay" and not stage._score_visible(),"replay hides live clock")
	stage.replay={}
	stage._between=true
	check(stage.broadcast_frame().phase=="interval" and not stage._score_visible(),"interval hides clock")
	stage._ended=true
	check(stage.broadcast_frame().phase=="result" and not stage._score_visible(),"result hides clock")
	stage.free()
	print("BROADCAST PROFILES: ",checks," checks / ",fails," failures")
	quit(1 if fails else 0)
