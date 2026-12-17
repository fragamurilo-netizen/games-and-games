extends Control
## Static relief engraving. One CanvasItem draws all strokes; no image downloads, animators or polling.
var paper := Color("#111111")
var ink := Color.WHITE
var foil := Color("#D20A0A")
var pattern := "slashes"
var sides := 8
func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0,38)
	clip_contents = true
func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 2 or h < 2:
		return
	draw_rect(Rect2(Vector2.ZERO,size),paper)
	var mid := Vector2(24.0,h*0.5)
	if sides == 0:
		draw_arc(mid,10,0,TAU,24,ink,2,true)
	else:
		var points := PackedVector2Array()
		for i in range(sides+1):
			points.append(mid + Vector2.from_angle(-PI/2 + TAU*float(i)/sides)*11.0)
		draw_polyline(points,ink,2,true)
	var end := w - 5
	var left := maxf(44.0, end - 106.0)
	var unit := (end-left)/8
	if unit < 1.0:
		return
	var pen := foil
	match pattern:
		"rings","frame":
			for i in 3:
				if pattern == "rings": draw_arc(Vector2(end-26,h/2),6+i*7,0,TAU,32,pen,1.5,true)
				else: draw_rect(Rect2(left+8*i,4+3*i,maxf(1,end-left-16*i),maxf(1,h-8-6*i)),pen,false,1.5)
		"bracket","steps":
			for i in 4:
				var p := Vector2(left+unit*2*i,h*0.78-i*4)
				draw_line(p,p+Vector2(unit*2,0),pen,2); draw_line(p+Vector2(unit*2,0),p+Vector2(unit*2,-6),pen,2)
		"ropes","horizon","lanes":
			for i in 3:
				var start := left if pattern == "ropes" else left+i*unit
				draw_line(Vector2(start, h*(0.24+0.25*i)),Vector2(end,h*(0.24+0.25*i)+(i-1)*3 if pattern == "lanes" else h*(0.24+0.25*i)),pen,1.5,true)
			if pattern == "ropes": draw_line(Vector2(left+unit,0),Vector2(left+unit,h),pen,3)
		"wings","teeth","contours":
			for i in 4:
				var x := left+i*2*unit
				var y := 5.0 if pattern == "teeth" else 10.0 + i*1.3
				draw_polyline(PackedVector2Array([Vector2(x,h-4),Vector2(x+unit,y),Vector2(x+2*unit,h-6)]),pen,1.7,true)
		_:
			for i in 7:
				var x := left + i*unit
				var d := 8.0 if pattern in ["slashes","mesh"] else 0.0
				draw_line(Vector2(x, h*0.78),Vector2(x+d,h*(0.25 if i%2==0 or pattern!="ticks" else 0.47)),pen,3.0 if pattern == "bars" else 1.6,true)
				if pattern == "mesh": draw_line(Vector2(x, h*0.25),Vector2(x+d,h*0.78),pen,1.0,true)
