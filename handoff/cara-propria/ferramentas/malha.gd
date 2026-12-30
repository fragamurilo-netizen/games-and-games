extends SceneTree
func _initialize() -> void:
	var d := HumanData.get_one()
	for key: String in ["head","body"]:
		var t: PackedInt32Array = d.tris[key]
		var bins := {}
		for i in range(0,t.size(),3):
			for k in 3:
				var a := d.rpos[t[i+k]]; var b := d.rpos[t[i+(k+1)%3]]
				if a>b: continue
				var m := (d.pos[a]+d.pos[b])*.5
				var L := d.pos[a].distance_to(d.pos[b])
				var reg := ""
				if key=="head":
					reg = "topo" if m.y>7.75 else ("nuca" if m.x<.35 else ("rosto" if m.x>.9 else "lado"))
				else:
					reg = "ombro" if absf(m.z)>1.0 and absf(m.z)<1.9 and m.y>4.6 else ("tronco" if absf(m.z)<1.9 and m.y>.6 else ("dedo" if absf(m.z)>=4.35 else "quadril" if m.y>-2.8 and absf(m.z)<1.9 else "membro"))
				if not bins.has(reg): bins[reg]=[]
				bins[reg].append(L)
		print(key," tris ",t.size()/3)
		for r in bins:
			var s: Array = bins[r]; s.sort()
			print("  ",r," arestas ",s.size()," p10 %.3f med %.3f p90 %.3f max %.3f" % [s[s.size()/10],s[s.size()/2],s[s.size()*9/10],s[-1]])
	quit()
