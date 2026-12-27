extends RefCounted
## Partitura original em quatro tempos. Baixo, violão e teclas compartilham
## os timbres por altura. As caudas passam para o início do próximo compasso.
const RATE := 22050
var _cache := {}
var _mix := PackedFloat32Array()


func _voice(key: int, part: int) -> PackedFloat32Array:
	var id := part * 128 + key
	if _cache.has(id):
		return _cache[id]
	var hz := 440.0 * pow(2.0,(key-69)/12.0)
	var decay: float = [4.4,7.5,3.9][part]
	var note := PackedFloat32Array()
	note.resize(roundi(RATE*5.5/decay))
	for i in note.size():
		var t := i/float(RATE)
		var phase := TAU * hz * t
		var wave := sin(phase)
		if part == 2:
			# O segundo oscilador levemente desafinado dá corpo às teclas.
			wave += 0.44*sin(1.003*phase) + 0.17*sin(3.01*phase)*exp(-9*t)
		else:
			wave += (0.29*sin(2.002*phase)+0.12*sin(3.01*phase))*exp(-5*t)
		note[i] = wave * exp(-t*decay) * minf(1,t*112.0) * minf(1,(note.size()-i)/100.0)
	_cache[id] = note
	return note


func _hit(key: int, at: float, part: int, gain: float) -> void:
	if key < 0:
		return
	var wave := _voice(key,part)
	var offset := roundi(at*RATE)
	for i in wave.size():
		_mix[(offset+i)%_mix.size()] += gain*wave[i]


func render(score: Dictionary) -> AudioStreamWAV:
	var step := 60.0 / float(score.bpm)
	_mix.resize(roundi(RATE*step*4*score.bars.size()))
	_mix.fill(0)
	for bar in score.bars.size():
		var chord: Array = score.bars[bar]
		var start: float = bar * 4 * step
		_hit(chord[0],start,0,0.148)
		_hit(chord[1],start+step*2,0,0.123)
		for stroke: float in [0.0,1.50,2.55,3.50]:
			var accent := 0.054 if stroke < 2 else 0.036
			for n in 4:
				_hit(chord[n+2],start+step*stroke+0.011*n,1,accent)
		for i in 8:
			_hit(chord[6][i],start+step*(i*0.5+0.036*(i%2)),2,0.107 if i%2==0 else 0.096)
	var bytes := PackedByteArray()
	bytes.resize(_mix.size()*2)
	for i in _mix.size():
		bytes.encode_s16(i*2,clampi(roundi(_mix[i]*32767.0),-32767,32767))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = _mix.size()
	stream.data = bytes
	_mix.clear()
	_cache.clear()
	return stream
