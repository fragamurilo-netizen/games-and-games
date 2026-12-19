extends Node
var checks:=0
var failures:=0
func ck(ok:bool,title:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("APPLIED_FAIL ",title)
func _ready()->void:
	var s:=OfficeSim.new();s.setup("agencia","m",601,false,true)
	var e:Employee=s.staff[0]
	for p:Dictionary in s.projects:p.feito=s.agency_flow.cap(p)
	var worked:=e.trabalho_min_hoje
	var credited:=e.produzido_hoje
	var before:=JSON.stringify(s.projects)
	s._work(e,2.0)
	ck(JSON.stringify(s.projects)==before,"blocked_stage_did_not_advance")
	ck(e.trabalho_min_hoje==worked+2.0,"time_spent_is_real")
	ck(e.produzido_hoje==credited,"blocked_points_not_credited")
	var p:Dictionary=s.projects[0]
	p.feito=float(p.feito)-0.001
	s._work(e,2.0)
	ck(absf(e.produzido_hoje-credited-.001)<.00001,"only_applied_fraction_credited")
	ck(absf(float(p.feito)-s.agency_flow.cap(p))<.000001,"cap_still_enforced")
	var other:Employee=s.staff[1]
	var other_credit:=other.produzido_hoje
	s._work(other,2.0)
	ck(other.produzido_hoje==other_credit,"second_actor_does_not_reclaim_blocked_credit")
	ck(absf(e.produzido_hoje-credited-.001)<.00001,"first_actor_credit_not_duplicated")
	s.projects.clear();s._work(e,1.0)
	ck(absf(e.produzido_hoje-credited-.001)<.00001,"no_project_no_credit")
	print("APPLIED_PRODUCTION ",checks," ",failures)
	get_tree().quit(1 if failures else 0)
