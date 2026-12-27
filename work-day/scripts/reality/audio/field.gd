extends RefCounted


const FOLEY := {"beber_agua": "copo", "bar": "gelo", "cozinhar": "panela", "comer": "louca",
	"lavar_louca": "torneira", "escovar": "torneira", "despensa": "geladeira", "nadar": "mergulho",
	"refeicao": "louca", "lanche": "copo", "ducha": "torneira", "jogos": "carta", "beliscar": "geladeira"}
var eye := Vector3.INF
var layout: OfficeLayout
var _tracks := {}
var _budget := 0


func listen(at: Vector3, floor_plan: OfficeLayout) -> void:
	if layout != floor_plan: _tracks.clear()
	eye = at
	layout = floor_plan
	_budget = 4


func loss(at: Vector3) -> float:
	if not eye.is_finite() or layout == null: return 0.0
	var a := Vector2(eye.x, eye.z)
	var b := Vector2(at.x, at.z)
	var db := 0.0
	for w: Dictionary in layout.walls:
		if Geometry2D.segment_intersects_segment(a, b, w.a, w.b) != null:
			db += 5.0 if w.kind == "vidro" else 11.0
			if db >= 24.0: return 24.0
	for d: Dictionary in layout.doors:
		if Geometry2D.segment_intersects_segment(a, b, d.a, d.b) != null:
			db += 2.5
	return minf(24.0, db)


func route(p: AudioStreamPlayer3D, voice: bool, gain: float) -> void:
	var db := loss(p.position)
	p.bus = ("RVozFora" if voice else "RFora") if db >= 5.0 else ("RVozes" if voice else "REfeitos")
	p.volume_db = gain - db


func follow(sound: Node, id: int, pos: Vector3, action: String, moving: bool, live: bool) -> void:
	if not live or pos.distance_squared_to(eye) > 144.0:
		_tracks.erase(id)
		return
	if not _tracks.has(id):
		_tracks[id] = {"pos": pos, "step": 0.0, "n": id, "act": action}
		return
	var t: Dictionary = _tracks[id]
	var d := pos.distance_to(t.pos)
	t.pos = pos
	if moving or d > 2.1:
		t.act = ""
		if d > 2.1:
			t.step = 0.0
			return
		t.step += d
		var stride := 0.6 + (id % 6) * 0.021
		if t.step < stride: return
		t.step = fmod(t.step, stride)
		t.n += 1
		if _budget == 0: return
		var area := layout.room_at(pos) if layout else ""
		var fx := "passo_grama" if area == "G" else "passo"
		var pitch: float = 0.89 + 0.02 * (id % 10) + 0.04 * (t.n % 2)
		if sound.play(fx, pos, -16.0 if area != "P" else -13.0, pitch):
			_budget -= 1
	elif t.act != action:
		t.act = action
		if _budget > 0 and FOLEY.has(action) and sound.play(FOLEY[action], pos + Vector3.UP * 0.88, -10.0, 0.95 + 0.013 * (id % 9)):
			_budget -= 1
